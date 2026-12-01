"""Ask Comfy and Ollama what is loaded. Stop a model only when the next call needs a different one.

The note under data/pipeline/wip/ is a cache. A live answer replaces it.
Qwen3-VL and a Comfy weight do not share this card. A call that ends does not unload.
"""
from __future__ import annotations

import json
import subprocess
import urllib.error
import urllib.request
from pathlib import Path

OLLAMA = "http://127.0.0.1:11434"
# Idle Comfy on this card holds about 1.1 GiB. A loaded weight sits above 2 GiB.
_OCCUPIED = 2 * 1024 * 1024 * 1024


def _get(url: str, timeout: float = 8) -> dict:
    req = urllib.request.Request(url)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read()
    if not raw:
        return {}
    parsed = json.loads(raw)
    if not isinstance(parsed, dict):
        raise ValueError(f"expected an object from {url}")
    return parsed


def _comfy_note(root: Path) -> Path:
    return root / "data" / "pipeline" / "wip" / "comfy-resident.txt"


def _ollama_note(root: Path) -> Path:
    return root / "data" / "pipeline" / "wip" / "ollama-resident.txt"


def _write_line(path: Path, text: str) -> None:
    if not text:
        if path.is_file():
            path.unlink()
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text + "\n", encoding="utf-8")


def read_notes(root: Path) -> tuple[str, list[str]]:
    comfy = _comfy_note(root)
    ollama = _ollama_note(root)
    comfy_name = comfy.read_text(encoding="utf-8").strip() if comfy.is_file() else ""
    names = []
    if ollama.is_file():
        names = [line.strip() for line in ollama.read_text(encoding="utf-8").splitlines() if line.strip()]
    return comfy_name, names


def write_notes(root: Path | None, comfy: str, ollama: list[str]) -> None:
    if root is None:
        return
    _write_line(_comfy_note(root), "" if comfy == "?" else comfy)
    _write_line(_ollama_note(root), "\n".join(ollama))


def ollama_models(host: str = OLLAMA) -> list[str]:
    """Names from /api/ps. A stopped server has nothing loaded."""
    try:
        payload = _get(host.rstrip("/") + "/api/ps")
    except (urllib.error.URLError, TimeoutError, OSError):
        return []
    rows = payload.get("models")
    if rows is None:
        return []
    if not isinstance(rows, list):
        raise ValueError("Ollama /api/ps models is not a list")
    names = []
    for row in rows:
        if isinstance(row, dict):
            name = row.get("name") or row.get("model")
            if isinstance(name, str) and name:
                names.append(name)
    return names


def comfy_loaded(server: str) -> str:
    """Weight name, '' when VRAM is idle, '?' when VRAM is busy and history names nothing."""
    try:
        stats = _get(server.rstrip("/") + "/system_stats")
    except (urllib.error.URLError, TimeoutError, OSError):
        return ""
    devices = stats.get("devices")
    if not isinstance(devices, list) or not devices or not isinstance(devices[0], dict):
        raise ValueError("Comfy system_stats has no device")
    total = devices[0].get("vram_total")
    free = devices[0].get("vram_free")
    if not isinstance(total, int) or not isinstance(free, int):
        raise ValueError("Comfy system_stats has no VRAM numbers")
    if total - free < _OCCUPIED:
        return ""
    try:
        history = _get(server.rstrip("/") + "/history?max_items=1")
    except (urllib.error.URLError, TimeoutError, OSError):
        return "?"
    from .comfy_run import weights_of

    for item in history.values():
        if not isinstance(item, dict):
            continue
        prompt = item.get("prompt")
        workflow = None
        if isinstance(prompt, list) and len(prompt) >= 3 and isinstance(prompt[2], dict):
            workflow = prompt[2]
        elif isinstance(prompt, dict):
            workflow = prompt
        if workflow is None:
            continue
        found = weights_of(workflow)
        if found:
            return found
    return "?"


def _stop_ollama(name: str) -> None:
    subprocess.run(["ollama", "stop", name], check=False)


def _free_comfy(server: str) -> None:
    from .comfy_run import free
    free(server)


def prepare(
    root: Path | None,
    want: str,
    kind: str,
    *,
    server: str,
    comfy_query=None,
    ollama_query=None,
    free_comfy=None,
    stop_ollama=None,
) -> list[str]:
    """Stop what is loaded only when it is not `want`. Return the ids that were stopped."""
    if kind not in ("comfy", "ollama"):
        raise ValueError(f"kind is comfy or ollama, not {kind}")
    if not want:
        raise ValueError("prepare needs the model this call loads")
    loaded = (comfy_query or (lambda: comfy_loaded(server)))()
    running = list((ollama_query or (lambda: ollama_models()))())
    if not isinstance(loaded, str) or not isinstance(running, list):
        raise ValueError("model query returned the wrong shape")
    write_notes(root, loaded, running)
    stopped: list[str] = []
    free = free_comfy or (lambda: _free_comfy(server))
    halt = stop_ollama or _stop_ollama
    if kind == "comfy":
        for name in running:
            halt(name)
            stopped.append(name)
        running = []
        if loaded and loaded != want:
            free()
            stopped.append(loaded)
            loaded = ""
    else:
        if loaded:
            free()
            stopped.append(loaded)
            loaded = ""
        kept = []
        for name in running:
            if name == want:
                kept.append(name)
            else:
                halt(name)
                stopped.append(name)
        running = kept
    write_notes(root, loaded, running)
    return stopped


def selftest() -> list[str]:
    """Stubbed queries. No server is called."""
    bad: list[str] = []
    qwen = "qwen_image_2.1_int8_convrot.safetensors"
    hunyuan = "hunyuan_3d_v2.1.safetensors"
    vision = "qwen3-vl:8b"
    state = {"comfy": "", "ollama": []}
    freed: list[str] = []
    halted: list[str] = []

    def comfy_query() -> str:
        return state["comfy"]

    def ollama_query() -> list[str]:
        return list(state["ollama"])

    def free_comfy() -> None:
        freed.append("free")
        state["comfy"] = ""

    def stop_ollama(name: str) -> None:
        halted.append(name)
        state["ollama"] = [item for item in state["ollama"] if item != name]

    import tempfile

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)

        def run(want: str, kind: str) -> list[str]:
            return prepare(
                root, want, kind, server="http://stub",
                comfy_query=comfy_query, ollama_query=ollama_query,
                free_comfy=free_comfy, stop_ollama=stop_ollama,
            )

        state["comfy"] = qwen
        _write_line(_comfy_note(root), hunyuan)
        if run(qwen, "comfy"):
            bad.append("the loaded weight was stopped for the same call")
        note, _ = read_notes(root)
        if note != qwen:
            bad.append("the note kept a name the server does not have loaded")
        if run(qwen, "comfy"):
            bad.append("a second call to the same weight unloaded")
        state["comfy"] = qwen
        stopped = run(hunyuan, "comfy")
        if stopped != [qwen]:
            bad.append(f"a different weight did not unload ({stopped})")
        state["comfy"] = ""
        state["ollama"] = [vision]
        _write_line(_comfy_note(root), qwen)
        stopped = run(hunyuan, "comfy")
        if vision not in stopped or ("free" in stopped and state["comfy"]):
            bad.append(f"an ollama model stayed beside a comfy weight ({stopped})")
        if read_notes(root)[0]:
            bad.append("an idle card kept a comfy note")
        state["comfy"] = qwen
        state["ollama"] = []
        stopped = run(vision, "ollama")
        if stopped != [qwen]:
            bad.append(f"vision did not free the comfy weight ({stopped})")
        state["ollama"] = [vision]
        state["comfy"] = ""
        if run(vision, "ollama"):
            bad.append("the vision model was stopped after its own call")
        state["comfy"] = "?"
        if "?" not in run(qwen, "comfy"):
            bad.append("a busy card with no weight name was left loaded")
        state["comfy"] = ""
        state["ollama"] = ["other:7b", vision]
        stopped = run(vision, "ollama")
        if stopped != ["other:7b"]:
            bad.append(f"a second ollama model was not the one stopped ({stopped})")
    return bad

"""Queue one workflow on the local ComfyUI and fetch its first saved image.

The server is the one already running on 127.0.0.1:8188. This does not start
that server. stop_comfyui interrupts the running prompt and unloads weights.
It does not kill a process. Before a queue, ask Comfy what is loaded and
stop a model only when this graph needs a different weight file.
"""
from __future__ import annotations

import json
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

SERVER = "http://127.0.0.1:8188"
_ROOT: Path | None = None
_WEIGHT_KEYS = ("unet_name", "ckpt_name", "clip_name", "model")


def run(server: str, workflow: dict, dest: Path, timeout: float = 1200) -> Path:
    prompt_id = queue(server, workflow)
    item = wait(server, prompt_id, timeout)
    return save_first(server, item, dest)


def bind(root: Path) -> None:
    """Remember which checkout holds the resident weight file."""
    global _ROOT
    _ROOT = root


def weights_of(workflow: dict) -> str:
    """The weight file this graph loads. Two different files in one graph stay distinct."""
    found: list[str] = []
    for node in workflow.values():
        if not isinstance(node, dict):
            continue
        inputs = node.get("inputs")
        if not isinstance(inputs, dict):
            continue
        for key in _WEIGHT_KEYS:
            value = inputs.get(key)
            if not isinstance(value, str) or not value:
                continue
            if key == "model" and "/" not in value and not value.endswith(".safetensors"):
                continue
            found.append(value)
    unique = sorted(set(found))
    if not unique:
        return ""
    if len(unique) == 1:
        return unique[0]
    return "|".join(unique)


def should_unload(current: str, nxt: str) -> bool:
    """True only when a weight is already resident and this run asks for a different file."""
    return bool(current) and bool(nxt) and current != nxt


def _resident_file(root: Path) -> Path:
    return root / "data" / "pipeline" / "wip" / "comfy-resident.txt"


def read_resident(root: Path) -> str:
    path = _resident_file(root)
    if not path.is_file():
        return ""
    return path.read_text(encoding="utf-8").strip()


def write_resident(root: Path, family: str) -> None:
    path = _resident_file(root)
    if not family:
        if path.is_file():
            path.unlink()
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(family + "\n", encoding="utf-8")


def hold(server: str, workflow: dict) -> str:
    """Unload only when the running model is not the one this graph needs."""
    family = weights_of(workflow)
    root = _ROOT
    if not family or root is None:
        return family
    from . import resident
    resident.prepare(root, family, "comfy", server=server)
    return family


def queue(server: str, workflow: dict) -> str:
    family = hold(server, workflow)
    body = _request(server, "/prompt", {"prompt": workflow})
    if body.get("node_errors") or body.get("error"):
        detail = json.dumps(
            {"error": body.get("error"), "node_errors": body.get("node_errors")},
            ensure_ascii=True,
        )[:500]
        raise ValueError(f"Comfy rejected the workflow: {detail}")
    prompt_id = body.get("prompt_id")
    if not isinstance(prompt_id, str) or not prompt_id:
        raise ValueError("Comfy did not return a prompt id")
    if family and _ROOT is not None:
        write_resident(_ROOT, family)
    return prompt_id


def wait(server: str, prompt_id: str, timeout: float) -> dict:
    deadline = time.time() + timeout
    while time.time() < deadline:
        history = _request(server, f"/history/{prompt_id}", timeout=60)
        item = history.get(prompt_id)
        if isinstance(item, dict):
            status = item.get("status") or {}
            if status.get("status_str") == "error":
                detail = json.dumps(status.get("messages") or [], ensure_ascii=True)[:500]
                raise ValueError(f"Comfy run {prompt_id} failed: {detail}")
            if status.get("completed"):
                return item
        time.sleep(5)
    raise ValueError(f"Comfy run {prompt_id} did not finish")


def save_first(server: str, item: dict, dest: Path) -> Path:
    info = None
    for node_out in (item.get("outputs") or {}).values():
        if not isinstance(node_out, dict):
            continue
        for key in ("images", "audio"):
            rows = node_out.get(key)
            if rows:
                info = rows[0]
                break
        if info:
            break
    if not isinstance(info, dict) or not info.get("filename"):
        raise ValueError("Comfy saved no image")
    query = urllib.parse.urlencode({
        "filename": info["filename"],
        "subfolder": info.get("subfolder", ""),
        "type": info.get("type", "output"),
    })
    try:
        with urllib.request.urlopen(server.rstrip("/") + "/view?" + query, timeout=120) as resp:
            raw = resp.read()
    except urllib.error.URLError as exc:
        raise ValueError(f"Comfy image fetch failed ({exc})") from exc
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(raw)
    return dest


def upload_image(server: str, path: Path) -> str:
    """Put one plate in the local Comfy input folder. Returns the name LoadImage uses."""
    boundary = "----pipeline"
    raw = path.read_bytes()
    head = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="image"; filename="{path.name}"\r\n'
        "Content-Type: image/png\r\n\r\n"
    ).encode("utf-8")
    tail = (
        f"\r\n--{boundary}\r\n"
        'Content-Disposition: form-data; name="overwrite"\r\n\r\n'
        "true\r\n"
        f"--{boundary}\r\n"
        'Content-Disposition: form-data; name="type"\r\n\r\n'
        "input\r\n"
        f"--{boundary}--\r\n"
    ).encode("utf-8")
    req = urllib.request.Request(
        server.rstrip("/") + "/upload/image",
        data=head + raw + tail,
        headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            parsed = json.loads(resp.read())
    except urllib.error.URLError as exc:
        raise ValueError(f"Comfy image upload failed ({exc})") from exc
    name = parsed.get("name") if isinstance(parsed, dict) else None
    if not isinstance(name, str) or not name:
        raise ValueError(f"Comfy did not name {path.name}")
    return name


def upload_file(server: str, path: Path, *, subfolder: str = "") -> str:
    """Put one file in the local Comfy input folder. Returns the name Load3D uses."""
    boundary = "----pipeline"
    raw = path.read_bytes()
    head = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="image"; filename="{path.name}"\r\n'
        "Content-Type: application/octet-stream\r\n\r\n"
    ).encode("utf-8")
    tail = (
        f"\r\n--{boundary}\r\n"
        'Content-Disposition: form-data; name="subfolder"\r\n\r\n'
        f"{subfolder}\r\n"
        f"--{boundary}\r\n"
        'Content-Disposition: form-data; name="overwrite"\r\n\r\n'
        "true\r\n"
        f"--{boundary}\r\n"
        'Content-Disposition: form-data; name="type"\r\n\r\n'
        "input\r\n"
        f"--{boundary}--\r\n"
    ).encode("utf-8")
    req = urllib.request.Request(
        server.rstrip("/") + "/upload/image",
        data=head + raw + tail,
        headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            parsed = json.loads(resp.read())
    except urllib.error.URLError as exc:
        raise ValueError(f"Comfy file upload failed ({exc})") from exc
    name = parsed.get("name") if isinstance(parsed, dict) else None
    if not isinstance(name, str) or not name:
        raise ValueError(f"Comfy did not name {path.name}")
    folder = str(parsed.get("subfolder") or "").replace("\\", "/").strip("/")
    named = name.replace("\\", "/")
    if folder and not named.startswith(folder + "/"):
        named = f"{folder}/{named}"
    return named


def save_3d(server: str, item: dict, dest: Path) -> Path:
    """Fetch the first saved glb. SaveGLB records it under the history key `3d`."""
    info = None
    for node_out in (item.get("outputs") or {}).values():
        models = node_out.get("3d") if isinstance(node_out, dict) else None
        if models:
            info = models[0]
            break
    if not isinstance(info, dict) or not info.get("filename"):
        raise ValueError("Comfy saved no mesh")
    query = urllib.parse.urlencode({
        "filename": info["filename"],
        "subfolder": info.get("subfolder", ""),
        "type": info.get("type", "output"),
    })
    try:
        with urllib.request.urlopen(server.rstrip("/") + "/view?" + query, timeout=180) as resp:
            raw = resp.read()
    except urllib.error.URLError as exc:
        raise ValueError(f"Comfy mesh fetch failed ({exc})") from exc
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(raw)
    return dest


def free(server: str) -> None:
    """Unload Comfy weights so a different model can fit. A stopped server counts as already free."""
    cleared = False
    try:
        _request(server, "/free", {"unload_models": True, "free_memory": True}, timeout=60)
        cleared = True
    except ValueError as exc:
        if "not answering" not in str(exc):
            raise
        cleared = True
    if cleared and _ROOT is not None:
        write_resident(_ROOT, "")


def selftest() -> list[str]:
    """The same weight stays. A different file is the only reason to unload. No server is called."""
    bad: list[str] = []
    qwen = "qwen_image_2.1_int8_convrot.safetensors"
    hunyuan = "hunyuan_3d_v2.1.safetensors"
    if should_unload("", qwen):
        bad.append("an empty card unloaded")
    if should_unload(qwen, qwen):
        bad.append("the same weight unloaded")
    if not should_unload(qwen, hunyuan):
        bad.append("a different weight stayed loaded")
    graph = {"1": {"class_type": "UNETLoader", "inputs": {"unet_name": qwen, "weight_dtype": "default"}}}
    if weights_of(graph) != qwen:
        bad.append("a unet weight was missed")
    checkpoint = {"1": {"class_type": "ImageOnlyCheckpointLoader", "inputs": {"ckpt_name": hunyuan}}}
    if weights_of(checkpoint) != hunyuan:
        bad.append("a checkpoint weight was missed")
    direct = {"3": {"class_type": "Direct3DRefineFileClean", "inputs": {"model": "wushuang98/Direct3D-V3", "dtype": "fp16"}}}
    if weights_of(direct) != "wushuang98/Direct3D-V3":
        bad.append("a repo model id was missed")
    if weights_of({"1": {"class_type": "X", "inputs": {"model": "fp16"}}}):
        bad.append("a dtype was treated as a weight")
    clip = {"1": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen3vl_8b_int8_convrot.safetensors"}}}
    if weights_of(clip) != "qwen3vl_8b_int8_convrot.safetensors":
        bad.append("a clip weight was missed")
    joined = {
        "1": {"class_type": "CLIPLoader", "inputs": {"clip_name": "a.safetensors"}},
        "2": {"class_type": "UNETLoader", "inputs": {"unet_name": "b.safetensors"}},
    }
    if weights_of(joined) != "a.safetensors|b.safetensors":
        bad.append("two weights were not joined")
    global _ROOT
    previous = _ROOT
    try:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bind(root)
            write_resident(root, qwen)
            if read_resident(root) != qwen:
                bad.append("resident weight was not stored")
            if not should_unload(read_resident(root), hunyuan):
                bad.append("a stored weight did not count as resident")
            write_resident(root, "")
            if read_resident(root):
                bad.append("clearing the resident weight left a file")
    finally:
        _ROOT = previous
    return bad


def stop_comfyui(server: str | None = None) -> None:
    """Interrupt the running prompt, then unload weights. A stopped server is a no-op. Does not kill a process."""
    server = server or SERVER
    try:
        _request(server, "/interrupt", {}, timeout=30)
    except ValueError as exc:
        if "not answering" in str(exc):
            return
    free(server)


def _request(server: str, path: str, payload: dict | None = None, timeout: float = 180) -> dict:
    data = None if payload is None else json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        server.rstrip("/") + path,
        data=data,
        headers={"Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read()
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", "replace")[:400]
        raise ValueError(f"Comfy {path} failed: {detail}") from exc
    except urllib.error.URLError as exc:
        raise ValueError(f"Comfy is not answering at {server} ({exc.reason})") from exc
    if not raw:
        return {}
    parsed = json.loads(raw)
    if not isinstance(parsed, dict):
        raise ValueError(f"Comfy {path} did not return an object")
    return parsed

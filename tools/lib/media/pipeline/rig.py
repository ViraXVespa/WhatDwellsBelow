"""Report whether a mesh rigger can run. This does not rig a character.

Make-It-Animatable v2 reads data/Mixamo/bones.fbx. SkinTokens is named only
when its Python is installed. A blocked rigger is a report. No mesh is written.
Comfy has no auto-rig node, so this step is not a workflow file.
"""
from __future__ import annotations

import os
from pathlib import Path


def _root() -> Path:
    local = os.environ.get("LOCALAPPDATA")
    if not local:
        return Path.home() / "AppData" / "Local"
    return Path(local)


def _weight_files(folder: Path) -> list[Path]:
    """Checkpoint files. SkinTokens ships .ckpt. Make-It-Animatable ships other names."""
    if not folder.is_dir():
        return []
    found: list[Path] = []
    for pattern in ("*.safetensors", "*.ckpt", "*.pt", "*.bin"):
        found.extend(path for path in folder.rglob(pattern) if path.is_file() and path.stat().st_size > 0)
    return found


def bones_file(mia: Path) -> Path:
    """The Mixamo template Make-It-Animatable imports. The file is not in this repo."""
    return mia / "data" / "Mixamo" / "bones.fbx"


def _runtime(folder: Path) -> bool:
    """True when that checkout has its own Python. A missing folder is false."""
    if not folder.is_dir():
        return False
    names = (
        "pyvenv.cfg",
        "python.exe",
        "Scripts/python.exe",
        ".venv/pyvenv.cfg",
        ".venv/Scripts/python.exe",
        "venv/Scripts/python.exe",
    )
    return any((folder / name).is_file() for name in names)


def probe(mia: Path | None = None, skin: Path | None = None, bones: Path | None = None) -> dict:
    """Weights and entry points on disk. Importing the runtimes is not attempted."""
    base = _root() / "WDB" / "rig"
    mia = mia if mia is not None else base / "Make-It-Animatable"
    skin = skin if skin is not None else base / "SkinTokens"
    bones = bones if bones is not None else bones_file(mia)
    mia_weights = list((mia / "output").glob("best*")) if (mia / "output").is_dir() else []
    mia_ok = (mia / "app_v2.py").is_file() and bool(mia_weights)
    bones_ok = bones.is_file() and bones.stat().st_size > 0
    skin_python = _runtime(skin)
    skin_ok = skin_python and (skin / "demo.py").is_file() and bool(_weight_files(skin / "hf"))
    reasons = []
    bone_name = "data/Mixamo/bones.fbx"
    if not mia_ok:
        reasons.append(f"Make-It-Animatable v2 is missing app_v2.py or output/best weights. {bone_name} is missing, so it is not run" if not bones_ok
                       else "Make-It-Animatable v2 is missing app_v2.py or output/best weights, so it is not run")
    elif not bones_ok:
        reasons.append(f"Make-It-Animatable v2 weights are on disk and {bone_name} is missing, so it is not run")
    else:
        reasons.append("Make-It-Animatable v2 can read its bone file and is not run")
    if skin_python and not skin_ok:
        reasons.append("SkinTokens Python is present and demo.py or the hf checkpoints are missing, so it is not run")
    elif skin_ok:
        reasons.append("SkinTokens can run and is not run")
    ready = mia_ok and bones_ok
    return {
        "status": "ready" if ready else "blocked",
        "mia": mia_ok,
        "skin": skin_ok,
        "bones": bones_ok,
        "reason": "; ".join(reasons),
    }


def selftest() -> list[str]:
    """A missing bone file stays blocked. Weights on disk are not a finished rig."""
    import tempfile

    bad: list[str] = []
    empty = probe(Path("/no/mia"), Path("/no/skin"), Path("/no/bones.fbx"))
    if empty["status"] != "blocked" or empty["mia"] or empty["skin"] or empty["bones"]:
        bad.append("a missing rigger was runnable")
    if "bones.fbx" not in empty["reason"] or "SkinTokens" in empty["reason"]:
        bad.append("a missing rigger hid its bone file or offered SkinTokens")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        mia = root / "mia"
        skin = root / "skin"
        (mia / "output").mkdir(parents=True)
        (mia / "app_v2.py").write_text("x", encoding="utf-8")
        (mia / "output" / "best.bin").write_text("x", encoding="utf-8")
        (skin / "hf").mkdir(parents=True)
        (skin / "demo.py").write_text("x", encoding="utf-8")
        (skin / "hf" / "last.ckpt").write_text("x", encoding="utf-8")
        found = probe(mia, skin, mia / "data" / "Mixamo" / "bones.fbx")
        if found["status"] != "blocked" or not found["mia"] or found["skin"] or found["bones"]:
            bad.append("weights on disk were treated as a finished rig")
        if "bones.fbx" not in found["reason"] or "not run" not in found["reason"] or "SkinTokens" in found["reason"]:
            bad.append("a present rigger hid the missing bone file")
        bones = bones_file(mia)
        bones.parent.mkdir(parents=True, exist_ok=True)
        bones.write_text("x", encoding="utf-8")
        (skin / "pyvenv.cfg").write_text("home = x", encoding="utf-8")
        ready = probe(mia, skin, bones)
        if ready["status"] != "ready" or not ready["mia"] or not ready["skin"] or not ready["bones"]:
            bad.append("a complete checkout was left blocked")
        if "not run" not in ready["reason"] or "SkinTokens" not in ready["reason"]:
            bad.append("a complete checkout was launched from the probe")
    return bad

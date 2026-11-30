"""Report whether a mesh rigger can run. This does not rig a character.

Make-It-Animatable v2 still needs the gated Mixamo bone files. SkinTokens
still needs its runtime. A blocked rigger is a report. No mesh is written.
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


def probe(mia: Path | None = None, skin: Path | None = None) -> dict:
    """Weights and entry points on disk. Importing the runtimes is not attempted."""
    base = _root() / "WDB" / "rig"
    mia = mia if mia is not None else base / "Make-It-Animatable"
    skin = skin if skin is not None else base / "SkinTokens"
    mia_weights = list((mia / "output").glob("best*")) if (mia / "output").is_dir() else []
    skin_weights = _weight_files(skin / "hf")
    mia_ok = (mia / "app_v2.py").is_file() and bool(mia_weights)
    skin_ok = (skin / "demo.py").is_file() and bool(skin_weights)
    reasons = []
    if not mia_ok:
        reasons.append("Make-It-Animatable v2 is missing app_v2.py or output/best weights, and the Mixamo bone files stay gated")
    else:
        reasons.append("Make-It-Animatable v2 weights are on disk and the Mixamo bone files stay gated, so it is not run")
    if not skin_ok:
        reasons.append("SkinTokens is missing demo.py or hf checkpoints")
    else:
        reasons.append("SkinTokens checkpoints are on disk and its runtime is not installed, so it is not run")
    return {
        "status": "blocked",
        "mia": mia_ok,
        "skin": skin_ok,
        "reason": "; ".join(reasons),
    }


def selftest() -> list[str]:
    """A missing checkout is blocked. Weights on disk are still not run."""
    import tempfile

    bad: list[str] = []
    empty = probe(Path("/no/mia"), Path("/no/skin"))
    if empty["status"] != "blocked" or empty["mia"] or empty["skin"]:
        bad.append("a missing rigger was runnable")
    if "Mixamo" not in empty["reason"] or "SkinTokens" not in empty["reason"]:
        bad.append("a missing rigger hid its reason")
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
        found = probe(mia, skin)
        if found["status"] != "blocked" or not found["mia"] or not found["skin"]:
            bad.append("weights on disk were treated as a finished rig")
        if "not run" not in found["reason"]:
            bad.append("a present rigger hid that it was not run")
    return bad

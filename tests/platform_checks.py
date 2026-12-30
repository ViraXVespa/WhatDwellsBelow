"""Checks only the platform sweep runs (design/platform_cases.yaml).

The checks runner discovers tests/test_*.py, so this module runs
only under `gameright prove platform`, which hands it GODOT_BIN.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BOOT = re.compile(r"^WDB BOOT OK .* data_problems=0\s*$", re.M)
EXPORTED = {
    "linux": ("Linux (proof)", "what-dwells-below.x86_64"),
    "win32": ("Windows Desktop", "What Dwells Below.exe"),
    "darwin": ("macOS", "What Dwells Below.app/Contents/MacOS/What Dwells Below"),
}


def _run(*argv: str) -> str:
    proc = subprocess.run(list(argv), cwd=ROOT, capture_output=True, text=True,
                          errors="replace", timeout=600, stdin=subprocess.DEVNULL)
    out = proc.stdout + proc.stderr
    if proc.returncode != 0:
        raise AssertionError(f"{' '.join(argv)} exited {proc.returncode}:\n{out[-3000:]}")
    return out


def _boot(exe: str) -> str:
    out = _run(exe, "--headless", "--", "--wdb-boot-smoke")
    found = BOOT.search(out)
    if not found:
        raise AssertionError(f"no clean WDB BOOT OK line:\n{out[-3000:]}")
    return found.group(0).strip()


def _version(exe: str) -> str:
    proc = subprocess.run([exe, "--version"], capture_output=True, text=True,
                          errors="replace", timeout=60, stdin=subprocess.DEVNULL)
    return (proc.stdout + proc.stderr).strip()


def _engine() -> str:
    """Godot 4.8, the engine this tree declares: GODOT_BIN when it is a
    4.8 build, else the sweep's own find, else a refusal in plain words."""
    home = Path.home()
    candidates = [
        os.environ.get("GODOT_BIN"),
        str(home / ".local" / "share" / "godot" / "Godot_v4.8-stable_linux.x86_64"),
        str(home / ".local" / "share" / "godot48" / "Godot_v4.8-stable_win64_console.exe"),
        str(home / "compat" / "godot48" / "Godot.app" / "Contents" / "MacOS" / "Godot"),
        "/tmp/g48/Godot_v4.8-stable_linux.x86_64",
    ]
    seen = []
    for candidate in candidates:
        if not candidate or not Path(candidate).is_file():
            continue
        version = _version(candidate)
        if version.startswith("4.8"):
            return candidate
        seen.append(f"{candidate} is {version or 'unreadable'}")
    raise AssertionError(
        "no Godot 4.8 stands for this tree's engine"
        + (": " + "; ".join(seen) if seen else "")
        + " — set GODOT_BIN to a Godot 4.8 binary")


class BootAndExport(unittest.TestCase):
    def test_the_game_boots_and_exports_on_this_platform(self):
        godot = _engine()
        os.environ["GODOT_BIN"] = godot
        _run(godot, "--headless", "--import")
        control = _boot(godot)
        for preset in ("Linux (proof)", "Windows Desktop", "macOS"):
            out = _run(sys.executable, "-m", "gameright", "ship", "export",
                       "--root", ".", "--preset", preset)
            self.assertIn("RESULT PASS", out, out[-3000:])
        native = EXPORTED.get(sys.platform)
        if native:
            exe = next((ROOT / "build").glob(f"*/{native[1]}"))
            self.assertEqual(_boot(str(exe)), control)

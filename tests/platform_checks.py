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


class BootAndExport(unittest.TestCase):
    def test_the_game_boots_and_exports_on_this_platform(self):
        godot = os.environ["GODOT_BIN"]
        _run(godot, "--headless", "--import")
        control = _boot(godot)
        for preset in ("Linux (proof)", "Windows Desktop"):
            out = _run(sys.executable, "-m", "gameright", "ship", "export",
                       "--root", ".", "--preset", preset)
            self.assertIn("RESULT PASS", out, out[-3000:])
        native = EXPORTED.get(sys.platform)
        if native:
            exe = next((ROOT / "build").glob(f"*/{native[1]}"))
            self.assertEqual(_boot(str(exe)), control)

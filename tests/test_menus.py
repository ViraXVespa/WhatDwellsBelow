"""Structural and behavioural checks for the menu chrome and
the pause shell.

The structural half guards the settled shape of
design/ui/menus-and-hud.md in code: the chrome's frame is
engine-drawn (no art path stands in the chrome code) and the
composer wires the shell. The composed shell itself — its tab
order, its pages, its last-page memory — is driven as a scene
by the behavioural half, which runs
tests/pause_menu_check.gd under Godot (when a binary is
available): open/close over the modal stack, the last-used
page memory, tab cycling, back layers, the real pages' data,
the Settings wiring, and the confirm slip's danger weight.
"""

import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

CHROME = (
    "game/menus/chrome/panel_frame.gd",
    "game/menus/chrome/panel_frame.tscn",
    "game/menus/chrome/tab_strip.gd",
    "game/menus/chrome/tab_strip.tscn",
    "game/menus/chrome/footer_strip.gd",
    "game/menus/chrome/footer_strip.tscn",
    "game/menus/chrome/confirm_slip.gd",
    "game/menus/chrome/confirm_slip.tscn",
    "game/menus/chrome/list_row.gd",
    "game/menus/chrome/list_row.tscn",
    "game/menus/chrome/frame_draw.gd",
    "game/menus/chrome/menu_fade.gd",
)

PAGES = ("inventory", "abilities", "skills", "quests", "settings")


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestChromeExists(unittest.TestCase):


    def test_frame_is_engine_drawn(self):
        # Bucket (b): the frame is geometry drawn by the engine —
        # no texture or art path may appear in the chrome.
        frame = _read("game/menus/chrome/frame_draw.gd")
        self.assertIn("func _draw(", frame)
        for rel in CHROME:
            if rel.endswith(".gd"):
                text = _read(rel)
                self.assertNotIn("res://assets", text, rel)
                self.assertNotIn(".png", text, rel)


class TestPauseShellShape(unittest.TestCase):




    def test_composer_wires_the_shell(self):
        main = _read("game/main.gd")
        self.assertIn("PauseMenu", main)
        self.assertIn("_pause.setup(", main)





def _godot_binary():
    candidates = [
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return candidate
    return None


GODOT = _godot_binary()


@unittest.skipIf(GODOT is None, "no Godot binary available")
class TestPauseMenuBehaviour(unittest.TestCase):
    def test_pause_menu_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/pause_menu_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB MENUS CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

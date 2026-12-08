"""Structural and behavioural checks for the menu chrome and
the pause shell.

The structural half guards the settled shape of
design/ui/menus-and-hud.md in code: the shared chrome exists as
authored components, the pause shell carries the five pages in
the settled play-first order over flow's modal stack, pages
compose the chrome rather than rebuilding it, and the composer
wires the shell. The behavioural half runs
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
    def test_chrome_component_files_exist(self):
        for rel in CHROME:
            self.assertTrue((ROOT / rel).is_file(), rel)

    def test_shell_and_page_files_exist(self):
        self.assertTrue((ROOT / "game/menus/pause_menu.gd").is_file())
        self.assertTrue((ROOT / "game/menus/pause_menu.tscn").is_file())
        for page in PAGES:
            self.assertTrue(
                (ROOT / ("game/menus/pages/page_%s.gd" % page)).is_file(), page)
            self.assertTrue(
                (ROOT / ("game/menus/pages/page_%s.tscn" % page)).is_file(), page)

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
    def test_tab_order_is_the_settled_one(self):
        shell = _read("game/menus/pause_menu.gd")
        positions = [shell.index('"id": "%s"' % page) for page in PAGES]
        self.assertEqual(positions, sorted(positions),
                         "the PAGES table must stay in play-first order")

    def test_shell_registers_on_flow_modal_stack(self):
        shell = _read("game/menus/pause_menu.gd")
        self.assertIn("push_modal(MODAL_ID", shell)
        self.assertIn("pop_modal()", shell)
        self.assertIn("close_modal(MODAL_ID)", shell)
        self.assertIn("get_tree().paused = true", shell)
        self.assertIn("get_tree().paused = false", shell)

    def test_last_page_lives_in_profile_settings(self):
        shell = _read("game/menus/pause_menu.gd")
        self.assertIn('"pause_last_page"', shell)
        settings = _read("game/services/settings.gd")
        self.assertIn('"pause_last_page"', settings)

    def test_pages_compose_the_panel_frame(self):
        for page in PAGES:
            scene = _read("game/menus/pages/page_%s.tscn" % page)
            self.assertIn("chrome/panel_frame.tscn", scene, page)

    def test_composer_wires_the_shell(self):
        main = _read("game/main.gd")
        self.assertIn("PauseMenu", main)
        self.assertIn("_pause.setup(", main)

    def test_codemap_row_is_active(self):
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-ui-menus-and-hud "))
        self.assertIn("game/menus/", row)
        self.assertIn("| active |", row)


class TestInventoryPageIsReal(unittest.TestCase):
    def test_page_renders_and_acts_through_the_service_doors(self):
        page = _read("game/menus/pages/page_inventory.gd")
        for door in ("instances_at", "equipped_potion", "bag_is_full",
                     "book_coverage", "equip_potion", "use_potion",
                     "consume_food", "is_duplicate", "salvage_piece"):
            self.assertIn(door, page, door)
        # The stub's promise note is gone: the board is built.
        self.assertNotIn("arrives with the inventory system", page)

    def test_page_scene_carries_the_detail_layer_and_the_slip(self):
        scene = _read("game/menus/pages/page_inventory.tscn")
        self.assertIn("chrome/confirm_slip.tscn", scene)
        self.assertIn('name="Detail"', scene)
        self.assertIn('name="BagFull"', scene)
        # The fullness line starts hidden: it may appear only
        # when the bag is full (the amended law).
        bag_full = next(line for line in scene.splitlines()
                        if 'name="BagFull"' in line)
        self.assertIn("visible = false", scene.split(bag_full, 1)[1]
                      .split("[node", 1)[0])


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

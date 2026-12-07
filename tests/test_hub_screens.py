"""Structural and behavioural checks for the hub screens.

The structural half guards the settled shape of
design/ui/menus-and-hud.md in code: the notice board, the
roster home, and the Updates layer exist as authored screens
composing the shared chrome; the board and the roster home are
presentation over their services (their doors are the only
doors the screens call); the title carries the closed
inventory's five entries; flow hands the spaces their services
and drives the quest unit's lifecycle at its leg seams. The
behavioural half runs tests/hub_screens_check.gd under Godot
(when a binary is available).
"""

import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SCREENS = ("board_screen", "roster_screen", "updates_screen")


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestHubScreenFiles(unittest.TestCase):
    def test_screen_files_exist(self):
        for screen in SCREENS:
            self.assertTrue(
                (ROOT / ("game/menus/%s.gd" % screen)).is_file(), screen)
            self.assertTrue(
                (ROOT / ("game/menus/%s.tscn" % screen)).is_file(), screen)

    def test_screens_compose_the_chrome(self):
        for screen in SCREENS:
            scene = _read("game/menus/%s.tscn" % screen)
            self.assertIn("chrome/panel_frame.tscn", scene, screen)
            self.assertIn("chrome/footer_strip.tscn", scene, screen)
        roster_scene = _read("game/menus/roster_screen.tscn")
        self.assertIn("chrome/confirm_slip.tscn", roster_scene)

    def test_screens_register_on_flow_modal_stack(self):
        for screen in SCREENS:
            text = _read("game/menus/%s.gd" % screen)
            self.assertIn("push_modal(MODAL_ID", text, screen)
            self.assertIn("close_modal(MODAL_ID)", text, screen)

    def test_no_literal_strings_in_screens(self):
        # Every player-visible string goes through the loc door:
        # the only whole-statement literal text assignments are
        # empty strings. (A chained expression — a join separator,
        # a format call — is not a literal assignment.)
        for rel in ("game/menus/board_screen.gd",
                    "game/menus/roster_screen.gd",
                    "game/menus/updates_screen.gd",
                    "game/spaces/main_menu.gd",
                    "game/spaces/hub.gd"):
            for line in _read(rel).splitlines():
                match = re.search(r'\.text = "([^"]*)"\s*$', line)
                if match:
                    self.assertEqual(match.group(1), "",
                                     "%s: %r" % (rel, line.strip()))


class TestBoardIsPresentation(unittest.TestCase):
    def test_board_calls_only_the_service_doors(self):
        board = _read("game/menus/board_screen.gd")
        self.assertIn("_quests.populate_board()", board)
        self.assertIn("_quests.accept_offer(index)", board)
        self.assertIn("_quests.abandon_quest(quest_id)", board)
        self.assertIn("_quests.offered()", board)
        self.assertIn("_quests.active_quests()", board)

    def test_board_keeps_no_board_state(self):
        board = _read("game/menus/board_screen.gd")
        # No screen-side copies of the board's lists: rendering
        # re-reads the service every refresh.
        self.assertNotIn("var _offered", board)
        self.assertNotIn("var _active", board)
        self.assertNotIn("var _pinned", board)


class TestRosterHomeIsPresentation(unittest.TestCase):
    def test_roster_screen_consumes_the_service(self):
        screen = _read("game/menus/roster_screen.gd")
        self.assertIn("_roster.characters()", screen)
        self.assertIn("_roster.delete_character(character_id, active_id)",
                      screen)
        self.assertIn("_roster.refusal_for(character_id)", screen)
        # Selection moves by legs, never by holding a session:
        # the roster service's own select door is not the
        # screen's to call.
        self.assertNotIn("select_character", screen)
        self.assertIn("_flow.enter_character(character_id)", screen)

    def test_delete_is_fronted_by_the_slip_with_danger(self):
        screen = _read("game/menus/roster_screen.gd")
        self.assertIn("_slip.show_slip(", screen)
        self.assertIn('_loc.text("menu.cancel"), true)', screen)


class TestTitleInventory(unittest.TestCase):
    def test_title_carries_the_closed_inventory(self):
        scene = _read("game/spaces/main_menu.tscn")
        for node in ("PlayButton", "CharactersButton", "UpdatesButton",
                     "SettingsButton", "QuitButton"):
            self.assertIn('name="%s"' % node, scene, node)
        self.assertIn("menus/roster_screen.tscn", scene)
        self.assertIn("menus/updates_screen.tscn", scene)
        # The title's Settings layer hosts the pause shell's
        # page — the same authored page, not a second build.
        self.assertIn("menus/pages/page_settings.tscn", scene)

    def test_title_settings_layer_is_a_modal(self):
        menu = _read("game/spaces/main_menu.gd")
        self.assertIn('push_modal("title_settings"', menu)
        self.assertIn("back_layer", menu)


class TestFlowSeams(unittest.TestCase):
    def test_flow_hands_services_to_spaces(self):
        flow = _read("game/services/flow.gd")
        for name in ("bind_roster", "bind_settings", "bind_input",
                     "func roster(", "func quests(",
                     "func settings_service(", "func input_service("):
            self.assertIn(name, flow, name)
        main = _read("game/main.gd")
        self.assertIn("_flow.bind_roster(_roster)", main)
        self.assertIn("_flow.bind_settings(_settings)", main)
        self.assertIn("_flow.bind_input(_input)", main)

    def test_quest_lifecycle_rides_the_legs(self):
        flow = _read("game/services/flow.gd")
        leg1 = flow[flow.index("func leg_title_to_hub("):
                    flow.index("func enter_character(")]
        self.assertIn("_quests.open_character(character_id)", leg1)
        leg2 = flow[flow.index("func leg_hub_to_dungeon("):
                    flow.index("func leg_next_floor(")]
        self.assertIn("_quests.note_delve_started()", leg2)
        leg5 = flow[flow.index("func leg_to_title("):
                    flow.index("func _run_leg(")]
        self.assertIn("_quests.close_character()", leg5)

    def test_character_choice_driver(self):
        flow = _read("game/services/flow.gd")
        self.assertIn("func enter_character(character_id: String)", flow)
        driver = flow[flow.index("func enter_character("):
                      flow.index("func leg_hub_to_dungeon(")]
        self.assertIn("leg_to_title()", driver)
        self.assertIn("leg_title_to_hub(character_id)", driver)


class TestHubHostsTheScreens(unittest.TestCase):
    def test_hub_scene_hosts_board_and_roster(self):
        scene = _read("game/spaces/hub.tscn")
        self.assertIn("menus/board_screen.tscn", scene)
        self.assertIn("menus/roster_screen.tscn", scene)
        hub = _read("game/spaces/hub.gd")
        self.assertIn("_board.setup(_flow, _loc, input, quests)", hub)
        self.assertIn("_roster_screen.setup(_flow, _loc, input, roster)", hub)

    def test_codemap_names_the_screens(self):
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-ui-menus-and-hud "))
        for name in ("board_screen", "roster_screen", "updates_screen"):
            self.assertIn(name, row, name)
        self.assertIn("| active |", row)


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
class TestHubScreensBehaviour(unittest.TestCase):
    def test_hub_screens_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/hub_screens_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB HUB SCREENS CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

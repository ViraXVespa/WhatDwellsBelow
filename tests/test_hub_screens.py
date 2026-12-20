"""Structural and behavioural checks for the hub screens.

The structural half guards the settled shape of
design/ui/menus-and-hud.md in code: the board and the roster
home are presentation over their services (their doors are the
only doors the screens call); no screen carries a literal
string; the delete is fronted by its slip; and flow hands the
spaces their services. The composed screens themselves — the
title, the hub, the board cycle, the roster — are driven as
scenes by the behavioural half, which runs
tests/hub_screens_check.gd under Godot (when a binary is
available).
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

    def test_delete_is_fronted_by_the_slip_with_danger(self):
        screen = _read("game/menus/roster_screen.gd")
        self.assertIn("_slip.show_slip(", screen)
        self.assertIn('_loc.text("menu.cancel"), true)', screen)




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

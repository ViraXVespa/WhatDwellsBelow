"""Tests for the input system (design/systems/input.md, CM-systems-input).

The bind table is the single home for bindings, and it lives in
GDScript — so the structural checks here pin the shapes the design
rests on from outside the game: the table file exists and declares
every settled action id exactly once, no other place names a bind
(project.godot's [input] section carries no game actions), every
action label key resolves in the source string table, and the
codemap row is active. The Godot tests (skipped when no Godot
binary is available) pin the runtime behaviour through
tests/input_service_check.gd: registration, the swap / refuse
collision law, collect/apply, layout migration, letter-fit,
prompts, capture, look mode, and profile-store persistence.
The set-swap ruling's tap/hold behaviour is proved separately
by tests/swap_input_check.gd (split out: the service check
sits at its caps baseline).
"""

import json
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TABLE = ROOT / "game" / "input" / "bind_table.gd"

# The settled action set: the demo's rows minus what the new doc
# ditched (web rows, the animation browser), with the design-inbox
# amendments on top (jump, use), and the fixed aim directions.
EXPECTED_ACTIONS = {
    "move_up", "move_down", "move_left", "move_right",
    "aim_left", "aim_right", "aim_up", "aim_down",
    "attack", "special", "jump", "use", "dash", "aim", "fire",
    "target_lock", "map_view", "inventory", "potion", "food",
    "look_mode", "pause", "tab_left", "tab_right",
    "gear_tip", "gear_drop", "crystal_zoom", "swap_sets",
}

DITCHED_ACTIONS = {
    "interact",  # renamed: Use, on X
    "attack_primary", "attack_special",  # the skeleton's interim names
    "anim_model_prev", "anim_model_next", "anim_idle", "anim_play",
    "anim_list_up", "anim_list_down", "anim_back",
    "weapon_1", "weapon_2", "weapon_3",
}


def _table_text():
    return TABLE.read_text(encoding="utf-8")


class TestBindTableShape(unittest.TestCase):
    def test_table_declares_each_settled_action_once(self):
        ids = re.findall(r'\{"id": "([a-z_0-9]+)"', _table_text())
        play = ids[: len(EXPECTED_ACTIONS)]
        self.assertEqual(sorted(play), sorted(EXPECTED_ACTIONS))
        self.assertEqual(len(play), len(set(play)), "action ids are unique")

    def test_ditched_actions_are_absent(self):
        text = _table_text()
        for action in DITCHED_ACTIONS:
            self.assertNotIn(f'"id": "{action}"', text, action)

    def test_project_godot_names_no_game_binds(self):
        # The table is the single home: project.godot's [input]
        # section must not declare game actions (the engine's
        # built-in ui_* actions are not declared there either).
        text = (ROOT / "project.godot").read_text(encoding="utf-8")
        section = text.split("[input]")[1].split("[")[0]
        self.assertNotIn('"events"', section)
        for action in EXPECTED_ACTIONS:
            self.assertNotIn(f"\n{action}=", section, action)

    def test_every_label_key_resolves_in_the_source_strings(self):
        labels = set(re.findall(r'"label": "(input\.[a-z_]+)"', _table_text()))
        table = json.loads((ROOT / "data" / "strings" / "en.json")
                           .read_text(encoding="utf-8"))
        self.assertEqual(len(labels), 24, "every listed row names a label key")
        for key in labels:
            self.assertIn(key, table, key)


class TestInputCodeShape(unittest.TestCase):
    def test_input_service_and_facades_exist(self):
        for path in ("game/services/input.gd",
                     "game/input/bind_table.gd", "game/input/binds.gd",
                     "game/input/bind_pool.gd", "game/input/bind_migrate.gd",
                     "game/input/letter_fit.gd", "game/input/pad.gd",
                     "game/input/prompts.gd", "game/input/look.gd",
                     "game/input/capture.gd"):
            self.assertTrue((ROOT / path).is_file(), path)

    def test_codemap_row_is_active(self):
        codemap = (ROOT / "design" / "codemap.md").read_text(encoding="utf-8")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-input "))
        self.assertIn("game/services/input.gd", row)
        self.assertIn("| active |", row)

    def test_input_layer_loads_nothing_above_it(self):
        # The layering rule (input.md): nothing under game/input/
        # reaches into spaces, services, or world code.
        for script in (ROOT / "game" / "input").glob("*.gd"):
            text = script.read_text(encoding="utf-8")
            for banned in ("game/spaces", "game/services", "game/dungeon",
                           "App.", "get_tree()"):
                self.assertNotIn(banned, text, f"{script.name}: {banned}")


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
class TestInputServiceBehaviour(unittest.TestCase):
    def test_input_service_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/input_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB INPUT CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_swap_input_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/swap_input_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB SWAP INPUT CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

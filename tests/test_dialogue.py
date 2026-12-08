"""Tests for the state-dependent dialogue runtime
(design/world/story-and-dialogue.md).

The structural half pins the settled shapes from outside
the game: the runtime contract lives in the dialogue
record module (closed condition vocabulary, trees holding
string keys only, the store shape), the fixtures ship in
their contract shape (the state-dependent Ikael desk tree,
the ERROR minimal tree, the ambient pool — every line key
they name exists in the source string table), the dialogue
domain store has its golden save and is registered in the
save suite's domain roster, the codemap row is active, and
the service's seams are present in code (the walk doors,
the condition fields, the flow lifecycle binding). The
Godot tests (skipped when no Godot binary is available)
pin the runtime behaviour through tests/dialogue_check.gd:
registration and its refusals, branching by flag / quest
state / recorded choice, noted events, the condition
vocabulary against the live services, the talk pools'
rotation, the golden load, character isolation, and the
presentation binding.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURES = ROOT / "tests" / "fixtures" / "dialogue" / "fixtures.json"
EN = ROOT / "data" / "strings" / "en.json"
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden" / "dialogue" / "v1.json"

CONDITION_FIELDS = {"flag", "choice", "quest_state", "quest_progress",
                    "skill_level", "deepest_floor", "visit_count"}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _fixtures():
    return json.loads(FIXTURES.read_text(encoding="utf-8"))


def _trees():
    return {t["id"]: t for t in _fixtures()["trees"]}


def _en():
    return json.loads(EN.read_text(encoding="utf-8"))


class TestDialogueFixtures(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in ("game/dialogue/dialogue_record.gd",
                    "game/services/dialogue.gd",
                    "game/menus/dialogue_box.gd"):
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_codemap_row_active(self):
        codemap = _read("design/codemap.md")
        row = next((line for line in codemap.splitlines()
                    if line.startswith("| CM-world-story-and-dialogue |")), "")
        self.assertTrue(row.endswith("| active |"), row)

    def test_fixture_trees_ship(self):
        self.assertEqual(set(_trees()), {"ikael-desk", "error-room"})
        pools = {p["id"]: p for p in _fixtures()["pools"]}
        self.assertEqual(set(pools), {"ikael-ambient"})
        self.assertEqual(pools["ikael-ambient"]["speaker"], "ikael")
        self.assertTrue(pools["ikael-ambient"]["once"])

    def test_error_tree_is_minimal(self):
        tree = _trees()["error-room"]
        self.assertEqual(tree["start"], "only")
        self.assertEqual(list(tree["nodes"]), ["only"])
        node = tree["nodes"]["only"]
        self.assertEqual(node["speaker"], "error")
        self.assertEqual(node["line"], "dialogue.error.line")
        self.assertNotIn("next", node)
        self.assertNotIn("choices", node)
        self.assertEqual(_en()["dialogue.error.line"], "I AM ERROR.")

    def test_trees_hold_keys_never_raw_text(self):
        en = _en()
        for tree in _trees().values():
            for node in tree["nodes"].values():
                self.assertIn(node["line"], en, node["line"])
                self.assertTrue(node["speaker"])
                for choice in node.get("choices", []):
                    self.assertIn(choice["line"], en, choice["line"])
                    self.assertIn(choice["to"], tree["nodes"])
                if "next" in node:
                    self.assertIn(node["next"], tree["nodes"])
                if "else" in node:
                    self.assertIn(node["else"], tree["nodes"])
        pool = _fixtures()["pools"][0]
        for key in pool["lines"] + [pool["once"]]:
            self.assertIn(key, en, key)

    def test_ikael_tree_is_state_dependent_in_shape(self):
        tree = _trees()["ikael-desk"]
        fields = set()
        for node in tree["nodes"].values():
            for condition in node.get("conditions", []):
                fields.add(condition["field"])
            for choice in node.get("choices", []):
                for condition in choice.get("conditions", []):
                    fields.add(condition["field"])
        # The fixture's branches turn on a flag and on quest
        # state, and a choice sets a flag.
        self.assertIn("flag", fields)
        self.assertIn("quest_state", fields)
        setters = [n for n in tree["nodes"].values() if n.get("set_flags")]
        self.assertTrue(setters)
        records = [c["record"] for n in tree["nodes"].values()
                   for c in n.get("choices", []) if c.get("record")]
        self.assertEqual(set(records),
                         {"ikael-greeted-politely", "ikael-greeted-rudely"})

    def test_conditions_stay_in_the_vocabulary(self):
        def walk_conditions(tree):
            for node in tree["nodes"].values():
                yield from node.get("conditions", [])
                for choice in node.get("choices", []):
                    yield from choice.get("conditions", [])
        for tree in _trees().values():
            for condition in walk_conditions(tree):
                self.assertIn(condition["field"], CONDITION_FIELDS)

    def test_golden_dialogue_save_shape(self):
        envelope = json.loads(GOLDEN.read_text(encoding="utf-8"))
        self.assertEqual(envelope["store"], "dialogue")
        data = envelope["data"]
        self.assertEqual(set(data), {"flags", "choices", "visits", "pools"})
        self.assertTrue(data["flags"]["met-ikael"])
        self.assertIn("ikael-greeted-politely", data["choices"])
        self.assertEqual(data["visits"]["error-room/only"], 1)
        self.assertEqual(data["pools"]["ikael-ambient"]["seen"], [0, 1])

    def test_systems_seams_present(self):
        service = _read("game/services/dialogue.gd")
        for seam in ("func register_tree(", "func register_pool(",
                     "func start(", "func current(", "func advance(",
                     "func choose(", "func talk(", "func evaluate(",
                     "func register_store(", "func open_character("):
            self.assertIn(seam, service)
        record = _read("game/dialogue/dialogue_record.gd")
        for seam in ("static func validate_tree(",
                     "static func validate_condition(",
                     "static func validate_pool(",
                     "static func validate_store(",
                     "static func unreachable_nodes("):
            self.assertIn(seam, record)
        flow = _read("game/services/flow.gd")
        self.assertIn("func bind_dialogue(", flow)
        main = _read("game/main.gd")
        self.assertIn("_dialogue_smoke", main)
        save_tests = _read("tests/test_save_system.py")
        self.assertIn('"dialogue"', save_tests)


def _godot_binary():
    candidates = [
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).exists():
            return candidate
    return None


GODOT = _godot_binary()


@unittest.skipIf(GODOT is None, "no Godot binary available")
class TestDialogueBehaviour(unittest.TestCase):
    def test_dialogue_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/dialogue_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB DIALOGUE CHECK OK", out.stdout)

    def test_boot_smoke_reports_dialogue(self):
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB DIALOGUE SMOKE OK", out.stdout)
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("data_problems=0", out.stdout)


if __name__ == "__main__":
    unittest.main()

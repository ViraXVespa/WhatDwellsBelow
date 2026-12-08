"""Tests for the story state + dialogue runtime
(design/world/story-and-dialogue.md; DepthDriver's
docs/design/interaction-history.md) — the redo of the
reverted PR #71 against DepthDriver's landed design
(PR #297): DepthDriver authors the vocabulary (interaction
kinds on relations), the progression-flag catalog and the
named compound conditions, exported on dd.data-export/1;
the game owns the interaction log, the flag values, and
the evaluator that walks the trees.

The structural half pins the settled shapes from outside
the game: the story and dialogue domain stores exist with
their golden saves (checksummed by test_save_system), the
export reader exposes the export's catalogs, the pinned
fixture carries the real condition the evaluator is proven
against, the hand-made dialogue fixture carries the
selection matrix, flow and main wire the services the way
the domain-store pattern settles, and the codemap row is
active. The Godot tests (skipped when no Godot binary is
available) pin the runtime behaviour through
tests/dialogue_check.gd: the evaluator's truth table over
the pinned condition, the doors' loud refusals, the golden
loads, the selection sequence end-to-end, the game keys
against the live services, and the dialogue box on flow's
modal stack — plus the boot smoke's dialogue section. Roadmap item 1.7
adds the authored-decisions adoption: the pinned fixture
gains an npc whose dialog section carries decisions/options
tables and a catalog condition built on the {picked:} leaf;
the checks prove the presentation, the pick recording (the
dialogue store's v2 shape, migrated from the v1 golden),
the picked condition turning on the pick, and the interim
chose: keys staying blind to authored picks.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PINNED = ROOT / "tests" / "fixtures" / "export-pinned"
FIXTURE = ROOT / "tests" / "fixtures" / "export-dialogue"


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _json(path):
    return json.loads(path.read_text(encoding="utf-8"))


class TestDialogueShape(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in ("game/services/story.gd",
                    "game/services/dialogue.gd",
                    "game/menus/dialogue_box.gd",
                    "tests/dialogue_check.gd",
                    "tests/fixtures/saves/golden/story/v1.json",
                    "tests/fixtures/saves/golden/dialogue/v1.json",
                    "tests/fixtures/saves/golden/dialogue/v2.json",
                    "tests/fixtures/export-pinned/npc/pin-check-keeper.json",
                    "tests/fixtures/export-dialogue/index.json",
                    "tests/fixtures/export-dialogue/data.json",
                    "tests/fixtures/export-dialogue/npc/fixture-keeper.json",
                    "tests/fixtures/export-dialogue/npc/fixture-silent.json"):
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_story_service_is_the_facts_owner(self):
        story = _read("game/services/story.gd")
        self.assertIn('const STORE_ID := "story"', story)
        self.assertIn("func register_store(", story)
        # The doors: flags, stages, the interaction log.
        for door in ("func set_flag(", "func clear_flag(",
                     "func advance_stage(", "func record_interaction(",
                     "func interaction_tally("):
            self.assertIn(door, story)
        # The evaluator and the game-key registry.
        for seam in ("func evaluate_key(", "func evaluate_tree(",
                     "func register_game_key(",
                     "func register_game_key_family(",
                     "func load_catalogs("):
            self.assertIn(seam, story)
        # The built-in families ride the live services.
        self.assertIn('"skill:"', story)
        self.assertIn('"quest:"', story)
        self.assertIn('"quest-progress:"', story)
        self.assertIn('"deepest-floor"', story)

    def test_dialogue_service_is_the_runtime(self):
        dialogue = _read("game/services/dialogue.gd")
        self.assertIn('const STORE_ID := "dialogue"', dialogue)
        self.assertIn("const STORE_VERSION := 2", dialogue)
        self.assertIn("func register_store(", dialogue)
        for seam in ("func talk(", "func advance(", "func current(",
                     "func record_choice(", "func chose(",
                     "func visit_count(", "func lines_for(",
                     "func text_key_for("):
            self.assertIn(seam, dialogue)
        # Its own game keys register on the story service.
        self.assertIn('"chose:"', dialogue)
        self.assertIn('"visits:"', dialogue)
        # The junction: a line's text key is derived, and the
        # authored source text is never the displayed text.
        self.assertIn('"subject.%s.dialog.%s"', dialogue)
        # Roadmap 1.7: the authored-decisions doors — the
        # tables read from the dialog section, the pick, the
        # recorded facts, and the v1 -> v2 migration that
        # reshaped the store's flat choices into pick records.
        for seam in ("func decisions_for(", "func pick(",
                     "func has_picked(", "func recorded_picks(",
                     "func option_text_key_for(",
                     "func _picked_fact(", "func _migrate_v1_to_v2(",
                     "func _record_pick("):
            self.assertIn(seam, dialogue)
        self.assertIn('return {"picks": [], "visits": {}, "pools": {}}',
                      dialogue)
        self.assertIn('"subject.%s.dialog.%s.%s"', dialogue)

    def test_reader_exposes_the_catalogs(self):
        reader = _read("game/services/export_reader.gd")
        for seam in ("func flags(", "func conditions(", "func relations(",
                     "FIXTURE_DIALOGUE_DIR"):
            self.assertIn(seam, reader)

    def test_pinned_fixture_carries_the_real_condition(self):
        # The evaluator's first test target is a real
        # DepthDriver export (PR #80), not a game-side
        # invention: its condition walks every leaf shape.
        data = _json(PINNED / "data.json")
        self.assertEqual(data["schema"], "dd.data-export/1")
        flags = {f["id"]: f for f in data["flags"]}
        self.assertIn("pin-check-plain", flags)
        self.assertEqual(flags["pin-check-quest"]["stages"],
                         ["started", "advanced", "done"])
        conditions = {c["id"]: c for c in data["conditions"]}
        gate = conditions["pin-check-gate"]
        leaves = gate["all"]
        self.assertIn({"flag": "pin-check-quest", "stage": "advanced"},
                      leaves)
        history = [leaf for leaf in leaves if "history" in leaf]
        self.assertEqual(len(history), 1)
        self.assertEqual(history[0]["history"]["rel"], "wards")
        self.assertEqual(history[0]["history"]["interaction"], "lit")
        any_leaf = [leaf for leaf in leaves if "any" in leaf]
        self.assertEqual(len(any_leaf), 1)
        self.assertIn({"key": "pin-check-game-key"}, any_leaf[0]["any"])
        self.assertIn({"not": {"flag": "pin-check-plain"}},
                      any_leaf[0]["any"])
        relations = {r["id"]: r for r in data["relations"]}
        self.assertIn("lit", relations["wards"]["interactions"])
        # Roadmap 1.7: the pinned fixture also carries the
        # warded condition (the history leaf the gated option
        # tests) and the picked condition — a bare {picked:}
        # leaf naming the keeper's decision and option.
        self.assertEqual(conditions["pin-check-warded"],
                         {"id": "pin-check-warded",
                          "history": {"rel": "wards",
                                      "interaction": "watched",
                                      "from": "decoration/pin-check-lantern",
                                      "to": "item/pin-check-token"}})
        self.assertEqual(conditions["pin-check-picked"],
                         {"id": "pin-check-picked",
                          "picked": {"subject": "npc/pin-check-keeper",
                                     "decision": "tend-the-lantern",
                                     "option": "light-it"}})

    def test_pinned_fixture_carries_the_keeper_decision(self):
        # The keeper subject (roadmap 1.7): its dialog section
        # carries the lines list plus the decisions/options
        # tables the runtime consumes; the lifted `dialog`
        # key stays the lines list.
        keeper = _json(PINNED / "npc" / "pin-check-keeper.json")
        self.assertEqual([row["key"] for row in keeper["dialog"]],
                         ["pitch"])
        dialog = keeper["sections"]["dialog"]["data"]
        self.assertEqual(dialog["decisions"],
                         [{"id": "tend-the-lantern", "after": "pitch"}])
        options = dialog["options"]
        self.assertEqual([row["id"] for row in options],
                         ["light-it", "leave-it", "douse-it"])
        self.assertTrue(all(row["decision"] == "tend-the-lantern"
                            for row in options))
        light_it = options[0]
        self.assertEqual(light_it["check"],
                         {"what": "mining", "threshold": 2})
        self.assertEqual(light_it["consequence"], "oath")
        self.assertEqual(options[2]["when"], "pin-check-warded")

    def test_dialogue_fixture_carries_the_selection_matrix(self):
        keeper = _json(FIXTURE / "npc" / "fixture-keeper.json")
        lines = keeper["dialog"]
        self.assertEqual(len(lines), 6)
        by_key = {row["key"]: row for row in lines
                  if isinstance(row, dict)}
        self.assertEqual(by_key["gate-line"]["when"], "keeper-gate")
        self.assertEqual(by_key["craft-line"]["when"], "skill:mining>=2")
        self.assertTrue(by_key["first-words"]["once"])
        self.assertIn("fixture-keeper.loose-line", lines)
        silent = _json(FIXTURE / "npc" / "fixture-silent.json")
        self.assertEqual(silent["dialog"], [])
        data = _json(FIXTURE / "data.json")
        conditions = {c["id"]: c for c in data["conditions"]}
        self.assertIn("keeper-gate", conditions)
        flags = {f["id"]: f for f in data["flags"]}
        self.assertEqual(flags["keeper-quest"]["stages"],
                         ["started", "advanced", "done"])

    def test_flow_and_main_wire_the_services(self):
        flow = _read("game/services/flow.gd")
        main = _read("game/main.gd")
        for bind in ("bind_story(", "bind_dialogue("):
            self.assertIn("func %s" % bind, flow)
            self.assertIn("_flow.%s" % bind, main)
        self.assertIn("StoryService.new()", main)
        self.assertIn("DialogueService.new()", main)
        self.assertIn("DialogueBox.new()", main)
        self.assertIn("_story.bind_reader(_export_reader)", main)
        self.assertIn("_dialogue.bind_story(_story)", main)

    def test_dialogue_box_is_a_modal_surface(self):
        box = _read("game/menus/dialogue_box.gd")
        self.assertIn('const MODAL_ID := "dialogue"', box)
        self.assertIn("push_modal(MODAL_ID, self)", box)
        # Roadmap 1.7: the box takes a presented decision's
        # pick through its own door.
        self.assertIn("func choose(", box)
        self.assertIn("dialogue.chrome.continue",
                      _read("data/strings/en.json"))

    def test_codemap_row_is_active(self):
        codemap = _read("design/codemap.md")
        row = [line for line in codemap.splitlines()
               if line.startswith("| CM-world-story-and-dialogue |")]
        self.assertEqual(len(row), 1)
        self.assertIn("active", row[0])
        for path in ("game/services/story.gd",
                     "game/services/dialogue.gd",
                     "game/menus/dialogue_box.gd"):
            self.assertIn(path, row[0])

    def test_no_autoload_state_hub(self):
        project = _read("project.godot")
        self.assertNotIn("[autoload]", project)


def _godot_binary():
    for candidate in (
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ):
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

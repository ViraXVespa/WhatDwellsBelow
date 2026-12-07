"""Structural and behavioural checks for the run-end recap.

The structural half guards the settled shape of
design/ui/menus-and-hud.md's recap sequence in code: the recap is
a screen owned by flow's run-end leg (not a space, not a child of
a hub node), resolution is wired into the leg's save seam ahead
of the campaign save, and every recap string lives in the string
tables. The behavioural half runs tests/recap_check.gd under
Godot (when a binary is available): exactly-once resolution per
ending, the resolved state as the persisted state, the recap
rendering the resolver's own figures, and the screen's drain /
dismissal discipline.
"""

import json
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestRecapShape(unittest.TestCase):
    def test_recap_screen_exists_and_is_flow_owned(self):
        self.assertTrue((ROOT / "game" / "ui" / "recap.gd").is_file())
        recap = _read("game/ui/recap.gd")
        self.assertIn("class_name RecapScreen", recap)
        self.assertIn("extends CanvasLayer", recap)
        flow = _read("game/services/flow.gd")
        # Flow builds the screen and registers it on the modal
        # stack — the recap presents through the leg machinery,
        # never around it.
        self.assertIn("RecapScreen.new()", flow)
        self.assertIn("push_modal(RecapScreen.MODAL_ID", flow)
        self.assertIn("signal recap_presented", flow)

    def test_resolution_is_wired_into_the_run_end_seam(self):
        flow = _read("game/services/flow.gd")
        # Resolution is called inside leg_run_end, ahead of the
        # campaign save in the same seam — the persisted state is
        # the resolved state.
        leg = flow[flow.index("func leg_run_end("):flow.index("func _present_recap(")]
        self.assertIn("resolve_run(outcome)", leg)
        self.assertLess(leg.index("resolve_run(outcome)"),
                        leg.index("save_campaign(_save)"))
        # The rollback never resurrects resolved XP.
        self.assertIn("restored.erase(ProgressionService.PENDING_KEY)", leg)
        # The quest service's run-end door is called at the seam.
        # (Its other doors were out of this PR's scope; the
        # hub-screens work has since wired them at their own
        # seams — open at character choice, started at descent —
        # which test_hub_screens.py pins.)
        self.assertIn("note_delve_ended()", leg)
        self.assertIn("_quests.open_character(character_id)", flow)
        self.assertIn("note_delve_started()", flow)

    def test_progression_lifecycle_rides_the_session(self):
        flow = _read("game/services/flow.gd")
        self.assertIn("func bind_progression(", flow)
        self.assertIn("_progression.open_character(character_id)", flow)
        self.assertIn("_progression.attach_session(_session)", flow)
        self.assertIn("_progression.close_character()", flow)
        main = _read("game/main.gd")
        self.assertIn("_flow.bind_progression(_progression)", main)
        self.assertIn("_flow.bind_quests(_quests)", main)

    def test_no_literal_strings_in_the_recap(self):
        recap = _read("game/ui/recap.gd")
        # Every player-visible string comes through the loc door:
        # the only direct text assignments are empty strings.
        self.assertIn('_loc.text("recap.', recap)
        self.assertIn('_loc.text("track." + track.replace("-", "_"))', recap)
        for literal in re.findall(r'\.text = "([^"]*)"', recap):
            self.assertEqual(literal, "",
                             "a literal string assigned in recap.gd")

    def test_recap_strings_exist_in_the_source_table(self):
        table = json.loads((ROOT / "data" / "strings" / "en.json")
                           .read_text(encoding="utf-8"))
        for key in ("recap.end_line", "recap.end_extracted",
                    "recap.end_death", "recap.end_dispel",
                    "recap.extracted_note", "recap.fragment_note",
                    "recap.draining", "recap.locked_in",
                    "recap.row_draining", "recap.earned_kept",
                    "recap.earned_kept_lost", "recap.new_total",
                    "recap.level_up_suffix", "recap.extracted_line",
                    "recap.gold_bit", "recap.title_extracted",
                    "recap.title_dispel", "recap.title_deep",
                    "recap.title_default", "recap.locked_floor1_line",
                    "menu.continue"):
            self.assertIn(key, table, key)
        # The locked line is locked: verbatim from overview.md.
        self.assertEqual(table["recap.locked_floor1_line"],
                         "They lived just to die. What a waste.")
        # A display name for every track the framework knows.
        progression = json.loads((ROOT / "data" / "sets" / "progression.json")
                                 .read_text(encoding="utf-8"))
        tracks = ["fishing", "woodcutting", "mining", "foraging",
                  "crafting", "smithing", "cooking", "alchemy",
                  "farming", "strength", "magic", "ranged", "defense",
                  "hitpoints"] + list(progression["weapon_styles"])
        for track in tracks:
            # Key segments follow the string layer's discipline
            # ([a-z0-9_]): a hyphenated track id keys with
            # underscores.
            self.assertIn("track." + track.replace("-", "_"), table, track)

    def test_codemap_row_is_active(self):
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-ui-menus-and-hud "))
        self.assertIn("game/ui/recap.gd", row)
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
class TestRecapBehaviour(unittest.TestCase):
    def test_recap_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/recap_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB RECAP CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

"""Structural and behavioural checks for the character roster.

The structural half guards the settled shape of
design/ui/character-creation.md's flow family in code: the roster
is profile-level plumbing over the save service (create / list /
select / delete), selection opens the campaign session through
the flow layer's lifecycle, and no autoload has appeared. The
behavioural half runs tests/roster_service_check.gd under Godot
(when a binary is available): round-trips through real stores,
record validation, suggested names, no aliasing between two
characters' campaigns, deletion discipline, deletion freeing the
slot for reuse (a whole-root residue scan plus create → delete →
recreate cycles retaking the same ids), and the below-floor
refusal surfacing at selection.
"""

import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestRosterShape(unittest.TestCase):
    def test_roster_service_exists_and_is_a_service(self):
        roster = _read("game/services/roster.gd")
        self.assertIn("class_name RosterService", roster)
        self.assertIn("extends RefCounted", roster)
        for operation in ("func create_character(", "func characters(",
                          "func select_character(", "func delete_character(",
                          "func suggest_name(", "func validate_record("):
            self.assertIn(operation, roster, operation)

    def test_roster_works_through_the_save_service(self):
        # The roster keeps no store of its own: characters are
        # enumerated and persisted through the save service, and
        # file removal is the save service's mechanics.
        roster = _read("game/services/roster.gd")
        self.assertIn("list_characters()", roster)
        self.assertIn('save_store("character"', roster)
        self.assertIn("delete_character_data(", roster)
        save = _read("game/services/save.gd")
        self.assertIn("func delete_character_data(", save)

    def test_selection_opens_the_campaign_session_lifecycle(self):
        # PR #38's lifecycle entry is the one selection door; the
        # refusal is surfaced from the save service, not reworded.
        roster = _read("game/services/roster.gd")
        self.assertIn("CampaignSession.open(", roster)
        self.assertIn("refusal_message(", roster)

    def test_composer_constructs_and_binds_the_roster(self):
        main = _read("game/main.gd")
        self.assertIn("RosterService.new()", main)
        self.assertIn("_roster.bind(_save, _game_data)", main)

    def test_no_autoload_state_hub(self):
        self.assertNotIn("[autoload]", _read("project.godot"))

    def test_slot_freeing_cycle_is_checked(self):
        # The create → delete → recreate proof lives in the
        # behavioural check script; guard its presence so the
        # slot-freeing property cannot silently lose its test.
        check = _read("tests/roster_service_check.gd")
        self.assertIn("_deletion_frees_the_slot", check)
        self.assertIn("_residue_of", check)

    def test_codemap_names_the_roster(self):
        codemap = _read("design/codemap.md")
        self.assertIn("CM-ui-character-creation", codemap)
        self.assertIn("game/services/roster.gd", codemap)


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
class TestRosterBehaviour(unittest.TestCase):
    def test_roster_service_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/roster_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB ROSTER CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

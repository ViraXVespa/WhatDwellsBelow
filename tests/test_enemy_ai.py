"""Tests for the enemy behaviour primitives library
(design/systems/enemy-ai.md, CM-systems-enemy-ai).

The structural half pins the settled shapes from outside the
game: the library's files exist under game/enemies/, the
codemap row is active, the behaviour block's primitive and
role vocabularies in code are exactly the doc's (six roles;
Summoner is not one of them), the enemy_tuning set carries the
ecology's caps/budget/placement discipline and pack templates
whose slots name only settled roles, and the one-shot guard is
present as a named seam in the damage path. The Godot tests
(skipped when no Godot binary is available) pin the runtime
behaviour through tests/enemy_ai_check.gd: the aggro/hunt/
leash contract, the telegraph law per family, poise/stagger,
the flee event, the spawn ecology's caps and budgets, the
boss ritual, the death sequence, and the dummy's contract.
"""

import json
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TUNING = ROOT / "data" / "sets" / "enemy_tuning.json"

ROLES = {"bruiser", "tank", "ranged", "mage", "support", "skirmisher"}
PRIMITIVES = {"wander", "chase", "kite", "hold_and_cast", "melee_strike",
              "lunge", "volley", "cast", "flee_for_reinforcements", "summon"}
LIBRARY_FILES = {
    "game/enemies/behaviour_block.gd",
    "game/enemies/floor_grid.gd",
    "game/enemies/enemy_body.gd",
    "game/enemies/enemy_brain.gd",
    "game/enemies/encounter_group.gd",
    "game/enemies/spawn_ecology.gd",
    "game/enemies/boss_encounter.gd",
    "game/enemies/training_dummy.gd",
    "game/enemies/one_shot_guard.gd",
}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _gdscript_string_array(source, const_name):
    match = re.search(
        rf"const {const_name}: Array\[String\] = \[(.*?)\]", source, re.S)
    if match is None:
        match = re.search(rf"const {const_name} := \[(.*?)\]", source, re.S)
    if match is None:
        # Multi-line array literal without an explicit type.
        match = re.search(rf"const {const_name}: Array\[String\] = \[(.*?)\]",
                          source, re.S)
    assert match is not None, const_name
    return set(re.findall(r'"([^"]+)"', match.group(1)))


class TestEnemyLibraryShape(unittest.TestCase):
    def test_library_files_exist_and_codemap_row_is_active(self):
        for rel in LIBRARY_FILES:
            self.assertTrue((ROOT / rel).is_file(), rel)
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-enemy-ai "))
        self.assertIn("game/enemies/", row)
        self.assertIn("active", row)

    def test_block_vocabulary_is_the_docs(self):
        source = _read("game/enemies/behaviour_block.gd")
        self.assertEqual(_gdscript_string_array(source, "ROLES"), ROLES)
        self.assertEqual(_gdscript_string_array(source, "PRIMITIVES"),
                         PRIMITIVES)
        self.assertNotIn("summoner", ROLES)

    def test_damage_path_runs_through_the_one_shot_guard(self):
        body = _read("game/enemies/enemy_body.gd")
        self.assertIn("OneShotGuard.adjust_damage", body)
        guard = _read("game/enemies/one_shot_guard.gd")
        self.assertIn("deferred", guard)

    def test_tuning_set_carries_the_ecology_discipline(self):
        tuning = json.loads(TUNING.read_text(encoding="utf-8"))
        self.assertEqual(tuning["schema_version"], 1)
        for cap in ("max_active_enemies", "ambushes_per_floor",
                    "pressure_waves_per_floor", "flee_events_per_floor",
                    "reinforcements_per_flee", "summons_per_encounter"):
            self.assertIn(cap, tuning["caps"], cap)
            self.assertGreaterEqual(tuning["caps"][cap], 0, cap)
        self.assertGreaterEqual(tuning["caps"]["max_active_enemies"], 1)
        # The budget's composition is the contract: room kills
        # plus capped ambushes plus capped pressure waves.
        self.assertEqual(set(tuning["xp_budget"]),
                         {"room", "ambush", "pressure"})
        templates = tuning["pack_templates"]
        self.assertTrue(templates)
        ids = [t["id"] for t in templates]
        self.assertEqual(len(ids), len(set(ids)))
        for template in templates:
            self.assertTrue(template["slots"], template["id"])
            for slot in template["slots"]:
                self.assertIn(slot, ROLES, template["id"])

    def test_game_data_mirrors_the_tuning_shape(self):
        source = _read("game/services/game_data.gd")
        self.assertIn("_check_enemy_tuning_shape", source)
        self.assertIn('"enemy_tuning"', source)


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
class TestEnemyBehaviour(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)

    def test_enemy_ai_check_script(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/enemy_ai_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB ENEMY CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_boot_smoke_stays_green(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB BOOT OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertIn("data_problems=0", result.stdout)


if __name__ == "__main__":
    unittest.main()

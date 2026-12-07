"""Tests for player combat (design/systems/combat.md,
CM-systems-combat).

The structural half pins the settled shapes from outside the
game: the combat core's files exist under game/combat/, the
codemap row is active, the combat set carries attack
definitions for all nine weapon/off-hand types (a primary for
every main hand and none for an off-hand, at least one special
each, specials costing mana with the doc's shared windup),
every starting configuration's pieces resolve to definitions,
and the core's seams are present in code (the texel sampling,
the swap rule's doors, the progression grant calls, the hub
practice yard hosting the core at the hub dummy). The Godot
tests (skipped when no Godot binary is available) pin the
runtime behaviour through tests/combat_check.gd: mana and
cooldown law, the swap rule, dash i-frames, hit-stop and
knockback, the XP pairings, the texel model, and the death
paths.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COMBAT_SET = ROOT / "data" / "sets" / "combat.json"
CONFIGURATIONS = ROOT / "data" / "sets" / "starting_configurations.json"

MAIN_TYPES = {"great-axe", "greatstaff", "longbow", "sword", "wand", "shortbow"}
OFF_HAND_TYPES = {"shield", "tome", "quiver"}
ATTACK_KINDS = {"melee_arc", "projectile", "area", "lunge"}
CORE_FILES = {
    "game/combat/player_combat.gd",
    "game/combat/weapon_attacks.gd",
    "game/combat/texel_hit.gd",
    "game/services/combat.gd",
    "game/spaces/practice_yard.gd",
}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestCombatShape(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in CORE_FILES:
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_codemap_row_active(self):
        codemap = _read("design/codemap.md")
        row = next((line for line in codemap.splitlines()
                    if line.startswith("| CM-systems-combat |")), "")
        self.assertTrue(row.endswith("| active |"), row)
        self.assertIn("design/systems/combat.md", row)

    def test_attack_definitions_cover_the_nine_types(self):
        weapons = json.loads(COMBAT_SET.read_text())["weapons"]
        self.assertEqual(set(weapons), MAIN_TYPES | OFF_HAND_TYPES)
        for weapon_type in MAIN_TYPES:
            self.assertIn("primary", weapons[weapon_type], weapon_type)
        for weapon_type in OFF_HAND_TYPES:
            self.assertNotIn("primary", weapons[weapon_type], weapon_type)
        for weapon_type, entry in weapons.items():
            self.assertGreaterEqual(len(entry["specials"]), 1, weapon_type)
            for special in entry["specials"]:
                self.assertIn(special["kind"], ATTACK_KINDS, special["id"])
                self.assertGreater(special["mana_cost"], 0, special["id"])
                self.assertGreater(special["cooldown_seconds"], 0, special["id"])
                self.assertTrue(special["name_key"].startswith("ability."),
                                special["id"])
            primary = entry.get("primary")
            if primary is not None:
                self.assertIn(primary["kind"], ATTACK_KINDS, weapon_type)
                self.assertNotIn("mana_cost", primary, weapon_type)

    def test_special_ids_unique(self):
        weapons = json.loads(COMBAT_SET.read_text())["weapons"]
        ids = [s["id"] for entry in weapons.values() for s in entry["specials"]]
        self.assertEqual(len(ids), len(set(ids)))

    def test_configurations_resolve_to_definitions(self):
        weapons = json.loads(COMBAT_SET.read_text())["weapons"]
        configs = json.loads(CONFIGURATIONS.read_text())["configurations"]
        self.assertEqual(len(configs), 6)
        for config in configs:
            for piece in config["pieces"]:
                self.assertIn(piece, weapons, config["id"])

    def test_player_tuning_carries_the_demo_terms(self):
        player = json.loads(COMBAT_SET.read_text())["player"]
        self.assertEqual(player["mana_max"], 100)
        self.assertEqual(player["adrenaline"]["kills"], 4)
        self.assertAlmostEqual(player["adrenaline"]["window_seconds"], 4.5)
        self.assertAlmostEqual(player["dash_duration"], 0.28)
        self.assertAlmostEqual(player["hitstop_seconds"], 0.055)

    def test_core_seams_present(self):
        core = _read("game/combat/player_combat.gd")
        for seam in ("func take_strike(", "func request_equip(",
                     "func note_pause_closed()", "func world_dt(",
                     "grant_weapon_use", "grant_kill", "hit_test"):
            self.assertIn(seam, core)
        service = _read("game/services/combat.gd")
        self.assertIn("starting_configuration", service)
        yard = _read("game/spaces/practice_yard.gd")
        self.assertIn("TrainingDummy", yard)
        self.assertIn("strike_released", yard)

    def test_ability_strings_exist(self):
        strings = json.loads((ROOT / "data" / "strings" / "en.json").read_text())
        weapons = json.loads(COMBAT_SET.read_text())["weapons"]
        for entry in weapons.values():
            for special in entry["specials"]:
                self.assertIn(special["name_key"], strings, special["id"])
        for key in ("menu.abilities.equipped", "menu.abilities.pending",
                    "menu.abilities.on_cooldown", "menu.abilities.swap_refused",
                    "menu.abilities.mana_cost", "menu.abilities.primary_tag",
                    "hub.dummy"):
            self.assertIn(key, strings)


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
class TestCombatBehaviour(unittest.TestCase):
    def test_combat_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/combat_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB COMBAT CHECK OK", out.stdout)

    def test_boot_smoke_reports_combat(self):
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB COMBAT SMOKE OK", out.stdout)
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("data_problems=0", out.stdout)


if __name__ == "__main__":
    unittest.main()

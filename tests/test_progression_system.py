"""Structural and behavioural checks for the progression framework.

The structural half guards the settled shape of
design/systems/progression.md in code: the framework's numbers
live in the progression named set (not literals), the service and
the pure curve leaf exist, the progression domain store is
registered with the save service, the composer constructs the
service, and no autoload has appeared. The behavioural half runs
tests/progression_service_check.gd under Godot (when a binary is
available): curve math, paired grants, the Combat Level
calibration, the venue rule, run-end resolution, resumable
pending XP, and the stat layer.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _load_set(name):
    return json.loads((ROOT / "data" / "sets" / f"{name}.json")
                      .read_text(encoding="utf-8"))


class TestProgressionDataSet(unittest.TestCase):
    def test_the_set_carries_the_settled_numbers(self):
        data = _load_set("progression")
        # The demo's curve (its balance values): the first step
        # costs 100 and the requirement doubles every 14 levels.
        self.assertEqual(data["curve"]["xp_unit"], 100)
        self.assertEqual(data["curve"]["double_every_levels"], 14)
        # Death or Dispel keep a 20% fragment; extraction (the
        # resolution's keep-all case) is the service's rule, not
        # a second number here.
        self.assertEqual(data["run_end_keep_fraction"], 0.2)
        # The demo's flat kill bonus.
        self.assertEqual(data["kill_bonus_xp"],
                         {"hitpoints": 11, "defense": 11})
        # Venue rates exist for both venues (the venue rule is
        # settled; the rates themselves are tuning data).
        self.assertGreater(data["venue_rates"]["hub"], 0)
        self.assertGreater(data["venue_rates"]["dungeon"], 0)

    def test_the_pairing_table_matches_the_doc(self):
        table = _load_set("progression")["weapon_styles"]
        self.assertEqual(set(table), {"great-axe", "sword",
                                      "greatstaff", "wand",
                                      "longbow", "shortbow"})
        for weapon, style in (("great-axe", "strength"),
                              ("sword", "strength"),
                              ("greatstaff", "magic"),
                              ("wand", "magic"),
                              ("longbow", "ranged"),
                              ("shortbow", "ranged")):
            self.assertEqual(table[weapon]["style"], style, weapon)
            # Basic attacks pair with the style — except the
            # greatstaff, whose melee feeds Strength, as the
            # demo's staff did (progression.md).
            expected = "strength" if weapon == "greatstaff" else style
            self.assertEqual(table[weapon]["attack_partner"], expected,
                             weapon)

    def test_the_data_layer_validates_clean(self):
        result = subprocess.run(
            ["python3", str(ROOT / "tools" / "validate_data.py")],
            capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


class TestProgressionShape(unittest.TestCase):
    def test_framework_files_exist(self):
        for rel in ("game/services/progression.gd",
                    "game/progression/xp_curve.gd",
                    "data/sets/progression.json",
                    "data/sets/progression.schema.json"):
            self.assertTrue((ROOT / rel).is_file(), rel)

    def test_no_autoload_state_hub(self):
        self.assertNotIn("[autoload]", _read("project.godot"))

    def test_composer_constructs_and_binds_the_service(self):
        main = _read("game/main.gd")
        self.assertIn("ProgressionService.new()", main)
        self.assertIn("_progression.bind(_save, _game_data)", main)

    def test_the_domain_store_is_registered(self):
        service = _read("game/services/progression.gd")
        self.assertIn('STORE_ID := "progression"', service)
        self.assertIn("register_store(STORE_ID", service)
        self.assertIn("SaveService.SCOPE_CHARACTER", service)

    def test_the_landscape_has_no_umbrella(self):
        service = _read("game/services/progression.gd")
        for skill in ("fishing", "woodcutting", "mining", "foraging",
                      "crafting", "smithing", "cooking", "alchemy",
                      "farming"):
            self.assertIn('"%s"' % skill, service, skill)
        for skill in ("strength", "magic", "ranged", "defense",
                      "hitpoints"):
            self.assertIn('"%s"' % skill, service, skill)

    def test_pending_run_xp_lives_in_run_state(self):
        service = _read("game/services/progression.gd")
        self.assertIn('PENDING_KEY := "progression_run_xp"', service)
        self.assertIn("func attach_session(", service)
        self.assertIn("func resolve_run(", service)

    def test_deepest_floor_record_and_outlevelling_surface(self):
        # The quest generator's guardian gate consumes two
        # progression facts: the deepest-floor record (a store
        # field, additive-with-default so the store stays v1)
        # and the out-levelling determination over caller-supplied
        # biome spans.
        service = _read("game/services/progression.gd")
        self.assertIn('"deepest_floor": 0', service)
        self.assertIn("func note_floor_reached(", service)
        self.assertIn("func deepest_floor(", service)
        self.assertIn("func outlevelled_biomes(", service)

    def test_codemap_row_is_active(self):
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-progression "))
        self.assertIn("game/services/progression.gd", row)
        self.assertIn("game/progression/xp_curve.gd", row)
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
class TestProgressionServiceBehaviour(unittest.TestCase):
    def test_progression_service_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/progression_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB PROGRESSION CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

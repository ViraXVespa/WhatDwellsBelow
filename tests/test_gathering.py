"""Tests for the gathering node mechanics (design/systems/
skills.md and the four gathering skill docs — fishing.md,
woodcutting.md, mining.md, foraging.md).

The structural half pins the settled shapes from outside the
game: the gathering set carries one fixture family per
gathering skill in the settled shapes (hit families with the
demo's mining/woodcutting reference numbers, the fishing catch
table quality-weighted and grade-gated, the forage patch), the
shared rate profile and the depth grade bands, the settled
tool+kit pairings, the codemap rows active, and the mechanics'
seams present in code (the loadout lock and its skill gate,
the three work doors, the material landing, the quest note).
The Godot tests (skipped when no Godot binary is available)
pin the runtime behaviour through tests/gathering_check.gd:
per-hit yields and depletion, the secondary rate, tool-family
and skill-gate refusals, XP at track and venue, the catch
distribution, the full-bag refusal, AT RISK tagging, and the
quest note landing.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GATHERING_SET = ROOT / "data" / "sets" / "gathering.json"

SKILLS = {"fishing", "woodcutting", "mining", "foraging"}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _set():
    return json.loads(GATHERING_SET.read_text())


class TestGatheringShape(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in ("game/gathering/gather_node.gd",
                    "game/services/gathering.gd",
                    "data/sets/gathering.schema.json"):
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_codemap_rows_active(self):
        codemap = _read("design/codemap.md")
        for row_id in ("CM-systems-skills-fishing", "CM-systems-woodcutting",
                       "CM-systems-mining", "CM-systems-skills-foraging"):
            row = next((line for line in codemap.splitlines()
                        if line.startswith("| %s |" % row_id)), "")
            self.assertTrue(row.endswith("| active |"), row)

    def test_one_fixture_family_per_skill(self):
        families = _set()["families"]
        self.assertEqual({f["skill"] for f in families.values()}, SKILLS)
        for family_id, family in families.items():
            self.assertIn(family["mechanic"], ("hits", "cast", "harvest"),
                          family_id)
            self.assertGreater(family["interval_seconds"], 0, family_id)

    def test_demo_reference_numbers_carried(self):
        families = _set()["families"]
        mining = next(f for f in families.values() if f["skill"] == "mining")
        self.assertEqual(mining["hits"], 4)
        self.assertAlmostEqual(mining["interval_seconds"], 2.4)
        self.assertAlmostEqual(mining["yield_chance"], 0.65)
        wood = next(f for f in families.values() if f["skill"] == "woodcutting")
        self.assertEqual(wood["hits"], 8)
        self.assertAlmostEqual(wood["interval_seconds"], 1.2)
        self.assertAlmostEqual(wood["yield_chance"], 0.32)

    def test_yield_rows_grade_ascending_with_secondaries(self):
        for family_id, family in _set()["families"].items():
            if family["mechanic"] == "cast":
                continue
            grades = [row["grade"] for row in family["yields"]]
            self.assertEqual(grades, sorted(grades), family_id)
            self.assertEqual(grades[0], 1, family_id)
            for row in family["yields"]:
                self.assertGreaterEqual(row["primary_count"], 1, family_id)
                self.assertGreater(row["secondary_chance"], 0, family_id)
                self.assertLess(row["secondary_chance"], 0.5, family_id)

    def test_roots_dual_sourced(self):
        families = _set()["families"]
        wood = next(f for f in families.values() if f["skill"] == "woodcutting")
        forage = next(f for f in families.values() if f["skill"] == "foraging")
        self.assertEqual({r["secondary"] for r in wood["yields"]}, {"root"})
        self.assertEqual({r["secondary"] for r in forage["yields"]}, {"root"})

    def test_fishing_catch_table_weighted_and_grade_gated(self):
        pool = next(f for f in _set()["families"].values()
                    if f["skill"] == "fishing")
        table = pool["catch_table"]
        weights = [row["weight"] for row in table]
        self.assertEqual(weights, sorted(weights, reverse=True))
        self.assertTrue(all(w > 0 for w in weights))
        self.assertEqual(min(r["min_grade"] for r in table), 1)
        self.assertGreater(max(r["min_grade"] for r in table), 1)

    def test_grade_bands_and_profile(self):
        data = _set()
        bands = data["grade_bands"]
        self.assertEqual([b["min_floor"] for b in bands],
                         sorted(b["min_floor"] for b in bands))
        self.assertEqual(bands[0]["min_floor"], 1)
        self.assertEqual(bands[-1]["grade"], 4)
        profile = data["profile"]
        for key in ("xp_per_hit", "xp_on_deplete", "xp_per_cast",
                    "xp_per_harvest"):
            self.assertGreater(profile[key], 0, key)
        self.assertGreater(profile["chance_cap"], 0)
        self.assertLessEqual(profile["chance_cap"], 1)

    def test_kit_pairings_settled_three(self):
        self.assertEqual(_set()["kits"], {
            "fishing": "tackle-box",
            "mining": "prospector-kit",
            "woodcutting": "lumber-toolsack",
        })

    def test_mechanics_seams_present(self):
        service = _read("game/services/gathering.gd")
        for seam in ("func lock_loadout(", "func hit_node(",
                     "func cast_at(", "func harvest(",
                     "func spawn_node_from_record(", "receive_material",
                     "EVENT_RESOURCE_EXTRACTED", "permanent_level"):
            self.assertIn(seam, service)
        node = _read("game/gathering/gather_node.gd")
        for seam in ("static func validate_family(",
                     "static func grade_for_floor(", "func register_attempt("):
            self.assertIn(seam, node)
        inventory = _read("game/services/inventory.gd")
        self.assertIn("func receive_material(", inventory)
        self.assertIn("KIND_MATERIAL", inventory)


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
class TestGatheringBehaviour(unittest.TestCase):
    def test_gathering_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/gathering_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB GATHERING CHECK OK", out.stdout)

    def test_boot_smoke_reports_gathering(self):
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB GATHERING SMOKE OK", out.stdout)
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("data_problems=0", out.stdout)


if __name__ == "__main__":
    unittest.main()

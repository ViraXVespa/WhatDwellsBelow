"""Tests for hub construction + the guild upgrades track
(design/world/hub.md; design/systems/economy.md).

The structural half pins the settled shapes from outside
the game: the hub_growth set carries the construction
table in the settled shape (milestone-gated tiers over the
carried roster, upgrade-before-new stated in the data, the
two milestone shapes the landed systems can read, effects
as data in the closed vocabulary — every inventory_upgrade
effect naming a real gear-rules upgrade), the guild track
priced in Soulshards on its own terms, the hub domain
store has its golden save, the codemap row is active, and
the systems' seams are present in code (the build and
purchase doors and their checks, the award door, the
inventory doors construction moves through). The Godot
tests (skipped when no Godot binary is available) pin the
runtime behaviour through tests/hub_construction_check.gd:
the guild track standing alone, milestone gating incl.
the out-levelling edge, prerequisite chains, the tier's
ordering rule and its nuance, all-or-nothing costs,
effects landing through the inventory's upgrade door, the
golden load, the round-trip, and character isolation.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HUB_SET = ROOT / "data" / "sets" / "hub_growth.json"
GEAR_RULES = ROOT / "data" / "sets" / "gear_rules.json"
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden" / "hub" / "v1.json"


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _set():
    return json.loads(HUB_SET.read_text())


def _construction():
    return {e["id"]: e for e in _set()["construction"]}


def _guild():
    return {e["id"]: e for e in _set()["guild_upgrades"]}


def _inventory_upgrades():
    rules = json.loads(GEAR_RULES.read_text())
    return set(rules["bag"]["upgrades"]) | set(rules["forge_upgrades"])


class TestHubGrowthShape(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in ("game/hub/hub_record.gd",
                    "game/services/hub.gd",
                    "data/sets/hub_growth.schema.json"):
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_codemap_row_active(self):
        codemap = _read("design/codemap.md")
        row = next((line for line in codemap.splitlines()
                    if line.startswith("| CM-world-hub |")), "")
        self.assertTrue(row.endswith("| active |"), row)

    def test_construction_entries_carry_the_settled_fields(self):
        for entry_id, entry in _construction().items():
            self.assertTrue(entry["unit"], entry_id)
            self.assertIn(entry["kind"], ("upgrade", "new"), entry_id)
            self.assertGreaterEqual(entry["tier"], 1, entry_id)
            self.assertIn(entry["milestone"]["kind"],
                          ("deepest_floor", "biome_outlevelled"), entry_id)
            self.assertTrue(entry["costs"], entry_id)
            for row in entry["costs"]:
                self.assertGreaterEqual(row["count"], 1, entry_id)
            self.assertGreaterEqual(entry["gold"], 0, entry_id)
            self.assertTrue(entry["effects"], entry_id)

    def test_milestones_carry_only_their_own_fields(self):
        for entry_id, entry in _construction().items():
            milestone = entry["milestone"]
            if milestone["kind"] == "deepest_floor":
                self.assertGreaterEqual(milestone["floor"], 1, entry_id)
                self.assertEqual(milestone["biome"], "", entry_id)
                self.assertEqual(milestone["final_floor"], 0, entry_id)
            else:
                self.assertTrue(milestone["biome"], entry_id)
                self.assertGreaterEqual(milestone["final_floor"], 1, entry_id)
                self.assertEqual(milestone["floor"], 0, entry_id)

    def test_both_milestone_shapes_and_entry_kinds_ship(self):
        entries = _construction()
        self.assertEqual({e["milestone"]["kind"] for e in entries.values()},
                         {"deepest_floor", "biome_outlevelled"})
        self.assertEqual({e["kind"] for e in entries.values()},
                         {"upgrade", "new"})
        # The growth principle is exercisable: some tier holds
        # both an upgrade and a new entry.
        tiers = {}
        for entry in entries.values():
            tiers.setdefault(entry["tier"], set()).add(entry["kind"])
        self.assertTrue(any(kinds == {"upgrade", "new"}
                            for kinds in tiers.values()))

    def test_requires_names_a_real_entry_in_its_own_table(self):
        construction = _construction()
        for entry_id, entry in construction.items():
            if entry["requires"]:
                self.assertIn(entry["requires"], construction, entry_id)
                self.assertNotEqual(entry["requires"], entry_id, entry_id)
        guild = _guild()
        for entry_id, entry in guild.items():
            if entry["requires"]:
                self.assertIn(entry["requires"], guild, entry_id)
                self.assertNotEqual(entry["requires"], entry_id, entry_id)

    def test_effects_stay_in_the_closed_vocabulary(self):
        known = _inventory_upgrades()
        for table in (_construction(), _guild()):
            for entry_id, entry in table.items():
                for effect in entry["effects"]:
                    self.assertIn(effect["kind"],
                                  ("inventory_upgrade", "unlock"), entry_id)
                    if effect["kind"] == "inventory_upgrade":
                        self.assertIn(effect["upgrade"], known, entry_id)
                        self.assertEqual(effect["flag"], "", entry_id)
                    else:
                        self.assertTrue(effect["flag"], entry_id)
                        self.assertEqual(effect["upgrade"], "", entry_id)
        # Both effect kinds ship somewhere in the tables.
        kinds = {effect["kind"] for table in (_construction(), _guild())
                 for entry in table.values() for effect in entry["effects"]}
        self.assertEqual(kinds, {"inventory_upgrade", "unlock"})

    def test_no_inventory_upgrade_is_granted_twice(self):
        # apply_upgrade refuses re-application; the fixture
        # tables never ask two entries to grant the same one.
        granted = [effect["upgrade"]
                   for table in (_construction(), _guild())
                   for entry in table.values() for effect in entry["effects"]
                   if effect["kind"] == "inventory_upgrade"]
        self.assertEqual(len(granted), len(set(granted)))

    def test_guild_track_is_its_own_track(self):
        # Soulshard-priced, milestone-free, construction-free:
        # the guild entries carry no milestone and no gold.
        for entry_id, entry in _guild().items():
            self.assertGreaterEqual(entry["soulshard_cost"], 1, entry_id)
            self.assertNotIn("milestone", entry, entry_id)
            self.assertNotIn("gold", entry, entry_id)

    def test_golden_hub_save_shape(self):
        envelope = json.loads(GOLDEN.read_text(encoding="utf-8"))
        self.assertEqual(envelope["store"], "hub")
        data = envelope["data"]
        self.assertEqual(set(data), {"built", "guild_upgrades", "soulshards"})
        for entry_id in data["built"]:
            self.assertIn(entry_id, _construction())
        for entry_id in data["guild_upgrades"]:
            self.assertIn(entry_id, _guild())
        self.assertGreaterEqual(data["soulshards"], 0)

    def test_systems_seams_present(self):
        service = _read("game/services/hub.gd")
        for seam in ("func build(", "func build_check(",
                     "func purchase_guild_upgrade(", "func purchase_check(",
                     "func award_soulshards(", "func is_unlocked(",
                     "func unit_stage(", "func register_store(",
                     "consume_material", "apply_upgrade",
                     "outlevelled_biomes", "deepest_floor"):
            self.assertIn(seam, service)
        record = _read("game/hub/hub_record.gd")
        for seam in ("static func validate_construction(",
                     "static func validate_guild_upgrade(",
                     "static func validate_milestone(",
                     "static func validate_effects("):
            self.assertIn(seam, record)
        game_data = _read("game/services/game_data.gd")
        self.assertIn("_check_hub_growth_shape", game_data)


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
class TestHubBehaviour(unittest.TestCase):
    def test_hub_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/hub_construction_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB HUB CHECK OK", out.stdout)

    def test_boot_smoke_reports_hub(self):
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB HUB SMOKE OK", out.stdout)
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("data_problems=0", out.stdout)


if __name__ == "__main__":
    unittest.main()

"""Tests for the inventory & gear machinery
(design/systems/inventory-and-gear.md, CM-systems-inventory-and-gear).

The structural half pins the settled shapes from outside the
game: the domain store is registered by the inventory service
(not the core roster), the gear rules set carries Vira's
six-tier ladder with its affix arithmetic, the explicit
per-source rarity bands, the grown pools with the off-hand
primaries, the forge's settled numbers (3 holds per type per
slot, locks scaling with the tier), and the inventory store
has its golden save. The Godot tests (skipped when no Godot
binary is available) pin the runtime behaviour through
tests/inventory_service_check.gd: band impossibility and roll
determinism, the book and the forge, salvage, the white path,
the stakes loop, potions, and the top-end seams.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RULES = ROOT / "data" / "sets" / "gear_rules.json"
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden" / "inventory" / "v1.json"

LADDER = ["white", "green", "blue", "purple", "orange", "red"]
BONUS_COUNTS = {"white": 0, "green": 1, "blue": 2, "purple": 3,
                "orange": 4, "red": 5}

# The instance record's field list (game/inventory/gear_record.gd).
INSTANCE_FIELDS = {
    "id", "class_id", "slot", "type", "kind", "item_level", "rarity",
    "quality", "luck", "affixes", "location", "at_risk", "set_id",
    "selectable_starter", "charges", "charge_cap", "heal_amount",
    "heal_speed", "count",
}

# The trait families the doc names from its reference families.
DIABLO_TRAITS = {"life_steal", "thorns", "elemental_damage",
                 "elemental_resist", "resource_on_hit",
                 "cooldown_reduction"}
BORDERLANDS_TRAITS = {"elemental_status", "splash", "projectile_modifier"}
# The tool pool's settled growth: Gather Power and Yield Chance
# joined by double-yield, rare-find, and node-preservation,
# under the Gather Speed primary.
TOOL_POOL = {"gather_power", "yield_chance", "double_yield_chance",
             "rare_find_chance", "node_preservation"}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestGearCodeShape(unittest.TestCase):
    def test_gear_files_exist_and_codemap_row_is_active(self):
        for rel in ("game/services/inventory.gd",
                    "game/inventory/gear_record.gd",
                    "game/inventory/roll_engine.gd"):
            self.assertTrue((ROOT / rel).is_file(), rel)
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-inventory-and-gear "))
        self.assertIn("game/services/inventory.gd", row)
        self.assertIn("game/inventory/", row)
        self.assertIn("data/sets/gear_rules.json", row)
        self.assertIn("| active |", row)

    def test_no_app_pattern_coupling(self):
        for rel in ("game/services/inventory.gd",
                    "game/inventory/gear_record.gd",
                    "game/inventory/roll_engine.gd"):
            text = _read(rel)
            self.assertNotIn("App.", text, rel)
            self.assertNotIn("/root/", text, rel)

    def test_store_registered_by_the_domain_service(self):
        service = _read("game/services/inventory.gd")
        self.assertIn('STORE_ID := "inventory"', service)
        self.assertIn("register_store(STORE_ID, SaveService.SCOPE_CHARACTER",
                      service)
        save = _read("game/services/save.gd")
        self.assertNotIn('"inventory"', save)

    def test_composer_wires_the_service_and_the_page_seam(self):
        main = _read("game/main.gd")
        self.assertIn("InventoryService.new()", main)
        self.assertIn("_inventory.register_store()", main)
        page = _read("game/menus/pages/page_inventory.gd")
        self.assertIn("inventory_service()", page)


class TestGearRulesSet(unittest.TestCase):
    def setUp(self):
        self.rules = json.loads(RULES.read_text(encoding="utf-8"))

    def test_the_ladder_is_viras_six_tiers_with_her_arithmetic(self):
        self.assertEqual(self.rules["rarity_order"], LADDER)
        for tier, count in BONUS_COUNTS.items():
            row = self.rules["rarity_tiers"][tier]
            self.assertEqual(row["bonus_affixes"], count, tier)
            # Trait locks at the forge scale with the tier's
            # bonus count, as they did from green to blue.
            self.assertEqual(row["forge_locks"], count, tier)

    def test_source_bands_are_explicit_and_doc_shaped(self):
        sources = self.rules["sources"]

        def band(source):
            row = sources[source]
            lo = LADDER.index(row["min_tier"])
            hi = LADDER.index(row["max_tier"])
            return LADDER[lo:hi + 1]

        # Trash mobs and ordinary chests never roll above blue.
        self.assertEqual(band("trash_mob"), ["white", "green", "blue"])
        self.assertEqual(band("ordinary_chest"), ["white", "green", "blue"])
        # Blue comes from any guardian; purple from Gate Masters.
        self.assertEqual(band("guardian"), ["blue"])
        self.assertEqual(band("gate_master"), ["purple"])
        # Orange only from milestone and final bosses; red sits
        # at the same deepest gates.
        self.assertEqual(band("milestone_boss"), ["orange", "red"])
        self.assertEqual(band("final_boss"), ["orange", "red"])
        # A band is a band: the weights name exactly its tiers,
        # each with a positive weight.
        for source, row in sources.items():
            self.assertEqual(set(row["weights"]), set(band(source)), source)
            for weight in row["weights"].values():
                self.assertGreater(weight, 0, source)

    def test_pools_grew_as_settled(self):
        families = self.rules["slot_families"]
        self.assertEqual(set(families["tool"]["pool"]), TOOL_POOL)
        self.assertEqual(families["tool"]["primaries"], ["gather_speed"])
        # Off-hand primaries are defined.
        self.assertEqual(set(families["shield"]["primaries"]),
                         {"defense", "block"})
        self.assertEqual(families["tome"]["primaries"], ["ability_power"])
        self.assertEqual(set(families["quiver"]["primaries"]),
                         {"attack_speed", "damage"})
        self.assertEqual(families["quiver"]["primary_pick"], "one")
        # The named trait families exist as pool data.
        affixes = set(self.rules["affixes"])
        self.assertTrue(DIABLO_TRAITS | BORDERLANDS_TRAITS <= affixes)
        # The rollability guardrail: every family's pool, plus
        # the Damage/Defense exception where it applies, fills
        # red's primary + 5.
        for name, family in families.items():
            reachable = len(family["pool"])
            if {"damage", "defense"} & set(family["primaries"]):
                reachable += 1
            self.assertGreaterEqual(reachable, 5, name)
            for affix in family["primaries"] + family["pool"]:
                self.assertIn(affix, affixes, (name, affix))

    def test_forge_and_bag_numbers_are_the_settled_ones(self):
        forge = self.rules["forge"]
        self.assertEqual(forge["holds_per_type"], 3)
        self.assertGreater(forge["luck_window_floor"], 0)
        self.assertLessEqual(forge["luck_window_floor"], 1)
        self.assertGreater(forge["lock_cost_multiplier"], 1)
        # Growth widens, never deepens: the widening list is
        # holds, lanes, and lock relief — nothing that raises
        # the luck window or the item-level clamp.
        self.assertEqual(set(self.rules["forge_upgrades"]),
                         {"extra-hold", "second-queue", "lock-relief"})
        bag = self.rules["bag"]
        self.assertGreaterEqual(bag["base_capacity"], 1)
        self.assertTrue(bag["upgrades"])
        for delta in bag["upgrades"].values():
            self.assertGreaterEqual(delta, 1)
        self.assertEqual(set(self.rules["salvage"]["smithing_xp_by_rarity"]),
                         set(LADDER) - {"white"})


class TestGearGoldenSave(unittest.TestCase):
    def test_golden_state_shape(self):
        envelope = json.loads(GOLDEN.read_text(encoding="utf-8"))
        self.assertEqual(envelope["store"], "inventory")
        data = envelope["data"]
        # A campaign mid-forge: pieces across the locations, the
        # book partly learned, a job working, an upgrade applied,
        # a potion equipped.
        locations = {piece["location"] for piece in data["instances"]}
        self.assertEqual(locations,
                         {"bag", "bank", "hold", "starter", "anvil"})
        for piece in data["instances"]:
            self.assertEqual(set(piece), INSTANCE_FIELDS, piece["id"])
        by_id = {piece["id"]: piece for piece in data["instances"]}
        self.assertEqual(by_id[data["equipped_potion"]]["kind"], "potion")
        for key, entry in data["forge_book"].items():
            slot, _type, rarity = key.split(":")
            self.assertIn(slot, {"weapon", "armor", "tool",
                                 "shield", "tome", "quiver"})
            self.assertIn(rarity, LADDER)
            self.assertEqual(set(entry),
                             {"max_item_level", "luck_peak", "affixes"})
        job = data["forge_queue"][0]
        self.assertEqual(job["state"], "working")
        self.assertEqual(job["pieces"],
                         [p["id"] for p in data["instances"]
                          if p["location"] == "anvil"])
        self.assertEqual(data["upgrades"], ["canvas-satchel"])
        self.assertEqual(data["next_seq"], 9)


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
class TestGearServiceBehaviour(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)

    def test_inventory_service_check_script(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/inventory_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB INVENTORY CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_boot_smoke_reports_the_inventory_vital_sign(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB INVENTORY SMOKE OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertIn("data_problems=0", result.stdout)


if __name__ == "__main__":
    unittest.main()

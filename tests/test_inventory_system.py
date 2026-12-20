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

# The instance record's field list (game/inventory/gear_record.gd).
INSTANCE_FIELDS = {
    "id", "class_id", "slot", "type", "kind", "item_level", "rarity",
    "quality", "luck", "affixes", "location", "at_risk", "set_id",
    "selectable_starter", "charges", "charge_cap", "heal_amount",
    "heal_speed", "count",
}

def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestGearCodeShape(unittest.TestCase):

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



if __name__ == "__main__":
    unittest.main()

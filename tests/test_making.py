"""Tests for the making skills' systems (design/systems/
skills.md and the four making skill docs — crafting.md,
smithing.md, cooking.md, alchemy.md).

The structural half pins the settled shapes from outside the
game: the recipes set carries fixture recipes for all four
making skills in the settled shapes (arrival per skill —
levels unlock, Smithing analyzes, Cooking discovers and is
taught by drops and dialogue, Crafting's kit recipes drop;
the pickaxe's Mining gate as data; the three gathering kits
as Crafting outputs matching the gathering set's pairings;
Alchemy's potion and refill pair), the recipes domain store
has its golden save, the codemap rows are active, and the
systems' seams are present in code (the teach doors, the
craft door, discovery, the inventory doors making moves
through). The Godot tests (skipped when no Godot binary is
available) pin the runtime behaviour through
tests/making_check.gd: teach doors per arrival source, level
and associated-skill gates, exact consume/produce, the
full-bag refusal, the kit/tool cross-service lock, discovery
and its botched meal, brewing and the charge interplay, and
the store round-trip.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RECIPES_SET = ROOT / "data" / "sets" / "recipes.json"
GATHERING_SET = ROOT / "data" / "sets" / "gathering.json"
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden" / "recipes" / "v1.json"

MAKING_SKILLS = {"crafting", "smithing", "cooking", "alchemy"}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _set():
    return json.loads(RECIPES_SET.read_text())


def _recipes():
    return {r["id"]: r for r in _set()["recipes"]}


class TestMakingShape(unittest.TestCase):
    def test_core_files_exist(self):
        for rel in ("game/making/recipe_record.gd",
                    "game/services/making.gd",
                    "data/sets/recipes.schema.json"):
            self.assertTrue((ROOT / rel).exists(), rel)

    def test_codemap_rows_active(self):
        codemap = _read("design/codemap.md")
        for row_id in ("CM-systems-smithing", "CM-systems-skills-crafting",
                       "CM-systems-skills-cooking", "CM-systems-skills-alchemy"):
            row = next((line for line in codemap.splitlines()
                        if line.startswith("| %s |" % row_id)), "")
            self.assertTrue(row.endswith("| active |"), row)

    def test_one_fixture_recipe_per_making_skill(self):
        self.assertEqual({r["skill"] for r in _set()["recipes"]}, MAKING_SKILLS)

    def test_recipe_records_carry_the_settled_fields(self):
        for recipe_id, recipe in _recipes().items():
            self.assertIn(recipe["skill"], MAKING_SKILLS, recipe_id)
            self.assertGreaterEqual(recipe["level_requirement"], 1, recipe_id)
            self.assertIn(recipe["arrival"],
                          ("level", "analyze", "discovery", "drop", "dialogue"),
                          recipe_id)
            self.assertTrue(recipe["inputs"], recipe_id)
            for row in recipe["inputs"]:
                self.assertGreaterEqual(row["count"], 1, recipe_id)
            self.assertIn(recipe["output"]["kind"],
                          ("material", "food", "potion", "potion_refill",
                           "tool", "kit", "fitting"), recipe_id)
            self.assertGreaterEqual(recipe["xp"], 0, recipe_id)

    def test_arrival_is_per_skill_identity(self):
        for recipe_id, recipe in _recipes().items():
            if recipe["arrival"] == "analyze":
                self.assertEqual(recipe["skill"], "smithing", recipe_id)
                self.assertTrue(recipe["learn_from"], recipe_id)
            if recipe["arrival"] == "discovery":
                self.assertEqual(recipe["skill"], "cooking", recipe_id)
            if recipe["skill"] != "smithing":
                self.assertNotEqual(recipe["arrival"], "analyze", recipe_id)

    def test_kits_are_crafting_outputs_matching_the_pairings(self):
        gathering = json.loads(GATHERING_SET.read_text())
        kit_ids = set(gathering["kits"].values())
        made_kits = {r["output"]["class_id"] for r in _set()["recipes"]
                     if r["output"]["kind"] == "kit"}
        self.assertEqual(made_kits, kit_ids)
        for recipe in _set()["recipes"]:
            if recipe["output"]["kind"] == "kit":
                self.assertEqual(recipe["skill"], "crafting", recipe["id"])
                self.assertEqual(recipe["arrival"], "drop", recipe["id"])

    def test_the_pickaxe_carries_its_mining_gate_as_data(self):
        pickaxe = next(r for r in _set()["recipes"]
                       if r["output"].get("class_id") == "iron-pickaxe")
        self.assertEqual(pickaxe["skill"], "smithing")
        output = pickaxe["output"]
        self.assertEqual(output["kind"], "tool")
        self.assertEqual(output["skill"], "mining")
        self.assertEqual(output["tool_family"], "pickaxe")
        self.assertGreaterEqual(output["gate_level"], 1)

    def test_alchemy_brews_charges_and_refills(self):
        recipes = _recipes()
        brew = recipes["ember-draught"]
        self.assertEqual(brew["output"]["kind"], "potion")
        self.assertGreaterEqual(brew["output"]["charge_cap"], 1)
        refill = recipes["ember-draught-refill"]
        self.assertEqual(refill["output"]["kind"], "potion_refill")
        self.assertEqual(refill["output"]["class_id"],
                         brew["output"]["class_id"])
        self.assertGreaterEqual(refill["output"]["charges"], 1)

    def test_discovery_failure_food_is_a_food(self):
        failure = _set()["discovery"]["failure_food"]
        self.assertTrue(failure["class_id"])
        self.assertGreaterEqual(failure["heal_amount"], 0)
        self.assertGreaterEqual(failure["heal_speed"], 0)

    def test_golden_recipes_save_shape(self):
        envelope = json.loads(GOLDEN.read_text(encoding="utf-8"))
        self.assertEqual(envelope["store"], "recipes")
        data = envelope["data"]
        self.assertEqual(set(data), {"known", "owned"})
        taught = {entry["recipe"]: entry["source"] for entry in data["known"]}
        # One taught entry per teach source the store can hold.
        self.assertEqual(set(taught.values()), {"dialogue", "discovery", "drop"})
        for recipe_id in taught:
            self.assertIn(recipe_id, _recipes())
        owned = {entry["class_id"]: entry for entry in data["owned"]}
        tool = owned["iron-pickaxe"]
        self.assertEqual(tool["kind"], "tool")
        self.assertEqual(tool["skill"], "mining")
        self.assertEqual(tool["gate_level"], 2)
        self.assertEqual(owned["prospector-kit"]["kind"], "kit")

    def test_systems_seams_present(self):
        service = _read("game/services/making.gd")
        for seam in ("func teach(", "func teach_from_analysis(",
                     "func craft(", "func attempt_combination(",
                     "func tool_record(", "func register_store(",
                     "receive_material", "receive_consumable",
                     "consume_material", "refill_potion",
                     "VENUE_HUB"):
            self.assertIn(seam, service)
        record = _read("game/making/recipe_record.gd")
        for seam in ("static func validate_recipe(",
                     "static func combination_key("):
            self.assertIn(seam, record)
        inventory = _read("game/services/inventory.gd")
        self.assertIn("func consume_material(", inventory)
        self.assertIn("func refill_potion(", inventory)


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
class TestMakingBehaviour(unittest.TestCase):
    def test_making_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/making_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB MAKING CHECK OK", out.stdout)

    def test_boot_smoke_reports_making(self):
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB MAKING SMOKE OK", out.stdout)
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("data_problems=0", out.stdout)


if __name__ == "__main__":
    unittest.main()

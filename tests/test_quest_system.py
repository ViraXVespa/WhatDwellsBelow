"""Tests for the quest system (design/systems/quests.md, CM-systems-quests).

The structural half pins the settled shapes from outside the
game: the domain store is registered by the quest service (not
the core roster), the canonical event vocabulary is exactly the
doc's, the tuning set carries the shipped offer parameters with
placeholder (empty) pools and weights for the nine starter
templates, every starter template's title key resolves in the
source string table, and the quests store has its golden save.
The Godot tests (skipped when no Godot binary is available) pin
the runtime behaviour through tests/quest_service_check.gd: the
unit's round-trip, the board discipline, progress-by-
notification, the spawn-lock lifecycle, and the generator's
filters over synthetic tuning.
"""

import json
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TUNING = ROOT / "data" / "sets" / "quest_tuning.json"
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden" / "quests" / "v1.json"

# The canonical vocabulary (quests.md, "Canonical quest events"),
# shared with the state-packet event stream: five intake events
# systems note in, two the quest system itself emits.
INTAKE_EVENTS = {"enemy_killed", "resource_extracted", "item_retrieved",
                 "base_cleared", "guardian_killed"}
EMITTED_EVENTS = {"quest_progressed", "quest_completed"}

# The starter registrations (quests.md): the demo's four verbs
# reworked plus the settled systems' verbs.
STARTER_TEMPLATES = {"cull", "extract", "fetch", "vanquish", "gather_wood",
                     "fish_cook", "clear_base", "deliver", "guardian_cull"}

POOL_NAMES = {"cull_targets", "extract_resources", "fetch_items",
              "named_targets", "gather_resources", "catch_resources",
              "base_targets", "delivery_items", "guardian_targets",
              "recipe_rewards"}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestQuestCodeShape(unittest.TestCase):
    def test_quest_files_exist_and_codemap_row_is_active(self):
        for rel in ("game/services/quests.gd",
                    "game/quests/quest_generator.gd",
                    "game/quests/quest_record.gd"):
            self.assertTrue((ROOT / rel).is_file(), rel)
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-quests "))
        self.assertIn("game/services/quests.gd", row)
        self.assertIn("game/quests/", row)
        self.assertIn("| active |", row)

    def test_no_app_pattern_coupling(self):
        # quests.md: quest state lives in its domain store, reached
        # through services; the demo's global state hub is not
        # carried. No quest file names a hub or an autoload.
        for rel in ("game/services/quests.gd",
                    "game/quests/quest_generator.gd",
                    "game/quests/quest_record.gd"):
            text = _read(rel)
            self.assertNotIn("App.", text, rel)
            self.assertNotIn("/root/", text, rel)

    def test_canonical_event_vocabulary_is_exactly_the_docs(self):
        record = _read("game/quests/quest_record.gd")
        for name in INTAKE_EVENTS | EMITTED_EVENTS:
            self.assertIn(f'"{name}"', record, name)
        doc = _read("design/systems/quests.md")
        for name in INTAKE_EVENTS | EMITTED_EVENTS:
            self.assertIn(f"`{name}`", doc, name)

    def test_progress_is_by_notification_only(self):
        # The store advances on noted events; there is no polling
        # loop over the world anywhere in the quest code. (The
        # word may appear only in prose saying it does not happen.)
        for rel in ("game/services/quests.gd",
                    "game/quests/quest_generator.gd"):
            for line in _read(rel).splitlines():
                if "poll" in line.lower():
                    self.assertTrue(line.strip().startswith("##"), (rel, line))

    def test_store_registered_by_the_domain_service(self):
        service = _read("game/services/quests.gd")
        self.assertIn('STORE_ID := "quests"', service)
        self.assertIn("register_store(STORE_ID, SaveService.SCOPE_CHARACTER",
                      service)
        # The core roster stays the core roster: the save service
        # itself does not grow the domain store.
        save = _read("game/services/save.gd")
        self.assertNotIn('"quests"', save)

    def test_roll_context_is_computed_from_progression(self):
        # The context keys a caller does not state are computed
        # from progression: its binding is the seam, its spans
        # come from the generator's guardian pool.
        service = _read("game/services/quests.gd")
        self.assertIn("func bind_progression(", service)
        self.assertIn("func roll_context(", service)
        generator = _read("game/quests/quest_generator.gd")
        self.assertIn("func guardian_biome_final_floors(", generator)
        main = _read("game/main.gd")
        self.assertIn("_quests.bind_progression(_progression)", main)


class TestQuestTuningSet(unittest.TestCase):
    def setUp(self):
        self.tuning = json.loads(TUNING.read_text(encoding="utf-8"))

    def test_shipped_offer_parameters(self):
        # quests.md: 3 offers on the board, one active at ship —
        # as data (rules), not as structure.
        self.assertEqual(self.tuning["offer_count"], 3)
        self.assertEqual(self.tuning["active_cap"], 1)

    def test_weights_cover_exactly_the_starter_templates(self):
        self.assertEqual(set(self.tuning["template_weights"]),
                         STARTER_TEMPLATES)

    def test_pools_are_the_declared_set_and_empty_placeholders(self):
        # DD content does not flow yet: every pool ships empty,
        # so the roll honestly produces no offers.
        self.assertEqual(set(self.tuning["pools"]), POOL_NAMES)
        for name, entries in self.tuning["pools"].items():
            self.assertEqual(entries, [], name)

    def test_depth_bands_cover_the_descent(self):
        bands = self.tuning["depth_bands"]
        self.assertEqual(bands[0]["floor_min"], 1)
        self.assertEqual(bands[-1]["floor_max"], 100)
        for lower, upper in zip(bands, bands[1:]):
            self.assertEqual(upper["floor_min"], lower["floor_max"] + 1)
        scales = [band["need_scale"] for band in bands]
        self.assertEqual(scales, sorted(scales),
                         "needs must not get cheaper with depth")

    def test_every_starter_title_key_resolves(self):
        generator = _read("game/quests/quest_generator.gd")
        keys = set(re.findall(r'"(quest\.title\.[a-z_]+)"', generator))
        self.assertEqual(len(keys), len(STARTER_TEMPLATES))
        strings = json.loads((ROOT / "data" / "strings" / "en.json")
                             .read_text(encoding="utf-8"))
        for key in keys:
            self.assertIn(key, strings, key)


class TestQuestGoldenSave(unittest.TestCase):
    def test_golden_unit_shape(self):
        envelope = json.loads(GOLDEN.read_text(encoding="utf-8"))
        self.assertEqual(envelope["store"], "quests")
        data = envelope["data"]
        # A board mid-commitment: the pinned set as it stood at
        # acceptance (all three posters), the accepted vanquish
        # active and holding the lock, the delve done.
        self.assertEqual(len(data["pinned"]), 3)
        self.assertEqual(len(data["offered"]), 2)
        self.assertEqual(len(data["active"]), 1)
        active = data["active"][0]
        self.assertEqual(active["kind"], "vanquish")
        self.assertTrue(active["spawn_lock"])
        self.assertEqual(data["spawn_lock"], active["target_subject"])
        self.assertTrue(data["delved"])
        # Every record in the golden carries the full record shape
        # (quest_record.gd) with a non-empty reward.
        fields = {"id", "kind", "source", "event", "target_subject",
                  "target_name", "need", "have", "floor", "where",
                  "progress_mode", "reward", "title_key", "title_args",
                  "spawn_lock"}
        for record in data["offered"] + data["pinned"] + data["active"]:
            self.assertEqual(set(record), fields, record["id"])
            self.assertTrue(record["reward"], record["id"])
            self.assertGreaterEqual(record["need"], 1, record["id"])
            self.assertLess(record["have"], record["need"], record["id"])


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
class TestQuestServiceBehaviour(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)

    def test_quest_service_check_script(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/quest_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB QUEST CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_boot_smoke_reports_the_quest_vital_sign(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB QUEST SMOKE OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertIn("data_problems=0", result.stdout)


if __name__ == "__main__":
    unittest.main()

"""Tests for the save system (design/systems/save.md, CM-systems-save).

The discipline is mechanical: every store file is a JSON envelope
carrying its schema version and a checksum over a canonical
serialization of its data. The Python tests pin the committed
fixtures against that format — golden saves for every store,
checksums recomputed HERE (not by the game) so the format is
proven tool-neutral, and the playtest fixtures in their isolated
non-shipping area. The Godot tests (skipped when no Godot binary
is available) pin the runtime behaviour through
tests/save_service_check.gd: round-trips, atomic writes, rotating
backups, fallback, the append-only migration chain, the version
floor, and the fixtures loading as save roots.
"""

import hashlib
import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GOLDEN = ROOT / "tests" / "fixtures" / "saves" / "golden"
FIXTURES = ROOT / "playtest" / "fixtures"

CORE_STORES = {"profile", "character", "run"}
# Synthetic stores whose goldens exist only so the behavioural
# check can prove the migration chain and the version floor
# before any real store has a v2.
SYNTHETIC_STORES = {"testwidget", "testfloor"}
# Domain stores registered by their own systems as they land
# (save.md: domain stores plug in through the same registry);
# each carries a golden from its first shipped version, loaded
# and validated by its own system's behavioural check.
DOMAIN_STORES = {"quests", "inventory", "progression", "recipes", "hub",
                 "story", "dialogue"}


def canonical_json(value):
    """The checksum's canonical form, per game/services/save.gd:
    keys sorted, integral numbers without a fraction, no spaces."""
    if isinstance(value, dict):
        parts = [
            json.dumps(str(key), ensure_ascii=False) + ":" + canonical_json(value[key])
            for key in sorted(value.keys(), key=str)
        ]
        return "{" + ",".join(parts) + "}"
    if isinstance(value, list):
        return "[" + ",".join(canonical_json(item) for item in value) + "]"
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, bool):
        return "true" if value else "false"
    if value is None:
        return "null"
    if isinstance(value, (int, float)):
        if float(value) == int(float(value)) and abs(float(value)) < 2**53:
            return str(int(float(value)))
        return repr(float(value))
    raise TypeError(f"uncanonical value: {value!r}")


def checksum_of(data):
    return hashlib.sha256(canonical_json(data).encode("utf-8")).hexdigest()


def load_envelope(path):
    return json.loads(path.read_text(encoding="utf-8"))


class TestGoldenSaves(unittest.TestCase):
    def test_a_v1_golden_exists_for_every_store(self):
        stores = {p.name for p in GOLDEN.iterdir() if p.is_dir()}
        self.assertEqual(stores, CORE_STORES | SYNTHETIC_STORES | DOMAIN_STORES)
        for store in stores:
            self.assertTrue((GOLDEN / store / "v1.json").is_file(), store)

    def test_golden_envelopes_are_well_formed_and_checksum_true(self):
        # Every committed golden version file (v1.json, and later
        # versions as stores gain them — the dialogue store's v2
        # is the first) is an envelope for its store at the
        # version its filename names, with a true checksum.
        for store_dir in sorted(GOLDEN.iterdir()):
            for golden in sorted(store_dir.glob("v*.json")):
                version = int(golden.stem[1:])
                envelope = load_envelope(golden)
                self.assertEqual(envelope["format"], "wdb.save.store/1",
                                 golden.name)
                self.assertEqual(envelope["store"], store_dir.name)
                self.assertEqual(envelope["schema_version"], version,
                                 golden.name)
                self.assertIsInstance(envelope["data"], dict, store_dir.name)
                self.assertEqual(envelope["checksum"], checksum_of(envelope["data"]),
                                 f"{store_dir.name}/{golden.name}: checksum "
                                 "recomputed in Python must match")

    def test_golden_profile_carries_an_unknown_key(self):
        # Unknown keys are preserved through migration (save.md);
        # the golden profile carries one so the load check has
        # something real to preserve.
        envelope = load_envelope(GOLDEN / "profile" / "v1.json")
        self.assertIn("future_shared_thing", envelope["data"])

    def test_golden_run_is_a_resumable_run_in_progress(self):
        envelope = load_envelope(GOLDEN / "run" / "v1.json")
        self.assertTrue(envelope["data"]["in_run"])
        for slot in ("floor", "player", "run_inventory"):
            self.assertIn(slot, envelope["data"])


class TestPlaytestFixtures(unittest.TestCase):
    def test_the_three_fixtures_exist_in_the_non_shipping_area(self):
        for fixture in ("fresh", "progressed", "campaign"):
            self.assertTrue((FIXTURES / fixture).is_dir(), fixture)
        self.assertTrue(str(FIXTURES).startswith(str(ROOT / "playtest")))

    def test_fresh_fixture_holds_no_store_files(self):
        store_files = [p for p in (FIXTURES / "fresh").rglob("*.json")]
        self.assertEqual(store_files, [])

    def test_progressed_and_campaign_fixtures_are_valid_save_roots(self):
        for fixture, character in (("progressed", "progressed-delver"),
                                   ("campaign", "campaign-delver")):
            base = FIXTURES / fixture
            profile = load_envelope(base / "profile" / "profile.json")
            self.assertEqual(profile["checksum"], checksum_of(profile["data"]), fixture)
            record = load_envelope(
                base / "characters" / character / "character.json")
            self.assertEqual(record["data"]["id"], character, fixture)
            self.assertEqual(record["checksum"], checksum_of(record["data"]), fixture)
            run = load_envelope(base / "characters" / character / "run.json")
            self.assertEqual(run["checksum"], checksum_of(run["data"]), fixture)

    def test_progressed_fixture_is_progressed(self):
        run = load_envelope(FIXTURES / "progressed" / "characters"
                            / "progressed-delver" / "run.json")
        self.assertTrue(run["data"]["in_run"])
        self.assertGreater(run["data"]["floor"]["floor_number"], 1)


class TestSaveCodeShape(unittest.TestCase):
    def test_save_service_exists_and_codemap_row_is_active(self):
        self.assertTrue((ROOT / "game" / "services" / "save.gd").is_file())
        codemap = (ROOT / "design" / "codemap.md").read_text(encoding="utf-8")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-save "))
        self.assertIn("game/services/save.gd", row)
        self.assertIn("| active |", row)

    def test_refusal_string_is_externalized(self):
        table = json.loads((ROOT / "data" / "strings" / "en.json")
                           .read_text(encoding="utf-8"))
        self.assertIn("save.unsupported_version", table)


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
class TestSaveServiceBehaviour(unittest.TestCase):
    def test_save_service_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/save_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB SAVE CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

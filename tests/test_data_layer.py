"""Tests for the game-side data layer (design/architecture.md
§3, CM-systems-game-data; roadmap item 2.2).

The layer's discipline is mechanical: per-subject files and named
sets under declared schemas, validated by tools/validate_data.py
(the prove gate), mirrored by the game at load so violations land
in the boot smoke's data_problems count, and read through the one
lookup seam whose required-data door fails loud.

The Python tests pin the validator against the real tree and
against broken fixtures. The Godot tests (skipped when no Godot
binary is available) pin the runtime side: the boot smoke reports
data_problems=0 over the seeded data, and the data self-test seam
in game/main.gd shows the lookup hit, the loud misses, and the
normal empty answer for an absent subject.
"""

import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _load_validator():
    spec = importlib.util.spec_from_file_location(
        "validate_data", ROOT / "tools" / "validate_data.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


validate_data = _load_validator()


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


class TestRealTreeValidates(unittest.TestCase):
    def test_repo_data_layer_is_valid(self):
        self.assertEqual(validate_data.validate_tree(ROOT), [])

    def test_seeded_subjects_are_the_combat_doc_weapon_types(self):
        subjects = {
            p.stem for p in (ROOT / "data" / "subjects").glob("*.json")
            if not p.name.startswith("_") and p.name != "subject.schema.json"
        }
        self.assertEqual(subjects, {
            "great-axe", "greatstaff", "longbow", "sword", "wand",
            "shortbow", "shield", "tome", "quiver"})

    def test_descent_structure_matches_the_design_doc(self):
        record = json.loads(
            (ROOT / "data" / "sets" / "descent_structure.json")
            .read_text(encoding="utf-8"))
        self.assertEqual(record["total_floors"], 100)
        self.assertEqual(record["biome_count"], 20)
        self.assertEqual(record["floors_per_biome"], 5)
        self.assertEqual(record["milestone_boss_interval_floors"], 25)
        self.assertEqual(record["final_floor"], 100)

    def test_starting_configurations_match_the_combat_doc(self):
        record = json.loads(
            (ROOT / "data" / "sets" / "starting_configurations.json")
            .read_text(encoding="utf-8"))
        by_id = {c["id"]: c for c in record["configurations"]}
        self.assertEqual(sorted(by_id), [
            "great-axe", "greatstaff", "longbow", "shortbow-and-quiver",
            "sword-and-shield", "wand-and-tome"])
        self.assertEqual(by_id["sword-and-shield"]["pieces"],
                         ["sword", "shield"])
        self.assertEqual(by_id["greatstaff"]["hands"], "two_handed")


class TestSubjectKindsTied(unittest.TestCase):
    """The subject-kind vocabulary has one source and two mirrors,
    tied mechanically (DD-surface audit F1): the store's type set
    in depthdriver.toml's [types] order is the source;
    GameDataService.SUBJECT_KINDS (which both the per-subject file
    validation and the export reader's consumption gate speak)
    and subject.schema.json's kind enum are the mirrors. They
    drifted once — the store grew to 17 types while the mirrors
    stayed at 15, and lore / story-scene subjects were validated
    by the reader and then silently skipped — so this check, not
    a person's memory, keeps them equal."""

    def test_the_three_lists_are_one_list(self):
        import re
        import tomllib
        config = tomllib.loads(
            (ROOT / "depthdriver.toml").read_text(encoding="utf-8"))
        store_order = config["types"]["order"]
        game_data = (ROOT / "game" / "services" / "game_data.gd") \
            .read_text(encoding="utf-8")
        match = re.search(
            r"const SUBJECT_KINDS: Array\[String\] = \[(.*?)\]",
            game_data, re.DOTALL)
        self.assertIsNotNone(match, "SUBJECT_KINDS not found in game_data.gd")
        mirror = re.findall(r'"([^"]+)"', match.group(1))
        schema = json.loads(
            (ROOT / "data" / "subjects" / "subject.schema.json")
            .read_text(encoding="utf-8"))
        enum = schema["properties"]["kind"]["enum"]
        self.assertEqual(mirror, store_order,
                         "game_data.gd SUBJECT_KINDS drifted from "
                         "depthdriver.toml's [types] order")
        self.assertEqual(enum, store_order,
                         "subject.schema.json kind enum drifted from "
                         "depthdriver.toml's [types] order")


class TestBrokenFixtures(unittest.TestCase):
    """Each mutation of a copied tree must surface as a problem."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="wdb-data-"))
        shutil.copytree(ROOT / "data", self.tmp / "data")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def problems(self):
        return validate_data.validate_tree(self.tmp)

    def mutate_subject(self, name, mutate):
        path = self.tmp / "data" / "subjects" / name
        record = json.loads(path.read_text(encoding="utf-8"))
        mutate(record)
        path.write_text(json.dumps(record), encoding="utf-8")

    def test_missing_required_field_is_caught(self):
        self.mutate_subject("sword.json", lambda r: r.pop("kind"))
        self.assertTrue(any("missing required field 'kind'" in p
                            for p in self.problems()))

    def test_wrong_type_is_caught(self):
        self.mutate_subject("sword.json",
                            lambda r: r.update(schema_version="one"))
        self.assertTrue(any("schema_version" in p for p in self.problems()))

    def test_unknown_kind_is_caught(self):
        self.mutate_subject("sword.json", lambda r: r.update(kind="laser"))
        self.assertTrue(any("not one of" in p for p in self.problems()))

    def test_wrong_schema_version_is_caught(self):
        self.mutate_subject("sword.json", lambda r: r.update(schema_version=2))
        self.assertTrue(any("must be 1" in p for p in self.problems()))

    def test_bad_hand_role_is_caught(self):
        self.mutate_subject("sword.json",
                            lambda r: r.update(hand_role="third_hand"))
        self.assertTrue(any("hand_role" in p for p in self.problems()))

    def test_duplicate_subject_id_is_caught(self):
        (self.tmp / "data" / "subjects" / "sword.json").replace(
            self.tmp / "data" / "subjects" / "wand.json")
        self.assertTrue(any("duplicate subject id" in p
                            or "file name does not match" in p
                            for p in self.problems()))

    def test_file_name_must_match_subject_id(self):
        (self.tmp / "data" / "subjects" / "sword.json").rename(
            self.tmp / "data" / "subjects" / "blade.json")
        self.assertTrue(any("file name does not match" in p
                            for p in self.problems()))

    def test_configuration_piece_must_resolve_to_a_subject(self):
        path = self.tmp / "data" / "sets" / "starting_configurations.json"
        record = json.loads(path.read_text(encoding="utf-8"))
        record["configurations"][0]["pieces"] = ["no-such-weapon"]
        path.write_text(json.dumps(record), encoding="utf-8")
        self.assertTrue(any("has no subject file" in p
                            for p in self.problems()))

    def test_set_without_schema_is_caught(self):
        (self.tmp / "data" / "sets" / "orphan.json").write_text(
            '{"schema_version": 1}', encoding="utf-8")
        self.assertTrue(any("no schema beside it" in p
                            for p in self.problems()))

    def test_malformed_json_is_caught(self):
        (self.tmp / "data" / "subjects" / "sword.json").write_text(
            "{not json", encoding="utf-8")
        self.assertTrue(any("unreadable JSON" in p for p in self.problems()))

    def test_cli_exit_codes(self):
        ok = subprocess.run(
            [sys.executable, str(ROOT / "tools" / "validate_data.py"),
             "--root", str(ROOT)],
            capture_output=True, text=True)
        self.assertEqual(ok.returncode, 0, ok.stdout + ok.stderr)
        self.mutate_subject("sword.json", lambda r: r.pop("id"))
        bad = subprocess.run(
            [sys.executable, str(ROOT / "tools" / "validate_data.py"),
             "--root", str(self.tmp)],
            capture_output=True, text=True)
        self.assertEqual(bad.returncode, 1)
        self.assertIn("DATA PROBLEM", bad.stdout)


@unittest.skipUnless(GODOT, "no Godot binary available")
class TestRuntimeDataLayer(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run([GODOT, "--headless", "--import"], cwd=ROOT,
                       capture_output=True, text=True, timeout=600)

    def run_game(self, *args):
        return subprocess.run(
            [GODOT, "--headless", "--", *args], cwd=ROOT,
            capture_output=True, text=True, timeout=300)

    def test_boot_smoke_reports_no_data_problems(self):
        out = self.run_game("--wdb-boot-smoke")
        self.assertIn("WDB BOOT OK", out.stdout)
        self.assertIn("subjects=9", out.stdout)
        self.assertIn("sets=10", out.stdout)
        self.assertIn("data_problems=0", out.stdout)

    def test_boot_smoke_counts_a_corrupt_real_export(self):
        # The composed reader loads res://depthdriver/export at
        # boot. Before the first real export lands (roadmap
        # 1.5) the directory's absence is the expected state and
        # counts nothing; once a tree exists there, its problems
        # count — a corrupt first export must move the boot
        # count, not leave the story and dialogue systems
        # running silently on empty catalogs. Proven against a
        # scratch copy of the tree: the real tree never carries
        # the corrupt export.
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "game"
            shutil.copytree(ROOT, copy, ignore=shutil.ignore_patterns(
                ".git", ".godot", "reference", "__pycache__"))
            export_dir = copy / "depthdriver" / "export"
            export_dir.mkdir(parents=True)
            (export_dir / "index.json").write_text(
                '{"schema": "dd.export.index/999", "subjects": []}',
                encoding="utf-8")
            subprocess.run(
                [GODOT, "--headless", "--path", str(copy), "--import"],
                capture_output=True, text=True, timeout=600)
            out = subprocess.run(
                [GODOT, "--headless", "--path", str(copy),
                 "--", "--wdb-boot-smoke"],
                capture_output=True, text=True, timeout=300)
            self.assertIn("WDB BOOT OK", out.stdout,
                          out.stdout + out.stderr)
            self.assertNotIn("data_problems=0", out.stdout)
            self.assertIn("schema is 'dd.export.index/999'", out.stdout)

    def test_lookup_doors_hit_and_fail_loud(self):
        out = self.run_game("--wdb-data-selftest")
        self.assertIn(
            "WDB DATA SELFTEST hit great-axe.hand_role=two_handed",
            out.stdout)
        self.assertIn("WDB DATA SELFTEST miss-subject null=true", out.stdout)
        self.assertIn("WDB DATA SELFTEST miss-key null=true", out.stdout)
        self.assertIn(
            "WDB DATA SELFTEST absent-subject-is-normal empty=true",
            out.stdout)
        # The loud part: the misses pushed real errors naming the data.
        self.assertIn("no-such-subject", out.stderr + out.stdout)


if __name__ == "__main__":
    unittest.main()

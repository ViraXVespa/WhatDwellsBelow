"""Checks for the export contract and the single export reader
(roadmap items 1.3 + 1.4; design/content/content-pipeline.md).

The contract is settled: three documents — the index
(`dd.export.index/1`), one subject document per exported subject
(`dd.export/1`), and the data document (`dd.data-export/1`) — as
fixed by DepthDriver's docs/EXPORT.md and its schemas. Guarded here:

- the DepthDriver submodule pin has moved off the
  pre-storage-backend revision, and the game's DepthDriver config
  selects the SQLite backend (Vira's settled call);
- the hand-made fixtures are shaped to the settled contract, so the
  reader's tests exercise the real shapes, not invented ones: the
  well-formed fixture is internally consistent (index, data
  document, and subject documents agree, and every subject document
  carries the contract's guaranteed keys); the incomplete fixture's
  index and data document name different subject sets in both
  directions, with every document individually well-formed; the
  unknown-type fixture is complete and carries a type the game's
  subject schema does not know;
- the reader's runtime behaviour over those fixtures is proven by
  tests/export_reader_check.gd (the completeness gate distinct from
  corruption, the unknown-type skip, nothing consumed from a bad
  export), driven below when a Godot binary is available;
- alongside the hand-made fixtures sits a produced one:
  tests/fixtures/export-pinned is a real export written by the
  pinned DepthDriver from a scratch store, its data document
  carrying the `flags`, `conditions` and `relations` keys
  (DepthDriver PR #297) — guarded here for provenance (the README
  names the producing pin, and the pin is the submodule's current
  gitlink) and shape, and in the Godot check for the reader's
  tolerance of the new keys.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURE = ROOT / "tests" / "fixtures" / "export"
FIXTURE_INCOMPLETE = ROOT / "tests" / "fixtures" / "export-incomplete"
FIXTURE_UNKNOWN_TYPE = ROOT / "tests" / "fixtures" / "export-unknown-type"
FIXTURE_PINNED = ROOT / "tests" / "fixtures" / "export-pinned"
PRE_BACKEND_PIN = "6befe7275a4548436b4e2ca0c1e1456fd99af5a1"

# The subject document's guaranteed keys, per the settled contract
# (DepthDriver's schemas/export.schema.json). `draw_scale` and
# `bypassed` are the contract's optional keys and are not listed.
SUBJECT_REQUIRED = {
    "schema", "id", "type", "name", "canvas", "areas", "sections",
    "frames", "sheets", "paperdoll", "rules", "dialog", "audio",
    "stats", "exported_at",
}


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check_subject_document(test, base, entry):
    doc = load_json(base / entry["type"] / (entry["id"] + ".json"))
    test.assertEqual(doc["schema"], "dd.export/1")
    test.assertEqual(doc["id"], entry["id"])
    test.assertEqual(doc["type"], entry["type"])
    test.assertEqual(doc["name"], entry["name"])
    test.assertTrue(SUBJECT_REQUIRED <= set(doc),
                    "missing guaranteed keys: %s" % (SUBJECT_REQUIRED - set(doc)))
    test.assertEqual(sorted(doc["sections"]), sorted(doc["areas"]))
    return doc


def check_fixture_tree(test, base):
    """Index, data document, and subject documents are each shaped
    to the contract. Returns (index, data) for set comparisons."""
    index = load_json(base / "index.json")
    test.assertEqual(index["schema"], "dd.export.index/1")
    data = load_json(base / "data.json")
    test.assertEqual(data["schema"], "dd.data-export/1")
    for entry in index["subjects"]:
        test.assertTrue({"id", "type", "name", "exported_at"} <= set(entry))
        check_subject_document(test, base, entry)
    for record in data["subjects"]:
        test.assertTrue({"id", "type", "name", "facets", "links"} <= set(record))
    return index, data


class TestPinAndStoreSetup(unittest.TestCase):
    def test_submodule_pin_moved_off_the_pre_backend_revision(self):
        out = subprocess.run(
            ["git", "-C", str(ROOT), "ls-files", "-s", "tools/depthdriver"],
            capture_output=True, text=True, check=True).stdout.split()
        self.assertEqual(out[3], "tools/depthdriver")
        self.assertNotEqual(out[1], PRE_BACKEND_PIN)

    def test_game_config_selects_the_sqlite_backend(self):
        text = (ROOT / "depthdriver.toml").read_text(encoding="utf-8")
        self.assertIn('backend = "sqlite"', text)
        self.assertIn('schema = "dd.config/1"', text)

    def test_store_config_files_exist(self):
        # The content folder dd init laid down: types, recipes, style,
        # and the Build list it generated. (The SQLite database file
        # itself is created by DepthDriver on the first subject save —
        # reads never create it — so it is not part of this check.)
        for rel in ("depthdriver/types", "depthdriver/recipes",
                    "depthdriver/style/checks.yaml", "depthdriver/BUILD.md",
                    "depthdriver/lists.yaml"):
            self.assertTrue((ROOT / rel).exists(), rel)


class TestExportFixture(unittest.TestCase):
    def test_fixtures_are_marked_hand_made(self):
        # Every fixture tree says what it is, in its README and in
        # the data document's (non-contractual) generated note, so
        # no fixture can be mistaken for landed content.
        for base in (FIXTURE, FIXTURE_INCOMPLETE, FIXTURE_UNKNOWN_TYPE):
            readme = (base / "README.md").read_text(encoding="utf-8")
            self.assertIn("Hand-made", readme)
            data = load_json(base / "data.json")
            self.assertIn("HAND-MADE TEST FIXTURE", data["generated"])

    def test_index_data_and_subject_documents_agree(self):
        index, data = check_fixture_tree(self, FIXTURE)
        index_ids = sorted(e["id"] for e in index["subjects"])
        data_ids = sorted(s["id"] for s in data["subjects"])
        self.assertEqual(index_ids, data_ids)
        self.assertEqual(index_ids, ["camp-candle", "spike-check-pebble"])
        # Both documents' subject lists are sorted by id, as the
        # contract promises a reader it may rely on.
        self.assertEqual([e["id"] for e in index["subjects"]], index_ids)
        self.assertEqual([s["id"] for s in data["subjects"]], data_ids)

    def test_reader_validates_the_real_schema_identifications(self):
        text = (ROOT / "game" / "services" / "export_reader.gd").read_text(encoding="utf-8")
        for schema in ("dd.export.index/1", "dd.export/1", "dd.data-export/1"):
            self.assertIn(schema, text)
        self.assertIn("res://depthdriver/export", text)

    def test_reader_keeps_the_problem_classes_apart(self):
        text = (ROOT / "game" / "services" / "export_reader.gd").read_text(encoding="utf-8")
        for surface in ("corruption_problems", "completeness_problems",
                        "skipped_subjects", "is_ready"):
            self.assertIn(surface, text)


class TestIncompleteFixture(unittest.TestCase):
    def test_index_and_data_disagree_in_both_directions(self):
        index, data = check_fixture_tree(self, FIXTURE_INCOMPLETE)
        index_ids = {e["id"] for e in index["subjects"]}
        data_ids = {s["id"] for s in data["subjects"]}
        # ghost-lantern: indexed (with a document) but not in data.
        # spike-check-pebble: in data but never indexed or exported.
        self.assertEqual(index_ids - data_ids, {"ghost-lantern"})
        self.assertEqual(data_ids - index_ids, {"spike-check-pebble"})
        self.assertEqual(index_ids & data_ids, {"camp-candle"})


class TestUnknownTypeFixture(unittest.TestCase):
    def test_complete_with_one_type_the_game_does_not_know(self):
        index, data = check_fixture_tree(self, FIXTURE_UNKNOWN_TYPE)
        index_ids = sorted(e["id"] for e in index["subjects"])
        data_ids = sorted(s["id"] for s in data["subjects"])
        self.assertEqual(index_ids, data_ids)
        types = {e["id"]: e["type"] for e in index["subjects"]}
        self.assertEqual(types["first-panel"], "cutscene")
        schema = load_json(ROOT / "data" / "subjects" / "subject.schema.json")
        known = set(schema["properties"]["kind"]["enum"])
        self.assertNotIn("cutscene", known)
        self.assertIn(types["camp-candle"], known)


class TestPinnedFixture(unittest.TestCase):
    """The produced fixture: a real export of a scratch store,
    written by the pinned DepthDriver (see the fixture's README).
    It proves the reader against the producer's own output —
    including the data document's `flags`, `conditions` and
    `relations` keys, which the reader tolerates by ignoring —
    rather than against another hand-made tree."""

    def test_provenance_names_the_current_pin(self):
        import re
        readme = (FIXTURE_PINNED / "README.md").read_text(encoding="utf-8")
        self.assertIn("produced", readme.lower())
        match = re.search(r"\b[0-9a-f]{40}\b", readme)
        self.assertIsNotNone(match, "the fixture README names no producing pin")
        out = subprocess.run(
            ["git", "-C", str(ROOT), "ls-files", "-s", "tools/depthdriver"],
            capture_output=True, text=True, check=True).stdout.split()
        self.assertEqual(match.group(0), out[1],
                         "the fixture was not produced by the pinned DepthDriver")

    def test_tree_is_complete_and_consistent(self):
        index, data = check_fixture_tree(self, FIXTURE_PINNED)
        index_ids = sorted(e["id"] for e in index["subjects"])
        data_ids = sorted(s["id"] for s in data["subjects"])
        self.assertEqual(index_ids, data_ids)
        self.assertEqual(index_ids, ["pin-check-keeper", "pin-check-lantern",
                                     "pin-check-token"])
        self.assertEqual([e["id"] for e in index["subjects"]], index_ids)
        self.assertEqual([s["id"] for s in data["subjects"]], data_ids)

    def test_data_document_carries_the_new_keys(self):
        data = load_json(FIXTURE_PINNED / "data.json")
        flags = {f["id"]: f for f in data["flags"]}
        self.assertEqual(set(flags), {"pin-check-plain", "pin-check-quest"})
        self.assertEqual(flags["pin-check-quest"]["stages"],
                         ["started", "advanced", "done"])
        conditions = data["conditions"]
        self.assertEqual([c["id"] for c in conditions],
                         ["pin-check-gate", "pin-check-warded",
                          "pin-check-picked"])
        leaves = conditions[0]["all"]
        self.assertIn({"flag": "pin-check-quest", "stage": "advanced"}, leaves)
        history = [leaf["history"] for leaf in leaves if "history" in leaf]
        self.assertEqual(len(history), 1)
        self.assertEqual(history[0]["rel"], "wards")
        self.assertEqual(history[0]["interaction"], "lit")
        relations = data["relations"]
        self.assertEqual([r["id"] for r in relations], ["wards"])
        self.assertEqual(relations[0]["interactions"], ["lit", "watched"])
        self.assertEqual(relations[0]["props"], {"strength": "number"})
        records = {s["id"]: s for s in data["subjects"]}
        self.assertEqual(records["pin-check-lantern"]["links"],
                         [{"rel": "wards", "id": "pin-check-token",
                           "strength": 3}])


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
class TestExportReaderBehaviour(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)

    def test_export_reader_check_script(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/export_reader_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB EXPORT READER CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_boot_smoke_reports_the_reader_vital_sign(self):
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--", "--wdb-boot-smoke"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB READER SMOKE OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertIn("data_problems=0", result.stdout)


if __name__ == "__main__":
    unittest.main()

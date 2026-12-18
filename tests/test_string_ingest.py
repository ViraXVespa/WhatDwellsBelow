"""Tests for tools/ingest_strings.py — the subject-string ingest
(design/systems/localization.md, CM-systems-loc; roadmap item
3.3; the text-key junction in
design/content/content-pipeline.md).

Two halves, matching how this repo verifies everything else:

- Behavioural checks of the TOOL over synthetic exports in
  temporary directories: extraction takes exactly the wording
  the export carries (subject name, lore description, dialogue
  line text — never a bare key row, never an option), the
  source table's subject.* family is rewritten to match the
  export exactly (adds, updates, orphan removals), re-running
  is idempotent, and an export whose derived keys are illegal
  is refused loud with nothing written.
- A gate over the REAL tree: the source table's subject.*
  family matches the pinned fixture export's derived entries
  exactly — the junction's dangling/orphan check, pinned the
  way the translation pipeline's --check is pinned. The gate
  uses the tool's default export; when the first real export
  lands (roadmap item 1.5) and the ingest runs against it,
  the default moves with it.
"""

import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location(
    "ingest_strings_tool", ROOT / "tools" / "ingest_strings.py")
ing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ing)

PINNED = ROOT / "tests" / "fixtures" / "export-pinned"


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value), encoding="utf-8")


def make_export(base, subjects):
    """subjects: list of (type, doc, facets) — doc is the subject
    document dict, facets the data-document facet dict (or None
    for an empty facet set)."""
    export = Path(base) / "export"
    write_json(export / "index.json", {
        "format": "dd.data-export/1",
        "subjects": [{"id": doc["id"], "type": type_}
                     for type_, doc, _facets in subjects],
    })
    write_json(export / "data.json", {
        "format": "dd.data-export/1",
        "subjects": [{"id": doc["id"], "type": type_,
                      "name": doc.get("name"),
                      "facets": facets or {}}
                     for type_, doc, facets in subjects],
    })
    for type_, doc, _facets in subjects:
        write_json(export / type_ / f"{doc['id']}.json", doc)
    return export


def make_root(base, table):
    root = Path(base) / "root"
    strings = root / "data" / "strings"
    strings.mkdir(parents=True)
    write_json(strings / "languages.json",
               {"source": "en", "languages": [{"code": "en"}]})
    (strings / "en.json").write_text(
        ing.dump_source_table(table), encoding="utf-8")
    return root


KEEPER = {
    "id": "test-keeper",
    "type": "npc",
    "name": "Test Keeper",
    "dialog": [
        {"key": "pitch", "text": "Mind the lantern."},
        "loose-key-row",
        {"key": "no-text-row"},
    ],
}
KEEPER_FACETS = {"lore": {"description": "Keeps the test lantern."}}


class TestExtraction(unittest.TestCase):
    def test_extracts_exactly_the_carried_wording(self):
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", KEEPER, KEEPER_FACETS)])
            entries = ing.extract_text_entries(export)
        self.assertEqual(
            {k: v[2] for k, v in entries.items()},
            {
                "subject.test-keeper.name": "Test Keeper",
                "subject.test-keeper.facets.lore.description":
                    "Keeps the test lantern.",
                "subject.test-keeper.dialog.pitch": "Mind the lantern.",
            })

    def test_bare_key_rows_and_textless_rows_carry_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", KEEPER, KEEPER_FACETS)])
            entries = ing.extract_text_entries(export)
        self.assertNotIn("subject.test-keeper.dialog.loose-key-row",
                         entries)
        self.assertNotIn("subject.test-keeper.dialog.no-text-row",
                         entries)

    def test_illegal_derived_key_refuses_the_export(self):
        bad = dict(KEEPER, id="Test Keeper")
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", bad, None)])
            with self.assertRaises(ing.IngestError):
                ing.extract_text_entries(export)

    def test_conflicting_wording_for_one_key_refuses(self):
        doc = dict(KEEPER, dialog=[
            {"key": "pitch", "text": "One wording."},
            {"key": "pitch", "text": "Another wording."},
        ])
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", doc, None)])
            with self.assertRaises(ing.IngestError):
                ing.extract_text_entries(export)

    def test_missing_subject_document_refuses(self):
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", KEEPER, None)])
            (export / "npc" / "test-keeper.json").unlink()
            with self.assertRaises(ing.IngestError):
                ing.extract_text_entries(export)


class TestIngest(unittest.TestCase):
    def test_family_rewritten_exactly_and_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            export = make_export(tmp, [("npc", KEEPER, KEEPER_FACETS)])
            root = make_root(tmp, {
                "menu.new_game": "New Game",
                "subject.test-keeper.name": "Old Name",
                "subject.gone-subject.name": "Ghost",
            })
            report = ing.ingest(root, export)
            self.assertEqual(report["added"], [
                "subject.test-keeper.dialog.pitch",
                "subject.test-keeper.facets.lore.description",
            ])
            self.assertEqual(report["updated"],
                             ["subject.test-keeper.name"])
            self.assertEqual(report["removed"],
                             ["subject.gone-subject.name"])
            table = json.loads(
                (root / "data" / "strings" / "en.json")
                .read_text(encoding="utf-8"))
            self.assertEqual(table["menu.new_game"], "New Game")
            self.assertEqual(table["subject.test-keeper.name"],
                             "Test Keeper")
            self.assertNotIn("subject.gone-subject.name", table)
            before = (root / "data" / "strings" / "en.json").read_bytes()
            again = ing.ingest(root, export)
            self.assertFalse(again["written"])
            self.assertEqual(
                (root / "data" / "strings" / "en.json").read_bytes(),
                before)


class TestCheckProblems(unittest.TestCase):
    def test_dangling_missing_differing_and_orphaned(self):
        entries = {
            "subject.a.name": ("a", "name", "A"),
            "subject.b.name": ("b", "name", "B"),
            "subject.c.name": ("c", "name", "C"),
        }
        table = {
            "menu.new_game": "New Game",
            "subject.a.name": "A",
            "subject.b.name": "Stale B",
            "subject.ghost.name": "Ghost",
        }
        problems = ing.check_problems(entries, table)
        text = "\n".join(problems)
        self.assertEqual(len(problems), 3)
        self.assertIn("subject 'c'", text)          # missing: dangling
        self.assertIn("subject 'b'", text)          # differing: dangling
        self.assertIn("orphaned subject string: 'subject.ghost.name'",
                      text)
        self.assertNotIn("menu.new_game", text)     # not the family's

    def test_clean_tree_reports_no_problems(self):
        entries = {"subject.a.name": ("a", "name", "A")}
        self.assertEqual(
            ing.check_problems(entries, {"subject.a.name": "A"}), [])


class TestRealTreeGate(unittest.TestCase):
    def test_source_family_matches_the_pinned_export_exactly(self):
        entries = ing.extract_text_entries(PINNED)
        _source, _path, table = ing.load_source_table(
            ROOT / "data" / "strings")
        self.assertEqual(ing.check_problems(entries, table), [])

    def test_the_pinned_fixture_lands_its_four_keys(self):
        entries = ing.extract_text_entries(PINNED)
        self.assertEqual(
            {k: v[2] for k, v in entries.items()},
            {
                "subject.pin-check-keeper.name": "Pin Check Keeper",
                "subject.pin-check-keeper.dialog.pitch":
                    "The lantern minds itself, mostly. "
                    "Ask, and it is lit.",
                "subject.pin-check-lantern.name": "Pin Check Lantern",
                "subject.pin-check-token.name": "Pin Check Token",
            })

    def test_check_cli_is_clean_on_the_real_tree(self):
        result = subprocess.run(
            [sys.executable, str(ROOT / "tools" / "ingest_strings.py"),
             "--check"],
            capture_output=True, text=True)
        self.assertEqual(result.returncode, 0,
                         result.stdout + result.stderr)
        self.assertIn("matches", result.stdout)


if __name__ == "__main__":
    unittest.main()

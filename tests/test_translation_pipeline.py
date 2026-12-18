"""Tests for the automated translation pipeline
(design/systems/localization.md, CM-systems-loc; roadmap item
3.2).

Run from the repo root:  python3 -m unittest discover -s tests

The pipeline (tools/translate.py) syncs the per-language string
tables under data/strings/ to the English source table: missing
keys are drafted by a pluggable engine and marked as machine
drafts in the value, reviewed strings are adopted by edit and
never overwritten, source changes refresh drafts and flag finals
stale, orphans are removed, and placeholder tokens must survive
per key. These tests pin that behaviour against fixture trees,
plus the prove-gate half: the real tree must pass the pipeline's
own --check (no missing keys, no orphans, no token mismatches),
the same way test_data_layer pins the real tree against
tools/validate_data.py.
"""

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location(
    "translate_tool", REPO_ROOT / "tools" / "translate.py")
translate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(translate)

SOURCE_STRINGS = {
    "game.title": "What Dwells Below",
    "menu.back": "Back",
    "quest.title.cull": "Cull {count} {target}",
}


def write_json(path, value, compact=False):
    if compact:
        text = json.dumps(value, ensure_ascii=False, sort_keys=True,
                          separators=(",", ":")) + "\n"
    else:
        text = json.dumps(value, ensure_ascii=False, sort_keys=True,
                          indent=2) + "\n"
    path.write_text(text, encoding="utf-8")


class FixtureTree:
    """A minimal repo tree: en source plus es/de targets."""

    def __init__(self, test):
        self._tmp = tempfile.TemporaryDirectory()
        test.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        self.strings = self.root / "data" / "strings"
        self.strings.mkdir(parents=True)
        write_json(self.strings / "languages.json", {
            "source": "en",
            "languages": [{"code": "en", "name": "English"},
                          {"code": "es", "name": "Spanish"},
                          {"code": "de", "name": "German"}]})
        self.set_source(SOURCE_STRINGS)
        write_json(self.strings / "es.json", {}, compact=True)
        write_json(self.strings / "de.json", {}, compact=True)

    def set_source(self, table):
        write_json(self.strings / "en.json", table, compact=True)

    def source(self):
        return json.loads((self.strings / "en.json").read_text(
            encoding="utf-8"))

    def table(self, code):
        return json.loads((self.strings / f"{code}.json").read_text(
            encoding="utf-8"))

    def set_table(self, code, table):
        write_json(self.strings / f"{code}.json", table, compact=True)

    def state(self):
        return json.loads((self.strings / "translation-state.json")
                          .read_text(encoding="utf-8"))

    def sync(self):
        return translate.run_sync(
            self.strings, translate.ENGINES["offline"])

    def check(self):
        return translate.run_check(self.strings)


class FirstRunTests(unittest.TestCase):
    def test_first_run_drafts_every_key_marked(self):
        tree = FixtureTree(self)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        for code in ("es", "de"):
            self.assertEqual(
                sorted(report[code]["drafted"]), sorted(SOURCE_STRINGS))
            table = tree.table(code)
            self.assertEqual(set(table), set(SOURCE_STRINGS))
            for key, text in SOURCE_STRINGS.items():
                self.assertEqual(
                    table[key], translate.DRAFT_PREFIX + text, key)
            records = tree.state()["languages"][code]
            for key in SOURCE_STRINGS:
                self.assertEqual(records[key]["status"], "draft")
                self.assertEqual(records[key]["engine"], "offline")

    def test_second_run_changes_nothing(self):
        tree = FixtureTree(self)
        tree.sync()
        before = {p.name: p.read_bytes()
                  for p in tree.strings.glob("*.json")}
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        after = {p.name: p.read_bytes()
                 for p in tree.strings.glob("*.json")}
        self.assertEqual(before, after)
        for code in ("es", "de"):
            self.assertEqual(report[code]["unchanged"],
                             len(SOURCE_STRINGS))
            self.assertEqual(report[code]["drafted"], [])

    def test_new_source_key_drafts_only_that_key(self):
        tree = FixtureTree(self)
        tree.sync()
        source = tree.source()
        source["menu.new_game"] = "New Game"
        tree.set_source(source)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        for code in ("es", "de"):
            self.assertEqual(report[code]["drafted"], ["menu.new_game"])
            self.assertEqual(tree.table(code)["menu.new_game"],
                             translate.DRAFT_PREFIX + "New Game")


class StalenessTests(unittest.TestCase):
    def _adopt_final(self, tree, code="es", key="menu.back",
                     text="Atrás"):
        table = tree.table(code)
        table[key] = text
        tree.set_table(code, table)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        self.assertIn(key, report[code]["adopted"])
        record = tree.state()["languages"][code][key]
        self.assertEqual(record["status"], "final")
        return record

    def test_hand_edit_is_adopted_as_final_and_kept(self):
        tree = FixtureTree(self)
        tree.sync()
        self._adopt_final(tree)
        self.assertEqual(tree.table("es")["menu.back"], "Atrás")
        # And a further run leaves the reviewed string alone.
        report, _ = tree.sync()
        self.assertEqual(tree.table("es")["menu.back"], "Atrás")
        self.assertEqual(report["es"]["unchanged"], len(SOURCE_STRINGS))

    def test_source_change_refreshes_drafts(self):
        tree = FixtureTree(self)
        tree.sync()
        source = tree.source()
        source["menu.back"] = "Go back"
        tree.set_source(source)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        self.assertIn("menu.back", report["es"]["refreshed"])
        self.assertEqual(tree.table("es")["menu.back"],
                         translate.DRAFT_PREFIX + "Go back")

    def test_source_change_flags_final_stale_without_touching_it(self):
        tree = FixtureTree(self)
        tree.sync()
        self._adopt_final(tree)
        source = tree.source()
        source["menu.back"] = "Go back"
        tree.set_source(source)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        self.assertIn("menu.back", report["es"]["stale"])
        self.assertEqual(tree.table("es")["menu.back"], "Atrás")
        record = tree.state()["languages"]["es"]["menu.back"]
        self.assertEqual(record["status"], "stale")
        # --check passes but warns about the stale string.
        problems, warnings = tree.check()
        self.assertEqual(problems, [])
        self.assertTrue(any("menu.back" in w and "stale" in w
                            for w in warnings), warnings)

    def test_reviewing_a_stale_string_makes_it_final(self):
        tree = FixtureTree(self)
        tree.sync()
        self._adopt_final(tree)
        source = tree.source()
        source["menu.back"] = "Go back"
        tree.set_source(source)
        tree.sync()
        table = tree.table("es")
        table["menu.back"] = "Volver"
        tree.set_table("es", table)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        self.assertIn("menu.back", report["es"]["adopted"])
        record = tree.state()["languages"]["es"]["menu.back"]
        self.assertEqual(record["status"], "final")
        self.assertEqual(record["source_hash"],
                         translate.source_hash("Go back"))


class OrphanTests(unittest.TestCase):
    def test_orphans_are_removed_and_reported(self):
        tree = FixtureTree(self)
        tree.sync()
        table = tree.table("es")
        table["bogus.key"] = "Huérfano"
        tree.set_table("es", table)
        report, problems = tree.sync()
        self.assertEqual(problems, [])
        self.assertEqual(report["es"]["orphans"], ["bogus.key"])
        self.assertNotIn("bogus.key", tree.table("es"))
        self.assertNotIn("bogus.key",
                         tree.state()["languages"]["es"])

    def test_check_fails_on_an_orphan(self):
        tree = FixtureTree(self)
        tree.sync()
        table = tree.table("de")
        table["bogus.key"] = "Waise"
        tree.set_table("de", table)
        problems, _ = tree.check()
        self.assertTrue(any("bogus.key" in p and "orphan" in p
                            for p in problems), problems)


class CheckModeTests(unittest.TestCase):
    def test_check_passes_on_a_synced_tree(self):
        tree = FixtureTree(self)
        tree.sync()
        problems, warnings = tree.check()
        self.assertEqual(problems, [])
        self.assertEqual(warnings, [])

    def test_check_fails_on_a_missing_key(self):
        tree = FixtureTree(self)
        tree.sync()
        table = tree.table("es")
        del table["menu.back"]
        tree.set_table("es", table)
        problems, _ = tree.check()
        self.assertTrue(any("menu.back" in p and "missing" in p
                            for p in problems), problems)

    def test_check_fails_on_a_token_mismatch(self):
        tree = FixtureTree(self)
        tree.sync()
        table = tree.table("es")
        table["quest.title.cull"] = "Eliminar objetivo"
        tree.set_table("es", table)
        problems, _ = tree.check()
        self.assertTrue(any("quest.title.cull" in p and "token" in p
                            for p in problems), problems)


class TokenParityTests(unittest.TestCase):
    def test_sync_refuses_a_translation_that_drops_tokens(self):
        tree = FixtureTree(self)
        tree.sync()
        before = (tree.strings / "es.json").read_bytes()
        table = tree.table("es")
        table["quest.title.cull"] = "Eliminar objetivo"
        tree.set_table("es", table)
        edited = (tree.strings / "es.json").read_bytes()
        _, problems = tree.sync()
        self.assertTrue(any("quest.title.cull" in p for p in problems),
                        problems)
        # The broken language was not rewritten by the run: the
        # file still holds exactly the hand-edited bytes.
        self.assertEqual((tree.strings / "es.json").read_bytes(), edited)
        self.assertNotEqual(before, edited)

    def test_tokens_extracts_braces_and_percent_codes(self):
        self.assertEqual(
            translate.tokens("Cull {count} {target} for %d gold %%"),
            ["%%", "%d", "{count}", "{target}"])


class RealTreeTests(unittest.TestCase):
    def test_real_tree_passes_the_pipeline_check(self):
        problems, warnings = translate.run_check(
            REPO_ROOT / "data" / "strings")
        self.assertEqual(problems, [])
        self.assertEqual(warnings, [])

    def test_every_real_table_is_complete_and_marked_or_final(self):
        strings = REPO_ROOT / "data" / "strings"
        source = translate.load_table(strings, "en")
        _, codes = translate.load_registry(strings)
        state = translate.load_state(strings)
        for code in codes:
            if code == "en":
                continue
            table = translate.load_table(strings, code)
            self.assertEqual(set(table), set(source), code)
            for key, record in state["languages"][code].items():
                self.assertIn(record["status"],
                              ("draft", "final", "stale"))
                if record["status"] == "draft":
                    self.assertTrue(
                        table[key].startswith(translate.DRAFT_PREFIX),
                        f"{code}:{key} is a draft but unmarked")


if __name__ == "__main__":
    unittest.main()

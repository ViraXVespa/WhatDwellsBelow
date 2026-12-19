"""Tests for tools/check_selection.py (protocol/test-selection.md,
CM-tooling-repo-checks; issue #372).

The adapter reads the carried selection's verdict out of the
instrument's RESULT line. These tests pin that read against
recorded RESULT lines: a full verdict (whose own selected
list names the whole suite and must not be mistaken for a
run list), a subset, an empty selection, and the unreadable
shapes — no RESULT line, no full_suite field, a selected
field that is not a list of names — each of which must read
as no verdict, never as a default to either side. The
instrument runs themselves are the workflow's proof, not
these tests'.
"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import check_selection


FULL_LINE = (
    "RESULT PASS selected=['tests.test_combat', 'tests.test_skeleton'] "
    "derivations={'tests.test_combat': 'unmapped change: game/x.gd'} "
    "full_suite=True changed=['game/x.gd'] judged_by=gameright-prove"
)
SUBSET_LINE = (
    "RESULT PASS selected=['tests.test_combat'] "
    "derivations={'tests.test_combat': 'the changed file is itself a test'} "
    "full_suite=False changed=['tests/test_combat.py'] judged_by=gameright-prove"
)
EMPTY_LINE = (
    "RESULT PASS selected=[] derivations={} "
    "full_suite=False changed=['protocol/test-selection.md'] "
    "judged_by=gameright-prove"
)


class TestParseResult(unittest.TestCase):
    def test_full_verdict_ignores_the_whole_suite_list(self):
        self.assertEqual(
            check_selection.parse_result(FULL_LINE), ("full", [])
        )

    def test_subset_verdict_names_the_selected_modules(self):
        self.assertEqual(
            check_selection.parse_result(SUBSET_LINE),
            ("subset", ["tests.test_combat"]),
        )

    def test_empty_selection_is_a_subset_of_none(self):
        self.assertEqual(
            check_selection.parse_result(EMPTY_LINE), ("subset", [])
        )

    def test_the_verdict_line_is_found_among_other_output(self):
        stdout = "affected: 1 changed file(s)\n" + SUBSET_LINE + "\n"
        self.assertEqual(
            check_selection.parse_result(stdout),
            ("subset", ["tests.test_combat"]),
        )

    def test_no_result_line_is_no_verdict(self):
        self.assertIsNone(check_selection.parse_result("affected: none\n"))

    def test_no_full_suite_field_is_no_verdict(self):
        line = "RESULT PASS selected=[] changed=[] judged_by=gameright-prove"
        self.assertIsNone(check_selection.parse_result(line))

    def test_unparseable_selected_field_is_no_verdict(self):
        line = "RESULT PASS selected=[unquoted] full_suite=False changed=[]"
        self.assertIsNone(check_selection.parse_result(line))

    def test_non_name_selected_entries_are_no_verdict(self):
        line = "RESULT PASS selected=[1, 2] full_suite=False changed=[]"
        self.assertIsNone(check_selection.parse_result(line))


if __name__ == "__main__":
    unittest.main()

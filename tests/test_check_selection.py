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

The lines spelled in the instrument's own printed form (the
*_PRINTED fixtures) pin the line's quoting grammar: the
formatter wraps a value in double quotes exactly when its
text holds whitespace, so a selected list of two or more
names — whose spelling holds ", " — prints quoted, and the
read must take that spelling too (the step-51 re-read's
finding, PR #424: the read once took only the bare
spelling, and every subset of two or more suites read as
no verdict).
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
# The instrument's own printed form: a value whose text
# holds whitespace prints wrapped in double quotes, so the
# two-or-more-name selected lists below print quoted, the
# one-name list bare, and derivations/changed follow the
# same rule. Spelled as the live judge prints them (the
# step-51 addendum quotes a line of this shape verbatim).
SUBSET_ONE_PRINTED = (
    "RESULT PASS selected=['tests.test_skeleton'] "
    "derivations=\"{'tests.test_skeleton': 'always-run: its "
    "verdict depends on the tree as a whole'}\" "
    "full_suite=False changed=['protocol/test-selection.md'] "
    "judged_by=gameright-prove judge_version=0.3.8"
)
SUBSET_TWO_PRINTED = (
    "RESULT PASS "
    "selected=\"['tests.test_combat', 'tests.test_skeleton']\" "
    "derivations=\"{'tests.test_combat': 'the changed file is "
    "itself a test', 'tests.test_skeleton': 'always-run: its "
    "verdict depends on the tree as a whole'}\" "
    "full_suite=False changed=['tests/test_combat.py'] "
    "judged_by=gameright-prove judge_version=0.3.8"
)
SUBSET_THREE_PRINTED = (
    "RESULT PASS "
    "selected=\"['tests.test_combat', 'tests.test_menus', "
    "'tests.test_skeleton']\" "
    "derivations=\"{'tests.test_combat': 'the changed file is "
    "itself a test', 'tests.test_menus': 'the changed file is "
    "itself a test', 'tests.test_skeleton': 'always-run: its "
    "verdict depends on the tree as a whole'}\" "
    "full_suite=False "
    "changed=\"['tests/test_combat.py', 'tests/test_menus.py']\" "
    "judged_by=gameright-prove judge_version=0.3.8"
)
FULL_PRINTED = (
    "RESULT PASS "
    "selected=\"['tests.test_combat', 'tests.test_menus', "
    "'tests.test_skeleton']\" "
    "derivations=\"{'tests.test_combat': 'unmapped change: "
    "game/services/save.gd'}\" "
    "full_suite=True changed=['game/services/save.gd'] "
    "judged_by=gameright-prove judge_version=0.3.8"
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

    def test_one_name_subset_in_the_printed_form(self):
        self.assertEqual(
            check_selection.parse_result(SUBSET_ONE_PRINTED),
            ("subset", ["tests.test_skeleton"]),
        )

    def test_two_name_subset_in_the_printed_form(self):
        self.assertEqual(
            check_selection.parse_result(SUBSET_TWO_PRINTED),
            ("subset", ["tests.test_combat", "tests.test_skeleton"]),
        )

    def test_larger_subset_in_the_printed_form(self):
        self.assertEqual(
            check_selection.parse_result(SUBSET_THREE_PRINTED),
            (
                "subset",
                [
                    "tests.test_combat",
                    "tests.test_menus",
                    "tests.test_skeleton",
                ],
            ),
        )

    def test_full_verdict_in_the_printed_form(self):
        self.assertEqual(
            check_selection.parse_result(FULL_PRINTED), ("full", [])
        )

    def test_quoted_unparseable_selected_is_no_verdict(self):
        line = (
            'RESULT PASS selected="[unquoted]" '
            "full_suite=False changed=[]"
        )
        self.assertIsNone(check_selection.parse_result(line))


if __name__ == "__main__":
    unittest.main()

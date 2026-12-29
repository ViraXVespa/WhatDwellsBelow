"""Tests for tools/check_selection.py (protocol/test-selection.md,
CM-tooling-repo-checks; issue #372).

The adapter reads the carried selection's verdict out of the
instrument's output. These tests pin that read against the
instrument's settled form (GR #1554): the RESULT line carries
full_suite and the selected count — never the list — and the
selected modules stand in the body lines above it, each named
with its derivation. The read takes the modules from those
lines and holds them against the count. A full verdict (whose
body names the whole suite and must not be mistaken for a run
list), a subset, an empty selection, and the unreadable
shapes — no RESULT line, no full_suite field, a selected
field that is not a count, a body that disagrees with its
count — each read as their verdict or as no verdict, never as
a default to either side. The instrument runs themselves are
the workflow's proof, not these tests'.

The fixtures are spelled as the live judge prints them
(recorded from a real run of `gameright prove affected-tests
--pr`): the header's selection figure, one indented line per
selected module with its derivation, the run plan's own
indented lines (a `suite:` line is not a module line), and
the RESULT line closing the output.
"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import check_selection


SUBSET_OUTPUT = (
    "affected: 2 changed file(s), 2 of 30 test(s) selected "
    "(PR selection: affected + always-run).\n"
    "  tests.test_combat — the changed file is itself a test\n"
    "  tests.test_menus — the changed file is itself a test\n"
    "affected: run plan — 1 of 1 suite(s) run (1 selected by "
    "the change, 0 always-run).\n"
    "  suite: tests — selected by the change\n"
    "affected: precision — 1 of 1 selected suite(s) touch the "
    "change; coverage — 1 of 1 touched suite(s) run.\n"
    "RESULT PASS selected=2 full_suite=False changed=2 "
    "suites=['tests'] suites_affected=['tests'] "
    "suites_always=[] suites_touched=['tests'] "
    "precision=\"[1, 1]\" coverage=\"[1, 1]\" "
    "judged_by=gameright-prove judge_version=0.3.9"
)
FULL_OUTPUT = (
    "affected: 1 changed file(s), 2 of 2 test(s) selected "
    "(the whole suite) (PR selection: affected + always-run).\n"
    "  tests.test_combat — unmapped change: game/x.gd\n"
    "  tests.test_menus — unmapped change: game/x.gd\n"
    "RESULT PASS selected=2 full_suite=True changed=1 "
    "judged_by=gameright-prove judge_version=0.3.9"
)
EMPTY_OUTPUT = (
    "affected: 1 changed file(s), 0 of 30 test(s) selected "
    "(PR selection: affected + always-run).\n"
    "  (no unit tests touch this change; the guards and the "
    "always-run set are its verdict)\n"
    "RESULT PASS selected=0 full_suite=False changed=1 "
    "suites=[] suites_affected=[] suites_always=[] "
    "suites_touched=[] judged_by=gameright-prove "
    "judge_version=0.3.9"
)


class TestParseResult(unittest.TestCase):
    def test_subset_verdict_names_the_selected_modules(self):
        self.assertEqual(
            check_selection.parse_result(SUBSET_OUTPUT),
            ("subset", ["tests.test_combat", "tests.test_menus"]),
        )

    def test_full_verdict_ignores_the_whole_suite_list(self):
        self.assertEqual(
            check_selection.parse_result(FULL_OUTPUT), ("full", [])
        )

    def test_empty_selection_is_a_subset_of_none(self):
        self.assertEqual(
            check_selection.parse_result(EMPTY_OUTPUT), ("subset", [])
        )

    def test_no_result_line_is_no_verdict(self):
        self.assertIsNone(
            check_selection.parse_result("affected: none\n")
        )

    def test_no_full_suite_field_is_no_verdict(self):
        line = "RESULT PASS selected=0 changed=1 judged_by=gameright-prove"
        self.assertIsNone(check_selection.parse_result(line))

    def test_a_list_selected_field_is_no_verdict(self):
        # The pre-#1554 spelling: the list on the RESULT line.
        # The settled form carries the count there; a list in
        # its place is a line this read does not know.
        stdout = (
            "  tests.test_combat — the changed file is itself a test\n"
            "RESULT PASS selected=['tests.test_combat'] "
            "full_suite=False changed=1 judged_by=gameright-prove"
        )
        self.assertIsNone(check_selection.parse_result(stdout))

    def test_no_selected_field_is_no_verdict(self):
        line = "RESULT PASS full_suite=False changed=1"
        self.assertIsNone(check_selection.parse_result(line))

    def test_a_body_short_of_its_count_is_no_verdict(self):
        stdout = (
            "  tests.test_combat — the changed file is itself a test\n"
            "RESULT PASS selected=2 full_suite=False changed=1 "
            "judged_by=gameright-prove"
        )
        self.assertIsNone(check_selection.parse_result(stdout))

    def test_a_body_beyond_its_count_is_no_verdict(self):
        stdout = (
            "  tests.test_combat — the changed file is itself a test\n"
            "  tests.test_menus — the changed file is itself a test\n"
            "RESULT PASS selected=1 full_suite=False changed=1 "
            "judged_by=gameright-prove"
        )
        self.assertIsNone(check_selection.parse_result(stdout))


if __name__ == "__main__":
    unittest.main()

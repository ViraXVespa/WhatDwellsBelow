"""Tests for tools/run_checks.py (protocol/check-surface.md,
CM-tooling-repo-checks; issue #374).

The runner's reporting core: suite discovery names the
modules discover would load, the result line names every
failing suite, and the job-summary table puts the failures
on the run's face. The subprocess runs themselves are the
workflow's proof, not these tests'.
"""

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


runner = _load("run_checks", "tools/run_checks.py")


class SuiteDiscoveryTests(unittest.TestCase):
    def test_names_test_modules_sorted(self):
        with tempfile.TemporaryDirectory() as tmp:
            tests = Path(tmp)
            (tests / "test_zeta.py").write_text("", encoding="utf-8")
            (tests / "test_alpha.py").write_text("", encoding="utf-8")
            (tests / "helper.py").write_text("", encoding="utf-8")
            (tests / "test_notes.txt").write_text("", encoding="utf-8")
            self.assertEqual(
                runner.suite_modules(tests),
                ["tests.test_alpha", "tests.test_zeta"],
            )


class ChosenModulesTests(unittest.TestCase):
    DISCOVERED = ["tests.test_alpha", "tests.test_beta", "tests.test_zeta"]

    def test_no_request_runs_everything_discovered(self):
        modules, unknown = runner.chosen_modules(self.DISCOVERED, [])
        self.assertEqual(modules, self.DISCOVERED)
        self.assertEqual(unknown, [])

    def test_a_request_runs_named_modules_in_discovery_order(self):
        modules, unknown = runner.chosen_modules(
            self.DISCOVERED, ["tests.test_zeta", "tests.test_alpha"]
        )
        self.assertEqual(modules, ["tests.test_alpha", "tests.test_zeta"])
        self.assertEqual(unknown, [])

    def test_an_unknown_name_is_named_not_dropped(self):
        modules, unknown = runner.chosen_modules(
            self.DISCOVERED, ["tests.test_alpha", "tests.test_missing"]
        )
        self.assertEqual(modules, ["tests.test_alpha"])
        self.assertEqual(unknown, ["tests.test_missing"])


class SkippedCountTests(unittest.TestCase):
    def test_plain_ok_has_no_skips(self):
        self.assertEqual(runner.skipped_count("Ran 3 tests in 0.1s\n\nOK\n"), 0)

    def test_ok_with_skips_reads_the_count(self):
        self.assertEqual(
            runner.skipped_count("Ran 9 tests in 0.1s\n\nOK (skipped=4)\n"), 4
        )

    def test_failed_verdict_still_reads_its_skips(self):
        self.assertEqual(
            runner.skipped_count(
                "Ran 9 tests in 0.1s\n\nFAILED (failures=1, skipped=2)\n"
            ),
            2,
        )

    def test_no_verdict_line_reads_zero(self):
        self.assertEqual(runner.skipped_count("boom\nno verdict here\n"), 0)

    def test_skipped_text_outside_the_verdict_is_not_a_count(self):
        self.assertEqual(
            runner.skipped_count("a note: skipped=7 tests today\n\nOK\n"), 0
        )


class SummarizeTests(unittest.TestCase):
    def test_all_pass_reports_no_failures(self):
        failures, line = runner.summarize(
            [
                ("tests.test_a", True, "", 0.5, 0),
                ("tests.test_b", True, "", 1.5, 0),
            ]
        )
        self.assertEqual(failures, [])
        self.assertEqual(
            line,
            "RESULT PASS suites=2 failures=0 "
            "durations=tests.test_a:0.5s,tests.test_b:1.5s skipped=0",
        )

    def test_failures_are_named_on_the_result_line(self):
        failures, line = runner.summarize(
            [
                ("tests.test_a", True, "", 0.5, 0),
                ("tests.test_b", False, "boom", 1.5, 0),
                ("tests.test_c", False, "bang", 2.5, 0),
            ]
        )
        self.assertEqual(failures, ["tests.test_b", "tests.test_c"])
        self.assertIn("RESULT FAIL suites=3 failures=2", line)
        self.assertIn("failing=tests.test_b,tests.test_c", line)

    def test_every_suite_duration_is_on_the_result_line(self):
        _, line = runner.summarize(
            [
                ("tests.test_a", True, "", 12.34, 0),
                ("tests.test_b", True, "", 0.04, 0),
            ]
        )
        self.assertIn("tests.test_a:12.3s", line)
        self.assertIn("tests.test_b:0.0s", line)

    def test_skips_are_totalled_and_their_suites_named(self):
        _, line = runner.summarize(
            [
                ("tests.test_a", True, "", 0.5, 0),
                ("tests.test_b", True, "", 1.5, 21),
                ("tests.test_c", True, "", 2.5, 3),
            ]
        )
        self.assertIn("skipped=24", line)
        self.assertIn("skipped_suites=tests.test_b,tests.test_c", line)

    def test_a_full_green_names_no_skipped_suites(self):
        _, line = runner.summarize([("tests.test_a", True, "", 0.5, 0)])
        self.assertIn("skipped=0", line)
        self.assertNotIn("skipped_suites", line)


class SummaryMarkdownTests(unittest.TestCase):
    def test_failing_suites_lead_the_summary(self):
        md = runner.summary_markdown(
            [
                ("tests.test_a", True, "", 0.5, 0),
                ("tests.test_b", False, "boom", 1.5, 0),
            ]
        )
        self.assertIn("Failing: `tests.test_b`", md)
        self.assertIn("| `tests.test_a` | PASS | 0.5s | 0 |", md)
        self.assertIn("| `tests.test_b` | **FAIL** | 1.5s | 0 |", md)

    def test_clean_summary_names_no_failures(self):
        md = runner.summary_markdown([("tests.test_a", True, "", 0.5, 0)])
        self.assertNotIn("Failing:", md)

    def test_skipped_suites_lead_the_summary_with_counts(self):
        md = runner.summary_markdown(
            [
                ("tests.test_a", True, "", 0.5, 0),
                ("tests.test_b", True, "", 1.5, 21),
            ]
        )
        self.assertIn("Skipped in: `tests.test_b` (21)", md)
        self.assertIn("| `tests.test_b` | PASS | 1.5s | 21 |", md)

    def test_a_full_green_names_no_skipped_suites(self):
        md = runner.summary_markdown([("tests.test_a", True, "", 0.5, 0)])
        self.assertNotIn("Skipped in:", md)


if __name__ == "__main__":
    unittest.main()

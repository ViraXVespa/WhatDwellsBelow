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


class SummarizeTests(unittest.TestCase):
    def test_all_pass_reports_no_failures(self):
        failures, line = runner.summarize(
            [("tests.test_a", True, "", 0.5), ("tests.test_b", True, "", 1.5)]
        )
        self.assertEqual(failures, [])
        self.assertEqual(
            line,
            "RESULT PASS suites=2 failures=0 "
            "durations=tests.test_a:0.5s,tests.test_b:1.5s",
        )

    def test_failures_are_named_on_the_result_line(self):
        failures, line = runner.summarize(
            [
                ("tests.test_a", True, "", 0.5),
                ("tests.test_b", False, "boom", 1.5),
                ("tests.test_c", False, "bang", 2.5),
            ]
        )
        self.assertEqual(failures, ["tests.test_b", "tests.test_c"])
        self.assertIn("RESULT FAIL suites=3 failures=2", line)
        self.assertIn("failing=tests.test_b,tests.test_c", line)

    def test_every_suite_duration_is_on_the_result_line(self):
        _, line = runner.summarize(
            [("tests.test_a", True, "", 12.34), ("tests.test_b", True, "", 0.04)]
        )
        self.assertIn("tests.test_a:12.3s", line)
        self.assertIn("tests.test_b:0.0s", line)


class SummaryMarkdownTests(unittest.TestCase):
    def test_failing_suites_lead_the_summary(self):
        md = runner.summary_markdown(
            [("tests.test_a", True, "", 0.5), ("tests.test_b", False, "boom", 1.5)]
        )
        self.assertIn("Failing: `tests.test_b`", md)
        self.assertIn("| `tests.test_a` | PASS | 0.5s |", md)
        self.assertIn("| `tests.test_b` | **FAIL** | 1.5s |", md)

    def test_clean_summary_names_no_failures(self):
        md = runner.summary_markdown([("tests.test_a", True, "", 0.5)])
        self.assertNotIn("Failing:", md)


if __name__ == "__main__":
    unittest.main()

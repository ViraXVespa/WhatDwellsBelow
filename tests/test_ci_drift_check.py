"""Tests for the workflow splitter in tools/ci_drift_check.py
(protocol/check-surface.md, CM-tooling-repo-checks).

The drift splitter takes a generated workflow apart into
preamble + job blocks the way the check compares them:
provisioning steps are stripped from every job block, and
trailing comment lines are detached from the blocks into the
file-level tail (the generator's notes). These tests stood in
tests/test_caps_ratchet.py beside the caps ratchet's tests
until the ratchet retired in the native caps adoption
(issue #396); the ratchet's own tests retired with their
subject, and the splitter tests — which were never caps
debt — moved here.
"""

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


drift = _load("ci_drift_check", "tools/ci_drift_check.py")


class DriftSplitTests(unittest.TestCase):
    TEXT = (
        "# header\nname: GameRight checks\n\njobs:\n"
        "  roadmap:\n    runs-on: ubuntu-latest\n\n"
        "  contracts:\n    runs-on: ubuntu-latest\n"
    )

    def test_splits_preamble_and_jobs(self):
        preamble, jobs, tail = drift.split_workflow(self.TEXT)
        self.assertTrue(preamble.endswith("jobs:"))
        self.assertEqual(sorted(jobs), ["contracts", "roadmap"])
        self.assertIn("runs-on", jobs["roadmap"])
        self.assertEqual(tail, "")

    def test_no_jobs_section_is_none(self):
        preamble, jobs, tail = drift.split_workflow("name: only\n")
        self.assertIsNone(preamble)
        self.assertEqual(jobs, {})
        self.assertEqual(tail, "")

    def test_provisioning_steps_are_stripped(self):
        text = (
            "name: x\n\njobs:\n"
            "  roadmap:\n    runs-on: ubuntu-latest\n    steps:\n"
            "      - uses: actions/checkout@v4\n"
            "        with:\n"
            "          repository: ViraXVespa/GameRight\n"
            "          path: .coupling/GameRight\n"
            "      - name: Check the roadmap\n"
            "        run: gameright doc roadmap check --root .\n"
        )
        _, jobs, _ = drift.split_workflow(text)
        self.assertNotIn(".coupling/GameRight", jobs["roadmap"])
        self.assertIn("Check the roadmap", jobs["roadmap"])

    def test_trailing_notes_become_the_file_tail(self):
        text = (
            "name: x\n\njobs:\n"
            "  roadmap:\n    runs-on: ubuntu-latest\n\n"
            "  # The generator's note, parked after the last job.\n"
        )
        _, jobs, tail = drift.split_workflow(text)
        self.assertNotIn("generator's note", jobs["roadmap"])
        self.assertIn("generator's note", tail)


if __name__ == "__main__":
    unittest.main()

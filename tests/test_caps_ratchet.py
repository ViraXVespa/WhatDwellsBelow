"""Tests for tools/caps_ratchet.py and the workflow splitter in
tools/ci_drift_check.py (issue #157, step 2).

The ratchet's verdicts over synthetic instrument rows: a new
over-cap file fails, a baselined file that grew fails, a dupe or
stray row fails, and shrinkage / dropping under the floor /
removal are progress, never failures. The baseline reader takes
exactly the minted format and refuses a malformed line. The
drift splitter takes a generated workflow apart into preamble +
job blocks the way the check compares them.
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


caps = _load("caps_ratchet", "tools/caps_ratchet.py")
drift = _load("ci_drift_check", "tools/ci_drift_check.py")


class BaselineReadTests(unittest.TestCase):
    def test_reads_entries_and_skips_comments(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "baseline.txt"
            path.write_text(
                "# a comment\n\n12000\tgame/a.gd\n10500\ttools/b.py\n",
                encoding="utf-8",
            )
            self.assertEqual(
                caps.read_baseline(path),
                {"game/a.gd": 12000, "tools/b.py": 10500},
            )

    def test_refuses_a_malformed_line(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "baseline.txt"
            path.write_text("not-a-size game/a.gd\n", encoding="utf-8")
            with self.assertRaises(ValueError):
                caps.read_baseline(path)


class RatchetDiffTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        (self.root / "game").mkdir()
        (self.root / "game" / "a.gd").write_text("x", encoding="utf-8")

    def tearDown(self):
        self._tmp.cleanup()

    def test_exact_baseline_passes(self):
        failures, progress = caps.diff_baseline(
            self.root, {"game/a.gd": 12000}, {"game/a.gd": 12000}, [], []
        )
        self.assertEqual(failures, [])
        self.assertEqual(progress, [])

    def test_new_over_cap_file_fails(self):
        failures, _ = caps.diff_baseline(
            self.root, {}, {"game/a.gd": 12000}, [], []
        )
        self.assertEqual(len(failures), 1)
        self.assertIn("NEW OVER-CAP", failures[0])

    def test_baselined_growth_fails(self):
        failures, _ = caps.diff_baseline(
            self.root, {"game/a.gd": 12000}, {"game/a.gd": 12001}, [], []
        )
        self.assertEqual(len(failures), 1)
        self.assertIn("GREW", failures[0])

    def test_shrinkage_is_progress_not_failure(self):
        failures, progress = caps.diff_baseline(
            self.root, {"game/a.gd": 12000}, {"game/a.gd": 11000}, [], []
        )
        self.assertEqual(failures, [])
        self.assertEqual(len(progress), 1)
        self.assertIn("SHRANK", progress[0])

    def test_dropping_under_floor_is_progress(self):
        failures, progress = caps.diff_baseline(
            self.root, {"game/a.gd": 12000}, {}, [], []
        )
        self.assertEqual(failures, [])
        self.assertEqual(len(progress), 1)
        self.assertIn("UNDER FLOOR", progress[0])

    def test_dupe_and_stray_rows_fail(self):
        failures, _ = caps.diff_baseline(
            self.root,
            {},
            {},
            ["DUPE\tb.gd\tgame/b.gd | tools/b.gd (gdscript)"],
            ["STRAY\telsewhere/c.gd"],
        )
        self.assertEqual(len(failures), 2)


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

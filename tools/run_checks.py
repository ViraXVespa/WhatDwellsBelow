#!/usr/bin/env python3
"""The checks suite, reported by suite (issue #374).

`python3 -m unittest discover -s tests` runs the whole suite
as one aggregate: when it fails, the failure lands in a
monolith log and the reader hunts. This runner runs each
tests/test_*.py module as its own unittest invocation, in
sorted order, and reports every suite's verdict as it goes —
a line per suite on the run's face, and, under CI (where
GITHUB_STEP_SUMMARY is set), a markdown table in the job
summary naming the failing suites before any log is opened.
Every suite runs even when an earlier one fails: a red run
says everywhere it is red.

The suites themselves are unchanged — each module is run
exactly as discover would load it, with the same interpreter
and the caller's environment (GODOT_BIN and the coupling
provisioning are the workflow's, as before). Exit code: 0
when every suite passes, 1 when any fails, 2 when the suite
directory holds nothing to run — a runner that examined
nothing never reports PASS.
"""

import os
import subprocess
import sys
from pathlib import Path

TAIL_LINES = 15


def suite_modules(tests_dir):
    """The suite's module names, sorted: tests/test_x.py -> tests.test_x."""
    return [
        f"tests.{path.stem}"
        for path in sorted(Path(tests_dir).glob("test_*.py"))
    ]


def run_suite(root, module):
    """(ok, output tail) for one suite module run under root."""
    proc = subprocess.run(
        [sys.executable, "-m", "unittest", module],
        cwd=root, capture_output=True, text=True,
    )
    tail = "\n".join(proc.stdout.splitlines()[-TAIL_LINES:])
    err_tail = "\n".join(proc.stderr.splitlines()[-TAIL_LINES:])
    return proc.returncode == 0, (tail + "\n" + err_tail).strip()


def summarize(results):
    """(failures, result line) — the report's plain-words core.

    results is a list of (module, ok, tail). The result line
    names every failing suite, so the run's verdict can be
    read without opening a single suite's output."""
    failures = [module for module, ok, _ in results if not ok]
    status = "FAIL" if failures else "PASS"
    line = (
        f"RESULT {status} suites={len(results)} "
        f"failures={len(failures)}"
        + (f" failing={','.join(failures)}" if failures else "")
    )
    return failures, line


def summary_markdown(results):
    """The job-summary table: the failing suites on the run's face."""
    failures = [module for module, ok, _ in results if not ok]
    lines = ["## Checks suite — by suite", ""]
    if failures:
        lines.append(
            "Failing: " + ", ".join(f"`{m}`" for m in failures) + ""
        )
        lines.append("")
    lines += ["| Suite | Verdict |", "| --- | --- |"]
    for module, ok, _ in results:
        lines.append(f"| `{module}` | {'PASS' if ok else '**FAIL**'} |")
    return "\n".join(lines) + "\n"


def main(argv=None):
    root = Path(__file__).resolve().parent.parent
    modules = suite_modules(root / "tests")
    if not modules:
        print("checks runner could not run: no tests/test_*.py under tests/")
        print("RESULT FAIL error=no-suites")
        return 2
    results = []
    for module in modules:
        ok, tail = run_suite(root, module)
        results.append((module, ok, tail))
        print(f"{'PASS' if ok else 'FAIL'}\t{module}", flush=True)
    failures, result_line = summarize(results)
    for module, ok, tail in results:
        if not ok:
            print(f"--- {module} (output tail) ---\n{tail}")
    print(result_line)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(summary_markdown(results))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

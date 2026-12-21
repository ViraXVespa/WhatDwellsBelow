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

Named modules on the command line run exactly those suites,
in discovery order: the selection's consumption form (issue
#372, protocol/test-selection.md) — the checks workflow reads
the change set's selection with tools/check_selection.py and
hands the selected modules here, so a selected run reports
in this same by-suite shape. A name discovery does not know
is a refusal (exit 2), never a silent pass over a smaller
set than the selection named.

Each suite's record carries its wall duration (issue #440):
the per-suite line, the RESULT line's durations field, and
the summary table's Duration column all state it, so a run's
per-suite time share reads from the run's own record.

Each suite's record also carries its skipped-test count,
read from the suite's own unittest verdict (issue #441):
a suite whose behaviour half stood down — the Godot suites
on a machine with no resolvable Godot binary — records its
skips on the run's face (the per-suite line, the RESULT
line's skipped fields, the summary table's Skipped column),
never as an unmarked green indistinguishable from a full
one. Skips do not change the exit code: where a binary
resolves, as CI always provisions, nothing is skipped and
the record is exactly the full green it was.
"""

import os
import re
import subprocess
import sys
import time
from pathlib import Path

TAIL_LINES = 15


def suite_modules(tests_dir):
    """The suite's module names, sorted: tests/test_x.py -> tests.test_x."""
    return [
        f"tests.{path.stem}"
        for path in sorted(Path(tests_dir).glob("test_*.py"))
    ]


def chosen_modules(discovered, requested):
    """(modules, unknown) for a run: no request runs everything
    discovered; a request runs exactly the discovered modules it
    names, in discovery order, and names what it could not find —
    a selection that names a suite this tree does not carry is a
    defect to refuse, not a smaller set to pass quietly."""
    if not requested:
        return list(discovered), []
    wanted = set(requested)
    known = set(discovered)
    return (
        [module for module in discovered if module in wanted],
        [module for module in requested if module not in known],
    )


def format_duration(seconds):
    """A duration in the record's plain form: seconds, one decimal."""
    return f"{seconds:.1f}s"


_VERDICT_LINE = re.compile(r"^(?:OK|FAILED)(?: \((.*)\))?$")
_SKIPPED_FIELD = re.compile(r"skipped=(\d+)")


def skipped_count(stderr):
    """The skipped-test count on a suite's unittest verdict line.

    unittest closes its run with `OK`, `OK (skipped=n)`, or
    `FAILED (...)` on stderr; the count lives only there.
    Anything else — no verdict line at all — reads as zero:
    the runner's own verdict for such a suite is its exit
    code, and an unparseable suite fails on that, not here."""
    count = 0
    for line in stderr.splitlines():
        match = _VERDICT_LINE.match(line.strip())
        if match and match.group(1):
            field = _SKIPPED_FIELD.search(match.group(1))
            count = int(field.group(1)) if field else 0
    return count


def run_suite(root, module):
    """(ok, output tail, seconds, skipped) for one suite run under root."""
    started = time.perf_counter()
    proc = subprocess.run(
        [sys.executable, "-m", "unittest", module],
        cwd=root, capture_output=True, text=True,
    )
    seconds = time.perf_counter() - started
    tail = "\n".join(proc.stdout.splitlines()[-TAIL_LINES:])
    err_tail = "\n".join(proc.stderr.splitlines()[-TAIL_LINES:])
    return (
        proc.returncode == 0,
        (tail + "\n" + err_tail).strip(),
        seconds,
        skipped_count(proc.stderr),
    )


def summarize(results):
    """(failures, result line) — the report's plain-words core.

    results is a list of (module, ok, tail, seconds,
    skipped). The result line names every failing suite, so
    the run's verdict can be read without opening a single
    suite's output; its durations field states each suite's
    wall time, so the run's time share reads the same way;
    and its skipped fields state the run's skipped-test
    total and the suites it came from, so a green earned
    with behaviour stood down never reads as a full green."""
    failures = [module for module, ok, _, _, _ in results if not ok]
    status = "FAIL" if failures else "PASS"
    durations = ",".join(
        f"{module}:{format_duration(seconds)}"
        for module, _, _, seconds, _ in results
    )
    skipped_total = sum(skipped for _, _, _, _, skipped in results)
    skipped_suites = [
        module for module, _, _, _, skipped in results if skipped
    ]
    line = (
        f"RESULT {status} suites={len(results)} "
        f"failures={len(failures)}"
        + (f" failing={','.join(failures)}" if failures else "")
        + f" durations={durations}"
        + f" skipped={skipped_total}"
        + (
            f" skipped_suites={','.join(skipped_suites)}"
            if skipped_suites
            else ""
        )
    )
    return failures, line


def summary_markdown(results):
    """The job-summary table: the failing suites on the run's face."""
    failures = [module for module, ok, _, _, _ in results if not ok]
    skipped = [
        (module, n) for module, _, _, _, n in results if n
    ]
    lines = ["## Checks suite — by suite", ""]
    if failures:
        lines.append(
            "Failing: " + ", ".join(f"`{m}`" for m in failures) + ""
        )
        lines.append("")
    if skipped:
        lines.append(
            "Skipped in: "
            + ", ".join(f"`{m}` ({n})" for m, n in skipped)
            + ""
        )
        lines.append("")
    lines += [
        "| Suite | Verdict | Duration | Skipped |",
        "| --- | --- | --- | --- |",
    ]
    for module, ok, _, seconds, n in results:
        lines.append(
            f"| `{module}` | {'PASS' if ok else '**FAIL**'} "
            f"| {format_duration(seconds)} | {n} |"
        )
    return "\n".join(lines) + "\n"


def main(argv=None):
    requested = list(sys.argv[1:] if argv is None else argv)
    root = Path(__file__).resolve().parent.parent
    discovered = suite_modules(root / "tests")
    if not discovered:
        print("checks runner could not run: no tests/test_*.py under tests/")
        print("RESULT FAIL error=no-suites")
        return 2
    modules, unknown = chosen_modules(discovered, requested)
    if unknown:
        print(
            "checks runner could not run: unknown suite module(s): "
            + ", ".join(unknown)
        )
        print("RESULT FAIL error=unknown-suites")
        return 2
    if requested and not modules:
        print("checks runner could not run: the request named no discovered suite")
        print("RESULT FAIL error=empty-request")
        return 2
    results = []
    for module in modules:
        ok, tail, seconds, skipped = run_suite(root, module)
        results.append((module, ok, tail, seconds, skipped))
        print(
            f"{'PASS' if ok else 'FAIL'}\t{module}"
            f"\t{format_duration(seconds)}"
            + (f"\tskipped={skipped}" if skipped else ""),
            flush=True,
        )
    failures, result_line = summarize(results)
    for module, ok, tail, _, _ in results:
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

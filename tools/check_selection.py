#!/usr/bin/env python3
"""The checks suite's selection read (issue #372, plan step 50).

protocol/test-selection.md is the standing record; this is its
mechanism. The selection itself is GameRight's carried
instrument — `gameright prove affected-tests` — run in its
coupled form, the same shape the generated affected-tests job
in .github/workflows/gameright.yml runs it. This adapter runs
the instrument over the pull request's change set (--pr, and
deliberately no --run: the run is the runner's,
tools/run_checks.py, so a selected run reports in the same
by-suite shape as a full one) and reads the verdict out of
the instrument's own RESULT line — its full_suite and
selected fields — into the two files the checks workflow
consumes:

- the verdict file: one line, `full` or `subset`;
- the modules file: the selected suite modules, one per line.
  It is empty when the verdict is full (the instrument's own
  list then names the whole suite; the full run is the
  runner's no-argument form, not a list) and empty when the
  selection itself is empty — the workflow tells those apart
  by the verdict file, never by the list's length.

A read that cannot name its verdict — the instrument
missing, a non-zero exit, no RESULT line, an unparseable
selected field — is a FAIL on this adapter's own RESULT line,
never a silent default to either side: a gate that cannot
read its selection must not pass as if it had.
"""

import argparse
import ast
import re
import subprocess
import sys

# The RESULT line's own grammar — gameright's contract
# formatter (format_result/_field_value in gameright.core.
# contract) — is key=value fields joined by single spaces,
# where a value whose text holds whitespace or a double
# quote is wrapped in double quotes, its own double quotes
# first flattened to single ones. So a quoted value never
# contains a double quote and a bare value never contains
# a space, and the fields read by walking that form: each
# value is taken whole — quoted to its closing quote, bare
# to the next space — before the next field begins. A list
# field feels the rule directly: its text is the Python
# spelling of the list, which holds a space exactly when
# it names two or more entries, so `selected` prints bare
# for zero or one name and quoted for two or more. A reader
# that takes only the bare spelling reads only the small
# subsets (the step-51 re-read's finding, PR #424).
FIELD_RE = re.compile(r'([A-Za-z_][\w-]*)=("[^"]*"|\S+)')


def _result_fields(line):
    """The RESULT line's fields as a name -> text dict,
    walked in the line's own grammar (see FIELD_RE above).
    A quoted value's wrapping quotes come off; the text
    inside is the value as the instrument spelled it."""
    fields = {}
    for match in FIELD_RE.finditer(line):
        value = match.group(2)
        if value.startswith('"'):
            value = value[1:-1]
        fields[match.group(1)] = value
    return fields


def parse_result(stdout):
    """(verdict, modules) from the instrument's RESULT line.

    verdict is "full" or "subset"; modules is the selected
    suite list for a subset, [] for a full verdict (the full
    list the instrument prints beside full_suite=True is its
    own bookkeeping, not a run list). None when the line
    cannot be read as a verdict at all."""
    line = next(
        (ln for ln in stdout.splitlines() if ln.startswith("RESULT ")),
        None,
    )
    if line is None:
        return None
    fields = _result_fields(line)
    full = fields.get("full_suite")
    if full not in ("True", "False"):
        return None
    if full == "True":
        return "full", []
    if "selected" not in fields:
        return None
    try:
        selected = ast.literal_eval(fields["selected"])
    except (SyntaxError, ValueError):
        return None
    if not isinstance(selected, list) or not all(
        isinstance(name, str) for name in selected
    ):
        return None
    return "subset", selected


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--base", required=True,
                        help="diff base ref, e.g. origin/main")
    parser.add_argument("--root", default=".",
                        help="tree the instrument judges (default: .)")
    parser.add_argument("--verdict-file", required=True)
    parser.add_argument("--modules-file", required=True)
    args = parser.parse_args(argv)

    command = [
        "gameright", "prove", "affected-tests",
        "--root", args.root, "--base", args.base, "--pr",
    ]
    try:
        proc = subprocess.run(command, capture_output=True, text=True)
    except FileNotFoundError:
        print("the selection could not be read: gameright is not on PATH")
        print("RESULT FAIL error=instrument-missing")
        return 1
    sys.stdout.write(proc.stdout)
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr)
        print("the selection could not be read: the instrument failed")
        print("RESULT FAIL error=instrument-failed")
        return 1
    parsed = parse_result(proc.stdout)
    if parsed is None:
        print("the selection could not be read: no verdict on the RESULT line")
        print("RESULT FAIL error=no-verdict")
        return 1
    verdict, modules = parsed
    with open(args.verdict_file, "w", encoding="utf-8") as fh:
        fh.write(verdict + "\n")
    with open(args.modules_file, "w", encoding="utf-8") as fh:
        for module in modules:
            fh.write(module + "\n")
    print(f"RESULT PASS verdict={verdict} selected={len(modules)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

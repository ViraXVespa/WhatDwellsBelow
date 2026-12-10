#!/usr/bin/env python3
"""The generated-CI drift check (issues #159, #157 step 2).

`gameright setup ci --check` compares the generated workflows
byte-for-byte against a fresh generation. This tree hand-owns two
recorded deviations from that generation (issue #157): the
generated load-graph job is removed (the doors/routes surface is
declined on the record of #135; design/routes.yaml exists here
for the caps layer only) and the generated file-cap job is
removed (superseded by the baseline ratchet in
.github/workflows/caps.yml — gameright 0.2.0's file-cap has no
baseline mode, GameRight #338). A bare `--check` therefore
reports drift forever and means nothing.

This check keeps the drift read exact about everything else:

- it regenerates both workflows from the current tree with the
  installed (pinned) gameright, in a scratch copy;
- the auto-render workflow must match the fresh generation
  byte-for-byte — it is never hand-edited;
- gameright.yml must match the fresh generation byte-for-byte
  in its preamble (everything above `jobs:`) and in every job
  block, except the two exempted jobs above, which must be
  ABSENT. An extra job, a missing non-exempt job, or one changed
  line in a kept job is drift and fails.

So the pin ageing behind a release, a check surface gained or
lost, or an unrecorded hand edit all still fail loudly — the
#159 requirement — while the two recorded deviations are the
only tolerated difference, named here and in
protocol/caps-ratchet.md.

Run with the pinned gameright installed, as
.github/workflows/gameright-drift.yml does:

    python3 tools/ci_drift_check.py [--root .]

Exit codes: 0 no drift, 1 drift, 2 the check itself could not
run.
"""

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

WORKFLOW_REL = ".github/workflows/gameright.yml"
AUTORENDER_REL = ".github/workflows/gameright-autorender.yml"
EXEMPT_JOBS = {"load-graph", "file-cap"}
JOB_START = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")


def split_workflow(text):
    """(preamble, {job: block}) for a generated workflow's text.

    The preamble is everything through the `jobs:` line; a job
    block runs from its two-space `  name:` line to the next job
    or end of file, trailing blank lines stripped.
    """
    lines = text.split("\n")
    try:
        jobs_at = lines.index("jobs:")
    except ValueError:
        return None, {}
    preamble = "\n".join(lines[: jobs_at + 1])
    jobs = {}
    name = None
    block = []
    for line in lines[jobs_at + 1 :]:
        match = JOB_START.match(line)
        if match:
            if name is not None:
                jobs[name] = "\n".join(block).rstrip("\n")
            name = match.group(1)
            block = [line]
        elif name is not None:
            block.append(line)
    if name is not None:
        jobs[name] = "\n".join(block).rstrip("\n")
    return preamble, jobs


def regenerate(root):
    """Fresh (gameright.yml, autorender) texts for the tree, or
    None if the generation could not run."""
    scratch = Path(tempfile.mkdtemp(prefix="wdb-drift-"))
    try:
        tree = scratch / "tree"
        shutil.copytree(
            root,
            tree,
            ignore=shutil.ignore_patterns(
                ".git", "_logs", "__pycache__", ".godot"
            ),
        )
        proc = subprocess.run(
            [
                sys.executable, "-m", "gameright", "setup", "ci",
                "--force", "--auto-render", "--root", str(tree),
            ],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            print(proc.stdout)
            print(proc.stderr, file=sys.stderr)
            return None
        return (
            (tree / WORKFLOW_REL).read_text(encoding="utf-8"),
            (tree / AUTORENDER_REL).read_text(encoding="utf-8"),
        )
    finally:
        shutil.rmtree(scratch, ignore_errors=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", default=".", help="tree to check")
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()

    try:
        import gameright  # noqa: F401
    except ImportError:
        print(
            "drift check could not run: the gameright package is not "
            "importable — run with the pinned gameright installed, as "
            ".github/workflows/gameright-drift.yml does."
        )
        print("RESULT FAIL error=gameright-missing")
        return 2

    fresh = regenerate(root)
    if fresh is None:
        print("drift check could not run: the regeneration failed (above).")
        print("RESULT FAIL error=regeneration")
        return 2
    fresh_workflow, fresh_autorender = fresh

    failures = []
    installed_autorender = (root / AUTORENDER_REL).read_text(encoding="utf-8")
    if installed_autorender != fresh_autorender:
        failures.append(
            f"{AUTORENDER_REL} differs from a fresh generation — it is "
            "never hand-edited, so this is pin or version drift: "
            "regenerate with `gameright setup ci --force --auto-render`"
        )

    installed_workflow = (root / WORKFLOW_REL).read_text(encoding="utf-8")
    fresh_preamble, fresh_jobs = split_workflow(fresh_workflow)
    installed_preamble, installed_jobs = split_workflow(installed_workflow)
    if fresh_preamble is None or installed_preamble is None:
        failures.append(f"{WORKFLOW_REL} has no jobs: section to compare")
    else:
        if installed_preamble != fresh_preamble:
            failures.append(
                f"{WORKFLOW_REL}'s preamble (header, triggers, "
                "permissions) differs from a fresh generation — "
                "regenerate, or record the hand edit that owns it"
            )
        expected = {k: v for k, v in fresh_jobs.items() if k not in EXEMPT_JOBS}
        for name in sorted(expected):
            if name not in installed_jobs:
                failures.append(
                    f"{WORKFLOW_REL} is missing the generated {name!r} "
                    "job — regenerate with `gameright setup ci --force "
                    "--auto-render`"
                )
            elif installed_jobs[name] != expected[name]:
                failures.append(
                    f"{WORKFLOW_REL}'s {name!r} job differs from a fresh "
                    "generation — regenerate, or record the hand edit "
                    "that owns it"
                )
        for name in sorted(installed_jobs):
            if name not in expected:
                if name in EXEMPT_JOBS:
                    failures.append(
                        f"{WORKFLOW_REL} carries the {name!r} job, which "
                        "this tree has recorded as removed (issue #157) — "
                        "remove it, or re-open that record deliberately"
                    )
                else:
                    failures.append(
                        f"{WORKFLOW_REL} carries an extra {name!r} job a "
                        "fresh generation does not produce — record it "
                        "as a hand-owned deviation or remove it"
                    )

    for line in failures:
        print("DRIFT\t" + line)
    status = "FAIL" if failures else "PASS"
    print(
        f"RESULT {status} workflow={WORKFLOW_REL} "
        f"autorender_workflow={AUTORENDER_REL} "
        f"exempt={','.join(sorted(EXEMPT_JOBS))} drift={len(failures)}"
    )
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

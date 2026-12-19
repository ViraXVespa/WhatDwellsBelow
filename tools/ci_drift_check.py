#!/usr/bin/env python3
"""The generated-CI drift check (issues #159, #157 step 2, #186).

`gameright setup ci --check` compares the generated workflows
byte-for-byte against a fresh generation. This tree hand-owns
three recorded deviations from it (issues #157, #186): the
load-graph job is removed (the doors/routes surface is declined
on the record of #135; design/routes.yaml exists here for the
caps layer only), the file-cap job is removed (superseded by
the baseline ratchet in .github/workflows/caps.yml — gameright
0.2.0's file-cap had no baseline mode, GameRight #338), and the
script-cap job is removed on the same ground (the ratchet's
baseline discipline already governs script sizes; run raw, the
generated job judges absolutely and fails this tree on files
the baseline carries).

This check keeps the drift read exact about the check surface
and silent about provisioning. It regenerates the checks
workflow with the coupled gameright (protocol/coupling.md's
CI form) in a scratch copy, and normalizes provisioning
steps away before comparing: a step is provisioning when it
checks a partner out under .coupling/, installs via
tools/coupling.py or pip, or reports the installed
version. What is judged exactly is the check surface —
gameright.yml's preamble, every kept job's steps, and the
generator's trailing notes, compared as file-level text.
The three exempted jobs must be ABSENT; an extra job, a
missing kept job, or one changed check-surface line is
drift and fails — the #159 requirement. The deviations
are recorded here and in protocol/caps-ratchet.md.

The auto-render workflow is retired since plan step 52
(issue #376): the tree adopted commit-time generation
(GameRight #1213 — surfaces regenerate at commit time
through the hook `gameright setup hooks` installs and
ride the same commit; CI checks and never authors).
The generator emits it only under
`setup ci --auto-render`; the adoption withdrew the
opt-in a standing file was. Its ABSENCE is judged
here, as an extra job is.

Run as .github/workflows/gameright-drift.yml does:
`python3 tools/ci_drift_check.py [--root .]`
Exit codes: 0 no drift, 1 drift, 2 the check could not run.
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
EXEMPT_JOBS = {"load-graph", "file-cap", "script-cap"}
JOB_START = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")
STEP_START = re.compile(r"^      - ")
PROVISIONING_MARKERS = (
    "coupling.py setup",
    "pip install",
    "pip show",
    "path: .coupling/",
)


def is_provisioning(step_lines):
    text = "\n".join(step_lines)
    return any(marker in text for marker in PROVISIONING_MARKERS)


def strip_provisioning(lines):
    """The lines with every provisioning step removed. A step
    block runs from its `      - ` line to the next step or to a
    line dedented above the step level."""
    out = []
    i = 0
    while i < len(lines):
        if STEP_START.match(lines[i]):
            step = [lines[i]]
            i += 1
            while i < len(lines) and not STEP_START.match(lines[i]) \
                    and (lines[i].startswith("        ")
                         or lines[i].strip() == ""):
                step.append(lines[i])
                i += 1
            if not is_provisioning(step):
                out.extend(step)
        else:
            out.append(lines[i])
            i += 1
    return out


def detach_tail(block_lines):
    """(block, tail): trailing blank/comment lines are the
    generator's file-level notes, not the job's."""
    block = list(block_lines)
    tail = []
    while block and (block[-1].strip() == ""
                     or block[-1].lstrip().startswith("#")):
        tail.insert(0, block.pop())
    return block, tail


def split_workflow(text):
    """(preamble, {job: block}, tail) for a generated workflow:
    the preamble is everything through `jobs:`; provisioning
    steps are stripped from every job block, and the blocks'
    comment tails are joined into one file-level tail."""
    lines = text.split("\n")
    try:
        jobs_at = lines.index("jobs:")
    except ValueError:
        return None, {}, ""
    preamble = "\n".join(lines[: jobs_at + 1])
    jobs = {}
    tails = []
    name = None
    block = []
    for line in lines[jobs_at + 1 :]:
        match = JOB_START.match(line)
        if match:
            if name is not None:
                kept, tail = detach_tail(block)
                jobs[name] = "\n".join(strip_provisioning(kept)).rstrip("\n")
                stripped = "\n".join(tail).strip()
                if stripped:
                    tails.append(stripped)
            name = match.group(1)
            block = [line]
        elif name is not None:
            block.append(line)
    if name is not None:
        kept, tail = detach_tail(block)
        jobs[name] = "\n".join(strip_provisioning(kept)).rstrip("\n")
        stripped = "\n".join(tail).strip()
        if stripped:
            tails.append(stripped)
    return preamble, jobs, "\n".join(tails)


def regenerate(root):
    """The fresh gameright.yml text, or None (generated
    without --auto-render; step 52 retired that file)."""
    scratch = Path(tempfile.mkdtemp(prefix="wdb-drift-"))
    try:
        tree = scratch / "tree"
        shutil.copytree(
            root,
            tree,
            ignore=shutil.ignore_patterns(
                ".git", "_logs", "__pycache__", ".godot", ".coupling"
            ),
        )
        proc = subprocess.run(
            [
                sys.executable, "-m", "gameright", "setup", "ci",
                "--force", "--root", str(tree),
            ],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            print(proc.stdout)
            print(proc.stderr, file=sys.stderr)
            return None
        return (tree / WORKFLOW_REL).read_text(encoding="utf-8")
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
            "importable — run with the coupled gameright installed, as "
            ".github/workflows/gameright-drift.yml does."
        )
        print("RESULT FAIL error=gameright-missing")
        return 2

    fresh_workflow = regenerate(root)
    if fresh_workflow is None:
        print("drift check could not run: the regeneration failed (above).")
        print("RESULT FAIL error=regeneration")
        return 2

    failures = []
    if (root / AUTORENDER_REL).is_file():
        failures.append(
            f"{AUTORENDER_REL} stands in the tree, but the "
            "auto-render workflow is retired here (plan step 52, "
            "issue #376) — remove it, or re-open that record "
            "deliberately"
        )

    installed_workflow = (root / WORKFLOW_REL).read_text(encoding="utf-8")
    fresh_preamble, fresh_jobs, fresh_tail = split_workflow(fresh_workflow)
    installed_preamble, installed_jobs, installed_tail = \
        split_workflow(installed_workflow)
    if fresh_preamble is None or installed_preamble is None:
        failures.append(f"{WORKFLOW_REL} has no jobs: section to compare")
    else:
        if installed_preamble != fresh_preamble:
            failures.append(
                f"{WORKFLOW_REL}'s preamble (header, triggers, "
                "permissions) differs from a fresh generation — "
                "regenerate, or record the hand edit that owns it"
            )
        if installed_tail != fresh_tail:
            failures.append(
                f"{WORKFLOW_REL}'s trailing generation notes differ "
                "from a fresh generation — regenerate, or record the "
                "hand edit that owns them"
            )
        expected = {k: v for k, v in fresh_jobs.items() if k not in EXEMPT_JOBS}
        for name in sorted(expected):
            if name not in installed_jobs:
                failures.append(
                    f"{WORKFLOW_REL} is missing the generated {name!r} "
                    "job — regenerate with `gameright setup ci --force`"
                )
            elif installed_jobs[name] != expected[name]:
                failures.append(
                    f"{WORKFLOW_REL}'s {name!r} job differs from a fresh "
                    "generation on its check surface — regenerate, or "
                    "record the hand edit that owns it"
                )
        for name in sorted(installed_jobs):
            if name not in expected:
                if name in EXEMPT_JOBS:
                    failures.append(
                        f"{WORKFLOW_REL} carries the {name!r} job, which "
                        "this tree has recorded as removed (issues #157, "
                        "#186) — remove it, or re-open that record "
                        "deliberately"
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

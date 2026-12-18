"""The caps ratchet's declaration judging (issue #375).

The gate's question is not only whether the tree's files fit
the baseline — it is whose baseline. This module reads the
two declaration files (design/caps-baseline.txt,
design/caps-allowances.txt) as they stand on a git ref, and
diffs a checkout's own copies against them: the ratchet's
--base-ref mode judges the files against the ref's
declarations, so a PR cannot mint the baseline it is judged
against, and judges the PR's declaration changes as their
own act — banking is progress, a raise stands only with its
record (tools/caps_files.py carries the record's form).
"""

import subprocess

from caps_files import (
    parse_allow_text,
    parse_baseline_text,
    parse_raise_records,
)

BASELINE_REL = "design/caps-baseline.txt"
ALLOWANCES_REL = "design/caps-allowances.txt"


class DeclarationError(Exception):
    """The base-ref declaration read could not run; carries the
    ratchet's RESULT error code beside the plain-words message."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code


def read_ref_text(root, ref, rel):
    """The text of rel as it stands on a git ref, or None if the
    ref does not carry the file (or git cannot answer)."""
    try:
        out = subprocess.run(
            ["git", "show", f"{ref}:{rel}"],
            cwd=root, capture_output=True, text=True, check=True,
        )
    except (OSError, subprocess.CalledProcessError):
        return None
    return out.stdout


def diff_declarations(base_baseline, base_allowed, pr_baseline,
                      pr_allowed, baseline_raises, allowance_raises):
    """(failures, progress) — the PR's own declaration changes,
    judged as their own act against the base declarations
    (issue #375). Shrinking or leaving is banking; adding or
    growing is a raise, standing only with its record."""
    failures = []
    progress = []
    for path in sorted(pr_baseline):
        size = pr_baseline[path]
        if path not in base_baseline:
            kind, old = "a new baseline entry", None
        elif size > base_baseline[path]:
            kind, old = "a grown baseline entry", base_baseline[path]
        elif size < base_baseline[path]:
            progress.append(
                f"BASELINE BANKED\t{base_baseline[path]} -> {size}"
                f"\t{path}"
            )
            continue
        else:
            continue
        if path in baseline_raises:
            reason, issue = baseline_raises[path]
            span = f"{old} -> {size}" if old is not None else f"{size}"
            progress.append(
                f"RAISE RECORDED\t{span}\t{path} — {kind}, recorded: "
                f"{reason} (issue #{issue})"
            )
        else:
            failures.append(
                f"BASELINE RAISE\t{size}\t{path} — {kind} in this PR "
                "judges nothing until it lands on the base; a "
                "deliberate raise carries its record as a "
                "'# raise: <path> — <reason> (issue #NNN)' line in "
                "design/caps-baseline.txt, or it is refused"
            )
    for path in sorted(base_baseline):
        if path not in pr_baseline:
            progress.append(
                f"BASELINE ENTRY REMOVED\t{base_baseline[path]}\t{path}"
                " — takes effect when this lands on the base"
            )
    for path in sorted(pr_allowed - base_allowed):
        if path in allowance_raises:
            reason, issue = allowance_raises[path]
            progress.append(
                f"RAISE RECORDED\t{path} — a new allowance, recorded: "
                f"{reason} (issue #{issue})"
            )
        else:
            failures.append(
                f"ALLOWANCE RAISE\t{path} — an allowance this PR adds "
                "exempts nothing until it lands on the base; a "
                "deliberate allowance carries its record as a "
                "'# raise: <path> — <reason> (issue #NNN)' line in "
                "design/caps-allowances.txt, or it is refused"
            )
    for path in sorted(base_allowed - pr_allowed):
        progress.append(
            f"ALLOWANCE REMOVED\t{path} — takes effect when this "
            "lands on the base"
        )
    return failures, progress


def judge_declarations(root, base_ref):
    """(baseline, allowed, failures, progress) for --base-ref:
    the ref's declarations to judge the files against, and the
    verdict on the checkout's own declaration changes. Raises
    DeclarationError when the read itself cannot run."""
    base_text = read_ref_text(root, base_ref, BASELINE_REL)
    if base_text is None:
        raise DeclarationError(
            "baseline-missing-at-ref",
            f"{BASELINE_REL} is not readable at {base_ref} — the "
            "gate judges against the base ref's baseline, and "
            "there is none to read.",
        )
    try:
        baseline = parse_baseline_text(
            base_text, f"{base_ref}:{BASELINE_REL}"
        )
        base_allow_text = read_ref_text(root, base_ref, ALLOWANCES_REL)
        allowed = (
            parse_allow_text(base_allow_text)
            if base_allow_text is not None
            else set()
        )
        baseline_path = root / BASELINE_REL
        if baseline_path.is_file():
            pr_text = baseline_path.read_text(encoding="utf-8")
            pr_baseline = parse_baseline_text(pr_text, str(baseline_path))
            baseline_raises = parse_raise_records(pr_text, str(baseline_path))
        else:
            pr_baseline, baseline_raises = {}, {}
        allow_path = root / ALLOWANCES_REL
        if allow_path.is_file():
            pr_allow_text = allow_path.read_text(encoding="utf-8")
            pr_allowed = parse_allow_text(pr_allow_text)
            allowance_raises = parse_raise_records(
                pr_allow_text, str(allow_path)
            )
        else:
            pr_allowed, allowance_raises = set(), {}
    except (OSError, ValueError) as exc:
        raise DeclarationError("declaration-unreadable", str(exc))
    failures, progress = diff_declarations(
        baseline, allowed, pr_baseline, pr_allowed,
        baseline_raises, allowance_raises,
    )
    return baseline, allowed, failures, progress


BASELINE_HEADER = """\
# Caps baseline — issue #157 step 2. One line per file over the
# 10,000-byte floor declared in design/routes.yaml:
# <bytes> TAB <path>, sorted by path.
#
# Measured {when} with gameright {version} over tree {tree}.
# The ratchet (tools/caps_ratchet.py) fails on a file over the
# floor that is not listed here, and on a listed file that has
# grown past its recorded size; shrinking or dropping off the
# list is sweep progress. The sweep direction is down: entries
# leave this file as files are split, and nothing new joins it —
# a new over-floor file belongs in a split, not in this list.
# Re-mint after a sweep lands:
#   python3 tools/caps_ratchet.py --write-baseline
"""

def mint_baseline(root, over, allowed):
    """Re-mint design/caps-baseline.txt from a measured tree —
    the ratchet's --write-baseline act, moved here with the
    rest of the declaration files' machinery. Returns the
    number of over-cap entries written."""
    import datetime
    import importlib.metadata
    import subprocess

    version = importlib.metadata.version("gameright")
    try:
        tree = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=root, capture_output=True, text=True, check=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        tree = "working tree (no git HEAD)"
    baseline_path = root / BASELINE_REL
    body = "".join(
        f"{over[p]}\t{p}\n" for p in sorted(over) if p not in allowed
    )
    baseline_path.write_text(
        BASELINE_HEADER.format(
            when=datetime.date.today().isoformat(),
            version=version,
            tree=tree,
        )
        + body,
        encoding="utf-8",
    )
    return len([p for p in over if p not in allowed])

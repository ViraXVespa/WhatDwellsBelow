#!/usr/bin/env python3
"""The caps ratchet (issue #157, step 2): GameRight's cap
instruments, judged against this tree's measured baseline.

`gameright prove file-cap` and `prove script-cap` judge every
file against the cap absolutely — gameright 0.2.0 has no baseline
mode (filed upstream as GameRight #338). This tool runs both
instruments in-process and diffs their rows against
design/caps-baseline.txt, the measured over-cap list from the
#157 baseline measurement:

- a file over the floor (10,000 bytes, declared per type in
  design/routes.yaml) that is NOT in the baseline fails;
- a baselined file that has GROWN past its recorded size fails;
- a duplicate basename the instruments report fails (the one
  known dupe, hub.gd, is allowed in routes.yaml itself, so it
  never reaches this diff);
- a .gd file outside the declared code roots (script-cap's
  stray rule) fails — a stray is a new violation by construction;
- a baselined file that shrank, dropped under the floor, or was
  removed is reported as sweep progress, never a failure.
- a file named in design/caps-allowances.txt stands outside
  the size judgement: not baselined, its growth not a failure,
  re-minting never writes it in. The allowance is for files
  whose size this tree does not own — tools/coupling.py, the
  coupling pattern's one moving part, carried byte-identically
  by every coupled repo (protocol/coupling.md); trimming it
  would fork the pattern. The readers for both declaration
  files live in tools/caps_files.py.

Run it with the coupled gameright installed, the way
.github/workflows/caps.yml does:

    python3 tools/caps_ratchet.py [--root .]
    python3 tools/caps_ratchet.py --write-baseline   # re-mint the
        baseline from the current tree (after a sweep lands, or
        when a baselined file is deliberately re-measured)

Exit codes: 0 pass, 1 ratchet failure, 2 the check itself could
not run (gameright missing, instruments errored, baseline
unreadable) — a check that examined nothing never reports PASS.
"""

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from caps_files import read_baseline, read_size_allow  # noqa: E402

BASELINE_REL = "design/caps-baseline.txt"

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


def _instruments():
    """(file_cap, script_cap) from the installed gameright, or None."""
    try:
        from gameright.godot.prove import script_cap
        from gameright.prove.prove import file_cap
    except ImportError:
        return None
    return file_cap, script_cap


def _parse_over(lines):
    """path -> size for file-cap's OVER rows."""
    over = {}
    for line in lines:
        if line.startswith("OVER\t"):
            parts = line.split("\t")
            over[parts[2].split(" (")[0]] = int(parts[1])
    return over


def _parse_rows(lines, tag):
    return [line for line in lines if line.startswith(tag + "\t")]


def measure(root):
    """(over, dupe_rows, stray_rows, fields) from the instruments,
    or None if gameright is not importable. Raises RuntimeError if
    an instrument itself errored (examined nothing / unreadable
    declaration) — that is a check failure, not a verdict."""
    instruments = _instruments()
    if instruments is None:
        return None
    file_cap, script_cap = instruments
    cap = file_cap(root)
    if cap.fields.get("checked", 0) == 0 or "error" in cap.fields:
        raise RuntimeError(
            "file-cap examined nothing: " + " ".join(cap.lines[:2])
        )
    scripts = script_cap(root)
    if "error" in scripts.fields:
        raise RuntimeError(
            "script-cap errored: " + " ".join(scripts.lines[:2])
        )
    over = _parse_over(cap.lines)
    dupes = _parse_rows(cap.lines, "DUPE")
    strays = _parse_rows(scripts.lines, "STRAY")
    fields = {
        "checked": cap.fields.get("checked", 0),
        "gd_checked": scripts.fields.get("checked", 0),
    }
    return over, dupes, strays, fields


def diff_baseline(root, baseline, over, dupes, strays, allowed=()):
    """(failures, progress) — plain-words lines for each."""
    failures = []
    progress = []
    for path in sorted(over):
        if path in allowed:
            progress.append(
                f"ALLOWED\t{over[path]}\t{path} — over the floor, "
                "allowed by name in design/caps-allowances.txt"
            )
            continue
        if path not in baseline:
            failures.append(
                f"NEW OVER-CAP\t{over[path]}\t{path} — over the floor "
                "and not in the baseline: split it, do not baseline it"
            )
        elif over[path] > baseline[path]:
            failures.append(
                f"GREW\t{baseline[path]} -> {over[path]}\t{path} — a "
                "baselined file grew past its recorded size"
            )
        elif over[path] < baseline[path]:
            progress.append(
                f"SHRANK\t{baseline[path]} -> {over[path]}\t{path}"
            )
    for path in sorted(baseline):
        if path not in over:
            if (root / path).is_file():
                progress.append(
                    f"UNDER FLOOR\t{baseline[path]}\t{path} — drop it "
                    "from the baseline (--write-baseline)"
                )
            else:
                progress.append(f"REMOVED\t{baseline[path]}\t{path}")
    for row in dupes:
        failures.append("DUPE\t" + row.split("\t", 1)[1])
    for row in strays:
        failures.append(row + " — a script outside the declared code roots")
    return failures, progress


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", default=".", help="tree to check")
    parser.add_argument(
        "--write-baseline",
        action="store_true",
        help="re-mint design/caps-baseline.txt from the current tree",
    )
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()

    try:
        measured = measure(root)
    except RuntimeError as exc:
        print(f"caps ratchet could not run: {exc}")
        print("RESULT FAIL error=instrument")
        return 2
    if measured is None:
        print(
            "caps ratchet could not run: the gameright package is not "
            "importable — run with the coupled gameright installed, as "
            ".github/workflows/caps.yml does."
        )
        print("RESULT FAIL error=gameright-missing")
        return 2
    over, dupes, strays, fields = measured
    try:
        allowed = read_size_allow(root)
    except (OSError, ValueError) as exc:
        print(f"caps ratchet could not run: {exc}")
        print("RESULT FAIL error=size-allow-unreadable")
        return 2

    if args.write_baseline:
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
        minted = len([p for p in over if p not in allowed])
        print(
            f"wrote {BASELINE_REL}: {minted} over-cap file(s), "
            f"{len(dupes)} dupe row(s), {len(strays)} stray(s)"
        )
        print(f"RESULT PASS action=write-baseline over={minted}")
        return 0

    baseline_path = root / BASELINE_REL
    if not baseline_path.is_file():
        print(
            f"caps ratchet could not run: {BASELINE_REL} is missing — "
            "the baseline is the ratchet's other input; mint it with "
            "--write-baseline from a measured tree."
        )
        print("RESULT FAIL error=baseline-missing")
        return 2
    try:
        baseline = read_baseline(baseline_path)
    except (OSError, ValueError) as exc:
        print(f"caps ratchet could not run: {exc}")
        print("RESULT FAIL error=baseline-unreadable")
        return 2

    failures, progress = diff_baseline(root, baseline, over, dupes, strays,
                                       allowed)
    for line in failures:
        print("FAIL\t" + line)
    for line in progress:
        print("PROGRESS\t" + line)
    status = "FAIL" if failures else "PASS"
    print(
        f"caps ratchet: {fields['checked']} capped file(s) examined, "
        f"{len(over)} over the floor, {len(baseline)} baselined, "
        f"{len(dupes)} dupe(s), {len(strays)} stray(s)"
    )
    print(
        f"RESULT {status} checked={fields['checked']} over={len(over)} "
        f"baselined={len(baseline)} failures={len(failures)} "
        f"progress={len(progress)}"
    )
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

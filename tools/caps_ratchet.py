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

Judged against the base ref (--base-ref, issue #375): the
baseline and allowances are read as they stand on that ref,
never from the checkout under judgement — a PR cannot mint
the baseline it is judged against. The checkout's own
declaration changes are judged as their own act (the
machinery lives in tools/caps_declarations.py): shrinking or
leaving is banking; an entry or allowance added or grown is
a raise, refused unless the declaration file carries its
'# raise:' record. A re-mint inside a PR moves nothing for
that PR; it takes effect when it lands on the base.

Run it with the coupled gameright installed, the way
.github/workflows/caps.yml does:

    python3 tools/caps_ratchet.py [--root .]
    python3 tools/caps_ratchet.py --root . --base-ref origin/main
    python3 tools/caps_ratchet.py --write-baseline
        # re-mint the baseline from the current tree

Exit codes: 0 pass, 1 ratchet failure, 2 the check itself
could not run — a check that examined nothing never reports
PASS.
"""

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from caps_declarations import (  # noqa: E402
    DeclarationError,
    judge_declarations,
    mint_baseline,
)
from caps_files import (  # noqa: E402
    is_coupled_path,
    parse_over,
    parse_rows,
    read_baseline,
    read_size_allow,
    row_path,
)

BASELINE_REL = "design/caps-baseline.txt"

def _instruments():
    """(file_cap, script_cap) from the installed gameright, or None."""
    try:
        from gameright.godot.prove import script_cap
        from gameright.prove.prove import file_cap
    except ImportError:
        return None
    return file_cap, script_cap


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
    over = {p: s for p, s in parse_over(cap.lines).items()
            if not is_coupled_path(p)}
    dupes = [r for r in parse_rows(cap.lines, "DUPE")
             if not is_coupled_path(row_path(r))]
    strays = [r for r in parse_rows(scripts.lines, "STRAY")
              if not is_coupled_path(row_path(r))]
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
    parser.add_argument(
        "--base-ref",
        default=None,
        help="judge against this git ref's baseline and "
        "allowances (the CI form on a pull request)",
    )
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()

    if args.write_baseline and args.base_ref:
        print(
            "caps ratchet could not run: --write-baseline re-mints "
            "from the checkout and takes no --base-ref."
        )
        print("RESULT FAIL error=mode-conflict")
        return 2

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

    decl_failures, decl_progress = [], []
    baseline = None
    if args.base_ref:
        try:
            baseline, allowed, decl_failures, decl_progress = (
                judge_declarations(root, args.base_ref)
            )
        except DeclarationError as exc:
            print(f"caps ratchet could not run: {exc}")
            print(f"RESULT FAIL error={exc.code}")
            return 2
    else:
        try:
            allowed = read_size_allow(root)
        except (OSError, ValueError) as exc:
            print(f"caps ratchet could not run: {exc}")
            print("RESULT FAIL error=size-allow-unreadable")
            return 2

    if args.write_baseline:
        minted = mint_baseline(root, over, allowed)
        print(
            f"wrote {BASELINE_REL}: {minted} over-cap file(s), "
            f"{len(dupes)} dupe row(s), {len(strays)} stray(s)"
        )
        print(f"RESULT PASS action=write-baseline over={minted}")
        return 0

    if baseline is None:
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
    failures = decl_failures + failures
    progress = decl_progress + progress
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

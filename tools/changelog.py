#!/usr/bin/env python3
"""Changelog mechanics for What Dwells Below.

Implements the settled scheme in protocol/changelog-mechanics.md:

- Every change carries one plain-words entry file in
  design/changelog/unreleased/, named M.m.p-<slug>.md, declaring a
  bump (major/minor/patch) and whether it ships (ship: yes/no).
- The next version is derived from the latest v* tag plus the largest
  bump among the pending entries. No tag yet means the first release,
  0.1.0. Nothing ever stamps a version into the tree outside a
  release.
- A release assembles the pending entries into
  design/changelog/<version>.md, writes the version into
  version.json, and deletes the entry files.

Subcommands:
  validate <file>...            Check entry files are well-formed.
  next-version                  Print the derived next version.
  check-pr --base <ref>         Validate a PR's change set against a base ref.
  check-push --before S --after S
                                Audit a push to main (same rules, after the fact).
  assemble [--version M.m.p]    Build a release from the pending entries.
  ships <assembled-file>        Print yes/no: does this release contain a
                                game-affecting (ship: yes) entry?

Stdlib only. Exit codes: 0 = fine, 1 = validation failure, 2 = usage error.
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

CHANGELOG_DIR = Path("design/changelog")
UNRELEASED_DIR = CHANGELOG_DIR / "unreleased"
VERSION_FILE = Path("version.json")
FIRST_VERSION = (0, 1, 0)
BUMPS = ("patch", "minor", "major")  # ordered smallest to largest

ENTRY_NAME_RE = re.compile(
    r"^(\d+)\.(\d+)\.(\d+)-([a-z0-9]+(?:-[a-z0-9]+)*)\.md$"
)
ASSEMBLED_NAME_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)\.md$")
HEADER_LINE_RE = re.compile(r"^([A-Za-z]+):\s*(.*?)\s*$")


class ChangelogError(Exception):
    """A plain-words failure the user can act on."""


# ---------------------------------------------------------------- entries

class Entry:
    def __init__(self, bump, ship, summary):
        self.bump = bump
        self.ship = ship
        self.summary = summary


def parse_entry_text(text, where="entry"):
    """Parse one entry file's text. Raises ChangelogError if malformed."""
    lines = text.splitlines()
    fields = {}
    i = 0
    while i < len(lines):
        line = lines[i]
        if not line.strip():
            i += 1
            break
        m = HEADER_LINE_RE.match(line)
        if not m:
            raise ChangelogError(
                f"{where}: expected 'bump:'/'ship:' header lines, got: {line!r}"
            )
        key, value = m.group(1).lower(), m.group(2).lower()
        if key not in ("bump", "ship"):
            raise ChangelogError(f"{where}: unknown header field {key!r}")
        if key in fields:
            raise ChangelogError(f"{where}: header field {key!r} appears twice")
        fields[key] = value
        i += 1
    summary = "\n".join(lines[i:]).strip()
    if "bump" not in fields:
        raise ChangelogError(f"{where}: missing bump declaration")
    if fields["bump"] not in BUMPS:
        raise ChangelogError(
            f"{where}: bump must be one of major/minor/patch, "
            f"got {fields['bump']!r}"
        )
    if "ship" not in fields:
        raise ChangelogError(f"{where}: missing ship declaration")
    if fields["ship"] not in ("yes", "no"):
        raise ChangelogError(
            f"{where}: ship must be yes or no, got {fields['ship']!r}"
        )
    if not summary:
        raise ChangelogError(f"{where}: summary is empty")
    return Entry(fields["bump"], fields["ship"] == "yes", summary)


def split_entry_name(filename):
    """Return (version tuple, slug) for an entry filename, or None."""
    m = ENTRY_NAME_RE.match(filename)
    if not m:
        return None
    return (int(m.group(1)), int(m.group(2)), int(m.group(3))), m.group(4)


def validate_entry_text(filename, text):
    """Return a list of problems with an entry (empty list = well-formed)."""
    problems = []
    if not split_entry_name(filename):
        problems.append(
            f"{filename}: name must look like M.m.p-<slug>.md "
            "(e.g. 0.2.0-lantern-light-falloff.md)"
        )
    try:
        parse_entry_text(text, where=filename)
    except ChangelogError as exc:
        problems.append(str(exc))
    return problems


# ---------------------------------------------------------------- versions

def parse_version(text):
    m = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", text.strip())
    if not m:
        return None
    return (int(m.group(1)), int(m.group(2)), int(m.group(3)))


def format_version(version):
    return ".".join(str(n) for n in version)


def apply_bump(version, bump):
    major, minor, patch = version
    if bump == "major":
        return (major + 1, 0, 0)
    if bump == "minor":
        return (major, minor + 1, 0)
    return (major, minor, patch + 1)


def largest_bump(bumps):
    return max(bumps, key=BUMPS.index)


def next_version(latest_tag, bumps):
    """Derive the next version.

    latest_tag is a version tuple or None (no release yet); bumps is the
    list of bumps declared by the pending entries. With no tag, the
    first release is always FIRST_VERSION, per the settled numbering.
    """
    if latest_tag is None:
        return FIRST_VERSION
    if not bumps:
        raise ChangelogError(
            "no pending entries, so there is nothing to release"
        )
    return apply_bump(latest_tag, largest_bump(bumps))


# ---------------------------------------------------------------- git bits

def run_git(root, *args):
    result = subprocess.run(
        ["git", "-C", str(root), *args],
        capture_output=True, text=True,
    )
    if result.returncode != 0:
        raise ChangelogError(
            f"git {' '.join(args)} failed: {result.stderr.strip()}"
        )
    return result.stdout


def latest_tag(root):
    """Highest v* tag by version, or None if the repo has no release tag."""
    out = run_git(root, "tag", "--list", "v*")
    versions = [v for v in (parse_version(t) for t in out.split()) if v]
    return max(versions) if versions else None


def pending_entry_paths(root):
    folder = root / UNRELEASED_DIR
    if not folder.is_dir():
        return []
    return sorted(p for p in folder.glob("*.md") if p.is_file())


def read_pending_entries(root):
    entries = []
    for path in pending_entry_paths(root):
        entry = parse_entry_text(
            path.read_text(encoding="utf-8"), where=path.name
        )
        _, slug = split_entry_name(path.name)
        entries.append((path.name, slug, entry))
    return entries


def changed_files(root, range_spec):
    """List of (status, path) for a git diff range like 'a...b' or 'a..b'."""
    out = run_git(root, "diff", "--name-status", range_spec)
    changes = []
    for line in out.splitlines():
        parts = line.split("\t")
        if len(parts) >= 2:
            changes.append((parts[0], parts[-1]))
    return changes


def tree_files(root, ref, folder):
    """Filenames directly inside a folder at a git ref (empty if absent)."""
    out = run_git(
        root, "ls-tree", "--name-only", ref, "--", str(folder) + "/"
    )
    return [
        Path(line.strip()).name
        for line in out.splitlines() if line.strip()
    ]


def show_file(root, ref, path):
    return run_git(root, "show", f"{ref}:{path}")


# ---------------------------------------------------------------- changesets

def is_entry_path(path):
    return path.startswith(str(UNRELEASED_DIR) + "/") and path.endswith(".md")


def assembled_version_of(path):
    """Version tuple if path is design/changelog/<M.m.p>.md, else None."""
    if not path.startswith(str(CHANGELOG_DIR) + "/"):
        return None
    name = path[len(str(CHANGELOG_DIR)) + 1:]
    if "/" in name:
        return None
    m = ASSEMBLED_NAME_RE.match(name)
    if not m:
        return None
    return (int(m.group(1)), int(m.group(2)), int(m.group(3)))


def derived_next_at(root, ref):
    """Next version derived from the tree at a git ref (for release checks)."""
    bumps = []
    for name in tree_files(root, ref, UNRELEASED_DIR):
        if not name.endswith(".md"):
            continue
        entry = parse_entry_text(
            show_file(root, ref, str(UNRELEASED_DIR / name)), where=name
        )
        bumps.append(entry.bump)
    return next_version(latest_tag(root), bumps)


def check_release_shape(root, base_ref, changes, head_ref="HEAD"):
    """Validate a release change set. Returns a list of problems."""
    problems = []
    assembled = [
        p for s, p in changes
        if s == "A" and assembled_version_of(p) is not None
    ]
    deleted_entries = [
        p for s, p in changes if s == "D" and is_entry_path(p)
    ]
    added_entries = [
        p for s, p in changes if s == "A" and is_entry_path(p)
    ]
    if len(assembled) != 1:
        problems.append(
            f"a release adds exactly one assembled changelog file, "
            f"found {len(assembled)}"
        )
        return problems
    version = assembled_version_of(assembled[0])
    if added_entries:
        problems.append(
            "a release consumes entries; it must not also add new ones "
            f"({', '.join(sorted(added_entries))})"
        )
    if not deleted_entries:
        problems.append("a release deletes the entries it assembles; none deleted")
    try:
        expected = derived_next_at(root, base_ref)
        if version != expected:
            problems.append(
                f"assembled changelog is for {format_version(version)} but the "
                f"derived next version is {format_version(expected)}"
            )
    except ChangelogError as exc:
        problems.append(str(exc))
    # The assembled file must account for every entry it consumed.
    try:
        content = show_file(root, head_ref, assembled[0])
        for path in deleted_entries:
            name = path.rsplit("/", 1)[-1]
            parts = split_entry_name(name)
            if parts and f"### {parts[1]}" not in content:
                problems.append(
                    f"assembled changelog does not account for consumed "
                    f"entry {name}"
                )
    except ChangelogError as exc:
        problems.append(str(exc))
    # The version file must carry the released version.
    try:
        data = json.loads(show_file(root, head_ref, str(VERSION_FILE)))
        if data.get("version") != format_version(version):
            problems.append(
                f"version file says {data.get('version')!r} but the release "
                f"is {format_version(version)}"
            )
    except (ChangelogError, json.JSONDecodeError) as exc:
        problems.append(f"version file unreadable at {head_ref}: {exc}")
    return problems


def check_changeset(root, range_spec, base_ref, exact_one=False):
    """Shared PR/push validation. Returns (ok, messages).

    base_ref is the ref the change set is measured against (the PR base,
    or the push's 'before' commit). A change set is fine when it either
    brings well-formed entries (exactly one for a PR; at least one for a
    push, which may carry several PRs at once), or lands a release whose
    assembled changelog accounts for the entries it consumed.
    """
    changes = changed_files(root, range_spec)
    if not changes:
        return True, ["no changes in range; nothing to check"]
    if exact_one:
        added_entries = [
            p for s, p in changes if s == "A" and is_entry_path(p)
        ]
    else:
        added_entries = [
            p for s, p in changes if s in ("A", "M") and is_entry_path(p)
        ]
    has_assembled = any(
        s == "A" and assembled_version_of(p) is not None for s, p in changes
    )
    if has_assembled:
        problems = check_release_shape(root, base_ref, changes)
        if problems:
            return False, problems
        return True, ["release change set: assembled changelog checks out"]
    if not added_entries:
        return False, [
            "changes arrived with no changelog entry; add one file to "
            f"{UNRELEASED_DIR}/ named M.m.p-<slug>.md (see "
            "design/changelog/README.md)"
        ]
    if exact_one and len(added_entries) != 1:
        return False, [
            f"a PR adds exactly one changelog entry, found "
            f"{len(added_entries)}: {', '.join(sorted(added_entries))}"
        ]
    problems = []
    base_entries = set(tree_files(root, base_ref, UNRELEASED_DIR))
    for path in added_entries:
        name = path.rsplit("/", 1)[-1]
        status = next(s for s, p in changes if p == path)
        if status == "A" and name in base_entries:
            problems.append(f"{name}: collides with an existing entry")
        try:
            text = show_file(root, "HEAD", path)
        except ChangelogError:
            text = (root / path).read_text(encoding="utf-8")
        problems.extend(validate_entry_text(name, text))
    if problems:
        return False, problems
    return True, [f"{len(added_entries)} changelog entry file(s) check out"]


# ---------------------------------------------------------------- release

def build_release_content(version, previous_tag, entries):
    """entries: list of (filename, slug, Entry), in filename order."""
    lines = [f"# {format_version(version)}", ""]
    if previous_tag is None:
        lines.append("First release: changes merged since the start of the repo.")
    else:
        lines.append(
            f"Changes merged since v{format_version(previous_tag)}."
        )
    ships = any(entry.ship for _, _, entry in entries)
    lines.append("")
    lines.append(
        "Contains game-affecting changes: " + ("yes" if ships else "no")
    )
    lines += ["", "## Entries", ""]
    for _name, slug, entry in entries:
        lines.append(f"### {slug}")
        lines.append("")
        lines.append(f"- Bump: {entry.bump}")
        lines.append(f"- Ship: {'yes' if entry.ship else 'no'}")
        lines.append("")
        lines.append(entry.summary)
        lines.append("")
    return "\n".join(lines).rstrip() + "\n", ships


def assemble(root, version_text=None):
    entries = read_pending_entries(root)
    if not entries:
        raise ChangelogError("no pending entries to assemble")
    tag = latest_tag(root)
    derived = next_version(tag, [e.bump for _, _, e in entries])
    if version_text:
        version = parse_version(version_text)
        if version is None:
            raise ChangelogError(f"not a version: {version_text!r}")
        if version != derived:
            raise ChangelogError(
                f"requested version {format_version(version)} is not the "
                f"derived next version {format_version(derived)}"
            )
    else:
        version = derived
    target = root / CHANGELOG_DIR / f"{format_version(version)}.md"
    if target.exists():
        raise ChangelogError(f"{target} already exists")
    content, ships = build_release_content(version, tag, entries)
    target.write_text(content, encoding="utf-8")
    (root / VERSION_FILE).write_text(
        json.dumps({"version": format_version(version)}, indent=2) + "\n",
        encoding="utf-8",
    )
    for name, _, _ in entries:
        (root / UNRELEASED_DIR / name).unlink()
    return version, ships, [name for name, _, _ in entries]


def release_ships(path):
    """True if an assembled changelog file contains a ship: yes entry."""
    text = Path(path).read_text(encoding="utf-8")
    return re.search(r"^-\s*Ship:\s*yes\s*$", text, re.M | re.I) is not None


# ---------------------------------------------------------------- commands

def fail(messages):
    for message in messages:
        print(f"FAIL: {message}")
    return 1


def ok(messages):
    for message in messages:
        print(f"OK: {message}")
    return 0


def cmd_validate(args):
    problems = []
    for name in args.files:
        path = Path(name)
        problems.extend(
            validate_entry_text(path.name, path.read_text(encoding="utf-8"))
        )
    if problems:
        return fail(problems)
    return ok([f"{len(args.files)} entry file(s) are well-formed"])


def cmd_next_version(args):
    root = Path(args.root)
    bumps = [e.bump for _, _, e in read_pending_entries(root)]
    try:
        version = next_version(latest_tag(root), bumps)
    except ChangelogError as exc:
        return fail([str(exc)])
    print(format_version(version))
    return 0


def cmd_check_pr(args):
    root = Path(args.root)
    good, messages = check_changeset(
        root, f"{args.base}...HEAD", args.base, exact_one=True
    )
    return ok(messages) if good else fail(messages)


def cmd_check_push(args):
    root = Path(args.root)
    if set(args.before) == {"0"}:
        return ok(["push created the branch; nothing to audit"])
    good, messages = check_changeset(
        root, f"{args.before}..{args.after}", args.before
    )
    return ok(messages) if good else fail(messages)


def cmd_assemble(args):
    root = Path(args.root)
    try:
        version, ships, names = assemble(root, args.version)
    except ChangelogError as exc:
        return fail([str(exc)])
    print(
        f"Assembled {len(names)} entr{'y' if len(names) == 1 else 'ies'} "
        f"into {CHANGELOG_DIR}/{format_version(version)}.md; "
        f"version file now says {format_version(version)}; "
        f"release ships the game: {'yes' if ships else 'no'}."
    )
    return 0


def cmd_ships(args):
    print("yes" if release_ships(args.file) else "no")
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(
        prog="changelog.py",
        description="Changelog mechanics (see protocol/changelog-mechanics.md).",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("validate", help="check entry files are well-formed")
    p.add_argument("files", nargs="+")
    p.set_defaults(func=cmd_validate)

    p = sub.add_parser("next-version", help="print the derived next version")
    p.add_argument("--root", default=".")
    p.set_defaults(func=cmd_next_version)

    p = sub.add_parser("check-pr", help="validate a PR against its base ref")
    p.add_argument("--base", required=True)
    p.add_argument("--root", default=".")
    p.set_defaults(func=cmd_check_pr)

    p = sub.add_parser("check-push", help="audit a push to main")
    p.add_argument("--before", required=True)
    p.add_argument("--after", required=True)
    p.add_argument("--root", default=".")
    p.set_defaults(func=cmd_check_push)

    p = sub.add_parser("assemble", help="build a release from pending entries")
    p.add_argument("--version", default=None)
    p.add_argument("--root", default=".")
    p.set_defaults(func=cmd_assemble)

    p = sub.add_parser("ships", help="does an assembled release ship the game?")
    p.add_argument("file")
    p.set_defaults(func=cmd_ships)

    args = parser.parse_args(argv)
    try:
        return args.func(args)
    except ChangelogError as exc:
        return fail([str(exc)])
    except FileNotFoundError as exc:
        return fail([f"no such file: {exc.filename}"])


if __name__ == "__main__":
    sys.exit(main())

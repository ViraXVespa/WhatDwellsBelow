#!/usr/bin/env python3
"""Rendering the assembled changelog file (Keep a Changelog form).

Split out of tools/changelog.py — the repo's standing answer to a
file at its caps baseline is a split, and the assembly's format
is its own concern. The mechanics (entry files, derivation, the
release act) stay in changelog.py; what the assembled file looks
like lives here.

The form is Keep a Changelog's (keepachangelog.com), adapted to
this repo's one-file-per-release layout:

    # Changelog

    ## [0.1.0] - 2027-01-01

    First release: changes merged since the start of the repo.
    Contains game-affecting changes: yes

    ### Added

    - <an entry's summary, folded into a bullet>

    [0.1.0]: https://github.com/ViraXVespa/WhatDwellsBelow/releases/tag/v0.1.0

Entries group under the six categories — Added, Changed,
Deprecated, Removed, Fixed, Security — in that order, empty
groups omitted. An entry's category is its `kind:` header line;
an entry with no `kind:` stands as Added (for a first release,
nearly everything is). Later releases link their heading to the
compare view against the previous tag.
"""

import re

REPO_URL = "https://github.com/ViraXVespa/WhatDwellsBelow"
KINDS = ("added", "changed", "deprecated", "removed", "fixed", "security")


def _fold(paragraph):
    return " ".join(line.strip() for line in paragraph.splitlines()).strip()


def fold_first_paragraph(summary):
    """The summary's first paragraph, folded onto one line — the
    text an assembled bullet opens with, and the string the push
    audit accounts for a consumed entry by."""
    paragraphs = [p for p in summary.split("\n\n") if p.strip()]
    return _fold(paragraphs[0]) if paragraphs else ""


def _bullet(summary):
    paragraphs = [p for p in summary.split("\n\n") if p.strip()]
    lines = ["- " + _fold(paragraphs[0])]
    for paragraph in paragraphs[1:]:
        lines.append("")
        lines.append("  " + _fold(paragraph))
    return lines


def build_release_content(version_text, previous_tag_text, entries, date_text):
    """entries: list of (filename, slug, Entry) in filename order,
    each Entry carrying bump, ship, kind, summary. Returns
    (content, ships)."""
    lines = ["# Changelog", "", f"## [{version_text}] - {date_text}", ""]
    if previous_tag_text is None:
        lines.append("First release: changes merged since the start of the repo.")
    else:
        lines.append(f"Changes merged since v{previous_tag_text}.")
    ships = any(entry.ship for _, _, entry in entries)
    lines.append("")
    lines.append("Contains game-affecting changes: " + ("yes" if ships else "no"))
    for kind in KINDS:
        group = [e for e in entries if e[2].kind == kind]
        if not group:
            continue
        lines += ["", f"### {kind.capitalize()}", ""]
        for i, (_name, _slug, entry) in enumerate(group):
            if i:
                lines.append("")
            lines.extend(_bullet(entry.summary))
    if previous_tag_text is None:
        link = f"{REPO_URL}/releases/tag/v{version_text}"
    else:
        link = f"{REPO_URL}/compare/v{previous_tag_text}...v{version_text}"
    lines.append(f"[{version_text}]: {link}")
    return "\n".join(lines).rstrip() + "\n", ships


def release_ships(path):
    """True if an assembled changelog file contains a ship: yes
    entry. Reads the file's own game-affecting line; the legacy
    per-entry Ship lines of the pre-KAC form also count."""
    text = path.read_text(encoding="utf-8")
    if re.search(r"^Contains game-affecting changes:\s*yes\s*$", text, re.M):
        return True
    return re.search(r"^-\s*Ship:\s*yes\s*$", text, re.M | re.I) is not None

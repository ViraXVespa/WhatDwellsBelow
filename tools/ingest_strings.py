#!/usr/bin/env python3
"""The subject-string ingest (roadmap item 3.3).

The text-key junction (design/content/content-pipeline.md,
"Settled: subject-attached text — the text-key junction";
design/systems/localization.md, the string side) settles how a
DepthDriver subject's player-visible text reaches the string
tables: keys are DERIVED, never authored —
`subject.<subject-id>.<field-path>` — and the source table's
`subject.*` family is ingested from the export, never
hand-authored. This tool is the junction's moving part, the
step the pipeline doc fixes for item 3.3:

    python3 tools/ingest_strings.py [--root DIR] [--export DIR]
    python3 tools/ingest_strings.py --check [--root DIR]
                                    [--export DIR]

A normal run extracts every text entry the export carries and
rewrites the source string table's `subject.*` family to match
it exactly: new keys added, changed source wording updated, and
keys no current export entry derives removed — orphan cleanup
rides the same change, visible in its diff like any content
landing. Non-source tables are never touched; the translation
pipeline (tools/translate.py) covers `subject.*` keys like any
other source keys. Re-running over an unchanged export is
idempotent: the table is rewritten only when the family
actually changes.

--check writes nothing and is the prove gate: it exits 1 when
the source table's `subject.*` family disagrees with the export
— a derived key missing from the table or holding different
source wording (dangling subject text), or a `subject.*` key no
current export entry derives (an orphaned subject string) —
printing each problem in plain words naming the subject and
field. Per-language completeness is not checked and is not a
problem: a subject key absent from a non-source table is the
translation pipeline's normal state.

## What the export carries, and what is extracted

The export's text entries ride the subject's record data, as
field-path -> source-language string pairs. The extraction
takes exactly the settled set:

- the subject's name — field path `name`, from the subject
  document (the data document carries the same name; the
  document is the record);
- the lore description — field path `facets.lore.description`,
  from the data document's facets for the subject;
- dialogue lines — field path `dialog.<line-id>`, from the
  subject document's lifted `dialog` list: an object row's
  `key` is the line id and its `text` the source wording. A
  bare string row is a key itself (the older shape the export
  contract carries), not wording — it is skipped, never
  ingested as text.

An option's derived key (`subject.<id>.dialog.<decision>.
<option>`) carries NO text entry: DepthDriver's decisions
design (DD PR #315) settles that an option row is id and
eligibility only, its words resolved by key at runtime — so
there is no export wording for the ingest to carry, and none
is invented here. Option keys resolve only if a future
DepthDriver shape carries option wording; until then they
reach the loc layer's terminal miss behaviour like any
unlanded string.

A derived key that cannot form a legal key under the string
layer's convention (lowercase dotted segments; subject and
line ids ride verbatim, hyphens and all) makes the export
invalid for ingest: the run fails loud, naming the key, and
writes nothing.

The default export is the pinned producer-made fixture
(tests/fixtures/export-pinned) — the export this repo's checks
stand on until the first real export lands (roadmap item 1.5),
when the ingest runs against the landed tree instead
(--export depthdriver/export). The tool is a tool over data
files; the game never invokes it at runtime.
"""

import json
import re
import sys
from pathlib import Path

DEFAULT_EXPORT = "tests/fixtures/export-pinned"
STRINGS_DIR = "data/strings"

# The string layer's key convention for the subject family:
# lowercase dotted segments; the subject id and the dialog ids
# ride verbatim (DepthDriver ids are kebab-case), field-path
# segments are the record's own names.
SEGMENT_RE = re.compile(r"^[a-z][a-z0-9]*(?:[-_][a-z0-9]+)*$")
SUBJECT_FAMILY = "subject."


class IngestError(Exception):
    pass


def load_json_strict(path):
    """Parse JSON failing on duplicate keys, which json.loads
    would otherwise collapse silently."""
    def no_dupes(pairs):
        table = {}
        for key, value in pairs:
            if key in table:
                raise IngestError(f"{path}: duplicate key {key!r}")
            table[key] = value
        return table
    try:
        return json.loads(path.read_text(encoding="utf-8"),
                          object_pairs_hook=no_dupes)
    except OSError as exc:
        raise IngestError(f"{path}: unreadable ({exc})")
    except json.JSONDecodeError as exc:
        raise IngestError(f"{path}: invalid JSON ({exc})")


def legal_key(key):
    segments = key.split(".")
    return len(segments) >= 3 and segments[0] == "subject" \
        and all(SEGMENT_RE.match(segment) for segment in segments)


def extract_text_entries(export_dir):
    """Every text entry an export carries, as
    {derived key: (subject id, field path, source wording)},
    in export order. Raises IngestError on a malformed or
    illegal export — the ingest never guesses at a shape."""
    export_dir = Path(export_dir)
    index_path = export_dir / "index.json"
    data_path = export_dir / "data.json"
    if not index_path.is_file():
        raise IngestError(f"{index_path}: the export index is missing")
    if not data_path.is_file():
        raise IngestError(f"{data_path}: the export data document is missing")
    index = load_json_strict(index_path)
    data = load_json_strict(data_path)
    if not isinstance(index, dict) \
            or not isinstance(index.get("subjects"), list):
        raise IngestError(f"{index_path}: no subjects list")
    if not isinstance(data, dict) \
            or not isinstance(data.get("subjects"), list):
        raise IngestError(f"{data_path}: no subjects list")
    facets_by_id = {}
    for entry in data["subjects"]:
        if isinstance(entry, dict) and isinstance(entry.get("id"), str):
            facets = entry.get("facets")
            facets_by_id[entry["id"]] = facets if isinstance(facets, dict) else {}

    entries = {}

    def add(subject_id, field_path, wording, source):
        key = f"subject.{subject_id}.{field_path}"
        if not legal_key(key):
            raise IngestError(
                f"{source}: the derived key '{key}' is not a legal "
                "string key (lowercase dotted segments) — the export "
                "is invalid for ingest")
        if key in entries and entries[key][2] != wording:
            raise IngestError(
                f"{source}: two export entries derive '{key}' with "
                "different source wording")
        entries[key] = (subject_id, field_path, wording)

    for entry in index["subjects"]:
        if not isinstance(entry, dict) \
                or not isinstance(entry.get("id"), str) \
                or not isinstance(entry.get("type"), str):
            raise IngestError(f"{index_path}: a subject entry names "
                              "no id or type")
        subject_id = entry["id"]
        doc_path = export_dir / entry["type"] / f"{subject_id}.json"
        if not doc_path.is_file():
            raise IngestError(f"{doc_path}: the subject document is missing")
        doc = load_json_strict(doc_path)
        if not isinstance(doc, dict):
            raise IngestError(f"{doc_path}: not a subject document")
        name = doc.get("name")
        if isinstance(name, str) and name != "":
            add(subject_id, "name", name, doc_path)
        facets = facets_by_id.get(subject_id, {})
        lore = facets.get("lore")
        if isinstance(lore, dict):
            description = lore.get("description")
            if isinstance(description, str) and description != "":
                add(subject_id, "facets.lore.description",
                    description, data_path)
        dialog = doc.get("dialog")
        if isinstance(dialog, list):
            for row in dialog:
                if not isinstance(row, dict):
                    continue  # a bare string row is a key, not wording
                line_id = row.get("key")
                text = row.get("text")
                if isinstance(line_id, str) and isinstance(text, str):
                    add(subject_id, f"dialog.{line_id}", text, doc_path)
    return entries


def load_source_table(strings_dir):
    registry = load_json_strict(Path(strings_dir) / "languages.json")
    if not isinstance(registry, dict) \
            or not isinstance(registry.get("source"), str):
        raise IngestError(
            f"{Path(strings_dir) / 'languages.json'}: malformed registry")
    source = registry["source"]
    path = Path(strings_dir) / f"{source}.json"
    table = load_json_strict(path)
    if not isinstance(table, dict) \
            or not all(isinstance(v, str) for v in table.values()):
        raise IngestError(
            f"{path}: not a flat object of key to string")
    return source, path, table


def dump_source_table(table):
    """The source table's settled format: one key per line, tab
    indent, keys sorted — byte-identical when nothing changed."""
    return json.dumps(table, ensure_ascii=False, sort_keys=True,
                      indent="\t") + "\n"


def family_of(table):
    return {k: v for k, v in table.items() if k.startswith(SUBJECT_FAMILY)}


def check_problems(entries, table):
    """The junction's two checks, in plain words: dangling
    subject text (a derived key absent from the source table,
    or holding different source wording than the export
    carries) and orphaned subject strings (a `subject.*` key
    no current export entry derives)."""
    problems = []
    family = family_of(table)
    for key, (subject_id, field_path, wording) in entries.items():
        if key not in family:
            problems.append(
                f"dangling subject text: subject '{subject_id}' field "
                f"'{field_path}' — its key '{key}' is missing from the "
                "source table (the ingest is incomplete)")
        elif family[key] != wording:
            problems.append(
                f"dangling subject text: subject '{subject_id}' field "
                f"'{field_path}' — the source table's wording for "
                f"'{key}' differs from the export's (the ingest is stale)")
    for key in sorted(family):
        if key not in entries:
            problems.append(
                f"orphaned subject string: '{key}' is in the source "
                "table but no current export entry derives it")
    return problems


def ingest(root, export_dir):
    strings_dir = Path(root) / STRINGS_DIR
    _source, path, table = load_source_table(strings_dir)
    entries = extract_text_entries(export_dir)
    derived = {key: wording for key, (_s, _f, wording) in entries.items()}
    family = family_of(table)
    added = sorted(k for k in derived if k not in family)
    updated = sorted(k for k in derived
                     if k in family and family[k] != derived[k])
    removed = sorted(k for k in family if k not in derived)
    unchanged = sum(1 for k in derived
                    if k in family and family[k] == derived[k])
    if added or updated or removed:
        new_table = {k: v for k, v in table.items()
                     if not k.startswith(SUBJECT_FAMILY)}
        new_table.update(derived)
        path.write_text(dump_source_table(new_table), encoding="utf-8")
    return {"added": added, "updated": updated, "removed": removed,
            "unchanged": unchanged, "written": bool(added or updated or removed)}


def main(argv):
    root = Path(__file__).resolve().parent.parent
    export_dir = None
    check = False
    args = list(argv)
    while args:
        arg = args.pop(0)
        if arg == "--root" and args:
            root = Path(args.pop(0))
        elif arg == "--export" and args:
            export_dir = Path(args.pop(0))
        elif arg == "--check":
            check = True
        else:
            print(f"ingest_strings: unknown or incomplete argument {arg!r}",
                  file=sys.stderr)
            return 2
    if export_dir is None:
        export_dir = root / DEFAULT_EXPORT
    try:
        if check:
            entries = extract_text_entries(export_dir)
            _source, _path, table = load_source_table(root / STRINGS_DIR)
            problems = check_problems(entries, table)
            for problem in problems:
                print(problem)
            if problems:
                print(f"ingest check: {len(problems)} junction problem(s) "
                      f"against {export_dir}")
                return 1
            print(f"ingest check: the source table's subject.* family "
                  f"matches {export_dir} exactly "
                  f"({len(entries)} text entries)")
            return 0
        report = ingest(root, export_dir)
    except IngestError as exc:
        print(f"ingest_strings: {exc}", file=sys.stderr)
        return 1
    for key in report["added"]:
        print(f"added: {key}")
    for key in report["updated"]:
        print(f"updated: {key}")
    for key in report["removed"]:
        print(f"removed (orphaned): {key}")
    if report["written"]:
        print(f"ingest: {len(report['added'])} added, "
              f"{len(report['updated'])} updated, "
              f"{len(report['removed'])} orphaned removed, "
              f"{report['unchanged']} unchanged — the source table's "
              "subject.* family now matches the export exactly")
    else:
        print(f"ingest: the source table's subject.* family already "
              f"matches the export exactly ({report['unchanged']} "
              "unchanged) — nothing written")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

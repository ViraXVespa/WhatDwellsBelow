#!/usr/bin/env python3
"""The automated translation pipeline (roadmap item 3.2).

The localization layer (design/systems/localization.md) keeps one
flat JSON string table per language under data/strings/, keyed
identically, with the English table as the source set that defines
the keys. This tool is the pipeline that doc designs: it takes the
source table plus the language registry and produces, per target
language, a table over exactly the source keys. It is a tool over
data files — the game never invokes it at runtime, and a table it
produces is indistinguishable in shape from a hand-written one.

    python3 tools/translate.py [--root DIR] [--engine NAME]
                               [--lang CODE ...]
    python3 tools/translate.py --check [--root DIR]

A normal run syncs the tables and prints a per-language report
(drafted / refreshed / stale / adopted / orphans removed). --check
writes nothing and is the prove gate: it exits 1 when any table is
out of sync with the source — a key missing from a language, an
orphan key the source does not define, or a placeholder-token
mismatch — and prints stale translations as warnings.

## The engine seam

Translation itself is a pluggable engine behind one method,
``translate(text, source_code, target_code) -> str``. The repo
must not gain a hard external-service dependency and this
environment has no translation API key, so the engine that ships
is the deterministic OFFLINE draft engine: it returns the source
text unchanged, and the pipeline marks every string it produces
(see below), so machine output is never silently presented as a
final translation. A real machine-translation engine — or a human
pass — replaces drafts per key without the pipeline changing:

- Register another engine in ENGINES and pass --engine NAME.
  Whatever it returns is written as an unreviewed draft, marked
  the same way, until it is reviewed.
- Review is adoption by edit: a reviewer replaces a draft value
  in the language table with the reviewed text and re-runs the
  pipeline, which sees the value no longer matches the machine
  draft it recorded and adopts it as final. Final strings are
  never overwritten by the pipeline.

## How drafts and staleness are marked

Tables stay in the settled format — a flat object of key to
string, nothing else — so provenance lives in two places:

- In the value: an unreviewed machine draft's text carries the
  DRAFT_PREFIX marker. Anyone reading the data (or the game, in a
  language still awaiting review) can see the string is a draft,
  never a finished translation.
- In the state file, data/strings/translation-state.json: per
  language and key, the pipeline records the string's status
  (draft / final / stale), a hash of the source text it was made
  from, a hash of the value it recorded, and the engine that
  produced it. When the English text for a key changes, the next
  run refreshes that key's drafts from the new source and flags
  its final translations stale (their text is left untouched) in
  the report and in --check's warnings, until a reviewer updates
  them and a run adopts the update.

Key discipline, enforced on every run: every source key exists in
every language table (as a draft or a final); no key exists in a
language table that the source does not define (orphans are
removed and reported — the localization doc makes them invalid
data, never silently shipped); and the placeholder tokens in a
string ({name}-style arguments and %-format codes) must match the
source string's exactly, per key — a mismatch fails the run loud
and that language's table is not written.
"""

import hashlib
import json
import re
import sys
from pathlib import Path

DRAFT_PREFIX = "[MT-DRAFT] "
STATE_NAME = "translation-state.json"
STATE_VERSION = 1

TOKEN_RE = re.compile(r"\{[^{}]*\}|%[%a-zA-Z]")


def tokens(text):
    """The sorted placeholder tokens a string carries."""
    return sorted(TOKEN_RE.findall(text))


def source_hash(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


def value_hash(text):
    return source_hash(text)


# --- Engines -------------------------------------------------------
#
# An engine is any object with translate(text, source_code,
# target_code) -> str. Register implementations in ENGINES; the
# pipeline treats every engine's output as an unreviewed draft.


class OfflineDraftEngine:
    """Deterministic, offline, dependency-free.

    Produces no actual translation: it returns the source text,
    and the pipeline marks the result as a machine draft. This is
    the engine CI and development use; it keeps every language
    table complete and honest (drafts are visibly drafts) until a
    real engine or a human pass replaces them per key.
    """

    name = "offline"

    def translate(self, text, source_code, target_code):
        return text


ENGINES = {engine.name: engine for engine in [OfflineDraftEngine()]}


# --- Loading -------------------------------------------------------


class PipelineError(Exception):
    pass


def load_json_strict(path):
    """Parse JSON failing on duplicate keys, which json.loads
    would otherwise collapse silently."""
    def no_dupes(pairs):
        table = {}
        for key, value in pairs:
            if key in table:
                raise PipelineError(f"{path}: duplicate key {key!r}")
            table[key] = value
        return table
    try:
        return json.loads(path.read_text(encoding="utf-8"),
                          object_pairs_hook=no_dupes)
    except OSError as exc:
        raise PipelineError(f"{path}: unreadable ({exc})")
    except json.JSONDecodeError as exc:
        raise PipelineError(f"{path}: invalid JSON ({exc})")


def load_registry(strings_dir):
    registry = load_json_strict(strings_dir / "languages.json")
    if not isinstance(registry, dict) or "source" not in registry \
            or not isinstance(registry.get("languages"), list):
        raise PipelineError(
            f"{strings_dir / 'languages.json'}: malformed registry")
    codes = []
    for entry in registry["languages"]:
        if not isinstance(entry, dict) or "code" not in entry:
            raise PipelineError(
                f"{strings_dir / 'languages.json'}: entry without a code")
        codes.append(entry["code"])
    return registry["source"], codes


def load_table(strings_dir, code):
    path = strings_dir / f"{code}.json"
    if not path.is_file():
        raise PipelineError(f"{path}: registered language has no table")
    table = load_json_strict(path)
    if not isinstance(table, dict) \
            or not all(isinstance(v, str) for v in table.values()):
        raise PipelineError(
            f"{path}: not a flat object of key to string")
    return table


def load_state(strings_dir):
    path = strings_dir / STATE_NAME
    if not path.is_file():
        return {"version": STATE_VERSION, "languages": {}}
    state = load_json_strict(path)
    if not isinstance(state, dict) \
            or not isinstance(state.get("languages"), dict):
        raise PipelineError(f"{path}: malformed translation state")
    return state


def dump_table(table):
    """The settled table format: one line, keys sorted, the same
    shape the source table ships in."""
    return json.dumps(table, ensure_ascii=False, sort_keys=True,
                      separators=(",", ":")) + "\n"


def dump_state(state):
    return json.dumps(state, ensure_ascii=False, sort_keys=True,
                      indent=2) + "\n"


def write_if_changed(path, text):
    if path.is_file() and path.read_text(encoding="utf-8") == text:
        return False
    path.write_text(text, encoding="utf-8")
    return True


# --- The sync ------------------------------------------------------


def draft_value(engine, source_text, source_code, target_code):
    return DRAFT_PREFIX + engine.translate(
        source_text, source_code, target_code)


def sync_language(source, target, records, engine, source_code, code):
    """Bring one language table into sync with the source table.

    `records` is the language's state dict (key -> record); it is
    updated in place. Returns (new_table, new_records, report,
    problems) — the caller writes nothing for a language whose
    problems list is non-empty.
    """
    report = {"drafted": [], "refreshed": [], "stale": [],
              "adopted": [], "orphans": [], "unchanged": 0}
    problems = []
    new_table = {}
    new_records = {}

    for key, source_text in source.items():
        digest = source_hash(source_text)
        current = target.get(key)
        record = records.get(key)
        expected = draft_value(engine, source_text, source_code, code)

        if current is None:
            # Missing entirely: draft it.
            new_table[key] = expected
            new_records[key] = {
                "status": "draft", "source_hash": digest,
                "value_hash": value_hash(expected),
                "engine": engine.name}
            report["drafted"].append(key)
            continue

        if record is None:
            # Never recorded: a value carrying the draft marker is
            # machine output (adopt it as a draft of the current
            # source); anything else is a human string (adopt it
            # as final). The pipeline never overwrites either way
            # beyond refreshing a marked draft.
            if current.startswith(DRAFT_PREFIX):
                new_table[key] = expected
                new_records[key] = {
                    "status": "draft", "source_hash": digest,
                    "value_hash": value_hash(expected),
                    "engine": engine.name}
                report["refreshed"].append(key)
            else:
                new_table[key] = current
                new_records[key] = {
                    "status": "final", "source_hash": digest,
                    "value_hash": value_hash(current),
                    "engine": "human"}
                report["adopted"].append(key)
            continue

        status = record.get("status")
        same_source = record.get("source_hash") == digest
        edited = record.get("value_hash") != value_hash(current)

        if status == "draft":
            if same_source and not edited:
                new_table[key] = current
                new_records[key] = record
                report["unchanged"] += 1
            elif edited and not current.startswith(DRAFT_PREFIX):
                # A reviewer replaced the draft by hand: adopt it.
                new_records[key] = {
                    "status": "final" if same_source else "stale",
                    "source_hash": digest if same_source
                    else record.get("source_hash"),
                    "value_hash": value_hash(current),
                    "engine": "human"}
                new_table[key] = current
                report["adopted"].append(key)
                if not same_source:
                    report["stale"].append(key)
            else:
                # The source changed under a machine draft (or the
                # marker text drifted): refresh from the source.
                new_table[key] = expected
                new_records[key] = {
                    "status": "draft", "source_hash": digest,
                    "value_hash": value_hash(expected),
                    "engine": engine.name}
                report["refreshed"].append(key)
        elif status == "final":
            if same_source:
                new_table[key] = current
                new_records[key] = {
                    "status": "final", "source_hash": digest,
                    "value_hash": value_hash(current),
                    "engine": record.get("engine", "human")}
                if edited:
                    report["adopted"].append(key)
                else:
                    report["unchanged"] += 1
            else:
                # The source moved under a reviewed translation:
                # flag it stale, touch nothing.
                new_table[key] = current
                new_records[key] = {
                    "status": "stale",
                    "source_hash": record.get("source_hash"),
                    "value_hash": value_hash(current),
                    "engine": record.get("engine", "human")}
                report["stale"].append(key)
        elif status == "stale":
            if same_source:
                # The source reverted to what the translation was
                # reviewed against: it is final again.
                new_table[key] = current
                new_records[key] = {
                    "status": "final", "source_hash": digest,
                    "value_hash": value_hash(current),
                    "engine": record.get("engine", "human")}
                report["adopted"].append(key)
            elif edited:
                # A reviewer updated the translation for the new
                # source: final, against the current source.
                new_table[key] = current
                new_records[key] = {
                    "status": "final", "source_hash": digest,
                    "value_hash": value_hash(current),
                    "engine": "human"}
                report["adopted"].append(key)
            else:
                new_table[key] = current
                new_records[key] = record
                report["stale"].append(key)
        else:
            problems.append(
                f"{code}:{key}: unknown status {status!r} in the "
                "translation state; refusing to guess")
            new_table[key] = current
            new_records[key] = record

    # Orphans: keys the source does not define are invalid data.
    # The pipeline removes them (and their state) and reports them.
    for key in sorted(set(target) - set(source)):
        report["orphans"].append(key)

    # Placeholder parity: tokens must survive, per key, exactly.
    for key, text in new_table.items():
        if tokens(text) != tokens(source[key]):
            problems.append(
                f"{code}:{key}: placeholder tokens {tokens(text)} "
                f"do not match the source's {tokens(source[key])}")

    return new_table, new_records, report, problems


def run_sync(strings_dir, engine, only=None):
    """Sync every target language. Returns (report, problems)
    where report maps language code -> its per-language report."""
    source_code, codes = load_registry(strings_dir)
    source = load_table(strings_dir, source_code)
    state = load_state(strings_dir)
    report = {}
    problems = []
    new_languages = dict(state.get("languages", {}))

    for code in codes:
        if code == source_code:
            continue
        if only is not None and code not in only:
            continue
        target = load_table(strings_dir, code)
        records = state.get("languages", {}).get(code, {})
        new_table, new_records, lang_report, lang_problems = \
            sync_language(source, target, records, engine,
                          source_code, code)
        report[code] = lang_report
        if lang_problems:
            problems.extend(lang_problems)
            continue  # A language with problems is not written.
        write_if_changed(strings_dir / f"{code}.json",
                         dump_table(new_table))
        new_languages[code] = new_records

    if not problems:
        state["version"] = STATE_VERSION
        state["languages"] = new_languages
        write_if_changed(strings_dir / STATE_NAME, dump_state(state))
    return report, problems


def run_check(strings_dir):
    """Prove-gate check: (problems, warnings), writing nothing."""
    source_code, codes = load_registry(strings_dir)
    source = load_table(strings_dir, source_code)
    state = load_state(strings_dir)
    problems = []
    warnings = []
    for code in codes:
        if code == source_code:
            continue
        target = load_table(strings_dir, code)
        for key in sorted(set(source) - set(target)):
            problems.append(f"{code}:{key}: missing from the table")
        for key in sorted(set(target) - set(source)):
            problems.append(
                f"{code}:{key}: orphan key (not in the source table)")
        for key in sorted(set(source) & set(target)):
            if tokens(target[key]) != tokens(source[key]):
                problems.append(
                    f"{code}:{key}: placeholder tokens "
                    f"{tokens(target[key])} do not match the "
                    f"source's {tokens(source[key])}")
        records = state.get("languages", {}).get(code, {})
        for key, record in sorted(records.items()):
            if key in source and record.get("status") == "stale":
                warnings.append(
                    f"{code}:{key}: translation is stale "
                    "(the source text changed after it was reviewed)")
            elif key in source and record.get("status") == "draft" \
                    and record.get("source_hash") != source_hash(source[key]):
                warnings.append(
                    f"{code}:{key}: draft predates the current "
                    "source text (re-run the pipeline to refresh)")
    return problems, warnings


# --- CLI -----------------------------------------------------------


def print_report(report):
    for code in sorted(report):
        lang = report[code]
        parts = []
        for field in ("drafted", "refreshed", "stale", "adopted",
                      "orphans"):
            if lang[field]:
                parts.append(f"{field}: {len(lang[field])}")
        parts.append(f"unchanged: {lang['unchanged']}")
        print(f"{code}: " + ", ".join(parts))
        for field in ("drafted", "refreshed", "stale", "adopted",
                      "orphans"):
            for key in lang[field]:
                label = {"orphans": "orphan removed"}.get(field, field)
                print(f"  {label}: {key}")


def main(argv):
    root = Path(__file__).resolve().parent.parent
    args = list(argv)
    check = "--check" in args
    if check:
        args.remove("--check")
    engine_name = "offline"
    if "--engine" in args:
        i = args.index("--engine")
        engine_name = args[i + 1]
        del args[i:i + 2]
    if "--root" in args:
        i = args.index("--root")
        root = Path(args[i + 1])
        del args[i:i + 2]
    only = None
    if "--lang" in args:
        only = set()
        while "--lang" in args:
            i = args.index("--lang")
            only.add(args[i + 1])
            del args[i:i + 2]
    if args:
        print(f"unrecognized arguments: {' '.join(args)}")
        return 2
    if engine_name not in ENGINES:
        print(f"unknown engine {engine_name!r} "
              f"(known: {', '.join(sorted(ENGINES))})")
        return 2

    strings_dir = root / "data" / "strings"
    try:
        if check:
            problems, warnings = run_check(strings_dir)
            for warning in warnings:
                print(f"TRANSLATION WARNING: {warning}")
            for problem in problems:
                print(f"TRANSLATION PROBLEM: {problem}")
            print(f"translation check: {len(problems)} problem(s), "
                  f"{len(warnings)} warning(s)")
            return 1 if problems else 0
        report, problems = run_sync(
            strings_dir, ENGINES[engine_name], only)
    except PipelineError as exc:
        print(f"TRANSLATION PROBLEM: {exc}")
        return 1
    print_report(report)
    for problem in problems:
        print(f"TRANSLATION PROBLEM: {problem}")
    if problems:
        print("languages with problems were not written")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

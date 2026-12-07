#!/usr/bin/env python3
"""Validate the game-repo data layer against its declared schemas.

The data layer (design/systems/data-model.md) is plain JSON files
under a declared schema, readable by both the game and the Python
tooling. This is the tooling side of that discipline — the prove
gate. The game enforces a mirror of the same rules at load and
reports violations through the boot smoke's data_problems count;
this validator is the mechanical check that catches them in tests
and review, before they can ship.

    python3 tools/validate_data.py [--root DIR]

With no --root, the repo tree this script lives in is checked.
Exit code 0 means every data file is valid; problems are printed
one per line and the exit code is 1.

The validator implements the subset of JSON Schema (draft 2020-12)
the layer's schemas actually use: type, required, properties,
additionalProperties, enum, const, pattern, minimum, minItems,
uniqueItems, and items. It is deliberately small — a schema that
reaches for a keyword outside the subset fails validation loudly
rather than being silently half-checked.

Beyond per-file schema checks, the tree-level rules from the
data-model doc are checked here too:

- a subject file's name is its subject id (`<id>.json`);
- subject ids are unique across data/subjects/;
- every set in data/sets/ has a schema beside it (`<name>.schema.json`);
- the starting_configurations set's pieces resolve to subject files.
"""

import json
import re
import sys
from pathlib import Path

SUPPORTED_KEYWORDS = {
    "$schema", "title", "description", "version",
    "type", "required", "properties", "additionalProperties",
    "enum", "const", "pattern", "minimum", "minItems",
    "uniqueItems", "items",
}

TYPE_CHECKS = {
    "object": lambda v: isinstance(v, dict),
    "array": lambda v: isinstance(v, list),
    "string": lambda v: isinstance(v, str),
    # bool is a subclass of int in Python; JSON keeps them distinct.
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: (isinstance(v, (int, float))
                         and not isinstance(v, bool)),
    "boolean": lambda v: isinstance(v, bool),
}


def check_schema_keywords(schema, where, problems):
    for key in schema:
        if key not in SUPPORTED_KEYWORDS:
            problems.append(
                f"{where}: schema uses unsupported keyword '{key}' "
                "(tools/validate_data.py checks a deliberate subset)")


def validate(value, schema, where, problems):
    """Append a problem for every way `value` breaks `schema`."""
    check_schema_keywords(schema, where, problems)
    if "const" in schema and value != schema["const"]:
        problems.append(f"{where}: must be {schema['const']!r}, "
                        f"got {value!r}")
    if "enum" in schema and value not in schema["enum"]:
        problems.append(f"{where}: {value!r} is not one of "
                        f"{schema['enum']}")
    expected = schema.get("type")
    if expected is not None:
        if not TYPE_CHECKS[expected](value):
            problems.append(f"{where}: expected {expected}, "
                            f"got {type(value).__name__}")
            return  # Deeper checks would only add noise.
    if isinstance(value, str) and "pattern" in schema:
        if not re.search(schema["pattern"], value):
            problems.append(f"{where}: {value!r} does not match "
                            f"pattern {schema['pattern']!r}")
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in schema and value < schema["minimum"]:
            problems.append(f"{where}: {value} is below minimum "
                            f"{schema['minimum']}")
    if isinstance(value, list):
        if "minItems" in schema and len(value) < schema["minItems"]:
            problems.append(f"{where}: has {len(value)} items, "
                            f"minimum is {schema['minItems']}")
        if schema.get("uniqueItems") and len(set(
                json.dumps(v, sort_keys=True) for v in value)) != len(value):
            problems.append(f"{where}: items are not unique")
        if "items" in schema:
            for i, item in enumerate(value):
                validate(item, schema["items"], f"{where}[{i}]", problems)
    if isinstance(value, dict):
        for field in schema.get("required", []):
            if field not in value:
                problems.append(f"{where}: missing required field "
                                f"'{field}'")
        properties = schema.get("properties", {})
        for field, subschema in properties.items():
            if field in value:
                validate(value[field], subschema,
                         f"{where}.{field}", problems)
        if schema.get("additionalProperties") is False:
            for field in value:
                if field not in properties:
                    problems.append(f"{where}: additional property "
                                    f"'{field}' is not allowed")


def load_json(path, problems):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        problems.append(f"{path}: unreadable JSON ({exc})")
        return None


def validate_tree(root):
    """Return the list of problems in the data layer under `root`."""
    problems = []
    data_dir = Path(root) / "data"

    subjects_dir = data_dir / "subjects"
    subject_ids = {}
    subject_schema = None
    schema_path = subjects_dir / "subject.schema.json"
    if schema_path.is_file():
        subject_schema = load_json(schema_path, problems)
    else:
        problems.append(f"{schema_path}: per-subject schema missing")
    if subject_schema is not None:
        for path in sorted(subjects_dir.glob("*.json")):
            if path.name.startswith("_") or path.name == "subject.schema.json":
                continue  # Documentation, not subjects.
            record = load_json(path, problems)
            if record is None:
                continue
            validate(record, subject_schema, str(path), problems)
            if isinstance(record, dict) and isinstance(record.get("id"), str):
                sid = record["id"]
                if path.stem != sid:
                    problems.append(
                        f"{path}: file name does not match subject id "
                        f"'{sid}' (one file per subject, named after it)")
                if sid in subject_ids:
                    problems.append(
                        f"{path}: duplicate subject id '{sid}' "
                        f"(also in {subject_ids[sid]})")
                subject_ids[sid] = path

    sets_dir = data_dir / "sets"
    sets = {}
    if sets_dir.is_dir():
        for path in sorted(sets_dir.glob("*.json")):
            if path.name.endswith(".schema.json"):
                continue
            schema_file = sets_dir / f"{path.stem}.schema.json"
            if not schema_file.is_file():
                problems.append(
                    f"{path}: named set has no schema beside it "
                    f"(expected {schema_file.name})")
                continue
            schema = load_json(schema_file, problems)
            record = load_json(path, problems)
            if schema is None or record is None:
                continue
            validate(record, schema, str(path), problems)
            sets[path.stem] = record

    # Tree-level cross-check: the starting configurations' pieces are
    # subject ids, and every one must resolve to a subject file.
    configs = sets.get("starting_configurations")
    if isinstance(configs, dict):
        for config in configs.get("configurations", []):
            if not isinstance(config, dict):
                continue
            for piece in config.get("pieces", []):
                if piece not in subject_ids:
                    problems.append(
                        f"starting_configurations '{config.get('id')}': "
                        f"piece '{piece}' has no subject file in "
                        "data/subjects/")
    return problems


def main(argv):
    root = Path(__file__).resolve().parent.parent
    args = list(argv)
    if "--root" in args:
        i = args.index("--root")
        root = Path(args[i + 1])
    problems = validate_tree(root)
    for problem in problems:
        print(f"DATA PROBLEM: {problem}")
    print(f"data validation: {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

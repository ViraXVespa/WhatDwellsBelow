"""Checks for the localization string layer
(design/systems/localization.md, CM-systems-loc).

Two halves, matching how this repo verifies everything else:

- Structural checks over the string DATA, in pure Python: the
  language registry is valid (source plus the settled 9 starter
  languages, each with a table), every table obeys the key
  convention, no table has duplicate or orphan keys, and every key
  the game code looks up exists in the source table.
- A behavioural check of the LOADER, run through the Godot binary
  when one is available (tests/loc_service_check.gd): lookup hits,
  fallback to English, and a source-missing key recorded as a data
  problem. Without a binary the structural half still stands, and
  the boot smoke covers the data in CI.
"""

import json
import os
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STRINGS = ROOT / "data" / "strings"

SOURCE = "en"
STARTER = {"es", "fr", "de", "pt-BR", "ja", "zh-Hans", "ko", "ru", "sv"}
KEY_RE = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$")
# The subject.* family is DERIVED, never authored (the text-key
# junction in design/content/content-pipeline.md): the subject id
# rides into the key verbatim, and DepthDriver ids are kebab-case,
# so subject-family segments may carry hyphens. The doc settles
# "lowercase dotted segments" plus "the subject's id verbatim";
# this is the form those two settlements take together.
SUBJECT_KEY_RE = re.compile(
    r"^subject(\.[a-z][a-z0-9]*(?:[-_][a-z0-9]+)*)+$")


def load_table(code):
    return json.loads((STRINGS / f"{code}.json").read_text(encoding="utf-8"))


def load_table_strict(code):
    """Parse a table failing on duplicate keys, which json.loads
    would otherwise collapse silently."""
    def no_dupes(pairs):
        table = {}
        for key, value in pairs:
            if key in table:
                raise ValueError(f"duplicate key {key!r} in {code}.json")
            table[key] = value
        return table
    return json.loads(
        (STRINGS / f"{code}.json").read_text(encoding="utf-8"),
        object_pairs_hook=no_dupes)


def registry():
    return json.loads((STRINGS / "languages.json").read_text(encoding="utf-8"))


def registered_codes():
    return [entry["code"] for entry in registry()["languages"]]


class TestLanguageRegistry(unittest.TestCase):
    def test_registry_names_english_as_source(self):
        self.assertEqual(registry()["source"], SOURCE)

    def test_registry_lists_source_plus_the_nine_starters(self):
        codes = registered_codes()
        self.assertEqual(len(codes), len(set(codes)), "codes are unique")
        self.assertEqual(set(codes), {SOURCE} | STARTER)

    def test_every_registered_language_has_a_table(self):
        for code in registered_codes():
            self.assertTrue((STRINGS / f"{code}.json").is_file(), code)

    def test_every_table_file_is_a_registered_language(self):
        # No stray tables the registry does not know about. The
        # registry itself and the translation pipeline's state file
        # (tools/translate.py) are data about the tables, not tables.
        files = {p.stem for p in STRINGS.glob("*.json")} \
            - {"languages", "translation-state"}
        self.assertEqual(files, set(registered_codes()))


class TestStringTables(unittest.TestCase):
    def test_source_table_obeys_the_key_convention(self):
        for key, value in load_table(SOURCE).items():
            if key.startswith("subject."):
                self.assertRegex(key, SUBJECT_KEY_RE, key)
            else:
                self.assertRegex(key, KEY_RE, key)
            self.assertIsInstance(value, str, key)
            self.assertNotEqual(value.strip(), "", key)

    def test_no_duplicate_keys_in_any_table(self):
        for code in registered_codes():
            load_table_strict(code)  # raises on a duplicate

    def test_no_orphan_keys_in_any_table(self):
        source_keys = set(load_table(SOURCE))
        for code in registered_codes():
            if code == SOURCE:
                continue
            orphans = set(load_table(code)) - source_keys
            self.assertEqual(orphans, set(), f"{code}: {orphans}")

    def test_all_values_are_strings(self):
        for code in registered_codes():
            for key, value in load_table(code).items():
                self.assertIsInstance(value, str, f"{code}:{key}")


class TestCodeLooksUpOnlySeededKeys(unittest.TestCase):
    def test_every_lookup_key_exists_in_the_source_table(self):
        source_keys = set(load_table(SOURCE))
        looked_up = set()
        for script in (ROOT / "game").rglob("*.gd"):
            code = "\n".join(
                line for line in script.read_text(encoding="utf-8").splitlines()
                if not line.lstrip().startswith("#"))
            looked_up |= set(re.findall(r'\.text\("([^"]+)"\)', code))
        self.assertTrue(looked_up, "the skeleton looks strings up")
        self.assertEqual(looked_up - source_keys, set())


def find_godot():
    candidates = [
        os.environ.get("GODOT_BIN"),
        "godot",
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
    ]
    for candidate in candidates:
        if not candidate:
            continue
        path = Path(candidate)
        if path.is_file() and os.access(path, os.X_OK):
            return str(path)
        found = subprocess.run(
            ["which", candidate], capture_output=True, text=True)
        if found.returncode == 0:
            return found.stdout.strip()
    return None


class TestLoaderBehaviour(unittest.TestCase):
    def test_loc_service_check_script(self):
        godot = find_godot()
        if godot is None:
            self.skipTest("no Godot binary available for the loader check")
        subprocess.run(
            [godot, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [godot, "--headless", "--path", str(ROOT),
             "--script", "tests/loc_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB LOC CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

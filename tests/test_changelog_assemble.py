"""Tests for the changelog tool's release assembly (Keep a Changelog form).

Split out of tests/test_changelog.py — the repo's standing answer
to a file over the caps floor is a split.

Run from the repo root:  python3 -m unittest discover -s tests
"""

import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location(
    "changelog_tool", REPO_ROOT / "tools" / "changelog.py"
)
cl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cl)


def entry_text(bump="patch", ship="no", summary="A change happened."):
    return f"bump: {bump}\nship: {ship}\n\n{summary}\n"


class AssembleTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        subprocess.run(
            ["git", "-C", str(self.root), "init", "-b", "main", "."],
            check=True, capture_output=True,
        )
        (self.root / cl.UNRELEASED_DIR).mkdir(parents=True)
        (self.root / cl.VERSION_FILE).write_text(
            json.dumps({"version": "0.0.0"}) + "\n"
        )

    def tearDown(self):
        self.tmp.cleanup()

    def add_entry(self, name, bump, ship, summary):
        (self.root / cl.UNRELEASED_DIR / name).write_text(
            entry_text(bump, ship, summary)
        )

    def test_assemble_first_release(self):
        self.add_entry("0.1.0-first-thing.md", "patch", "no", "First thing.")
        self.add_entry("0.1.0-second-thing.md", "minor", "yes", "Second thing.")
        version, ships, names = cl.assemble(self.root)
        self.assertEqual(version, (0, 1, 0))
        self.assertTrue(ships)
        self.assertEqual(len(names), 2)
        assembled = self.root / cl.CHANGELOG_DIR / "0.1.0.md"
        self.assertTrue(assembled.exists())
        content = assembled.read_text()
        self.assertIn("## [0.1.0] - ", content)
        self.assertIn("### Added", content)
        self.assertIn("- First thing.", content)
        self.assertIn("Second thing.", content)
        self.assertIn("[0.1.0]: https://github.com/ViraXVespa/", content)
        self.assertIn("Contains game-affecting changes: yes", content)
        self.assertEqual(
            json.loads((self.root / cl.VERSION_FILE).read_text())["version"],
            "0.1.0",
        )
        self.assertEqual(cl.pending_entry_paths(self.root), [])
        self.assertTrue(cl.release_ships(assembled))

    def test_assemble_no_ship(self):
        self.add_entry("0.1.0-docs-only.md", "patch", "no", "Docs only.")
        version, ships, _ = cl.assemble(self.root)
        self.assertFalse(ships)
        assembled = self.root / cl.CHANGELOG_DIR / "0.1.0.md"
        self.assertFalse(cl.release_ships(assembled))

    def test_assemble_groups_by_kind(self):
        (self.root / cl.UNRELEASED_DIR / "0.1.0-a-fix.md").write_text(
            "bump: patch\nship: no\nkind: fixed\n\nFixed the thing.\n"
        )
        self.add_entry("0.1.0-new-thing.md", "patch", "no", "New thing.")
        cl.assemble(self.root)
        content = (self.root / cl.CHANGELOG_DIR / "0.1.0.md").read_text()
        self.assertLess(content.index("### Added"), content.index("### Fixed"))
        self.assertIn("- Fixed the thing.", content)

    def test_assemble_with_no_entries_fails(self):
        with self.assertRaises(cl.ChangelogError):
            cl.assemble(self.root)

    def test_assemble_rejects_wrong_explicit_version(self):
        self.add_entry("0.1.0-a-thing.md", "patch", "no", "A thing.")
        with self.assertRaises(cl.ChangelogError):
            cl.assemble(self.root, "0.2.0")



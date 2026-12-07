"""Tests for tools/changelog.py — the changelog mechanics tool.

Run from the repo root:  python3 -m unittest discover -s tests
"""

import importlib.util
import json
import subprocess
import sys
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


class ParseEntryTests(unittest.TestCase):
    def test_well_formed(self):
        entry = cl.parse_entry_text(entry_text("minor", "yes", "Did a thing."))
        self.assertEqual(entry.bump, "minor")
        self.assertTrue(entry.ship)
        self.assertEqual(entry.summary, "Did a thing.")

    def test_missing_bump_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text("ship: no\n\nSummary.\n")

    def test_missing_ship_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text("bump: patch\n\nSummary.\n")

    def test_bad_bump_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text(entry_text(bump="huge"))

    def test_bad_ship_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text(entry_text(ship="maybe"))

    def test_empty_summary_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text("bump: patch\nship: no\n\n")

    def test_unknown_header_field_rejected(self):
        with self.assertRaises(cl.ChangelogError):
            cl.parse_entry_text("bump: patch\nship: no\nmood: calm\n\nS.\n")


class EntryNameTests(unittest.TestCase):
    def test_good_name(self):
        self.assertEqual(
            cl.split_entry_name("0.2.0-lantern-light-falloff.md"),
            ((0, 2, 0), "lantern-light-falloff"),
        )

    def test_bad_names(self):
        for name in ("notes.md", "0.2.0.md", "0.2-lantern.md",
                     "0.2.0-Lantern.md", "x.y.z-slug.md"):
            self.assertIsNone(cl.split_entry_name(name), name)

    def test_validate_reports_problems(self):
        problems = cl.validate_entry_text("notes.md", "nonsense")
        self.assertTrue(problems)
        self.assertEqual(
            cl.validate_entry_text("0.1.0-a-change.md", entry_text()), []
        )


class VersionTests(unittest.TestCase):
    def test_no_tag_first_release_is_010(self):
        self.assertEqual(cl.next_version(None, []), (0, 1, 0))
        self.assertEqual(cl.next_version(None, ["major"]), (0, 1, 0))
        self.assertEqual(cl.next_version(None, ["patch"]), (0, 1, 0))

    def test_apply_each_bump(self):
        self.assertEqual(cl.next_version((0, 1, 0), ["patch"]), (0, 1, 1))
        self.assertEqual(cl.next_version((0, 1, 0), ["minor"]), (0, 2, 0))
        self.assertEqual(cl.next_version((0, 1, 0), ["major"]), (1, 0, 0))

    def test_largest_bump_wins(self):
        self.assertEqual(
            cl.next_version((1, 2, 3), ["patch", "minor", "patch"]),
            (1, 3, 0),
        )
        self.assertEqual(
            cl.next_version((1, 2, 3), ["minor", "major"]), (2, 0, 0)
        )

    def test_tag_with_no_entries_is_an_error(self):
        with self.assertRaises(cl.ChangelogError):
            cl.next_version((0, 1, 0), [])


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
        self.assertIn("### first-thing", content)
        self.assertIn("Second thing.", content)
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

    def test_assemble_with_no_entries_fails(self):
        with self.assertRaises(cl.ChangelogError):
            cl.assemble(self.root)

    def test_assemble_rejects_wrong_explicit_version(self):
        self.add_entry("0.1.0-a-thing.md", "patch", "no", "A thing.")
        with self.assertRaises(cl.ChangelogError):
            cl.assemble(self.root, "0.2.0")


def git(root, *args):
    subprocess.run(
        ["git", "-C", str(root), "-c", "user.email=t@example.com",
         "-c", "user.name=Test", *args],
        check=True, capture_output=True, text=True,
    )


def git_out(root, *args):
    return subprocess.run(
        ["git", "-C", str(root), *args],
        check=True, capture_output=True, text=True,
    ).stdout.strip()


class ChangesetTests(unittest.TestCase):
    """check_push / check_pr against a real (temporary) git repo."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        git(self.root, "init", "-b", "main", ".")
        (self.root / cl.UNRELEASED_DIR).mkdir(parents=True)
        (self.root / cl.CHANGELOG_DIR / "README.md").write_text("# Changelog\n")
        (self.root / cl.UNRELEASED_DIR / ".gitkeep").write_text("")
        (self.root / cl.VERSION_FILE).write_text(
            json.dumps({"version": "0.0.0"}) + "\n"
        )
        (self.root / "game.txt").write_text("v1\n")
        git(self.root, "add", "-A")
        git(self.root, "commit", "-m", "base")

    def tearDown(self):
        self.tmp.cleanup()

    def head(self):
        return git_out(self.root, "rev-parse", "HEAD")

    def commit_change(self, with_entry=False, entry_name="0.1.0-a-change.md"):
        (self.root / "game.txt").write_text("changed\n")
        if with_entry:
            (self.root / cl.UNRELEASED_DIR / entry_name).write_text(
                entry_text("minor", "yes", "Changed the game.")
            )
        git(self.root, "add", "-A")
        git(self.root, "commit", "-m", "change")
        return self.head()

    def test_push_without_entry_fails(self):
        before = self.head()
        after = self.commit_change(with_entry=False)
        good, _ = cl.check_changeset(
            self.root, f"{before}..{after}", before
        )
        self.assertFalse(good)

    def test_push_with_entry_passes(self):
        before = self.head()
        after = self.commit_change(with_entry=True)
        good, messages = cl.check_changeset(
            self.root, f"{before}..{after}", before
        )
        self.assertTrue(good, messages)

    def test_push_with_malformed_entry_fails(self):
        before = self.head()
        (self.root / cl.UNRELEASED_DIR / "0.1.0-bad.md").write_text(
            "bump: huge\nship: no\n\nBad.\n"
        )
        git(self.root, "add", "-A")
        git(self.root, "commit", "-m", "bad entry")
        after = self.head()
        good, _ = cl.check_changeset(
            self.root, f"{before}..{after}", before
        )
        self.assertFalse(good)

    def test_pr_with_two_entries_fails(self):
        before = self.head()
        self.commit_change(with_entry=True)
        (self.root / cl.UNRELEASED_DIR / "0.1.0-second.md").write_text(
            entry_text("patch", "no", "Second.")
        )
        git(self.root, "add", "-A")
        git(self.root, "commit", "-m", "second entry")
        good, _ = cl.check_changeset(
            self.root, f"{before}...HEAD", before, exact_one=True
        )
        self.assertFalse(good)

    def test_release_push_passes(self):
        # A change with its entry merges first.
        before = self.head()
        self.commit_change(with_entry=True)
        good, _ = cl.check_changeset(self.root, f"{before}..HEAD", before)
        self.assertTrue(good)
        # Then a release assembles it and lands as its own push.
        cl.assemble(self.root)
        git(self.root, "add", "-A")
        git(self.root, "commit", "-m", "release 0.1.0")
        release_before = git_out(self.root, "rev-parse", "HEAD~1")
        good, messages = cl.check_changeset(
            self.root, f"{release_before}..HEAD", release_before
        )
        self.assertTrue(good, messages)
        self.assertEqual(cl.latest_tag(self.root), None)  # tagging is CI's job


if __name__ == "__main__":
    unittest.main()

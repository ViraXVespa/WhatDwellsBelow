"""The produced fixture's provenance for the single export
reader (design/content/content-pipeline.md, CM-content),
split out of tests/test_export_reader.py, which sits at its
caps baseline — the split is this repo's standing answer to a
file at its line).

The fixture in tests/fixtures/export-pinned is a real DepthDriver
export, produced at the commit its README names. Under the
coupling (protocol/coupling.md) there is no pin left to compare
that commit against; the check is that the named commit stands
in the coupled DepthDriver tree this clone judges with — the
CI form's transient tree (.coupling/DepthDriver) first, then
the sibling checkout coupling.toml declares. An uncoupled clone
skips, naming why; a coupled one must find the commit.
"""

import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURE_PINNED = ROOT / "tests" / "fixtures" / "export-pinned"


def coupled_depthdriver_tree():
    for candidate in (ROOT / ".coupling" / "DepthDriver",
                      ROOT.parent / "DepthDriver"):
        if (candidate / ".git").exists():
            return candidate
    return None


class TestFixtureProvenance(unittest.TestCase):
    def test_provenance_names_its_producing_commit(self):
        readme = (FIXTURE_PINNED / "README.md").read_text(encoding="utf-8")
        self.assertIn("produced", readme.lower())
        match = re.search(r"\b[0-9a-f]{40}\b", readme)
        self.assertIsNotNone(match, "the fixture README names no producing commit")
        tree = coupled_depthdriver_tree()
        if tree is None:
            self.skipTest("no coupled DepthDriver checkout stands "
                          "beside this clone (protocol/coupling.md)")
        out = subprocess.run(
            ["git", "-C", str(tree), "cat-file", "-t", match.group(0)],
            capture_output=True, text=True)
        self.assertEqual(out.stdout.strip(), "commit",
                         "the fixture's producing commit is not in the "
                         "coupled DepthDriver tree")


if __name__ == "__main__":
    unittest.main()

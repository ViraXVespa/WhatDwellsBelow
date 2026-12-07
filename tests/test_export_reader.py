"""Checks for the Phase 1 integration-spike groundwork.

Three things are guarded here: the DepthDriver submodule pin has moved
off the pre-storage-backend revision; the game's DepthDriver config
selects the SQLite backend (Vira's settled call); and the hand-made
export fixture the reader is tested against is internally consistent
(index, data document, and subject documents agree) and shaped like
the export the pinned DepthDriver writes — so the reader's fail-loud
tests in the boot smoke are exercising the real contract shapes, not
invented ones. The fixture is a stand-in for roadmap item 1.3's
unsettled contract; when the contract settles, the fixture changes.
"""

import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURE = ROOT / "tests" / "fixtures" / "export"
PRE_BACKEND_PIN = "6befe7275a4548436b4e2ca0c1e1456fd99af5a1"


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


class TestPinAndStoreSetup(unittest.TestCase):
    def test_submodule_pin_moved_off_the_pre_backend_revision(self):
        out = subprocess.run(
            ["git", "-C", str(ROOT), "ls-files", "-s", "tools/depthdriver"],
            capture_output=True, text=True, check=True).stdout.split()
        self.assertEqual(out[3], "tools/depthdriver")
        self.assertNotEqual(out[1], PRE_BACKEND_PIN)

    def test_game_config_selects_the_sqlite_backend(self):
        text = (ROOT / "depthdriver.toml").read_text(encoding="utf-8")
        self.assertIn('backend = "sqlite"', text)
        self.assertIn('schema = "dd.config/1"', text)

    def test_store_config_files_exist(self):
        # The content folder dd init laid down: types, recipes, style,
        # and the Build list it generated. (The SQLite database file
        # itself is created by DepthDriver on the first subject save —
        # reads never create it — so it is not part of this check.)
        for rel in ("depthdriver/types", "depthdriver/recipes",
                    "depthdriver/style/checks.yaml", "depthdriver/BUILD.md",
                    "depthdriver/lists.yaml"):
            self.assertTrue((ROOT / rel).exists(), rel)


class TestExportFixture(unittest.TestCase):
    def test_fixture_is_marked_a_stand_in(self):
        readme = (FIXTURE / "README.md").read_text(encoding="utf-8")
        self.assertIn("stand-in", readme)
        data = load_json(FIXTURE / "data.json")
        self.assertIn("HAND-MADE TEST FIXTURE", data["generated"])

    def test_index_data_and_subject_documents_agree(self):
        index = load_json(FIXTURE / "index.json")
        self.assertEqual(index["schema"], "dd.export.index/1")
        data = load_json(FIXTURE / "data.json")
        self.assertEqual(data["schema"], "dd.data-export/1")
        index_ids = sorted(e["id"] for e in index["subjects"])
        data_ids = sorted(s["id"] for s in data["subjects"])
        self.assertEqual(index_ids, data_ids)
        for entry in index["subjects"]:
            doc = load_json(FIXTURE / entry["type"] / (entry["id"] + ".json"))
            self.assertEqual(doc["schema"], "dd.export/1")
            self.assertEqual(doc["id"], entry["id"])
            self.assertEqual(doc["type"], entry["type"])
            self.assertEqual(doc["name"], entry["name"])

    def test_reader_validates_the_real_schema_identifications(self):
        text = (ROOT / "game" / "services" / "export_reader.gd").read_text(encoding="utf-8")
        for schema in ("dd.export.index/1", "dd.export/1", "dd.data-export/1"):
            self.assertIn(schema, text)
        self.assertIn("res://depthdriver/export", text)


if __name__ == "__main__":
    unittest.main()

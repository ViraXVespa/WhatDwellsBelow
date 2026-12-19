"""Structural checks for the Godot project skeleton
(CM-systems-boot, CM-ui-spaces, CM-systems-dungeon-entry,
CM-content-depthdriver).

These tests guard the skeleton's load-bearing shapes — the project
boots from the boot scene, the hybrid scene split holds (authored
spaces exist as scenes; the dungeon floor has NO scene, it is built in
code), the string data parses, the subject schema parses, and
DepthDriver stands coupled beside the tree, never a submodule —
so a later change that quietly breaks one fails here instead of
at first-build time.
"""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class TestProjectFile(unittest.TestCase):
    def test_project_godot_names_the_game_and_boot_scene(self):
        text = (ROOT / "project.godot").read_text(encoding="utf-8")
        self.assertIn('config/name="What Dwells Below"', text)
        self.assertIn('run/main_scene="res://game/main.tscn"', text)

    def test_no_web_posture_in_project(self):
        # No web feature tag, and no export presets file smuggling a
        # web preset in (architecture section 6: no web target).
        text = (ROOT / "project.godot").read_text(encoding="utf-8")
        self.assertNotIn('"Web"', text)
        presets = ROOT / "export_presets.cfg"
        if presets.is_file():
            self.assertNotIn("Web", presets.read_text(encoding="utf-8"))


class TestHybridScenes(unittest.TestCase):
    def test_authored_spaces_exist_as_scenes(self):
        for scene in ("main_menu.tscn", "hub.tscn", "character_creator.tscn"):
            self.assertTrue((ROOT / "game" / "spaces" / scene).is_file(), scene)

    def test_dungeon_floor_is_code_built_no_scene(self):
        dungeon_dir = ROOT / "game" / "dungeon"
        self.assertTrue((dungeon_dir / "dungeon_builder.gd").is_file())
        self.assertEqual(list(dungeon_dir.glob("*.tscn")), [])

    def test_boot_scene_exists(self):
        self.assertTrue((ROOT / "game" / "main.tscn").is_file())
        self.assertTrue((ROOT / "game" / "main.gd").is_file())

    def test_no_autoload_state_hub(self):
        text = (ROOT / "project.godot").read_text(encoding="utf-8")
        self.assertNotIn("[autoload]", text)


class TestDataScaffolds(unittest.TestCase):
    def test_english_strings_parse_and_cover_the_skeleton(self):
        table = json.loads((ROOT / "data" / "strings" / "en.json").read_text(encoding="utf-8"))
        for key in ("game.title", "menu.new_game", "hub.title",
                    "character.title", "dungeon.placeholder_note"):
            self.assertIn(key, table)

    def test_subject_schema_requires_id_kind_and_schema_version(self):
        schema = json.loads(
            (ROOT / "data" / "subjects" / "subject.schema.json").read_text(encoding="utf-8"))
        self.assertEqual(sorted(schema["required"]),
                         ["id", "kind", "schema_version"])

    def test_subject_template_parses(self):
        template = json.loads(
            (ROOT / "data" / "subjects" / "_template.json").read_text(encoding="utf-8"))
        self.assertIn("id", template)
        self.assertIn("kind", template)


class TestDepthDriverCoupling(unittest.TestCase):
    def test_coupling_declares_depthdriver(self):
        text = (ROOT / "coupling.toml").read_text(encoding="utf-8")
        self.assertIn("https://github.com/ViraXVespa/DepthDriver", text)
        self.assertIn('name = "depthdriver"', text)

    def test_no_submodule_stands_in_the_tree(self):
        # The submodule is retired (protocol/coupling.md): a gitlink
        # is a pin in effect, and the pin is abolished. DepthDriver
        # lives beside this repo as a coupled checkout; nothing of
        # it stands inside the tree.
        self.assertFalse((ROOT / ".gitmodules").exists())
        self.assertFalse((ROOT / "tools" / "depthdriver").exists())
        self.assertTrue((ROOT / "tools" / "coupling.py").is_file())

    def test_tool_tree_stays_behind_gdignore(self):
        # The parent repo owns tools/.gdignore, so Godot skips the
        # whole tree: importing the project must never scan the
        # repo's own tooling or drop generated .import files
        # inside it.
        self.assertTrue((ROOT / "tools" / ".gdignore").is_file())
        # The root depthdriver/ folder is NOT the tool repo: it is
        # the game's DepthDriver content folder (roadmap item 1.2),
        # named by the depthdriver.toml beside it, and it carries
        # no .git of its own — the tool repo itself lives only in
        # its own coupled checkout.
        self.assertTrue((ROOT / "depthdriver.toml").is_file())
        self.assertFalse((ROOT / "depthdriver" / ".git").exists())


if __name__ == "__main__":
    unittest.main()

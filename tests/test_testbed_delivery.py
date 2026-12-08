"""Structural and behavioural checks for the delivered DepthDriver
testbed (roadmap item 4.1).

The structural half guards the settled shape: the testbed copy the
setup step (tools/setup_testbed.py) delivered into dd_testbed/ is
present and complete, it still matches the pinned submodule's
testbed file for file (a stale or hand-edited copy fails here —
refreshing is re-running the step, never editing the copy), the
sample art the step draws is in place, and none of the testbed's
global class names collide with the game's own. The behavioural
half runs the testbed's own headless self-check (when a Godot
binary is available): TESTBED OK against the bundled sample is
the delivery's proof.
"""

import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTBED = ROOT / "dd_testbed"
SOURCE = ROOT / "tools" / "depthdriver" / "depthdriver" / "godot" / "testbed"


def _class_names(folder):
    names = {}
    for path in sorted(folder.rglob("*.gd")):
        for match in re.finditer(r"^class_name\s+(\w+)", path.read_text(
                encoding="utf-8"), re.MULTILINE):
            names[match.group(1)] = path.relative_to(ROOT).as_posix()
    return names


class TestTestbedShape(unittest.TestCase):
    def test_copy_is_present_and_complete(self):
        for rel in ("README.md",
                    "dd_export_loader.gd", "dd_paperdoll.gd",
                    "dd_preview_stage.gd", "dd_subject_stage.gd",
                    "dd_testbed.gd", "dd_self_check.gd",
                    "preview_stage.tscn", "subject_stage.tscn",
                    "testbed.tscn", "self_check.tscn",
                    "sample/record.json",
                    "sample/export/index.json", "sample/export/data.json"):
            self.assertTrue((TESTBED / rel).is_file(), rel)

    def test_sample_art_was_drawn_by_the_step(self):
        # The art is not stored as picture files in DepthDriver;
        # the delivery draws the sample's shapes as it places the
        # testbed. Its absence means the copy did not come from
        # the delivery.
        for rel in ("sample/art/enemy/sample-slime/front.png",
                    "sample/art/customization/red-cape/layer-cape.png",
                    "sample/art/customization/red-hair/layer-hair.png"):
            self.assertTrue((TESTBED / rel).is_file(), rel)

    def test_no_class_name_collisions_with_the_game(self):
        testbed = _class_names(TESTBED)
        game = _class_names(ROOT / "game")
        shared = sorted(set(testbed) & set(game))
        self.assertEqual(shared, [],
                         f"class names declared by both the testbed "
                         f"and the game: {shared}")


@unittest.skipIf(not SOURCE.is_dir(),
                 "DepthDriver submodule not checked out")
class TestTestbedFreshness(unittest.TestCase):
    def test_copy_matches_the_pinned_testbed(self):
        # Every file the pinned DepthDriver ships for the testbed
        # must be in the copy, byte for byte. (The sample art is
        # the one exception the other way: the step draws it, so
        # it exists only in the copy.)
        stale = []
        for source in sorted(SOURCE.rglob("*")):
            if not source.is_file():
                continue
            rel = source.relative_to(SOURCE)
            placed = TESTBED / rel
            if not placed.is_file() or placed.read_bytes() != source.read_bytes():
                stale.append(rel.as_posix())
        self.assertEqual(stale, [],
                         "dd_testbed/ is stale or hand-edited; re-run "
                         "tools/setup_testbed.py (never edit the copy): "
                         + ", ".join(stale))


def _godot_binary():
    for candidate in (
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ):
        if candidate and Path(candidate).exists():
            return candidate
    return None


GODOT = _godot_binary()


@unittest.skipIf(GODOT is None, "no Godot binary available")
class TestTestbedBehaviour(unittest.TestCase):
    def test_self_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "res://dd_testbed/self_check.tscn"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("TESTBED OK", out.stdout)


if __name__ == "__main__":
    unittest.main()

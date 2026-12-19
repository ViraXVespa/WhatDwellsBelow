"""Structural and behavioural checks for the delivered DepthDriver
testbed (design/content/content-pipeline.md,
CM-content-depthdriver; roadmap item 4.1).

The structural half guards the settled shape: the testbed copy the
setup step (tools/setup_testbed.py) delivered into dd_testbed/ is
present and complete, it still matches the coupled DepthDriver
tree's testbed file for file (a stale or hand-edited copy fails
here — refreshing is re-running the step, never editing the
copy), the sample art the step draws is in place, and none of the
testbed's global class names collide with the game's own. The
behavioural half runs the testbed's own headless self-check (when
a Godot binary is available): TESTBED OK against the bundled
sample is the delivery's proof.
"""

import importlib.util
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTBED = ROOT / "dd_testbed"


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _coupled_testbed_source():
    """The testbed source the delivery step copies from, or None
    when no coupled DepthDriver tree stands beside this clone.

    The tree is resolved the delivery's own way: the CI form's
    transient tree (.coupling/DepthDriver, protocol/coupling.md)
    stands first — the candidate order test_export_provenance.py
    established for reading the coupled tree — and the delivery
    tool's own resolution (tools/setup_testbed.py's coupled-tree
    finder: this clone's git config, else the sibling directory
    coupling.toml declares) answers otherwise. The source inside
    the tree is the delivery's own layout: DepthDriver's delivery
    code names depthdriver/godot/testbed as what it copies."""
    setup_testbed = _load("setup_testbed", "tools/setup_testbed.py")
    candidates = [ROOT / ".coupling" / "DepthDriver",
                  setup_testbed._coupled_tree(ROOT)]
    for tree in candidates:
        source = tree / "depthdriver" / "godot" / "testbed"
        if source.is_dir():
            return source
    return None


SOURCE = _coupled_testbed_source()


def _shipped_files(source):
    """The files the delivery places, by the delivery's own
    definition: everything under the source except a folder's
    project.godot (never copied — a project file inside the host
    project reads as a nested project and the host's import scan
    ignores the folder holding it), the delivery's manifest, and
    interpreter caches."""
    for path in sorted(source.rglob("*")):
        if not path.is_file():
            continue
        if "__pycache__" in path.parts:
            continue
        if path.name in ("project.godot", ".dd-testbed.json"):
            continue
        yield path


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

    def test_no_project_file_inside_the_copy(self):
        # The delivery never places a project.godot: inside the
        # host project it would read as a nested project, and the
        # host's import scan ignores the whole folder holding it —
        # every testbed class would silently leave the class
        # cache. A copy carrying one did not come from the step.
        nested = [p.relative_to(TESTBED).as_posix()
                  for p in sorted(TESTBED.rglob("project.godot"))]
        self.assertEqual(nested, [],
                         f"dd_testbed/ carries a nested project "
                         f"file: {nested}")


class TestTestbedFreshness(unittest.TestCase):
    def test_copy_matches_the_coupled_testbed(self):
        # Every file the coupled DepthDriver ships for the
        # testbed must be in the copy, byte for byte. (The sample
        # art is the one exception the other way: the step draws
        # it, so it exists only in the copy.) An uncoupled clone
        # skips, naming why — test_export_provenance.py's settled
        # convention for checks that read the coupled tree — and
        # the skip says on its face that the proof did not run; a
        # coupled clone must find the tree and judge against it.
        if SOURCE is None:
            self.skipTest(
                "no coupled DepthDriver checkout stands beside "
                "this clone (protocol/coupling.md), so the "
                "testbed freshness proof did not run")
        stale = []
        for source in _shipped_files(SOURCE):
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

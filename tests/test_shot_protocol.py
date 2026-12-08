"""Structural and behavioural checks for the GameRight shot
protocol's game-side half (protocol/shot-protocol.md).

The structural half guards the settled shape: the handler lives
behind the Dbg door in the separated debug area (live code names
only the doors), the harness data the driver reads from this tree
exists and parses, and the protocol doc is in place. The
behavioural half runs tests/shot_protocol_check.gd under Godot
(when a binary is available): flag parsing edge cases, ref
resolution, the texts collection, the capture pipeline, the save
guard, and whole flow runs through the step runner.
"""

import json
import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestShotProtocolShape(unittest.TestCase):
    def test_handler_files_exist(self):
        for rel in ("game/cli_args.gd", "game/dbg.gd",
                    "game/debug/shot_args.gd", "game/debug/shot_driver.gd",
                    "game/debug/shot_capture.gd", "game/debug/shot_pose.gd",
                    "game/debug/step_ref.gd", "game/debug/step_texts.gd",
                    "game/debug/step_input.gd", "game/debug/step_ops.gd",
                    "game/debug/step_runner.gd",
                    "protocol/shot-protocol.md"):
            self.assertTrue((ROOT / rel).is_file(), rel)

    def test_live_code_names_only_the_doors(self):
        # The Dbg principle: the composer asks the doors; only
        # dbg.gd may name the debug area, and only cli_args.gd /
        # dbg.gd carry the flag names in live code.
        main = _read("game/main.gd")
        self.assertIn("CliArgs.has(", main)
        self.assertIn("Dbg.shot_driver(", main)
        self.assertNotIn("game/debug", main)
        self.assertNotIn("gameright-shot", main)
        for path in (ROOT / "game").rglob("*.gd"):
            rel = path.relative_to(ROOT).as_posix()
            if rel.startswith("game/debug/"):
                continue
            text = path.read_text(encoding="utf-8")
            if rel != "game/dbg.gd":
                self.assertNotIn("game/debug/", text, rel)
            if rel not in ("game/dbg.gd", "game/debug/shot_args.gd"):
                self.assertNotIn("--gameright-shot", text, rel)

    def test_no_autoload_state_hub(self):
        self.assertNotIn("[autoload]", _read("project.godot"))

    def test_harness_data_parses(self):
        flows = ROOT / "tools" / "data" / "shot-flows"
        for name in ("title", "title-to-hub", "hub"):
            data = json.loads((flows / f"{name}.json").read_text(
                encoding="utf-8"))
            self.assertIn("scene", data, name)
            self.assertIn("covers", data, name)
            ops = [step.get("op") for step in data["steps"]]
            self.assertIn("shot", ops, name)
            self.assertTrue(
                any(op in ("assert", "assert_texts") for op in ops), name)
        states = json.loads((flows / "states.json").read_text(
            encoding="utf-8"))
        self.assertTrue(states["sources"])
        text_size = json.loads(
            (ROOT / "tools" / "data" / "text-size.json").read_text(
                encoding="utf-8"))
        self.assertIn("desktop", text_size["viewports"])
        self.assertEqual(text_size["gate"], [])


def _godot_binary():
    candidates = [
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return candidate
    return None


GODOT = _godot_binary()


@unittest.skipIf(GODOT is None, "no Godot binary available")
class TestShotProtocolBehaviour(unittest.TestCase):
    def test_shot_protocol_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/shot_protocol_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertEqual(result.returncode, 0,
                         result.stdout + result.stderr)
        self.assertIn("WDB SHOT PROTOCOL CHECK OK", result.stdout)


if __name__ == "__main__":
    unittest.main()

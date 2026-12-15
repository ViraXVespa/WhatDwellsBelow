"""Tests for the ability-set swap (design/systems/input.md —
the full gameplay map and the 2026-12-14 set-swap ruling;
design/systems/combat.md — the equipped special).

The set model lives in its own module beside the combat core,
and the behavioural contracts are proved by
tests/ability_sets_check.gd (split out of combat_check.gd,
which sits at its caps baseline): the swap's scope, the
per-set cooldown discipline, and the pending re-equip's
per-set home. These tests pin the shapes from outside the
game and run the Godot check when a binary is available.
"""

import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class TestAbilitySetsShape(unittest.TestCase):
    def test_set_model_module_exists_and_codemap_names_it(self):
        self.assertTrue((ROOT / "game" / "combat" / "ability_sets.gd").is_file())
        codemap = (ROOT / "design" / "codemap.md").read_text(encoding="utf-8")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-systems-combat "))
        self.assertIn("ability_sets.gd", row)
        self.assertIn("| active |", row)

    def test_core_delegates_to_the_set_model(self):
        core = (ROOT / "game" / "combat" / "player_combat.gd").read_text(
            encoding="utf-8")
        self.assertIn("AbilitySets.new()", core)
        self.assertIn("swap_just", core)


def _godot_binary():
    candidates = [
        os.environ.get("GODOT_BIN"),
        str(Path.home() / ".local" / "share" / "godot"
            / "Godot_v4.7.2-stable_linux.x86_64"),
        shutil.which("godot"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).exists():
            return candidate
    return None


GODOT = _godot_binary()


@unittest.skipIf(GODOT is None, "no Godot binary available")
class TestAbilitySetsBehaviour(unittest.TestCase):
    def test_ability_sets_check(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            check=True, capture_output=True, timeout=300)
        out = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/ability_sets_check.gd"],
            capture_output=True, text=True, timeout=300)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("WDB ABILITY SETS CHECK OK", out.stdout)


if __name__ == "__main__":
    unittest.main()

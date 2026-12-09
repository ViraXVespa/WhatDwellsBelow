"""Structural and behavioural checks for Report Bug.

The structural half guards the settled shape of
design/ui/menus-and-hud.md's Report Bug section in code: the
report client is a leaf service composed with the services
(never a page-owned send, never an autoload), its category
set is exactly the relay's accepted set (pinned here against
the relay's own list, so an edit to either side is a
conscious act), every category the picker can offer has a
string, the translation pick routes to the localization
door (issue #126) and the language picker carries the
machine-draft note, the Settings page builds the real form
over the service's doors, and the design doc + codemap
record the settled mechanism. The behavioural half runs
tests/bug_report_check.gd under Godot (when a binary is
available).
"""

import json
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SERVICE = "game/services/bug_report.gd"
RELAY_URL = "https://wdb-bug-relay.viraxvespa.workers.dev/report"

# The relay's accepted category set (its doors table, mirrored
# by the demo's generated bug_doors data and verified against
# the live relay on 2026-12-08). The service's DOORS must
# equal this: a category outside it is one the relay refuses.
EXPECTED_DOORS = {
    "overview": [],
    "input": ["platforms_gamepad", "rebind_prompts", "kb_mouse",
              "web_touch", "input_live"],
    "localization": [],
    "camera": [],
    "graphics": ["env", "ground", "volume", "buffer", "actor"],
    "player": [],
    "combat": [],
    "skills": [],
    "inventory": ["bag", "gear", "meta", "inventory_live"],
    "gear_ui": ["board", "stats", "reequip", "chrome"],
    "hub": ["crystal", "benches", "guild", "yard", "bake"],
    "dungeon": ["gen", "gates", "crystals", "stream"],
    "enemies": [],
    "interactables": [],
    "ui": ["theme", "title_web", "hud", "pause", "run_flow",
           "gear_entry", "style", "controls", "anvil", "loadout",
           "extract", "ghost_shop", "recap", "quest_board",
           "receptionist", "transitions"],
    "debug": ["menu", "playtest", "bench", "anim_browser", "smokes"],
    "audio_visual": [],
    "save_tech": ["persist", "web", "runtime", "benchmarks"],
    "feel": [],
    "edge_cases": [],
    "coverage": [],
    "art_pipeline": ["content", "mesh"],
    "archives": ["catalog", "play", "ui"],
}


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def _service_doors():
    text = _read(SERVICE)
    block = text.split("const DOORS: Dictionary = {", 1)[1].split("\n}", 1)[0]
    doors = {}
    for match in re.finditer(r'"([a-z_]+)": \[([^\]]*)\]', block):
        jobs = re.findall(r'"([a-z_]+)"', match.group(2))
        doors[match.group(1)] = jobs
    return doors


class TestReportServiceShape(unittest.TestCase):
    def test_service_file_and_identity(self):
        self.assertTrue((ROOT / SERVICE).is_file())
        text = _read(SERVICE)
        self.assertIn("class_name BugReportService", text)
        self.assertIn("extends Node", text)
        self.assertIn(RELAY_URL, text)

    def test_category_set_is_the_relays(self):
        self.assertEqual(_service_doors(), EXPECTED_DOORS)

    def test_state_keys_are_the_relays(self):
        text = _read(SERVICE)
        for key in ("version", "platform", "build", "scene", "floor",
                    "seed", "pos", "loadout", "recent", "perf",
                    "settings", "run", "uptime_s"):
            self.assertIn('"%s"' % key, text, key)

    def test_every_category_has_a_string(self):
        en = json.loads(_read("data/strings/en.json"))
        for door, jobs in EXPECTED_DOORS.items():
            self.assertIn("bug_report.door." + door, en, door)
            for job in jobs:
                self.assertIn("bug_report.job.%s.%s" % (door, job),
                              en, door + "." + job)

    def test_every_literal_string_key_exists(self):
        en = json.loads(_read("data/strings/en.json"))
        for rel in (SERVICE, "game/menus/pages/page_settings.gd"):
            for key in set(re.findall(r'"(bug_report\.[a-z_.]+)"',
                                      _read(rel))):
                if key.endswith("."):
                    continue  # a built prefix (door./job.), covered above
                self.assertIn(key, en, "%s in %s" % (key, rel))

    def test_translation_pick_routes_to_the_localization_door(self):
        # Issue #126 (ruling R2): the quick picks carry a
        # translation pick, and the service routes it to the
        # relay's localization door — a door in the accepted
        # set with no jobs, verified against the live relay's
        # dry-run on 2026-12-08.
        text = _read(SERVICE)
        self.assertIn('"bug_report.kind_translation"', text)
        self.assertIn('LOCALIZATION_DOOR := "localization"', text)
        self.assertIn("kind_door", text)
        self.assertEqual(EXPECTED_DOORS["localization"], [])
        en = json.loads(_read("data/strings/en.json"))
        self.assertIn("bug_report.kind_translation", en)

    def test_no_hand_built_second_table(self):
        # The retired open-point note is gone from the source
        # table and from the page.
        en = json.loads(_read("data/strings/en.json"))
        self.assertNotIn("settings.report_bug.note", en)
        self.assertNotIn("settings.report_bug.note",
                         _read("game/menus/pages/page_settings.gd"))


class TestWiring(unittest.TestCase):
    def test_composer_owns_the_service(self):
        main = _read("game/main.gd")
        self.assertIn("BugReportService.new()", main)
        self.assertIn("add_child(_bug_report)", main)
        self.assertIn("_bug_report.begin_session(self, shot != null)", main)
        self.assertIn("_bug_report", main.split("_pause.setup(", 1)[1]
                      .split(")", 1)[0])

    def test_flow_hands_it_to_the_title(self):
        flow = _read("game/services/flow.gd")
        self.assertIn("func bind_bug_report(", flow)
        self.assertIn("func bug_report_service(", flow)
        menu = _read("game/spaces/main_menu.gd")
        self.assertIn("_flow.bug_report_service()", menu)

    def test_shell_passes_it_to_the_settings_page(self):
        shell = _read("game/menus/pause_menu.gd")
        self.assertIn("bug_report: BugReportService", shell)
        self.assertIn(
            '_pages["settings"].setup(loc, settings, input, bug_report)',
            shell)

    def test_page_speaks_only_through_the_service(self):
        page = _read("game/menus/pages/page_settings.gd")
        for door in ("payload(", "post(", "status_text(",
                     "email_ok(", "has_crash_log(", "capture("):
            self.assertIn(door, page, door)
        # The page never touches the network or the URL itself.
        self.assertNotIn("HTTPRequest", page)
        self.assertNotIn("workers.dev", page)

    def test_page_routes_the_translation_pick(self):
        page = _read("game/menus/pages/page_settings.gd")
        self.assertIn("BugReportService.kind_door(_form_kind)", page)

    def test_draft_note_at_the_language_picker(self):
        # Ruling R2's honest copy: a non-source language is
        # labelled a machine draft beside the picker, through
        # the string layer.
        en = json.loads(_read("data/strings/en.json"))
        self.assertIn("settings.translation_draft", en)
        page = _read("game/menus/pages/page_settings.gd")
        self.assertIn('"settings.translation_draft"', page)
        self.assertIn("source_locale()", page)


class TestDesignRecord(unittest.TestCase):
    def test_doc_settles_the_mechanism(self):
        doc = _read("design/ui/menus-and-hud.md")
        self.assertIn("## Settled: Report Bug", doc)
        self.assertNotIn("mechanism an open design point", doc)
        self.assertNotIn("Report Bug's destination/mechanism", doc)

    def test_doc_specs_the_localization_route(self):
        doc = _read("design/ui/menus-and-hud.md")
        self.assertIn("### Localization reports", doc)
        self.assertIn("A translation is wrong", doc)
        self.assertIn("itch comments", doc)

    def test_codemap_row_is_active(self):
        codemap = _read("design/codemap.md")
        row = next(line for line in codemap.splitlines()
                   if line.startswith("| CM-ui-report-bug "))
        self.assertIn("game/services/bug_report.gd", row)
        self.assertIn("| active |", row)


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
class TestBugReportBehaviour(unittest.TestCase):
    def test_bug_report_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/bug_report_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB BUG REPORT CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0,
                         result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

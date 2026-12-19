"""Structural and behavioural checks for the flow layer.

The structural half guards the settled shape of
design/systems/boot-and-flow.md in code: the closed service roster
exists as services, the leg layer and modal stack live on flow, the
campaign session is its own object, and no autoload has appeared.
The behavioural half runs tests/flow_service_check.gd under Godot
(when a binary is available): the leg walk with its step
discipline, the modal stack, the session lifecycle, settings over
the profile store, and the audio shell.
"""

import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class TestRosterServices(unittest.TestCase):
    def test_roster_service_files_exist(self):
        for rel in ("game/services/flow.gd",
                    "game/services/flow_loader.gd",
                    "game/services/campaign.gd",
                    "game/services/settings.gd",
                    "game/services/audio.gd",
                    "game/services/save.gd",
                    "game/services/loc.gd",
                    "game/services/game_data.gd",
                    "game/services/export_reader.gd"):
            self.assertTrue((ROOT / rel).is_file(), rel)

    def test_no_autoload_state_hub(self):
        # The roster is constructed by the composer; an autoload
        # section in the project file is the App pattern returning.
        self.assertNotIn("[autoload]", _read("project.godot"))

    def test_composer_constructs_the_roster_and_applies_settings(self):
        main = _read("game/main.gd")
        for service in ("LocService", "GameDataService",
                        "ExportReaderService", "SaveService",
                        "SettingsService", "AudioService",
                        "FlowService"):
            self.assertIn(service + ".new()", main, service)
        # Boot order (boot-and-flow.md): construct -> load profile
        # and apply settings -> the boot sequence (gate, splash,
        # title — audio-visual-splash.md).
        self.assertLess(main.index("apply_boot_settings()"),
                        main.index("show_boot_sequence()"))


class TestFlowShape(unittest.TestCase):
    def test_the_closed_leg_set_is_named(self):
        flow = _read("game/services/flow.gd")
        for leg in ("title_to_hub", "hub_to_dungeon", "next_floor",
                    "run_end", "to_title"):
            self.assertIn('"%s"' % leg, flow, leg)
            self.assertIn("func leg_%s(" % leg, flow, leg)

    def test_modal_stack_surface_exists(self):
        flow = _read("game/services/flow.gd")
        for method in ("push_modal", "pop_modal", "close_modal",
                       "current_modal", "modal_depth",
                       "any_modal_open"):
            self.assertIn("func %s(" % method, flow, method)

    def test_session_lifecycle_lives_on_flow(self):
        flow = _read("game/services/flow.gd")
        self.assertIn("func campaign_session(", flow)
        self.assertIn("CampaignSession.open", flow)

    def test_flow_drives_the_domain_store_lifecycles(self):
        # The stores leg 1 opens and leg 5 closes: inventory,
        # making, and hub ride the same bind/open/close pattern
        # as progression, quests, and combat — the wiring the
        # Inventory page's live rendering depends on (PR #69
        # flagged the inventory's absence; the making and hub
        # stores shared the gap and the seam).
        flow = _read("game/services/flow.gd")
        main = _read("game/main.gd")
        for service, member in (("InventoryService", "_inventory"),
                                ("MakingService", "_making"),
                                ("HubService", "_hub"),
                                ("StoryService", "_story"),
                                ("DialogueService", "_dialogue")):
            bind = "bind_%s(" % member.strip("_")
            self.assertIn("func %s" % bind, flow, service)
            self.assertIn("%s.open_character(character_id)" % member,
                          flow, service)
            self.assertIn("%s.close_character()" % member, flow, service)
            self.assertIn("_flow.%s%s)" % (bind, member), main, service)

    def test_gathering_session_attachment_is_wired(self):
        # Gathering holds no store to open: its lifecycle is
        # the session attachment, driven by flow at the same
        # seams as progression's — attach at leg 1, detach with
        # the loadout cleared at leg 5 (and in leg 1's failure
        # cleanup) — and the composer binds it into flow. An
        # unattached composed instance reads venue "hub"
        # forever, which is the silent failure this wiring
        # exists to prevent; the behaviour is proven by
        # tests/flow_service_check.gd's domain case.
        flow = _read("game/services/flow.gd")
        main = _read("game/main.gd")
        self.assertIn("func bind_gathering(", flow)
        self.assertIn("_gathering.attach_session(_session)", flow)
        self.assertIn("_gathering.detach_session()", flow)
        self.assertIn("_gathering.clear_loadout()", flow)
        self.assertIn("_flow.bind_gathering(_gathering)", main)

    def test_codemap_rows_are_active(self):
        codemap = _read("design/codemap.md")
        for row_id, needle in (
                ("CM-systems-flow", "game/services/flow.gd"),
                ("CM-systems-campaign", "game/services/campaign.gd"),
                ("CM-systems-settings-profile", "game/services/settings.gd"),
                ("CM-content-audio", "game/services/audio.gd")):
            row = next(line for line in codemap.splitlines()
                       if line.startswith("| %s " % row_id))
            self.assertIn(needle, row, row_id)
            self.assertIn("| active |", row, row_id)


class TestAudioShell(unittest.TestCase):
    def test_bus_layout_and_empty_cue_table(self):
        audio = _read("game/services/audio.gd")
        for bus in ("Music", "SFX", "Voice"):
            self.assertIn('"%s"' % bus, audio, bus)
        # The cue table is game-side data and starts empty: cue
        # content arrives with the Phase 5 audio rungs, not here.
        self.assertIn("CUE_TABLE := {}", audio)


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
class TestFlowServiceBehaviour(unittest.TestCase):
    def test_flow_service_check_script(self):
        subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT), "--import"],
            capture_output=True, text=True, timeout=300)
        result = subprocess.run(
            [GODOT, "--headless", "--path", str(ROOT),
             "--script", "tests/flow_service_check.gd"],
            capture_output=True, text=True, timeout=120)
        self.assertIn("WDB FLOW CHECK OK", result.stdout,
                      result.stdout + result.stderr)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

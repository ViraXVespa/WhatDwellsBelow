"""Tests for the state-packet artifacts
(design/systems/state-packets.md, CM-systems-state-packets;
roadmap item 8.1).

The packet contract's mechanical half: the schema at
playtest/packets/packet.schema.json, the golden fixtures beside it,
and tools/validate_packets.py as the prove gate. The discipline is
the save system's golden-fixture discipline reused: every golden
validates clean, a schema edit that breaks a golden fails here
loudly, and the version-mismatch fixture is REFUSED — there are no
packet migrations to fall back to, by design
(design/systems/state-packets.md).

Run from the repo root:  python3 -m unittest discover -s tests
"""

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKETS_DIR = ROOT / "playtest" / "packets"
GOLDEN_DIR = PACKETS_DIR / "fixtures" / "v1"
INVALID_DIR = PACKETS_DIR / "fixtures" / "invalid"


def _load_tool(name):
    spec = importlib.util.spec_from_file_location(
        name, ROOT / "tools" / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


validate_packets = _load_tool("validate_packets")
validate_data = _load_tool("validate_data")


def _golden(name):
    return json.loads((GOLDEN_DIR / name).read_text(encoding="utf-8"))


class GoldenFixtureTests(unittest.TestCase):
    def test_every_golden_validates_clean(self):
        files = validate_packets.golden_files()
        self.assertGreaterEqual(len(files), 6)
        for path in files:
            with self.subTest(fixture=path.name):
                problems, refusals, _notes = \
                    validate_packets.validate_file(path)
                self.assertEqual(refusals, [])
                self.assertEqual(problems, [])

    def test_golden_roster_covers_kinds_phases_and_debug_truth(self):
        roster = {}
        for path in validate_packets.golden_files():
            packet = json.loads(path.read_text(encoding="utf-8"))
            roster.setdefault(packet["kind"], set()).add(packet["phase"])
        self.assertEqual(roster.get("decision"),
                         {"dungeon", "hub", "menu"})
        self.assertEqual(roster.get("event"), {"dungeon", "hub"})
        with_truth = [p.name for p in validate_packets.golden_files()
                      if validate_packets.has_debug_truth(
                          json.loads(p.read_text(encoding="utf-8")))]
        without_truth = [p.name for p in validate_packets.golden_files()
                         if p.name not in with_truth]
        self.assertTrue(with_truth)
        self.assertTrue(without_truth)

    def test_schema_uses_only_the_supported_keyword_subset(self):
        problems = []

        def walk(schema, where):
            validate_data.check_schema_keywords(schema, where, problems)
            for key, sub in (schema.get("properties") or {}).items():
                walk(sub, f"{where}.{key}")
            if isinstance(schema.get("items"), dict):
                walk(schema["items"], f"{where}[]")

        walk(validate_packets.SCHEMA, "packet.schema")
        self.assertEqual(problems, [])


class RefusalAndFailureTests(unittest.TestCase):
    def test_version_mismatch_is_refused_not_migrated(self):
        problems, refusals, _notes = validate_packets.validate_file(
            INVALID_DIR / "ver-mismatch.json")
        self.assertEqual(problems, [])
        self.assertEqual(len(refusals), 1)
        self.assertIn("no packet migrations", refusals[0])
        self.assertIn("2", refusals[0])
        self.assertIn("1", refusals[0])

    def test_missing_block_fails(self):
        problems, refusals, _notes = validate_packets.validate_file(
            INVALID_DIR / "decision-missing-actions.json")
        self.assertEqual(refusals, [])
        self.assertTrue(any("actions" in p for p in problems),
                        problems)

    def test_main_exit_codes(self):
        self.assertEqual(
            validate_packets.main([str(GOLDEN_DIR / "event-hub.json")]), 0)
        self.assertEqual(
            validate_packets.main(
                [str(INVALID_DIR / "decision-missing-actions.json")]), 1)
        self.assertEqual(
            validate_packets.main(
                [str(INVALID_DIR / "ver-mismatch.json")]), 2)

    def test_mutated_goldens_fail(self):
        packet = _golden("decision-dungeon.json")
        del packet["world"]
        problems, refusal = validate_packets.check_packet(packet)
        self.assertIsNone(refusal)
        self.assertTrue(any("world" in p for p in problems), problems)

        packet = _golden("decision-dungeon.json")
        del packet["world"]["floor"]
        problems, _ = validate_packets.check_packet(packet)
        self.assertTrue(any("floor" in p for p in problems), problems)

        packet = _golden("decision-hub.json")
        del packet["actions"]["hub"]
        problems, _ = validate_packets.check_packet(packet)
        self.assertTrue(any("hub" in p for p in problems), problems)

        packet = _golden("event-dungeon.json")
        packet["goals"]["events"] = []
        problems, _ = validate_packets.check_packet(packet)
        self.assertTrue(any("events" in p for p in problems), problems)

        packet = _golden("decision-dungeon.json")
        packet["player"]["skills"]["magic"] = {"level": "fourteen"}
        problems, _ = validate_packets.check_packet(packet)
        self.assertTrue(any("skills" in p for p in problems), problems)

    def test_debug_truth_is_noted_not_a_problem(self):
        problems, refusals, notes = validate_packets.validate_file(
            GOLDEN_DIR / "decision-dungeon-debug-truth.json")
        self.assertEqual(problems, [])
        self.assertEqual(refusals, [])
        self.assertTrue(any("debug_truth" in n for n in notes), notes)


class StreamAndViewTests(unittest.TestCase):
    def test_ndjson_stream_validates(self):
        lines = []
        for name in ("decision-dungeon.json", "event-dungeon.json",
                     "event-hub.json"):
            lines.append(json.dumps(_golden(name)))
        with tempfile.NamedTemporaryFile(
                "w", suffix=".ndjson", delete=False) as handle:
            handle.write("\n".join(lines) + "\n")
            path = Path(handle.name)
        problems, refusals, _notes = validate_packets.validate_file(path)
        self.assertEqual(problems, [])
        self.assertEqual(refusals, [])

    def test_stream_with_a_mismatched_packet_is_refused(self):
        lines = [json.dumps(_golden("event-hub.json"))]
        mismatch = _golden("decision-dungeon.json")
        mismatch["ver"] = 99
        lines.append(json.dumps(mismatch))
        with tempfile.NamedTemporaryFile(
                "w", suffix=".ndjson", delete=False) as handle:
            handle.write("\n".join(lines) + "\n")
            path = Path(handle.name)
        _problems, refusals, _notes = validate_packets.validate_file(path)
        self.assertEqual(len(refusals), 1)

    def test_view_renders_a_decision_packet(self):
        view = validate_packets.render_view(_golden("decision-hub.json"))
        self.assertIn("golden-hub-run", view)
        self.assertIn("notice-board", view)
        self.assertIn("board offers", view)
        self.assertNotIn("DEBUG TRUTH", view)

    def test_view_fences_debug_truth(self):
        view = validate_packets.render_view(
            _golden("decision-dungeon-debug-truth.json"))
        self.assertIn("DEBUG TRUTH", view)
        self.assertIn("guardian-f23", view)
        # The fence banner stands between the perceived world and the
        # truth: nothing truthful renders above it.
        banner = view.index("DEBUG TRUTH")
        self.assertNotIn("guardian-f23", view[:banner])


if __name__ == "__main__":
    unittest.main()

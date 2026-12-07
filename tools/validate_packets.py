#!/usr/bin/env python3
"""Validate state packets against the packet schema, and render one
packet human-readably.

The packet contract (design/systems/state-packets.md, roadmap 8.1)
is a schema file plus mechanical checks, the data layer's discipline
reused: the schema lives at playtest/packets/packet.schema.json
(the playtester's non-shipping home), golden packet fixtures live
beside it, and this tool is the prove gate over both. The schema is
checked with the same deliberate JSON-Schema subset engine the data
layer uses (tools/validate_data.py, imported here — one engine, two
contracts); the rules a schema cannot state (which blocks a packet
kind must carry, per-phase requirements, map values) are stated
here, in the open, the way validate_data.py states its tree rules.

    python3 tools/validate_packets.py                 # golden self-check
    python3 tools/validate_packets.py FILE [FILE...]  # packets or NDJSON streams
    python3 tools/validate_packets.py --view FILE     # render the latest packet

Exit codes carry the contract's versioning discipline: 0 means
every packet is valid; 1 means problems; 2 means a version REFUSAL
— a packet whose envelope version is not the version this consumer
speaks. There are no packet migrations: a mismatch fails loud and
stops the run, it is never absorbed or upgraded. A packet carrying
debug_truth is valid but noted: evidence from a run with truth
exposed is marked as such.
"""

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA_PATH = ROOT / "playtest" / "packets" / "packet.schema.json"
GOLDEN_DIR = ROOT / "playtest" / "packets" / "fixtures" / "v1"


def _load_validate_data():
    spec = importlib.util.spec_from_file_location(
        "validate_data", ROOT / "tools" / "validate_data.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


validate_data = _load_validate_data()
SCHEMA = json.loads(SCHEMA_PATH.read_text(encoding="utf-8"))
SCHEMA_VERSION = SCHEMA["version"]


def check_packet(packet, where="packet"):
    """Check one packet. Returns (problems, refusal): plain-words
    problem strings, and either None or the one-line refusal a
    version mismatch produces. A refused packet is not checked
    further — the mismatch is the whole story, by design."""
    if not isinstance(packet, dict):
        return ([f"{where}: packet is not a JSON object"], None)
    ver = packet.get("ver")
    if (isinstance(ver, int) and not isinstance(ver, bool)
            and ver != SCHEMA_VERSION):
        return ([], f"{where}: packet version {ver} is not the version "
                      f"this consumer speaks ({SCHEMA_VERSION}); there are "
                      "no packet migrations — the run stops here")
    problems = []
    validate_data.validate(packet, SCHEMA, where, problems)
    problems.extend(_semantic_problems(packet, where))
    return (problems, None)


def _semantic_problems(packet, where):
    """The rules the schema subset cannot state: per-kind block
    requirements, per-phase requirements, and map value shapes."""
    problems = []
    kind = packet.get("kind")
    phase = packet.get("phase")
    if kind == "decision":
        for block in ("player", "world", "actions", "goals"):
            if block not in packet:
                problems.append(
                    f"{where}: decision packet is missing its '{block}' "
                    "block (a decision packet carries all five blocks)")
        world = packet.get("world")
        actions = packet.get("actions")
        if phase == "dungeon" and isinstance(world, dict) \
                and "floor" not in world:
            problems.append(
                f"{where}: dungeon-phase packet's world block names no "
                "floor (floor identity is the dungeon's first fact)")
        if phase == "hub" and isinstance(actions, dict) \
                and "hub" not in actions:
            problems.append(
                f"{where}: hub-phase packet's actions block carries no "
                "hub affordances (the hub pass is half the contract)")
        if phase == "menu" and isinstance(actions, dict) \
                and "menu" not in actions:
            problems.append(
                f"{where}: menu-phase packet's actions block carries no "
                "menu state (a consumer cannot pick a legal option)")
    elif kind == "event":
        goals = packet.get("goals")
        if not isinstance(goals, dict) or not goals.get("events"):
            problems.append(
                f"{where}: event packet carries no events (an event "
                "packet exists to report outcomes)")
    player = packet.get("player")
    if isinstance(player, dict):
        skills = player.get("skills")
        if isinstance(skills, dict):
            for name in sorted(skills):
                entry = skills[name]
                level = entry.get("level") if isinstance(entry, dict) \
                    else None
                xp = entry.get("xp") if isinstance(entry, dict) else None
                if not (isinstance(level, int)
                        and not isinstance(level, bool) and level >= 0
                        and isinstance(xp, (int, float))
                        and not isinstance(xp, bool) and xp >= 0):
                    problems.append(
                        f"{where}.player.skills.{name}: a skill entry is "
                        "{level: integer >= 0, xp: number >= 0}")
        resources = player.get("resources")
        if isinstance(resources, dict):
            for side in ("carried", "banked"):
                counts = resources.get(side)
                if isinstance(counts, dict):
                    for name in sorted(counts):
                        count = counts[name]
                        if not (isinstance(count, int)
                                and not isinstance(count, bool)
                                and count >= 0):
                            problems.append(
                                f"{where}.player.resources.{side}.{name}: "
                                "a resource count is an integer >= 0")
    return problems


def has_debug_truth(packet):
    return isinstance(packet, dict) and "debug_truth" in packet


def load_packets(path):
    """Read a packet file: one JSON document, or a newline-delimited
    stream of them (the contract's transport bias). Returns a list of
    (label, packet, error) — exactly one of packet / error is set."""
    text = Path(path).read_text(encoding="utf-8")
    try:
        document = json.loads(text)
    except json.JSONDecodeError:
        document = None
    if isinstance(document, dict):
        return [(str(path), document, None)]
    found = []
    for number, line in enumerate(text.splitlines(), start=1):
        if not line.strip():
            continue
        label = f"{path}:{number}"
        try:
            packet = json.loads(line)
        except json.JSONDecodeError as exc:
            found.append((label, None, f"unreadable JSON ({exc})"))
            continue
        if not isinstance(packet, dict):
            found.append((label, None, "line is not a JSON object"))
            continue
        found.append((label, packet, None))
    if not found:
        found.append((str(path), None, "no packet found in file"))
    return found


def validate_file(path):
    """Validate every packet in a file. Returns
    (problems, refusals, notes)."""
    problems, refusals, notes = [], [], []
    for label, packet, error in load_packets(path):
        if error is not None:
            problems.append(f"{label}: {error}")
            continue
        found, refusal = check_packet(packet, label)
        problems.extend(found)
        if refusal is not None:
            refusals.append(refusal)
        if has_debug_truth(packet):
            notes.append(
                f"{label}: packet carries debug_truth — evidence from "
                "this run is marked truth-exposed")
    return problems, refusals, notes


def golden_files():
    return sorted(GOLDEN_DIR.glob("*.json"))


# --- The latest-packet view -------------------------------------------
# One debug view renders a packet human-readably (the design doc's
# debugging surface: the stream is the log; there is no second
# inspector). debug_truth renders last, behind its fence banner.

def _vital(name, vital):
    return f"{name} {vital.get('now')}/{vital.get('max')}"


def _counts(counts):
    if not counts:
        return "—"
    return ", ".join(f"{name} ×{counts[name]}" for name in sorted(counts))


def render_view(packet):
    lines = []
    header = packet.get("header", {})
    lines.append(
        f"Packet: {packet.get('kind')} · phase {packet.get('phase')} · "
        f"sim-time {packet.get('sim_time')} · ver {packet.get('ver')}")
    lines.append(
        f"Run: {header.get('run_id')} · build {header.get('build')} · "
        f"seed {header.get('run_seed')} · fixture {header.get('fixture')}")
    player = packet.get("player")
    if isinstance(player, dict):
        pos = player.get("position", {})
        cell = pos.get("cell", {})
        vitals = player.get("vitals", {})
        lines.append(
            f"Player: floor {pos.get('floor')}, "
            f"cell ({cell.get('x')}, {cell.get('y')}) · "
            + " · ".join(_vital(name, vitals.get(name, {}))
                         for name in ("hp", "stamina", "adrenaline")))
        equipment = player.get("equipment", {})
        weapon = equipment.get("weapon", {})
        off_hand = equipment.get("off_hand")
        lines.append(
            f"  Weapon: {weapon.get('subject')}"
            f" (special: {equipment.get('special_equipped', '—')}) · "
            f"off-hand: {off_hand.get('subject') if off_hand else '—'}")
        bag = player.get("bag", {})
        key_items = ", ".join(
            f"{item.get('id')} ×{item.get('count')}"
            for item in bag.get("key_items", [])) or "—"
        lines.append(
            f"  Bag: {bag.get('count')}/{bag.get('capacity')} — {key_items}")
        gold = player.get("gold", {})
        resources = player.get("resources", {})
        lines.append(
            f"  Gold: {gold.get('carried')} carried / {gold.get('banked')} "
            f"banked · Resources carried: {_counts(resources.get('carried'))}"
            f" · banked: {_counts(resources.get('banked'))}")
        skills = player.get("skills", {})
        if skills:
            lines.append("  Skills: " + ", ".join(
                f"{name} {skills[name].get('level')} "
                f"({skills[name].get('xp')} xp)" for name in sorted(skills)))
        if player.get("status_effects"):
            lines.append("  Status: " + ", ".join(player["status_effects"]))
    world = packet.get("world")
    if isinstance(world, dict) and world:
        floor = world.get("floor")
        if floor:
            lines.append(
                f"World (perceived): floor {floor.get('number')} · "
                f"biome {floor.get('biome')}")
        else:
            lines.append("World (perceived):")
        map_block = world.get("map")
        if map_block:
            lines.append(
                f"  Map: {len(map_block.get('revealed_cells', []))} "
                f"revealed cells · "
                f"{len(map_block.get('known_rooms', []))} known rooms")
        if world.get("interactables"):
            lines.append("  Interactables: " + "; ".join(
                f"{item.get('kind')} {item.get('id')} @{item.get('distance')}"
                + (" (locked)" if item.get("locked") else "")
                + (" (bound)" if item.get("bound") else "")
                for item in world["interactables"]))
        if world.get("enemies"):
            lines.append("  Enemies: " + "; ".join(
                f"{enemy.get('type')} {enemy.get('id')} "
                f"hp {enemy.get('hp', {}).get('now')}/"
                f"{enemy.get('hp', {}).get('max')} @{enemy.get('distance')}"
                + (f" telegraphing {enemy['telegraph']}"
                   if enemy.get("telegraph") else "")
                + (" (named)" if enemy.get("named") else "")
                for enemy in world["enemies"]))
        boss = world.get("boss")
        if boss:
            known = ", ".join(f"{name}={'yes' if boss[name] else 'no'}"
                              for name in sorted(boss))
            lines.append(f"  Boss state (known): {known}")
    actions = packet.get("actions")
    if isinstance(actions, dict):
        lines.append(
            f"Actions: extraction possible: "
            f"{'yes' if actions.get('extraction_possible') else 'no'}")
        if actions.get("interacts"):
            lines.append("  Interacts: " + ", ".join(
                f"{item.get('action')} → {item.get('target')}"
                for item in actions["interacts"]))
        if actions.get("abilities"):
            lines.append("  Abilities: " + ", ".join(
                f"{item.get('id')} "
                f"{'ready' if item.get('available') else 'unavailable'}"
                for item in actions["abilities"]))
        hub = actions.get("hub")
        if hub:
            lines.append(
                f"  Hub: {len(hub.get('board_offers', []))} board offers · "
                "forge: " + ", ".join(
                    f"{item.get('id')} {item.get('price')}g"
                    f"{'' if item.get('affordable') else ' (unaffordable)'}"
                    for item in hub.get("forge", []))
                + " · shop: " + ", ".join(
                    f"{item.get('id')} {item.get('price')}g"
                    f"{'' if item.get('affordable') else ' (unaffordable)'}"
                    for item in hub.get("shop", [])))
        menu = actions.get("menu")
        if menu:
            lines.append(
                f"  Menu: {'open' if menu.get('open') else 'closed'}"
                f" page {menu.get('page', '—')} · options: "
                + ", ".join(menu.get("options", [])))
    goals = packet.get("goals")
    if isinstance(goals, dict):
        for quest in goals.get("active_quests", []):
            lines.append(
                f"Goals: quest {quest.get('id')} ({quest.get('kind')}) "
                f"{quest.get('have')}/{quest.get('need')} — "
                f"target {quest.get('target_subject')}")
        if goals.get("objectives"):
            lines.append("  Objectives: "
                         + "; ".join(goals["objectives"]))
        if goals.get("events"):
            lines.append("  Events since last packet: " + "; ".join(
                f"{event.get('name')} @{event.get('sim_time')}"
                for event in goals["events"]))
    if has_debug_truth(packet):
        lines.append("")
        lines.append("== DEBUG TRUTH — ground truth. The playtester must "
                     "never decide from this block. ==")
        lines.append(json.dumps(packet["debug_truth"], indent=2,
                                sort_keys=True))
    return "\n".join(lines)


def main(argv):
    args = list(argv)
    if "--view" in args:
        i = args.index("--view")
        path = Path(args[i + 1])
        packets = load_packets(path)
        label, packet, error = packets[-1]
        if error is not None:
            print(f"PACKET PROBLEM: {label}: {error}")
            return 1
        problems, refusal = check_packet(packet, label)
        print(render_view(packet))
        for problem in problems:
            print(f"PACKET PROBLEM: {problem}", file=sys.stderr)
        if refusal is not None:
            print(f"PACKET REFUSAL: {refusal}", file=sys.stderr)
            return 2
        return 1 if problems else 0
    files = [Path(arg) for arg in args if not arg.startswith("--")]
    if not files:
        files = golden_files()
        print(f"packet self-check: {len(files)} golden fixture(s) "
              f"under {GOLDEN_DIR.relative_to(ROOT)}")
    problems, refusals, notes = [], [], []
    for path in files:
        found, refused, noted = validate_file(path)
        problems.extend(found)
        refusals.extend(refused)
        notes.extend(noted)
    for note in notes:
        print(f"PACKET NOTE: {note}")
    for problem in problems:
        print(f"PACKET PROBLEM: {problem}")
    for refusal in refusals:
        print(f"PACKET REFUSAL: {refusal}")
    print(f"packet validation: {len(problems)} problem(s), "
          f"{len(refusals)} refusal(s)")
    if refusals:
        return 2
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

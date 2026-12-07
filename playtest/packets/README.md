# State packets — schema, fixtures, validator

This directory is part of the game's separated non-shipping area
(architecture §11): the packet contract's artifacts live here,
beside the playtester that will consume them. Nothing under
`playtest/` ships in the game build.

The contract itself is designed in `design/systems/state-packets.md`
(roadmap item 8.1). This directory is its mechanical half:

| Artifact | What it is |
|---|---|
| `packet.schema.json` | The packet schema, version **1**: one document per packet — an envelope (`kind`, `ver`) plus the five settled blocks (`header`, `player`, `world`, `actions`, `goals`) and the fenced `debug_truth` block. Written in the deliberate JSON-Schema subset the repo's tooling checks (the data layer's engine, `tools/validate_data.py`). |
| `fixtures/v1/` | Golden packet fixtures for schema version 1 — the save system's golden-fixture discipline, reused. A schema edit that breaks a golden fails the test suite loudly. |
| `fixtures/invalid/` | Fixtures that must **fail**: a version mismatch (refused, never migrated) and a decision packet missing a block. |
| `tools/validate_packets.py` | The validator and the latest-packet view (in `tools/`, not here — tools live with the other prove gates). |

## The golden roster (v1)

| Fixture | Kind | Phase | Fixture kind | Notes |
|---|---|---|---|---|
| `decision-dungeon.json` | decision | dungeon | progressed | Full five blocks: fog map, visible enemies, an active vanquish quest, events since the last packet. |
| `decision-hub.json` | decision | hub | campaign | The hub as a first-class state: board offers and forge/shop affordances in the actions block; the world block is present and empty (the hub has no floor). |
| `decision-menu.json` | decision | menu | fresh | Menu state and its legal options in the actions block; a one-hand + off-hand equipment pair. |
| `decision-dungeon-debug-truth.json` | decision | dungeon | progressed | Carries `debug_truth` — ground truth, fenced: no consumer may decide from it, and its presence marks the run's evidence as truth-exposed. |
| `event-dungeon.json` | event | dungeon | progressed | Outcome events only: kills, a guardian kill, quest progress and completion under the quests doc's canonical event names. |
| `event-hub.json` | event | hub | human | A human-driven run emits the same packets; this one reports a quest completion at the board. |

## The validator

```
python3 tools/validate_packets.py                 # golden self-check (the prove gate)
python3 tools/validate_packets.py FILE [FILE...]  # one packet, or an NDJSON stream, per file
python3 tools/validate_packets.py --view FILE     # render the file's latest packet readably
```

- The schema states what a present block must contain; the tool
  states what the schema subset cannot: which blocks a packet kind
  must carry (decision packets carry all five; event packets carry
  the event stream), per-phase requirements (a dungeon packet's
  world names its floor; a hub packet's actions carry the hub
  affordances; a menu packet's actions carry the menu state), and
  map values (skill entries, resource counts).
- **Exit codes:** 0 valid · 1 problems · 2 **refusal** — an
  envelope version this consumer does not speak. There are no
  packet migrations, and there must never be: a mismatch fails
  loud and stops the run.
- A packet carrying `debug_truth` validates but is **noted** —
  evidence gathered with truth exposed is marked as such.

## Versioning

The envelope `ver` is an integer, versioned independently of the
game version and of save versioning, bumped by decision in the
design doc. A new version gets a new golden directory
(`fixtures/v2/`) beside the old; the old version's fixtures stay
as the record of what that version spoke. Emitting packets from
the game is roadmap 8.2; the playtester is 8.3 — neither is here.

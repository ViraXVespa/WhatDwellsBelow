# Woodcutting

Status: not started.

Woodcutting is a **standalone gathering skill** with its own
progression — one of the four gathering skills in the landscape
the skills door doc states (`design/systems/skills.md`). It is a
dungeon gather system: the player takes it into the dungeon with
a tool and its paired kit (codemap row: CM-systems-woodcutting).

## Settled

Decided (Vira, 2026-12-07, design inbox):

- Woodcutting is one of the gathering activities, alongside
  Fishing (`design/systems/skills/fishing.md`), Mining
  (`design/systems/skills/mining.md`), and Foraging.
- Woodcutting's equipment — the tool and its paired Lumber
  Toolsack — and the rule that the tool+kit loadout is locked
  before a run are an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. This doc does not own
  them.

## Settled: the write-up's working basis

Decided (Vira, 2026-12-07, skills talk-through — the carry
package accepted as the write-ups' working basis; the demo
implementation below is the reference it builds on):

- **At least one wood family of nodes per biome**, with the wood
  type as part of the biome's material identity. Node families
  are DepthDriver biome subjects; node counts and grades are
  per-biome data.
- **Yields are a primary resource per hit plus a rare
  secondary.** The primary is wood; what the rare secondary is
  for wood nodes is open (see below).
- **Material grade tiers are keyed to descent depth**, so deeper
  woodcutting yields categorically better stock, not just more
  of the same.
- **The gathering skills share one XP curve and rate profile**
  (skills door doc), differing in node mechanics and yields:
  Woodcutting's feel against Mining's — more, faster hits at
  lower per-hit reliability — is the demo's split, carried as
  the reference.

## Subject split

Under the subject-attachment rule (`design/architecture.md` §3):

| Woodcutting's things | Home |
|---|---|
| Node families (one per biome at minimum) | DepthDriver subjects (biome content) |
| The yielded materials — wood types and secondary drops as items | DepthDriver subjects (item content) |
| A node family's own numbers — its hit count and yield table | With that family's subject record |
| The framework numbers — the shared gathering XP profile, base-chance and scaling rules | Gamewide data in this repo |

## Questions this doc must answer

- What does Woodcutting look like moment to moment at full-game
  depth (nodes, timing, risk while gathering in a live dungeon),
  beyond the demo reference below?
- What is the rare secondary on wood nodes? **Open note:**
  plant-side secondaries may belong to Foraging rather than
  Woodcutting — the sorting between the two skills is not
  settled and is not settled here.
- What are the full yield lists per wood family and grade tier?

## Demo reference

The demo shipped woodcutting as a full skill — one of its eleven
mandatory skills — with a complete hit-based node system. Wood
nodes were worked while the player stood stationary: 8 hits per
node (range 6–10) at 1.2 s between hits, each hit rolling a reward
immediately at a ~32% base chance — deliberately about half
mining's reliability, with more, faster hits. Reward chance and
quality scaled with Woodcutting level, hatchet quality, and node
type; no progress bar was shown, and the node was destroyed when
its hits ran out. Woodcutting yielded wood, which fed forge costs
directly (weapons and tools cost gold + ore + wood), and hatchets
were themselves forgeable. (Demo design docs: interactables-gather,
tunables-combat, skills-gain, inventory-forge.)

This doc's write-up starts from that implementation as reference.
The moment-to-moment specifics beyond the working basis above
stay open for the skills talk-through.

# Mining

Status: not started.

Mining is a **standalone gathering skill** with its own
progression — one of the four gathering skills in the landscape
the skills door doc states (`design/systems/skills.md`). It is a
dungeon gather system: the player takes it into the dungeon with
a tool and its paired kit (codemap row: CM-systems-mining).

## Settled

Decided (Vira, 2026-12-07, design inbox):

- Mining is one of the gathering activities, alongside Fishing
  (`design/systems/skills/fishing.md`), Woodcutting
  (`design/systems/skills/woodcutting.md`), and Foraging.
- Mining's equipment — the tool and its paired Prospector Kit —
  and the rule that the tool+kit loadout is locked before a run
  are an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. This doc does not own
  them.

## Settled: the write-up's working basis

Decided (Vira, 2026-12-07, skills talk-through — the carry
package accepted as the write-ups' working basis; the demo
implementation below is the reference it builds on):

- **At least one mining family of nodes per biome**, with the
  ore grade as part of the biome's material identity. Node
  families are DepthDriver biome subjects; node counts and
  grades are per-biome data.
- **Yields are a primary resource per hit plus a rare
  secondary.** The primary is ore; the rare secondary (a
  gem/root-style drop) is where node-type quality scaling
  becomes visible.
- **Material grade tiers are keyed to descent depth**, so a
  deep miner gathers categorically better stock, not just more
  of the same — the world-side progression ore's item-level role
  played for the demo's forge.
- **The gathering skills share one XP curve and rate profile**
  (skills door doc), differing in node mechanics and yields:
  Mining's feel against Woodcutting's — fewer, slower hits at
  higher per-hit reliability — is the demo's split, carried as
  the reference.

## Subject split

Under the subject-attachment rule (`design/architecture.md` §3):

| Mining's things | Home |
|---|---|
| Node families (one per biome at minimum) | DepthDriver subjects (biome content) |
| The yielded materials — ore grades and secondary drops as items | DepthDriver subjects (item content) |
| A node family's own numbers — its hit count and yield table | With that family's subject record |
| The framework numbers — the shared gathering XP profile, base-chance and scaling rules | Gamewide data in this repo |

## Questions this doc must answer

- What does Mining look like moment to moment at full-game
  depth (nodes, timing, risk while gathering in a live dungeon),
  beyond the demo reference below?
- What are the full yield lists per mining family and grade
  tier, including the rare secondaries?
- How do node placement counts per floor sit with the
  dungeon-generation doc's placement roster (mining nodes are
  placed by generation; this doc owns what a node is, not where
  generation puts it)?

## Demo reference

The demo shipped mining as a full skill — one of its eleven
mandatory skills — with a complete hit-based node system. Mining
nodes were worked while the player stood stationary: 4 hits per
node (range 3–5) at 2.4 s between hits, each hit rolling a reward
immediately at a 65% base chance. Reward chance and quality scaled
with Mining level, pickaxe quality, and node type; no progress bar
was shown, and the node was destroyed when its hits ran out.
Mining yielded ore, which fed forge costs directly (armor cost
gold + ore; weapons and tools gold + ore + wood), and pickaxes
were themselves forgeable. (Demo design docs:
interactables-gather, tunables-combat, skills-gain,
inventory-forge.)

This doc's write-up starts from that implementation as reference.
The moment-to-moment specifics beyond the working basis above
stay open for the skills talk-through.

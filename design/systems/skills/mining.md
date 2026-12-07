# Mining

Status: not started.

Mining is a gathering skill — one of the gathering activities the
player takes into the dungeon with a tool and its paired kit. The
skill landscape as a whole is introduced in the skills door
(`design/systems/skills.md`).

## Settled

Decided (Vira, 2026-12-07, design inbox):

- Mining is one of the gathering activities, alongside Fishing
  (`design/systems/skills/fishing.md`) and Woodcutting
  (`design/systems/skills/woodcutting.md`).
- Mining's equipment — the tool and its paired Prospector Kit —
  and the rule that the tool+kit loadout is locked before a run are
  an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. This doc does not own
  them.

## Questions this doc must answer

- What does Mining look like moment to moment (nodes, timing, risk
  while gathering in a live dungeon), and what does it yield for
  crafting and the wider game?
- How does Mining progress as a skill, and alongside the other
  gathering skills?
- Which of Mining's yields are DepthDriver subjects, and which are
  gamewide data (subject-attachment rule, `design/architecture.md`
  §3)?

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
The mechanics are not settled for the full game — the questions
above stay open for the skills talk-through.

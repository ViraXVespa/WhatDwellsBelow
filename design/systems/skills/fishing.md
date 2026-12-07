# Fishing

Status: not started.

Fishing is a gathering skill — one of the gathering activities the
player takes into the dungeon with a tool and its paired kit. The
skill landscape as a whole is introduced in the skills door
(`design/systems/skills.md`).

## Settled: Fishing is a system, and it feeds Cooking

Decided (Vira, 2026-12-07, design inbox):

- **Fishing is a game system** in its own right.
- **Fishing feeds Cooking:** what Fishing catches becomes meal
  ingredients for the Cooking discipline of Crafting. The catch →
  ingredient → meal chain is a designed link between the two
  systems, not a coincidence of item lists. Cooking's side of the
  link is designed in `design/systems/skills/cooking.md`.
- Fishing needs **water in dungeons** for its nodes. Placing that
  water is not a feature of this system: it is a requirement folded
  into the dungeon-generation retune at DepthDriver integration
  time, recorded in `design/systems/dungeon-generation.md`.
- Fishing's equipment — the tool and its paired Tackle Box — and
  the rule that the tool+kit loadout is locked before a run are an
  inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. This doc does not own
  them.

## Questions this doc must answer

- What does Fishing look like moment to moment (nodes, timing, risk
  while fishing in a live dungeon), and what does it yield besides
  Cooking ingredients?
- How does Fishing progress as a skill, and alongside the other
  gathering skills?
- Which of Fishing's catches are DepthDriver subjects, and which are
  gamewide data (subject-attachment rule, `design/architecture.md`
  §3)? Catch items themselves are content, covered in
  `design/content/items-and-equipment.md`.

## Demo reference

The demo had no fishing system; this is new design work for the
full game.

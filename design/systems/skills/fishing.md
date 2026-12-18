# Fishing

Status: not started.

Fishing is a **standalone gathering skill** — one of the four
gathering skills the player takes into the dungeon with a tool
and its paired kit. It has its own progression, like every other
skill. The skill landscape as a whole is introduced in the
skills door (`design/systems/skills.md`) (codemap row:
CM-systems-skills-fishing).

## Settled: Fishing is a system, and it feeds Cooking

Decided (Vira, 2026-12-07, design inbox):

- **Fishing is a game system** in its own right.
- **Fishing feeds Cooking:** what Fishing catches becomes meal
  ingredients for Cooking. The catch → ingredient → meal chain is
  a designed link between the two systems, not a coincidence of
  item lists. Cooking's side of the link is designed in
  `design/systems/skills/cooking.md`.

## Settled: the catch roll is quality-weighted, on a slow profile

Decided (Vira, 2026-12-07, design inbox and skills talk-through,
with the audit's recommendation adopted as the working basis):

- **The interesting roll is what you catch, not whether you
  catch.** Fishing resolves through a **quality-weighted catch
  table**: a cast produces something, and the table's weighting
  decides what — and the catch table *is* the Cooking ingredient
  list, so a better catch is a better ingredient, not just a
  bigger number.
- Fishing's profile is **slow, like Mining's** — patient casts
  rather than rapid hits. The gathering skills share one XP
  curve/rate profile and differ in node mechanics and yields
  (the gathering-parity basis the skills write-ups carry).

## Settled: water in dungeons comes through the generation retune

Decided (Vira, 2026-12-07, design inbox):

- Fishing needs **water in dungeons** for its nodes. Placing that
  water is not a feature of this system: it is a requirement
  folded into the dungeon-generation retune at DepthDriver
  integration time, recorded in
  `design/systems/dungeon-generation.md` (codemap row:
  CM-systems-dungeon-generation). This doc states the
  need; the retune owns the placement.
- Fishing's equipment — the tool and its paired Tackle Box — and
  the rule that the tool+kit loadout is locked before a run are
  an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. This doc does not own
  them. (Crafting crafts the Tackle Box, per
  `design/systems/skills/crafting.md`.)

## Questions this doc must answer

- What does Fishing look like moment to moment (nodes, timing,
  risk while fishing in a live dungeon), and what does it yield
  besides Cooking ingredients?
- How does the catch table's weighting move with Fishing level,
  tool quality, and depth — the quality side of the shared
  gathering profile?
- Which of Fishing's catches are DepthDriver subjects, and which
  are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? Catch items themselves are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no fishing system; this is new design work for the
full game.

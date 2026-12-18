# Foraging

Status: not started.

Foraging is a **standalone gathering skill** — a dungeon gather
system, practised in the dungeon alongside the other gathering
skills, with its own progression. The skill landscape as a whole
is introduced in the skills door (`design/systems/skills.md`)
(codemap row: CM-systems-skills-foraging).

## Settled: Foraging is the fourth gathering skill

Decided (Vira, 2026-12-07, skills talk-through):

- **Foraging is a gathering skill in its own right**, added so
  the gathering set stands equal at four: Fishing, Woodcutting,
  Mining, Foraging.
- It is a **dungeon gather system** — its gathering happens in
  the dungeon, like the other gathering skills', not at the hub.

## Questions this doc must answer

- What does Foraging gather? The plant-side nodes and yields are
  the obvious territory, but the list is unmade.
- **How do plant-side yields sort between Foraging and
  Woodcutting?** The skills write-ups carried a working basis
  that Woodcutting nodes yield a primary resource plus a rare
  plant-side secondary; whether those secondaries stay
  Woodcutting's or move to Foraging now that Foraging exists is
  **open** — this doc and
  `design/systems/skills/woodcutting.md` settle it together, and
  neither settles it alone. (The demo's banked resource root,
  which had no gathering source, is part of this sorting.)
- Does Foraging have a tool+kit pairing like the other gathering
  skills — and if so, what are they? (Kits are Crafting's work,
  per `design/systems/skills/crafting.md`; the pairings and the
  pre-run loadout lock are an inventory consideration in
  `design/systems/inventory-and-gear.md`.)
- What does Foraging look like moment to moment, and how does its
  profile sit inside the shared gathering XP curve/rate profile?
- Which of Foraging's nodes and yields are DepthDriver subjects,
  and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)?

## Demo reference

The demo had no foraging system; this is new design work for
the full game.

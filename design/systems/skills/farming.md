# Farming

Status: not started.

Farming is a **standalone production skill** — the landscape's
one production skill, with its own progression, like every other
skill. Unlike the gathering skills it is not practised in the
dungeon: it works at the hub. The skill landscape as a whole is
introduced in the skills door (`design/systems/skills.md`).

## Settled: Farming grows resources for Cooking and Crafting, on a clock, at Vylenheim

Decided (Vira, 2026-12-07, skills talk-through):

- **Farming makes resources for Cooking and Crafting** — its
  produce is an ingredient and material source for those two
  making skills. (Cooking's side of the link is designed in
  `design/systems/skills/cooking.md`.)
- **Farming runs on a time-based system**: things are planted
  and grow over time, rather than being gathered on the spot.
- **Farming has a dedicated, skill-focused area in the hub.**
  The hub is named **Vylenheim**; the area is Farming's home in
  it. The hub itself is designed in `design/world/hub.md` — this
  doc owns the skill, that doc owns the place, and the area's
  shape has to satisfy both.

## Questions this doc must answer

- **What is the time model?** This is the doc's headline open
  question. The candidates: **real time** (crops grow while the
  player is away), **in-game days** (growth keyed to a day cycle
  the game defines), or **per-run ticks** (growth advances as
  runs are played). Each gives Farming a different rhythm and a
  different relationship to sessions and saves; none is picked
  here.
- What does Farming grow — which Cooking ingredients and which
  Crafting materials, and what can it *not* grow (what stays
  dungeon-sourced)?
- How does Farming progress as a skill — what does a higher
  Farming level unlock or improve?
- How does the dedicated area grow or specialize as the skill
  and the hub grow?
- Which of Farming's crops and produce are DepthDriver subjects,
  and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? Produce items themselves are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no farming system — its hub was a static camp with
no production in it. This is new design work for the full game.

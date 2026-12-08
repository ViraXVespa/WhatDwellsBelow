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

## Settled: the time model is per-run ticks

Decided (Vira, 2026-12-07, hub chat):

- **Crops advance as the player delves.** Farming's clock is
  the **per-run tick**: one tick lands each time a run ends
  and resolves — extraction, death, or Dispel all close a
  run, so all three tick the crops. Growth is denominated in
  ticks (a crop needs so many ticks to mature), never in
  timestamps.
- **Growth is tied to play.** Nothing grows while the player
  is away from the game, and nothing grows while idling in
  the hub — the only way to move crops forward is to delve.
  A crop's state in a save is a tick count, so saves never
  carry wall-clock growth.
- **Real time — considered and not adopted.** Crops growing
  while the player is away would reward absence and put
  growth on the wall clock rather than on play.
- **In-game days — considered and not adopted.** A day cycle
  is a second clock the game would have to define and the
  player would have to wait out; the descent already gives
  the game its rhythm, and Farming rides on it instead.
- **Finer denominations are tuning, not design.** Whether a
  run should ever count for more than one tick, or a crop's
  tick cost should vary by kind, is balancing to settle
  against real numbers later — the settled unit is one tick
  per completed run.

## Questions this doc must answer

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

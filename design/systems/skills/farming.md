# Farming

Status: not started.

Farming is a **standalone production skill** — the landscape's
one production skill, with its own progression, like every other
skill. Unlike the gathering skills it is not practised in the
dungeon: it works at the hub. The skill landscape as a whole is
introduced in the skills door (`design/systems/skills.md`)
(codemap row: CM-systems-skills-farming).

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

## Settled: the time model is live gameplay time

Decided (Vira, 2026-12-07, hub chat — correcting an earlier
settlement the same day; see the not-adopted list below):

- **Crops advance with actual time spent in live play.**
  Farming's clock is **played time**: growth accrues while
  the character is in play, in the hub and in the dungeon
  alike. Growth is measured in played time (a crop needs
  so much time in play to mature), never in run counts or
  timestamps.
- **Growth requires live play.** Nothing grows while the
  game is closed — closing the game stops the clock, and a
  save carries accrued growth, never a wall-clock debt to
  catch up on.
- **Per-run ticks — considered and not adopted.** This was
  the first settlement (Vira, 2026-12-07) and was superseded
  minutes later: tying growth to run endings can be
  exploited by loading in and out of the dungeon — cycling
  quick runs ticks crops forward without really playing.
  Live gameplay time has no such shortcut: the only way to
  move crops forward is to actually play.
- **Real time — considered and not adopted.** Crops growing
  while the player is away would reward absence and put
  growth on the wall clock rather than on play.
- **In-game days — considered and not adopted.** A day cycle
  is a second clock the game would have to define and the
  player would have to wait out.
- **Open detail (tuning/implementation, not design):**
  whether paused or idle time within a live session accrues
  growth. The settled law is only that growth requires live
  play and stops when the game closes; the finer accrual
  rules are settled against real numbers later.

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

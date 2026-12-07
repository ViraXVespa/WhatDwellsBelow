# Progression

Status: not started.

In-run and per-run progression: XP, permanent gains after a run, and the
domain-split progression stores. Settled stance: the demo's store
**pattern carries over as-is**; the full game's content is written into
it. (Cross-run growth is designed separately in
`design/systems/meta-progression.md`.)

## Settled: Crafting progresses as one skill

Decided (Vira, 2026-12-07, design inbox):

- **Crafting has one progression.** Smithing, Cooking, and Kit-making
  are disciplines specializing underneath that single track — they do
  not each get a progression store or a parallel XP track of their
  own. Whatever store owns Crafting owns the umbrella; how discipline
  depth is recorded inside it is a question below, not a second store
  by default. The disciplines are designed in
  `design/systems/crafting-and-gathering.md`.

## Questions this doc must answer

- What are the progression domains at full scope, and what does each
  store own?
- How is discipline specialization recorded inside Crafting's one
  progression, so a dedicated cook and a dedicated smith read as
  different builds on the same track?
- How do the XP curve and the recap flow change beyond the demo loop?
- How do progression gains interact with meta progression without the
  two systems blurring?

## Demo reference

The demo's progression design docs and the domain-split progress stores
— the pattern source.

# Character creation and customization

Status: not started.

The character customization/creation flow. Settled stance (Vira): this
flow exists in the full game and **doubles as the testbed for
DepthDriver's paperdoll/customization system** — it is where that
system's in-game implementation is exercised and verified.

## Settled: the starting weapon is picked in this flow

Decided (Vira, 2026-12-07, combat talk-through): the player picks
their **starting weapon configuration** as part of this creation/
customization flow — three two-handed options (great axe,
greatstaff, longbow) and three one-hand combos (sword and shield,
wand and tome, shortbow and quiver). The configurations themselves
are settled in `design/systems/combat.md`; this doc owns how the
pick is presented and made as part of creating a character.

## Questions this doc must answer

- What can the player customize (beyond the settled starting-weapon
  pick), and how does creation flow into a run?
- What paperdoll/customization support must DepthDriver provide, and
  what does this flow need to exercise to prove that support works
  in-game (layering, variants, per-subject tunables)?
- How are customization choices represented as DepthDriver subjects,
  and how do they persist in the save (`design/systems/save.md`)?
- What feedback loop sends gaps found here back to DepthDriver?

## Demo reference

The demo's DepthDriver character and customization type definitions —
declared, never exercised by a real flow.

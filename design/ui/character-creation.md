# Character creation and customization

Status: not started.

The character customization/creation flow. Settled stance (Vira): this
flow exists in the full game and **doubles as the testbed for
DepthDriver's paperdoll/customization system** — it is where that
system's in-game implementation is exercised and verified.

## Questions this doc must answer

- What can the player customize, and how does creation flow into a run?
- What paperdoll/customization support must DepthDriver provide, and
  what does this flow need to exercise to prove that support works
  in-game (layering, variants, per-subject tunables)?
- How are customization choices represented as DepthDriver subjects,
  and how do they persist in the save (`design/systems/save.md`)?
- What feedback loop sends gaps found here back to DepthDriver?

## Demo reference

The demo's DepthDriver character and customization type definitions —
declared, never exercised by a real flow.

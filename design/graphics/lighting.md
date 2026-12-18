# Lighting and rendering

Status: not started.

How the full game is lit (codemap row: CM-graphics). Nothing about
the approach is settled yet:
Vira has decided the lighting is **evaluated, not carried over** — the
demo's system is recorded below as the baseline reference, and one
evaluation at DepthDriver-integration time decides what the full game
builds. This doc records that decision, the baseline, and the
evaluation's terms.

## Decided: the lighting approach is an evaluation, not a carry-over

Decided (Vira, 2026-12-07, lighting talk-through):

- **The demo's light-RT architecture is not a settled carry.** The
  earlier stance in this doc — carry the stack over with rework — is
  superseded. Real dynamic lighting is to be genuinely considered for
  the full game: the demo's system was built under web constraints
  (a browser Pages demo on the Compatibility renderer), and the full
  game's targets are different — **Xbox primary, PC via itch**.
- **The demo's contrast law is not settled either.** Vira ruled it
  part of the same evaluation, not a premise of it: whether the warm
  hub / cold dark dungeon contrast — and the per-biome mood range —
  survives, changes, or improves is something the evaluation reports,
  not something it assumes.
- **Consequently the demo's source roster and actor shadows are also
  undecided.** The torch/crystal/campfire-only roster, the
  no-player-lantern rule, and the squash-mark actor shadows stand or
  fall with the evaluation; none of them is a premise going in.
- **Nothing about lighting is settled until the evaluation reports
  and Vira decides.** The evaluation gates the lighting build. It
  does not gate first-build prep or the other systems, which proceed
  without waiting for it.

## Baseline reference: the demo's lighting system

What follows is the demo's system as its own design docs record it —
the baseline every candidate is measured against, not a design for
the full game.

Hub and dungeon share **one presentation kit** built around a **light
render target (RT)**: a small texture that light sources are drawn
into, which the world then samples.

- **The light RT.** Sources are stamped into the RT as discs at four
  texels per tile. Ground, walls, and actors all sample the same RT,
  so one stamp lights everything consistently. The stamp is
  **occupancy-aware**: floor, doors, openings, and stairs pass light;
  a wall band blocks it, so a disc does not wash through a wall;
  uncarved void and pits do not block but stay black and receive no
  light. An open doorway still passes light.
- **The rest of the kit.** One environment kit owns the palettes, fog
  colour and density, the void, and a filmic tonemap; one ground
  shader and one wall treatment sample the RT in world coordinates;
  one actor policy (below) covers every character. **Engine shadow
  maps are off** — the kit's directional light casts none, and no
  engine omni-light shadows are used anywhere.
- **Sources.** Version 1 has exactly three source types: **wall
  torches, floor crystals, and campfires**, capped at 96 live sources
  in the streaming ring around the player. There is **no player
  lantern and no shop, gate, or stair light**. Torch placement is
  disciplined: at most one per room unless a crystal or campfire
  already lights it; in halls only at doorways, junctions, and dead
  ends; sparse enough that unused stone stays dark. The flame is
  generated code VFX on an upright billboard that flickers — never a
  flame sheet. Crystals and campfires keep live meshes; the RT only
  stamps their light.
- **Hub versus dungeon.** The hub's RT is baked offline: a wide warm
  sun fill plus a small bump for the floor crystal. The dungeon's RT
  is stamped live and has **no sun**: walkable floor starts at a dim
  cold fill, high enough to read the floor, and torches, crystals,
  and campfires boost it. Pits and void stay black in both.
- **Actors.** A sprite shader samples the RT once at the actor's feet
  and multiplies the sprite by it — that multiply is the actor's
  light. Shadows are **squash marks**: a near-black, low-alpha
  silhouette of the sprite projected onto the floor, pinned at the
  two sole pixels baked for each frame, its head edge shearing away
  from the driving light. In the hub the sun drives one uniform mark
  per actor; in the dungeon up to three nearest sources each drive a
  mark, nearest strongest, alpha split across them so they do not
  stack into a smear. The player's marks follow the current animation
  frame; enemies use their still.
- **The demo's contrast law.** The demo's art rules make the contrast
  product law: lighting, fog colour/density, and the void plane must
  create a clear visual contrast between the warmer hub and the
  colder, darker dungeon floors, and the dungeon's lighting grows
  darker with depth. Recorded here as part of the baseline — under
  Vira's decision above, it is one of the things the evaluation
  examines, not a rule the full game has adopted.

## The evaluation

One evaluation, run **at DepthDriver-integration time**, when real
biome scenes exist to light. Candidates:

- **The demo RT system** — the baseline above, ported.
- **Real dynamic lighting** — the engine's own lights and shadows,
  which the demo's constraints ruled out and the full game's targets
  do not.
- **Hybrids** — for example the RT providing the base fill with
  dynamic lights for hero sources, or other mixes the evaluation
  finds worth testing.

Judged on:

1. **The look** — including whether the warm/cold hub–dungeon
   contrast and the per-biome mood range survive or improve, and how
   actor readability and shadows read at full-game scale.
2. **Performance on target hardware** — Xbox-class first, with
   streamed floors and the source counts the dungeon design implies
   (the demo's cap of 96 live sources is the baseline figure, not a
   full-game promise).
3. **Fit with DepthDriver biome data** — the dungeon-generation
   design puts per-biome generation feel in DepthDriver as
   subject-attached data; the lighting approach must let a biome's
   mood — palette, fill, fog — live the same way, so biomes can feel
   different through DepthDriver rather than through per-biome code.
4. **Production cost** — the candidate's cost measured against
   porting the proven RT system, including what it does to tileset
   and art production through the DepthDriver pipeline.

The evaluation reports to Vira; her decision settles this doc's open
questions. Until then, no lighting system is designed or built beyond
what the evaluation itself needs.

## Questions this doc must answer

These stay open until the evaluation reports; they are the
evaluation's to answer, not to be filled in by assumption:

- Which candidate does the full game build, and what — if anything —
  ports from the demo stack into it?
- Does the contrast law carry, and in what form? What is the
  per-biome mood range, and where does each biome's lighting feel
  live as DepthDriver data?
- What is the source roster — which source types exist, is there a
  player-carried light, and what placement discipline and live-source
  budget replace or keep the demo's?
- How do actors take light and cast their floor marks under the
  chosen approach?
- What is the performance bar on Xbox-class hardware with full-game
  content volume (more biomes, more actors, bigger floors), and does
  the chosen approach meet it on real streamed floors?
- How does lighting consume DepthDriver-produced art and tilesets?
- If the chosen approach misses the bar at scale, what is the
  fallback? (Porting the baseline RT system is the standing fallback
  candidate; the evaluation confirms or replaces it.)

## Demo reference

The demo's graphics design docs — the door doc and its env, ground,
volume, buffer, and actor siblings — and the art rules' contrast law:
proven at demo scale under web constraints, recorded above as the
baseline. The demo's lighting stack itself is the porting source if
the evaluation lands there.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling: the demo's asset- and style-side graphics substance is carried by DepthDriver; the in-game rendering end is parked for a dedicated workshop, sequenced after the assets land and DepthDriver usage is more fleshed out.

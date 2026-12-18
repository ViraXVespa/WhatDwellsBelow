# Dungeon generation

Status: not started.

Procedural floor generation and streaming at full-game breadth
(codemap row: CM-systems-dungeon-generation).
Settled stance: **port with rework** — a working generator with
streaming is worth porting; the rework is the finite descent below,
biome breadth, and DepthDriver tilesets instead of one-complex
scope.

Dungeon spaces are **code-built** (generated content), per the
hybrid stance in `design/architecture.md` §12 — decided, not open
(codemap row: CM-systems-dungeon-entry).

## Settled: a finite biome descent; the cycle is the endgame mode

Decided (Vira, 2026-12-07, dungeon-generation talk-through):

- The full game's structure is a **finite biome descent**: **100
  floors, grouped into 20 biomes of 5 floors each**. The descent
  has a bottom, and floor 100 is the end of it.
- The demo's endless 5-floor cycle — guardians on floors 1–4, the
  Gate Master on floor 5, then the sequence repeating with
  escalated difficulty, death the only cap — is **not** the full
  game's spine. It survives as an **endgame mode**, keeping the
  demo's pattern as it is.
- The generator serves both modes: the same carve, placement, and
  streaming design below generates the descent's floors and the
  endgame cycle's floors. The modes differ in structure — what
  the floors are *for* — not in how a floor is made.
- Which biomes exist is **not** settled here: the biome list is
  Vira's open question in `design/world/biomes-and-regions.md`.
  This doc settles the descent's shape (how many floors, how they
  group, what caps them); that doc owns the biomes themselves and
  how regions connect to the hub.

## Settled: the carve discipline carries over as pillars

Decided (Vira, 2026-12-07, dungeon-generation talk-through): the
demo's carve discipline is **pillars of the port** — the new
generator is built to these rules from the start:

- **The 1 m grid maze is carved first and is the occupancy
  truth.** Rooms, connection endpoints, doors, stairs, placement,
  fog, the minimap, and the streaming chunk index all read the
  same grid. There is no second, finer dungeon kept alongside it.
- **Rooms stay rectangles**, unpadded and axis-aligned; **halls
  are segments plus width**, carved as winding spans on the grid,
  not stamped bands.
- **Connections are a spanning tree plus extra loops.** A loop
  that fails **hug clearance** — the minimum unused stone that
  must separate it from a hall it approaches — is rejected, not
  welded across the gap.
- **Clean one-tile teeth and accidental stair-steps**; intentional
  maze jogs are kept. Wear is a shader concern, not a carve
  concern.
- **Unused stone stays uncarved.** There is no floor-wide rim and
  no merged whole-floor hull; the silhouette is what the carve
  actually cut.
- **Publish is one-way.** Generation publishes the carved floor —
  its occupancy and hall runs — and streaming instances that
  recipe. Streaming does not invent geometry, lips, or silhouettes
  of its own.

Three adjustment directions are part of the same decision — the
pillars are the discipline, not the whole design:

- **DepthDriver compatibility.** Generated floors consume
  DepthDriver-provided biome and tileset content. DepthDriver's
  export is the only content source (settled in
  `design/content/content-pipeline.md`, which owns the contract
  and the single reader); the generator works with what the
  export provides instead of the demo's one-complex assets.
- **Artistic interest.** The demo's carve is functionally
  disciplined and visually plain. The full game's floors must be
  **more artistically interesting** than that plain rectangular
  result — the pillars constrain how floors are built, not how
  interesting they are allowed to look. The concrete techniques
  are retune work (see Deferred, below), not decided here.
- **Tweakability per biome.** In the demo, generation values —
  grid size, room counts and sizes, loop counts, placement
  weights — were tunable wholesale. In the full game, the share
  of those parameters that varies by biome **lives as DepthDriver
  biome data**, under the subject-attachment rule
  (`design/architecture.md` §3): a biome's generation parameters
  sit with the biome's record in DepthDriver, so biomes get
  genuinely different feels from the same disciplined core. The
  carve discipline itself is not data — it is the generator's
  rules, identical for every biome; the *feel* differences come
  from the parameters.

## Settled: boss placement — guardians, Gate Masters, and additions

Decided (Vira, 2026-12-07, dungeon-generation talk-through). This
doc settles **placement only** — which floors carry which bosses:

- **Guardians on every floor**, as in the demo.
- **Gate Masters at biome ends**: each biome's final floor is
  capped by a Gate Master — the demo's floor-5 role, repeated as
  a per-biome capstone across the descent.
- **Additional new boss types every 25 floors** — floors 25, 50,
  and 75 carry a further boss type **on top of** the guardian /
  Gate Master pattern, not in place of any of it.
- **A big bad boss at floor 100**, as a further addition on top
  of the same pattern, at the bottom of the descent.
- As in the demo, the boss room sits **far from spawn** — the
  placement practice that gives a floor's boss its distance
  carries with the pattern.
- The **endgame cycle** keeps the demo's original arrangement
  unchanged: guardians on floors 1–4, the Gate Master on floor 5,
  repeating.

What those bosses *are* — the new boss types' and the big bad's
identities, behaviour, and fights — is enemy design, in
`design/systems/enemy-ai.md`, with their content as DepthDriver
subjects in `design/content/enemies-and-npcs.md`. How an
additional boss shares a floor with that floor's capstone is
encounter design on that side, not settled here. **Enemy-side
scaling** — the math behind guardians and bosses beyond the
demo's 5 floors — is deferred to implementation under the combat
talk-through ruling (see Deferred, below).

## Settled: run structure — boss doors, locked stairs, the boss chest

Carried from the demo with the boss placement above (Vira,
2026-12-07 — the demo's gate and stairs rules, pulled for review
and carried as run-structure rules):

- **Bosses wait behind boss doors.** Each guardian and Gate
  Master spawns behind a special boss door — one the player can
  see and prepare in front of. The door shows "PREPARE" and
  opens on interact; opening it unlocks nothing by itself.
- **Stairs stay locked until the boss falls.** A floor's stairs
  remain locked until its guardian / Gate Master is defeated —
  door open or not, the kill is what frees them.
- **Stairs only go deeper.** They permit travel deeper only,
  and they are the only way to push deepest-progress to a floor
  the player has not yet reached.
- **The boss drops a chest.** On death, the boss drops a chest
  containing guaranteed equipment plus one Artifact.

## Settled: the placement roster carries, varied per biome

Decided (Vira, 2026-12-07, dungeon-generation talk-through): the
demo's whole placement roster carries over:

- **Transport crystals**, including the demo's convenience rule:
  a dead-end terminus earns a convenience crystal only when the
  spur walk back to the nearest multi-exit room is long enough,
  and it clears separation from spawn and from every
  already-placed crystal. Short hall stubs stay dark.
- **Extraction Gates**, under the demo's placement limits,
  carried as rules: **a fixed number of gates per floor**, and
  gate rooms **spread across the floor** — spacing starts wide
  and relaxes step by step until enough candidate rooms are
  marked; if the floor has fewer legal rooms than the gate
  count, every legal room is marked. The count itself is one of
  the per-biome-varied values below. **Stairs** are placed on
  every floor too; the rule that locks them is settled with the
  boss doors in the run-structure section above.
- **Mining nodes and wood nodes** — the gathering nodes the demo
  places; fishing nodes join them through water (see the retune
  section below).
- **Breakables, shrines, campfires, ghost shops, puzzle rooms,
  and chests** — with at most **one ghost shop per floor**, as in
  the demo.
- **Guarded enemy bases** — the demo's procedural room type
  holding at least one chest, heavily guarded, meant to be
  challenging unless the player is over-levelled for the floor.
- **The safe-room guarantee**: Extraction Gate rooms, ghost shop
  rooms, and puzzle rooms remain **enemy-free**, as in the demo.

The roster is the same everywhere; **how it lands varies per
biome through the DepthDriver biome data** — the demo's placement
rules and probabilities were tunable wholesale, and in the full
game the per-biome share of that variation flows through the
same biome parameters as the carve's tweakability above.

## Settled: water for fishing nodes is part of the retune

Decided (Vira, 2026-12-07, design inbox):

- **Dungeons contain water, and fishing nodes live in it.** This is
  not a standalone feature and not a separate task: it is a
  requirement folded into the **general dungeon-generation retune
  that happens at DepthDriver integration time**, alongside the
  DepthDriver tileset work above. `design/content/content-pipeline.md`
  records the same dependency from the integration side: the
  retune cannot start before the export contract and the single
  reader exist.
- Until that retune, this stays a recorded requirement, not a design
  to build early. Fishing itself is designed in
  `design/systems/skills/fishing.md`; this doc owns where the
  water and the nodes are placed when the retune comes.
- How water sits in generated floors — which biomes and floor
  shapes carry it, how often fishing nodes appear — is a
  **retune-time question**, answered when the retune is designed,
  without breaking the carve pillars or the streaming rules. It
  also waits on the biome list (Vira's open question in
  `design/world/biomes-and-regions.md`).

## Settled: pacing — the target is reaching an Extraction Gate

Decided (Vira, 2026-12-07, dungeon-generation talk-through), with
the demo's semantics stated precisely, because they are easy to
misread:

- The demo states its target in one line: floors "MUST feel
  expansive enough to support a 5–10 minute first successful
  extraction for a new player and longer skilled runs, but rooms
  and combat MUST be dense enough that the player is not
  wandering empty halls for long stretches." The full game
  carries that target, with "first successful extraction" read
  precisely, as the next point settles.
- The demo's **5–10 minute target is the time for a new player to
  reach an Extraction Gate** — the first bail-out decision point —
  **not the time to finish a floor**. The full game carries the
  target with that meaning.
- **Floors are expansive.** Full exploration of a floor takes far
  longer than reaching its first gate, and a full run down the
  descent is **much longer** than any per-floor figure suggests.
  No floor-completion time is targeted or implied by the 5–10
  minute number.
- The other half of the demo's pacing model carries too: rooms
  and combat stay **dense enough that the player is not wandering
  empty halls** for long stretches. Reaching a gate quickly must
  come from the floor's layout, not from the floor being small.

## Carried from the demo: streaming and the baked map

Part of the port package, carried with the generator:

- **Chunk streaming.** Floor and wall geometry and enemy jobs
  both stream in chunks around the player, so a whole floor stays
  inside the frame budget. An enemy the player is fighting does
  not stream out; geometry chunks sleep when out of range rather
  than being discarded. Streaming consumes generation's published
  runs — the one-way publish pillar above is the seam between
  the two.
- **The baked map.** When a floor is ready, its map image is
  built from the same occupancy grid and bound to the HUD
  minimap. Map view is hidden, mini, or full; mini is the
  default, and it hides while the full map is open.

## Deferred to implementation

Decided (Vira, 2026-12-07): these are **not** open design
questions to answer now — they are deferred, to be built out when
implementation reaches them:

- **Enemy-side scaling** — deferred in the combat talk-through
  and applying here in full: guardian and boss scaling, and the
  demo's spawn-side machinery (ambush anchors, pressure waves)
  beyond the demo's 5 floors. This doc settles boss *placement*;
  the math is implementation's. (Enemy behaviour itself is
  designed in `design/systems/enemy-ai.md`.)
- **Retune-time design** — how water sits in generated floors
  (above), and the concrete techniques that deliver the artistic
  interest direction. Both are designed when the DepthDriver
  integration retune is designed, against real DepthDriver
  tilesets, not in the abstract here.

## Open questions

- **Which biomes exist** — Vira's call, owned by
  `design/world/biomes-and-regions.md`. The descent's shape is
  settled above (100 floors, 20 biomes of 5); the list itself is
  not.

## Demo reference

The demo's dungeon design family — its generation, gates,
crystals, and streaming docs — and the generator itself: the
porting source, to be re-checked piece by piece as it is ported.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling: some of the demo's dungeon specifics — the floor-crystal, gates/stairs/fog, and streaming design — are carried by the DepthDriver implementation; the rest is parked for a dedicated workshop at implementation time. The boundary between the two is not itemized; it is drawn when the work happens.

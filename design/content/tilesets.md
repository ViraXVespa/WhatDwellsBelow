# Tilesets

Status: not started.

Tileset production through DepthDriver. Settled stance: **rebuild
around DepthDriver** — the demo had no tileset in the TileMap sense
at all: one seamless sheet per surface, sampled by a shared spatial
shader in world position, with all variation done shader-side. That
discipline is the demo's single best cost decision and it carries
here as a stated budget; what changes is the path (sheets are
DepthDriver biome content, arriving through the export) and the
scale (20 biomes, each with unique art —
`design/world/biomes-and-regions.md`). How tilesets are consumed is
the generator's business (`design/systems/dungeon-generation.md`);
this doc owns how they are produced, checked, and shipped.

## Settled: the per-biome asset budget

Decided (Vira, 2026-12-07, content-production talk-through):

- **Each biome's tileset budget is three pieces:** one **floor
  sheet** (seamless, world-position sampled), one **wall sheet**
  on the same discipline (a second seamless sheet — not a separate
  wall system, not a building-type concern, not a tint over a
  shared wall sheet), and one **prop/facade accent set**. That is
  the whole budget. Naive per-biome production — a sheet per
  surface per variant — scales hand-review time linearly across
  20 biomes, and hand-review is the scarce resource; the budget
  is what makes 20 unique-art biomes affordable.
- **Variation is shader- and data-side, never a second sheet.**
  Hashed field albedo, tint, and wear come from the shader and
  from palette/tint/wear parameters, as in the demo. A biome that
  needs a different *feel* gets different parameters, not more
  art.
- **Re-tint and re-parameter is the norm; bespoke is the
  exception.** Most biomes are a re-tint + re-parameter of a
  shared sheet family. Fully bespoke sheet sets are spent only on
  **milestone biomes**: biome 1, the 25/50/75 boss biomes, and
  floor 100.
- **The hub's sheet proliferation does not generalize.** The demo
  hub could afford one-off sheets per surface (its plaza and
  foundation sets) because the hub is one place. As a *pattern*
  that is recorded here as not carried: biomes live inside the
  budget above.

## Settled: one biome subject carries the tileset

Decided (Vira, 2026-12-07, content-production talk-through):

- **A biome's tileset lives on the biome's one DepthDriver
  subject.** The biome subject's record carries the floor sheet,
  the wall sheet, the accent set, the palette/tint/wear
  parameters, **and** the biome's generation parameters together
  — the generation parameters already sit with the biome's record
  under the subject-attachment rule
  (`design/systems/dungeon-generation.md`,
  `design/architecture.md` §3). The record is not split into
  sibling per-sheet subjects: splitting the art into separate
  subjects would split the one record a biome's feel is tuned
  through, for no benefit.

## Settled: between-material transitions are a shader/mask blend

Decided (Vira, 2026-12-07, content-production talk-through). This
settles the demo's unresolved `wang-game` seam question, which the
demo's own DepthDriver config left open ("How it is drawn is for
Build to decide"):

- **Where two materials meet, the game blends by shader and
  mask.** The demo's proven mechanism — a feathered fade between
  grounds — is extended to a **per-cell material mask** published
  by the generator: the generator's carve grid already knows
  floor/wall/material per cell, and the blend reads that mask.
  There is no transition tile art.
- **DepthDriver exports loose sheets.** Nothing in this design
  asks for a packed terrain set. The Godot `.tres` Wang/TileSet
  export path **stays unused**.
- The Wang alternative is recorded as **considered and not
  adopted**: true Wang edge tiles would make DepthDriver's
  tileset export module a Phase 5.3 dependency needing its own
  verification pass, and would complicate both the subjects and
  the seam metric below — cost with no design need behind it. If
  a design need for true edge tiles ever appears, it reopens this
  section by decision, not by drift.

## Settled: seams are an export gate

Decided (Vira, 2026-12-07, content-production talk-through):

- **Every sheet must pass a seam metric at export time.**
  DepthDriver's imaging measures repeat quality and reports it;
  a sheet whose measured seam quality is over the pass bar does
  not export as finished content. "Seamless enough" is a
  checkable property of an export, not a review opinion.
- **The pass bar is one named number** — the seam threshold —
  owned by this doc and recorded with the tileset production
  settings when the first biome's sheets flow, pinned against
  real measured sheets in the spirit of the demo's pinned
  screenshot-stitch values. Until it is pinned, no sheet passes
  by eye.
- **A failing sheet is a DepthDriver-side fix, never a game-side
  patch** — the content pipeline's no-fallback rule applied to
  seams (`design/content/content-pipeline.md`). The game does not
  hide a seam with a local edit, a blend hack, or a replacement
  sheet placed by hand.
- **Named dependency — satisfied (2026-12-07):** DepthDriver's
  seamless pass is **confirmed end-to-end**; the gate is met.
  The blocker was DepthDriver issue #128 (vertical joins showed
  a measurable seam). DepthDriver PR #151 fixed the root cause —
  the seamless decode node was cropping a BHWC picture as if it
  were BCHW — and closed the issue, and its confirmation section
  records the full seam pass running end to end on Vira's PC
  with the fixed pack reinstalled: seeds 1234 and 777 at 512
  measured worst-axis seam ratios of 1.019 / 0.995, verdict ok
  (the vertical axis measured 3.848 / 7.045 before the fix),
  and at 128 a worst of 1.298 / 1.262, also ok. There is no
  successor item; Phase 5.3's DepthDriver precondition no
  longer stands in front of the flow. The gate itself is
  unchanged: the pass bar still applies to every sheet, and a
  failing sheet is still a DepthDriver-side fix.
- The demo's golden-set regression habit carries in tileset
  form: a **pinned seam-check set** of sheets whose measured
  values are checked mechanically, so seam quality cannot regress
  silently when the imaging changes.

## Settled: canvas, scale, and import conventions

Decided (Vira, 2026-12-07, content-production talk-through) —
the stub's confirm-or-change question is answered **confirm**:

- **Canvas 128 px, source 256 px**, as the demo's DepthDriver
  config already assumed and the export contract carries for all
  subjects. Fidelity gains belong in the sheet art, not in a
  bigger grid.
- **Scale: 128 px per metre.**
- **Import discipline for world sheets:** Lossless, mipmaps on,
  Detect 3D off, sampled nearest-with-mipmaps — the demo's
  settings, unchanged. (UI textures differ — mipmaps off; see
  `design/content/ui-art.md`.)

## Settled: the keying rule is a production rule

Decided (Vira, 2026-12-07, content-production talk-through):

- Any tile or prop still that arrives on a plate is **keyed at
  native resolution, then nearest-neighbour fit — never
  downscaled before the chroma key**. The rule was earned from
  real keying failures in the demo and carries as a
  DepthDriver-side production rule for this content, with the
  golden-set keying regression (pinned plates, mechanical
  matte/halo/interior checks) as its enforcement habit.

## Settled: water is a budget line

Decided (Vira, 2026-12-07, content-production talk-through):

- Where a biome's generation uses water and fishing nodes
  (settled as part of the dungeon-generation retune,
  `design/systems/dungeon-generation.md`), the biome's budget
  carries **a water surface treatment as an explicit line** —
  produced and seam-checked on the same discipline as the floor
  sheet. Water is budgeted, not an unbudgeted extra surface that
  appears when the retune arrives.

## Settled: how tilesets reach the generator

Decided (Vira, 2026-12-07, content-production talk-through):

- Sheets and their parameters arrive **through DepthDriver's
  export and the single reader**, like all content
  (`design/content/content-pipeline.md`; codemap rows
  CM-content-tilesets and CM-content). There is no
  tileset-specific path, and no sheet is referenced by an ad-hoc
  path. The generator consumes them through the reader; what the
  generator does with them (carve, placement, the material mask
  above) is `design/systems/dungeon-generation.md`'s design.

## Ditched

- **`media.py world` as a path.** The demo's install-by-media-tool
  flow is the legacy pipeline. Its *rules* carry (the keying rule,
  the import discipline above); the tool path does not. World art
  arrives only through the export.
- **The framed-medallion dungeon floor** — already ditched by the
  demo itself as a dungeon albedo; recorded here so it does not
  quietly return as a per-biome shortcut.

## Questions this doc must still answer

- **The seam threshold's pinned value.** The gate, its owner, and
  where the number lives are settled above; the number itself is
  pinned when the first biome's sheets flow through DepthDriver's
  measurement (Phase 5.3), against real sheets — not invented
  ahead of them.
- **The biome list.** The full set of 20 is Vira's open topic
  (`design/world/biomes-and-regions.md`); a first biome can flow
  before the list settles, per the roadmap.

## Demo reference

The demo's ground design (one seamless sheet per surface,
world-position shader sampling, shader-side variation, feathered
fades), its 11 shipped ground/wall sheets, its keying rule and
golden-set regression, and its DepthDriver config's unresolved
`wang-game` seam note — the question this doc settles. What
carries is the discipline, restated as a budget and a gate. What
is new: the sheets are DepthDriver biome content flowing through
the export at 20-biome scale, transitions are a settled
shader/mask blend, and seams are a measured export gate whose
named DepthDriver dependency (issue #128) is satisfied
(DepthDriver PR #151).

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling for the graphics and display area: the demo's asset- and style-side substance is carried by DepthDriver; the in-game rendering end is parked for a dedicated workshop, sequenced after the assets land and DepthDriver usage is more fleshed out.

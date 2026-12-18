# Biomes and regions

Status: not started.

The descent's shape — **100 floors, 20 biomes of 5 floors
each**, boss placement, the endgame cycle — is settled in
`design/systems/dungeon-generation.md` and is not restated
here. This doc owns **the biomes themselves**: what a biome
is, how the twenty are ordered, what differs from one to the
next, and how the player enters and returns to them (codemap
row: CM-world-biomes-and-regions). The
demo had no biomes at all — one underground complex — so
nearly everything here is new scope; more biomes were an
explicit demo non-goal.

The biome list itself is **Vira's design call**. This doc
settles the structure the list must fit and records her two
anchors; the list fills in over time, in the slots below.

## Settled: every biome has unique art and tilesets

Decided (Vira, 2026-12-07, biomes talk-through):

- **All 20 biomes get unique art and tilesets.** No biome
  shares its art or tileset with another; each one is
  produced as its own full set. Per-biome art cost is
  accepted as the price of that — a unique tileset is the
  production pipeline's most expensive content unit, and the
  decision takes it twenty times, deliberately.
- **Art-family sharing was considered and not adopted.** The
  design audit proposed ~5–7 shared art/tileset families
  with the 20 biomes differentiated as data records within a
  family (palette, generation parameters, enemy mix,
  lighting). Vira declined it. Recorded here so the proposal
  does not resurface as if it were still open.
- **The demo's technique carries within each biome.** The
  seamless-sheet-per-surface discipline (one seamless sheet
  per surface, variation shader-side) is how a biome's own
  art is built; what does not carry is any sharing *across*
  biomes.
- **Each biome is a full DepthDriver biome subject.** Its
  generation parameters, material identity, enemy mix, and
  lighting mood live as DepthDriver-side biome data, under
  the subject-attachment rule (`design/architecture.md` §3)
  — the same decision-6 pattern the dungeon-generation doc
  settles for generation parameters. The generator's carve
  rules stay global and identical; a biome's *feel* comes
  from its own record.
- **The honest consequence for lighting:** the lighting
  evaluation (`design/graphics/lighting.md`) judges **20
  unique looks**, not a handful of family looks. That is the
  evaluation's problem to report on, recorded here because
  this decision is what sets its scope.

## Settled: ordering — a linear spine on an ornate/diversity gradient

Decided (Vira, 2026-12-07, biomes talk-through):

- **The twenty biomes form a strictly linear spine.** Biome
  *n*+1 follows biome *n*; there is no branching choice of
  next biome. Variety comes from the biomes themselves, not
  from route choice.
- **The ordering principle is an ornate/diversity
  gradient.** The descent **starts as a simple, classic
  "dungeony dungeon"** and gets **more and more ornate and
  diverse** as progression happens, ending with **unworldly**
  biomes. A **sky palace** is Vira's named example of the
  end register — the kind of place the last biomes are.
- **It is explicitly not a "journey downward" narrative.**
  The gradient is one of ornateness and otherworldliness,
  not of depth-as-story: the spine does not pretend the
  player is travelling toward a centre or a throne, only
  that what dwells below gets stranger and grander the
  further the campaign goes.
- **The two anchors are settled; the middle is the list.**
  The first biome's register (simple, classic dungeon) and
  the end register (unworldly, sky palace the named example)
  are fixed points the gradient runs between. Where each
  remaining biome sits on the gradient is part of the list
  itself, below.

## Settled: difficulty bands per biome, capstone spikes

Decided (Vira, 2026-12-07, biomes talk-through):

- **Each biome is a difficulty band keyed to its spine
  position.** A biome has a self-contained difficulty
  identity a player can learn — this band is where *this*
  biome's challenge lives — rather than one continuous ramp
  in which biome boundaries are cosmetic. The demo's
  combat-level banding is the mechanism's reference: banded
  per floor there, banded per biome here.
- **Capstone spikes sit at biome ends and at the 25-floor
  marks.** A band caps in its Gate Master (boss placement
  settled in `design/systems/dungeon-generation.md`), and
  the additional boss types at floors 25/50/75 and the final
  boss at floor 100 spike above the bands they land in.
  Bands exist to be capped; the spikes are the caps.
- **The banding shape is settled; the numbers are not.** The
  scaling math stays deferred to implementation (Vira's
  combat ruling) — this doc records that bands and spikes
  exist and where they sit, not their values.

## Settled: title cards at biome transitions

Decided (Vira, 2026-12-07, biomes talk-through):

- **Each biome announces itself with a title card on first
  entry.** Crossing into a new biome is the descent's
  biggest recurring beat — new art, new band, new register
  on the gradient — and the game marks it by name rather
  than letting floor *n*+1 simply look different. A biome
  with unique art earns its announcement.

## Settled: run starts — any reached floor, biome starts as bookmarks

Decided (Vira, 2026-12-07, biomes talk-through):

- **A run can start at any reached floor.** The demo's
  transport rule carries: progress unlocks floors as start
  points, not just biome boundaries. Restricting starts to
  biome starts would tax replays of a 100-floor descent for
  no gain.
- **Biome starts are the primary bookmarks.** Within that
  freedom, the navigation's primary landmarks are the twenty
  biome starts; the demo's grouped transport navigation (its
  Floor Transport Network grouped reached floors for
  browsing) carries as the pattern, organised at biome level
  here.

## The biome list — Vira's, in slots

The list itself is **not settled** and is not this doc's to
invent. What exists is the structure above and twenty slots
in spine order:

- **Biome 1 — the anchor start.** Register settled: the
  simple, classic dungeony dungeon. (Its name and specifics
  are Vira's.)
- **Biomes 2–19 — open slots.** Each fills in as Vira
  designs it, placed on the ornate/diversity gradient
  between the two anchors.
- **Biome 20 — the Sky Palace.** Dictated (Vira,
  2026-12-07) — the first entry to land under the
  incremental process settled below. Register: the
  unworldly end register; the sky palace, until now the
  register's named example, is the slot's actual biome.
  Nothing beyond the name and register is specified — see
  its special role, settled below.

No worker invents names or themes for the open slots; a slot
becomes a biome when Vira settles it, and this doc records
it then.

## Settled: the list fills incrementally; until then, the base biome loops

Decided (Vira, 2026-12-07, hub chat):

- **The list is not settled in one pass.** Vira dictates
  biomes incrementally, as she thinks them up, and each one
  is incorporated into the game — and recorded in the slots
  above — as it arrives. There is no pending one-shot list
  decision to wait on; the slots filling over time *is* the
  process.
- **Interim generation state: the base dungeon biome
  loops.** While only the base biome is authored, generation
  loops biome 1 — the settled simple, classic-dungeon
  register — across all floors. This is an interim
  generation state, not a design change: the 20-biome
  structure, the ornate/diversity gradient, unique art per
  biome, and the biome-20 end register all stand exactly as
  settled above. As each dictated biome lands, it takes its
  five floors over from the loop.

## Settled: the Sky Palace's special role — agentic creation from vague input

Decided (Vira, 2026-12-07, hub chat):

- **The Sky Palace is the designated test of agentic
  creation from vague input driven through DepthDriver.**
  The whole authoring input is essentially "sky palace" —
  and during the content migration + generation-checklist
  phase (Queue E), its creation through DepthDriver
  exercises the pipeline end-to-end from that minimal
  brief.
- **Detail beyond the name is deliberately unspecified
  until that work runs.** No themes, enemies, materials,
  or specifics are recorded here, and none are to be
  invented in advance: the vagueness is the test's point.
  What the pipeline produces from the brief is what the
  biome becomes, recorded in this doc when it lands.

## Questions this doc must still answer

- **The biome list's contents.** Names, themes, and exact
  gradient placement for biomes 2–19 (and biome 1's
  specifics) — Vira's, arriving incrementally by her
  dictation under the settled process above; this doc
  records each as it lands rather than answering the list
  in one pass. (Biome 20's name has landed — the Sky
  Palace, above; its specifics are deliberately deferred
  to its Queue E creation, per its special role.)
- **Per-biome specifics.** Each biome's enemy mix, material
  identity, and per-biome traps are owned by their own docs
  (enemy, skills/economy, and dungeon-generation material)
  and can only be filled as the list lands; this doc owns
  that every biome *has* them, as DepthDriver biome data.
- **Exact difficulty band values.** The banding shape is
  settled above; its values wait on the implementation-time
  scaling work.
- **Water placement per biome.** Which biomes carry water
  and fishing nodes waits on the list (the
  dungeon-generation doc records the same dependency).

## Demo reference

The demo had **exactly one complex — no biomes**: one
underground complex, one tileset/art family, one enemy
roster, one lighting kit, one music identity. Depth
difference was numeric only (combat-level bands and
escalation values over global generation tunables — the same
parameters on every floor), and the placement roster was
identical on every floor. Its endless 5-floor cycle is what
the full game's settlement demotes to the endgame mode
(`design/systems/dungeon-generation.md`). What carries from
the demo is the *unit* — the guardian-capped 5-floor group,
now one biome — plus combat-level banding as the banding
mechanism's reference, the transport rule (any reached floor
as a start point), and grouped transport navigation. The
variety itself is new.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling: some of the demo's dungeon specifics — the floor-crystal, gates/stairs/fog, and streaming design — are carried by the DepthDriver implementation; the rest is parked for a dedicated workshop at implementation time. The boundary between the two is not itemized; it is drawn when the work happens.

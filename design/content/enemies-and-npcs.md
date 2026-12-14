# Enemy and NPC content

Status: not started.

Enemy, sub-boss, boss, and NPC content as **DepthDriver
subjects**. Settled stance: **rebuild around DepthDriver** — in
the demo this content was role templates, palette swaps, and
hardcoded sprite paths; in the full game it is authored as
subjects, with their tunables living in DepthDriver under the
subject-attachment rule. This doc owns what those subjects are
and what they carry; how they *behave* is
`design/systems/enemy-ai.md`, and how the game receives them is
`design/content/content-pipeline.md`.

## Settled: four subject types carry enemies, bosses, and NPCs

Decided (Vira, 2026-12-07, enemies talk-through). The types are
four of the fifteen in the export contract's starting list
(`design/content/content-pipeline.md`):

- **enemy** — every normal enemy type, its behaviour variants,
  and its named variants.
- **sub-boss** — guardians: a biome type promoted with a twist
  (below).
- **boss** — Gate Masters, the 25-floor additional bosses, and
  the floor-100 big bad.
- **npc** — the hub cast, the ghost shopkeep, dungeon NPCs, and
  the training dummy as a fixture subject (below).

The demo's DepthDriver configuration already declared these
types with per-type draw scales — **enemy at 1×, sub-boss at
2×, boss at 4×** — and the full game carries those scales:
boss art is the largest and most expensive content in the game
per unit, which is a real constraint on the roster design
below, not a footnote.

## Settled: one subject is one enemy's full content set

Decided (Vira, 2026-12-07, enemies talk-through):

- **An enemy subject carries everything its enemy is**: its
  art (the 8-direction frame set, including its authored death
  animation — below), its stats, its tunables, its **role**
  (one of the six settled in `design/systems/enemy-ai.md`), its
  **behaviour block** (the primitives it uses, its telegraph
  profile, and its behaviour tunables — the architecture is
  settled in `design/systems/enemy-ai.md`), and its per-type
  **drop rolls** (the drop table's shapes are settled there;
  the rolls themselves are subject data under the
  subject-attachment rule, `design/architecture.md` §3).
- **The demo's three-file definition is ditched, explicitly.**
  In the demo a type's truth was split across a roster file, a
  balance file that was the one source of hp and overrode the
  roster row, and a sprite loaded by hardcoded path. That
  split — and its override order — is not ported, even as an
  interim: one subject, one content set, authored and tuned in
  DepthDriver, arriving through the export like all content
  (codemap rows CM-content-enemies-and-npcs and CM-content).
- Gamewide data that is not about a specific subject stays on
  the game side under the same rule — the drop economy's
  shapes, the band budgets, the spawn ecology's discipline.
  The doc that introduces a piece of data names its side; the
  behaviour doc owns the enemy-side shapes.

## Settled: the roster as subjects

Decided (Vira, 2026-12-07, enemies talk-through):

- **The core 12 are re-authored as enemy subjects** — slime,
  goblin, orc, skeleton, bat, spider, wolf, beetle, archer,
  wisp, shaman, imp — the floors 1–25 backbone. Each is a full
  subject on the rule above; none is a port of its demo
  definition's *shape*, only of its identity.
- **Band additions are new subjects**: 3–5 genuinely new enemy
  subjects per 25-floor band, per the growth rule in
  `design/systems/enemy-ai.md`, which also settles that nothing
  retires and that deep bands remix early types at higher
  variant tiers.
- **Behaviour variants live in the subject data**: each type
  carries its 1–3 named behaviour variants as part of its
  subject record — a variant is a different behaviour block on
  the same art, which is what makes the variety stack's second
  layer (`design/systems/enemy-ai.md`) cheap to author.
- **Biome rosters are biome-side data**: which subjects a
  biome's floor pools draw from is carried with the biome's
  own DepthDriver record, parallel to how the biome carries
  its trap set (below) — the enemy subject does not know which
  biomes use it.

## Settled: guardians and Gate Masters as subjects

Decided (Vira, 2026-12-07, enemies talk-through):

- **Gate Masters are per-biome authored boss subjects** — one
  for each of the 20 biomes, authored in full: their own art
  at boss scale, their own behaviour block, and the one phase
  shift or signature mechanic the boss grammar gives them
  (`design/systems/enemy-ai.md`).
- **Guardians are sub-boss subjects built by
  promotion-with-a-twist**: the base is a type from the
  biome's roster; the twist is boss-stat promotion **plus one
  guardian-only behaviour variant** drawn from the variant
  pool. A guardian is therefore a subject in its own right —
  but its cost is bounded at roughly a variant block per
  biome rather than a full boss subject, and per-floor
  variation comes from the floor's biome context, not from
  100 unique guardian subjects.
- **Boss poise lives on the boss subject**: stagger/poise
  resistance is a named tunable in the sub-boss and boss
  subjects' records (the rule is settled in
  `design/systems/enemy-ai.md`).

## Settled: the unique bosses as subjects

Decided (Vira, 2026-12-07, enemies talk-through):

- **The 25/50/75 additional bosses and the floor-100 big bad
  are fully authored boss subjects** — unique art, unique
  behaviour blocks, multi-phase fights (the grammar is
  enemy-ai's; the content is here). They are never variants of
  anything. They are their own class — **the four big extra
  special bosses** (Vira, 2026-12-08: "4 big extra special
  bosses, and unique gate master bosses between biomes") —
  distinct from the Gate Masters, the separate unique boss
  class that stands between biomes; no single count spans the
  two classes. They are the game's authored set-pieces: the
  behaviour and art budget is spent here first.
- Their placement and floor-sharing are settled elsewhere —
  placement in `design/systems/dungeon-generation.md`,
  sequential separate rooms in `design/systems/enemy-ai.md`;
  this doc settles only that each is a complete boss subject.

## Settled: named enemies are authored content

Decided (Vira, 2026-12-07, enemies talk-through):

- **A named enemy is authored in DepthDriver, not rolled at
  runtime.** The demo's runtime generation — syllable-array
  names, a size bump, stronger attack variants picked on the
  spot — is replaced: a named enemy is **a behaviour variant +
  an authored name + a size bump + a drop bonus**, recorded as
  part of the type's subject content, and appearances are
  budgeted per band (`design/systems/enemy-ai.md` owns the
  budget and the never-a-guardian rule).
- **The size bump is a hit-model change, not just a visual
  one**: under the opaque-texel hit model a bigger subject is
  a bigger target, and its draw scale and hit footprint are
  authored together (below).
- The demo's presentation carries in substance: the name is
  shown with the enemy in the world, so a named enemy reads as
  an event, not a stat line.

## Settled: NPC subjects, and the dummy as a fixture subject

Decided (Vira, 2026-12-07, enemies talk-through):

- **An npc subject carries the NPC's content**: its art, its
  dialogue and shop links (what it says and what it sells are
  reached through the subject, not hardcoded per scene), and
  its tunables. The carried cast — receptionist, vendor, ghost
  shopkeep — are npc subjects; the cast and their dialogue are
  designed in `design/world/story-and-dialogue.md`, their hub
  placement in `design/world/hub.md`.
- **NPCs are fixtures for now** (the behaviour ruling is in
  `design/systems/enemy-ai.md`): placed, talked to, running
  their function. **Nothing in the npc subject type prohibits
  a future combat- or action-capable NPC** — Vira left that
  door open by decision; such an NPC would be its own design,
  and the subject type grows by that decision, not by drift.
- **The training dummy is an npc-side fixture subject**, not
  an enemy. Its contract carries from the demo: it uses the
  **same opaque-texel hit model** as everything else, takes
  **no knockback**, and **refills at 0 HP instead of
  despawning**. The character-creation and testbed work will
  want a target with exactly these properties; the contract is
  recorded here so it is built once, as a fixture.

## Settled: death animations are required enemy content

Decided (Vira, 2026-12-07, enemies talk-through):

- **Every enemy, sub-boss, and boss subject carries a proper
  authored death animation** as part of its frame set. The
  demo's minimal death presentation is upgraded, not carried:
  an enemy subject without its death animation is incomplete
  content, the same standing as a missing telegraph pose.
- The death *sequence* — animation, then drops, then clean
  despawn — is behaviour, settled in
  `design/systems/enemy-ai.md`; this doc settles that the
  animation is authored content every subject owes.

## Settled: content cost, and the silhouette is the hitbox

Decided (Vira, 2026-12-07, enemies talk-through) — the framing
every enemy-content decision is made under:

- **Per-subject cost is the binding constraint.** Every type
  is a DepthDriver subject: source art at its draw scale
  (1×/2×/4×, above), an 8-direction frame set on the character
  pipeline's terms, a behaviour block, and tunables. The
  roster arithmetic the growth rule produces — roughly 28
  authored types, plus the guardian twists and 20 Gate Master
  subjects, plus the four big extra special bosses — is a
  large but plannable
  budget *because* it is counted this way; a roster proposal
  that ignores per-subject art cost is not a real proposal.
- **Enemies are not paperdoll subjects** — paperdoll is the
  character/customization system — but they share its frame
  grammar: Y-billboard sprites and 8-direction sets.
- **An enemy's silhouette is its hitbox** (the opaque-texel
  hit model, `design/systems/combat.md`). Three consequences
  are content rules, not observations:
  - Attack animations must keep the **telegraph pose readable
    as a silhouette** — players read planted-vs-glancing off
    the same texels they read the wind-up from.
  - **Size is a combat stat**: a subject's draw scale and its
    hit footprint are linked and are authored together, never
    scaled independently after the fact.
  - A named enemy's size bump is therefore a real hit-model
    change (above), tuned as one.
- **Dependency, noted and not blocking: sole/footprint data.**
  The demo's actor system baked per-frame sole data for its
  squash-mark shadows; whether the full game needs that data
  is part of the **lighting evaluation**
  (`design/graphics/lighting.md` — nothing about lighting is
  decided until it reports). Enemy art is **not** authored
  assuming either outcome; if the evaluation requires the
  data, it becomes part of the frame set's definition then.

## Settled: trap sets are biome content

Decided (Vira, 2026-12-07, enemies talk-through):

- **Each biome's trap set is per-biome content**, carried with
  the biome's DepthDriver record — parallel to how the biome
  carries its enemy pool (above). A trap is authored content
  with a readable tell (the fairness contract — tells, enemy
  triggering, full kill credit — is settled in
  `design/systems/enemy-ai.md`); placement is
  `design/systems/dungeon-generation.md`'s. The three docs
  meet on exactly those three points: tells, triggering,
  credit.

## Settled: how the game receives these subjects

- **Through the export and the single reader, like all
  content.** Subjects are authored and tuned in DepthDriver;
  an export carries each subject's identity, type, assets, and
  record data (tunables and behaviour blocks included); the
  reader validates before anything consumes; missing or
  invalid content fails loud with no fallback. The contract,
  the reader, and the fail-loud rule are
  `design/content/content-pipeline.md`'s — this doc adds no
  second path and no enemy-specific side channel.

## Questions this doc must still answer

- **The behaviour block's exact field schema.** This doc and
  `design/systems/enemy-ai.md` settle what a behaviour block
  must *express* — primitives, telegraph profile, tunables.
  Its field list as a DepthDriver subject record is
  integration-time specification, worked out with the
  DepthDriver side under the data split in
  `design/systems/data-model.md` — not invented here, ahead
  of that work.
- **Whether sole/footprint data is part of the frame set.**
  Waits on the lighting evaluation (above); recorded as a
  dependency, not a blocker.

## Demo reference

The demo's roster doc and its DepthDriver type definitions
for enemy, sub-boss, boss, and npc — **authored but never
populated with subjects**. In practice the demo's enemies
were role templates, palette swaps, and hardcoded sprite
paths, with stats split between the roster and the balance
file. The pipeline existed; the content never flowed through
it. What carries is the type list and its draw scales, the
dummy's fixture contract, and the NPC cast's identities.
Everything else about enemy content — subjects as the single
content set, authored named enemies, per-biome Gate Masters,
authored death animations — is the rebuild doing what the
demo's configuration only promised.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the enemy and NPC design settled here stands. The demo's concrete roster, durability/death/drops, and spawn specifics do not port as documents; they are carried by the DepthDriver implementation — embodied in the new game's DepthDriver-fed data and implementation.

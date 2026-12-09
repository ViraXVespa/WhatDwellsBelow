# Queue E generation checklist (roadmap item M.3)

Status: **built 2026-12-08; being worked.** This is the tracked work
list roadmap item M.3 points to: everything the content migration
generates or implements through DepthDriver, as individually
checkable entries. An entry is checked off in the PR that lands it,
and that PR records the DepthDriver feedback the work produced (the
roadmap's standing feedback discipline).

## Scope and structure — the three rulings, in order

1. **MAXIMAL — everything, whatever it takes** (Vira, 2026-12-08
   14:52). The checklist covers *everything generatable*, not only
   what the first build exercises. This supersedes the parity
   sizing in the rebuild hub's sizing document
   (`queue-e-sizing-and-ship-path.md` §0–§1); that document's
   parity entries survive here as the core's skeleton.
2. **Only two biomes** (Vira, 2026-12-08 14:55). Biome subjects
   are exactly two: **biome 1, the base dungeon**, and **the Sky
   Palace (biome 20)**. Everything biome-carried sizes to two —
   Gate Masters, guardian pools, per-biome node families, biome
   music/ambience slots, quest-registry coverage. One line on the
   slots between: biomes 2–19 stay undictated, and generation
   loops biome 1 across their floors by the settled interim rule —
   they carry no entries here.
3. **Condensed core first** (Vira, 2026-12-08 14:56). The
   checklist is structured in two tiers, physically in this order:
   **Tier 1, the Condensed Core** — the essential shippable set —
   is executed before anything else; **Tier 2, Bonus Work** —
   everything beyond the core — follows in the settled
   simplest-first order and is taken up as the core completes.
   Each entry keeps its tier mark.

Entry numbers are stable across the tiers: the number is the
entry's home step in the Phase 5 ramp (Step 0 wiring, Steps 1–5 =
roadmap 5.1–5.5, Step 6 the full vfx/projectile category, Step 7
story/text/scenes), whichever tier the entry sits in.

## How an entry is worked

Author the subject(s) in the game's DepthDriver store → generate
via DepthDriver at the fidelity lock (the approved `[style]`
baseline in `depthdriver.toml`) → `dd export` → ingest → verify in
game. Every entry names its subjects, its generation/verification
step, and its done-condition. Counts trace to the M.1 demo
inventory (hub goal files,
`hidden_files/queue-e-prep/m1-demo-inventory.md`).

**Working rule for this phase** (Vira, 2026-12-07): "If you're
struggling with something, send a worker to audit the thank you
repos for a solution. They should be a decent pool of resources
for any issues you run in to." The thank-you repos are the
projects DepthDriver's acknowledgements name.

**Working rule — pieces generate as variant spreads** (Vira,
2026-12-08): "For the pieces, it may be better to generate a
spread of variants in one go and pick the best results from
what it produces. That way multiple options can be set up in
one go, too." Piece-type content — customization pieces, gear
and armor overlay pieces, and other piece-shaped generation —
is generated as a spread of variants in one pass, not as a
single result: the best results are picked from the spread,
and the spread doubles as an option set (a customization
piece's variants, for example, become the options a character
record can choose among). The piece steps carry pointers to
this rule (§1 UI batches, §2.16–2.18, §5.23).

**Boss count — resolved (Vira, 2026-12-08): "4 big extra
special bosses, and unique gate master bosses between
biomes."** The enemies content doc's earlier "five unique
bosses" count is reconciled on that basis: the four named
placements (floors 25/50/75 and the floor-100 big bad, entries
§4.28–4.31) are the big-extra-special-boss class, Gate Masters
are a separate unique class between biomes, and no bare "five"
count survives in the doc.

## Counts

| Step | Entries | Tier 1 — Core | Tier 2 — Bonus |
|---|---|---|---|
| 0 — Game-side wiring | 4 | 4 | 0 |
| 1 — Static types (5.1) | 43 | 26 | 17 |
| 2 — Gear, resources, SFX (5.2) | 39 | 29 | 10 |
| 3 — Biomes + music (5.3) | 6 | 4 | 2 |
| 4 — Enemies, bosses, NPCs, quests (5.4) | 45 | 18 | 27 |
| 5 — Characters + customization (5.5) | 23 | 22 | 1 |
| 6 — VFX + projectiles (full category) | 11 | 4 | 7 |
| 7 — Story, text, scenes | 4 | 1 | 3 |
| **Total (tiered)** | **175** | **108** | **67** |
| Vira-owned (§V) | 4 | — | — |
| **Grand total** | **179** | | |

---

# Tier 1 — The Condensed Core

The essential shippable set. Executed before anything in Tier 2.

## Step 0 — Game-side wiring (prerequisites, not DD subjects)

- [ ] **0.01 String ingest (roadmap 1.6/3.3)** — CORE.
  Implement: subject strings enter the string tables from the
  export (subject-attached text keys resolve through the loc layer
  for all 9 languages). Done when: the first real subject's
  name/description renders in game in English with machine-drafted
  translations behind it, and a missing key fails loud at boot
  validation.
- [ ] **0.02 Phase 6 minimum — the generator eats biome
  subjects** — CORE. Implement: the dungeon generator consumes a
  biome subject (sheets, palette, generation parameters, floor
  pools) and produces real floors, replacing the labelled
  placeholder floor; biome 1 loops across undictated floors per
  the interim rule, and the Sky Palace occupies biome 20's floors
  (96–100). Done when: a run descends through generated biome-1
  floors and reaches an Extraction Gate, and floor 96 generates
  from the Sky Palace subject.
- [ ] **0.03 Phase 9 minimum — playable locked characters** — CORE. Implement: creation's assembly round-trip (record =
  subject ids + choices, appearance re-derived) works for the two
  locked characters. Done when: a character created at the roster
  home enters the hub and a run with the correct derived
  appearance.
- [ ] **0.04 Run-end loss wiring** — CORE. Implement: the run leg
  calls inventory's `apply_run_loss` door on death and on Dispel
  (owed since Queue C). Done when: dying mid-run and Dispelling
  each resolve carried loot under the stakes rules, proven by the
  suite.

## Step 1 (core) — Static types (roadmap 5.1)

### Props — hub-roster and dungeon-critical (14 of the 28 prop subjects)

Each prop entry: subject `decoration: <name>` generated at the
fidelity lock with the demo png as reference; done when the
subject exports and the prop renders in game where the hub layout
or biome dressing places it.

- [ ] **1.01 Anvil** — CORE. The forge's anvil (hub roster).
- [ ] **1.02 Campfire** — CORE.
- [ ] **1.03 Chest** — CORE.
- [ ] **1.04 Crystal (the Floor Crystal)** — CORE. Hub roster
  centrepiece.
- [ ] **1.05 Dumpster** — CORE. Hub roster; the intro scene's
  dumpster.
- [ ] **1.06 Extract gate, off** — CORE.
- [ ] **1.07 Extract gate, on** — CORE.
- [ ] **1.08 Gate** — CORE.
- [ ] **1.09 Boss door** — CORE.
- [ ] **1.10 Lever** — CORE.
- [ ] **1.11 Notice board** — CORE. Hub roster; the quest board's
  dressing.
- [ ] **1.12 Shrine** — CORE.
- [ ] **1.13 Stairs** — CORE.
- [ ] **1.14 Welcome banner** — CORE. Text-free (lettering is
  loc-layer text, never baked).

### Buildings — the hub roster, exterior + interior view pairs

- [ ] **1.29 Guild hall** — CORE. Subjects: `building: guild`
  with its exterior and hall-interior views as a linked view pair
  (the named must-work case for view-travel). Done when: the
  player enters through the front door and arrives in the hall.
- [ ] **1.30 Guild reception interior** — CORE. Subjects:
  `building: guild-reception` interior view (Ikael's post). Done
  when: the reception interior renders with Ikael placed.
- [ ] **1.31 The secret back door + I AM ERROR room** — CORE.
  Subjects: the guild building's second entry (walked into from
  the top, player hidden from view) and its own small interior,
  recreating the reference faithfully — red-brick room, the NPC in
  purple-and-black garb, the blue-bordered black text box —
  rendered at the fidelity lock (accuracy reference:
  `i-am-error-reference.jpg` in the hub goal files). Done when:
  both entries land in their correct, different interiors.
- [ ] **1.32 Vendor stall** — CORE. Subjects: `building: stall`
  with exterior + shop-interior views. Done when: the vendor's
  shop opens from the stall in the hub.
- [ ] **1.33 The ERROR room dialogue — first end-to-end dialogue
  test** — CORE. Subjects: ERROR's line authored as dialogue in
  DepthDriver (an npc subject + its dialog), exported through the
  pipeline. Done when: the game's dialogue runtime presents the
  line, text arriving via the string layer — the designated first
  end-to-end proof of DD's dialogue systems.

### UI art (core batches) — text-free, from the demo census

The demo's 210 UI pngs are the census and the style reference,
never content to copy. Each batch: `ui` subjects generated in one
batch, exported, and verified on the screens that draw them.
The individual pieces in a batch (icons, frame parts) are piece
content under the variant-spread working rule (see How an entry
is worked): variants of each piece generate in the batch pass
and the best are picked.

- [ ] **1.34 Hub frame sets (62 files)** — CORE. The authored
  multi-part frames: anvil, controls, crystal, dumpster, extract,
  guide, receptionist, shop, vendor. Done when: the hub screens
  render framed from the exported subjects.
- [ ] **1.35 Gear icons (43 pngs)** — CORE. Set-piece icons, slot
  silhouettes (body/head/legs), weapon/tool icons. Done when:
  inventory and forge screens draw every icon from the export.
- [ ] **1.36 HUD elements (bar, card, gem)** — CORE. The two HUD
  portraits ride entry 5.22. Done when: the HUD composes from
  exported subjects.
- [ ] **1.37 Vendor art (2 files)** — CORE.

### Glyphs — DepthDriver content, two approved sets

The demo's 79 hand-maintained prompt files do not carry (settled,
superseded). Glyph subjects ride the DD-side glyph packs (DD
PR #266); these entries are the game-side subjects/flow.

- [ ] **1.41 Xbox prompt glyph set** — CORE. Done when: pad
  prompts render the Xbox set in game, gamepad being the
  canonical layout.
- [ ] **1.42 PlayStation prompt glyph set** — CORE. Done when:
  the set swaps in whole when the pad family does.

### VFX seed

- [ ] **1.43 The seed set** — CORE. Subjects: `vfx` arrow, crack,
  lightning, dummy + the projectile basics they imply, from the
  carried-over seed pngs (`reference/vfx-seed/`). Done when: the
  four effects play in game from the export. The category's full
  build-out is Step 6 (Tier 2, mostly); the 2 baked light/wear
  pngs ride the lighting evaluation (entry 6.11).

## Step 2 (core) — Stat-bearing types (roadmap 5.2)

### Artifact sets — the demo census: 8 sets, 24 items

One entry per set; each item an `equipment` subject with its set
bonuses authored (bonuses are new-game authoring; the demo census
is the floor). Each set entry is done when: its 3 subjects export
with authored bonuses, drop from their settled sources, and the
set bonus applies in game.

- [ ] **2.01 Cinder set (3 items)** — CORE.
- [ ] **2.02 Tide set (3 items)** — CORE.
- [ ] **2.03 Root set (3 items)** — CORE.
- [ ] **2.04 Ash set (3 items)** — CORE.
- [ ] **2.05 Spark set (3 items)** — CORE.
- [ ] **2.06 Bone set (3 items)** — CORE.
- [ ] **2.07 Veil set (3 items)** — CORE.
- [ ] **2.08 Iron set (3 items)** — CORE.

### The six starting weapon configurations

Net-new authoring (the demo listed 3 weapons). The game-side
per-subject records already exist (`data/subjects/`); these
entries owe the DD subjects + art. Each: weapon/off-hand
`equipment` subjects with primaries per the gear rules; done when
the configuration is pickable at creation and its attacks play in
game.

- [ ] **2.09 Great axe (two-hander)** — CORE.
- [ ] **2.10 Greatstaff (two-hander)** — CORE.
- [ ] **2.11 Longbow (two-hander)** — CORE.
- [ ] **2.12 Sword + shield** — CORE.
- [ ] **2.13 Wand + tome** — CORE.
- [ ] **2.14 Shortbow + quiver** — CORE.

### Tools, armor, pools, consumables

The armor overlay pieces (§2.16–2.18) are piece content under
the variant-spread working rule (see How an entry is worked):
a spread of variants per piece in one pass, the best picked.

- [ ] **2.15 Gathering tools + kits** — CORE. Subjects: the
  hatchet, pickaxe, and fishing rod as equipment subjects, and
  the three kits (Tackle Box, Prospector Kit, Lumber Toolsack)
  as item subjects. Done when: the pre-run loadout lock equips
  them from the export.
- [ ] **2.16 Armor — head slot, 2–3 types** — CORE. Armor types
  are equipment subjects with their own primaries and forge-book
  depth. Per Vira's ruling (V.3, answered 2026-12-08: "Armor is
  visual overlays"), each type also owes its paperdoll overlay
  pieces as DD subjects — overlay art per armor type, worn on
  the locked body types (Step 5). Done when: the type equips
  from the export and its overlay renders on both bodies in
  game.
- [ ] **2.17 Armor — body slot, 2–3 types** — CORE. Same terms
  as 2.16: the equipment subject plus its overlay pieces, worn
  on the locked body types (Step 5).
- [ ] **2.18 Armor — legs slot, 2–3 types** — CORE. Same terms
  as 2.16.
- [ ] **2.23 Affix pools — the shipped floor** — CORE. The
  gamewide affix pools (gear-rules data) verified against every
  rolled subject family: each pool member reachable by the roll,
  the no-duplicate rule and its Damage/Defense exception
  holding.
- [ ] **2.25 Consumables + the item taxonomy floor** — CORE.
  Subjects: potion, ration, and food items (the demo's moldy
  bread is the census floor) as `item` subjects with icons.
  Done when: consumables loot, stack, and use from the export.

### Resources — biome 1 node families

Per-biome families are biome-subject content; the game-side
fixture families (iron-vein, oak-stand, still-pool, herb-patch)
are the framework shape. Each entry: ≥1 family of the skill for
the biome, yield numbers riding the subject record; done when
nodes of the family place in that biome's floors, gate on the
associated skill, and yield through the inventory door.

- [ ] **2.26 Biome 1 — mining family** — CORE.
- [ ] **2.27 Biome 1 — woodcutting family** — CORE.
- [ ] **2.28 Biome 1 — fishing family** — CORE.
- [ ] **2.29 Biome 1 — foraging family** — CORE.

### The SFX rung (core) — the 19-cue minimum

Cues generate via DD's `sound` action and attach to the subjects
they belong to; approval is per batch via the cue spec; an
unresolvable cue id fails loud. The demo's 32 wavs are
placeholder reference, not carried content.

- [ ] **2.34 Combat hit cues** — CORE. Hit (+alt), crit, slam
  (+alt), smash, thud, bolt, bow — attached to the weapon and
  enemy subjects they belong to.
- [ ] **2.35 Movement + run cues** — CORE. Dash (+alt), enter,
  wake.
- [ ] **2.36 Voice cues, with parity** — CORE. Hurt (female +
  male, over the shared body-hit layer), hurk (female + male),
  warcry (female + male). Neither performance is optional or
  derivative (the settled VO parity rule).
- [ ] **2.37 Gathering + item cues** — CORE. Mine, wood, pickup,
  potion, food.
- [ ] **2.38 UI + progression cues** — CORE. UI confirm, UI
  cancel, level-up, the Adrenaline loop.

## Step 3 (core) — Biome + tilesets (roadmap 5.3) + the music rung

- [ ] **3.01 Biome 1 — the base dungeon** — CORE. Subjects: one
  `biome` subject carrying the floor sheet, wall sheet,
  prop/accent set, palette, and generation parameters, plus its
  floor pools and trap set. The demo's 11 sheets (one effective
  dungeon family) are the technique baseline, not content. The
  seam gate applies (DD measures; a failing sheet is a DD-side
  fix). Done when: entry 0.02's generator produces biome-1 floors
  from this subject and a run plays through them.
- [ ] **3.03 The hub surface family (Vylenheim)** — CORE.
  Subjects: the hub's ground/exterior sheets (the demo's second
  family: grass, packed dirt, plaza ground/path/awning/roof/tarp)
  regenerated as the hub's tileset subjects. Done when: Vylenheim
  renders from the export.
- [ ] **3.04 Hub music subject** — CORE. A standalone music
  subject for the hub slot, via the authored/uploaded-file route.
  The demo's hub wav is placeholder-grade; the shipped track is
  authored or generated at the author's choice under the settled
  music direction (call V.2, answered 2026-12-08: "Bitter" is
  the reference). Done when: the hub plays its track with the
  settled loop discipline.
- [ ] **3.05 Biome 1 ambience subject** — CORE. The base
  dungeon's ambience loop as a standalone subject keyed to the
  biome slot. (The dungeon *track* is "Bitter" — entry V.1.)
  Done when: biome-1 floors play it.

## Step 4 (core) — Behaviour-bearing types (roadmap 5.4)

### The core enemy roster — the demo's 12 types

Each entry: an `enemy` subject — tunables starting from the
demo's code constants (hp/dmg/spd/range/def per type), an authored
behaviour block in its settled role, and a **full 8-direction
frame set: idle, idle_combat, walk, flee, attack, death** (the
demo shipped idle only; the death animation is required content —
an enemy subject without it is incomplete). The demo's idle set
is the visual baseline. Done when: the subject exports, spawns
from its biome floor pool in game, fights under its behaviour
block, and its death animation plays.

- [ ] **4.01 Slime** — CORE.
- [ ] **4.02 Goblin** — CORE.
- [ ] **4.03 Orc** — CORE.
- [ ] **4.04 Skeleton** — CORE.
- [ ] **4.05 Bat** — CORE.
- [ ] **4.06 Spider** — CORE.
- [ ] **4.07 Archer** — CORE.
- [ ] **4.08 Shaman** — CORE.
- [ ] **4.09 Imp** — CORE.
- [ ] **4.10 Wolf** — CORE.
- [ ] **4.11 Beetle** — CORE.
- [ ] **4.12 Wisp** — CORE.

### Guardians + Gate Master — biome 1

- [ ] **4.24 Guardians, biome 1 pool** — CORE. Subjects: one
  `sub-boss` subject per biome-1 roster type used as a guardian —
  promotion-with-a-twist (boss-stat promotion plus one
  guardian-only behaviour variant), poise as a named tunable.
  Done when: every biome-1 floor's guardian is one of these
  subjects and the floor's stairs stay locked until it dies.
- [ ] **4.26 Gate Master, biome 1** — CORE. Subjects: one fully
  authored `boss` subject — own art at boss scale, own behaviour
  block, one phase shift or signature mechanic, poise tunable.
  Done when: the biome-1 Gate Master fight plays end-to-end at
  floor 5 and its boss chest drops the guaranteed equipment +
  one Artifact.

### The NPC cast — the demo's three, carried and grown

Each entry: an `npc` subject (sprite set + talk pool through the
loc layer). The cast's lines are wording-referenced against the
demo's tables (entry 7.01), never table-migrated.

- [ ] **4.32 Ikael, guild receptionist** — CORE. The natural
  first subject of this step: her settled personality notes
  (bluntly macabre, unfiltered, disinterested outside her own
  little world, laughs "Kek.") are carried into her subject
  record's data/personality notes. Her design carries from the
  demo receptionist. Done when: Ikael stands at reception, her
  talk pool presents through the dialogue runtime, and the
  dumpster-intro scene's casting holds.
- [ ] **4.33 The vendor** — CORE. Done when: the vendor staffs
  the stall (entry 1.32) and sells from the export's gear.
- [ ] **4.34 The ghost shopkeep** — CORE. The depths' voice.
  Done when: the ghost shop (max one per floor) opens with the
  shopkeep in the dungeon.

### Quest referents — the spine fill

- [ ] **4.35 Quest pools — biome-1 referents** — CORE.
  Implement: the quest generator's ten pools
  (`data/sets/quest_tuning.json`) filled with biome-1 subjects
  from this step's export (enemies, resources, guardians, items).
  Done when: the notice board offers rolled quests whose every
  referent resolves to an exported subject, and a rolled quest
  completes in game. The full-scope fill of each pool is §4.36–
  4.45 (Tier 2).

## Step 5 (core) — Characters + customization (roadmap 5.5)

The two locked body types, restyled to match the fidelity lock
as closely as possible — recognizably the same characters. Per
Vira's standing instruction, the female character's feminine
figure, movement, and booty are preserved through the restyle.
Frame counts are the demo census per body: **walk 64, transitions
48, idle 8, attacks 18, specials 18 = 156**.

- [ ] **5.01 The restyled bible sheets** — CORE. Subjects: the
  locked female/male bible sheets regenerated at the fidelity
  lock (the carried-over bibles in `reference/bibles/` are the
  identity reference). Done when: both sheets exist as the
  generation reference every frame entry below is checked
  against.

Female body:

- [ ] **5.02 Walk set (64 frames)** — CORE.
- [ ] **5.03 Walk↔idle transitions (48 frames)** — CORE.
- [ ] **5.04 Idle set (8 frames)** — CORE.
- [ ] **5.05 Attack sets (18 frames: the demo's 3 weapons × 6)** — CORE. Each of the new game's weapon types owes its set on
  the same terms as its subjects land (Step 2).
- [ ] **5.06 Special sets (18 frames)** — CORE.

Male body:

- [ ] **5.07 Walk set (64 frames)** — CORE.
- [ ] **5.08 Walk↔idle transitions (48 frames)** — CORE.
- [ ] **5.09 Idle set (8 frames)** — CORE.
- [ ] **5.10 Attack sets (18 frames: the demo's 3 weapons × 6)** — CORE. Same terms as 5.05.
- [ ] **5.11 Special sets (18 frames)** — CORE.

The named-but-absent sets — named in the demo's clip list, never
drawn; net-new generation for both bodies:

- [ ] **5.12 Female — gather_mine set** — CORE.
- [ ] **5.13 Female — gather_wood set** — CORE.
- [ ] **5.14 Female — hurt set** — CORE.
- [ ] **5.15 Female — death set** — CORE.
- [ ] **5.16 Male — gather_mine set** — CORE.
- [ ] **5.17 Male — gather_wood set** — CORE.
- [ ] **5.18 Male — hurt set** — CORE.
- [ ] **5.19 Male — death set** — CORE.

Each frame-set entry is done when: the set generates through DD
on the character pipeline, exports, and plays in game on the
restyled body.

### Dispel's seppuku animation set — the named must-have

Recorded verbatim in substance from the roadmap's named entries
(Vira, 2026-12-07): the animations for Dispel must be in place
for this version of the game — generated through DepthDriver
with the rest of the game's animation content (alongside enemy
walk+attack animations), as a named, tracked checklist entry.

- [ ] **5.20 Dispel set — female body** — CORE.
- [ ] **5.21 Dispel set — male body** — CORE.

Each done when: Dispelling in game plays the set on that body,
end to end, and the run resolves under the stakes rules.

- [ ] **5.22 HUD portraits, both bodies** — CORE. Subjects: the
  female/male HUD portraits (of the demo hud bucket's 5 files)
  regenerated at the fidelity lock. Done when: the HUD and
  roster screens show them.

## Step 6 (core) — VFX + projectiles, the combat-critical set

- [ ] **6.01 Arrow projectile** — CORE. Subjects: the `projectile`
  for the longbow/shortbow (and the archer's shot). Done when:
  bow attacks fly it in game.
- [ ] **6.02 Magic bolt projectile** — CORE. Subjects: the
  greatstaff/wand bolt. Done when: staff/wand attacks cast it.
- [ ] **6.03 Enemy projectiles** — CORE. Subjects: the ranged
  core types' shots (shaman, wisp) beyond the archer's arrow.
  Done when: every ranged core type's attack has its projectile.
- [ ] **6.04 Combat impact set** — CORE. Subjects: hit sparks,
  impact crack, and the hit-stop dressing beyond the seed set
  (entry 1.43). Done when: hits read in game at the settled feel
  pillars.

## Step 7 (core) — Story + text

- [ ] **7.01 Carried lines, verified against the reference** — CORE. Implement: the locked flavour and carried lines (the
  recap lines, the floor-1 line, "Dispel") verified line-by-line
  against the demo's 823-msgid table — **wording reference only;
  the demo's tables are not migrated** (the new game's tables are
  live and machine-drafted). Done when: every carried line in the
  shipped tables matches its settled wording.
- [ ] **7.05 Mystery planting — Ikael's lines** — CORE. The
  0.1.0 planting set's dialogue beats (issue #127; the set is
  recorded in design/world/story-and-dialogue.md). Rides entry
  4.32's `npc` subject: Ikael's talk pool, authored in
  DepthDriver and carried into the string tables by the ingest,
  must include — beyond her carried pool at large — the
  once-line and two planting lines, wording sourced from the
  demo receptionist's pool on entry 7.01's terms (reference
  only): the once-line (the first Talk ever) from the demo's
  `talk.receptionist.01`; the crystal's origin planted by the
  line from `talk.receptionist.03` ("The crystal just randomly
  appeared one day"); the living dungeon planted by the line
  from `talk.receptionist.09` (the dungeon changes every time
  someone enters; "almost makes it feel like it's alive"). The
  lines ask and hint only — no answers are authored (the canon
  rule). Done when: Ikael's exported subject carries the three
  lines, the ingest has carried their wording into the string
  tables, and a first hub Talk presents the once-line with the
  two planting lines in her rotation.

---

# Tier 2 — Bonus Work

Everything beyond the core, in the settled simplest-first order.
Taken up as the core completes.

## Step 1 (bonus) — Props, the remainder + remaining UI batches

Each prop entry on the same terms as §1.01–1.14: subject
`decoration: <name>` at the fidelity lock, demo png as reference,
done when it exports and renders where placed.

- [ ] **1.15 Banner** — BONUS.
- [ ] **1.16 Barrel** — BONUS.
- [ ] **1.17 Coins** — BONUS.
- [ ] **1.18 Crack wall** — BONUS.
- [ ] **1.19 Fence** — BONUS.
- [ ] **1.20 HP orb** — BONUS.
- [ ] **1.21 Mana orb** — BONUS.
- [ ] **1.22 Ore** — BONUS. Dressing form; gatherable families
  are Step 2 resource subjects.
- [ ] **1.23 Plate** — BONUS.
- [ ] **1.24 Pot** — BONUS.
- [ ] **1.25 Sign** — BONUS. Text-free.
- [ ] **1.26 Tree** — BONUS.
- [ ] **1.27 Torch bracket** — BONUS. The demo's bible sheet is
  the reference.
- [ ] **1.28 Sort crate** — BONUS. The one prop the demo kept
  outside `assets/sprites/props/`.
- [ ] **1.38 Tutorial art (10 files)** — BONUS. Text-free;
  tutorial text is loc-layer content.
- [ ] **1.39 Posters (3 files)** — BONUS. Text-free.
- [ ] **1.40 Journal art (the journal bucket minus the font)** — BONUS. The demo's ink font does not carry (M.2 ruling); journal
  art regenerates without it.

## Step 2 (bonus) — Uniques, grown pools, Sky Palace resources, silent cues

- [ ] **2.19 Named uniques — milestone-boss sourced** — BONUS.
  Authored equipment subjects (fixed identity: name, art,
  authored affix character) sourced from the floor 25/50/75
  bosses.
- [ ] **2.20 Named uniques — final-boss sourced** — BONUS. The
  floor-100 boss's uniques, at the top of the ladder.
- [ ] **2.21 Named uniques — Gate-Master sourced** — BONUS. "The
  Gate Master's own axe" is the shape: a named piece per Gate
  Master (both biomes).
- [ ] **2.22 Top-end gear sets** — BONUS. Named sets of equipment
  subjects authored as content at the top of the ladder,
  progressed by reforge and augment — distinct from the demo's 8
  artifact sets (§2.01–2.08).
- [ ] **2.24 Trait pools — the grown size** — BONUS. The pools
  grown beyond the demo's 13-affix list per the items doc: the
  tool pool at ~6, more traits drawing on Diablo and Borderlands
  as reference families. Done when: the grown pools are final
  gamewide data and the roll tests exercise every member.
- [ ] **2.30 Sky Palace — mining family** — BONUS. Same terms as
  §2.26–2.29, for the Sky Palace subject.
- [ ] **2.31 Sky Palace — woodcutting family** — BONUS.
- [ ] **2.32 Sky Palace — fishing family** — BONUS.
- [ ] **2.33 Sky Palace — foraging family** — BONUS.
- [ ] **2.39 The 6 specified-but-silent events** — BONUS. The
  events the cue spec names with no demo sound: their spec rows
  entered the cue table with M.1/M.2 (they migrated as spec);
  generation lands here. Done when: each event resolves to an
  approved cue and plays in game.

## Step 3 (bonus) — The Sky Palace + its music

- [ ] **3.02 The Sky Palace (biome 20)** — BONUS. The named
  entry, recorded verbatim in substance from the roadmap (Vira,
  2026-12-07): the designated test of agentic creation from
  vague input driven through DepthDriver — the whole authoring
  input is essentially "sky palace," and its creation through
  DepthDriver during this phase exercises the pipeline
  end-to-end. Detail beyond the name is deliberately unspecified
  until that work runs. Subjects: one `biome` subject (floor
  sheet, wall sheet, prop/accent set, palette, generation
  parameters, floor pools, trap set) created agentically along
  the settled ornate/diversity gradient's far end. Done when:
  floors 96–100 generate from the subject and play, and the
  creation is written up as the pipeline's end-to-end proof.
- [ ] **3.06 Sky Palace music + ambience subjects** — BONUS.
  Standalone subjects keyed to the Sky Palace slot, under the
  settled music direction (call V.2, answered 2026-12-08:
  author's choice, "Bitter" as the reference). Done when: Sky
  Palace floors play them.

## Step 4 (bonus) — The band build-out, Sky Palace bosses, full quest registry

### New enemy types by band — 3–5 per band

Each entry: 3–5 new `enemy` types authored whole (subject,
tunables, behaviour block in a settled role, full frame set on
the §4.01 terms — idle, idle_combat, walk, flee, attack, death).
Role coverage holds per band and every floor pool keeps ≥5
types. Together with the core 12, the roster lands at 21–27
authored types.

- [ ] **4.13 Band 26–50 — 3–5 new types** — BONUS.
- [ ] **4.14 Band 51–75 — 3–5 new types** — BONUS.
- [ ] **4.15 Band 76–100 — 3–5 new types** — BONUS.

### Signature mechanics — one rule-changing mechanic per band

- [ ] **4.16 Band 1–25 signature mechanic** — BONUS. The
  mechanic authored as content (its carrier subjects' behaviour
  blocks + its Step 6 effects).
- [ ] **4.17 Band 26–50 signature mechanic** — BONUS.
- [ ] **4.18 Band 51–75 signature mechanic** — BONUS.
- [ ] **4.19 Band 76–100 signature mechanic** — BONUS.

### Named enemies — the settled variant system, per band

Each entry: the band's named enemies authored in DD — a
behaviour variant + an authored name + a size bump (draw scale
and hit footprint authored together) + a drop bonus — under the
band's appearance budget and the never-a-guardian rule.

- [ ] **4.20 Named enemies, band 1–25** — BONUS.
- [ ] **4.21 Named enemies, band 26–50** — BONUS.
- [ ] **4.22 Named enemies, band 51–75** — BONUS.
- [ ] **4.23 Named enemies, band 76–100** — BONUS.

### Sky Palace bosses

- [ ] **4.25 Guardians, Sky Palace pool** — BONUS. Same terms as
  4.24, over the Sky Palace roster.
- [ ] **4.27 Gate Master, Sky Palace** — BONUS. Same terms as
  4.26: fully authored, at floor 100's biome gate — its own phase
  shift or signature mechanic.

### The milestone bosses — fully authored set-pieces

Each entry: a fully authored `boss` subject — unique art, unique
behaviour block, multi-phase fight, poise tunable. Never variants
of anything.

- [ ] **4.28 The floor-25 boss** — BONUS.
- [ ] **4.29 The floor-50 boss** — BONUS.
- [ ] **4.30 The floor-75 boss** — BONUS.
- [ ] **4.31 The floor-100 big bad** — BONUS.

### Quest pools — the full-scope fill, one entry per pool

Each entry: the pool in `data/sets/quest_tuning.json` filled over
**all** subjects of both biomes (the core fill is 4.35); done
when every referent the generator can roll for that pool
resolves to an exported subject and the suite's pool checks
pass.

- [ ] **4.36 Pool: base_targets** — BONUS.
- [ ] **4.37 Pool: catch_resources** — BONUS.
- [ ] **4.38 Pool: cull_targets** — BONUS.
- [ ] **4.39 Pool: delivery_items** — BONUS.
- [ ] **4.40 Pool: extract_resources** — BONUS.
- [ ] **4.41 Pool: fetch_items** — BONUS.
- [ ] **4.42 Pool: gather_resources** — BONUS.
- [ ] **4.43 Pool: guardian_targets** — BONUS.
- [ ] **4.44 Pool: named_targets** — BONUS.
- [ ] **4.45 Pool: recipe_rewards** — BONUS.

## Step 5 (bonus) — Customization beyond the locked bodies

Customization pieces are the variant-spread working rule's
home case (see How an entry is worked): each piece generates
as a spread of variants in one pass, and the picked variants
are the option set a character record chooses among.

- [ ] **5.23 Customization piece subjects** — BONUS. Subjects:
  the `customization` pieces for the settled creation axes (few
  axes, fully realized; body type + the small layered appearance
  axes as DD subjects), feeding the full Phase 9 capstone.
  Done when: a created character's record (subject ids + choices)
  re-derives an appearance using pieces beyond the locked bodies.

## Step 6 (bonus) — VFX + projectiles, the rest of the category

- [ ] **6.05 Special-attack projectiles, per configuration** — BONUS. Subjects: the projectile dressing for each starting
  configuration's specials (Step 2's subjects). Done when: every
  special that fires a projectile fires its own.
- [ ] **6.06 Signature-mechanic effects — band 1–25** — BONUS.
  The effect set for entry 4.16's mechanic.
- [ ] **6.07 Signature-mechanic effects — band 26–50** — BONUS.
  For 4.17.
- [ ] **6.08 Signature-mechanic effects — band 51–75** — BONUS.
  For 4.18.
- [ ] **6.09 Signature-mechanic effects — band 76–100** — BONUS.
  For 4.19.
- [ ] **6.10 Telegraph + Adrenaline Rush artistic rework** — BONUS. The combat-feel rework the combat doc settles: enemy
  telegraph dressing and the Adrenaline Rush effect set,
  reworked as `vfx` subjects. Done when: telegraphs read at the
  settled readability law in game.
- [ ] **6.11 Baked light/wear pair** — BONUS. The demo's 2 baked
  pngs (ground_wear, hub_light) resolved under the Phase 7
  lighting evaluation — regenerated as subjects or retired by
  its verdict. Done when: the evaluation's answer is implemented
  either way.

## Step 7 (bonus) — Scenes + lore

- [ ] **7.02 The post-character-creation cinematic** — BONUS.
  Subjects: a `story-scene` subject — the new character caught
  gathering bread from the dumpster by Ikael; purpose-made art
  distinct from in-game rendering; skippable, once per character.
  Done when: creation flows into the scene and the scene into the
  hub.
- [ ] **7.03 The dungeon-entry pass-out scene** — BONUS.
  Subjects: a `story-scene` subject, in-game rendered, recurring
  and skippable (auto-disables after 3 consecutive rapid skips;
  settings toggle exists). Done when: entering the dungeon plays
  it under those rules.
- [ ] **7.04 Lore subjects** — BONUS. Subjects: `lore` records
  for the settled mystery questions (the crystal's origin, the
  living dungeon, floor 100's identity, death and return, the
  guild/lord arrangement, the Extraction Gates) — recorded **as
  questions**; no worker invents answers. Done when: the lore
  the shipped scenes and dialogue reference resolves to records.

---

## §V — Vira-owned entries

Not tiered: these gate other entries and only Vira can close
them.

- [x] **V.1 The "Bitter" audio file** — **ANSWERED (Vira,
  2026-12-08).** The file was located in the frozen demo
  (`assets/audio/music_dungeon.mp3` — the demo's music doc
  names it as "Bitter"; the 4.2 s wav beside it is a stub, not
  the piece) and carried into this repo at `assets/audio/`,
  byte-identical (SHA-256
  `46a0dddd1477db5bc40e23f30aa7afa96f1c91b12efb507f5410bd142c14ad30`,
  verified at carry), with its credit line ("Bitter —
  ViraXVespa", title screen and pause menu) and loop rules
  (offset 15.52 s; loop point the 1st beat of the 10th measure;
  first play from the beginning, intro included) recorded
  beside it. What remains is not Vira's: authoring the
  DepthDriver dungeon music subject from the carried file is
  Step 3 work. Gates: the biome music slots (§3.05's track
  layer, 3.06's direction) — gate lifted.
- [x] **V.2 Music direction for the generated tracks** —
  **ANSWERED (Vira, 2026-12-08): "The dungeon's music is
  Bitter. Use whatever anywhere else and Bitter as a
  reference."** The dungeon track is "Bitter"; every other
  track and ambience is the author's choice, with "Bitter" as
  the reference. Settled in `design/content/audio.md`. Gates:
  3.04, 3.06 — gate lifted.
- [x] **V.3 Armor: paperdoll overlays vs stats-only** —
  **ANSWERED (Vira, 2026-12-08): "Armor is visual overlays."**
  Armor pieces are authored as visual overlay content worn on
  the character, not stats-only records — each armor subject
  owes its paperdoll overlay pieces alongside its stats.
  Gates (now open): 2.16–2.18.
- [x] **V.4 Per-content fidelity references** — **ANSWERED
  as a gate (Vira, 2026-12-08): "Those locks shouldn't be
  required to start work. They're open slots you can fill in
  as you work."** Roadmap 10.1's per-content studio references
  are open slots, filled in during the work — not a
  requirement on starting generation. Generation starts on the
  approved game-wide style lock as the baseline; a filled slot
  becomes that content's yardstick from when it exists. Gates:
  nothing — no entry waits on a per-content lock.

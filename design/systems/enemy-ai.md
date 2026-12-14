# Enemy AI

Status: not started.

Enemy behaviour: roles, guardians, and named monsters at full-game
scale. Settled stance: **port with rework** — the demo's behaviour
contracts (telegraphs, aggro, the flee event, the spawn ecology)
carry as contracts; what is new is the variety strategy that
replaces palette/stat swaps, the boss behaviour grammar, and
behaviour driven by DepthDriver subject data. (Enemy *content* —
subjects, art, stats — is designed in
`design/content/enemies-and-npcs.md`; this doc is behaviour.)

## Settled: behaviour is primitives in code, blocks in subjects

Decided (Vira, 2026-12-07, enemies talk-through):

- **Enemy behaviour is a library of primitives in code, composed
  per enemy by data.** The primitives are shared, parameterized
  behaviours — chase-with-leash, hunt-last-seen,
  flee-for-reinforcements, kite-at-range, hold-and-cast, lunge,
  volley, and their kin — built on the movement floor the demo
  proved: clean steering, separation, and stuck-handling under
  the orthographic camera.
- **Each enemy subject carries a behaviour block** (authored in
  DepthDriver, under the subject-attachment rule,
  `design/architecture.md` §3): which primitives it uses, its
  telegraph profile, and its tunables. The block's content side
  is specified in `design/content/enemies-and-npcs.md`; the
  behaviour engine that runs the primitives is codemap row
  CM-systems-enemy-ai.
- **New types cost data and art, not code.** A new enemy is a new
  subject with a behaviour block composed from existing
  primitives. **New primitives are the deliberate, rare code
  additions** — each one is a design decision, not an accident of
  authoring a type.
- **Tunables stay named tunables** (leash range, hunt duration,
  pressure timers, and the rest), as in the demo — the
  state-packet surface (`design/systems/state-packets.md`) and
  tuning passes reach behaviour through them, never through
  unnamed constants.
- **The demo's three-file enemy definition is ditched,
  explicitly.** A type's truth split across a roster file, a
  balance file (the one source of hp, overriding the roster row),
  and a hardcoded sprite path is exactly what the subject model
  exists to kill. One subject is one enemy's full content set;
  the split is not ported, even as an interim.

## Settled: the telegraph law carries

Decided (Vira, 2026-12-07, enemies talk-through) — the enemy half
of the feel pillars settled in `design/systems/combat.md`:

- **Every enemy attack has a clear, readable wind-up, and all
  telegraphs respect line-of-sight.** The law, per attack family:
  - Melee (Bruiser/Tank): visible wind-up pose → lunge;
    **direction locks at the start of the wind-up**.
  - Ranged: visible draw/charge pose → projectile; **direction
    locks on draw**.
  - Mage/other: visible charge/cast pose → readable area or
    projectile; **direction or target locks at the start of the
    telegraph**.
- The contract underneath does not change while the presentation
  does: combat already owes telegraphs an *artistic* rework, and
  that rework is presentation-side. Because hits register against
  opaque texels, the telegraph pose must stay readable **as a
  silhouette** — the content side of that rule is in
  `design/content/enemies-and-npcs.md`.

## Settled: aggro, hunt, and leash are one contract

Decided (Vira, 2026-12-07, enemies talk-through):

- **Aggro is line-of-sight-gated.** An enemy needs line-of-sight
  to begin chasing or attacking.
- **On losing line-of-sight, an enemy hunts the last-seen
  position** briefly, then returns to idle or its post.
- **The leash drops pursuit when the player exceeds the leash
  range, even with line-of-sight retained** — so an overwhelmed
  player can always break off and flee combat instead of being
  chased forever. At 100 floors, where a bad pull deep in a biome
  is costlier than in the demo's cycle, this flee-guarantee is a
  fairness pillar, not a tuning detail.
- Leash range, hunt duration, and the re-aggro rules are
  tunables carried in the behaviour block.

## Settled: six roles

Decided (Vira, 2026-12-07, enemies talk-through). The demo's four
roles were explicitly "suggested starting roles, not a closed
roster"; the full game's roster is **six**:

- **Bruiser** — melee; lunges and stays in the fight.
- **Tank** — durable melee; screens what stands behind it.
- **Ranged** — attacks at distance with projectiles.
- **Mage** — casts readable areas and projectiles.
- **Support** — buffs, heals, and summons for its pack. A support
  in a pack creates a priority target, which is the readability
  the role exists for. **Summoner is not a seventh role**:
  summoning is a primitive in Support's set.
- **Skirmisher** — fast, low-commitment, dash-in/dash-out;
  distinct from the Bruiser's lunge-and-stay, and the natural
  carrier of the flee event below.

Role is a field on the enemy subject
(`design/content/enemies-and-npcs.md`). The demo's process rule —
that a new role was never an implementer's choice — does not
carry as process; the roster above is settled in advance, by
bands (below). What carries is the constraint underneath it:
**any future role must keep combat readable and meet the
floor-variety rules**, as a design criterion.

## Settled: variety is a layered stack

Decided (Vira, 2026-12-07, enemies talk-through):

- **Palette swaps and stat swaps are retired as a variety
  mechanism.** They were the demo's perceived-variety answer, and
  they do not survive: a recolour is not new content. Palette
  variation survives only as **art dressing within a biome's
  identity** — a biome's palette is part of its look, never the
  mechanism that pretends a deeper enemy is a new enemy.
- **Layer 1 — biome rosters.** Each biome draws its floor pools
  from a biome-flavoured subset of the type roster. Variety is
  first *geographical*: a new biome feels new because its mix is
  new, before any single enemy is.
- **Layer 2 — behaviour variants per type.** Each type carries
  **1–3 named behaviour variants in its subject data** — attack
  pattern and movement deltas that change the *fight*, not just
  the numbers. This is the direct replacement for stat swaps,
  and it is cheap under the architecture above: a variant is a
  different behaviour block on the same art.
- **Layer 3 — one signature mechanic per band.** Each 25-floor
  band carries **one rule-changing signature mechanic**, borne
  by a minority of that band's enemies. The *principle* is
  settled here; the specific mechanics are per-band design,
  settled when each band's content is designed — this doc does
  not invent the list.

## Settled: the roster grows by bands

Decided (Vira, 2026-12-07, enemies talk-through):

- **The demo's core 12 types, re-authored as subjects, are the
  floors 1–25 backbone** — slime, goblin, orc, skeleton, bat,
  spider, wolf, beetle, archer, wisp, shaman, imp — where the
  game teaches its combat grammar.
- **Each 25-floor band adds 3–5 genuinely new types**, aligned
  with the boss additions those floors already carry
  (`design/systems/dungeon-generation.md`), plus new behaviour
  variants of earlier types. A band boundary is a content event
  the player can feel.
- **Retire nothing.** Deep bands remix early types at higher
  behaviour-variant tiers rather than replacing the roster;
  recognition is an asset in a 100-floor game.
- **The demo's floor rule stays: at least 5 types in every
  floor's pool.** **Role coverage is specified per band, not per
  floor** — every band's pools collectively field all six roles,
  so build counters stay relevant all game. **Per-floor role
  quotas were considered and not adopted**: they would
  over-constrain generation for little gain.
- The growth is sized by content cost — every type is a
  DepthDriver subject with art at its draw scale; the cost
  framing is in `design/content/enemies-and-npcs.md`.

## Settled: the spawn ecology is one system

Decided (Vira, 2026-12-07, enemies talk-through):

- **Room packs, hall travellers, ambushes, pressure waves, and
  enemy bases are one placement ecology with one shared
  discipline**, not five features. The placement roster itself —
  where each kind goes — is carried by
  `design/systems/dungeon-generation.md`; this doc owns the
  behaviour contract each kind runs under:
  - **Room packs** fill normal combat rooms; streaming activates
    enemy jobs at a capped rate, keeping counts inside budget.
  - **Hall travellers** are spaced along long corridor runs and
    **skipped on ambush cells** — ambushes stay the surprise.
  - **Ambushes** anchor on hallway cells outside rooms, spaced
    and **capped per floor**; ambush kills grant XP, which is
    why the cap is hard.
  - **Pressure waves**: if the player idles too long outside a
    safe room, or stops revealing new map for a tunable
    duration, extra enemies spawn around the player. The purpose
    and the cap belong together — the dungeon stays reactive to
    camping without becoming an infinite XP farm — so the
    per-floor wave cap is part of the same rule, not a separate
    balance lever.
  - **Enemy bases** are guarded rooms (composition below),
    intended to be challenging unless the player is
    over-levelled for the floor.
- **Everything is capped, everything that grants XP is
  budgeted, and safe rooms are always enemy-free** — the
  guarantee binds every spawn kind above, pressure included.

## Settled: pack templates compose encounters

Decided (Vira, 2026-12-07, enemies talk-through):

- **Encounters are composed from pack templates**: named
  compositions with **role slots**, filled from the floor's pool
  at generation — a Tank screening a Mage, ranged pairs
  cross-firing a doorway, a Skirmisher deliberately included so
  the flee-and-reinforcements threat is live.
- **Enemy bases are the first consumer**: a base guarded by a
  template reads as designed; a base guarded by a random pile
  reads as a pile.
- Composition is a variety axis independent of roster size —
  authored-feeling fights emerge from the roster the game
  already has.

## Settled: the flee event, at campaign scale

Decided (Vira, 2026-12-07, enemies talk-through):

- **The flee-for-reinforcements event carries.** After its group
  has taken sufficient damage, the **fastest enemy in the
  encounter** flashes a "!" overhead, gains a small speed boost,
  and flees to spawn reinforcements. The "!" is the only
  telegraph required. It turns a won fight into a decision:
  kill the runner, or face what it brings back.
- **Spawn placement law for reinforcements** (and ambush and
  pressure spawns): BFS over generation's baked walkable floor;
  spawns appear **in the connected hallway the player is
  standing in** — never in an adjacent hall cut off by a wall,
  never in closed void.
- **The tuning shape stays per-floor** (the demo's shape: an
  average of ~2 flee events per floor on a full clear). It is
  not re-based per run.
- **Reinforcements never arrive during a boss fight.** Boss
  rooms are sealed encounters by the door ritual below.
- **A fled enemy's pending reinforcements are floor state the
  run save carries** — runs persist and resume
  (`design/systems/save.md`), so a floor left mid-flee resumes
  with the reinforcement still owed. This is a dependency on
  the save design, recorded here so neither side discovers it
  in implementation.

## Settled: the boss behaviour grammar

Decided (Vira, 2026-12-07, enemies talk-through). Placement —
which floors carry which bosses — is settled in
`design/systems/dungeon-generation.md`; this is the behaviour
ladder on top of it:

- **Guardians (every floor): no phases.** A guardian fight is
  the floor's exam in a single, readable form.
- **Gate Masters (biome ends): one phase shift or one signature
  mechanic each** — a step up in kind, not just stats, so a
  biome's last floor reads as its capstone.
- **The 25-floor additions and the floor-100 big bad: fully
  authored, multi-phase, unique.** There are only five of them;
  this is where the behaviour budget is spent.
- **Floor-sharing is separate rooms, sequential — never
  simultaneous.** On floors 25, 50, 75, and 100 the additional
  boss gets its own boss room and is fought in sequence with
  the floor's guardian / Gate Master, never alongside it:
  simultaneous bosses would break the telegraph readability
  the whole combat system rests on.
- **Bosses are not required to be melee** — ranged, mage, mixed,
  or other readable styles are all allowed — and **unique
  telegraphs are encouraged** at every tier. Tank is a template,
  not a required boss shape.

## Settled: the boss ritual and boss poise

Decided (Vira, 2026-12-07, enemies talk-through):

- **The encounter ritual around the fight carries, and every
  boss tier inherits it deliberately**: PREPARE boss doors, the
  boss room far from spawn, stairs locked until the boss falls,
  and the guaranteed-gear-plus-Artifact chest on death (the
  run-structure rules themselves are settled in
  `design/systems/dungeon-generation.md`). Bosses arrive as
  stream jobs, as the demo's guardian did.
- **Boss poise is a named, per-boss tunable.** Bosses are valid
  targets for weapon-side special rules — the demo's precedent
  is the great axe's Slam stagger landing shorter against
  guardians and the Gate Master — and the general form of that
  precedent is stagger/poise resistance carried as a tunable on
  the boss's subject, not a one-off note inside a weapon.

## Settled: named enemies are DepthDriver-driven

Decided (Vira, 2026-12-07, enemies talk-through):

- **Named enemies are reworked to be driven through
  DepthDriver.** The demo generated them at runtime — a
  slightly larger variant of a normal type, a name rolled from
  syllable arrays, a few stronger attack variants. In the full
  game a named enemy is **authored content**: one variant
  system, where a named enemy is **a behaviour variant + a name
  + a size bump + a drop bonus**, carried in DepthDriver like
  every other enemy (content side:
  `design/content/enemies-and-npcs.md`).
- **Appearances are budgeted per band**, not rolled at the
  demo's flat every-few-floors rate — a finite descent can plan
  where its named enemies live.
- **Named enemies are never guardians.** Guardians are authored
  subjects on their own rule (below); a named guardian would
  blur both systems.
- **The "vanquish" quest lock carries**: while a quest to
  vanquish a specific named enemy is active, that exact named
  enemy is the only named enemy that can appear until the quest
  completes. Named enemies are load-bearing for that quest
  pattern — if the quests design
  (`design/systems/quests.md`) changes the pattern's shape,
  this budget is revisited with it.

## Settled: death and the enemy drop table

Decided (Vira, 2026-12-07, enemies talk-through):

- **Death is: authored death animation → drops → clean
  despawn.** Enemies get proper authored death animations — an
  upgrade of the demo's minimal death presentation, not a
  carry of it. The animation is required content on the subject
  (`design/content/enemies-and-npcs.md`); no lingering corpses
  are required.
- **The enemy drop table is one designed whole.** Per-kill
  independent rolls for walk-over pickups, as in the demo — a
  kill can drop nothing — with gold and Soulshards on top
  (Soulshards are the enemy-dropped currency the economy spends
  on guild upgrades; `design/systems/economy.md` owns the
  currency, this doc owns that enemies are its source).
  **Bosses always drop gold**, and the boss chest lands on top
  of normal drops.
- **HP orbs and potion recharge coexist.** Potions are
  charge-based, refilled by recharge pickups dropped by
  enemies and destructibles (the potion model itself is
  Alchemy's, `design/systems/skills/alchemy.md`). The audit's
  proposal to *replace* HP orbs with potion recharge was
  **considered and not adopted**: both channels live, with
  **potion recharge much rarer than HP orbs** — the orb is the
  common drip, the recharge is the prize.
- **Mana orbs stay** — mana has no other in-run refill channel.
- **Boss kills guarantee a potion recharge**, funding the next
  floor's opening.
- **Pressure and ambush kills roll recharge at a reduced
  rate** — an anti-camping system that also fed the player the
  rarest drop at full rate would undercut itself, mirroring why
  their XP is capped.
- **Count-based potion assumptions are ditched** anywhere in
  enemy drop design: no demo-derived reasoning that treats
  healing as vendor-bought potion counts survives next to the
  charge model.
- The recharge economy has two halves — enemy drops here,
  destructible drops on the dungeon/interactables side — and
  **the two halves are designed against one shared budget**
  with the economy and progression docs, so neither side sets
  its rates in isolation.

## Settled: traps — the enemy-side contract

Decided (Vira, 2026-12-07, enemies talk-through). Trap *sets*
are per-biome content and trap *placement* belongs to
`design/systems/dungeon-generation.md`; a trap is a hazard that
attacks the player, so its fairness contract lives here:

- **Traps obey the same readability law as enemy attacks**: a
  visible tell before they can hurt you — a plate, a nozzle, a
  rune that arms — never invisible instant damage. The game's
  combat identity is "you can see what is about to happen";
  traps are not an exception.
- **Enemies trigger the biome's traps, and can be knocked into
  them.** Traps are a combat verb, not decoration, and this is
  what rewards the knockback pillar.
- **Trap kills credit the player in full**: XP and drops at the
  normal table. Any lesser credit would punish exactly the
  lure-and-knockback play the rule above invites.
- **Traps never appear in safe rooms** — the shared guarantee,
  stated here once as well as on the placement side.

## Settled: scaling shapes — numbers deferred

Decided (Vira, 2026-12-07, enemies talk-through; the deferral
itself is the combat talk-through's). Enemy-side scaling **math
is deferred to implementation**; what this doc settles is the
shapes the math must satisfy, so "deferred" does not silently
become "dropped":

- **The one-shot guard, as intent.** Rank falloff is shallow: a
  player a few levels above an enemy must not one-shot it; a
  player a few levels below must still take real hits; packs
  take more than one swing.
- **Two combat-level axes, kept separate.** The demo walked an
  enemy's combat level from its spawn travel distance *within*
  a floor, on floors that were structurally identical. The full
  game has two axes the demo conflated — **distance within a
  floor** and **depth across the game** (biome bands, the
  descent's own progression) — and the deferred math must
  reconcile both, not inherit the conflation.
- **The per-floor XP budget shape is kept**: a defined budget
  of room kills plus capped ambushes plus capped pressure
  waves, sized so clearing a floor's budgeted enemies lands a
  player near that floor's target — level-ups prepare the
  player for the next stretch of the same floor, not delete it.
  (How earned XP resolves at run end is progression's,
  `design/systems/progression.md`; this doc owns that the
  budget exists and what composes it.)
- **Boss threat is a relationship, not a number**: a guardian
  is expressed as roughly so-many floors of threat relative to
  its own floor, and the tiers above it step up from there. The
  relationship is design; the numbers are implementation's.

## Settled: NPCs are fixtures — for now

Decided (Vira, 2026-12-07, enemies talk-through):

- **NPCs are fixtures, as in the demo**: placed, talked to,
  running their shop or hub function — presentation plus
  function, no wandering, schedules, or behaviour system of
  their own. Enemy AI does not grow a second AI system for
  them. Their content side — the npc subject, the carried cast,
  the dialogue they hang off — is in
  `design/content/enemies-and-npcs.md` and
  `design/world/story-and-dialogue.md`.
- **This is a "for now", not a prohibition.** Vira explicitly
  leaves the door open to **combat- and action-capable NPCs in
  the future**. Nothing in this doc bars them; if they arrive,
  they arrive by their own design decision, with their own
  behaviour design — not by this doc silently growing one.

## Settled: the endgame cycle owes enemy design nothing new

Decided (Vira, 2026-12-07, enemies talk-through):

- The endgame cycle mode (`design/systems/dungeon-generation.md`)
  reuses the descent's content: **the same subjects, the same
  behaviour-variant pool, the same named-enemy system**. Enemy
  design owes the cycle no separate content and no
  cycle-specific escalation design; whatever escalation the
  cycle has is the deferred scaling math's, not new enemy
  design. The mode never blocks on enemy content.

## Questions this doc must still answer

- **Each band's signature mechanic.** Settled as a principle
  above (one per 25-floor band); the specific mechanics are
  per-band design, settled when each band's content is
  designed.
- **Whether a trap kill counts toward a group's flee
  threshold.** Trap kills credit the player in full (settled
  above), but whether they move the group's damage-taken flee
  trigger is undecided — it changes how luring interacts with
  the flee event, and it is answered once, here, before the
  two systems are built against each other.

## Demo reference

The demo's enemy design family — its AI doc (telegraph law,
LOS aggro and leash, the flee event), its roster doc (12 types,
four suggested roles, named monsters rolled from syllables),
its threat and hits docs (CL bands, the one-shot guard, the
floor-1 budget, opaque-texel hits), and its loot doc (death
presentation, per-kill pickup rolls, orbs). What carries is
the behaviour contracts, the spawn ecology's discipline, the
flee event, the boss ritual, and the dummy's hit-model
contract (content side:
`design/content/enemies-and-npcs.md`). What is new: the
six-role roster, the layered variety stack, band-based roster
growth, the boss behaviour grammar, DepthDriver-driven named
enemies, authored death animations, traps as readable
hazards, and the charge-based half of the drop table. The
demo had no trap system at all, and its potions were
count-based consumables — neither survives as an assumption
here.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the system-level enemy design settled here stands. The demo's concrete roster, durability/death/drops, and spawn specifics do not port as documents; they are carried by the DepthDriver implementation — embodied in the new game's DepthDriver-fed data and implementation.

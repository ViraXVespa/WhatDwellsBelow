# Progression

Status: not started.

In-run and per-run progression (codemap row:
CM-systems-progression): how XP is earned, what a run's end
does to it, the combat skills and weapon proficiencies, the XP
curve, and the stat layer that telemetry and achievements read.
Cross-run growth is designed separately in
`design/systems/meta-progression.md`; this doc owns growth inside
and across individual runs, and the boundary is named where the
two meet. Progression state lives in the domain stores under the
pattern `design/systems/data-model.md` and
`design/systems/save.md` settle — one store per domain, each
owned by its domain's service.

Settled stance carried from the stub: the demo's store **pattern
carries over as-is**; the full game's content is written into it.
The demo's progression design docs are the pattern source
throughout, and the decisions below are the full-game shape built
on them.

## Correction: no Crafting umbrella

This doc previously recorded, as settled, that Crafting
progresses as one skill with Smithing, Cooking, and Kit-making as
disciplines under a single track. **That framing is superseded.**
Corrected and settled (Vira, 2026-12-07, skills talk-through;
recorded in `design/systems/skills.md`):

- There is **no umbrella skill**. The landscape is **nine
  standalone skills, each with its own progression**: Gathering —
  Fishing, Woodcutting, Mining, Foraging; Making — Crafting,
  Smithing, Cooking, Alchemy; Production — Farming.
- Kit-making is Crafting's work, not a discipline or a separate
  skill. No progression store or XP track is shared between
  skills by default; what this doc settles about XP applies to
  each skill's own track.

## Settled: the XP risk model — a run's XP resolves at its end

Decided (Vira, 2026-12-07, progression talk-through):

- **XP cannot be banked in the dungeon.** There is no banking
  action mid-run. XP earned in the dungeon is run XP, held at
  risk until the run ends.
- **At run end, the run's XP resolves.** Extraction keeps all of
  it. Death or Dispel keep a **20% fragment** of it as permanent
  XP — the two endings are treated as equals, exactly as the
  demo treated them.
- **The fragment is the vestige the run leaves in the
  delver.** What dies or is Dispelled below is the delver's
  Vestige, which leaves nothing behind in the dungeon; what
  the run leaves behind is here, in the delver — this
  fragment (the name's logic is recorded in
  `design/world/story-and-dialogue.md`).
- The demo's **recap sequence carries**: at run end the player
  sees the run XP values drain down to the permanent fragment
  amounts, after which the new permanent totals and resulting
  levels are displayed. The stakes of a run must be legible, not
  a silent arithmetic change.

## Settled: venue rates — hub XP and dungeon XP accrue differently

Decided (Vira, 2026-12-07, progression talk-through):

- **XP gains at a different rate in the hub than in the
  dungeon.** Each venue has its own gain rate: dungeon XP
  accrues at the dungeon rate and is at risk until the run ends;
  hub XP accrues at the hub rate and is **permanent** — it is
  never run XP and never drains.
- This is a venue rule, not a per-skill patchwork: what a skill
  earns in the descent is at risk until the run resolves; what
  it earns in the hub is the player's, at the hub's rate.
- **Smithing was already separate from the dungeon system in
  the demo** — a hub-venue skill, fed by forging and by
  recycling at the hub — **and stays so.** The demo's recycling
  rule carries with it: duplicate extracted gear converts to
  **permanent Smithing XP**, not a second stored copy. Under
  the venue model that XP is hub-side and permanent, as the
  demo had it.

## Settled: combat progression is two layers

Decided (Vira, 2026-12-07, progression talk-through; the model
is the demo's, documented in its skills-gain and combat-level
design docs):

- **Combat skills are overall levels.** The style skills —
  **Strength, Magic, Ranged** — and the survivability skills —
  **Defense, Hitpoints** — are character-wide levels. This is
  where survivability and style scaling live; they are not
  skills in the nine-skill landscape and not weapon abilities.
- **Weapon proficiencies are separate from those.** Each weapon
  type has its own proficiency track, leveled by using that
  type. A proficiency is not a combat skill and not one of the
  nine skills; it is its own layer.
- **XP grants are paired.** Fighting with a weapon earns XP in
  **both** layers at once: the weapon type's proficiency and
  the partner combat skill. The demo's pairings carry: Great
  Axe attacks grant Great Axe proficiency + Strength; staff
  melee grants Strength + Staff proficiency and its special
  grants Magic + Staff proficiency; Longbow grants Ranged +
  Longbow proficiency. **Kills also grant Hitpoints and Defense
  XP**, stacking on top of Defense earned by being hit and
  Hitpoints earned by healing.
- **Combat Level is the demo's per-style average.** Each style
  score is (proficiency + style skill + Defense + Hitpoints)
  / 4, equally weighted — Melee pairs the melee proficiency
  with Strength, Magic the magic proficiency with Magic, Ranged
  the ranged proficiency with Ranged — and the global Combat
  Level is the highest of the three style scores, as the demo
  computed and displayed it.
- **The mapping generalizes to the full game's weapon types**
  where the demo's pairing rule reaches: the two-handers and
  one-handers pair by their style — great axe and sword with
  Strength, greatstaff and wand with Magic, longbow and
  shortbow with Ranged — each with its own proficiency track.
  Where the rule does not reach is named open below (off-hands).

## Settled: the curve carries, and levels are fully uncapped

Decided (Vira, 2026-12-07, progression talk-through):

- The demo's **exponential XP curve carries** — the curve whose
  requirement doubles every 14 levels.
- **Levels are fully uncapped, exactly as the demo.** No hard
  level cap on any skill, combat skill, or proficiency, and no
  per-effect caps standing in for one. No per-skill doc invents
  its own cap behaviour; this doc's statement is the landscape
  rule the skills door doc points at.

## Settled: the feel target

Decided (Vira, 2026-12-07, progression talk-through):

- The demo's feel target carries as this doc's stated bar at
  campaign scale: **noticeable power after one good run.** After
  a single successful extraction, the player must be able to
  notice a few permanent levels gained, or at least one new
  piece of usable forged gear, or both — visible on the hub's
  screens without external guidance. Progression tuning that
  fails this bar fails the design, however sound its arithmetic.

## Settled: telemetry and achievements read one stat layer

Decided (Vira, 2026-12-07, progression talk-through; the
achievement bonuses were settled in the design inbox,
2026-12-07):

- There is **one stat layer: lifetime totals per character.**
  Gameplay stats are counted once, per character, as lifetime
  totals.
- **Milestone achievements key on those totals.** An
  achievement is a milestone over a lifetime total, and the
  bonus it pays is **permanent and character-specific** — the
  totals are per character, so what they unlock is per
  character. Achievements do not keep counters of their own;
  there is no second, parallel counting system.
- **Reporting reads the same totals.** What reports out to Vira
  — run summaries and balance snapshots — is a view of this
  same stat layer, never a separate collection. Reporting stays
  **lightweight**: anything heavier than the lightweight route
  (an external stats setup) is deferred, not designed here.

## Questions this doc must still answer

- **Off-hand proficiencies.** The demo had no off-hand weapon
  types. Whether shield, tome, and quiver carry proficiency
  tracks of their own, and which style each off-hand's use
  feeds, is open — the paired-grant rule above settles the
  main-hand side only.
- **The stat layer's exact contents.** Which lifetime totals
  the one stat layer counts (and therefore which milestones
  achievements can key on) is open; this doc settles the
  layer's shape, not its list.
- **The meta-progression boundary.** How per-run and per-
  character gains here interact with cross-run growth in
  `design/systems/meta-progression.md` — without the two
  blurring — is that doc's question as much as this one's; the
  per-character shape settled above (nothing shared between
  characters, per the save doc) is the ground it starts from.

## Demo reference

The demo's progression design docs — the skills-gain doc (the
eleven mandatory skills, paired XP grants, the fragment and the
recap), the combat-level doc (the per-style averages), and the
skills-effects doc (the feel target) — and the domain-split
progress stores, the pattern source.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the progression design settled here (and in `systems/skills.md`) stands. The demo's numbers-level design underneath it — the XP gain model, the combat-level formula, the power-gain curves — does not port now; it is parked for a dedicated progression workshop at implementation time.

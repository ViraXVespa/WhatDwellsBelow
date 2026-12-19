# Inventory, gear, and forge

Status: not started.

Carrying, gear, rolls, affixes, and the forge (codemap row:
CM-systems-inventory-and-gear). Settled stance: **carry
over with rework** — the gear-board and roll/affix machinery works; the
rework is the rarity cap, sink depth, and DepthDriver-fed item content.
(Item *content* — the item classes themselves as DepthDriver subjects —
is designed in `design/content/items-and-equipment.md`; this doc is the
systems that carry, roll, and forge them.)

## Settled: the loadout's slots, the gathering lock, and mid-run weapon changes

Decided (Vira, 2026-12-07, design inbox):

- The carried loadout has **two hand slots** plus **one separate
  gathering slot**. A two-hander fills both hand slots; a one-hander
  and a sidearm fill one each. The gathering slot holds the gathering
  tool and its paired kit, and never competes with the hand slots.
  (The ability counts each configuration carries are settled in
  `design/systems/combat.md`.)

### Gather equipment: tool+kit pairings, owned here

The gather equipment rules are an inventory consideration, and this
doc owns them. Each gathering activity pairs its tool with a
secondary **kit**. The kit is the in-world reason the pairing cannot
be swapped mid-run: the tool is only field-ready together with the
kit that supports it.

| Gathering activity | Tool pairs with |
|---|---|
| Fishing | Tackle Box |
| Woodcutting | Lumber Toolsack |
| Mining | Prospector Kit |

- **The gathering tool+kit loadout is locked before a dungeon run
  starts — no mid-dungeon swapping.** What you bring is what you
  gather with for that run. This lock applies to the gathering slot
  only (see the weapon rule below).
- Kits are inventory in their own right: crafted items that a run's
  loadout is built around, not consumables spent by gathering. They
  are crafted under the Crafting skill, from
  recipes that drop in dungeons — the crafting side is designed in
  `design/systems/skills/crafting.md`; the gathering skills
  themselves are in `design/systems/skills/fishing.md`,
  `design/systems/skills/woodcutting.md`, and
  `design/systems/skills/mining.md`.

### Weapons can be changed mid-run

- **Weapons CAN be changed mid-run** (settled by Vira, 2026-12-07),
  as in the demo. The pre-run lock does **not** extend to the hand
  slots: only the gathering tool+kit locks before a run.

## Settled: the AT RISK stakes loop carries

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The demo's stakes loop carries unchanged in shape: what you
  carry below can be lost; what reaches the surface is safe.**
  - The **bank** (hub storage) holds extracted gear and resources.
  - Anything taken back below that is not a forged hold is tagged
    **AT RISK** — lost on death or Dispel unless mailed out first.
  - **Forged holds are the only death-proof gear**, and they always
    return to the hub, even if dropped on the floor.
  - **Mailing happens only at Extraction Gates.** Any gate can mail
    any mail-legal goods; once mailed, items and gold are safe.
    The mail-legal list itself — ore, wood, root, gold, and bag
    items; artifacts and forged holds never mail — is carried in
    `design/systems/economy.md`, which owns the list.
  - **Artifacts are never AT RISK** — they can never leave the run
    at all (below).
- **Bosses are the rarity gate.** The top of the ladder (below) is
  boss-sourced, never trash-mob farmable. In the demo, blue's
  boss-only sourcing is what made guardians worth fighting; the
  principle carries to every tier above blue.
- **Restock-on-return carries**: a limited free restock of basic
  food and potions when the player returns to the hub with
  insufficient resources, so a wiped run never soft-locks the next
  one. The vendor and the restock's numbers are economy's
  (`design/systems/economy.md`); this doc carries the rule.

## Settled: the roll machinery carries

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **A piece's stats are `base(item level, rarity) × Quality ×
  Luck`**, as in the demo. Item level scales a piece's stats;
  dungeon drops take the combat level of the dropping enemy (or
  the area's), and forged pieces take a player-chosen item level
  clamped to the highest already analyzed for that type (the forge,
  below).
- **Values are rolled, not stamped** — two pieces of the same
  template and tier must be allowed to differ. Affix pools are
  data tables, never roll code.
- **Every slot has an implicit primary affix** (the demo's:
  weapon Damage; armor Defense; tool Gather Speed; off-hands are
  new — below), and combat reads only a piece's affix rows.
- **Legacy flat-key affix compatibility is ditched, explicitly.**
  The demo carried rules that leftover flat stat keys on old
  saves must not apply and must be wiped on roll. That is
  migration scar tissue from the demo's own development; the full
  game starts with affix rows as the only representation and
  needs none of it.

## Settled: the rarity ladder is six tiers

Decided (Vira, 2026-12-07, items-and-gear talk-through). The demo
capped at blue — white, green, blue — and the ladder above blue
was Vira's design call. **Her construction supersedes the
audit's three candidate ladders** (five rolled tiers; six rolled
tiers as a bare extension; four rolled tiers under a named-unique
tier), which are recorded as considered and superseded: the
ladder takes the six-tier spine *and* the authored top the third
option proposed, with reforge and augment (below) as the top
end's progression paths.

- **Six rolled tiers: white → green → blue → purple → orange →
  red.** The demo's affix arithmetic continues the whole way up:
  white is the primary affix only, with fixed Quality and Luck;
  green is primary + 1 bonus affix; blue + 2; purple + 3; orange
  + 4; **red + 5**. Higher rarity also raises the base value of
  each affix before Quality and Luck apply, as in the demo.
  Trait locks at the forge scale with the tier's bonus count,
  as they did from green to blue in the demo.
- **Sourcing stratifies by the settled descent**, and replaces
  the demo's vague boss-chest language ("may include blue") with
  **explicit per-source rarity bands**:
  - **Trash mobs and ordinary chests never roll above blue.**
  - **Blue** comes from any floor guardian, as in the demo.
  - **Purple** comes from Gate Masters, and from guardians deep
    in the descent.
  - **Orange** comes only from the milestone bosses (floors 25,
    50, 75) and the floor-100 boss.
  - **Red** sits at the top — the deepest gates: milestone and
    final bosses. (Exact floor bands beyond this shape are
    tuning.)
  - **Boss chests carry the guarantee the dungeon design
    settles** (guaranteed equipment plus one Artifact;
    `design/systems/dungeon-generation.md`), and a guardian's
    chest may include the next tier up at the demo's "may
    include" rate — now stated as a band, not a shrug.
- **Named uniques and sets sit at the top of the ladder as
  authored content** — DepthDriver subjects with identity, not
  bigger rolls (content side:
  `design/content/items-and-equipment.md`).
- **Reforge and augment are the top end's progression paths.**
  For the red tier, uniques, and sets, progression works on an
  existing top piece — **reforge** and **augment** — as
  alternatives to direct smithing, rather than forging a new
  piece at the anvil. Their existence and role are settled here;
  **their detailed mechanics are later design** — this doc does
  not invent them.
- How top-tier gear sets relate to the run-only artifact sets is
  an open question, named below — it is not resolved here.

## Settled: affix pools grow

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The tool pool grows from 2 affixes to roughly 6.** Gather
  Power and Yield Chance are joined by **per-skill gather
  speed, double-yield chance, rare-find chance, and
  node-preservation** — the demo's own docs flagged this pool
  as the expansion point, and three gathering skills plus kits
  would make a 2-affix pool feel samey fast.
- **More traits are added drawing on Diablo and Borderlands as
  reference families** — Diablo-style traits (life steal,
  thorns, elemental damage and resists, resource-on-hit,
  cooldown reduction) and Borderlands-style traits (elemental
  status effects, splash, projectile-behaviour modifiers),
  adapted to this game. The pools grow **beyond the counts the
  audit surveyed**; the specific trait list is content
  authoring, not settled here.
- **Off-hand primaries are defined** — the demo had no off-hand
  slot, so this is new: **shield → Defense/Block; tome → an
  ability-oriented primary; quiver → Attack Speed or Damage.**
  The seam is stated once, here: **combat owns what an off-hand
  *does*; inventory owns what it *rolls*.** (What an off-hand
  does — its special option under the primary/special rules —
  is `design/systems/combat.md`.)
- **The no-duplicate rule and its exception keep exactly**: no
  duplicate affix on a piece, except Damage and Defense, which
  may re-roll as a bonus on top of being the primary. They are
  what make five-bonus pieces rollable at all.
- **Guardrail: a tier's affix count must stay rollable against
  its slot family's pool size.** Red's primary + 5 is the
  binding case; pools are grown (above) so the arithmetic
  holds per slot family, not just for weapons.

## Settled: Analyze → forge book → forge carries as one system

Decided (Vira, 2026-12-07, items-and-gear talk-through). This is
the demo's progression engine for gear, and it carries as one
system in three parts:

- **Analyze.** The analyzable pieces are AT RISK green-and-above
  pieces — bank or unforged kit that would be lost on death or
  Dispel. Holds, starters, whites, artifacts, potions, and food
  are never analyzable. Analyzing **destroys the piece** and
  updates the **forge book**, permanently unlocking, per type +
  rarity: the piece's item level (the book keeps the max), each
  affix category on the piece, and the maximum luck seen on
  those affixes.
  - **Analyze shows a pre-destroy readout** (new over the demo):
    before the piece is destroyed, the player sees what the
    book would gain — item-level gain, new traits, luck peaks.
    The one-click flow stays (picking is still the confirm);
    the regret goes. At tiers above blue, destroying a piece to
    learn it taught the book nothing was a cost the demo's
    scale hid.
- **The forge book** is keyed `slot:type:rarity` and is
  **per-character campaign save data** — a schema-versioned
  domain store under the save design
  (`design/systems/save.md`). A consequence worth stating:
  adding rarity tiers or armor types changes the book's key
  space, so those additions are store-migration questions, not
  just content additions.
- **The forge.** Pick rarity (a rarity unlocks for a type only
  after a piece of that type + rarity has been analyzed), pick
  type, pick item level by stepper (1 → max analyzed), pick
  quantity. Cost and wait scale with quantity, and each
  finished piece grants Smithing XP — Smithing's modifier layer
  on the forge (quality nudge, cost discount) is
  `design/systems/skills/smithing.md`; the forge itself is a
  hub system, and gear-rolling stays the forge's, here.
  - **The forge-luck window carries**: forged Luck rolls in a
    window just below the analyzed peak — **the forge can
    approach the peak; the dungeon remains the only source of
    a new luck peak.**
  - **Trait locks carry**: the player may lock analyzed traits;
    a lock consumes a bonus slot and multiplies cost sharply.
  - **The queue's cancel rule is reworked** (the demo's is
    ditched): pausing or leaving **pauses the queue and resumes
    it**, and an unfinished piece is **refunded**, not dropped
    with its materials kept. The demo's rule punished a UI
    accident; at full-game quantities and top-tier costs it
    would punish it harder. The anti-exploit intent (no free
    re-rolls) is preserved by pause-and-resume itself.
- **Forged holds: 3 per type per slot**, picked on the
  **results screen** — after a forge batch, holds and new rolls
  show together, the player picks which pieces hold, and "keep
  old holds" remains the escape. The per-type cap is what makes
  the forge a collection game instead of a single-best-item
  game. (Hub upgrades can widen it — below.)
- **Book coverage is surfaced** (new over the demo): the
  collection game gets a progress bar — the share of a
  type + rarity's pool the book has analyzed — shown on the
  existing stats-card / forge-preview surface (presentation,
  below).

## Settled: the white/starter path carries

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **Whites are starter-only**: primary affix only, never part of
  Analyze or the forge, never banked or forged.
- **An extracted non-starter white becomes a starter** the first
  time it is sent up; a later higher-item-level white raises the
  starter's item level instead. **Extracting a selectable
  starter converts it to Smithing XP.**
- The path gives the lowest tier a permanent job: whites are how
  new types enter a character's permanent kit at their floor.

## Settled: duplicates and opt-in salvage carry

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **Duplicate detection carries**: a mailed piece is a duplicate
  only if its item level is at or under the book's max for that
  type, every affix on it already exists in the book for that
  type + rarity, and no affix's luck beats the book's.
- **Salvage is opt-in and off by default** (the "Salvage spare
  gear" setting), with the demo's two keep-bars — **Finish at
  least** (minimum Quality) and **Fortune at least** (minimum
  Luck). A duplicate meeting either bar is kept; one missing
  both is broken down for Smithing XP. A piece with a new trait,
  a higher item level, or a luck roll beating the book is never
  a duplicate and never auto-salvaged.
- At full-game loot volume this stops being a nicety: the
  salvage toggle does the bag's volume work alongside bag
  growth (below).

## Settled: potion-as-equipment vs food-as-stack, and recharge

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The locked distinction carries.** A **potion** is equipment:
  a dedicated charged slot — charges, a cooldown, a heal amount
  and speed; using it spends a charge. A **food** is a stack: a
  quick-use slot holding one stack of a kind, healing over time.
  Same-type food reuse while its effect ticks does not stack or
  consume; a different type cancels and replaces the effect.
  The two stay audibly and visually distinct.
- **Potion kinds are content, not a vendor list** — each kind is
  an authored item class with a heal profile and an optional
  timed bonus (content side:
  `design/content/items-and-equipment.md`). Alchemy crafts them
  (`design/systems/skills/alchemy.md`); the hub holds a bounded
  set of kinds with one equipped per run, as in the demo.
- **Charges refill at the start of a run**, as in the demo.
  Within a run, **recharge pickups top up the equipped potion
  to its charge cap only** — no overcharge, and no recharging
  benched kinds mid-run (a benched kind has no meaning in the
  slot model). The drop side of recharge — much rarer than HP
  orbs, destructibles the intended source, boss kills
  guaranteeing one — is settled with the enemy drop table in
  `design/systems/enemy-ai.md`; the two halves are designed
  against one shared budget.

## Settled: artifacts are run-only set items

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **Artifacts cannot be extracted, are run-only, and are lost
  on death or Dispel.** They are never AT RISK and never
  analyzable. They come from the Ghost Shop, boss chests, and
  optionally dead-end and trap-room chests.
- **Set bonuses start at 2 pieces and scale with thresholds**;
  pieces count while carried or equipped in the current run.
  The set grammar, the census, and the authored bonuses are
  content, settled in `design/content/items-and-equipment.md`.
- Artifacts are the **run-scoped chase layer**: power that
  resets every dive and never touches the permanent economy —
  the run axis of endgame gear (below).

## Settled: the bag grows by upgrades

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **Bag capacity grows via hub and kit upgrades** — the demo's
  fixed 28 tiles was sized for 3 weapons and 2 tools, and the
  full game's pool (6 weapon types, 3 off-hand types, armor
  types per slot, gathering tools and kits, catches, meals,
  recipes, six tiers to compare) would turn any fixed number
  into constant triage instead of decisions.
- **Considered and not adopted**: a larger fixed base capacity
  (any fixed number meets the same wall later), and
  per-category tabs with separate caps (they soften the stakes
  loop's carrying pressure, which is the loop's point).
- A full bag still means walk-over loot stays on the ground —
  the pickup rule itself carries; growth changes the cap, not
  the rule. Exact capacity steps belong to the hub and kit
  design that grants them (`design/world/hub.md`).

## Settled: forge growth widens, never deepens

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **Hub upgrades widen the forge; they do not deepen its
  numbers.** The widening list, in principle: an **extra hold
  slot per type** (3 → 4) as a late upgrade, a **second
  parallel craft queue**, **lock-cost relief**, and the
  **Analyze preview as an unlock**.
- **Explicitly not upgrades**: raising the luck window or the
  item-level clamp. Those cannibalize the dungeon's role as
  the source of peaks — the forge approaches peaks; it never
  becomes where peaks come from.
- The principle is settled here; the exact upgrade list
  belongs to the hub doc (`design/world/hub.md`).

## Settled: Dispel survives; plain quit always resumes

Decided (Vira, 2026-12-07, items-and-gear talk-through) — the
reconciliation of the stakes loop with the settled save design,
stated once, here:

- **Run state persists** (`design/systems/save.md`): quitting
  mid-run — for any reason, crash included — **resumes the
  run**, with carried and bag state exactly as the persisted
  run state holds it. **The demo's quit/crash = total-loss rule
  is ditched, explicitly**: it was a web-demo integrity rule,
  and it directly contradicts run persistence. What survives of
  it is only its anti-dupe intent — **the resumed run state is
  the single source of truth for carried loot**; there is no
  bank/bag duplication on resume.
- **Death is a loss event; quit is not.** On death, unextracted
  resources and non-forged bag items are lost, as in the demo.
- **Dispel survives as the deliberate abandon verb**: the
  player may abandon a run on purpose — Dispel — and lose the
  bag, exactly as the demo's Dispel cost. It preserves the
  stakes decision at gates (push on, mail out, or cut losses)
  that safe quitting would otherwise erase. Death and Dispel
  are the only two loss events; progression's 20% XP fragment
  on death or Dispel is settled in
  `design/systems/progression.md`.

## Settled: the presentation rules carry

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The gear board's content rules carry**: the shared
  inventory / loadout / anvil board, its bag grid with
  resources and capacity, hover/focus flyouts with item stats,
  and the **Y-cycle tooltip detail** (off → item stats → forge
  preview).
- **The stats card is paged and display-only** — kit bonuses,
  then all combat stats, then all utility stats, then artifact
  sets — and never takes focus. Book coverage (above) joins
  this surface. (The board's interaction design is the UI
  docs'; this doc owns the content rules it shares with them.)

## Settled: the data split

Decided (Vira, 2026-12-07, items-and-gear talk-through) —
`design/architecture.md` §3 applied to gear:

- **DepthDriver subjects carry every named, authored item
  class**: weapon, off-hand, and armor types; gathering tools;
  kits; potion kinds; food kinds; artifact pieces and sets;
  uniques. Their tunables live with their records. (The content
  side, item class by item class, is
  `design/content/items-and-equipment.md`.)
- **Gamewide data — this repo, per-subject files with schema —
  carries the rules that are not about any one subject**: the
  affix pool definitions and roll curves, the rarity tier table
  (affix counts, base multipliers, source bands), the forge
  cost and time formulas, the salvage thresholds, and bag
  capacity. These are system tables (codemap row
  CM-systems-game-data), not subject tunables.
- **Per-instance rolled state is neither.** A specific dropped
  piece's affixes, Quality, Luck, and item level are runtime
  state, persisted in the save design's domain stores — not
  subject data and not gamewide data. The demo's code blurred
  this (rolls stamped into save-shaped item dicts); the full
  game states it plainly so the blur does not return.

## Settled: endgame gear is two axes, no third mechanism

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The permanent axis is the ladder's top**: red-tier gear,
  named uniques, and sets, progressed by reforge and augment.
- **The run axis is artifact sets** assembled across a single
  deep dive — run-scoped power that resets each run.
- **No third endgame gear category is invented.** The two axes
  already exist as systems; the remaining endgame work is
  numbers, not a new mechanism.
- One numbers job is flagged, not settled: **the item-level
  affix curves need a deliberate re-curve for a 100-floor
  range.** The demo's curves were tuned for its narrow band;
  the full game's wider item-level span needs its own curve
  work at tuning time, not just bigger numbers.

## Ditches recorded

Decided (Vira, 2026-12-07, items-and-gear talk-through):

- **The demo's single-tool-per-run lock as a general loadout
  pattern**, and its required-slot backfill for tools. The demo
  had one tool slot and two kinds, so the kind locked for the
  whole run and the tool was backfilled like a weapon. The full
  game's settled shape — a separate gathering slot holding the
  locked tool+kit pair, weapons changeable mid-run — replaces
  the mechanism outright (loadout section, above); the
  gathering slot's integrity rule is "the locked pair", written
  for that, not inherited from the weapon path.
- **The demo's quit/crash = total-loss rule** (Dispel section,
  above) and **legacy flat-key affix compatibility** (roll
  machinery, above).
- **Root is not a dead resource, and the audit's cut option is
  not taken.** The demo's root accumulated with no sink in the
  gear system; the full game's economy gives roots real sinks
  as a working resource for other skills, dual-sourced from
  Woodcutting and Foraging (`design/systems/economy.md`). The
  hole was in the demo's forge cost table, not in the resource.

## Questions this doc must still answer

- **How do top-tier gear sets relate to the run-only artifact
  sets?** Both are set-shaped content at the top of the game —
  one permanent and progressed by reforge/augment, one
  run-scoped. Whether they are one system wearing two scopes,
  two systems that share a grammar, or something else is a
  named open question for Vira; it is flagged here and in
  `design/content/items-and-equipment.md`, and neither doc
  resolves it by assumption.
- **Reforge and augment mechanics.** Their existence and role
  are settled (rarity ladder, above); how each works — costs,
  what it can change, its limits — is later design, settled
  before top-tier content is authored against them.

## Demo reference

The demo's inventory/gear design family — its inventory door
and bag, gear, forge, meta, and live docs, its gear-board and
stats-card docs, its loot doc, and its economy and combat
tunables. What carries is the stakes loop, the roll machinery,
Analyze → book → forge, holds, the starter path, salvage, the
potion/food distinction, run-only artifacts, restock, and the
presentation rules. What is new: the six-tier ladder with
uniques, sets, reforge, and augment at its top; off-hand
primaries; grown affix pools; armor types; bag growth; the
Analyze readout; and Dispel reconciled with run persistence.
The demo's item taxonomy was the floor, not the ceiling — and
its quit-equals-loss rule and flat-key compatibility were
demo-only scaffolding, not design.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the inventory and gear decisions settled here stand. The demo's bag/forge/artifacts models and the gear-UI board family do not port now; they are parked for a dedicated inventory/gear workshop at implementation time.

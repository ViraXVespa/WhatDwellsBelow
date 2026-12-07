# Quests

Status: not started.

The quest system. Settled stance: **rework of the demo's
rolled-errand model** — the board, the anti-fishing discipline,
and progress-by-notification carry; the generator underneath is
rebuilt as a parameterized roll over DepthDriver subjects with a
template registry, depth-scaled needs and rewards, and aimable
rewards. (Quest *content placement* — the board in Vylenheim — is
`design/world/hub.md`; named enemies are
`design/systems/enemy-ai.md` and
`design/content/enemies-and-npcs.md`; quest progress events are
also packet events, `design/systems/state-packets.md`.)

## Settled: the board and the offer discipline carry

Decided (Vira, 2026-12-07, quests talk-through):

- **The board-and-poster presentation carries.** The guild notice
  board in the hub offers **3 quests at a time** as posters with
  per-kind seals, not buttons. Taking a quest lifts its poster
  off the board into the pause menu's Quest tab.
- **The anti-fishing refresh discipline carries, unchanged in
  shape.** After completion or abandonment, a fresh set of offers
  is rolled **only if the player has entered the dungeon since
  accepting**. Abandoning before a delve **restores the same
  three offers** (the pinned set). Offers are a commitment, not a
  slot machine. Returning with a quest still active leaves the
  remaining posters in place; unaccepted offers refresh after a
  delve.
- **Progress is by notification.** Game systems note events into
  the quest store (a kill, an extraction, a retrieval); the quest
  system never polls the world. Completion is checked on every
  note. The event vocabulary is shared with the state-packet
  event stream (`design/systems/state-packets.md`) — the
  canonical names are listed at the end of this doc.
- **Persistence: offered + pinned + active are one unit** in the
  quest domain store (the domain-split stores of
  `design/systems/save.md` and `design/systems/data-model.md`).
  Offers survive save/load exactly, including the pinned
  anti-fishing set and the delved flag.
- **Rewards are tunables, not literals** — every need and reward
  number lives in the generator's tuning data (below), never
  hardcoded in a template.

## Settled: spawn locking for named targets carries

Decided (Vira, 2026-12-07):

- While a named-target errand is active, that exact named enemy —
  locked at acceptance — is the **only** named enemy that can
  appear until the errand completes or is abandoned. The lock is
  part of the persisted quest unit and is **restored on load**.
- The locked monster is no longer the demo's runtime-rolled
  name-plus-type: named enemies are **DepthDriver-driven authored
  content** (variant + name + size bump + drop bonus, per the
  enemies design). The lock contract — reserve at acceptance,
  release at completion/abandon, restore on load — is stated
  here; the spawning side of the contract lives with the enemy
  and dungeon-generation docs.

## Settled: the generator is a parameterized roll over a registry

Decided (Vira, 2026-12-07) — this is the rework's core:

- **Errands roll from DepthDriver subjects.** Target pools are
  drawn from DD subjects — enemy types by biome, items,
  resources, biomes — never from hardcoded lists. **The demo's
  hardcoded 7-type target list and its closed 4-template pool
  are ditched, explicitly.**
- **A roll is parameterized**: a template, a target subject, a
  condition set (count, floor band, biome, single-delve vs
  persistent progress), and a reward drawn from reward tables
  keyed to depth.
- **Needs and rewards scale with depth.** The demo's flat
  numbers (a fixed kill count, a flat gold reward, flat XP) are
  ditched: an errand rolled for floor 40 cannot pay floor-1
  rates. Needs curves and reward tables are functions of depth
  band.
- **The generator is a template registry, not a closed pool.**
  Systems register errand templates as they land — the starting
  registrations include the demo's four verbs reworked (cull,
  extract, fetch, vanquish) plus gather-wood, fish/cook,
  clear-an-enemy-base, deliver/retrieve, and guardian culls
  (below). A new system that wants errands registers templates;
  it does not amend a central list.
- **The quest record grows from the demo's seed shape.** The
  demo's record (kind / type / need / have / reward / floor /
  name) is the seed schema, extended with `target_subject` (a DD
  subject id), `where` (biome and floor band), and a
  **structured `reward`** in place of the demo's one-word reward
  tag.
- **Generator parameters anticipate hub growth.** Offer count
  and pool filters are parameters, so hub and guild growth
  (`design/world/hub.md`) can widen the board without a quest
  rewrite. Quests do not pre-decide hub growth.

## Settled: rewards are aimable and varied

Decided (Vira, 2026-12-07):

- **XP rewards name their skill(s)**, tied to the errand's verb
  — a mining errand pays Mining. **The demo's random-skill XP
  reward is ditched**: an un-aimable reward is noise.
- **Reward variety beyond XP/gold/gear**: kit recipes (errands
  are a second recipe source alongside dungeon drops), crafting
  materials, cosmetics and customization subjects, and hub/guild
  unlocks.
- **Gear rewards use the rarity ladder**
  (`design/systems/inventory-and-gear.md`). The demo's hardcoded
  green gear reward is ditched.
- **No reward choice at turn-in in v1.** Aimable-but-fixed
  rewards give the agency; a turn-in choice UI is not part of
  the rework's first version.

## Settled: fetch errands place their object, inside reach

Decided (Vira, 2026-12-07):

- Fetch-style errands **place their object** (the demo's guild
  cache pattern) — an errand is guaranteed completable by
  construction.
- The placement floor is rolled **within the player's reachable
  band**, and the **biome is named in the offer text**. An
  errand the player cannot yet reach is never offerable.
- Offer titles are generated text, and named-enemy names appear
  in them: titles are built from the localization string layer
  with format arguments (`design/systems/localization.md`).
  Parameterized generated titles — including named-enemy names —
  are a stated requirement on that layer.

## Settled: structure — one active at ship, N by construction

Decided (Vira, 2026-12-07):

- **One active quest at ship**, as in the demo.
- **The record and the store are built for N actives from day
  one** — a list, not a slot. Raising the cap later is data,
  not a save migration.
- The shipped cap beyond v1 is decided with hub/guild growth;
  this doc does not pre-decide it.

## Settled: where the generator's parameters live

Decided (Vira, 2026-12-07) — the decision-6 boundary case,
settled explicitly:

- **Templates and tuning live game-side** as per-system data
  under the data model (`design/systems/data-model.md`): needs
  curves, reward tables, template weights, offer parameters.
  They are gamewide balance, not subject-attached tunables.
- **Every referent is a DepthDriver subject id** — the enemy,
  item, resource, or biome an errand points at is a DD subject;
  the game-side data names subjects, it does not redefine them.
- The quest engine itself is codemap row CM-systems-quests.

## Settled: the line between errands and story

Decided (Vira, 2026-12-07), stated explicitly:

- Rolled errands are the base mechanism. Story content is
  authored (`design/world/story-and-dialogue.md`).
- **Story quests are hand-authored instances in the same quest
  record format**, offered through a **separate channel** — an
  NPC or the guild, never the rolled board. One tracker and one
  Quest-tab UI serve both.
- **The generator never impersonates story.** No rolled errand
  is presented as authored narrative, and no story beat depends
  on a roll.

## Settled: boss targets

Decided (Vira, 2026-12-07):

- Errands **may target guardians** once the player out-levels a
  biome — a "cull the guardian of X" errand is a natural late
  errand.
- Errands **never target Gate Masters or the milestone bosses**
  (25/50/75/100). Those are progression gates; paying a bounty
  on a gate confuses the descent's structure.

## Settled: no failure, no expiry

Decided (Vira, 2026-12-07):

- **No expiry.** The anti-fishing refresh already prevents
  board-staleness abuse.
- **Abandon is free.** There are no failure states beyond
  abandon.
- Both are revisited only if guild standing is ever designed;
  neither is assumed anywhere else in this doc.

## Settled: no App-pattern coupling

Quest state lives in its domain store and is reached through
services, like every other system (`design/architecture.md`).
The demo's habit of reading and writing quest state through a
global state hub is not carried. (Stated once, as an
implementation note.)

## Canonical quest events

The notifications that drive quest progress — and the same
events appear in the state-packet event stream
(`design/systems/state-packets.md`), under these names:

- `enemy_killed` (subject id; named-enemy identity when the kill
  is a named enemy)
- `resource_extracted` (resource subject id, count)
- `item_retrieved` (the placed fetch object taken)
- `base_cleared` (an enemy base's guard defeated)
- `guardian_killed` (subject id, floor)
- `quest_progressed`, `quest_completed` (emitted by the quest
  system itself, on note and on completion)

## Open questions

- The exact needs curves and reward tables per depth band —
  tuning, settled with economy balance, not in this doc.
- Whether a second board page or guild-rank gating ever widens
  the board — hub/guild growth's call (`design/world/hub.md`),
  anticipated by the generator's parameters, not decided here.

## Demo reference

The demo's quest board and rolled-errand implementation — the
model being reworked. Its four templates, its 3-offer board, its
anti-reroll-fishing rule, and its named-monster lock are the
seed; its hardcoded target lists, flat numbers, random-skill XP,
and 3-suffix name generator are the parts explicitly not
carried.

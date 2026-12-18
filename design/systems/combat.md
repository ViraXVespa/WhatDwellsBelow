# Combat

Status: not started.

The combat core: feel, hits, and weapons (codemap row:
CM-systems-combat). Settled stance: **port with
rework** — the demo's tuned feel is the game's identity and is expensive
to rediscover; the rework is DepthDriver-fed data and full-game scale.

## Settled: the feel pillars carry over

Decided (Vira, 2026-12-07, combat talk-through): the demo's feel
pillars are pillars of the port, carried over as mechanics:

- **Telegraphs** on attacks — readable wind-ups, the player can see
  what is about to happen.
- **Hit-stop** — the brief freeze that gives a landed hit its weight.
- **Knockback** — hits move what they land on.
- **Adrenaline Rush** — the kill-fed rush state, as the demo has it.
- **The opaque-texel hit model** — hits register against a sprite's
  opaque texels, not a bounding box; planted vs glancing contact
  follows from that.
- **Dash i-frames** — the dash is fully invulnerable for its
  duration.

One settled requirement sits on top of the carry-over, and it is
art-side, not a mechanics change: **telegraphs and Adrenaline Rush
need artistic rework** so they do not look like placeholders in the
full game. Their mechanics port as they are; their presentation is
redone through the DepthDriver pipeline.

## Settled: starting configurations, picked at character creation

Decided (Vira, 2026-12-07, combat talk-through): the player picks a
starting weapon configuration as part of the **character
creation/customization flow** (designed in
`design/ui/character-creation.md`). The starting configurations are:

**Two-handed options** (one weapon, both hand slots):

- **Great axe**
- **Greatstaff** — the demo's lightning staff becomes a greatstaff:
  a two-handed weapon type.
- **Longbow**

**One-hand combos** (a one-handed weapon plus an off-hand):

- **Sword and shield**
- **Wand and tome**
- **Shortbow and quiver**

Shield, tome, and quiver are off-hand types; their place in the item
pool is recorded in `design/content/items-and-equipment.md`.

## Settled: two hand slots, and weapon abilities by type

Decided (Vira, 2026-12-07, design inbox). Terminology: in the
weapon/combat context these are **abilities**, not skills — "Skills"
names the game's actual Skills (Crafting, Smithing, Fishing, and
the rest), which are a different system.

- The loadout has **two independent hand slots**.
- A **two-hander occupies both slots** and carries **two abilities**
  by default.
- A **one-hander and a sidearm occupy one slot each** and carry
  **one ability each** by default — so a build carries two abilities
  either way; neither configuration is an ability ahead of the other.
- **Abilities are associated with weapon and off-hand types**, not
  with individual items: an ability belongs to a type, and any
  weapon of that type can carry it.
- The gathering loadout is **not part of this**: gathering tool+kit
  live in a separate slot entirely and never compete with the hand
  slots. The gather equipment rules are an inventory consideration,
  settled in `design/systems/inventory-and-gear.md`.
- **Weapons can be changed mid-run** (settled by Vira, 2026-12-07),
  as in the demo. Only the gathering tool+kit locks before a run;
  the hand slots do not.

How these slots are carried and shown is inventory's side of the
same rules, recorded in `design/systems/inventory-and-gear.md`.
The game's actual Skills are a separate system, designed in
`design/systems/skills.md`.

## Settled: weapon abilities split into primary and special attacks

Decided (Vira, 2026-12-07, combat talk-through):

- Weapon abilities split into **primary attacks** and **special
  attacks**. A weapon's primary attack is its basic attack and uses
  **no mana**.
- The **special ability is the special attack** — the equivalent of
  the demo's per-weapon special, with mana cost as in the demo.
- By default, a **two-handed weapon has two special options** to
  choose from.
- By default, a **one-handed weapon has one special option**, and
  its **off-hand has another** — so a one-hand combo also has two
  special options available, one from each hand.
- The available options for a one-hand combo may instead include a
  **second special option for the main-hand weapon**, in place of
  the off-hand's special — the off-hand's special is given up to
  deepen the main-hand weapon's set, giving it two special options
  like a two-hander.
- **Controls are the demo's current attack controls**: the
  basic-attack and special-attack inputs are unchanged.

## Settled: one special equipped at a time, set in the Abilities menu

Decided (Vira, 2026-12-07, combat talk-through): whatever options a
configuration provides, the player equips **exactly one special
attack at a time**. The demo's single special-attack input fires
the one equipped special — there is no second special input and no
in-combat switch between specials.

The equipped special is set in the **Abilities menu**, a new menu
whose job is setting the equipped special and presenting the
player's available abilities. The menu itself is designed in
`design/ui/menus-and-hud.md`.

Decided (Vira, 2026-12-07, combat talk-through): the Abilities
menu is used **through the pause menu**, and changing the equipped
special is bound by the current special's cooldown:

- **A special on cooldown cannot be swapped out.** While the
  equipped special is on cooldown, it cannot be changed.
- **A newly equipped special starts on cooldown.** If a different
  special is equipped, it starts a **fresh cooldown when the pause
  menu is closed** — swapping specials never hands the player a
  ready special.

Ruled (Vira, 2026-12-14, the set-swap ruling; the map itself is
input.md's): the equipped special is **per ability set** — each
of the two sets has its own equipped special, chosen under the
rule above within that set. The set swap (Y) is a different
operation from the re-equip this section governs: it carries no
cooldown, is never blocked by one, and changes the set's
ability pair and its equipped special together. Each set's
cooldowns are its own — they tick while the set is inactive
and stand as they were on swap-back, with no reset and no
sharing across sets.

## Deferred to implementation

Decided (Vira, 2026-12-07, combat talk-through): these are **not**
open design questions to answer now — they are deferred, to be
built out when implementation reaches them:

- **The combat-data split** — which combat tunables live in
  DepthDriver subject records and which stay as game-repo data under
  the subject-attachment rule (`design/architecture.md` §3), and how
  weapons and enemies become DepthDriver-fed data without losing
  the demo's hand tuning.
- **Enemy-side scaling** — enemy roles, guardians, spawn patterns,
  and the threat/combat-level math beyond the demo's 5 floors
  (enemy behaviour itself is designed in
  `design/systems/enemy-ai.md`).

## Demo reference

The demo's combat design family and combat code — the porting source,
to be re-checked piece by piece as it is ported.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the combat pillars settled here stand. The demo's tuned detail underneath them — hit/crit mechanics, the threat model, per-weapon specifics, feel targets, and the player animation/avatar design — does not port now; it is parked for a dedicated combat workshop at implementation time.

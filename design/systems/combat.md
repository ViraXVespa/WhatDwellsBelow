# Combat

Status: not started.

The combat core: feel, hits, and weapons. Settled stance: **port with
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

## Settled: two hand slots, and weapon skills by type

Decided (Vira, 2026-12-07, design inbox):

- The loadout has **two independent hand slots**.
- A **two-hander occupies both slots** and carries **two skills** by
  default.
- A **one-hander and a sidearm occupy one slot each** and carry **one
  skill each** by default — so a build carries two skills either way;
  neither configuration is a skill ahead of the other.
- **Skills are associated with weapon and off-hand types**, not with
  individual items: a skill belongs to a type, and any weapon of that
  type can carry it.
- The gathering loadout is **not part of this**: gathering tool+kit
  live in a separate slot entirely and never compete with the hand
  slots. The gather equipment rules are an inventory consideration,
  settled in `design/systems/inventory-and-gear.md`.
- **Weapons can be changed mid-run** (settled by Vira, 2026-12-07),
  as in the demo. Only the gathering tool+kit locks before a run;
  the hand slots do not.

How these slots are carried and shown is inventory's side of the
same rules, recorded in `design/systems/inventory-and-gear.md`;
the skill system itself is designed in `design/systems/skills.md`.

## Settled: weapon skills split into primary and special attacks

Decided (Vira, 2026-12-07, combat talk-through):

- Weapon skills split into **primary attacks** and **special
  attacks**. A weapon's primary attack is its basic attack and uses
  **no mana**.
- The **second skill is the special attack** — the equivalent of the
  demo's per-weapon special, with mana cost as in the demo.
- By default, a **two-handed weapon has two special options** that
  can be set in its special slot.
- By default, a **one-handed weapon has one special option**, and
  its **off-hand has another** — so a one-hand combo also has two
  specials in its build, one from each hand.
- The **off-hand's special may be given up** to deepen the primary
  weapon instead: the off-hand's special slot may instead hold a
  **second special option for the primary weapon**, giving the
  one-handed weapon two settable special options like a two-hander,
  at the cost of the off-hand's own special. (This restates the
  earlier design-inbox rule — "a sidearm's skill slot may instead
  hold a second primary weapon skill" — in primary/special terms:
  "primary weapon" there names the main-hand weapon, and the slot
  in question is its special slot.)
- **Controls are the demo's current attack controls**: the
  basic-attack and special-attack inputs are unchanged.

## Open questions

- **How do a one-hand combo's two specials map onto the controls?**
  A combo carries two specials at once — the weapon's and the
  off-hand's — but the demo has a single special-attack input.
  Vira has not specified how the two are triggered (one input each,
  a shared input with a switch, or something else). This stays open
  until she decides it.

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

# Skills

Status: not started.

This is the **door doc for the skill system**: it states the
skill landscape and the rules true of skills as a whole, and
points to the individual doc for each skill (codemap row:
CM-systems-skills). Open the skill's
own doc for its design; this doc owns only the landscape and the
shared rules.

The skill system at full-game depth. Settled stance: **carry over
with rework** — the demo's skill set and its design docs are a
starting point; the depth is new design work.

## Settled: the landscape — nine standalone skills, no umbrella

Decided (Vira, 2026-12-07, skills talk-through; this corrects and
supersedes the umbrella framing recorded earlier the same day):

- There is **no umbrella skill**. Every skill is **standalone,
  with its own progression** — no skill is a discipline of
  another, and no shared progression pool spans skills.
- The landscape is nine skills:

| Skill | Kind | Doc |
|---|---|---|
| Fishing | Gathering | `systems/skills/fishing.md` |
| Woodcutting | Gathering | `systems/skills/woodcutting.md` |
| Mining | Gathering | `systems/skills/mining.md` |
| Foraging | Gathering | `systems/skills/foraging.md` |
| Crafting | Making — kits and general making | `systems/skills/crafting.md` |
| Smithing | Making — metalwork | `systems/skills/smithing.md` |
| Cooking | Making — meals; fed by Fishing's catch | `systems/skills/cooking.md` |
| Alchemy | Making — potions | `systems/skills/alchemy.md` |
| Farming | Production — time-based, hub-based | `systems/skills/farming.md` |

- **Crafting makes the gathering kits** (and general goods).
  Kit-making is Crafting's work, not a separate skill.
- **Farming** is a production skill of a different shape from the
  rest: time-based, based in a dedicated area of the hub,
  producing resources for Cooking and Crafting. Its doc owns that
  shape; this doc only places it in the landscape.

## Settled: how a skill's progression gates making

Decided (Vira, 2026-12-07, skills talk-through):

- **A skill's own levels unlock its recipes.** What a maker can
  make grows with that making skill's level.
- **An individual crafted item can also be gated by a level
  requirement in the item's associated skill** — the skill the
  item belongs to in use, which may be a different skill from the
  one that makes it (a pickaxe is made by Smithing and can be
  gated on Mining). Builds differ through the player's overall
  skill mix, not through tracks inside a skill.
- How each skill *learns* its recipes differs by skill and is
  settled in each skill's own doc (Smithing learns Analyze-style;
  Cooking by trial and error plus occasional drops and NPC
  dialogue; Crafting's kit recipes drop in the dungeon).

## Settled: the gathering skills share one XP profile

Decided (Vira, 2026-12-07, skills talk-through — the carry
package accepted as the write-ups' working basis):

- The gathering skills (Fishing, Woodcutting, Mining, Foraging)
  share **one XP curve and rate profile**, differing in node
  mechanics and yields — identical in framework, different in
  feel, as the demo's gathering pair was.

## Settled: weapon abilities are not Skills

Decided (Vira, 2026-12-07, design inbox and combat talk-through;
gathering-slot reading confirmed settled by Vira the same day):

- Weapon and off-hand **abilities** are *not* Skills and are not
  part of this landscape: in the weapon/combat context, what might
  have been called weapon skills are called **abilities** instead,
  so the two systems never share a name.
- **Weapon and off-hand abilities are associated with types**, not
  with individual items. The hand-slot rules that decide how many
  abilities a build carries — two for a two-hander; one each for a
  one-hander and a sidearm — are settled in
  `design/systems/combat.md`.
- **Weapon abilities split into primary attacks and special
  attacks**: the primary attack is the weapon's basic attack and
  uses no mana; the special ability is the **special attack**, the
  equivalent of the demo's per-weapon special (mana cost as in the
  demo). A two-hander has **two special options** to choose from;
  a one-hander has **one special option** and its off-hand has
  another — and the available options for a one-hand combo may
  instead include a **second special option for the main-hand
  weapon**, in place of the off-hand's special. Whatever the
  options, the player equips **exactly one special at a time**,
  set in the **Abilities menu** (designed in
  `design/ui/menus-and-hud.md`); the full rules live in
  `design/systems/combat.md`.
- **Gathering tools do not consume weapon ability slots**
  (settled, confirmed by Vira): the gathering tool+kit occupy
  their own separate slot, so gathering never takes a weapon
  ability slot. The gathering skills' equipment — each tool and
  its paired kit, and the rule that the tool+kit loadout is
  locked before a run — is an inventory consideration, designed
  in `design/systems/inventory-and-gear.md`, not in the skill
  docs.

## Settled: co-op gathering synergies — one instance for now

Decided (Vira, 2026-12-07, design inbox and skills talk-through):

- Co-op-exclusive gathering synergies exist and are
  **intentionally without a solo fallback**. One instance is
  settled: a Fishing player can cook in-dungeon if a Woodcutting
  player is present with gear. The rest of the synergy matrix is
  **later, not adopted** — the instance's design lives in
  `design/systems/skills/cooking.md`. The session shape the
  instance lives in — a locked-party run — is settled in
  `design/systems/co-op.md`.

## Subject attachment

Under the subject-attachment rule (`design/architecture.md` §3),
each skill doc carries its own subject split as a small table:
which of the skill's things are DepthDriver subjects and which
are gamewide data. This doc does not re-ask the question per
skill.

## Questions this doc must answer

- How do skills grow beyond their recipe gates (acquisition,
  caps, and the rest of the growth shape)? The framework side of
  this — whether the run-XP fragment rule applies uniformly to
  gathering and crafting XP, skill caps, and where
  survivability/style scaling lives — belongs to
  `design/systems/progression.md`; this doc points at those
  questions and does not answer them.
- How do skills interact with meta progression
  (`design/systems/meta-progression.md`)?

## Demo reference

The demo shipped eleven mandatory skills, including Mining,
Woodcutting, and Smithing as full skills. The full game's
landscape is a different shape — four gathering skills, four
making skills, one production skill, all standalone — so the
demo's skill set is reference for the skills it shares with this
landscape, not a template for the landscape itself.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the skills system as settled here stands. The demo's numbers-level design underneath it — the XP gain model, the combat-level formula, the power-gain curves — does not port now; it is parked for a dedicated progression workshop at implementation time.

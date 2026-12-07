# Skills

Status: not started.

This is the **door doc for the skill system**: it introduces the
skill landscape and points to the individual doc for each skill.
Open the skill's own doc for its design; this doc owns only what is
true of skills as a whole.

The skill system at full-game depth. Settled stance: **carry over
with rework** — the demo's bounded set and its design docs are a
starting point; the depth is new design work.

## The skills

| Skill | Kind | Doc |
|---|---|---|
| Crafting | Umbrella skill — one progression, disciplines under it | `systems/skills/crafting.md` |
| Smithing | Crafting discipline | `systems/skills/smithing.md` |
| Cooking | Crafting discipline; fed by Fishing's catch | `systems/skills/cooking.md` |
| Kit-making | Crafting discipline; crafts the gathering kits from dungeon-dropped recipes | `systems/skills/kit-making.md` |
| Fishing | Gathering skill; feeds Cooking | `systems/skills/fishing.md` |
| Woodcutting | Gathering skill | `systems/skills/woodcutting.md` |
| Mining | Gathering skill | `systems/skills/mining.md` |

Weapon and off-hand **abilities** are *not* Skills and are not
part of this landscape: in the weapon/combat context, what might
have been called weapon skills are called **abilities** instead, so
the two systems never share a name. Their settled rules are below
as a pointer; the full design is in `design/systems/combat.md`.

The gathering skills' equipment — each tool and its paired kit, and
the rule that the tool+kit loadout is locked before a run — is an
inventory consideration, designed in
`design/systems/inventory-and-gear.md`, not in the skill docs.

## Settled: weapon abilities attach to types; Crafting is an umbrella skill

Decided (Vira, 2026-12-07, design inbox; gathering-slot reading
confirmed settled by Vira the same day):

- **Weapon and off-hand abilities are associated with types**, not
  with individual items. The hand-slot rules that decide how many
  abilities a build carries — two for a two-hander; one each for a
  one-hander and a sidearm — are settled in
  `design/systems/combat.md`.
- **Weapon abilities split into primary attacks and special
  attacks** (Vira, 2026-12-07, combat talk-through): the primary
  attack is the weapon's basic attack and uses no mana; the special
  ability is the **special attack**, the equivalent of the demo's
  per-weapon special (mana cost as in the demo). A two-hander has
  **two special options** to choose from; a one-hander has **one
  special option** and its off-hand has another — and the available
  options for a one-hand combo may instead include a **second
  special option for the main-hand weapon**, in place of the
  off-hand's special. Whatever the options, the player equips
  **exactly one special at a time**, set in the **Abilities menu**
  (designed in `design/ui/menus-and-hud.md`); the full rules live
  in `design/systems/combat.md`.
- **Crafting is one umbrella skill**, with **Smithing, Cooking, and
  Kit-making** as disciplines specializing underneath it — one
  Crafting progression, not three parallel skills. The umbrella is
  designed in `design/systems/skills/crafting.md`; Crafting's single
  progression track is recorded in `design/systems/progression.md`.
- **Gathering tools do not consume weapon ability slots**
  (settled, confirmed by Vira): the gathering tool+kit occupy their
  own separate slot, so gathering never takes a weapon ability
  slot.

## Questions this doc must answer

- What is the full skill set beyond the docs above, and how do
  skills grow (acquisition, ranks, synergies)?
- How does specialization inside Crafting's one progression work —
  how deep can a discipline run before it is its own track in all
  but name? (The umbrella's side of this question lives in
  `design/systems/skills/crafting.md`.)
- How do skills interact with progression and meta progression?
- Which skills are DepthDriver subjects, and which are pure game
  data under the subject-attachment rule?

## Demo reference

The demo's skills design family.

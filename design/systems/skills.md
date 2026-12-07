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

Weapon and off-hand skills are part of this landscape too; their
settled rules are below, and the hand-slot rules they hang off are
settled in `design/systems/combat.md`.

The gathering skills' equipment — each tool and its paired kit, and
the rule that the tool+kit loadout is locked before a run — is an
inventory consideration, designed in
`design/systems/inventory-and-gear.md`, not in the skill docs.

## Settled: weapon skills attach to types; Crafting is an umbrella skill

Decided (Vira, 2026-12-07, design inbox; gathering-slot reading
confirmed settled by Vira the same day):

- **Weapon and off-hand skills are associated with types**, not with
  individual items. The hand-slot rules that decide how many skills
  a build carries — two for a two-hander; one each for a one-hander
  and a sidearm — are settled in `design/systems/combat.md`.
- **Weapon skills split into primary attacks and special attacks**
  (Vira, 2026-12-07, combat talk-through): the primary attack is the
  weapon's basic attack and uses no mana; the second skill is the
  **special attack**, the equivalent of the demo's per-weapon special
  (mana cost as in the demo). A two-hander has **two special
  options** that can be set in its special slot; a one-hander has
  **one special option** and its off-hand has another. The off-hand's
  special slot may instead hold a **second special option for the
  primary weapon** — the off-hand gives up its own special to deepen
  the main-hand weapon's set. (This restates the earlier
  design-inbox wording, "a second primary weapon skill", in
  primary/special terms; the full rules, and the still-open question
  of how a combo's two specials map onto the controls, live in
  `design/systems/combat.md`.)
- **Crafting is one umbrella skill**, with **Smithing, Cooking, and
  Kit-making** as disciplines specializing underneath it — one
  Crafting progression, not three parallel skills. The umbrella is
  designed in `design/systems/skills/crafting.md`; Crafting's single
  progression track is recorded in `design/systems/progression.md`.
- **Gathering tools do not consume weapon skill slots** (settled,
  confirmed by Vira): the gathering tool+kit occupy their own
  separate slot, so gathering never takes a weapon skill slot.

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

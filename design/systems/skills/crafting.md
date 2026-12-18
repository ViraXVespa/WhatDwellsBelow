# Crafting

Status: not started.

Crafting is a **standalone making skill**: it has its own
progression, like every other skill. The skill landscape as a
whole is introduced in the skills door
(`design/systems/skills.md`) (codemap row:
CM-systems-skills-crafting).

An earlier framing of Crafting as an umbrella skill over
disciplines (Smithing, Cooking, Kit-making) was corrected by Vira
on 2026-12-07 and is **not** the design: there is no umbrella
anywhere in the landscape. Smithing, Cooking, and Alchemy are
standalone skills of their own, and kit-making is not a separate
skill at all — it is Crafting's work, designed in this doc.

## Settled: Crafting is a standalone skill

Decided (Vira, 2026-12-07, skills talk-through):

- **Crafting is one of the nine skills, standalone**, with its
  own progression. It is a making skill: its work is producing
  goods, above all the gathering kits (below).
- Crafting's progression is its own track, recorded on the
  progression side in `design/systems/progression.md` — the same
  standing every skill has, not a shared pool over other skills.

## Settled: Crafting makes the gathering kits, from dungeon recipes

Decided (Vira, 2026-12-07, design inbox; the kit content folded
in from the former kit-making stub the same day):

- **Crafting crafts the gathering kits** — the Tackle Box, Lumber
  Toolsack, and Prospector Kit that pair with the gathering
  tools.
- **Kit recipes drop in dungeons.** A kit is therefore dungeon
  loot (the recipe) turned into crafted gear (the kit) that
  enables deeper gathering — the loop closes through Crafting.
- Crafting owns the *crafting* of the kits. The pairings
  themselves, and the rule that a tool+kit loadout is locked
  before a run, are an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`. The kits and recipes as
  items are content, covered in
  `design/content/items-and-equipment.md`.

## Settled: Crafting also makes general goods

Decided (Vira, 2026-12-07, design inbox):

- Beyond the kits, **Crafting is the general making skill**: the
  kits are its named specialty, not its whole list. What else is
  on the list is a question below, not a settled boundary.

## Settled: how levels, recipes, and item gates work

Decided (Vira, 2026-12-07, skills talk-through — a landscape
rule, recorded here as it applies to Crafting):

- **A skill's levels unlock its recipes.** Reaching new Crafting
  levels is how Crafting's recipe list grows; the dungeon-dropped
  kit recipes above arrive on top of that rule, not instead of
  it.
- **A crafted item can be gated by a level requirement in the
  item's associated skill** — the skill the item belongs to, not
  necessarily the skill doing the crafting. A kit for a gathering
  skill can therefore ask for depth in that gathering skill
  before Crafting may make it. Builds differ through the player's
  overall skill mix.

## Settled: Smithing makes the tools, Crafting makes their kits

Decided (Vira, 2026-12-07, design inbox and skills talk-through):

- The gathering equipment splits across two making skills:
  **Smithing makes the gathering tools** (its list is designed in
  `design/systems/skills/smithing.md`) (codemap row:
  CM-systems-smithing), and **Crafting makes the
  kits** that pair with them. Neither skill does the other's half
  of the pair.

## Questions this doc must answer

- What does Crafting make beyond the three settled kits — the
  general-goods list?
- How do kit recipes drop (which floors, which sources, how
  often), and can a recipe be missed or repeated?
- Where do craft materials and recipes live as data under the
  subject-attachment rule (`design/architecture.md` §3) — which
  are DepthDriver subjects, and which are gamewide data?

## Demo reference

The demo had no crafting system at this depth; this is new design
work for the full game.

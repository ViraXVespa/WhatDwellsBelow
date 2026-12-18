# Smithing

Status: not started.

Smithing is a **standalone making skill** with its own
progression — one of the nine skills in the landscape the skills
door doc states (`design/systems/skills.md`). It is not a
discipline of any other skill, and no progression is shared with
another skill (codemap row: CM-systems-smithing).

## Settled: split identity — the forge rolls gear, Smithing makes metalwork

Decided (Vira, 2026-12-07, skills talk-through):

- **The forge keeps gear-rolling.** The forge is a hub system
  whose design — Analyze, holds, quality, locks — belongs to
  `design/systems/inventory-and-gear.md`. Smithing does not
  swallow it.
- **Smithing keeps its demo modifier layer on the forge:**
  Smithing's level bends the forge's quality, cost, and
  craft-beat effects, as it did in the demo.
- **Smithing is also a maker in its own right** — of the
  **non-gear metal list**: gathering tools, tool upgrades, and
  fittings/reinforcements.
- The line is drawn explicitly: *gear rolls = the forge system;
  tools and metal goods = Smithing; Smithing's level also bends
  the forge.*
- **Smithing makes the tools; Crafting makes their kits.** A
  gathering tool and its paired kit come from two different
  making skills — Smithing for the tool itself, Crafting for the
  kit (`design/systems/skills/crafting.md`).

## Settled: how Smithing learns and gates its recipes

Decided (Vira, 2026-12-07, skills talk-through):

- **Smithing learns its recipes Analyze-style**, the way gear is
  learned at the forge: by analyzing items, not by drops or
  experiment.
- Under the landscape rule (skills door doc), **Smithing's own
  levels unlock its recipes**, and an individual item can be
  **gated by a level requirement in its associated skill** — a
  pickaxe is made by Smithing and can be gated on Mining.

## Subject split

Under the subject-attachment rule (`design/architecture.md` §3):

| Smithing's things | Home |
|---|---|
| The makeable items themselves — tools, tool upgrades, fittings | DepthDriver subjects (item content; `design/content/items-and-equipment.md` owns the taxonomy) |
| A specific item's requirements where they are genuinely that item's own (e.g. its associated-skill gate) | With the item's subject record |
| The framework numbers — the modifier layer's effect rates, the Analyze-learning rules, XP rates | Gamewide data in this repo |

## Questions this doc must answer

- What is the full non-gear metal list beyond the settled
  categories (gathering tools, tool upgrades, fittings/
  reinforcements)?
- How does Analyze-style learning work for Smithing's own list in
  detail — what is analyzed, and what does analyzing yield?
- What are the modifier layer's effects and numbers at full-game
  depth (quality, cost, craft-beat)?

## Demo reference

In the demo, Smithing was **anvil only**: a passive modifier on
the forge (craft-beat, quality nudge, cost discount), fed XP by
forging and by recycling duplicate loot into permanent Smithing
XP. It made nothing of its own, and the demo had no recipes
anywhere — the forge itself was Analyze-gated. The full game
keeps that modifier layer and adds the maker identity above;
the demo's version is the floor, not the ceiling.

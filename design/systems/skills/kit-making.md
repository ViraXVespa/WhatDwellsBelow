# Kit-making

Status: not started.

Kit-making is a discipline of the Crafting umbrella skill — it
specializes inside Crafting's one progression rather than running a
parallel track of its own. The umbrella itself is designed in
`design/systems/skills/crafting.md`.

## Settled: Kit-making crafts the gathering kits, from dungeon recipes

Decided (Vira, 2026-12-07, design inbox):

- **Kit-making crafts the gathering kits** — the Tackle Box, Lumber
  Toolsack, and Prospector Kit that pair with the gathering tools.
- **Kit recipes drop in dungeons.** A kit is therefore dungeon loot
  (the recipe) turned into crafted gear (the kit) that enables
  deeper gathering — the loop closes through Crafting.
- Kit-making owns the *crafting* of the kits. The pairings
  themselves, and the rule that a tool+kit loadout is locked before
  a run, are an inventory consideration, recorded in
  `design/systems/inventory-and-gear.md`.

## Questions this doc must answer

- What does Kit-making make beyond the three settled kits?
- How do kit recipes drop (which floors, which sources, how often),
  and can a recipe be missed or repeated?
- Which of Kit-making's recipes and kits are DepthDriver subjects,
  and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? The kits and recipes as items are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no kit-making discipline; this is new design work for
the full game.

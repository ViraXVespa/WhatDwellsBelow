# Item and equipment content

Status: not started.

Items and equipment as **DepthDriver subjects**: weapons, tools,
consumables, and gear pieces, with their art and subject tunables
authored in DepthDriver. (The systems that use them are designed in
`design/systems/inventory-and-gear.md` and `design/systems/combat.md`.)

## Settled: starting weapons and off-hand types are item content

Decided (Vira, 2026-12-07, combat talk-through): the starting
weapon configurations picked at character creation (settled in
`design/systems/combat.md`) put these types in the item pool:

- **Two-handed weapon types:** great axe, greatstaff, longbow.
- **One-handed weapon types:** sword, wand, shortbow.
- **Off-hand types:** **shield, tome, and quiver** — the off-hand
  half of the one-hand combos (sword and shield, wand and tome,
  shortbow and quiver). Off-hands are types in their own right in
  the pool, carrying their own special options under the
  primary/special rules in `design/systems/combat.md`.

## Settled: gathering tools, kits, and kit recipes are item content

Decided (Vira, 2026-12-07, design inbox):

- The full item pool includes the **gathering tools** (for Fishing,
  Woodcutting, and Mining), their **paired kits** (Tackle Box, Lumber
  Toolsack, Prospector Kit), and the **kit recipes** that drop in
  dungeons and teach Kit-making to craft those kits. All three are
  content this doc covers as DepthDriver subjects or gamewide item
  data — which side each lands on is part of the question below.
- The pool likewise includes **fish and catch items** (Fishing's
  yield) and **meal items** (Cooking's output): the catch → ingredient
  → meal chain settled in `design/systems/skills/fishing.md` and
  `design/systems/skills/cooking.md` runs through items this doc
  defines.

## Questions this doc must answer

- What subject types and fields cover the full item pool, including
  rarity tiers above blue?
- For the gathering content above: which of tools, kits, recipes,
  catches, and meals are DepthDriver subjects with subject tunables,
  and which are gamewide data in this repo?
- How do gear art variants (slots, affix visuals) come through the
  pipeline?
- Which item data is subject data in DepthDriver and which is gamewide
  data in this repo?

## Demo reference

The demo's DepthDriver equipment/item type definitions and its shipped
item set (3 weapons, 2 tools, a small consumable list) as the floor,
not the ceiling.

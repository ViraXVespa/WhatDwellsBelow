# Cooking

Status: not started.

Cooking is a game system practised as a discipline of the Crafting
umbrella skill — it specializes inside Crafting's one progression
rather than running a parallel track of its own. The umbrella itself
is designed in `design/systems/skills/crafting.md`.

## Settled: Cooking is a Crafting discipline, fed by Fishing

Decided (Vira, 2026-12-07, design inbox):

- **Cooking is a crafting discipline like Smithing** — done through
  Crafting, not a gathering activity.
- **Fishing feeds Cooking:** what Fishing catches becomes meal
  ingredients for Cooking. The catch → ingredient → meal chain is a
  designed link between the two systems, not a coincidence of item
  lists. Fishing's side of the link is designed in
  `design/systems/skills/fishing.md`.
- Cooking has **no tool+kit pairing of its own**: the gathering
  tool+kit pairings and their per-run lock are an inventory
  consideration, recorded in
  `design/systems/inventory-and-gear.md`, and none of them belongs
  to Cooking.

## Questions this doc must answer

- What are Cooking's meal effects, and how are meals used — in-run,
  at the hub, or both? *Meal effects touch progression and the hub;
  the hub's shape is Vira's open question in `design/world/hub.md`.*
- How do Cooking's recipes arrive, and what does it cook besides
  Fishing's catch?
- Which of Cooking's ingredients and meals are DepthDriver subjects,
  and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? Meal and catch items themselves are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no cooking system; this is new design work for the
full game.

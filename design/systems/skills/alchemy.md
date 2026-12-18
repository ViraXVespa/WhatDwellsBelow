# Alchemy

Status: not started.

Alchemy is a **standalone making skill** — one of the nine
skills, with its own progression, like every other skill. The
skill landscape as a whole is introduced in the skills door
(`design/systems/skills.md`) (codemap row:
CM-systems-skills-alchemy).

## Settled: Alchemy crafts the potions

Decided (Vira, 2026-12-07, design inbox):

- **Alchemy is a skill of its own** (its own progression, outside
  any other skill) **crafting the different potions**.
- **Potions are charge-based.** A potion is not a stack of
  consumables spent one by one; it holds charges, and using it
  spends a charge.
- **Charges are recharged by drops from enemies and
  destructibles.** Potion recharge pickups drop in the dungeon,
  so a run's potion economy is fed by fighting and breaking
  things, not by restocking purchases alone.

## Questions this doc must answer

- What is the potion list — which potions exist, what each does,
  and how many charges each holds?
- Where do Alchemy's ingredients come from — gathering yields,
  Farming produce, dungeon drops, or some mix?
- How do Alchemy's recipes arrive? (The other making skills each
  have their own settled arrival rule — Smithing analyzes,
  Cooking experiments, Crafting's kit recipes drop; Alchemy's is
  unmade.)
- How do recharge drops divide between potions when several are
  carried, and is a drop a full recharge or a partial one?
- Which of Alchemy's ingredients and potions are DepthDriver
  subjects, and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? Potion items themselves are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no alchemy skill: its potions were count-based
vendor consumables. The charge-based model is new design work
for the full game.

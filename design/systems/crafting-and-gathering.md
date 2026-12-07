# Crafting and gathering

Status: not started.

Crafting and gathering as one interlocking pair of systems: gathering
takes tools (and their kits) into the dungeon and brings materials
back; crafting turns materials — including what gathering brings back —
into gear, meals, and more kits. This doc was added to the queue when
Vira's design-inbox decisions (2026-12-07) gave these systems their
settled shape; the decisions below are recorded here because no queued
doc owned them.

## Settled: Crafting is one umbrella skill with disciplines

- **Crafting is a single umbrella skill.** It has one progression;
  the disciplines under it specialize, they are not parallel skills
  with separate progression.
- The disciplines are **Smithing**, **Cooking**, and **Kit-making**.
- How discipline specialization works inside the one progression
  (shared ranks, per-discipline depth, or another shape) is still a
  design question for this doc — the umbrella structure itself is
  settled. Crafting's place in the wider skill system is recorded in
  `design/systems/skills.md`; its progression store belongs to
  `design/systems/progression.md`.

## Settled: Fishing and Cooking are systems, and they feed each other

- **Fishing is a game system** — one of the gathering activities
  below — and **Cooking is a game system** in its own right, practised
  as the Cooking discipline of Crafting.
- **Fishing feeds Cooking:** what fishing catches becomes meal
  ingredients for Cooking. The catch → ingredient → meal chain is a
  designed link between the two systems, not a coincidence of item
  lists.
- Cooking has **no tool+kit pairing of its own** (see the gathering
  pairings below): it is a crafting discipline like Smithing, done
  through Crafting, not a gathering activity.

## Settled: gathering tools pair with kits, and the pair locks per run

Each gathering activity pairs its tool with a secondary **kit**. The
kit is the in-world reason the pairing cannot be swapped mid-run: the
tool is only field-ready together with the kit that supports it.

| Gathering activity | Tool pairs with |
|---|---|
| Fishing | Tackle Box |
| Woodcutting | Lumber Toolsack |
| Mining | Prospector Kit |

- **Kits are crafted**, under the Kit-making discipline of Crafting,
  from **recipes that drop in dungeons**. A kit is therefore dungeon
  loot (the recipe) turned into crafted gear (the kit) that enables
  deeper gathering — the loop closes through Crafting.
- **The tool+kit loadout is locked before a dungeon run starts.**
  There is no mid-dungeon swapping of gathering tools or kits: what
  you bring is what you gather with for that run.
- The gathering loadout lives in a **separate slot of its own** — it
  never competes with the hand slots that hold weapons and sidearms
  (the hand-slot rules are settled in `design/systems/combat.md` and
  `design/systems/inventory-and-gear.md`).
- Fishing needs **water in dungeons** for its nodes. That is not a
  feature of this system: it is a requirement this doc places on the
  dungeon-generation retune, recorded where it belongs in
  `design/systems/dungeon-generation.md`.

## Questions this doc must answer

- What does each discipline actually make — Smithing's list beyond
  gear, Cooking's meal effects, Kit-making's list beyond the three
  settled kits — and how do recipes arrive apart from the settled
  dungeon drops for kit recipes?
- How does discipline specialization work inside Crafting's one
  progression?
- What does gathering look like moment to moment for each activity
  (nodes, timing, risk while gathering in a live dungeon), and what
  does each activity yield besides Cooking ingredients and craft
  materials?
- How are meals used — in-run, at the hub, or both — and what do they
  do? *Meal effects touch progression and the hub; the hub's shape is
  Vira's open question in `design/world/hub.md`.*
- Where do craft materials, catches, and recipes live as data under
  the subject-attachment rule (`design/architecture.md` §3) — which
  are DepthDriver subjects, and which are gamewide data?

## Demo reference

The demo's small shipped tool set (named in
`design/content/items-and-equipment.md`) as the floor, not the
ceiling. The demo had no crafting or gathering systems at this depth;
these are new design work for the full game.

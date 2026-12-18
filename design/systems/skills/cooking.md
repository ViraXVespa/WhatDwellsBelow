# Cooking

Status: not started.

Cooking is a **standalone making skill**: it has its own
progression, like every other skill. The skill landscape as a
whole is introduced in the skills door
(`design/systems/skills.md`) (codemap row:
CM-systems-skills-cooking).

An earlier framing of Cooking as a discipline of a Crafting
umbrella was corrected by Vira on 2026-12-07 and is **not** the
design: there is no umbrella anywhere in the landscape.

## Settled: Cooking is a standalone skill, fed by Fishing and Farming

Decided (Vira, 2026-12-07, design inbox and skills talk-through):

- **Cooking is its own skill** — a making activity with its own
  progression, not a branch of any other skill.
- **Fishing feeds Cooking:** what Fishing catches becomes meal
  ingredients for Cooking. The catch → ingredient → meal chain is
  a designed link between the two systems, not a coincidence of
  item lists. Fishing's side of the link is designed in
  `design/systems/skills/fishing.md` (codemap row:
  CM-systems-skills-fishing).
- **Farming feeds Cooking too:** the produce Farming grows is the
  other ingredient source (designed in
  `design/systems/skills/farming.md`) (codemap row:
  CM-systems-skills-farming). Cooking sits downstream of
  one gathering skill and one production skill.
- Cooking has **no tool+kit pairing of its own**: the gathering
  tool+kit pairings and their per-run lock are an inventory
  consideration, recorded in
  `design/systems/inventory-and-gear.md`, and none of them belongs
  to Cooking.

## Settled: recipes are learned by trial and error, drops, and dialogue

Decided (Vira, 2026-12-07, skills talk-through):

- **Cooking's primary way of learning recipes is trial and
  error** — the player experiments with ingredients and discovers
  what they make. Discovery by experiment is the system's
  identity, not a fallback.
- Recipes also arrive two other ways: **occasionally dropped by
  enemies**, and **unlocked through NPC dialogue**.
- This arrival pattern is Cooking's own. It deliberately differs
  from the other making skills' — Smithing learns analyze-style
  and Crafting's kit recipes drop in dungeons — so each making
  skill teaches the player a different rule for growing its list.

## Settled: the one co-op synergy — cooking in-dungeon

Decided (Vira, 2026-12-07, design inbox and skills talk-through):

- **A fishing player can cook in-dungeon if a woodcutting player
  is present with their gear** (their tool+kit). Cooking is
  otherwise practised outside the dungeon; the partner's presence
  and gear are what make the in-dungeon session possible.
- The synergy is **co-op-exclusive, intentionally, with no solo
  fallback**. A solo player does not get in-dungeon cooking by
  any other route.
- This is the **only adopted synergy**. A wider synergy matrix
  between skills is explicitly **later, not adopted** — no other
  pairing is designed or implied by this one.
- **Placed dungeon campfires must not enable solo discipline
  use.** A campfire a player finds or places in the dungeon does
  not substitute for the partner: that would leak the
  no-solo-fallback rule. (Campfires otherwise exist in the
  placement roster, per `design/systems/dungeon-generation.md`;
  this rule is about what they may not unlock.)
- **The session shape is settled** (Vira, 2026-12-07, hub
  chat): the synergy lives inside co-op's locked-party runs —
  the partner is a fellow party member in the same run, under
  the party lock in `design/systems/co-op.md`.

## Questions this doc must answer

- What are Cooking's meal effects, and how are meals used — in-run,
  at the hub, or both? *Meal effects touch progression and the hub;
  the hub's shape is Vira's open question in `design/world/hub.md`.*
- What does trial-and-error experimentation look like moment to
  moment — what does a failed experiment cost, and how does the
  game record a discovered recipe?
- What counts as "present" for the co-op synergy — same floor,
  same area, some nearer bound?
- What does Cooking cook besides Fishing's catch and Farming's
  produce?
- Which of Cooking's ingredients and meals are DepthDriver subjects,
  and which are gamewide data (subject-attachment rule,
  `design/architecture.md` §3)? Meal and catch items themselves are
  content, covered in `design/content/items-and-equipment.md`.

## Demo reference

The demo had no cooking system; this is new design work for the
full game.

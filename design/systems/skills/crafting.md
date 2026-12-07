# Crafting

Status: not started.

Crafting is a skill in its own right — and the umbrella over three
disciplines. This doc designs the umbrella; each discipline has its
own doc, reached from the skills door (`design/systems/skills.md`).

## Settled: one umbrella skill, three disciplines

Decided (Vira, 2026-12-07, design inbox):

- **Crafting is a single umbrella skill.** It has one progression;
  the disciplines under it specialize, they are not parallel skills
  with separate progression. Crafting's single progression track is
  recorded on the progression side in
  `design/systems/progression.md`.
- The disciplines are:
  - **Smithing** — `design/systems/skills/smithing.md`
  - **Cooking** — `design/systems/skills/cooking.md`
  - **Kit-making** — `design/systems/skills/kit-making.md`

## Questions this doc must answer

- How does discipline specialization work inside the one progression
  (shared ranks, per-discipline depth, or another shape) — how deep
  can a discipline run before it is its own track in all but name?
- How do recipes arrive, apart from the settled dungeon drops for kit
  recipes (recorded in `design/systems/skills/kit-making.md`)?
- Where do craft materials and recipes live as data under the
  subject-attachment rule (`design/architecture.md` §3) — which are
  DepthDriver subjects, and which are gamewide data?

## Demo reference

The demo had no crafting system at this depth; this is new design
work for the full game.

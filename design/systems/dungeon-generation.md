# Dungeon generation

Status: not started.

Procedural floor generation and streaming. Settled stance: **port with
rework** — a working generator with streaming is worth porting; the
rework is biome and floor breadth, and DepthDriver tilesets instead of
one-complex scope.

## Settled: water for fishing nodes is part of the retune

Decided (Vira, 2026-12-07, design inbox):

- **Dungeons contain water, and fishing nodes live in it.** This is
  not a standalone feature and not a separate task: it is a
  requirement folded into the **general dungeon-generation retune
  that happens at DepthDriver integration time**, alongside the
  DepthDriver tileset work below.
- Until that retune, this stays a recorded requirement, not a design
  to build early. Fishing itself is designed in
  `design/systems/crafting-and-gathering.md`; this doc owns where the
  water and the nodes are placed when the retune comes.

## Questions this doc must answer

- What of the demo generator ports as-is, and what is reworked for
  multiple biomes and a full game's floor count?
- When the retune comes: how does water sit in generated floors
  (which biomes and floor shapes carry it, how often fishing nodes
  appear), without breaking the generator's room and streaming
  rules? *Which biomes exist at all is Vira's open question in
  `design/world/biomes-and-regions.md`.*
- How are floors structured at full scope (per `design/world/biomes-and-regions.md`)?
- How do generated spaces consume DepthDriver tilesets and props?
- Dungeon spaces are **code-built** (generated content), per the
  hybrid stance in `design/architecture.md` §12 — decided, not open.

## Demo reference

The demo's dungeon generation design and the generator itself — the
porting source.

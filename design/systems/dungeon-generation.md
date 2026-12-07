# Dungeon generation

Status: not started.

Procedural floor generation and streaming. Settled stance: **port with
rework** — a working generator with streaming is worth porting; the
rework is biome and floor breadth, and DepthDriver tilesets instead of
one-complex scope.

## Questions this doc must answer

- What of the demo generator ports as-is, and what is reworked for
  multiple biomes and a full game's floor count?
- How are floors structured at full scope (per `design/world/biomes-and-regions.md`)?
- How do generated spaces consume DepthDriver tilesets and props?
- Dungeon spaces are **code-built** (generated content), per the
  hybrid stance in `design/architecture.md` §12 — decided, not open.

## Demo reference

The demo's dungeon generation design and the generator itself — the
porting source.

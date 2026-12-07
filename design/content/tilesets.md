# Tilesets

Status: not started.

Tileset production through DepthDriver. Settled stance: **rebuild
around DepthDriver** — DepthDriver has biome/building types and tile
seam tooling; the demo's tiles came from the legacy pipeline for a
single complex.

## Questions this doc must answer

- What tileset does each biome need, and how are they produced and
  seam-checked through DepthDriver?
- What tile size and canvas conventions does the full game use? (The
  demo's DepthDriver config used a 128 px canvas / 256 px source —
  confirm or change here.)
- How do tilesets reach the generator (`design/systems/dungeon-generation.md`)?

## Demo reference

The demo's tile set and its DepthDriver biome/building type
definitions.

# Reference material — carried from the frozen demo

This tree is **reference material, not shipped content**. Nothing
here is game content and nothing here ships: the game builds from
DepthDriver's export only. The material lives here so the
DepthDriver implementation work (Phase 5's content flows, the
M.3 generation checklist) has the demo's reference base inside
this repo instead of reaching back into the frozen demo.

Provenance: copied 2026-12-07 from the frozen demo
(WhatDwellsBelow-demo, v1.0.0) under roadmap item M.2, per
Vira's scoping rulings recorded in
`protocol/dd-integration-roadmap.md`. The demo repo remains
frozen and untouched; these are copies. The `.gdignore` in this
folder keeps Godot from importing any of it — reference bytes
are never game assets.

## What is here

- **`demo-src/`** — the demo's `_src/` tree, carried verbatim
  (336 files, ~98 MB; renamed only at the root). The demo's
  pre-export source layer: source sprites per category, 22 mp4
  source clips, the `truth/` pngs, UI sources, `new_bibles/`
  (the locked characters' bible sources), and `manifest.json`.
- **`bibles/`** — the locked character bible sheets from the
  demo's shipped assets: `bible_locked_female.png`,
  `bible_locked_male.png`, `gdd_reference_bible.jpg`. The
  identity reference for the Phase 9 restyle of the locked
  characters to the fidelity lock (see
  `design/ui/character-creation.md`, which also records the
  female character's preservation requirement).
- **`hub-frames/`** — the demo hub's authored frame art
  (62 pngs): the baseline reference for the new hub screens'
  look.
- **`vfx-seed/`** — the demo's fx pngs (`arrow`, `crack`,
  `dummy`, `lightning`) and baked pngs (`ground_wear`,
  `hub_light`): the seed reference for the vfx content
  category, which stands as its own category for the
  migration and the checklist by M.2's ruling.
- **`demo-style/`** — the demo's DepthDriver style scaffolding
  (`checks.yaml`, `stages.yaml`): the demo's *stated* style,
  against which the new game's fidelity-locked style differs
  deliberately. (The demo's global style prompt lives in its
  own `depthdriver.toml` and was not carried; the new game's
  style lock is its own, in `depthdriver/style/`.)

## What is deliberately not here

By ruling, not by oversight:

- **The ink font** (`assets/ui/journal/ink.ttf` in the demo)
  is trashed — it does not carry; font choice belongs to the
  UI style doc's work without it.
- **The demo's `design/` corpus** stays with the frozen demo.
- **Debug/playtest tooling and `_out/`** migrate nothing.
- **Shipped game assets generally** (sprites, tiles, UI art,
  audio files) do not carry as content. Phase 5 re-authors
  content as DepthDriver subjects with this material as
  reference; M.3 turns the remainder into the tracked
  generation checklist.

## Still owed against M.2

**"Bitter"** (Vira's composition) carries over as game music
by ruling, but the demo repo holds no audio file for it —
only external links and the loop rule (offset 15.52 s) in the
demo's design doc. Sourcing the file remains M.2's open
piece, recorded in the roadmap so it is not silently missed.

# What Dwells Below — agent protocol

Status: seed. The rules settled before the rebuild starts. This file
grows the way the demo's protocol did — by decisions, not by drift.

## Two doc locations

- **Game design docs** live in `design/`; **agent protocol docs** live
  in `protocol/`. Each is easy to navigate on its own terms: design docs
  describe the game; protocol docs describe how agents work here. Never
  mix the two in one file.
- Associated design files are organized into **subdirectories** by area
  (`design/systems/`, `design/content/`, `design/world/`, `design/ui/`,
  `design/graphics/`), not piled in one flat folder.
- `design/README.md` is the design index — the queue of design docs to
  be written. `protocol/README.md` indexes the protocol docs.

## References

- Design docs **never name code file paths**. They reference codemap
  rows; the codemap (`design/codemap.md`) is the one place that maps
  design areas to code. When code moves, only the codemap changes.

## Architecture

- **The App state-hub pattern is banned.** No single autoload that every
  system reaches into. Start from a services split: systems own their
  state and talk through narrow seams.
- Content comes from **DepthDriver's export only** — no second content
  pipeline, no bridge formats.
- Data placement follows subject attachment: anything tied to a
  DepthDriver subject lives with that subject's record in DepthDriver
  (tuned through `dd` calls); gamewide data lives in this repo as
  per-subject data files with a schema and a lookup command.
- The generic dev-harness tooling (smokes, shots) lives in
  WhatDwellsBelow-tools and drives the game externally. The AI
  playtester is game-specific and lives in this repo, in a separated
  non-shipping area — never woven through the game tree.

## Versioning

- This repo's versioning starts at **0.1.0**. The changelog starts with
  `0.1.0.md` — the first entry is written when the first change ships,
  not before.

## Working shape

- Design first: a system's design doc exists before its code.
- Demo code is reference, not a source tree. Port with rework where the
  plan says port; rewrite where it says rewrite; check everything either
  way.
- DepthDriver is a coupled sibling checkout (protocol/coupling.md),
  not a submodule. It is editable in place for real-use fixes — in
  its own checkout, beside this one; those fixes land in DepthDriver
  through DepthDriver's own PR process.

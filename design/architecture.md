# Architecture

Status: foundation. This document records the architecture rules that are
already settled by Vira's decisions (2026-12-06 / 2026-12-07). It is a
rules document, not a system design: where a choice is still Vira's to
make, the open question is named instead of answered.

Design docs never name code file paths; they reference codemap rows in
`design/codemap.md`.

## 1. Services, not a state hub

- **No single state-hub autoload.** The demo's App pattern — one autoload
  accumulating settings, run state, and services, which the whole game
  reached into — is banned from day one.
- Systems own their state and talk through narrow seams. The starting
  shape is the services split the demo's repair ended at (for example a
  standalone localization leaf, flow constants held apart from state, a
  host-first store API), expressed as separate services rather than one
  cluster.
- Any new cross-system dependency is a designed seam, recorded in the
  relevant system doc — not a reach into a shared hub.

## 2. Content: DepthDriver export is the only source

- All game content (art and the content built on it) enters this repo
  through **DepthDriver's export**, and through nothing else. There is no
  second content pipeline and no bridge format; the demo ran three
  pipelines in parallel and only the legacy one ever carried content —
  that ambiguity does not get inherited.
- A single reader consumes the export. No system reads content from
  anywhere else, and no art is referenced by ad-hoc paths the way the
  demo's shipped sprites were.
- DepthDriver is a submodule of this repo (added when the build starts),
  editable in place so real-use issues can be fixed on the spot; those
  fixes land back in DepthDriver through DepthDriver's own PR process.

## 3. Data placement: the subject-attachment rule

- **Subject-related tunables live in DepthDriver**, with the subject's
  record. DepthDriver is the one-stop location for everything about its
  subjects; tuning a subject is a `dd` MCP call, not a repo hop.
- **Gamewide data, and anything not tied to a specific subject, lives in
  this repo** as per-subject data files with a schema and a lookup
  command — never as giant code-as-data tables of the kind the demo's
  balance schemas became.
- If a piece of data's home is unclear, the test is attachment: is it
  about a DepthDriver subject, or about the game? The doc that introduces
  the data names which side it lands on and why.

## 4. The game talks to its playtester in packets

- The game emits **machine-readable game-state info packets** as a
  designed surface of the game itself.
- The local AI playtester (which lives with the dev harness in
  WhatDwellsBelow-tools) consumes those packets and **drives actual
  gameplay inputs**, replacing the demo playtester's limited internal
  decision system.
- The packet schema is a contract: it is designed in
  `design/systems/state-packets.md`, versioned, and changed by decision,
  not drift.

## 5. Character creation is the paperdoll testbed

- The game has a **character customization/creation flow**, designed in
  `design/ui/character-creation.md`.
- That flow doubles as the testbed for DepthDriver's paperdoll /
  customization system: it is where DepthDriver's customization support
  is exercised and verified in-game. Gaps it exposes are DepthDriver
  feedback, not things to work around silently in the game.

## 6. Platform and distribution

- **Xbox is the primary development target.** Design and performance
  budgets are set against it.
- Builds are distributed via **itch.io**. The itch.io integration is set
  up when the repo starts exporting builds.
- **No web target**: no GitHub Pages game build, no compatibility layer,
  no WebGL constraints on design. (The Pages site on this repo's name is
  only a redirect shim to the demo; it serves no game content.)
- **No archive systems in this repo.** The demo repo is the only archive.

## 7. Localization from the start

- The game is multi-language from the start. All player-visible strings
  are externalized into string data — never embedded in code — so the
  translation pipeline works over data files.
- Translations are produced by an **automated translation pipeline** over
  that string data, with a starter set of common languages.
- *Open question (Vira's): the final starter language list.* The pipeline
  design in `design/systems/localization.md` cannot be finished until
  the list is picked.

## 8. Quests: expand the rolled-errand model

- The full game's quest system is an **expansion / complete rework of the
  demo's rolled-errand model** — a system build. Authored story chains
  are not the base mechanism (story and dialogue exist as their own
  design area; see `design/world/story-and-dialogue.md`).

## 9. Scope: the demo's non-goals are lifted

The full game is full scope. Explicitly in scope, all of which the demo
excluded by design: **meta progression, hub upgrades and growth, rarity
above blue and endgame gear, story and dialogue, and more biomes and
regions.** The design index is sized for this scope; no design doc may
quietly re-impose a demo bound.

## 10. Port / rewrite stance (settled)

- **Port with rework:** the combat core, the dungeon generator, and the
  lighting stack — the expensive-to-rediscover cores. Rework means
  DepthDriver-fed data and full-game scale, not a copy of demo scope.
- **Rewrite around DepthDriver:** the data, UI, and content layers.
- **Do not port:** the App cluster (see §1), the legacy media pipeline,
  the unified-pipeline bridge format, the demo's archive material.
- Everything ported is re-checked for bugs, inefficiencies, and
  improvements as it is rebuilt; demo code is reference, not a source
  tree.

## 11. Tooling boundary

- The dev harness (smokes, playtest, shots) lives in WhatDwellsBelow-tools
  and drives the game from outside. This repo's tree stays game-only; the
  demo's third-of-the-tree debug folder does not recur.
- The portable Godot testbed for DepthDriver (a DepthDriver-side
  deliverable) is consumed here as its first user: it is how DepthDriver's
  in-game implementation gets tested and debugged from this repo.

## 12. Open questions this document does not decide

- The starter language list (§7) — Vira's.
- Whether levels and menus stay code-built or move to authored scenes.
  The demo built nearly everything in code (7 scenes total) and paid for
  it; the full game's stance is a design decision, to be made in the
  dungeon-generation, hub, and menus-and-hud docs — not inherited by
  default.
- Changelog mechanics for this repo. The demo's changelog discipline
  carries over in spirit, but its CI needs rework and Vira will outline
  the current issues when that work starts; until then no changelog
  format is fixed here.
- The generic fidelity reference for DepthDriver (a fixed set of
  content-neutral generation cases used as a regression yardstick while
  this repo field-tests DepthDriver) is Muse's recommendation, recorded
  in the split plan, awaiting Vira's confirmation.

# What Dwells Below

**Something dwells below. This game won't tell you what.**

You are a delver. Again and again you descend into a shifting
dungeon — fight, gather, mine — and try to get back out with what
you're carrying. Death loses almost all of it. A clean extraction
banks permanent progress. Between runs, the guild hub of Vylenheim
grows with your character: a forge, a vendor, a farm, a notice
board, and a very long way down still to go.

**Play it:** [viraxvespa.itch.io/wdb](https://viraxvespa.itch.io/wdb)
— **0.1.0 lands January 1, 2027.** Pay what you want (default $5).
Gamepad recommended; keyboard and mouse work too.

**Found a bug?** Use the in-game Report Bug (Settings) — no GitHub
account needed, and you can opt in to email updates on your report.
**Feedback?** Comments on the itch.io page are the front door;
announcements land in the itch devlogs. Player questions are
answered in the [FAQ](https://github.com/ViraXVespa/WhatDwellsBelow/wiki).

**New to the repo?** [What is WhatDwellsBelow?](docs/what-is-whatdwellsbelow.md)
— what this project is, in one page.

---

A dungeon-delving extraction RPG, rebuilt from scratch in Godot 4.8.

You are a delver employed by a trusted guild. Again and again you
descend into a shifting underground complex — fight, gather, and try
to extract with what you're carrying. Death loses almost all of it;
a successful extraction banks permanent progress. The surface is
slightly absurd and hopeful; the depths are dangerous, and grow more
hostile the deeper you go.

The vertical slice that proved the game out lives in
[WhatDwellsBelow-demo](https://github.com/ViraXVespa/WhatDwellsBelow-demo)
— frozen, playable, and kept as the referential base for this rebuild.
Nothing is copied from it on trust: systems are ported only where the
audit and the design both say so, and everything is re-checked for
bugs, inefficiencies, and improvements as it is rebuilt.

## The game (design settled)

- **A finite descent.** 100 floors in 20 biomes of five floors each,
  every biome with its own art, feel, and roster — Guardians on every
  floor, Gate Masters at each biome's end, greater bosses every 25
  floors, and something waiting at floor 100. The demo's endless cycle
  survives as the endgame mode.
- **Vylenheim.** The guild's foothold on the surface: not a temporary
  camp but a hub that visibly grows with your character —
  milestone-gated construction, guild upgrades bought with
  Soulshards, a forge, a vendor, a notice board, a farm, and a
  dumpster of some significance.
- **Two rings of progression.** Within a run: descend at a chosen
  floor, explore, fight, gather, and get out through an Extraction
  Gate — or die, or voluntarily "Dispel" and keep only a fragment.
  Across runs: skills, combat progression, hub construction, and
  deepest-floor unlocks all grow permanently. One profile holds
  multiple characters, each with its own campaign.
- **Nine standalone skills** — Fishing, Woodcutting, Mining, and
  Foraging; Crafting, Smithing, Cooking, and Alchemy; and Farming —
  each with its own progression. No umbrella skill, ever.
- **A full branching narrative**, delivered in the world rather than
  in mandatory cutscenes, with all dialogue text flowing through the
  localization layer (nine languages from the start).
- **Co-op, designed in.** Online and local co-op for up to four
  players, inside dungeon runs only — hubs and campaigns stay solo,
  the party locks for the run, and guests bring their own characters.

The full design — pillars, systems, world, and content — lives in
[`design/`](design/README.md), starting with the
[overview](design/overview.md).

> Locked flavour, carried on purpose: the floor-1 empty-bag recap
> line — *"They lived just to die. What a waste."* — the voluntary
> exit always written "Dispel", and the credit splash's
> *Shamelessly Vibecoded with Grok*.

## Status

**Design complete; foundation and core systems built; content
generation is the phase ahead.** This is not yet a playable full
game, and nothing has been released — the version is pre-0.1.0.

In place and covered by the test suite:

- A Godot 4.7 project that boots to the title screen, with the
  hybrid scene structure (authored menu / hub / character-creator
  scenes; the dungeon floor built in code) and a closed roster of
  domain services instead of a state hub.
- The robust save scheme: one profile, multiple characters, run
  state that persists and resumes, per-store schema versions with
  append-only migrations, golden saves, checksums, and rotating
  backups.
- Localization from the start: keyed string data in nine languages,
  with a deterministic offline translation pipeline whose machine
  drafts are marked as drafts.
- The progression framework, the quest board and generator,
  inventory and gear (six-tier rarity, rolled affixes, the forge
  book), combat in the hub practice yard, enemy behaviour
  primitives, gathering nodes, the four making skills' recipe
  systems, and hub construction with guild upgrades.
- The dialogue runtime: authored conditions, interaction history,
  and player-facing decisions with options, all evaluated against
  facts the game owns.
- The DepthDriver seam: an export contract and reader, a pinned
  fixture export produced by the pinned DepthDriver, and the game's
  DepthDriver store stood up — 17 content types on the SQLite
  backend, the game-wide style lock approved as the generation
  baseline, and the fidelity reference in place.

Not yet: any DepthDriver subjects (the store is deliberately empty —
authoring and generating the game's content through DepthDriver is
the next phase), the real dungeon generator (today's floor is a
labelled placeholder), the character-creation and paperdoll system
(the integration's deliberate capstone), lighting's evaluation, and
co-op implementation (settled in design, not yet built).

## Setup

A fresh clone needs two steps beyond the checkout:

```
python3 tools/coupling.py setup
python3 tools/setup_testbed.py
```

The first couples this clone to its partners (DepthDriver and
GameRight as live sibling checkouts, advanced on every pull —
`protocol/coupling.md`). The second delivers the DepthDriver
Godot testbed out of the coupled DepthDriver checkout into
`dd_testbed/` in this tree (roadmap item 4.1): the copy in the
tree is the one that runs, refreshing it is re-running the
step — never hand-editing the copy — and re-running it whenever
the coupled tree has advanced past the delivered copy keeps the
copy current.

One optional per-clone extra: the DepthDriver store's readable
changelog (in `depthdriver/changelog/`) is regenerated by hand
as part of any store change — that manual discipline is what
the repo relies on (see "Settled: the store's readable history"
in `design/content/content-pipeline.md`). If you work on the
store often, DepthDriver's opt-in pre-commit hook automates it
in your clone — it regenerates and stages the changelog
whenever a commit stages the store database:

```
~/.venvs/depthdriver/bin/dd data install-changelog-hook --game .
```

(`dd` here and below is the coupled DepthDriver checkout's
executable, from the prescribed venv `tools/coupling.py setup`
builds as a view on that tree — see `protocol/coupling.md`.)

The hook installs into your clone's own `.git/hooks` (nothing in
this repo carries it) and runs your Python environment's
DepthDriver; delete its marked block in `.git/hooks/pre-commit`
to stop.

Tests are the Python suite in `tests/` (the Godot behaviour checks
run when `GODOT_BIN` points at a Godot 4.7.2 binary):

```
GODOT_BIN=<path to Godot 4.7.2> python3 -m unittest discover -s tests
```

## Direction (settled)

- **Full-game scope.** The demo's non-goals are lifted: meta
  progression, hub upgrades, rarity above blue, story and dialogue,
  more biomes.
- **Xbox is the primary development focus.** Platform builds are
  distributed via itch.io.
- **No web target.** No GitHub Pages build and no archive systems in
  this repo, so no compatibility layer and no WebGL constraints on
  design. (The `docs/` folder only carries a redirect shim from
  this repo's old Pages address to the demo.)
- **DepthDriver at the center.**
  [DepthDriver](https://github.com/ViraXVespa/DepthDriver)'s export
  is the only content source; subject-related data and tunables live
  with the subject's record in DepthDriver. DepthDriver enters this
  repo coupled as a live sibling checkout (see
  `protocol/coupling.md`), so it can be edited in place as real
  use surfaces issues — fixes land back in DepthDriver through
  its own PR process.
- **Tooling** lives in
  [GameRight](https://github.com/ViraXVespa/GameRight); the dev
  harness (gates, shots, proof tooling) drives the game from outside
  instead of living in the game tree. This game speaks GameRight's
  shot protocol — see `protocol/shot-protocol.md`.

See `AGENTS.md` for the agent protocol this repo works under.

## The family

This game doesn't stand alone. Its content is generated by
[DepthDriver](https://github.com/ViraXVespa/DepthDriver), the
local-first pipeline that turns descriptions into game-ready art
and data, and it's built day to day with
[GameRight](https://github.com/ViraXVespa/GameRight), the agent
coding harness that keeps the project's design, proof, and tooling
in order. All three projects are being built with AI agents, in
the open — if the game interests you, the tools that made it
might too.

## Roadmap

The program from here to the release — the contest is
the immediate goal, the **Dec 19 livestream** is when Vira's first
entry gets reviewed, and the game ships on itch.io on
**January 1, 2027** —
lives in [`design/roadmap.yaml`](design/roadmap.yaml), the single
source of truth; the block below is generated from it by
`gameright doc roadmap render`, and the full roadmap is
[ROADMAP.md](ROADMAP.md).

![roadmap](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/ViraXVespa/WhatDwellsBelow/main/roadmap-badge.json)

<!-- roadmap:begin -->
**17 of 53 pieces done (32%), and 14 stretch items beyond the plan.**

███░░░░░░░ 32%

- M1 — Landed prep: design, build queues, DD setup, ship tooling: 13 of 13 done (Done)
- M2 — The gate: DepthDriver readiness declaration (owned by the DepthDriver repo): 0 of 1 done (In Progress)
- M3 — The readiness-signal pickup: contract, fixtures, and ingest against the coupled DepthDriver: 1 of 5 done (In Progress)
- MT — The contest test set: contest characters in WDB style, in-engine: 0 of 3 done (Audited)
- M4 — Generation, core tier: Queue E checklist Steps 0-7 (core): 1 of 10 done (In Progress)
- M5 — Generation, bonus tier: simplest-first after core: 0 of 6 done (Audited)
- M6 — Game minimums: real floors, playable creation, run-end loss: 0 of 3 done (Audited)
- M7 — The ship: 0.1.0 goes live January 1, 2027: 1 of 9 done (In Progress)
- M8 — After the deadline: incorporation, polish, media refresh: 1 of 3 done (In Progress)
- M9 — Post-sprint: the public face (Marketing items): 0 of 0 done (Stretch)
- M0 — Standing: repo machinery — CI, gates, and doc-system health: 0 of 0 done (Stretch)

Full roadmap: [ROADMAP.md](ROADMAP.md)
<!-- roadmap:end -->

## Documentation

- **Design docs** live in `design/` — start at the
  [design index](design/README.md) and the
  [overview](design/overview.md); the
  [architecture doc](design/architecture.md) records the settled
  rules every system is designed under, and the
  [codemap](design/codemap.md) is the one place design areas are
  mapped to code.
- **Agent protocol docs** live in `protocol/`, indexed by
  `protocol/README.md` — including the
  [DepthDriver integration roadmap](protocol/dd-integration-roadmap.md)
  that sequences the work from here to the first build. The
  repo-root `AGENTS.md` is the entry point.
- **Changes** are recorded one plain-words entry per change in
  `changelog/unreleased/`, assembled into the root `CHANGELOG.md`
  at release; the guide is `changelog/README.md`.

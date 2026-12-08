# What Dwells Below

The full game, rebuilt from scratch.

The vertical slice that proved the game out lives in
[WhatDwellsBelow-demo](https://github.com/ViraXVespa/WhatDwellsBelow-demo)
— frozen, playable, and kept as the referential base for this rebuild.
Nothing is copied from it on trust: systems are ported only where the
audit and the design both say so, and everything is re-checked for bugs,
inefficiencies, and improvements as it is rebuilt.

## Status

Project skeleton landed: a Godot 4.7 project that boots to a main
menu, with the hybrid scene structure (authored menu / hub / character
creator scenes; the dungeon floor built in code), domain services
instead of a state hub, keyed string data, and the per-subject data
scaffold. No gameplay systems yet — combat, dungeon generation, and
lighting are built in design order. DepthDriver is present as the
`tools/depthdriver/` submodule (pinned; it sits under `tools/`,
behind that folder's `.gdignore`, so Godot never scans or imports
the tool repo's own assets; its export reader lands with the
integration pass).

## Setup

A fresh clone needs two steps beyond the checkout:

```
git submodule update --init
python3 tools/setup_testbed.py
```

The second delivers the DepthDriver Godot testbed out of the
pinned submodule into `dd_testbed/` in this tree (roadmap item
4.1): the copy in the tree is the one that runs, refreshing it is
re-running the step — never hand-editing the copy — and every
pin move re-runs it, so the copy always matches the pin. A pin
move itself follows `protocol/pin-move-checklist.md` — the
contract review, store template refresh, and fixture
regeneration that ride with the gitlink change.

## Direction (settled)

- **Full-game scope.** The demo's non-goals are lifted: meta progression,
  hub upgrades, rarity above blue, story and dialogue, more biomes.
- **Xbox is the primary development focus.** Platform builds are
  distributed via itch.io.
- **No web target.** No GitHub Pages build and no archive systems in this
  repo, so no compatibility layer and no WebGL constraints on design.
- **DepthDriver at the center.** DepthDriver's export is the only content
  source; subject-related data and tunables live with the subject's
  record in DepthDriver. DepthDriver enters this repo as a submodule
  when the build starts, so it can be edited in place as real use
  surfaces issues (fixes land back in DepthDriver through its own PR
  process).
- **Tooling** lives in
  [WhatDwellsBelow-tools](https://github.com/ViraXVespa/WhatDwellsBelow-tools);
  the dev harness drives the game from outside instead of living in the
  game tree.

See `AGENTS.md` for the agent protocol this repo works under.

## Documentation

- **Design docs** live in `design/` — start at the
  [design index](design/README.md), which is the queue of documents to
  be written, and the [architecture doc](design/architecture.md), which
  records the settled rules every system is designed under.
- **Agent protocol docs** live in `protocol/`, indexed by
  `protocol/README.md`. The repo-root `AGENTS.md` is the entry point.

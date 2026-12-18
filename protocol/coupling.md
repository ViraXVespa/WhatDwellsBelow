# The coupling — this repo's instantiation

WhatDwellsBelow is coupled with DepthDriver and GameRight under
the house pattern, whose home is DepthDriver's
`protocol/coupling.md` (DepthDriver #2112; the GameRight face is
GameRight's own instantiation). The pattern in brief: coupled
repos are live checkouts beside each other, never installed
copies and never submodules; each carries a `coupling.toml`
declaration, the identical `tools/coupling.py` (`setup` /
`advance` / `status`), and guarded `.githooks` shims that
fast-forward the partners on every pull and branch checkout — a
partner that cannot advance is a printed note, never a failed
pull.

This repo's face, stated in the pattern's four terms:

- **Residence** — the DepthDriver and GameRight checkouts sit
  beside this one (sibling clones of their own repos, declared in
  `coupling.toml`). This repo consumes both partners' tooling, so
  two prescribed venvs hold editable installs of the trees:
  `~/.venvs/depthdriver` views the DepthDriver tree (the `dd`
  tooling), and `~/.venvs/gr-hub-status` — the hub harness venv
  this repo's protocol already names — views the GameRight tree.
  The venvs are views, never copies: advancing a tree advances
  the tooling, and the gates name the tree's HEAD as provenance.
- **Forward carrier** — this repo's `.githooks/post-merge` and
  `.githooks/post-checkout` run `tools/coupling.py advance`,
  fast-forwarding each partner checkout to its origin main when
  it stands clean on its declared branch, and refreshing the
  consuming venv's install metadata when a tree moved. Every
  other state is a printed note and exit 0.
- **Reverse carrier** — the partners' own hooks return the act:
  DepthDriver's and GameRight's `tools/coupling.py advance`,
  run by their `.githooks` on their pulls, fast-forward this
  checkout the same way, each repo declaring this one as its
  partner in its own `coupling.toml` (advancement only — neither
  consumes this repo's code).
- **Edit flow** — there is no vendored copy of either partner to
  edit. DepthDriver fixes made from this setup are made in the
  DepthDriver checkout and pushed to the DepthDriver repo
  through its own doors (the root `AGENTS.md` rule — DepthDriver
  is editable in place for real-use fixes, landing through
  DepthDriver's own PR process — now names that checkout);
  GameRight work likewise in the GameRight checkout. This repo's
  own content pipeline reads DepthDriver's export from
  `depthdriver/` as before: the store is this repo's data, only
  the tool that produces it moved out of the tree.

Per-clone setup is one command — `python3 tools/coupling.py
setup` — and `python3 tools/coupling.py status` reads the
coupling's state. The pattern's guards, the CI form, and the
instantiation roster live in the pattern's home and are not
restated here.

Setup also takes `--partner <name>`: set up only the named
partner, with `--partner-path` naming its checkout. That is
the generated CI's form (one partner, one checkout — the
generated workflows install GameRight alone). The flag is
load-bearing, not decorative: without a real `--partner`
option, argparse reads the word as an abbreviation of
`--partner-path` and silently replaces the path with the
partner's name — the 2026-12-18 regeneration's first board
run cloned DepthDriver into a directory named `gameright`
that way, and the GameRight install then failed against the
wrong tree. An undeclared partner name is refused.

## What this supersedes

The `tools/depthdriver` submodule (PR #170) is retired: a
gitlink is a pin in effect, and the pin is abolished — the
ruling `protocol/depthdriver-auto-update.md` records stands,
and its mechanism is replaced by this coupling. The old hooks'
two side acts retire with it: the submodule update (there is no
submodule) and the harness venv's unpinned upgrade of published
GameRight copies (the venv now views the coupled tree; there
are no copies). CI carries the pattern's transient form on the
surfaces this repo owns outright (caps, checks, boot smoke,
export smoke): the workflows check the partner out at its main
under `.coupling/` and run `tools/coupling.py setup
--no-config --current`, so CI judges with the partners' mains
exactly as a coupled workstation does. The one exception is
the generated GameRight pair and its drift workflow, whose
conversion is owed as its own reconciliation —
`protocol/caps-ratchet.md` records it, with the reasons.

## Environment note

On hosts whose git is wrapped (the hub VM's agent shells force
`core.hooksPath=/dev/null` for plain invocations and quarantine
repo-local config keys), the hooks fire through the caller's
lever — `git -c core.hooksPath=.githooks pull` — and partner
resolution rides the declared sibling defaults, which the hub
layout satisfies (`~/workspace/DepthDriver` and
`~/workspace/GameRight` stand beside the hub clone). The
pattern's home states this in full; on an ordinary clone
the one-time config suffices as written. Worktrees of the hub
clone resolve partners by the same defaults from the hub clone's
directory level — run `setup` and `status` from the hub clone
itself, where the siblings stand.

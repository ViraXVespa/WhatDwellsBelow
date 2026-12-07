# Agent protocol

This directory holds the agent protocol docs for WhatDwellsBelow: how
agents work in this repo. Game design docs live in `design/`; the two
never mix in one file.

The entry point is the repo-root `AGENTS.md`, which carries the settled
rules in seed form. This directory is where protocol detail grows — by
decisions, not by drift, the same way the root seed did.

## Protocol docs

| Doc | Covers | Status |
|---|---|---|
| (root) `AGENTS.md` | The settled rules: doc locations, codemap references, architecture bans, data placement, versioning, working shape. | seed — in place |
| `changelog-mechanics.md` | How changes are recorded and versions are cut: entry files riding in each PR, versions derived from entries plus the latest tag, releases as tags on merge commits. | proposal — awaiting Vira's approval |

## Queued protocol work

- **Changelog mechanics.** The demo's changelog discipline (a plain-words
  entry per change, labels derived from one version stamp) carries over
  in spirit, but its CI needs rework. Vira outlined the demo CI's two
  issues on 2026-12-07, so the block on this work is lifted; both are
  requirements for whatever scheme replaces it:
  1. *No post-merge version commit.* In the demo, versioning creates a
     new commit (the CI stamp commit after a merge) that then has to be
     pulled — local clones drift after every version bump.
  2. *No forced merge style.* In the demo, versioning correctly requires
     PRs to be squash-and-merged — the merge style is forced by the
     versioning scheme.
  A scheme that avoids both is drafted in `changelog-mechanics.md`
  (proposal, awaiting Vira's approval). This repo's versioning starts
  at 0.1.0 (see root `AGENTS.md`).
- **Gates and checks for this repo.** The demo's prove/gates discipline
  is a keeper, sized down for a fresh repo. What the gates are, and how
  they split between this repo and WhatDwellsBelow-tools, is designed
  alongside the tools rebuild — not before it.
- **Generic fidelity reference (DepthDriver) — decided (Vira,
  2026-12-07).** The fidelity reference is a feature natively supported
  by DepthDriver — built into its studio, alongside the model review
  area — not an external pack maintained from this repo. Vira will
  create the actual references herself through the studio once it is
  live on her machine; this repo only consumes the feature while
  field-testing DepthDriver. DepthDriver-side implication: the feature
  is DepthDriver's to build.

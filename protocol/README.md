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
| `changelog-mechanics.md` | How changes are recorded and versions are cut, on GameRight's carried changelog capability (issue #396): entry files riding in each PR under `changelog/unreleased/`, the version named by the releaser at assembly into the root `CHANGELOG.md`, releases as tags on merge commits. Judged by `gameright doc changelog` — the generated `changelog` job on PRs, the hand-owned push audit and release-tag workflows beside it; the scheme's local record is `changelog/README.md`. The doc also records the 2026-12-07 settlement it descends from and decision #3's supersession. | carried — in force 2026-12-18 |
| `dd-integration-roadmap.md` | The tracked roadmap for integrating DepthDriver into the game: sequenced items with owners, dependencies, and states, from the integration spike to the first build and the itch.io pipeline. Kept current by the PRs that land its items. | living — updated by landing PRs |
| `telemetry-cloudflare-setup.md` | The live Cloudflare telemetry receiving setup (Worker endpoint contract, anonymity rules, D1 schema, read-back route, client guidance) — the contract the Phase 8.3 telemetry implementation is built against. The telemetry decision itself stays deferred to the 8.3 playtester design (`design/systems/state-packets.md`); this doc is infrastructure, filed 2026-12-07 at Vira's direction. | built + verified 2026-12-07 |
| `shot-protocol.md` | The game-side half of GameRight's shot protocol: the `--gameright-shot-*` flag family, scene routing over the real flow legs, save isolation, the return contract, and the step-op vocabulary (with the ops that refuse plainly until their content exists). The driver itself lives in GameRight. | settled — implemented 2026-12-07 |
| `pin-move-checklist.md` | The procedure every DepthDriver pin move follows, in order: target, contract review, submodule, store template refresh (with the settled deviations to preserve), testbed re-delivery, fixture regeneration, roadmap 1.1 update, verification. | **superseded 2026-12-11** by `depthdriver-auto-update.md` (the pin is abolished) |
| `depthdriver-auto-update.md` | The no-pin arrangement that replaced pin moves: the `tools/depthdriver` submodule tracks DepthDriver's main branch, committed `.githooks/` hooks update it automatically on pull/checkout, GameRight harness packages upgrade unpinned the same way, and the one-time per-clone setup (`core.hooksPath`) that turns it on. The ruling it records stands; its mechanism is superseded by `coupling.md`. | settled — in force 2026-12-11; mechanism superseded 2026-12-15 |
| `coupling.md` | This repo's instantiation of the house coupling pattern (the pattern's home is DepthDriver's `protocol/coupling.md`): DepthDriver and GameRight as live sibling checkouts, `coupling.toml` + the identical `tools/coupling.py`, guarded hooks advancing both partners on pull/checkout, the prescribed venvs as views on the trees, and the CI form. | settled — in force 2026-12-15 |
| `itch-ship-pipeline.md` | The itch.io ship pipeline: export templates (per-machine install), the two export presets, GameRight's carried ship form (`gameright ship export`), how a build is proven, and the release-time itch steps (page, upload, verification) that stay manual by design. | built + proven 2026-12-08; carried ship form adopted + re-proven 2026-12-21 |
| `queue-e-generation-checklist.md` | The M.3 work list: everything the content migration generates or implements through DepthDriver, as individually checkable entries in two tiers — Tier 1, the Condensed Core, executed first; Tier 2, Bonus Work, in the settled simplest-first order. Scope: maximal under the two-biome ruling (Vira, 2026-12-08). | living — updated by landing PRs |
| `caps-ratchet.md` | The caps protocol (issues #157, #396): the 10,000-byte floor declared in `design/routes.yaml`, GameRight's native baselines ratchet (the checks' own `design/file-cap-baseline.json` / `design/script-cap-baseline.json` as the sweep list, change-base judging on PRs, raises recorded on the entries), the hand-owned caps workflow, coupling.py's standing as baselined debt, and the recorded deviations from the generated GameRight CI with the drift check that guards the rest. | native — in force 2026-12-18 |
| `test-selection.md` | How this tree's tests are chosen (issue #372): every PR-time workflow runs on every PR with no `paths:` filter anywhere; the generated `affected-tests` job computes and runs a real selection as evidence that nothing consumes; the full suite stays unconditional until the regenerated GameRight CI form (GameRight #1010, #1012) lands the gate. | recorded — in force 2026-12-18; gating half staged |
| `check-surface.md` | The check-surface manifest (issue #394, plan step 48): the single record of what judges this tree — every CI job, the suite-runner entry, the local gates, and the absent-by-design records, with the generated workflow set as its spine and the tree's recorded deviations named in it. Amended in the same act as any change that adds, removes, or moves a check. | recorded — in force 2026-12-19 |
| `step51-verification.md` | The step-51 verification read-back (issue #373): the citation and selection settlement's counts re-measured live — design docs 40 of 41 citing (verified), suite citations 52 with the population corrected to 53 present files (one uncited successor suite named), and the codemap-keyed selection read as step 50's outstanding deliverable. | recorded — 2026-12-19 |

## Queued protocol work

- **Changelog mechanics — done, and since carried.** The demo's
  changelog discipline (a plain-words entry per change) carried over
  under the scheme settled 2026-12-07, and on 2026-12-18 the tree
  adopted GameRight's carried changelog capability in its place
  (issue #396): the entries stand in `changelog/unreleased/`, the
  record in the root `CHANGELOG.md`, judged by
  `gameright doc changelog`, with CI that checks entries on PRs,
  audits direct pushes to main, and places the release tag when a
  release PR merges. The local tool's retirement follows in its own
  act. This repo's versioning starts at 0.1.0 (see root
  `AGENTS.md`).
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

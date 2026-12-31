# The check surface — the manifest

Status: **recorded — plan step 48 (issue #394), 2026-12-19.**
Amended — plan step 52 (issue #376), 2026-12-19: A9 and A13
(the auto-render's retirement, and the drift read's new absence
judgement), D3 (the #738 note's departure with the workflow it
stood beside), D4 (the commit-time hook's adoption), and the
count below. One cross-reference corrected in the same act:
D1 named the drift check as A10; it is A9.
Codemap row: CM-tooling-repo-checks.

The single manifest of what judges this tree. Before this record,
the surface stood spread across nine workflow files, a suite
runner, and a set of local gates with no one place naming the
whole of it (issue #394, item W3). The generated workflow set is
the manifest's spine; every deviation from it is named here as a
decision on the record, and the drift check (A9) guards the rest.

Maintenance rule: a change that adds, removes, or moves a check
amends this manifest in the same act. The suite set under B1 is
taken from the runner's own discovery at each amendment, never
hand-kept — a hand-kept list is how a manifest goes stale.

## A. CI jobs — the workflows

| # | Check | Defined in | Trigger | Judges |
|---|---|---|---|---|
| A1 | Boot smoke | .github/workflows/boot-smoke.yml, job `boot` ("Boot smoke") | pull_request to main | The game still boots: Godot 4.8-stable downloaded and SHA512-verified, the project imports headlessly, and the boot smoke through game/main.gd's seam prints `WDB BOOT OK … data_problems=0`. |
| A2 | Caps (native baselines) | .github/workflows/caps.yml, job `caps`; protocol/caps-ratchet.md | workflow_dispatch (the weekly sweep's act); on pull_request the job stands in the course and judges nothing | File and script sizes against GameRight's native baselines ratchet, in the weekly sweep's act alone (the Author's rulings, 2026-12-29 and 2026-12-30: no size check runs in a pull request's course or a local gate; a PR carries measurement on its record, never a re-save or a size verdict): on workflow_dispatch, `gameright prove file-cap` / `script-cap` (coupled GameRight) judge a pristine git worktree of the head commit whole-tree — never the workspace, which carries the transient coupling checkout (see D2) — against design/file-cap-baseline.json and design/script-cap-baseline.json over the declaration in design/routes.yaml. A raise stands only with its reason and issue recorded on the baseline entry. |
| A3 | CLI contracts | .github/workflows/caps.yml, job `contracts`; `python3 -m gameright prove contracts` (coupled GameRight) | pull_request; workflow_dispatch | The tree's CLI contracts against GameRight's contract surface. A recorded placement (issue #186): the generated pair emits no contracts job for a tree that declares no doors, but the check passes against this tree and is wanted — so it stands hand-owned here, coupling both partners. |
| A4 | Checks suite | .github/workflows/checks.yml, job `checks` ("Checks suite (Python + GDScript behaviour checks)"); tools/run_checks.py; tools/check_selection.py | pull_request to main; push to main | The test suite, by suite — see B1. On a pull request the job first consumes A8's selection (coupled GameRight read by tools/check_selection.py): the whole suite on a full verdict, the selected suites on a subset — protocol/test-selection.md is the standing record (issue #372, plan step 50). On a push to main the whole suite runs unconditionally. Couples DepthDriver transiently at main (full history) so the provenance and testbed checks read the real tree, and GameRight transiently at main on pull requests for the selection; Godot 4.8 verified as in A1 and passed to the suites as GODOT_BIN. |
| A5 | Changelog (carried) | .github/workflows/gameright.yml, job `changelog`; `gameright doc changelog check --diff … --base-ref …` (coupled GameRight) | pull_request only | A change set's changelog entry under the carried GameRight capability: exactly one new entry in the root pool (changelog/unreleased/; the pool's size is the count of the files standing in it, read when needed and never hand-kept as a figure in this record), judged against CHANGELOG.md's seed and the tag chain, in the sequential derivation (no changelog/mode stands). The pool's move to root and this job's arrival are the changelog adoption's acts (PRs #415, #414); the local tool's PR check retired with the move. |
| A6 | Roadmap check | .github/workflows/gameright.yml, job `roadmap`; `gameright doc roadmap check --root .` (coupled GameRight) | pull_request; push to main; workflow_dispatch | design/roadmap.yaml's consistency — milestones, items, and their board references read clean. |
| A7 | Floor-check | .github/workflows/gameright.yml, job `floor-check`; `gameright prove floor-check --root .` | pull_request; push to main; workflow_dispatch | The language-version floors (the tree's declared minimums against what the code uses). |
| A8 | Affected-tests | .github/workflows/gameright.yml, job `affected-tests`; `gameright prove affected-tests --root . --base <base> --pr --run` | pull_request; push to main; workflow_dispatch | Which suites a change touches, by the carried selection over the declaration in design/affected.yaml — run and reported on the PR as the selection's evidence. Its verdict is consumed by A4 (plan step 50, issue #372): the Checks job reads the same selection and runs what it names. The codemap-keyed form step 48 named does not stand — the carried codemap machinery reads GameRight's design/code-map.md grammar, which this tree's codemap (design/codemap.md) is not; the gap and its revival trigger are recorded in protocol/test-selection.md. |
| A9 | Drift check | .github/workflows/gameright-drift.yml, job `drift`; tools/ci_drift_check.py | pull_request; workflow_dispatch | The generated checks workflow (gameright.yml) against a fresh generation, provisioning steps normalized away: an extra job, a missing kept job, or one changed check-surface line is drift. The three exempted jobs (load-graph, file-cap, script-cap) must be ABSENT. The retired auto-render workflow's absence is judged on the same read (step 52). Couples both partners. |
| A10 | Changelog push audit | .github/workflows/changelog-audit.yml, job `audit` ("Push audit"); `gameright doc changelog check --range <before>..<after>` (coupled GameRight) | push to main | The same entry discipline after the fact, over the pushed range, in the carried form on GameRight's audit pattern (re-pointed by PR #414 from the local tool's check-push); a failure opens a tracking issue naming the push and fails the run. |
| A11 | Release tag | .github/workflows/changelog-release.yml, job `tag` ("Place the release tag"); the carried check in release mode | pull_request closed (merged) | NOT a judge — release mechanics standing on the check surface: GameRight's release-tag pattern (placed by PR #414): the carried check runs over the merged PR's diff, and only a passing verdict in release mode places the `v<version>` tag on the merge commit (never moving an existing tag) and reports ships; a check that produces no verdict fails the run as a named state. Listed so the manifest names it as mechanics, not as a check. |
| A12 | Export smoke | .github/workflows/export-smoke.yml, job `export-smoke` ("Export smoke (both presets, exported boot matches source)"); `gameright ship export` (GameRight's carried ship form, installed from the coupled tree) | schedule (weekly, Mon 06:00 UTC); workflow_dispatch | Both export presets (Linux (proof), Windows Desktop) export through `gameright ship export` with checksum-verified Godot and templates, and the exported Linux build boots with the source tree's control line — the exported boot matches source. Not a PR gate. |
| A13 | Auto-render — RETIRED (step 52) | .github/workflows/gameright-autorender.yml (deleted); its replacement is the commit-time hook (see D4) | — | NOT a judge, and no longer a workflow: the bot that re-rendered the generated surfaces on every push to main and committed the results back. It could not succeed against protected main (issue #376: five consecutive failures, then silence, while the surfaces it kept fresh went stale — the roadmap renders stood a full done-count behind until this step's proof render caught them up). Retired under the GameRight #1213 settlement: generated files regenerate at commit time through the pre-commit hook `gameright setup hooks` installs (GameRight PR #1287) and ride the same commit; CI checks and never authors. The generator emits this file only under `setup ci --auto-render`, and the commit-time render never creates one — a standing file was the tree's opt-in, and this step withdrew it. The retirement also settles the workflows surface's place: while this file stood, the tree's commit-time set carried a workflows surface whose render writes the generator's undeviated pair — it does not honor this tree's recorded job deviations (D2's ground), and step 52's scratch proof watched it carry the exempt jobs back into gameright.yml on a roadmap commit. With the file gone, the workflows surface leaves the tree's declared set (the surfaces read baselines and roadmap alone), gameright.yml stands generated-once and owned thereafter, and its freshness route is the seat-carried regeneration the retired file's own header always named for workflow files, judged by the drift check (A9). If the auto-render is ever re-adopted, the gap reopens with it: GameRight's render honoring the declared-deviations form (GameRight #846) is the cure's shape there. The roadmap and baselines surfaces' commit-time renders stand proved on material in step 52's scratch proof. |

## B. The suite runner's set

| # | Check | Defined in | Trigger | Judges |
|---|---|---|---|---|
| B1 | Checks suite, by suite | tools/run_checks.py; the suites under tests/ | A4 in CI; by hand as `python3 tools/run_checks.py` (named modules run exactly those, in discovery order) | Each tests/test_*.py module as its own unittest invocation, in sorted order, every suite running even when an earlier one fails; the RESULT line and the job-summary table name every failing suite (issue #374). The named-modules form is A4's consumption shape: the selection's suites run through this same runner and reporting (issue #372). The Python suites in turn drive the tests/*_check.gd GDScript behaviour checks headlessly under Godot (each Python wrapper imports or launches its GDScript half — e.g. test_shot_protocol.py runs shot_protocol_check.gd and shot_artifact_check.gd), so the GDScript set is inside this entry, not a separate CI surface. A runner that examined nothing reports FAIL, never PASS (exit 2 on no suites). |

The set at this record, from the runner's own discovery
(`sorted(Path(tests_dir).glob("test_*.py"))`): **30 Python
suites** — test_ability_sets, test_bug_report,
test_check_selection, test_checks_runner, test_ci_drift_check,
test_combat, test_data_layer, test_dialogue, test_enemy_ai,
test_export_provenance, test_export_reader, test_flow_system,
test_gathering, test_hub_construction, test_hub_screens,
test_input_system, test_inventory_system, test_localization,
test_making, test_menus, test_packets, test_progression_system,
test_quest_system, test_recap_system, test_roster_system,
test_save_system, test_shot_protocol,
test_string_ingest, test_testbed_delivery,
test_translation_pipeline — driving **23 GDScript checks**:
ability_sets_check, bug_report_check, combat_check,
dialogue_check, enemy_ai_check, export_reader_check,
flow_service_check, gathering_check, hub_construction_check,
hub_screens_check, input_service_check, inventory_service_check,
loc_service_check, making_check, pause_menu_check,
progression_service_check, quest_service_check, recap_check,
roster_service_check, save_service_check, shot_artifact_check,
shot_protocol_check, swap_input_check.

One member of the set carries a history this manifest records:
tests/test_testbed_delivery.py's freshness half once read a
source path that does not exist in this tree and so skipped
unconditionally — a proof proving nothing. PR #406 cured it: the
suite now resolves the coupled DepthDriver tree the delivery's
own way (the CI form's transient .coupling/DepthDriver first, in
test_export_provenance's candidate order; tools/setup_testbed.py's
finder otherwise) and the comparison set is the delivery's own
shipped-set definition. Where no coupled tree stands, the suite
skips — and the skip states on its face that the freshness proof
did not run.

## C. Local gates — tools whose judging runs by hand or inside the suites

| # | Check | Defined in | Trigger | Judges |
|---|---|---|---|---|
| C1 | Data validation | tools/validate_data.py | By hand; pinned against the real tree by tests/test_data_layer.py (inside B1) | The per-subject data files and named sets under data/ against their declared schemas (design/architecture.md §3; codemap CM-systems-game-data names it the validator). |
| C2 | Packet validation | tools/validate_packets.py | By hand; pinned by tests/test_packets.py (inside B1) | State packets against playtest/packets/packet.schema.json — schema plus per-kind/per-phase rules, the version refusal, the latest-packet view (CM-systems-state-packets). |
| C3 | Translation check | tools/translate.py (`--check` form) | By hand; pinned by tests/test_translation_pipeline.py (inside B1) | The nine language tables' sync with the source keys — drafts for missing keys, orphans removed and reported, placeholder-token parity per key. |
| C4 | String-ingest check | tools/ingest_strings.py (`--check` form) | By hand; pinned by tests/test_string_ingest.py (inside B1) | The text-key junction: a derived `subject.*` key missing from the source table or holding different wording is dangling; a `subject.*` key no export entry derives is orphaned. |
| C5 | Changelog check / next, hand form | The carried capability (gameright doc changelog check / next, coupled GameRight) | By hand (the CI forms are A5, A10, A11) | Single entries' and the whole pool's well-formedness under the carried grammar, and the next version the chain derives. The local tool that once held this row (tools/changelog.py) retired with the adoption (PR #416), its two suites with it; the hand form is the carried command's, as the CI forms are. |
| C6 | Caps, the sweep's instrument form | `gameright prove file-cap` / `script-cap` (coupled GameRight), no --change-base | The weekly sweep's act alone — never a local gate on a change (the Author's rulings, 2026-12-29 and 2026-12-30) | The same baselines ratchet judged against the standing tree, run only inside the weekly sweep's pass (by hand when the sweep is run by hand); baselines are re-minted only there, by the checks' own `--save-baseline`, with a raise's reason and issue recorded on the entry (protocol/caps-ratchet.md). |
| C7 | Drift check, local form | tools/ci_drift_check.py (`--root .`) | By hand (the CI form is A9) | The same generated-workflow comparison, run in a local tree with the coupling provisioned. |
| C8 | Platform sweep | design/platform_cases.yaml; tests/platform_checks.py; `gameright prove platform` (coupled GameRight, GameRight #2291) | On demand, on Linux, Windows and macOS | The game imports and boots headlessly with `data_problems=0`, all three export presets build through `gameright ship export`, and on Linux, Windows and macOS the exported build for that platform boots with the source tree's line. Needs Godot 4.8 and its export templates. Not a PR gate. |

## D. Absent by design — recorded, so the manifest names the absences too

| # | Absent check | Record |
|---|---|---|
| D1 | load-graph job (generated set) | Absent from gameright.yml: the doors/routes surface is declined on the record of issue #135; design/routes.yaml exists here for the caps layer only. The drift check (A9) requires its absence. |
| D2 | The generated file-cap and script-cap jobs | Absent from gameright.yml: the generated script-cap job judges the transient .coupling checkout the coupling provisioning leaves in the tree (GameRight #1289). Their work stands in caps.yml's hand-owned caps job (A2), which judges a pristine worktree in the weekly sweep's dispatch act alone. When #1289 cures, the generated jobs return by regeneration and caps.yml's caps job retires in the same act. The drift check requires their absence until then. |
| D3 | A workflows-freshness job in gameright.yml | Deliberately none (issue #738): no PR-time job taxes a change for the committed generated copies' freshness; the landing machinery regenerates and verifies. The decision stood recorded in gameright.yml's own tail note while the auto-render workflow stood beside it; the generator writes that note only for a tree carrying the auto-render, so at step 52's retirement the note left the file with the workflow, and this entry is the absence's standing record now. |
| D4 | A pre-commit hook standing in the tree | None stands in the tree, by the mechanism's own form: the hook is the clone's own and is never committed. The adoption landed at step 52 (issue #376): `gameright setup hooks` (GameRight PR #1287) writes the generated pre-commit shim into the clone's hooks directory, and a commit touching a generated surface's inputs regenerates that surface through the same dispatch the merge resolver runs and stages what changed into the commit being made; a commit touching no generated input passes on one read. .githooks/ still carries only post-checkout and post-merge (coupling advancement) — the shim does not live there. On this house's VM the git wrapper moves a hooks directory holding a real hook aside before git starts, so there the hook's act is run by its own command (`python3 -m gameright.core.commitrender pre-commit`) ahead of the commit; on an unwrapped git the shim runs itself. The workflows surface's settled place is recorded at A13. |
| D5 | A shot tool of this tree's own | None exists: the shot driver is GameRight's (`gameright shot`, external), and only its game-side half (CM-systems-shot-protocol) lives here. Named because a manifest of the check surface that omits it would read as if the surface were whole. |

## Count

22 entries as listed: 13 CI entries (A1–A13, of which A11 is
named as non-judging mechanics, not a check, and A13 is the
auto-render's retirement record — 12 workflows stand), 1
suite-runner entry (B1, carrying 31 Python suites and the 23
GDScript checks they drive), and 8 local entries (C1–C8, of
which C7 is the hand-run local form of A9, C6 is the weekly
sweep's instrument form (A2's judges, run only in the sweep's
pass — no longer a local gate, under the Author's size
rulings), C1–C5 judge only by hand or as pinned inside B1's
suites, and C8 is the on-demand platform sweep). Plus 5
absent-by-design records (D1–D5), not counted as checks.

Three coupling shapes stand across the surface, and the entries
name each job's own: checks.yml couples DepthDriver, and
GameRight beside it on pull requests for the selection read;
caps.yml's caps job couples GameRight while its contracts job
couples both partners; gameright.yml couples GameRight per job;
the drift job couples both.

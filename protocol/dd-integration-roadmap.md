# DepthDriver integration roadmap

**At a glance:** the 48-hour deadline program, through the 0.1.0
ship, is tracked in the repo-root `ROADMAP.md`, generated from
`design/roadmap.yaml` — that is the deadline's review surface. This
doc keeps its own role: the DD-integration detail sequenced below.

Status: **living — decided shape, Vira, 2026-12-07.** This is the
tracked roadmap for integrating DepthDriver into this game: the
sequenced items, who owns each, what each waits on, and each item's
state. The design it executes is in the design tree — principally
`design/content/content-pipeline.md` (the integration design),
`design/systems/data-model.md`,
`design/systems/dungeon-generation.md`, and
`design/graphics/lighting.md`. This doc decides nothing new; it
sequences what those docs settled.

## The sequencing principle

**Ramp from simplest to most complex, maximizing shared-pipeline
coverage early** (Vira, 2026-12-07). Starting with the most complex
system gets everything sidetracked; so the sequence begins with
the simplest systems, prefers early items that exercise the shared
DepthDriver pieces (subject records, the data layer, style locks,
export, in-game delivery) later systems will reuse, and works
upward in complexity. **Customizable characters and the paperdoll
system are the capstone — last, not first** — the character
creator is the paperdoll testbed, but it is built only after the
simpler systems have shaken out the shared pipeline underneath it.
Where a dependency genuinely forces an order the ramp alone would
not choose, the dependency wins and the exception is noted on the
item. The fuller plan — ownership reasoning and per-phase ordering
rationales — is the hub's `dd-integration-plan.md`; this roadmap is
the tracked state.

## Who drives this work

The integration is co-owned (Vira, 2026-12-07). Most of the
implementation work is driven **through DepthDriver** — this
game's build-out is DepthDriver's field test, and the work doubles
as the way DepthDriver's own bugs and gaps get identified — so the
**main chat drives the DepthDriver-facing execution** and the
DepthDriver bug pipeline that comes out of it. The **rebuild hub
tracks the game-side status and decisions** recorded here.

## How this roadmap is kept current

- **The PR that lands an item updates that item's state — and its
  Feedback field — in the same PR.** The roadmap edit rides with
  the work, the same discipline as the changelog entry that rides
  in every PR (`protocol/changelog-mechanics.md`). A PR that
  completes an item without updating its state here is incomplete.
- A state of **done** names its evidence — the PR that landed it.
- **Every item has a feedback step, and it is part of the item's
  definition of done.** The DepthDriver friction, gaps, and bugs
  found while doing the item are logged in the item's Feedback
  field as part of its output — to be filed as DepthDriver issues
  and fixed through DepthDriver's own PR process, with that triage
  driven from the main chat. An item is not done until its
  Feedback field is filled: the logged findings, or "none found."
  (This extends the settled rule that DepthDriver bugs found from
  the game side are fixed via DepthDriver's own process, never by
  developing inside the submodule.)
- The rebuild hub verifies states against what actually merged at
  phase boundaries; a missed update is fixed by a small follow-up
  PR, never by editing history.
- DepthDriver-side work is **not** tracked here beyond naming the
  dependency (last section). It is tracked in DepthDriver's own
  process; the pin moves recorded here are how its landings become
  visible in this repo.

States: **not started** / **in progress** / **done** / **blocked
on** (naming what). Feedback: **pending** until the item is done,
then the logged findings or **none found** (Phase 0 items predate
the feedback rule: **n/a**).

## Phase 0 — Foundations in place

Pre-ramp: the ground the sequence stands on.

| Item | State | Evidence / notes | Feedback |
|---|---|---|---|
| Integration design (export-only content, single reader, fail-loud, submodule/pin rules, subject attachment) | done | PR #7 | n/a |
| Data-model design (three data homes, per-subject file layer, string data) | done | PR #8 | n/a |
| Dungeon-generation design (finite descent, carve pillars, retune at integration) | done | PR #13 | n/a |
| Lighting design (evaluation decision, demo baseline) | done | PR #14 | n/a |
| Godot skeleton: bootable project, hybrid scene scaffolds, services split, data scaffolds, DepthDriver submodule at `tools/depthdriver` behind a parent-owned `.gdignore` | done | PR #9 | n/a |
| Boot-smoke CI | done | PR #11 | n/a |
| DepthDriver configurable storage backend (SQLite default for new stores) | done | DepthDriver PR #157 — DD-side; the game pin includes it as of 1.1 | n/a |

## Phase 1 — The integration spike

First real content flows from DepthDriver into the game, end to
end, through the real path. First by the principle itself: the
spike is the shared pipeline's first end-to-end pass, on the
simplest possible content.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 1.1 Pin move: the submodule pin moves to a DepthDriver revision including the SQLite storage backend (DD PR #157 or later) — a deliberate, reviewed change here | game | Phase 0 | done — pin at DepthDriver main `5d8c649` (contains DD PR #157's merge `d4e8605`); landed in the Phase 1 game-side PR. Moved again 2026-12-07 to DepthDriver main `59f9caf` — the merge of DD PR #297 (interaction-history) — which also brings the contract-carrying revision (DD's `docs/EXPORT.md` and the export schemas in their settled form) and everything else landed on DD main since `5d8c649`; landed in the pin-move PR. Moved a third time 2026-12-07 to DepthDriver main `5914ec9` — the merge of DD PR #332 — bringing the dialogue decisions/options tables (DD PR #320), the `picked` condition leaf (DD PR #326), the starter-template completions (DD PR #322 and kin) and the optional `panels` lifted key, plus everything else landed on DD main since `59f9caf`; landed in pin-move PR #2 — the first move run under the pin-move checklist (`protocol/pin-move-checklist.md`), which now carries the procedure | One DD-side observation, no breakage: the config schema accepts `[export] res_root`, but no DepthDriver code at this revision reads it. The pin move itself was clean — headless import leaves the tree and the submodule untouched, and the boot smoke passes on the new pin. Second move (pin-move PR, 2026-12-07): clean like the first — the full suite and the boot smoke pass on the new pin, and the pinned `dd` runs from the submodule (DepthDriver 0.2.0; `dd data flags` and `dd data conditions` answer against a scratch store, `dd check` passes on it). The `res_root` observation stands unchanged at this revision: still accepted by the config schema, still read by no DepthDriver code. The contract review this move carried is recorded under 1.4. Third move (pin-move PR #2, 2026-12-07, the first under `protocol/pin-move-checklist.md`): the contract review found exactly two contract-visible deltas, both now named in the contract section — the subject document's new optional `panels` lifted key, and the `picked` condition leaf (`{picked: {subject, decision, option}}`, DD PR #326) in the progression and data-export schemas; DD PR #320's decisions/options tables produce no contract delta (they ride inside the dialog section), and the one new schema file (`schemas/benchmarks.schema.json`) is not part of the export contract. The store template refresh this move adds to the discipline (the audit's F3/F4 findings: pin moves used to review the contract but never the store's template-derived files, so the store had silently kept the npc body hole DD PR #322 fixed) reconciled the store against the new pin's starter template: seven recipes added (`npc/body`, `boss/model`, `boss/phases`, `building/interior`, `character/model`, `customization/piece`, `enemy/versions`) and ten type files updated (boss, character, customization, decoration, enemy, npc, projectile, story-scene, sub-boss, vfx — each verified byte-identical to the old pin's template first, so no game deviation was overwritten); the settled deviations stand (`area` stays retired, `depthdriver.toml`/`relations.yaml` untouched, the fidelity reference stays ingested, `subjects.sqlite` preserved with zero subjects). `BUILD.md` regenerated by the pinned `dd build-list` — its missing-actions count went 13 → 0, the refresh closing exactly the holes it listed; `dd check` passes (17 types, 30 recipes); a fresh `dd data export` carries `flags`, `conditions` and `relations`. The testbed did not change between the pins (the re-delivery reported all 34 files already current), and the pinned fixture regenerated byte-identical except the producer's `exported_at` stamps. One fixture coverage gap, recorded in the fixture's README rather than filled: the scratch source has no dialog-bearing subject, so no producer-made fixture yet exercises DD PR #320's tables or a `picked` leaf — those shapes are not yet exercised against any fixture; their adoption is item 1.7, which should bring a dialog-bearing scratch subject into the procedure. The `res_root` observation stands a third time at this revision: still in the config schema, still read by no DepthDriver code |
| 1.2 The game's DepthDriver data store is set up selecting the SQLite backend (SQLite is the default for new stores; the new game uses it — Vira, 2026-12-07) | game | 1.1 | done — `depthdriver.toml` + `depthdriver/` laid down by the pinned DepthDriver's own `dd init`; `[storage] backend = "sqlite"`; the store resolves to the SQLite backend and its database (`depthdriver/subjects.sqlite`, schema `dd.store.sqlite/1`, empty) is committed as the starting state; `dd check` passes; landed in the Phase 1 game-side PR | DD friction found: `dd init`'s starter type list (14 types — `area` and `lore` in; `customization`, `sub-boss`, and `biome` absent) does not match the game's settled 15 content types, so the game's type files need a deliberate pass before Phase 5 authoring. Also: opening the store through DepthDriver's data layer creates the empty database file — harmless and intended (DD's layout commits it), but a read-path command creating the store is worth the DD side knowing. **Type pass landed (2026-12-07, setup-queue step 2):** the store's type files are reconciled to the pinned DepthDriver's (59f9caf) current starter set as the design directs — added `biome`, `customization`, `sub-boss` and `story-scene` (types, recipes, style locks, catalog order; story-scene's lock replaces rather than extends, per the pinned template); the building type gains the settled linked views-and-doors step and its recipe, and the character type the cutout action plus the body recipe's per-view prompts, both of which the store's pin-era files predated; `relations.yaml` gains the story-scene `features` relation and the widened `describes` set; `progression.yaml` now exists as the empty `dd.progression/1` catalog (no flags or conditions authored — that is Phase 5 work). One deliberate deviation from the starter set, design-driven: the `area` type is **retired** — no game design doc names it, and environment content is the biome type's in the settled design (its style lock and relations entry went with it). `lore` is kept: the story design's lore process and DD's own game-data design give it a settled home. The generic fidelity lock is ingested as style-lock material in this pass: the market reference image sits at `depthdriver/style/refs/fidelity-market.jpg` and the game-wide `[style]` lock names it in `refs`. `dd check` passes on the reconciled store (17 types, 23 recipes); a fresh export carries the empty flags/conditions lists and the relations catalog; `BUILD.md` was stale under the current pin and is regenerated. Notes for the DD side: opening the store under the new pin migrated the empty database (an empty `docs` table appeared; still zero subjects), and the starter set a fresh `dd init` lays down at this pin matched the game's needs with the single area exception above — the 1.2 mismatch is closed |
| 1.3 The export contract is specified: exact schema and version numbering, specified with the DepthDriver side at integration-build time (open question in the integration design until then) | game + DD | 1.1 | done — the contract is specified jointly and written into the integration design (the export-contract section of `design/content/content-pipeline.md`): the three documents (`dd.export/1`, `dd.export.index/1`, `dd.data-export/1`), their independent versioning and compatible-change rules, and completeness as a gate distinct from corruption, stated against DepthDriver's `docs/EXPORT.md` and `schemas/` files (DD PRs #211/#223; DD issue #208 closed); landed in the export-contract PR | Verified against the pinned DepthDriver (`5d8c649`): its export writers already produce exactly the documented shapes — every guaranteed key, the lifted keys always present, the index sorted by id, the data document timestamp-free — so the game-side statement was written against real producer behaviour, not only the draft. One lag found at the pin, since fixed on DepthDriver main: the pin-era export schema file required fewer keys than the settled one (the lifted keys were not yet in its required list, and `draw_scale` was integer-typed there) — harmless for exports the pin's writer produces, since it writes every guaranteed key, but a document merely valid under the pin's looser schema file could miss keys the settled contract guarantees; noted for the pin-move review. The contract's DD-side home (`docs/EXPORT.md`) postdated the then-current pin; the pin move to a contract-carrying revision has since landed (game PR #80, pin `59f9caf`), so the DD-side home and this item's game-side half now stand on the same revision — the contract review that move carried is recorded under 1.4 |
| 1.4 The single export reader: validates the export before anything consumes it; missing, stale, or mismatched content fails loud in plain words — no placeholder art, no fallback, no ad-hoc paths (codemap CM-content) | game | 1.3 | done against the documented contract (the export-contract PR): whole-export validation per the settled schemas, the completeness gate kept distinct from corruption, unknown types validated/skipped/reported, nothing consumed from an invalid or incomplete export; proven in the boot smoke and the reader's behavioural check against hand-made fixtures rebuilt to the documented shapes (well-formed, incomplete, and unknown-type trees). The real-export proof has since landed with the `59f9caf` pin move (game PR #80): a producer-made export of a scratch store (`tests/fixtures/export-pinned`) stands beside the hand-made fixtures and the reader is proven against it. (As first recorded, that proof waited on the pin move to a contract-carrying revision; the move just named is the one that carried it.) The hand-made fixtures themselves still retire at 1.5, where the game's own subjects land | Pin-move contract review (2026-12-07, against the new pin's `docs/EXPORT.md` and `schemas/`): the known change is confirmed — `dd.data-export/1` gained the top-level `flags`, `conditions` and `relations` keys (DD PR #297), always present, definitions only; a compatible addition under the contract's rules, now recorded in the contract section, and the reader's tolerance of them is proven against the producer's own output (the pinned fixture's scratch store declares a plain flag, a stage flag, a compound condition over flag/history/any/key/not leaves, and a relation with recordable interactions and a typed prop; the reader loads the tree ready and consumes both subjects). The lag noted under 1.3 is closed at this pin: the subject schema now requires the lifted keys, `draw_scale` is number-typed, section values are constrained to objects, and the index and data documents have their own schema files (neither existed at the old pin). One more compatible addition rides along: the subject document's optional `views` lifted key (linked view sets, DD PR #273), beside the already-known optional `bypassed`; the contract section names both. `docs/EXPORT.md` itself is new at this pin — at the old pin the DD-side statement was the schema files alone — and its versioning and completeness statements agree with the game-side section. The remaining schema movement between the pins is store-side or other surfaces, not the three export documents (progression, smoke, glyphs and dataset schema files are new; relations gained the optional `interactions` list; type, host, status and workflows changed in small ways); nothing else in the export contract moved. No DepthDriver bugs found. One game-side correction landed with this item: the scaffold reported index↔data disagreement as generic problems, and a subject present only in the data document still had its record consumable — the completeness gate now reports disagreement as incompleteness in plain words and nothing is consumed from an incomplete export. (The scaffold's earlier finding stands: the pinned DepthDriver's export shapes are fully determined by its code, so 1.3 started from a working draft, not a blank page.) |
| 1.5 First subjects authored in DepthDriver, exported, and landed in this tree at the contracted location as a deliberate change. The minimum catalog is part of this item's scope: at least one interaction-bearing relation in `relations.yaml` (a knows-style relation declaring a `talked` interaction — the interaction-history design's own example) and, in `progression.yaml`, the flags the first npc's lines test; the story service's doors refuse any relation, interaction, or flag the catalogs do not carry, so without the minimum catalog the landed dialogue runtime cannot record a single interaction fact for these subjects (DD-surface audit F10) | game | 1.2, 1.3 | not started | Store readiness landed with the 1.2 type pass (2026-12-07): the type frame is fixed at the settled 17 types, the catalogs exist, and the fidelity lock is in the style lock — authoring itself is Phase 5 work and starts when the main chat is ready to drive it. The catalogs stand empty of content, though — no interaction-bearing relation, no flags — and the minimum catalog they need is named in this item's scope, not left to be discovered mid-flow |
| 1.6 First content flowing end to end: the 1.5 subjects are consumed through the reader and render in the running game; the running build reads only the ingested export in its own tree. Rendering the first subjects includes their text, so this item also depends on 3.3 (the string ingest): without it, every subject string reaches the loc layer's terminal miss behaviour and cannot be drafted into the other eight languages — the ingest is a hard prerequisite, named here because Phase 5's items depend on Phase 1 wholesale and inherit it (DD-surface audit F9) | game | 1.4, 1.5, 3.3 | not started | the 3.3 prerequisite has landed (the string ingest is built and proven against the pinned fixture — see the 3.3 row); this item still waits on 1.5, the first real export landing in the tree |
| 1.7 Dialogue decisions adoption: the game consumes DepthDriver's authored dialogue decisions and the `picked` condition leaf. The pin move that brings DepthDriver ≥ DD PRs #320/#326; the dialogue runtime reading the dialog section's decisions/options tables (today it reads the lifted lines list only) and the DialogueBox presenting options at a decision; the dialogue store's recorded pick facts reshaped from flat choice ids to (subject, decision, option) triples, so a `picked` leaf can be answered unambiguously; and the story evaluator gaining the `picked` leaf beside flag/history/key. At the game's pace, per the DD design (DD PR #315): the interim `chose:` game keys keep working unchanged, and migration between the routes is per-condition (DD-surface audit F7) | game | 1.4, the landed dialogue runtime; the next pin move | done — the runtime consumes the dialog section's decisions/options tables: a line followed by a decision (its `after` anchor) presents the decision on the conversation, and the DialogueBox renders the offered options in authored order — option text through the junction-derived keys subject.<id>.dialog.<decision>.<option>, when-gated options offered only while their condition holds (evaluated through the story service); picking records the (subject, decision, option) triple and ends the conversation. The dialogue store is at schema version 2: the flat `choices` list became `picks` records through a pure v1→v2 migration with a committed v2 golden, and interim records name only the option — so the interim `chose:` keys answer from them exactly as before, no `{picked:}` leaf can be answered from one, and migration between the routes stays per-condition at the game's pace. The story evaluator answers the `picked` leaf from the dialogue service's recorded picks (registered as a facts door when the services bind), and a picked leaf naming an undeclared decision or option is a plain-words problem at catalog load and at evaluation. Per-option extras (check marker, consequence tag, icon reference) ride the presentation data untouched; the box shows the consequence tag as itself, in brackets, and renders neither the check nor the icon — no skill-check resolution was invented. The DD-surface audit's F1/F2 fixes ride in the same PR: the consumed subject kinds are one list again (the store's 17 types, lore and story-scene included), tied to depthdriver.toml's [types] order by a suite check so the lists cannot drift apart silently, and the game-data file validation deliberately shares that same list — one constant, one master, the audit's two-masters shape resolved by unification (a narrower game-side list would refuse legitimate subject files for exactly the newest types, since a subject file's kind and an export's type are the same word); and the condition-leaf vocabulary (all/any/not/flag/history/key/picked, plus the flag companions) lives in one shared vocabulary that the export reader and the story evaluator both consume. The pinned fixture's scratch source gained the npc pin-check-keeper — one line, the tend-the-lantern decision with three options (one carrying check + consequence extras, one gated by the new pin-check-warded history condition) — and the pin-check-picked catalog condition, a bare {picked:} leaf, closing the coverage gap pin-move PR #2 recorded | Verification: the full suite passes, including the Godot dialogue check's new decisions section over the pinned fixture (tables load, the decision presents with only the eligible options, the gated option joins once its `when` holds, the pick records the triple, the picked condition answers false before and true after, the interim keys stay blind to authored picks, the box takes a pick through its own door) and its golden proof — the committed v1 envelope, loaded through the real save chain, comes back holding exactly the committed v2 golden's data; the boot smoke passes, and `dd check` on the game's own store still passes. One deliberate fixture consequence: the export-unknown-type fixture's example subject was a story-scene — now a consumed type — so it was retyped to `cutscene`, a type outside the game's set, which is the contract's compatible-change case that fixture exists to prove. Two honest limits: decisions with no `after` anchor are readable through the runtime's decisions door but are not auto-presented (presentation follows the anchored shape the DD design settles), and a decision whose eligible options narrow to none presents as the plain line |

## Phase 2 — The decision-6 data layer, completed

Under `design/systems/data-model.md`. The skeleton shipped
scaffolds; this phase makes the layer real. Simplest remaining
work with the highest shared payoff: it completes the shared data
seam every later system reads through.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 2.1 Subject tunables ship in the export as data (assets plus the record data the game needs at runtime); the game never queries DepthDriver live | game | 1.4, 1.5 | not started | pending |
| 2.2 Game-side per-subject files + schema + lookup completed: one file per subject keyed by subject id, named gamewide sets under the same discipline, declared versioned schemas, prove-gate validation, the single lookup seam (codemap CM-systems-data-model); includes the serialization-format pick under the data-model doc's settled constraints | game | Phase 0 scaffolds | done (PR #18) — format pick JSON under JSON Schema, recorded in the data-model doc; validator `tools/validate_data.py` as prove gate, load-time mirror in the game-data service feeding data_problems; fail-loud lookup door beside the normal empty answer. (2.1 — tunables via the export — is untouched and still waits on 1.4/1.5.) | none found — this item did not touch DepthDriver. The one friction was game-side: the skeleton scaffold's schema declared no types and no schema version, so it could not have caught a malformed file; the strengthened schema and the two-sided validation fix that here. |
| 2.3 Subject-attached text-key junction settled between the content-pipeline and localization docs: how a subject's player-visible text keys are carried between the export and the string data | game (design) | — (needed by 3.3, Phase 5) | done (PR #45) — settled in `design/content/content-pipeline.md` ("Settled: subject-attached text — the text-key junction") and `design/systems/localization.md` (the string side): keys derived as `subject.<subject-id>.<field-path>`, never authored; the export carries source-language text entries and the source table's `subject.*` family is ingested from it; junction validation (dangling/orphaned subject strings) specified as boot-counted data problems; 3.3's ingest mechanics fixed by the settle | No DepthDriver bugs found. One DD-facing observation for main-chat triage: the junction makes subject-record field paths load-bearing — renaming a text field's path in a DD record (e.g. the lore description's) is a breaking change equivalent to renaming a string key, so DD's record schema should treat text fields and their paths as stable. The export's current shape (name + lore description riding the data document) already carries what the junction needs |

## Phase 3 — Localization string data, live from the start

Not a late phase: its first items land alongside the spike, and
every later phase adds its strings as data in the same change. A
simple, self-contained layer riding on Phase 2's schema
discipline — cheap early, expensive to retrofit.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 3.1 String-data layer live: no player-visible string in code; lookup by stable key through the localization service; per-language sets keyed identically; schema validation as in 2.2 | game | Phase 0 scaffolds, 2.2 discipline | done — the localization string layer PR (this PR): registry + all 10 tables live, fallback chain and boot-counted validation in the service, skeleton strings proven through the lookup | none found |
| 3.2 Automated translation pipeline running over the settled 9 starter languages (Spanish, French, German, Brazilian Portuguese, Japanese, Simplified Chinese, Korean, Russian, Swedish); adding a language later is a pipeline run | game | 3.1 | done — the translation pipeline PR (this PR): `tools/translate.py` syncs every language table to the source keys (drafts for missing keys, orphans removed and reported, placeholder-token parity enforced per key, idempotent and incremental, a per-language run report, and a `--check` prove gate pinned against the real tree in the test suite). Translation sits behind a pluggable engine seam: the shipped engine is a deterministic offline draft engine (no external-service dependency, no API key), whose output is marked `[MT-DRAFT] ` in the value and recorded per key in `data/strings/translation-state.json` (draft / final / stale + the source text it was made from); a source change refreshes drafts and flags reviewed translations stale without touching them, and review is adoption by edit — a hand-edited value is recorded final and never overwritten. All 9 tables are complete over the current 42 source keys, every non-English string a marked machine draft awaiting a real pass | none found — game-side tooling; the one decision the build had to make (the engine seam and the draft/stale marking scheme, which the localization doc leaves open) is recorded in the state text and the tool's own docs for Vira's review |
| 3.3 Subject strings flow through the 2.3 junction, joined to their subjects by key | game | 2.3, 3.1 | done — the string ingest PR (this PR): `tools/ingest_strings.py` reads an export (default: the pinned fixture; parameterizable to a landed export tree) and rewrites the source table's `subject.*` family to match the export's text entries exactly — keys derived as `subject.<subject-id>.<field-path>`, never authored; adds, wording updates and orphan removals reported per key; re-running is idempotent. Its `--check` mode is the junction's mechanical validation (dangling = a derived key missing from the source table or holding different wording; orphaned = a `subject.*` key no export entry derives), pinned against the real tree in the test suite. Run against the pinned fixture it ingested 4 keys (the pin-check keeper's name and pitch line, the lantern's and token's names), and the translation pipeline then drafted them into all 9 language tables. The dialogue check now proves the keeper's name and pitch line resolve, where before they were counted loc misses. What PR #45 had already built: the junction settlement itself, the runtime key derivation in the dialogue service, and the loc layer's terminal miss behaviour — this PR added the ingest tool, the mechanical junction check, and the ingested keys. One convention consequence: subject ids ride into keys verbatim and DepthDriver ids are kebab-case, so the string layer's key-convention check now admits hyphens within `subject.*` segments (the settled "lowercase dotted segments" plus "the subject's id verbatim", taken together) | DD feedback: decision OPTION keys cannot be ingested — DepthDriver's settled decisions design (DD PR #315) gives an option no text anywhere in the export (an option row is id and eligibility only; its derived key resolves through the string tables, but no export-side source wording exists for the ingest to carry), and `subject.*` keys are never hand-authored game-side. The pinned keeper's three option keys therefore remain loc misses under the landed contracts. If options are ever to render real wording, a DepthDriver shape has to carry option text (e.g. wording on the option row or a text facet field the export emits); until then this is the contracts' joint consequence, recorded here rather than papered over with invented strings |

## Phase 4 — Testbed delivery (game side)

The portable Godot testbed is a DepthDriver-side deliverable; this
repo is its first consumer. Only the game's half is tracked here.
Mechanically the simplest step in the roadmap — but its slot is
nominal: **dependency exception** — 4.1 cannot start until the
DepthDriver testbed exists, whenever that lands.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 4.1 Project setup step copies or links the testbed out of the gdignored submodule into the game tree; the game tree owns the copy; the step re-runs at setup and on every pin move; refreshing is re-running the step, never hand-editing the copy | game | DD testbed (DD-side) | done (this PR) — the testbed is delivered into `dd_testbed/` by the setup step `tools/setup_testbed.py`, which runs the pinned submodule's `dd godot testbed --into <project>` in copy mode; the step runs at project setup and is re-run by every pin move (a pin move that skips it leaves a stale copy, and the suite's freshness check fails on one). The delivered copy's self-check passes headless against this project (TESTBED OK, all 15 checks), the full suite and the boot smoke stay green, and there are no class-name collisions. Copy over link: a committed copy is what a fresh clone and CI check out on every machine, while links do not survive cross-platform clones — and the settled design has the game tree own the copy | DD-side report (main chat, 2026-12-07): the portable Godot testbed ships in DepthDriver at `depthdriver/godot/testbed/`, delivered by `dd godot testbed --into <project>` (copy or `--link`; idempotent; hand-edited copies refused, `--force` replaces) — DD PR #268, issue #267. (1) No DepthDriver bugs found; the testbed was proven headless against a scratch project and against a copy of this repo's current main — import clean, self-check TESTBED OK, no class-name collisions. (2) One convention to reconcile at 4.2: the export contract is data-only, so the testbed defines its own art-folder layout (`<art>/<type>/<id>/front.png`, `layer-<slot>.png`, full-canvas layers) — if the game's art delivery settles differently, the testbed's loader is the piece to align. (3) The testbed ships its own small export loader because a portable testbed cannot depend on the game's reader; its scenes take plain dictionaries, so at 4.2 the game's single reader can feed them, keeping the same-reader rule. Game-side landing (this PR): no DepthDriver bugs found — the delivery was clean and idempotent (34 files placed; a re-run reports all 34 already current), and the self-check passed first try against the real tree. On the two reconciliation notes: (2) the art-folder layout — this delivery changes nothing about the game's art delivery; the testbed runs against its bundled sample under its own layout, so the reconciliation stays a 4.2 question, to settle when the game's real art delivery is exercised, and nothing here pre-empts it. (3) the same-reader rule — the copy ships DepthDriver's export loader untouched, exactly as delivered; no game code reads through it and nothing in this item wires the testbed to the game's reader, so the 4.2 feeding (the game's single reader handing the scenes plain dictionaries) remains fully open to do. One delivery behaviour worth knowing: the step draws the sample's art as it places the copy, so `dd_testbed/sample/art/` carries PNGs with no counterpart files in the submodule tree — the suite's freshness check compares the shipped files byte for byte and asserts the drawn art's presence separately |
| 4.2 The testbed runs against real game content through the real path (same export, same reader); findings split by owner — DepthDriver feedback for DD-side failures, game bugs for reader failures | game | 4.1, 1.6 | not started | pending |

## Phase 5 — Content flow for the 15 starting content types

The starting list is the demo's 15, as-is (Vira, 2026-12-07;
changeable later by decision): character, customization, npc,
enemy, sub-boss, boss, equipment, item, projectile, decoration,
resource, ui, biome, building, vfx. Every type flows the same way:
subjects authored in DepthDriver → export → the single reader →
in-game. A content need DepthDriver cannot meet is DepthDriver
feedback, never a side pipeline. Inside the phase the ramp rules:
simplest subject types first, complexity upward, character +
customization last as the capstone's feeder. Each type's flow
also leaves DepthDriver smoke cases behind as part of its
done-state — the cases that keep that type's DD path verified
afterward (see 10.2).

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 5.1 Decoration / building / ui / vfx content flow — the mostly static types; the simplest subjects in the list (records, style locks, export, delivery, no behaviour attached) | game | Phase 1 | not started | pending |
| 5.2 Equipment / item / projectile / resource content flow, including the six starting weapon configurations' subjects — stat- and tunable-bearing, still no behaviour of their own. **Audio rung:** the SFX flow rides this item — event cues attach to the equipment/item subjects they belong to and flow with them (`design/content/audio.md`) | game | Phase 1 | not started | pending |
| 5.3 Biome + tileset content flow — structurally the heaviest content so far. **Dependency exception:** it sits ahead of the enemy types only because Phases 6–7 consume real biome scenes. A first biome can flow before the full biome list settles. **Audio rung:** the music and ambience flow rides this item — tracks and loops are standalone subjects keyed to the biome/hub slots (`design/content/audio.md`) | game | Phase 1; biome list (Vira, open) for the full set | not started | pending |
| 5.4 Enemy / sub-boss / boss / npc content flow (boss content serves the settled placement in the dungeon-generation design) — behaviour-bearing subjects, the most complex flow before the capstone's | game | Phase 1 | not started | pending |
| 5.5 Character + customization content flow — last in the phase, feeding the Phase 9 capstone: the most complex subject shape in the list, flowing only once the shared pipeline underneath it is proven | game | Phase 1 | not started | pending |

Audio is sequenced as two rungs of this phase, not a phase of
its own (settled, Vira, 2026-12-07, `design/content/audio.md`) —
this closes item **5.6**, formerly recorded here as a named gap:
the **SFX flow** rides 5.2 (event cues attach to the
equipment/item subjects they belong to), and the **music and
ambience flow** rides 5.3 (tracks and loops are standalone
subjects, keyed to the biome and hub slots). Both rungs depend
on DepthDriver's `sound` action being wired (catalogued,
`wired: false`, port M8 — DepthDriver-side work, sequenced in
the main chat) and on the studio's audio-review option (a
settled DepthDriver requirement; see the audio doc). Music
direction itself remains Vira's open call; the slots are
settled so production is a fill-in when it lands.

## Phase 6 — Dungeon-generation retune at integration

Owned by `design/systems/dungeon-generation.md`. The retune cannot
start before the export contract and the single reader exist. The
first genuinely complex system — also the heaviest exerciser of
DepthDriver-side data (per-biome parameters in DD records) once
the shared pipeline is proven, and Phase 7 needs its scenes.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 6.1 The generator consumes DepthDriver biome/tileset content through the single reader, replacing the demo's one-complex scope; the carve pillars are unchanged | game | 1.4, 5.3 | not started | pending |
| 6.2 Per-biome generation parameters live as DepthDriver biome data (subject attachment), exported as data — different feels per biome from the same disciplined core | game | 6.1, 2.1 | not started | pending |
| 6.3 Water + fishing nodes folded into the retune (not a standalone task); how water sits in floors is a retune-time question and waits on the biome list | game | 6.1; biome list (Vira, open) | not started | pending |
| 6.4 Artistic-interest pass: the concrete techniques beyond the demo's plain rectangular carve, designed at retune time against real tilesets | game | 6.1 | not started | pending |

## Phase 7 — The lighting evaluation

One evaluation at integration time, on real biome scenes, per
`design/graphics/lighting.md`. It gates the lighting build only;
nothing else here waits for it. **Dependency exception:** its slot
is set by its dependency, not its complexity — it cannot run until
Phase 6 produces real biome scenes to light.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 7.1 Evaluation run: demo light-RT (baseline) vs real dynamic lighting vs hybrids, judged on the look (contrast law and per-biome mood range), Xbox-class performance with streamed floors, fit with per-biome feel data in DepthDriver, and production cost vs porting the RT system | game | 6.1 | not started | pending |
| 7.2 Vira decides from the evaluation's report; the lighting build follows as systems work | Vira / game | 7.1 | not started | pending |

## Phase 8 — State packets, then the AI playtester

The packet surface is part of the integration pass — built
alongside the first real content flow, not bolted on afterwards
(integration design; `design/architecture.md` §4). **Dependency
exception:** the playtester (8.3) is gated on enough real gameplay
existing to test, so its build effectively waits on the systems
build even though its phase sits here.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 8.1 Packet schema designed (contents, cadence, versioning) — `design/systems/state-packets.md` | game (design) | — | done (PR #55) — design settled in `design/systems/state-packets.md`; the mechanical artifacts landed with it: the versioned schema file, `tools/validate_packets.py` (schema + per-kind/per-phase validation, the fail-loud version refusal, the latest-packet view), and golden packet fixtures per schema version (decision + event kinds; hub, dungeon, and menu phases; one `debug_truth` carrier) in the non-shipping playtest area. Emitting packets from the game is 8.2, not this item | none found |
| 8.2 Packet surface implemented: the game emits machine-readable state packets; inputs are driven through the game's normal input path — no test-only way in | game | 8.1; alongside Phase 1/5 flow | not started | pending |
| 8.3 AI playtester built in this repo's separated non-shipping area (architecture §11): consumes the packets, drives actual gameplay inputs. **Telemetry note (Vira, 2026-12-07):** the telemetry decision deferred to this item is partly resolved early — the game WILL send telemetry (receiving infrastructure stands; contract in `protocol/telemetry-cloudflare-setup.md`); this item's design settles the what/how (capped set, opt-in, cadence) plus a public Pages dashboard over the data (launch stats named: Total Floors Completed, Current Active Players, Total Time Played — see `design/systems/state-packets.md`) | game | 8.2; real gameplay to test | not started | pending |

## Phase 9 — Character creation: the paperdoll capstone

The flow is designed in `design/ui/character-creation.md`; its
integration requirements are in the integration design. Gaps the
flow exposes are DepthDriver feedback, never game-side workarounds.
Last of the systems, by the sequencing principle: the capstone,
built only after the simpler systems have shaken out the shared
pipeline underneath it.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 9.1 Creation/customization flow built on exported character + customization subjects through the same export and reader, exercising layering, variants, and per-subject tunables | game | 5.5, 1.6 | not started | pending |
| 9.2 The six starting weapon configurations pickable in the flow — great axe, greatstaff, longbow; sword+shield, wand+tome, shortbow+quiver (settled in `design/systems/combat.md`) — as ordinary exported subjects; the pick is stored in the character record as subject ids | game | 9.1, 5.2 | not started | pending |
| 9.3 Paperdoll gap loop running: gaps filed as DepthDriver feedback through DepthDriver's process; no workaround in the flow hides a gap | game | 9.1 | not started | pending |

## Phase 10 — Fidelity references and the field-test loop

This integration is DepthDriver's field test: the demo's art is
the baseline; the aim is a more cohesive and polished result.
Cross-cutting, not a sequence slot: this phase runs alongside the
ramp from the spike onward. One exception, noted on its item:
10.1 is cross-cutting in shape but not in start — it realistically
starts well after Phase 1 (see its row).

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 10.1 Fidelity references created by Vira herself through the DepthDriver studio (its native fidelity-reference feature), once the studio is live on her machine — the yardstick the field test is measured against. **Generic fidelity lock landed early (Vira, 2026-12-07):** Vira has already provided one generic fidelity reference (a top-down pixel-art market scene) which stands as the fidelity lock for the new game's art generally — recorded in `design/content/content-pipeline.md`'s field-test section; the per-content studio references this item describes remain the subject-level yardsticks, created by Vira through the studio. The demo's locked female/male characters are to be restyled to match the lock as closely as possible (recorded in `design/ui/character-creation.md`). **Start-condition annotation (2026-12-07, from the main chat's DepthDriver-perspective review):** although this phase is cross-cutting "from the spike onward," 10.1 realistically starts **well after Phase 1** — it depended on two DepthDriver-side things that did not exist yet: the studio fidelity-reference feature itself (a real studio build, tied to DepthDriver's model review area), and the DepthDriver studio actually running on Vira's laptop. The fidelity yardstick was not available during the spike. **Update (2026-12-07):** the studio has been live on Vira's laptop since 2026-12-07 (DD PR #263, running from the studio's own checkout) — the "still owed on the DD side" premise is retired; what remains for this item is Vira creating the per-content references through the live studio | Vira | the studio live on Vira's laptop (met 2026-12-07); the per-content references are Vira's to create through it | not started | **Style-lock text APPROVED as the build baseline (Vira, 2026-12-08):** the game-wide `[style]` prompt and per-type locks in `depthdriver.toml` were `dd init` boilerplate; a full draft authored from this item's generic fidelity reference and the settled art direction (DD-surface audit F12) landed as game PR #91, and Vira has approved that language as the baseline for the new game's build — her words: "Let's use that F12 style lock language as the baseline for the new game build and we'll see where it lands (approved)." The locks stand as the baseline to be iterated through use, not frozen wording. Story-scene's replace-mode lock kept as authored; lore carries no lock (a written type). The per-content studio references themselves remain Vira's to create, as this item states. **Non-gating (Vira, 2026-12-08): "Those locks shouldn't be required to start work. They're open slots you can fill in as you work."** — the per-content locks are open slots filled in during the work, NOT a gate on starting generation; the approved game-wide style lock is the starting baseline, and a filled slot becomes its content's yardstick from when it exists. |
| 10.2 Field-test feedback loop running: findings go back to DepthDriver through its own PR process; DD fixes land upstream and the pin moves to include them. The standing, plan-wide form of the per-item feedback step. One of the loop's instruments is DepthDriver's smoke system: as each content type flows in Phase 5, that type's DepthDriver smoke cases are what keep its DD path verified afterward — the smoke watcher runs them on Vira's laptop; the connection is deliberate, not accidental (Phase 5's flows leave the cases behind as part of their done-state). The smoke system is fully built on the DD side: engine (DD PR #153), watch mode (DD PRs #160/#164/#166), studio Smoke page with Build-page setup badges (DD PR #162, merged 2026-12-07) | game | Phase 1 onward | not started | pending |

## Future phase — Content migration + generation checklist (recorded 2026-12-07)

Recorded ahead of its slot at Vira's direction (2026-12-07);
called forward 2026-12-08 (see M.3). At some point before initial release/testing,
ALL of the relevant data — and the reference images/assets — must
be transferred out of the WDB demo, and everything set up as one
huge checklist of things to generate and implement via DepthDriver
to get the full game ready for initial release and testing. In
other words: a content migration + generation-checklist phase that
inventories what the demo has, carries over what the full game
reuses (data + reference material), and turns the remainder into a
tracked generate/implement checklist driven through DepthDriver.

No sequencing decision was made beyond "at some point": it
naturally sits after the integration phases above have exercised
the DepthDriver machinery (Phases 5–10 territory) and before
Phase 11's release/testing work consumes its output. **Called
forward 2026-12-08:** Vira's 48-hour deadline (the game shipped on
itch.io and Queue E completely migrated by ~2026-12-10 14:50 CST)
makes this phase a live queue — M.3's checklist is built and
tracked in `protocol/queue-e-generation-checklist.md`, and the
work runs in parallel with the closing sequence rather than
after it.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| M.1 Demo inventory: everything the demo holds that the full game might reuse — data, reference images/assets — catalogued against the full game's settled content list | game | Phases 5–10 substantially exercised | DONE ahead of its slot (Vira approved the early run 2026-12-07): the inventory is recorded in the rebuild hub's goal files (`hidden_files/queue-e-prep/m1-demo-inventory.md`). Headline finding: the demo's DD store is EMPTY (scaffolding only, zero subjects) — everything shipped is loose assets + code-embedded data, so M.2/M.3 are re-authoring into DD subjects with the demo as reference, not record conversion. 14 of 16 categories already carried settled rulings; Vira ruled the open ones on delivery (see the M.2 rulings below) | n/a |
| M.2 Carry-over: the reusable data + reference material transferred out of the demo into the full game's DepthDriver store / repo as the migration's input | game | M.1 | DONE for the transfer (2026-12-07, setup-queue step 3, executed ahead of the phase's natural slot alongside M.1): a new top-level `reference/` tree (`.gdignore`d — reference, never imported or shipped) holds the demo's `_src/` tree verbatim as `reference/demo-src/` (336 files, byte-identical to the frozen demo's), the locked character bibles at `reference/bibles/`, the demo hub's frame art at `reference/hub-frames/` (62 pngs), the vfx seed pngs at `reference/vfx-seed/`, and the demo's style scaffolding at `reference/demo-style/`; `reference/README.md` records what the tree is and what was deliberately not carried. The five branding files copied UNCHANGED into their new game-side home at `assets/branding/` (SHA-256 verified byte-identical against the demo originals). The ink font was NOT carried (trashed by ruling); the demo's design corpus, tooling, and `_out/` stayed with the frozen demo; no shipped game assets carried as content — Phase 5 re-authors, M.3 checklists the remainder | The one piece that remained open is now **closed (2026-12-08)**: the "Bitter" file was located in the frozen demo after all — `assets/audio/music_dungeon.mp3` is the piece (the demo's music doc names it as "Bitter" and the title screen credits it so; the 4.2 s `music_dungeon.wav` beside it is a stub, not the piece) — and has been carried into this repo at `assets/audio/music_dungeon.mp3`, byte-identical (SHA-256 `46a0dddd1477db5bc40e23f30aa7afa96f1c91b12efb507f5410bd142c14ad30`, verified at carry; 261 s), with its credit line and loop rules recorded beside it (`assets/audio/README.md`). M.2 is fully closed. Size note: `reference/demo-src/` is ~98 MB (incl. the 22 mp4 source clips, ~42 MB) carried in plain git — the repo has no LFS posture; the carry was made as ruled rather than trimmed. **Repo-size decision owed (flagged 2026-12-07, not decided, no action taken):** whether the reference tree — or only its ~42 MB of mp4 source clips — moves to Git LFS; the carry stands in plain git until Vira decides |
| M.3 The generation checklist: the remainder becomes one tracked checklist of things to generate and implement via DepthDriver, worked through to initial-release/testing readiness | game | M.2 | in progress — the checklist is built: `protocol/queue-e-generation-checklist.md` (179 entries: Tier 1 the Condensed Core, 108 entries, executed first; Tier 2 Bonus Work, 67; plus 4 Vira-owned entries). Scope as ruled by Vira 2026-12-08: MAXIMAL — everything generatable — under the two-biome cut (biome 1 + the Sky Palace only; biomes 2–19 stay undictated and loop biome 1). Working the checklist is the phase's remaining work | Checklist built 2026-12-08 under the 48-hour deadline (game shipped on itch.io + Queue E migrated by ~2026-12-10 14:50 CST). The sizing it was built from is the rebuild hub's `queue-e-sizing-and-ship-path.md`, with Vira's maximal ruling (14:52) superseding its parity reading — parity survives as the Tier 1 core's skeleton — and the two-biome cut (14:55) sizing all biome-carried scope to two. The open count carried into the checklist's head is **resolved (Vira, 2026-12-08): "4 big extra special bosses, and unique gate master bosses between biomes"** — the four named placements (25/50/75/100) are the big-extra-special-boss class, Gate Masters are a separate unique class between biomes, and the enemies doc's bare "five" count no longer stands (checklist head and `design/content/enemies-and-npcs.md` updated to match) |

**M.2 scoping rulings** (Vira, 2026-12-07, on the M.1
inventory's open items):

- **`_src/` carries over as reference material.** The demo's
  source tree (source sprites, source clips, "truth" pngs)
  transfers as references for the DepthDriver implementation
  in the new repo — reference, not shipped content.
- **The demo-era branding files copy over unchanged:**
  `logo_grok.png`, `logo_xai.png`, the "Shamelessly
  Vibecoded" splash, `vira_profile.jpg`, `load_background.jpg`.
- **The ink font does NOT carry.** `assets/ui/journal/ink.ttf`
  is trashed — the new game does not use it; font choice
  belongs to the UI style doc's work without it.
- **"Bitter" carries over** — Vira's composition returns as
  game music (the music-direction question is settled to
  this extent; its credit/loop rules in the audio doc
  apply). Note for M.2's execution: the demo repo holds only
  links + the loop rule, not the audio file — the file is
  sourced at carry-over time.
- **VFX is a content category** for the migration and the
  checklist (the demo's handful of fx pngs are its seed
  reference; the category stands alongside the other content
  types rather than folding into them).
- **The type frame is the CURRENT settled set, not the
  demo's 15.** DD development has added subject types since
  the demo's list (story-scene, customization, sub-boss,
  biome, building, vfx among them); M.2/M.3 reconcile the
  inventory's categories against the settled type set as it
  stands when they are built (the store type pass is where
  the game's set is fixed).

**Named entries the checklist must carry** (recorded as they are
named, so they cannot be silently missed when M.3 is built).
**The order of this list is the order entries were named in —
it carries no priority and no sequencing** (Vira, 2026-12-07):
where each entry sits in the checklist's actual work order is
decided when M.3 is built, not by its position here:

- **Dispel's seppuku animation set** (Vira, 2026-12-07): the
  animations for Dispel must be in place for this version of
  the game — generated through DepthDriver with the rest of
  the game's animation content (alongside enemy walk+attack
  animations), as a named, tracked checklist entry.
- **The Sky Palace biome (biome 20)** (Vira, 2026-12-07):
  the designated test of agentic creation from vague input
  driven through DepthDriver — the whole authoring input is
  essentially "sky palace," and its creation through
  DepthDriver during this phase exercises the pipeline
  end-to-end. Detail beyond the name is deliberately
  unspecified until that work runs (recorded in
  `design/world/biomes-and-regions.md`).

**Working rules for this phase** (Vira, 2026-12-07):

- **When stuck, audit the thank-you repos.** In Vira's words:
  "If you're struggling with something, send a worker to
  audit the thank you repos for a solution. They should be a
  decent pool of resources for any issues you run in to."
  The thank-you repos are the projects DepthDriver's
  acknowledgements name; when the checklist/generation work
  hits a wall, a worker audits them for a solution rather
  than the wall being brute-forced.

## Phase 11 — First build → itch pipeline

The integration pass's end-point — last overall; the Phase 9
capstone is the last system feeding it.

| Item | Owner | Depends on | State | Feedback |
|---|---|---|---|---|
| 11.1 First build of the new game, assembled from the ingested export in the tree — a build contains exactly the content the export carried. Includes Vira's call on shipped-build behaviour when ingested content fails validation — **ANSWERED (Vira, 2026-12-08): "It should crash and fail loudly"** — a shipped build whose ingested content fails validation crashes and fails loudly (also settled in `design/content/content-pipeline.md`) | game; Vira for the validation call (made 2026-12-08) | 1.6; enough of Phases 5, 6 and 9 | not started | Still gated on its content dependencies. The build step it will use exists and is proven on the current (pre-content) tree — see 11.2's Feedback. Vira's validation call is answered (2026-12-08, quoted in the item text), ahead of the first release build as required. **First tag approved (Vira, 2026-12-08): "Yes"** — the first ship carries 0.1.0 |
| 11.2 itch.io pipeline set up when builds exist (not before); Xbox is the primary development focus; no Pages, no archives. A release's `ship: yes` entries are the rebuild/upload trigger under the changelog scheme | game | 11.1 | pipeline built + proven 2026-12-08 (ahead of 11.1's content, under Vira's 48-hour deadline): export presets (Windows ship + Linux proof), `tools/build.py`, and `protocol/itch-ship-pipeline.md` are in place; the Godot 4.7.2 export templates are installed on the build VM (checksum-verified); a real Windows export of the current tree completes (exe 109,148,160 B + pck) and the same tree's Linux proof build boots through the boot-smoke seam with `data_problems=0`, matching the source control. The proof caught a real defect — binary scene conversion dropped the menu screens' composed chrome nodes in exported builds; `project.godot` now keeps text resources on export (see its comment). Remaining at release time, by design: completing/verifying the itch page setup and the upload — the doc lists them as mechanical steps. **Visibility is settled (Vira, 2026-12-08): "Public. I have part of it set up already."** — the page ships public, and release-time step 3 verifies the setup Vira already has in place rather than assuming a blank slate. The page/upload themselves wait for a release build worth shipping (11.1's content) |

## DepthDriver-side dependencies (cross-references, not tracked here)

Tracked in DepthDriver's own process (the main chat); listed so
the sequence above is honest about what it waits on:

- **Portable Godot testbed** in DepthDriver — needed by 4.1 —
  **landed**: DD PR #268 (issue #267) ships it at
  `depthdriver/godot/testbed/`; the game-side step is item 4.1,
  done.
- **DepthDriver's Godot-project setup steps**, including the
  testbed copy/link step as a general setup step — the requirement
  is recorded in the integration design — **landed** on the
  DepthDriver side as the same delivery (`dd godot testbed
  --into <project>`); this repo's setup step wraps the pinned
  submodule's command (item 4.1).
- **Export schema/version specification** — the DepthDriver half
  of 1.3 — **landed**: DepthDriver's `docs/EXPORT.md` and its
  `schemas/` files state the contract (DD PRs #211/#223,
  2026-12-07; DD issue #208 closed). The game-side half is item
  1.3, done; the pin move that brings a contract-carrying
  DepthDriver revision into this repo has since landed (game
  PR #80, pin `59f9caf`), so both halves stand on the same
  revision.
- **Dialogue conditions (interaction-history)** — the
  DepthDriver-side design the game's dialogue runtime waited
  on — **landed**: DD PR #297 (2026-12-07) settles the split —
  DepthDriver authors the vocabulary (interaction kinds on
  relations), the progression-flag catalog, and named compound
  conditions, exported on `dd.data-export/1`; the game owns
  the interaction log, the flag values, and the evaluator.
  The pin carrying it is game PR #80's; the game-side runtime
  (the story store, the evaluator, the dialogue runtime) has
  landed in the dialogue-runtime PR, which closes the hub
  build queue's deferred dialogue item. Feedback recorded
  there for the DepthDriver side, both points since settled
  on the DD side: (1) the npc dialog model's `key` column was
  labelled "Text key" where the game's text-key junction
  derives keys and never authors them (the runtime reads the
  column as the line's id) — DD PR #315 renamed the column
  to "Line id", the record field unchanged. **Closed.**
  (2) The landed dialog model then carried no authored
  choice/branch structure — branching was condition-selected
  lines — **designed** in DD PR #315
  (`docs/design/dialogue-choices.md`, issue #312 closed):
  decision points are authored on the npc dialog step as
  `decisions`/`options` tables beside `lines`, in the
  settled vocabulary (decision = the point, option = one
  offered alternative, picked = the condition leaf
  `{picked: {subject, decision, option}}`; "choice" leaves
  the DD vocabulary entirely, and the game's interim
  `chose:` keys keep their spelling). **Built**: DD PR #320
  landed the decisions/options tables with the per-option
  extras (a check marker, a consequence id, an icon
  reference to a ui subject), `dd check` validation, and
  the export carrying the tables inside the dialog section;
  DD PR #326 landed the `picked` leaf (issue #314 closed).
  What remains is game-side: the adoption is roadmap item
  1.7, at the game's pace — the interim `chose:` keys keep
  working until conditions migrate per-condition.
- **Scene-native decision points** — DD issue #318 —
  **designed and closed** on the DD side (closed
  COMPLETED, 2026-12-08): the design landed in DD's
  `docs/design/dialogue-choices.md` (commit `ee51411`),
  as that doc's "Decisions in story scenes" section —
  the story-scene type's script step gains `decisions`
  and `options` tables in exactly the npc dialog tables'
  shape, a beat naming a decision is that decision
  point, and the `picked` leaf resolves scene decisions
  through the same index. What remains DD-side is the
  **build**: DD issue #331 (spec item `scene-decisions`
  in DD's own roadmap), open, its design-first step
  done. The game's interest is unchanged: it intersects
  the game's story-scene cinematics and the ERROR-room
  dialogue test role (the ERROR room is the designated
  first end-to-end test of DepthDriver's dialogue
  systems): scene-native decision points are where that
  test's fuller form waits. Game-side consumption waits
  on the build and a pin move carrying it; nothing is
  built against a stand-in for it.
- **Studio fidelity-reference feature** — native to DepthDriver,
  a real studio build tied to its model review area; needed by
  10.1. The studio itself has been **live on Vira's laptop
  since 2026-12-07** (DD PR #263, running from the studio's
  own checkout) — the "studio running on her laptop" half of
  10.1's start condition is met, and the "still owed"
  premise is retired. What remains for 10.1 is Vira creating
  the per-content fidelity references through the live
  studio: content work on her side, not a DepthDriver build
  still owed.
- **DepthDriver smoke system** — the engine, watch mode, and the
  studio Smoke page with Build-page setup badges — **landed**,
  DD PRs #153, #160/#164/#166, and #162 (2026-12-07). It is the
  instrument 10.2 names: the watcher runs each Phase 5 content
  type's smoke cases on Vira's laptop, keeping that type's DD
  path verified after it flows.
- **Tile seam pass confirmation** — DD issue #128 — the
  game's 5.3 tileset gate (`design/content/tilesets.md`;
  the design index) names "the seamless pass being
  confirmed end-to-end (DepthDriver issue #128)" as its
  DD precondition. Issue #128 is **closed** on the DD
  side. **Answered by the main chat (2026-12-07): the
  closure *is* the end-to-end confirmation the gate waits
  on — there is no successor item.** DD PR #151 fixed the
  root cause (the seamless decode node cropping a BHWC
  picture as if it were BCHW) and its record carries the
  full seam pass running end to end on Vira's PC (worst-axis
  seam ratios 1.019 / 0.995 at 512, verdict ok). 5.3's DD
  precondition is **met**; the game design docs state the
  satisfied gate (game PR #87).
- **Studio animation-browser equivalent** — replaces the demo's
  animation browser (not rebuilt in tools). Open; not on this
  roadmap's critical path.
- **media.py's generative half** in DepthDriver — bears on later
  Phase 5 content breadth. Open.
- **Configurable storage backend (SQLite default)** — **landed**,
  DepthDriver PR #157 (2026-12-07). The game side catches up via
  1.1 and 1.2.

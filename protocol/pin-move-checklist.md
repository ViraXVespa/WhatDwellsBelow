# Pin-move checklist

**Superseded 2026-12-11** — Vira abolished the DepthDriver pin;
the submodule tracks DepthDriver main and updates automatically
on pull. See `depthdriver-auto-update.md`. This checklist is kept
as the record of the old procedure.

How a DepthDriver pin move is done in this repo. The pin belongs
to this repo (`design/content/content-pipeline.md`, "Settled: the
submodule arrangement"): moving it is a deliberate, reviewed
change, and DepthDriver-side changes — contract changes above
all — reach the game only through one. This checklist is the
procedure every pin move follows, in order; the move's PR works
through it and says so. Roadmap item 1.1 records each move.

Two steps are mechanically enforced — the testbed freshness
check and the pinned fixture's provenance test fail the suite
when a move skips them. The rest are enforced by this list: a
move that skips a step silently is how the store drifted once
already (the template refresh below exists because a move's
review used to cover the export contract only).

## The steps

1. **Pick the target deliberately.** A named DepthDriver
   revision — normally a main merge — never "whatever main is
   at today" by the time the PR lands. Note what the range
   since the current pin carries that this game consumes
   (contract changes, template changes, fixes the game is
   waiting on).

2. **Contract review.** Review the contract section of
   `design/content/content-pipeline.md` against the target
   revision's `docs/EXPORT.md` and `schemas/`: every
   contract-visible delta (a new or changed lifted key, a
   schema change to any of the three export documents or the
   progression/relations catalogs they carry) is named in the
   contract section, and the reader and its fixtures are
   updated in the same PR if the contract moved. A delta the
   review finds but the section does not name is the move
   left unfinished. Non-contract schema files (benchmarks and
   the like) need no game-side update; say so in the PR when
   one appears, so the silence is a decision.

3. **Move the submodule.** Check out the target revision in
   `tools/depthdriver` and stage the gitlink. Nothing else in
   the submodule tree is touched — fixes land upstream through
   DepthDriver's own PR process, never as an in-place edit
   carried by a pin move.

4. **Store template refresh.** Reconcile the game's store
   (`depthdriver/` + `depthdriver.toml`) against the target
   revision's starter template
   (`depthdriver/templates/game/` in DepthDriver): template
   files the store lacks are copied in, template files that
   changed are reconciled, and the delta is recorded in the
   PR. Before overwriting anything, check whether the store's
   copy carries a settled game deviation — the standing ones:
   - the `area` type stays **retired** (its type file, recipes
     and relations entry never come back);
   - `depthdriver.toml` and `relations.yaml` are the game's
     own (SQLite backend, the fidelity reference in `[style]
     refs`, the widened `describes` set, the `features`
     relation) — the template's versions never replace them;
   - the fidelity reference stays ingested at
     `depthdriver/style/refs/fidelity-market.jpg`;
   - `subjects.sqlite` is preserved as it stands — a refresh
     never re-creates or orphans the store's database.
   Then regenerate `depthdriver/BUILD.md` with the pinned
   `dd build-list`, run the pinned `dd check` on the store
   (must pass), and run a fresh `dd data export` (the data
   document must carry `flags`, `conditions` and `relations`).
   The export writes `depthdriver/export/` as a side effect;
   the move does not commit it — the first committed export
   is roadmap item 1.5's.

5. **Testbed re-delivery.** Re-run `tools/setup_testbed.py`
   at the new pin. The delivered copy in `dd_testbed/` must
   match the pin's testbed (the suite's freshness check
   enforces this); if the delivery reports no changes, the
   testbed itself did not move between the pins — record
   that in the PR rather than leaving the step unmentioned.

6. **Fixture regeneration.** Regenerate
   `tests/fixtures/export-pinned/` with the pinned DepthDriver
   by its README's procedure (a scratch store, never the
   game's own store), and update the README's named pin to
   the new revision — the provenance test ties the two
   together and fails the suite when they disagree. If the
   fixture's scratch source cannot exercise something the
   new pin carries, record the gap in the PR; never invent
   fixture content beyond the established procedure.

7. **Roadmap.** Update item 1.1 in
   `protocol/dd-integration-roadmap.md`: the new pin, the
   date, what the move carried, and the item's Feedback —
   the contract review's findings, the store-refresh delta,
   and any DepthDriver friction the move surfaced.

8. **Verify.** The full suite green and the boot smoke green
   (`WDB BOOT OK … data_problems=0`), on top of step 4's
   `dd check` and fresh export. A move is not done on a
   partial pass.

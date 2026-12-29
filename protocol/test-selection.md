# Test selection

Status: **standing record — issue #372, settled by plan step 50
(2026-12-19).** This doc is where the tree says how its tests
are chosen: which runs are full, which are selected, and why.
It supersedes the 2026-12-18 record half (PR #383), which
described a tree whose only selection was evidence; the
selection is consumed now, and this doc describes the tree as
it stands.

## The selection

The selection is GameRight's carried instrument,
`gameright prove affected-tests` — never a local selector.
Given a pull request's change set (a three-dot diff against
`origin/<base ref>`), it derives the suites the change
touches from the tree's own structure and declaration:

- **The derivation** is the tree's Python import graph: a
  changed module selects the suites that reach it through
  the graph, each named with its derivation — the changed
  file and the import chain reaching it — so the selection
  can be judged, not trusted. A changed suite selects
  itself.
- **The declaration** is `design/affected.yaml`: the scope
  (`test_roots: [tests]`) and the always-run set — suites
  whose verdict depends on the tree as a whole, unioned into
  every PR selection. It names none today: its one member,
  `tests/test_skeleton.py`, retired in the test census act
  (2026-12-20) — its guards were the census's clear class,
  and no standing suite's verdict depends on the tree as a
  whole. The declaration's remaining answers stand at the
  instrument's defaults: `.github/workflows/`,
  `pyproject.toml`, `setup.cfg` and the declaration itself
  are full triggers (a change to any selects the whole
  suite); words and generated surfaces (`docs/`, `*.md`,
  `changelog/`) select nothing of their own.
- **The safe default** is the instrument's, and it is the
  load-bearing fact about this tree: a full trigger, an
  unmapped path, or a code change no suite imports selects
  the **whole suite**. The game's code is GDScript, which no
  Python suite imports — so every game-code change is
  unmapped, and the instrument's verdict for it is the full
  suite, by its own derivation, read from its own output.
  Selection narrows only what it can map: Python modules and
  the suites themselves, and words-only changes down to the
  always-run set.

## What runs where

- **Pull requests — the Checks suite job consumes the
  verdict.** `.github/workflows/checks.yml` couples
  GameRight the generated job's way, reads the selection
  with `tools/check_selection.py` (which runs the instrument
  `--pr`, without `--run`, and reads the verdict out of its
  output: `full_suite` and the `selected` count from its
  RESULT line — the instrument's settled form (GR #1554)
  carries the count there, never the list — and the selected
  modules from the derivation lines above it, the list held
  against the count), and runs what the
  verdict names through the tree's own runner
  (`tools/run_checks.py`, the by-suite reporting of issue
  #374): the whole suite on a full verdict, the selected
  suites on a subset. An empty selection — no suite speaks
  to the change and the always-run set beside it — runs
  nothing and says so on the job's face; the selection's own
  verdict is that run's test verdict. A selection that
  cannot be read (instrument missing, failed, or verdictless)
  fails the job: a gate that cannot read its selection does
  not pass as if it had. The job's name — and so the
  `Checks suite (Python + GDScript behaviour checks)`
  context branch protection requires — is unchanged, and it
  judges on every PR; only its content is selected.
- **Pull requests — the generated affected-tests job
  stands as the selection's evidence.** The generated job
  in `gameright.yml` runs the same selection with `--run`
  and reports it on the PR. Its run of a selected subset
  duplicates the subset the Checks job runs — a bounded
  redundancy, named here rather than hidden: the generated
  file is the generator's, and the job is the selection's
  public track record, the form in which the verdict and
  its derivations stand on the PR beside the gate that
  consumed them.
- **Pushes to main — the whole suite, unconditionally.**
  The same Checks job runs on `push` to main with no
  selection read at all: the default branch is where the
  whole tree is verified. This is the placement the carried
  form prescribes (GameRight's setup record: the scoping is
  a pull-request property; non-PR events run the check in
  full) — the full run did not disappear, it moved to where
  its verdict covers everything the PR path sampled.
- **Everything else is unchanged.** The boot smoke, caps,
  contracts, changelog, drift, roadmap and floor-check jobs
  run on every PR as before; no workflow carries a `paths:`
  filter. The weekly export smoke is selected by the
  calendar, not by the change, and is not test selection.

## The codemap-keyed leg — the named gap

Plan step 48 named the fuller form: selection keying on the
codemap's paths, failures reporting by CM- row. That leg
does **not** land here, and no local substitute stands in
its place. The carried codemap-keyed machinery — the prove
umbrella's cases and their reached set — reads a code map
in GameRight's own grammar, `design/code-map.md`, and this
tree's codemap stands in its own form at
`design/codemap.md` (the CM- rows the suites cite), on the
record of issue #135 and the carry-over settlement: the
conversion was deliberately not taken, and its stated
revival trigger is GameRight's checker learning this tree's
format. Read first-hand at this step, the instruments say
so themselves: `gameright prove coverage` on this tree
reports "no code map read (design/code-map.md)… Coverage is
unverified", and `gameright doc code-map check` fails with
`error=missing-code-map`. Until the upstream checker learns
the tree's format, a change's codemap rows cannot key the
selection; the import-graph selection above is what the
carried form offers this tree, and it is consumed whole.
The gap is named here and on issue #372's record; the cure
is upstream's, and this step builds nothing toward it
locally.

A second, smaller upstream defect stands on the same
record: the instrument's module-form `always_run`
resolution is broken on GameRight main
(`prove/affected.py` calls `test_module` without importing
it — a NameError for any adopter who declares a module
name). While the declaration named an always-run suite it
named it in the grammar's file form, which resolves; since
the test census act (2026-12-20) retired that suite the
always-run set stands empty, and the defect stands named
for the upstream cure, no longer worked around by anything
of this tree's because nothing here needs the form.

## The eight named gaps — the disposition record

Step 47's suites half (issue #373) left eight suite files as
named gaps — suites proving surfaces no codemap row covered
yet. Their disposition as a set stood only on that issue's
face; it stands here now, each entry read back against the
tree.

Cited at step 48 (PR #417), in the step-47 header form,
against the rows that step created or extended:

- `tests/shot_artifact_check.gd` — CM-systems-shot-protocol
- `tests/shot_protocol_check.gd` — CM-systems-shot-protocol
- `tests/test_shot_protocol.py` — CM-systems-shot-protocol
- `tests/test_checks_runner.py` — CM-tooling-repo-checks
- `tests/test_testbed_delivery.py` — CM-content-depthdriver

Retired with their subjects:

- `tests/test_caps_ratchet.py` — retired in PR #410 (step
  49's caps adoption) with its subject, the local caps
  ratchet. Its drift-splitter tests moved to
  `tests/test_ci_drift_check.py`, which cites
  CM-tooling-repo-checks (its header landed in PR #423).
- `tests/test_changelog.py` — retired in PR #416 (step 49's
  changelog adoption) with its subject, the local changelog
  tool.
- `tests/test_changelog_assemble.py` — retired in PR #416,
  the same subject.

Step 51's verification (§2 of protocol/step51-verification.md)
read the result back: 53 suite files present, every one
citing after PR #423, and the three retired files verified
absent with their subjects. This section is the disposition
list's standing home; issue #373's face carries the pointer
here.

## What is not claimed

- No path filters exist anywhere in this tree's workflows;
  the narrowing is the instrument's derivation, not a
  trigger list.
- No PR-time job outside the Checks suite is skipped,
  shortened, or gated by what the change touches.
- Game-code changes do not get cheaper PRs under this
  settlement: the instrument maps none of them, and its
  safe default spends the full suite on each. What the
  settlement buys is the words-and-Python surface's cost,
  the always-run floor under every PR, and a full run whose
  standing moved to the branch it verifies.

The doors refusal at #135 stands with its revisit triggers
and is not reopened by this record: a repo can refuse doors
and still say how its tests are chosen. This doc is that
saying.

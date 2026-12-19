# Step 51 — the verification read-back

Status: **recorded — plan step 51 (issue #373), 2026-12-19.**
Codemap row: CM-tooling-repo-checks.

The read-back of the citation and selection settlement: the
counts the programme has been carrying, re-measured live against
the tree they describe. Basis: `origin/main` at 0fe7908 (the
merge of PR #416), read 2026-12-19. Every count names its
population; each instrument was calibrated against a count the
record already trusts before it was believed.

## 1. Design-doc citations — verified as stated

Population: **41 design docs** — every `*.md` under `design/`
recursively (42 files), minus `design/codemap.md` itself, the
map the citations point at, not a citing doc.

**40 of 41 cite** a codemap row in the tree's prose citation
form (the parenthetical `(codemap row: CM-…)` and the sentence
form `Codemap row: CM-…` both stand in the tree). The one
non-citer is `design/README.md`, the design index, which stands
outside the practice by the desk's recorded call (2026-12-18) —
the call's home is the index itself (design/README.md, "This
index and the citation practice"). Every cited ID resolves
against the codemap's 52
rows; no citation names a row that does not exist. Cross-check:
the same instrument reads the desk's step-47 landing count
(39 of 41, the splash doc then uncited) one landing earlier —
the splash doc cites CM-ui-splash since PR #412, and 40 is
that count carried forward, not a new one.

Own-row completeness, measured separately: four docs do not
cite every row whose Design-doc cell names them, and they are
named here for the desk's disposition, not cured by this
record. `design/content/content-pipeline.md` never cites
CM-content-depthdriver, the row that names it alone (it cites
CM-content and CM-systems-loc). `design/systems/inventory-and-gear.md`
never cites CM-systems-inventory-and-gear, the row that names
it alone (it cites CM-systems-game-data only).
`design/systems/boot-and-flow.md` does not cite
CM-systems-campaign or CM-systems-settings-profile, both of
which name it as their design doc, nor CM-systems-shot-protocol,
which names it beside `protocol/shot-protocol.md`.
`design/ui/menus-and-hud.md` does not cite CM-ui-report-bug,
which names its Report Bug section.

## 2. Suite citations — the count verified, the population corrected

Standard: the figure audit's own — a suite file names a CM-
row somewhere in the file. Calibrated at the audit's checkout
(cb52cf4), where that standard reproduces the audit's count
exactly: 31 cited of 48. (The header form alone under-reads:
several suites have always named their rows in test logic.)

Population: **53 suite files present** under `tests/` —
30 `test_*.py` + 23 `*_check.gd`. **52 cite.** The one that
does not is `tests/test_ci_drift_check.py`, created by PR #410
as the successor home of the drift-splitter tests when
`test_caps_ratchet.py` retired; CM-tooling-repo-checks names
it in its Code column, but the suite itself carries no
citation. It is named here for the desk's disposition, not
cured by this record.

The recorded "52 of 55" denominator is the pre-retirement
population, and it no longer describes the tree. Of those 55:
the 52 citing files stand present and citing, and the three
retired files — `test_caps_ratchet.py` (PR #410),
`test_changelog.py` and `test_changelog_assemble.py`
(PR #416) — are verified absent, with their subjects absent
with them (`tools/caps_ratchet.py`; `tools/changelog.py` and
`tools/changelog_render.py`). Retired with their subjects,
not gaps. The 53rd present file is the successor suite
above, which the old denominator never counted. Form note:
41 of the 52 carry the step-47 header form; 11 Python suites
name their rows in test logic (codemap-row pin tests and
row-id tuples) — the form the figure audit counted them
under from the start.

## 3. Selection and failure naming — does not hold yet; step 50 outstanding

The claim — game PR checks select by codemap paths, and a
failure report names its CM- row — is plan step 50's
deliverable, and step 50 has not landed on this basis: its
branch (`feat/372-step50-selection`) stood at main's head,
clean, with no PR open at this read. The desk re-reads this
half when step 50 lands.

On main, selection is evidence-only, exactly as
`protocol/test-selection.md` records: no `design/affected.yaml`
declaration stands, and the carried instrument
(`gameright prove affected-tests`, run locally against this
tree) answers a change under one row's code —
`game/services/save.gd`, CM-systems-save — with "unmapped
change: game/services/save.gd — safe default, the whole
suite" for every suite: all 30 Python suites selected, no
row named in any derivation. A design-doc-only change
selects nothing. Until the codemap-keyed declaration lands,
no PR check selects by codemap paths and no failure report
names a CM- row; a staged failing test would only re-prove
that absence, so none was staged. Issue #372's record of
the current state stands accurate meanwhile.

## What this record is

The verification step's product. It cures nothing it
measured: the four own-row gaps (§1), the one uncited
successor suite (§2), and the outstanding selection half
(§3) are named for the desk to route. What it settles is
which of the settlement's figures the tree still stands
behind — the design count whole, the suite count with its
population corrected, and the selection claim carried as
step 50's open deliverable rather than as a standing fact.

---

## Addendum — the §3 re-read, selection and failure naming (2026-12-19)

Basis: `origin/main` at 83d00f1 (the merge of PR #421, plan
step 50's landing; issue #372 closed on it), read
2026-12-19. The record above stands unedited; this addendum
is the re-read its §3 named. Each verdict below is read from
the instruments' own output over material staged for the
purpose — single-shape change sets and a deliberately
failing suite, all in scratch trees, never on main.

### Selection — holds for words and for game code; the consumption breaks on a subset of two or more suites

The reads ran the tree's own adapter,
`tools/check_selection.py` — the exact read the Checks job
performs — over three single-shape change sets, judged by
the locally installed instrument (`gameright prove
affected-tests`, `judge_version=0.3.4` as the local editable
install reports it).

- **Words only** (one protocol doc changed): the instrument
  answers `selected=['tests.test_skeleton']`,
  `full_suite=False`, the derivation "always-run: its
  verdict depends on the tree as a whole"; the adapter reads
  `RESULT PASS verdict=subset selected=1` and writes the one
  module. As the record states.
- **One suite changed** (`tests/test_combat.py`): the
  instrument's verdict is exactly the record's —
  `selected="['tests.test_combat', 'tests.test_skeleton']"`,
  `full_suite=False`, derivations "the changed file is
  itself a test" and the always-run line — **and the adapter
  cannot read it**: `RESULT FAIL error=no-verdict` ("the
  selection could not be read: no verdict on the RESULT
  line"). The instrument quotes a field whose value contains
  a space; a list of two or more names contains ", " and
  prints double-quoted, and the adapter's parse
  (`SELECTED_RE` in `tools/check_selection.py`) requires the
  unquoted spelling. A one-name subset prints unquoted and
  parses; a full verdict returns before `selected` is
  parsed; so every subset of two or more suites is
  unreadable to the adapter — and by the adapter's own
  doctrine, an unreadable selection fails the Checks job at
  its selection step. The adapter's own suite
  (`tests/test_check_selection.py`) does not pin the shape:
  its one parsed subset fixture names a single suite, and
  its multi-name fixture is a full verdict, whose `selected`
  field is never parsed. The break is therefore live on the
  record's own canonical subset — one changed suite beside
  the always-run suite — and no board run has read it yet:
  the one suite-shaped PR since the landing (PR #423) has a
  head that predates step 50's workflow, so its Checks job
  ran the pre-landing form. Named here for the desk to
  route; this re-read does not cure it.
- **Game code** (`game/services/save.gd`): the instrument
  answers `full_suite=True`, every suite's derivation
  "unmapped change: game/services/save.gd — safe default,
  the whole suite"; the adapter reads `verdict=full`. As
  the record states, plainly and in full.

The quoting convention is not a local judge's accident: the
live judge (0.3.8 — the generated affected-tests job on
PR #423, run 50470023360) prints it too, `changed="[...]"`
quoted for its spaces beside an unquoted one-name
`selected`. One difference between the judges stands
observed and unsettled: that live `--run` line's `selected`
names the changed suite alone, without the always-run suite
the local `--pr` read unions in. The two lines are
different modes of different judges; what the live `--pr`
form prints, no evidence available to this re-read settles,
because no suite-shaped PR has yet run under the landed
Checks workflow.

### The subset path, exercised live

This addendum's own PR is the first subset-shaped PR under
the landed workflow: a protocol record and its changelog
entry, both words surfaces, drawing the one-name subset.
The board's read of its Checks job — the selection step's
derivation and the suites actually run, quoted from the
job's log — is appended to this addendum as its completion
note, in the same PR, once the run lands.

Completion note — the live exercise has landed. This PR's
Checks job (run 50470897070, judged by the live install,
gameright 0.3.8) took the subset path end to end. Its
selection step, from the job's log:

```
RESULT PASS selected=['tests.test_skeleton'] derivations="{'tests.test_skeleton': 'always-run: its verdict depends on the tree as a whole'}" full_suite=False changed="['changelog/unreleased/next-step51-selection-reread.md', 'protocol/step51-verification.md']" judged_by=gameright-prove judge_version=0.3.8
RESULT PASS verdict=subset selected=1
```

and its run step ("Run the selected suites, reported by
suite") in full:

```
PASS	tests.test_skeleton
RESULT PASS suites=1 failures=0
```

The whole suite did not run on this PR; the one suite the
verdict named ran and passed, and the job read green. Two
things this settles beyond the local reads: the live
`--pr` form — the form the Checks job consumes — unions
the always-run suite into `selected`, as the record states
(the `--run` line observed on PR #423, which did not, is a
difference between the instrument's modes, and the
consumption form is the one verified here); and the live
judge prints the one-name `selected` unquoted, the adapter
reads it, and the subset path the record describes is the
path this PR's gate actually took.

### Failure naming — the report names the suite; no link in the chain names its row

A deliberately failing suite, staged in a scratch tree with
its header citing CM-tooling-repo-checks, run through the
runner's named-modules form (`tools/run_checks.py
tests.test_deliberate_failure`), reported in this shape,
verbatim in every naming part:

```
FAIL	tests.test_deliberate_failure
--- tests.test_deliberate_failure (output tail) ---
FAIL: test_fails_on_purpose (tests.test_deliberate_failure.TestDeliberateFailure.test_fails_on_purpose)
AssertionError: 1 != 2 : deliberate failure, staged for the read-back
RESULT FAIL suites=1 failures=1 failing=tests.test_deliberate_failure
```

and in the job summary: "Failing: `tests.test_deliberate_failure`"
above the by-suite table's FAIL row. The report names the
suite — module, test, file and line — four times over. The
string `CM-` appears zero times in the full report (log and
job summary together, counted by grep), and zero times in
each link that produces it: `tools/run_checks.py`,
`tools/check_selection.py`, `.github/workflows/checks.yml`.
The suite's own in-file citation never surfaces in its
failure report. So the plan's fuller form — a failure
report names its CM- row — does not hold on the landed
tree; `protocol/test-selection.md`'s named gap already says
exactly this, and the measurement confirms the record
rather than the hope.

### What this settles

§1 and §2 stand as recorded. Of §3's claim, re-read after
step 50 landed: selection by the carried form holds where
the verdict is full or names one suite, and the consumption
breaks — named above, with its evidence — on any subset of
two or more suites; failure naming names suites, not rows,
as the landed record itself states. Issue #373's closure
therefore does not rest on a clean pass: the citation
halves are verified, and the selection half carries one
named defect for the desk to route.

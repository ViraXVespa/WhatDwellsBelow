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
outside the practice by the desk's recorded call (issue #373,
2026-12-18). Every cited ID resolves against the codemap's 52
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

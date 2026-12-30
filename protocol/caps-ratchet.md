# The caps protocol

Status: **native — issue #396 (plan step 49, caps half),
2026-12-18; the course stand-down landed 2026-12-30.** The caps
layer runs on GameRight's own baselines ratchet: the instruments
judge against baselines they mint and keep themselves. **Since
the Author's rulings — baselines are the weekly sweep's alone
(2026-12-29) and "There shouldn't be any size checks outside of
the weekly sweeps." (2026-12-30) — the weekly sweep is the size
system's only running form in this tree: no size check runs in
a pull request's course or in a local gate, a PR carries size
measurement on its record alone, and banking is the weekly
act's. The sibling legs stand in GameRight (GR #2868) and
DepthDriver (DD #3167); this document's statements are read
under the ruling throughout.** This supersedes the local ratchet built under
issue #157 step 2 (2026-12-10), which stood in for the baseline
mode gameright 0.2.0 lacked (the gap was GameRight #338, now
landed). The #157 settlement stands underneath the adoption
unchanged: measure a baseline, wire the caps as a ratchet over
it, and let the chartered Cutter desk work the sweep list.

## The pieces

- **`design/routes.yaml`** — the declaration the instruments
  read: `code_roots` (game, tests, tools, dd_testbed) and
  `file_types` (python and gdscript, each capped at the
  **10,000-byte floor**). Without it, GameRight's defaults point
  at `scripts/` and `tools/data/`, which hold none of this
  tree's code — file-cap examined zero files here until the
  declaration existed. gdscript's one known duplicate basename,
  `hub.gd`, is allowed by name in the declaration and carried
  as a baselined dupe in the script-cap baseline; any other
  dupe fails.
- **`design/file-cap-baseline.json`** — the file-cap baseline,
  minted by the check's own `--save-baseline`, never
  hand-authored: 59 standing entries at adoption, every file
  over the floor with its measured size. This is the sweep
  list.
- **`design/script-cap-baseline.json`** — the script-cap
  baseline, minted the same way: 48 standing entries plus the
  one baselined dupe (`hub.gd`) at adoption.
- **`.github/workflows/caps.yml`** — hand-owned (see the
  deviations below). Its caps job runs the two native commands
  on workflow_dispatch alone — the weekly sweep's act; on a
  pull request it stands in the course and judges nothing. The
  same workflow carries the hand-owned **contracts job**
  (issue #186, below).

## How judging works

The standing form judges the tree in front of the check, and
it runs only in the weekly sweep's act:
`gameright prove baselines` reads both baselines and classifies
each as CURRENT, BANKABLE, RAISE, DEFECT, or UNJUDGED; the two
cap checks fail on a file over the floor that is not in the
baseline, a baselined file grown past its recorded size without
its recorded raise, a duplicate basename the baseline does not
carry, and a `.gd` file outside the declared code roots
(script-cap's stray rule).

The pull-request change form stood down under the ruling and
runs nowhere now. Its discipline is kept here as the record of
what the sweep's banking answers to: `--change-base origin/main`
read the baseline **as it stands on the base ref** and judged
the PR's own baseline changes as claims against it, so a PR
could not mint the baseline that acquitted it (the issue #375
discipline, carried by the instruments then). A PR today
carries only measurement — a landing's new sizes stand on its
record for the sweep to bank. Under the discipline:

- an entry that shrank, dropped under the floor, or left is
  **banking** — reported as progress (BANKABLE), never taxed,
  and it takes effect when the baseline re-derives at landing;
- an entry added or grown is a **raise** — refused, unless the
  save that minted it carried the pair
  `--allow-raise "<reason>" --raise-issue "#NNN"`. The record
  lives **on the entry itself**, in its `raises` list
  (`from`, `to`, `reason`, `issue`), and `--baseline-base`
  audits the chain byte-exact from the ref value to the
  standing value.

The seven raise records the #375 discipline kept as
`# raise:` comments in the retired text baseline are carried
into the JSON entries' `raises` lists by this adoption, with
their `from`/`to` taken from PR #398's diff (all seven are
issue #373's codemap-citation raises) — the discipline's
records did not vanish with the file that held them.

**Landing derivation.** A baseline is a derived file, and its
derivation is the weekly sweep's act alone: the sweep re-derives
from the landed tree by the checks' own saves, banking what the
landings' records carry — no PR re-saves a baseline in its
course, and there is no baselines job in the generated CI,
deliberately (GameRight #873's ground, carried into the
ruling's form). `gameright prove baselines` is the read that
classifies what a landing left, and it runs in the sweep's
pass over the standing tree. The discipline the sweep banks
under: entries only shrink, except by a recorded raise.

**The sweep direction is down.** Cap values are the floor the
#157 decision set: when a baselined file is split, the split's
landing record carries the new measure and the weekly sweep's
re-save takes the entry off the list — never the split's own
PR. Nothing new joins the baseline; a new over-floor file
belongs in a split, not in a raise.

## coupling.py is baselined debt (the Author's ruling, #396)

One file once stood outside the size judgement by name:
`tools/coupling.py`, allowed in the retired
`design/caps-allowances.txt`. It is the house coupling
pattern's one moving part, carried byte-identically by every
coupled repo — its size is the pattern's. The caps Gather put
three shapes to the Author: accept it as baselined debt, keep
a local exemption layer (the retirement would fail), or grow
a first-class allowance in GameRight first (the desk's
recommendation). **Her ruling (2026-12-18): accept
coupling.py as baselined debt.** It stands in
`design/file-cap-baseline.json` as an ordinary entry at its
measured size and is judged like everything else; the
allowance file retired with this adoption, and the
recommendation stands on the record as considered and not
taken. This retires the tree's standing "never judged"
treatment of the coupling pattern's size — a recorded
discipline change, made here on purpose.

## What retired in this adoption

- `design/caps-baseline.txt` and `design/caps-allowances.txt`
  — the text baseline and the allowance file.
- `tools/caps_ratchet.py`, `tools/caps_declarations.py`,
  `tools/caps_files.py` — the local gate and its declaration
  machinery; the instruments carry the discipline natively.
- `tests/test_caps_ratchet.py` — its caps portions retired
  with their subject. Its drift-splitter tests were never caps
  debt and moved, unchanged in substance, to
  `tests/test_ci_drift_check.py`.

## The ruleset's record lives here (the shape-(A) call)

This adoption does **not** declare `design/prove_rules.yaml`.
Declaring it makes a fresh `gameright setup ci` generation add
the **`prove` umbrella job** — the diff-driven prove surface
over the tree's ruleset — which is plan step 48/50's surface,
not this adoption's. The desk's call was shape (A): the
declaration waits until step 48/50 lands it together with its
surface; this adoption neither grows the drift check's
exemption set to smuggle the job in early (shape B, not taken)
nor absorbs the prove surface ahead of step 48's manifest and
step 50's settlement (shape C, not taken). Until then, the
ruleset's record is this document — file-cap and script-cap,
each judged whole-tree in the weekly sweep's act alone — and
caps.yml's caps job is that act's standing route (its
workflow_dispatch form); in a pull request's course the job
stands and judges nothing.

## The generated-CI deviations (recorded, deliberate)

Declaring `design/routes.yaml` makes `gameright setup ci`
detect the routing surfaces for this tree because the
generator couples them to the file's mere presence (filed
upstream as **GameRight #339**). `.github/workflows/gameright.yml`
therefore carries recorded deviations from a fresh generation,
guarded by `.github/workflows/gameright-drift.yml` and
`tools/ci_drift_check.py` (the exemption set there —
`{"load-graph", "file-cap", "script-cap"}` — is unchanged by
this adoption):

- the **load-graph job is removed** — RETIRED as a hand edit
  2026-12-18: the doors/routes surface is declined on the
  record of issue #135, this tree declares no doors for
  load-graph to check, and the current generator no longer
  emits the job for a tree that declares no doors, so the
  removal is the generation's own shape now. If #135's revisit
  triggers are ever met and doors are adopted, the job comes
  back by regeneration, and this record is updated in the
  same PR.
- the **file-cap and script-cap jobs are removed**: the caps
  are judged from the hand-owned caps.yml instead, on the
  ground of **GameRight #1289** — the generated script-cap job
  judges the transient `.coupling` checkout the coupling
  provisioning leaves in the tree (the partner's own `.gd`
  files enter its cap, dupe, and stray judgements), so the
  generated form cannot judge a coupled Godot tree until the
  instrument excludes the coupling tree. On the same ground,
  caps.yml's caps job judges a pristine `git worktree` of the
  head commit rather than the workspace itself: script-cap
  scans the whole tree, and the coupling checkout is
  provisioning, not tree content. Since the Author's size
  rulings (2026-12-29, 2026-12-30), that judging runs only in
  the weekly sweep's dispatch act; in a pull request's course
  the job stands down and judges nothing. When #1289 cures, the
  generated jobs return by regeneration, the drift exemption
  set shrinks to `{"load-graph"}` in that act, and caps.yml's
  caps job retires.
- the **baselines trailing note**: with standing baselines in
  the tree, a fresh generation's gameright.yml carries the
  generator's note about them (GameRight #873's text) in its
  trailing notes. This adoption syncs the installed file's
  trailing notes to the fresh generation's text — a notes-only
  sync; the jobs stand as recorded above.
- the **version-report step names the coupled dist** —
  RETIRED 2026-12-17: the generator emitted `pip show .`,
  which reads the package rooted at this tree — and this
  tree's root is a game, not the partner's dist — so every
  generated job failed at the report step on the
  reconciliation's first CI round, and both generated
  workflows carried a hand edit reading `pip show gameright`
  instead (filed upstream as GameRight #849). The 0.3.4
  generator emits the dist's name itself; the edit retired
  by regeneration in the 0.3.4 adoption, as this record
  promised it would.

The drift check keeps the rest honest: it regenerates both
workflows in a scratch copy on every PR with the coupled
gameright and fails on any check-surface difference beyond
the recorded removals — the preamble, every kept job's steps,
the auto-render file's render step, and the generator's
trailing notes must match a fresh generation exactly.
Provisioning steps (partner checkouts, the coupling install,
the version report) are normalized away in both texts before
comparison: provisioning shape is the coupling's business, not
the drift check's. A bare `gameright setup ci --check` cannot
express the recorded exceptions, which is why the check lives
in a tool of this repo's own; the coupling that forces it is
#339 upstream.

**The 2026-12-18 regeneration.** The generator moved on
GameRight's main after the 0.3.4 regeneration (the drift read
on main stood at 4: the gameright.yml preamble, its floor-check
and roadmap jobs, and the autorender file), so the pair was
regenerated again from the coupled current GameRight tree and
the standing removals re-applied — file-cap and script-cap
out, the rest as generated. The autorender file's regenerated
form carries the generator's current trigger discipline (the
push trigger names the default branch) and its landing-cure
delivery (a render that cannot push to the protected branch
lands by pull request instead). Judged locally against the
current GameRight checkout — not the stale sibling — drift
reads 0.

**The generated-CI reconciliation landed (issue #186,
2026-12-16).** The pair (gameright.yml,
gameright-autorender.yml) was regenerated by the coupled tool
(gameright 0.3.2), whose generator emits the coupling's CI form
itself for a tree carrying coupling.toml — partner checkout,
editable install, version report, no published copy anywhere.
The drift workflow moved to the same form. The roadmap adopted
the coupled judge's stored-status discipline in the same
landing: every roadmap item now names its source of truth — an
`issue:` citation (four tracking issues filed for the Queue E
steps and the mystery-lines item that had none: #189–#192) or
a `manual:` reason where the state is genuinely kept by hand
(the Author's ship acts, other repos' boards, settled
rulings) — stored statuses were synced from the board, and
`gameright doc roadmap check` under the coupled tool passes
clean (10 milestones, 50 items, 0 problems).

**The contracts check's home (issue #186's desk call,
2026-12-16).** The coupled generation emits no contracts job
for a tree that declares no doors, yet `gameright prove
contracts` passes against this tree (150 commands, 0 problems)
and the check is wanted. The decision: it lives as a
**hand-owned job in `.github/workflows/caps.yml`**, beside the
caps job, on the same coupling provisioning. The alternatives
were weighed and set aside: declaring doors this tree does not
have, so a generator would emit the job, bends the declaration
to the tool; and a separate new workflow would duplicate the
coupling provisioning a third time for one job. If doors are
ever adopted (#135's revisit), the generated job returns by
regeneration and this job retires in the same PR. This
adoption keeps the decision and the home; only the caps job
beside it changed form.

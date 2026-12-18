# The caps ratchet

Status: **built — issue #157 step 2, 2026-12-10.** The cutter
layer the harness audit found unscoped, adopted in the phased
shape #157's decision records: measure a baseline, wire the caps
as a ratchet over it, and let the chartered Cutter desk work the
sweep list. The full BOT.md constitution stays unadopted until
its revisit trigger (the start of the Queue E generation phase).

## The pieces

- **`design/routes.yaml`** — the declaration the instruments
  read: `code_roots` (game, tests, tools, dd_testbed) and
  `file_types` (python and gdscript, each capped at the
  **10,000-byte floor**). Without it, GameRight's defaults point
  at `scripts/` and `tools/data/`, which hold none of this tree's
  code — file-cap examined zero files here until the declaration
  existed. gdscript's one known duplicate basename, `hub.gd`, is
  allowed by name in the declaration; any other dupe fails.
- **`design/caps-baseline.txt`** — the measured baseline: every
  file over the floor with its size when measured (58 files at
  adoption: 48 gdscript, 10 python). This is the sweep list, in
  sweep order (largest first is the order the Cutter desk works;
  the file itself is path-sorted for reviewable diffs).
- **`tools/caps_ratchet.py`** — the gate. It runs
  `gameright prove file-cap` and `prove script-cap` in-process
  and diffs their rows against the baseline. It **fails** on: a
  file over the floor that is not in the baseline; a baselined
  file that has grown past its recorded size; a duplicate
  basename the instruments report; a `.gd` file outside the
  declared code roots (script-cap's stray rule). It **reports as
  progress**, never failure: a baselined file that shrank, dropped
  under the floor, or was removed.
- **`.github/workflows/caps.yml`** — the ratchet wired into CI
  on every PR, running the gameright tooling from the coupled
  GameRight tree (the coupling's CI form, `protocol/coupling.md`)
  as the generated workflows now do. The same workflow carries
  the hand-owned **contracts job** (issue #186, below): the
  generated pair no longer emits a contracts job for a tree
  that declares no doors, and the check is wanted, so it lives
  here, on the same provisioning.

One file stands outside the size judgement by name:
`tools/coupling.py`, allowed in `design/caps-allowances.txt`,
the ratchet's own input file. It is the house coupling
pattern's one moving part, carried byte-identically by every
coupled repo — its size is the pattern's, and trimming it to
fit the floor would fork the coupling. The allowance is not a
baseline entry (nothing new joins the baseline; the sweep
doctrine stands untouched) and it is not sweepable: it leaves
only when the pattern's own file shrinks under the floor or
the coupling retires. The ratchet reports it as ALLOWED. The
allowance lives in its own file rather than in
`design/routes.yaml` for a mechanical reason: the
instruments' routes reader rejects keys it does not know, so
a `size_allow` key beside `dupe_allow` would break file-cap
itself — the gap is the instruments' (a first-class size
allowance is theirs to grow), and the separate file is this
tree's answer until then.

## The baseline the gate reads (issue #375)

A gate that reads its baseline from the tree it judges can be
satisfied by that tree: grow a file, re-mint its baseline (or
add its allowance) in the same PR, and the old gate went
green. So on a pull request the ratchet runs with
`--base-ref`: the baseline and the allowances are read **as
they stand on the base ref**, and the PR's files are judged
against those. The checkout's own declaration files are read
only to judge their changes as their own act:

- an entry that shrank, or an entry or allowance that left,
  is **banking** — reported as progress, and it takes effect
  when it lands on the base;
- an entry added or grown, or an allowance path added, is a
  **raise** — refused, unless the declaration file carries
  its record: a comment line of the form
  `# raise: <path> — <reason> (issue #NNN)`, the local form of
  GameRight's `--allow-raise` / `--raise-issue` discipline
  (the reason and the issue, recorded beside the raise).

A re-mint inside a PR therefore moves nothing for that PR:
the gate never sees it. It takes effect when it lands on the
base, where the next PR is judged against it. The local form
(no `--base-ref`) still judges against the checkout, for a
seat measuring its own tree; the gate's CI form is the
base-ref one.

## Why a ratchet tool at all

gameright 0.2.0's file-cap has no baseline mode: it judges every
file against the cap absolutely, so wiring it raw would be red
from the day it landed and stay red while the sweep works —
a gate that is always red is a gate nobody reads. The gap is
filed upstream as **GameRight #338** (a `--baseline` mode for
file-cap/script-cap). If that lands, this tool retires in favour
of the instrument's own mode; until then the diff lives here,
computed in the job, on the record — not faked by raising the
floor to fit the tree.

The sweep direction is **down**. Cap values are the floor the
decision set, not the demo's numbers copied blind and not a
ratchet parked above the largest file: when a baselined file is
split, re-mint the baseline (`python3 tools/caps_ratchet.py
--write-baseline`, with the coupled gameright installed) in the
same PR, and the entry leaves the list. Nothing new joins the
baseline; a new over-floor file belongs in a split.

## The generated-CI deviations (recorded, deliberate)

Declaring `design/routes.yaml` makes `gameright setup ci`
detect the routing surfaces for this tree because the
generator couples them to the file's mere presence (filed
upstream as **GameRight #339**). `.github/workflows/gameright.yml`
therefore carries three hand-owned deviations from a fresh
generation:

- the **load-graph job is removed** — RETIRED 2026-12-18: the
  doors/routes surface is declined on the record of issue
  #135, and this tree declares no doors for load-graph to
  check; the current generator no longer emits the job for a
  tree that declares no doors, so the removal is the
  generation's own shape now and the hand edit is gone by
  regeneration. If #135's revisit triggers are ever met and
  doors are adopted, the job comes back by regeneration, and
  this record is updated in the same PR.
- the **file-cap job is removed**: superseded by the caps
  ratchet above, for the baseline reason given there.
- the **script-cap job is removed**: the same ground as
  file-cap — run raw it judges absolutely (48 files over the
  floor) while the ratchet's baseline discipline already
  governs script sizes.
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

`.github/workflows/gameright-drift.yml` keeps the rest honest:
`tools/ci_drift_check.py` regenerates both workflows in a
scratch copy on every PR with the coupled gameright and fails
on any check-surface difference beyond the three removals —
the preamble, every kept job's steps, the auto-render file's
render step, and the generator's trailing notes must match a
fresh generation exactly. Provisioning steps (partner
checkouts, the coupling install, the version report) are
normalized away in both texts before comparison: provisioning
shape is the coupling's business, not the drift check's. A
bare `gameright setup ci --check` cannot express the recorded
exceptions, which is why the check lives in a tool of this
repo's own; the coupling that forces it is #339 upstream.

**The 2026-12-18 regeneration.** The generator moved on
GameRight's main after the 0.3.4 regeneration (the drift
read on main stood at 4: the gameright.yml preamble, its
floor-check and roadmap jobs, and the autorender file), so
the pair was regenerated again from the coupled current
GameRight tree and the standing removals re-applied —
file-cap and script-cap out, the rest as generated. The
autorender file's regenerated form carries the generator's
current trigger discipline (the push trigger names the
default branch) and its landing-cure delivery (a render that
cannot push to the protected branch lands by pull request
instead). Judged locally against the current GameRight
checkout — not the stale sibling — drift reads 0.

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
2026-12-16).** The coupled generation no longer emits a
contracts job for a tree that declares no doors, yet
`gameright prove contracts` passes against this tree (150
commands, 0 problems) and the check is wanted. The decision:
it lives as a **hand-owned job in `.github/workflows/caps.yml`**,
beside the ratchet, on the same coupling provisioning. The
alternatives were weighed and set aside: declaring doors this
tree does not have, so a generator would emit the job, bends
the declaration to the tool; and a separate new workflow would
duplicate the coupling provisioning a third time for one job.
If doors are ever adopted (#135's revisit), the generated job
returns by regeneration and this job retires in the same PR.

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
  on every PR, with the same gameright pin (0.2.0) as the
  generated workflows.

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
--write-baseline`, with the pinned gameright installed) in the
same PR, and the entry leaves the list. Nothing new joins the
baseline; a new over-floor file belongs in a split.

## The generated-CI deviations (recorded, deliberate)

Declaring `design/routes.yaml` makes `gameright setup ci`
detect four surfaces for this tree — roadmap, contracts,
load-graph, file-cap — because the generator couples the
routing surfaces to the file's mere presence (filed upstream as
**GameRight #339**). `.github/workflows/gameright.yml` therefore
carries two hand-owned deviations from a fresh generation:

- the **load-graph job is removed**: the doors/routes surface is
  declined on the record of issue #135, and this tree declares
  no doors for load-graph to check. If #135's revisit triggers
  are ever met and doors are adopted, the job comes back by
  regeneration, and this record is updated in the same PR.
- the **file-cap job is removed**: superseded by the caps
  ratchet above, for the baseline reason given there.

Everything else in the generated pair is byte-for-byte the
tool's generation, and `.github/workflows/gameright-drift.yml`
keeps it that way: `tools/ci_drift_check.py` regenerates both
workflows in a scratch copy on every PR and fails on any
difference beyond the two removals above — preamble, kept job
blocks, and the whole auto-render file must match exactly. A
bare `gameright setup ci --check` cannot express the two
recorded exceptions, which is why the check lives in a tool of
this repo's own; the coupling that forces it is #339 upstream.

# The store's readable history

This folder holds the DepthDriver store's change history, rendered
as readable markdown for git. The store itself
(`depthdriver/subjects.sqlite`) is a committed binary: on its own,
every store change would diff as "the store changed". DepthDriver's
SQLite backend keeps an append-only change record of every save
instead, and the pinned DepthDriver renders it here:

```
python3 tools/depthdriver/dd.py data changelog --game .
```

- One file per month (`2026-12.md`); a finished year rolls up into
  `archive-<year>.md` via `dd data changelog --roll-up`. Rendering
  is deterministic — a regenerated file diffs only when the record
  really changed.
- The monthly and archive files are generated. Never edit them by
  hand; regenerate them. (This README is the only hand-written file
  here, and the renderer leaves it alone.)
- The discipline — regenerate and commit these files in the same
  change as any store change, and never review the binary directly —
  is settled in `design/content/content-pipeline.md`, "Settled: the
  store's readable history".

The record is currently empty: this wiring landed before the first
subject was authored, so when the first monthly file appears here
the history starts complete, with no gap at the beginning.

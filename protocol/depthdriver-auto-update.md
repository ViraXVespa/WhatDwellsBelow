# DepthDriver auto-update — the pin is abolished

Vira's ruling (2026-12-11, verbatim): "Both GameRight and
DepthDriver should be configured to update automatically whenever
WDB main is pulled. This pin bullshit is stupid as fuck. I hate it.
Get rid of it everywhere. Everything stays updated everywhere
automatically."

**Supersession (2026-12-15):** the ruling stands verbatim; the
mechanism this document describes — the `tools/depthdriver`
submodule tracking main, updated by the committed hooks — is
replaced by the house coupling pattern (`protocol/coupling.md`).
A gitlink is a pin in effect: the submodule's recorded snapshot
was the thing the ruling abolished, still standing in the tree.
DepthDriver now sits beside this repo as a live checkout that
the hooks advance, and GameRight is coupled the same way. What
follows is the arrangement's record as it stood from 2026-12-11
to the coupling; the coupling document is the live one.

## What stands now

- **There is no DepthDriver pin.** The `tools/depthdriver`
  submodule tracks DepthDriver's `main` branch: `.gitmodules`
  carries `branch = main` for it. The recorded gitlink is whatever
  main was when the tree was last committed; it is a snapshot, not
  a gate — nothing waits on it and no change needs a "pin move" to
  reach the game.
- **Pulls update the submodule automatically.** The committed
  hooks in `.githooks/` do it: `post-merge` (fires on `git pull`)
  and `post-checkout` (fires on branch checkouts) each run
  `git submodule update --remote --merge tools/depthdriver`. The
  hooks are guarded — a failed update (offline, submodule absent)
  prints a note and the pull or checkout still succeeds; a hook
  never fails the operation that triggered it.
- **GameRight rides the same rule.** Where the hub harness venv
  (`~/.venvs/gr-hub-status`) is present, the `post-merge` hook
  upgrades its GameRight packages unpinned on pull. No version of
  GameRight is pinned anywhere in this arrangement either.
- This doc **supersedes `pin-move-checklist.md`**. The checklist's
  premise — DepthDriver changes reaching the game only through a
  deliberate, reviewed pin move — is the thing the ruling removed.
  The old roadmap bookkeeping that keyed off pin moves is updated
  by the PRs that touch it, not by a move procedure.

## One-time setup, per clone

Git does not run committed hooks until the clone points at them.
Once, in each clone of this repo:

```
git config core.hooksPath .githooks
git config submodule.recurse true
```

After that, `git pull` on this repo keeps `tools/depthdriver` on
DepthDriver's current main with no further steps. A clone that
never runs the setup still works — it just keeps whatever
gitlink the tree records until someone updates the submodule by
hand (`git submodule update --remote tools/depthdriver`).

## Why

The pin made DepthDriver's progress wait for a ceremony in this
repo, and the ceremony kept being the bottleneck: fixes landed in
DepthDriver and sat there while the game built against an old
snapshot. Vira's ruling trades that control for currency —
everything stays updated everywhere automatically, and a
DepthDriver change that breaks the game surfaces here
immediately, where it can be fixed in the open (DepthDriver is
editable in place for real-use fixes; those fixes land in
DepthDriver through DepthDriver's own PR process — see root
`AGENTS.md`).

bump: patch
ship: no
kind: fixed

The checks runner's record now carries what it measured.
`tools/run_checks.py` records each suite's wall duration —
on the per-suite line, in the RESULT line's durations
field, and in the job summary's Duration column — so
per-suite CI time share reads from a run's own record
(issue #440). It also records each suite's skipped-test
count, read from the suite's unittest verdict: a suite
whose behaviour half stood down (the Godot suites where no
Godot binary resolves) shows its skips on the run's face
instead of reading as an unmarked full green (issue #441).
Skips do not change the exit code, and where a binary
resolves — as CI always provisions — the record is the
full green it was.

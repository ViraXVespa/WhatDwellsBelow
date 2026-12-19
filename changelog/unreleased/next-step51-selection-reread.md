bump: patch
ship: no
kind: changed

Plan step 51's outstanding half is re-read now plan step
50 has landed (issue #373): an addendum to
protocol/step51-verification.md records the selection and
failure-naming verdicts on current main. Selection by the
carried form holds for words-only and game-code change
sets; the Checks job's selection adapter cannot read the
instrument's verdict when a subset names two or more
suites — the instrument quotes the field, the adapter's
parse requires it unquoted — so that shape fails the job
at its selection step, named on the record for the desk to
route. Failure reports name the failing suite; no link in
the chain names its codemap row, as
protocol/test-selection.md's named gap already states.

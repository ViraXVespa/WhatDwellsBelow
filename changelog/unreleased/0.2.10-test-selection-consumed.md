bump: patch
ship: no
kind: changed

The affected-tests verdict is consumed: the Checks suite
job reads the change set's selection from GameRight's
carried instrument and runs what it names — the whole
suite on a full verdict, the selected suites on a subset —
while pushes to main run the whole suite unconditionally.
The tree's declaration stands in design/affected.yaml, the
runner takes the selection's modules as its named form,
and protocol/test-selection.md records the settlement,
the codemap-keyed leg's upstream gap included.

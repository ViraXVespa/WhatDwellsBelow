bump: patch
ship: no
kind: fixed

The test suite's engine fallback now resolves the 4.8 binary the
game ships on: every suite's `_godot_binary()` helper named the
legacy 4.7.2 binary as its fallback, so a run with `GODOT_BIN`
unset silently proved the game against the wrong engine. The
fallback literal in all 23 suite files now names
`Godot_v4.8-stable_linux.x86_64`, and the README's test
instructions name 4.8 to match. 4.7.2 remains selectable only by
explicitly setting `GODOT_BIN` — by selection, never by silent
default.

Riding the same landing, a fix found along the way: the Checks
job's selection adapter read the carried instrument's RESULT
line in its pre-#1554 spelling — the selected list on the
RESULT line, where the instrument's settled form carries the
count — so every subset selection read as no verdict and the
job failed at its selection step. The adapter now reads the
verdict in the instrument's current form (the count on the
RESULT line, the module list from the derivation lines, held
against the count), its suite re-pins the printed spellings,
and protocol/test-selection.md's mechanism sentence is cured
to match. The file-cap baseline re-rendered over the changed
byte counts, as the commit-time render composes it.

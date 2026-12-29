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

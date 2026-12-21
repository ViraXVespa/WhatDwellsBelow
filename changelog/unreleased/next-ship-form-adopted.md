bump: patch
ship: no
kind: changed

The ship pipeline now runs on GameRight's carried ship form.
The upstream cure for the two defects that blocked the
adoption (GameRight #1321, #1322) landed, and the re-proof
ran on this tree (issue #438): `gameright ship check` with the
tree's engine named passes on the cured 4.8 parse, both
presets export through `gameright ship export`, and the
exported Linux build's boot line is identical to the source
control line. `tools/build.py` is retired, and
export-smoke.yml is re-pointed at the ship form.

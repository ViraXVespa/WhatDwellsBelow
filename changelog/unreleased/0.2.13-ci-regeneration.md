bump: patch
ship: no
kind: changed

Regenerates the generated CI workflow (.github/workflows/gameright.yml)
from GameRight's current generator: every job's coupling step now
couples the partner tree by path — the coupled checkout's package
paths stand on PYTHONPATH and no install stands between the tree and
the checks — and the version report names the coupled tree's version
and head (GameRight #2924). The tree's declared deviations stand as
recorded in design/ci-deviations.toml: the generated file-cap and
script-cap jobs remain removed (GameRight #1289).

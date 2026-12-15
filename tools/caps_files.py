"""The caps ratchet's two declaration files, read.

design/caps-baseline.txt — the recorded over-floor sizes the
sweep works down (the ratchet's doctrine lives in
tools/caps_ratchet.py's docstring; the protocol is
protocol/caps-ratchet.md).

design/caps-allowances.txt — the paths allowed over the floor
by name, standing outside the size judgement entirely: not
baselined, never written into the baseline by a re-mint. The
allowance is for files whose size this tree does not own —
tools/coupling.py, the coupling pattern's one moving part,
carried byte-identically by every coupled repo. (The
allowance lives in its own file, not in design/routes.yaml:
the instruments' routes reader rejects keys it does not know,
so a size_allow key there would break file-cap itself.)

Both files share one convention: blank lines and #-comments
are ignored.
"""

from __future__ import annotations


def read_baseline(path):
    """path -> recorded size, from a baseline file. Raises ValueError
    with a plain-words message on a malformed line."""
    baseline = {}
    for lineno, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) != 2 or not parts[0].isdigit():
            raise ValueError(
                f"{path}:{lineno}: expected '<bytes>\\t<path>', got {raw!r}"
            )
        baseline[parts[1]] = int(parts[0])
    return baseline


def read_size_allow(root):
    """The paths design/caps-allowances.txt allows over the floor
    by name — one path per line. A missing file allows nothing."""
    path = root / "design" / "caps-allowances.txt"
    allowed = set()
    if not path.is_file():
        return allowed
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            allowed.add(line)
    return allowed

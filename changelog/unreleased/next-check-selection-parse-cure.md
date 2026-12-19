bump: patch
ship: no
kind: fixed

The Checks job's selection adapter (tools/check_selection.py)
read the carried instrument's RESULT line in only one of its
spellings. The instrument's formatter quotes a field whose
text holds whitespace, and a selected list of two or more
suites spells with ", " — so that shape printed its selected
field quoted and the adapter read it as no verdict, which by
the adapter's own doctrine fails the job at its selection
step. The step-51 re-read measured the break live on the
canonical subset (one changed suite beside the always-run
suite; PR #424's addendum) before any board run hit it. The
adapter now walks the RESULT line in its own grammar —
each value taken whole, quoted to its closing quote or bare
to the next space — so subsets of any size read as the
instrument prints them, and the adapter's suite pins the
printed spellings beside the recorded ones.

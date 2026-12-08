#!/usr/bin/env python3
"""Deliver the DepthDriver Godot testbed into this project.

Roadmap item 4.1 (protocol/dd-integration-roadmap.md), under the
settled testbed section of design/content/content-pipeline.md: the
portable Godot testbed is a DepthDriver deliverable, and this game
is its first consumer. It is not loaded from inside the submodule
(the engine does not scan that tree); a project setup step copies
it out of the submodule into the game tree, and the copy in the
game tree is the one that runs — the game tree owns the copy.

    python3 tools/setup_testbed.py [--root DIR] [--force]

With no --root, the repo tree this script lives in receives the
testbed. The delivery itself is DepthDriver's own command, run
from the PINNED submodule (tools/depthdriver), never from another
DepthDriver install:

    dd godot testbed --into <project>

so the delivered copy always matches the pin this repo carries.
The step copies (it does not link): a committed copy is what a
fresh clone and CI check out, on every machine, while links do
not survive cross-platform clones. Re-running the step is the
only refresh — it is idempotent, and it refuses a hand-edited
copy rather than overwriting it. --force passes through to the
delivery for the deliberate case where replacing an edited copy
is really what is wanted. Changes to the testbed itself are
DepthDriver-side, through DepthDriver's process; this step never
edits the copy it places.

Run it at project setup and again on every pin move: a pin move
that does not re-run it leaves the tree carrying the old pin's
testbed. The delivery's own report is printed as it runs; the
exit code is the delivery's — 0 when the copy is in place and
current, 1 on a refusal or a missing submodule.
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main(argv):
    root = ROOT
    force = False
    args = list(argv)
    while args:
        arg = args.pop(0)
        if arg == "--root" and args:
            root = Path(args.pop(0)).resolve()
        elif arg == "--force":
            force = True
        else:
            print(f"setup_testbed: unknown argument {arg!r}")
            print("usage: python3 tools/setup_testbed.py [--root DIR] [--force]")
            return 1

    dd = root / "tools" / "depthdriver" / "dd.py"
    if not dd.is_file():
        print("setup_testbed: the DepthDriver submodule is not checked out "
              f"({dd} does not exist).")
        print("Run `git submodule update --init` first, then re-run this step.")
        return 1

    cmd = [sys.executable, str(dd), "godot", "testbed", "--into", str(root)]
    if force:
        cmd.append("--force")
    print(f"setup_testbed: delivering the testbed from the pinned DepthDriver "
          f"into {root}", flush=True)
    result = subprocess.run(cmd, cwd=root)
    if result.returncode != 0:
        print("setup_testbed: the delivery did not complete; the game tree "
              "was left as the delivery reports above.")
    return result.returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

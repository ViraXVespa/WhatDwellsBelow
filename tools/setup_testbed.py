#!/usr/bin/env python3
"""Deliver the DepthDriver Godot testbed into this project.

Roadmap item 4.1 (protocol/dd-integration-roadmap.md), under the
settled testbed section of design/content/content-pipeline.md: the
portable Godot testbed is a DepthDriver deliverable, and this game
is its first consumer. It is not loaded from inside the coupled
tree (the engine does not scan that tree); a project setup step
copies it out of the coupled DepthDriver checkout into the game
tree, and the copy in the
game tree is the one that runs — the game tree owns the copy.

    python3 tools/setup_testbed.py [--root DIR] [--force]

With no --root, the repo tree this script lives in receives the
testbed. The delivery itself is DepthDriver's own command, run
from the coupled DepthDriver checkout (protocol/coupling.md),
never from an installed copy:

    dd godot testbed --into <project>

so the delivered copy always matches the coupled tree this repo
judges with. The step copies (it does not link): a committed copy
is what a fresh clone and CI check out, on every machine, while
links do not survive cross-platform clones. Re-running the step
is the only refresh — it is idempotent, and it refuses a
hand-edited copy rather than overwriting it. --force passes
through to the delivery for the deliberate case where replacing
an edited copy is really what is wanted. Changes to the testbed
itself are DepthDriver-side, through DepthDriver's process; this
step never edits the copy it places.

Run it at project setup and again whenever the coupled tree has
advanced past the delivered copy: a tree that advanced without a
re-run leaves the game carrying the older testbed. The
delivery's own report is printed as it runs; the exit code is
the delivery's — 0 when the copy is in place and current, 1 on a
refusal or an uncoupled clone.

The dd executable resolves in the coupling's finder order: an
explicit $DEPTHDRIVER_BIN first, then the prescribed venv's dd
(~/.venvs/depthdriver, the editable view on the coupled tree),
then the coupled tree's own dd.py — its path read the way
tools/coupling.py reads it (this clone's git config, else the
sibling directory coupling.toml declares).
"""

import os
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _coupled_tree(root):
    """The coupled DepthDriver checkout, resolved as
    tools/coupling.py resolves it."""
    try:
        run = subprocess.run(
            ["git", "-C", str(root), "config", "coupling.depthdriver.path"],
            capture_output=True, text=True, timeout=30)
        if run.returncode == 0 and run.stdout.strip():
            return Path(run.stdout.strip()).expanduser()
    except (OSError, subprocess.SubprocessError):
        pass
    dirname = "DepthDriver"
    try:
        with (root / "coupling.toml").open("rb") as fh:
            for partner in tomllib.load(fh).get("partner", []):
                if partner.get("name") == "depthdriver":
                    dirname = partner.get("dir", dirname)
    except (OSError, ValueError):
        pass
    return root.parent / dirname


def _dd_command(root):
    """The dd invocation prefix, in the finder order above; None
    when this clone is not coupled."""
    override = os.environ.get("DEPTHDRIVER_BIN")
    if override and Path(override).exists():
        return [sys.executable, override] if override.endswith(".py") \
            else [override]
    venv = Path("~/.venvs/depthdriver").expanduser()
    dd = venv / ("Scripts" if os.name == "nt" else "bin") / \
        ("dd.exe" if os.name == "nt" else "dd")
    if dd.is_file():
        return [str(dd)]
    tree_dd = _coupled_tree(root) / "dd.py"
    if tree_dd.is_file():
        return [sys.executable, str(tree_dd)]
    return None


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

    prefix = _dd_command(root)
    if prefix is None:
        print("setup_testbed: no coupled DepthDriver found (no "
              "$DEPTHDRIVER_BIN, no prescribed venv, no sibling checkout).")
        print("Run `python3 tools/coupling.py setup` first, then re-run "
              "this step.")
        return 1

    cmd = prefix + ["godot", "testbed", "--into", str(root)]
    if force:
        cmd.append("--force")
    print(f"setup_testbed: delivering the testbed from the coupled "
          f"DepthDriver into {root}", flush=True)
    result = subprocess.run(cmd, cwd=root)
    if result.returncode != 0:
        print("setup_testbed: the delivery did not complete; the game tree "
              "was left as the delivery reports above.")
    return result.returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

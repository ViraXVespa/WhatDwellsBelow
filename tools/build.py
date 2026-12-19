#!/usr/bin/env python3
"""Build What Dwells Below into a shippable folder (and zip).

Roadmap items 11.1/11.2 (protocol/dd-integration-roadmap.md); the
pipeline is documented in protocol/itch-ship-pipeline.md.

    python3 tools/build.py [--preset NAME] [--version M.m.p] [--zip]

What it does, in order:

1. Preflight, in plain words: the export presets file exists and
   names the preset; the Godot binary answers; on Linux, the export
   templates for the binary's version are installed (the templates
   are a separate download from the editor — the pipeline doc says
   where they live and how they were installed).
2. Imports the project headlessly, so a fresh checkout builds.
3. Exports the preset into build/ (gitignored), in a folder named
   for the version and platform:
   build/WhatDwellsBelow-<version>-<platform>/.
4. Checks the artifacts the preset promises (the executable and,
   with embed_pck off, its .pck beside it) and reports their sizes.
5. With --zip, packs the platform folder as
   build/WhatDwellsBelow-<version>-<platform>.zip — the unit an
   itch.io upload takes.

The build contains exactly the tree's content (item 11.1's rule):
the tool adds nothing, patches nothing, and stages nothing into the
project. What the tree holds — the ingested DepthDriver export
included — is what the export packs.

The version defaults to the changelog scheme, which GameRight's
carried changelog capability keeps (protocol/changelog-mechanics.md):
version.json once a release has stamped it; before the first
release, the carried check's suggested next version (its `next`
advice — the releaser names the version at assembly, so the
suggestion only advises). --version overrides for a one-off
proof build without touching either.

The Godot binary is --godot, else $GODOT_BIN, else `godot` on PATH.

Stdlib only. Exit codes: 0 = built, 1 = build failure, 2 = usage
error.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRESETS_FILE = ROOT / "export_presets.cfg"
BUILD_DIR = ROOT / "build"
VERSION_FILE = ROOT / "version.json"

DEFAULT_PRESET = "Windows Desktop"


class BuildError(Exception):
    """A plain-words failure the user can act on."""


def godot_binary(explicit):
    if explicit:
        return explicit
    env = os.environ.get("GODOT_BIN")
    if env:
        return env
    found = shutil.which("godot")
    if found:
        return found
    raise BuildError(
        "no Godot binary found: pass --godot or set GODOT_BIN "
        "(the pipeline doc, protocol/itch-ship-pipeline.md, says "
        "where the pinned 4.8 binary lives)"
    )


def godot_version(godot):
    out = subprocess.run(
        [godot, "--version"], capture_output=True, text=True
    )
    if out.returncode != 0:
        raise BuildError(f"the Godot binary at {godot} did not answer --version")
    # "4.8.stable.official.6b1d9928d" -> the templates folder is
    # named "4.8.stable": the version and the channel, everything
    # before "official". (Taking a fixed count of fields worked
    # for 4.7.2 by luck — its patch number filled the count —
    # and named a folder that does not exist for 4.8.)
    fields = out.stdout.strip().split(".")
    if "official" not in fields or fields.index("official") < 2:
        raise BuildError(f"unreadable Godot version string: {out.stdout.strip()!r}")
    return ".".join(fields[: fields.index("official")])


def check_templates(godot):
    """On Linux the templates live in the per-user Godot data dir.

    A missing templates folder is the pipeline's most likely first
    failure, so it gets a plain-words refusal here instead of the
    export's own error text.
    """
    if sys.platform != "linux":
        return
    version = godot_version(godot)
    data_home = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share"))
    templates = data_home / "godot" / "export_templates" / version
    marker = templates / "version.txt"
    if not marker.is_file():
        raise BuildError(
            f"export templates for Godot {version} are not installed "
            f"(looked in {templates}): they are a separate download "
            "from the editor — protocol/itch-ship-pipeline.md "
            "records how they were installed on this machine"
        )


def preset_platform(preset_name):
    text = PRESETS_FILE.read_text(encoding="utf-8")
    current = None
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("name="):
            current = line.split("=", 1)[1].strip().strip('"')
        elif line.startswith("platform=") and current == preset_name:
            return line.split("=", 1)[1].strip().strip('"')
    raise BuildError(
        f"export_presets.cfg does not name a preset {preset_name!r}: "
        "pass --preset with one of the names it declares"
    )


def platform_slug(platform):
    if "Windows" in platform:
        return "windows"
    if "Linux" in platform:
        return "linux"
    return platform.lower().replace(" ", "-").replace("/", "-")


def build_version(explicit):
    if explicit:
        return explicit
    data = json.loads(VERSION_FILE.read_text(encoding="utf-8"))
    stamped = data.get("version", "0.0.0")
    if stamped != "0.0.0":
        return stamped
    gameright = shutil.which("gameright")
    if gameright is None:
        raise BuildError(
            "version.json is unstamped and the carried changelog "
            "capability (gameright doc changelog next) is not on "
            "PATH to suggest the next version: install GameRight "
            "or pass --version"
        )
    out = subprocess.run(
        [gameright, "doc", "changelog", "next", "--root", str(ROOT)],
        capture_output=True,
        text=True,
        cwd=ROOT,
    )
    # `next` is advice, not a verdict to gate on: its RESULT line
    # carries the suggested version even when the run reports
    # standing problems, so the version is read from that line
    # rather than from the exit code.
    for line in out.stdout.splitlines():
        if line.startswith("RESULT"):
            for token in line.split():
                if token.startswith("version="):
                    return token.split("=", 1)[1]
    raise BuildError(
        "could not read a suggested next version from the carried "
        f"changelog check: {out.stderr.strip() or out.stdout.strip()}"
    )


def run(step, cmd):
    print(f"[{step}] {' '.join(str(c) for c in cmd)}")
    out = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if out.returncode != 0:
        tail = "\n".join((out.stdout + out.stderr).splitlines()[-15:])
        raise BuildError(f"{step} failed (exit {out.returncode}):\n{tail}")
    return out


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Build What Dwells Below into a shippable folder (and zip)."
    )
    parser.add_argument("--preset", default=DEFAULT_PRESET,
                        help=f"export preset name (default: {DEFAULT_PRESET!r})")
    parser.add_argument("--version", default=None,
                        help="version for the output names (default: the "
                             "changelog scheme — version.json, else the "
                             "carried check's suggested next version)")
    parser.add_argument("--godot", default=None,
                        help="Godot binary (default: $GODOT_BIN, else godot on PATH)")
    parser.add_argument("--zip", action="store_true",
                        help="also pack the platform folder as a zip for upload")
    args = parser.parse_args(argv)

    try:
        if not PRESETS_FILE.is_file():
            raise BuildError("export_presets.cfg is missing from the repo root")
        godot = godot_binary(args.godot)
        check_templates(godot)
        platform = preset_platform(args.preset)
        slug = platform_slug(platform)
        version = build_version(args.version)

        folder = BUILD_DIR / f"WhatDwellsBelow-{version}-{slug}"
        folder.mkdir(parents=True, exist_ok=True)
        if slug == "windows":
            exe = folder / "What Dwells Below.exe"
        elif slug == "linux":
            exe = folder / "what-dwells-below.x86_64"
        else:
            exe = folder / f"what-dwells-below-{slug}"

        run("import", [godot, "--headless", "--import"])
        run("export", [godot, "--headless", "--export-release", args.preset, str(exe)])

        if not exe.is_file():
            raise BuildError(f"export reported success but {exe} is not there")
        artifacts = [exe]
        pck = exe.with_suffix(".pck")
        if pck.is_file():
            artifacts.append(pck)
        print(f"built {args.preset} {version} in {folder.relative_to(ROOT)}/")
        for artifact in artifacts:
            print(f"  {artifact.name}: {artifact.stat().st_size:,} bytes")

        if args.zip:
            zip_path = BUILD_DIR / f"WhatDwellsBelow-{version}-{slug}.zip"
            with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
                for artifact in sorted(folder.rglob("*")):
                    if artifact.is_file():
                        zf.write(artifact, artifact.relative_to(folder))
            print(f"  {zip_path.name}: {zip_path.stat().st_size:,} bytes (upload unit)")
    except BuildError as err:
        print(f"build: {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

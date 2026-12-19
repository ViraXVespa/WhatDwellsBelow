# The itch.io ship pipeline

Status: built and proven on the current tree 2026-12-08 (roadmap
item 11.2). The pipeline — presets, build tool, this doc — is in
place; completing/verifying the itch page setup and uploading are
release-time steps, listed at the end so release day is
mechanical. (Vira, 2026-12-08: the page's visibility is
**public**, and part of its setup already exists — see step 3.)

The ship target is a **Windows build on itch.io**. Xbox is the
primary development focus, but an Xbox package is a separate store
pipeline and is not part of this one. There is no web build, ever
(`design/architecture.md` section 6).

## The carried ship form — adoption attempted (2026-12-19)

The census adoption sequence's ship item (carried by step 58 of
the course-correction plan) names GameRight's carried ship form —
`gameright ship check` / `gameright ship export` — as this
pipeline's replacement, and `tools/build.py` retires when that
form is adopted and proved. The adoption's first act stands: the
ship target is declared in `design/routes.yaml` (`ship: target:
itch, preset: "Windows Desktop", channel: windows`), and the
file's header now states both its layers (caps and ship) openly.

The proof stops on the carried form's own machinery — two
defects in GameRight, found by running its check against this
tree (GameRight 0.3.8):

- **Its Godot version parse refuses this tree's engine.**
  `gameright ship check` with the tree's engine named
  (`GODOT_BIN` at the pinned Godot 4.8 binary) reads: *"unreadable
  Godot version string: '4.8.stable.official.6b1d9928d'"*. The
  ship group's templates-version parse requires the first three
  dot-fields of the binary's `--version` to be digits — the
  4.7.2 three-part shape. Godot 4.8's version is two-part
  (`4.8.stable.…`), so the parse refuses it, and the same parse
  gates `ship export`'s preflight: the carried form cannot
  export this tree on the engine the tree declares
  (`project.godot`'s `config/features` names 4.8).
- **Its pinned-install resolution picks the older engine.** Run
  bare, the same check PASSes — against
  `Godot_v4.7.2-stable_linux.x86_64`, with 4.7.2's templates: the
  deps finder's home glob (`Godot_v*-stable_linux.x86_64`)
  resolves sorted-first, and this machine carries both pinned
  engines (4.7.2 stands for the frozen demo). That PASS proves a
  build this tree does not ship; the 4.8 project exported by the
  4.7.2 binary is not this pipeline's build, so no export was run
  on it as evidence.

So the leg stops where the census discipline says it stops:
nothing retires over an unproved replacement. `tools/build.py`
stands as the build tool, `export-smoke.yml` stands on it
unchanged, and this doc's account of the pipeline below remains
the standing form. The declaration in `design/routes.yaml` needs
no further change when the carried form is cured — the tree is
ready for the re-proof, which is a `gameright ship check` run
with the tree's engine named, followed by the export proof this
doc's "Proving a build" section shapes (both presets, the
exported Linux boot against the source control line).

**The engine-target ruling (the Author, 2026-12-19): "Our tools
should target 4.8 with existing 4.7.2 stuff as a legacy support
option."** Recorded on GameRight #1321/#1322 as the cure's
specification, and it governs the re-proof's expectation: the
named-engine check targets 4.8 by rule, and 4.7.2 stands as an
explicitly selected legacy option — never a silent default or a
sort-order accident. (This tree's own engine is 4.8; the frozen
demo's 4.7.2 is that tree's business, not this one's.)

## Pieces

| Piece | Where |
|---|---|
| Export presets | `export_presets.cfg` (repo root): "Windows Desktop" (ship) and "Linux (proof)" (pipeline proof only, never shipped) |
| Build tool | `tools/build.py` |
| Export templates | per-machine install, NOT in the repo — see below |
| Game icon | `icon.ico` (repo root), derived from `assets/branding/logo_grok.png` — see below |
| Build output | `build/` (gitignored; only its `.gdignore` is committed) |

## Export templates

The Godot editor binary does not carry the export templates; they
are a separate download of the same release, and an export without
them fails. On this VM they were installed 2026-12-08:

- Source: the official Godot 4.8-stable release,
  `Godot_v4.8-stable_export_templates.tpz`, verified against the
  release's `SHA512-SUMS.txt` before use (the first download failed
  its checksum and was discarded; the verified file's SHA-512 is
  recorded in the PR that landed this pipeline).
- Installed to the per-user templates folder the editor reads:
  `~/.local/share/godot/export_templates/4.8.stable/`
  (the `.tpz` is a zip; its `templates/` folder's contents go there,
  including `version.txt`).
- The install lives under the home directory on purpose: it
  survives this VM's replacements, like the editor binary itself
  (`~/.local/share/godot/Godot_v4.8-stable_linux.x86_64`).

On any new build machine, repeat: download the templates `.tpz`
for the pinned Godot version, verify its SHA-512, unpack into the
same per-user folder. `tools/build.py` refuses in plain words when
the templates for the binary's version are not installed.

## The presets

`export_presets.cfg` carries two presets:

- **Windows Desktop** — the ship preset. x86_64, separate `.pck`
  (no embedding), no console wrapper, no code signing. Its
  `application/icon` is `res://icon.ico`.
- **Linux (proof)** — exists so a build can be *executed* where it
  was built (this VM, CI) and boot-smoked as pipeline proof. It is
  never uploaded anywhere.

Both presets carry `include_filter="*.json"`, which is
load-bearing: the game reads its data files (`data/sets`,
`data/strings`, `data/subjects`, the DepthDriver export) as plain
JSON through FileAccess at runtime, and Godot packs only imported
resources plus files the include filter names. Without it an
exported build boots with no data in it.

One project setting is part of the pipeline too:
`project.godot` sets
`editor/export/convert_text_resources_to_binary=false`, because
binary scene conversion loses the menu screens' composed chrome
nodes — see "First proof run" below and the comment in
`project.godot`.

`icon.ico` was generated 2026-12-08 from
`assets/branding/logo_grok.png` (512×512, the square branding asset
tied to the game's locked Grok flavour; the project declares no
icon of its own) at the standard Windows sizes 16–256. If the logo
changes, regenerate the `.ico` from it and commit the new file —
the preset points at `res://icon.ico` either way.

## Building

```
python3 tools/build.py                 # Windows build
python3 tools/build.py --zip           # …plus the upload zip
python3 tools/build.py --preset "Linux (proof)" --zip
```

The tool imports the project headlessly, exports the preset, and
checks the artifacts it promised. Output lands in `build/`:

- `build/WhatDwellsBelow-<version>-windows/What Dwells Below.exe`
  plus its `.pck` beside it;
- with `--zip`, `build/WhatDwellsBelow-<version>-windows.zip` —
  the folder's contents zipped, which is the unit an itch upload
  takes.

The version in the names comes from the changelog scheme —
GameRight's carried changelog capability
(`gameright doc changelog`; `protocol/changelog-mechanics.md`):
`version.json` once a release has stamped it, and before the
first release the carried check's suggested next version
(today: 0.1.0). `--version` overrides for a one-off proof build.

A build contains exactly the tree's content (roadmap item 11.1's
rule): the tool adds nothing and stages nothing into the project.
What the tree holds — the ingested DepthDriver export included —
is what the export packs.

## Proving a build

A Windows `.exe` cannot run on this Linux VM, so the proof has two
halves:

1. The Windows export completes and its artifacts are real
   (`.exe` + `.pck`, sane sizes) — checked by `tools/build.py`
   itself on every run.
2. The same tree exported with the Linux (proof) preset *runs*:
   boot it headlessly through the game's own boot-smoke seam and
   require the OK line with zero data problems —

   ```
   python3 tools/build.py --preset "Linux (proof)"
   build/WhatDwellsBelow-<version>-linux/what-dwells-below.x86_64 \
       --headless -- --wdb-boot-smoke
   # expect: WDB BOOT OK ... data_problems=0
   ```

   This is the half that proves the packed data actually arrived:
   the smoke counts the strings, subjects, sets and export it
   loaded, and any data the include filter missed shows up as a
   problem count above zero.

The source-tree boot smoke (CI's `boot-smoke` workflow) remains
the behavioural control for both.

**First proof run (2026-12-08, this pipeline's landing).** The
Windows export completed (`What Dwells Below.exe` 109,148,160
bytes + `.pck` 5,471,344 bytes; zip 42,804,153 bytes). The Linux
proof build then earned its keep: its first boot-smoke run
crashed — every menu screen reported its composed chrome nodes
missing, and the run segfaulted before the OK line. The source
control passed clean, which isolated it to the export: Godot
4.7.2's text-to-binary scene conversion drops nodes a scene
declares under an instanced scene's interior (the screens' `Body`
subtrees under the panel frame's `Content`), so the shipped
menus would have come up hollow. `project.godot` now sets
`editor/export/convert_text_resources_to_binary=false` (its
comment carries the details); with it, the exported Linux build
boots to `WDB BOOT OK ... data_problems=0` with counts identical
to the source control (strings=262, subjects=9, sets=10,
exports=2 — re-proven after merging the then-current main, whose
string ingest had moved the count). What was NOT proven here:
the Windows `.exe` running — that needs a Windows machine
(Vira's laptop), and the icon's visual embedding rides along
with that check at release time.

## Release time: the itch steps (not done by this pipeline)

The changelog scheme decides *when*: a release whose entries
include a `ship: yes` rebuilds and uploads (see
`protocol/changelog-mechanics.md`). When a release is assembled
and tagged:

1. Build the upload unit from the tagged tree:
   `python3 tools/build.py --zip`.
2. Sign in to itch.io in the browser. The account login is in the
   Secure Vault (verified 2026-12-07); there is no API key or
   butler install in this pipeline — the browser upload is the
   route, deliberately, so no new tooling holds the account.
3. First release only: complete and verify the game page setup.
   Vira has part of it set up already (2026-12-08: "Public. I
   have part of it set up already.") — release day **checks what
   exists rather than assuming a blank slate**: sign in, open the
   project from the dashboard, and verify or fill in each item
   below, creating the page (dashboard → "Create new project")
   only for what genuinely isn't there:
   - Title: **What Dwells Below**; URL slug: the account's choice
     at creation, recorded here once it exists.
   - Kind of project: **Downloadable**; classification: **Games**.
   - Pricing: the free / pay-what-you-want default unless Vira
     directs otherwise at release time.
   - Page art comes from the carried branding files
     (`assets/branding/load_background.jpg` as the cover/banner
     source, the logos) plus fresh captures from the shipped
     build — never from the frozen demo's page.
   - Description copy comes from the repo README's front door.
   - **Visibility: PUBLIC** (Vira, 2026-12-08) — set it (or
     confirm it stands) as part of this step.
4. Upload `build/WhatDwellsBelow-<version>-windows.zip` to the
   project (Uploads → Upload new file), tick the **Windows**
   platform box on the file, and save.
5. Verify from the page (signed out, or a private window): the
   file downloads, unzips, and the `.exe` starts on a Windows
   machine. A download that has not been run is not a verified
   ship.
6. Record the release in the roadmap (item 11.2's Feedback) and
   in the release's changelog file: version, date, page URL.

Step 5 needs a Windows machine — on this VM it cannot be done;
Vira's laptop is the verification machine when the time comes.

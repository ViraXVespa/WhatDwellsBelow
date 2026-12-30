# The itch.io ship pipeline

Status: built and proven on the current tree 2026-12-08 (roadmap
item 11.2); since 2026-12-21 the pipeline runs on GameRight's
carried ship form, re-proven on this tree's engine that day (see
"The carried ship form" below). The pipeline — presets, ship
form, this doc — is in place; completing/verifying the itch page
setup and uploading are release-time steps, listed at the end so
release day is mechanical. (Vira, 2026-12-08: the page's
visibility is **public**, and part of its setup already exists —
see step 3.)

The ship target is a **Windows build on itch.io**, and since
2026-12-30 a **macOS build ships beside it** on the same page
(issue #460 — the Author's ruling: "Sure. We have the capacity
now."). Xbox is the primary development focus, but an Xbox
package is a separate store pipeline and is not part of this
one. There is no web build, ever (`design/architecture.md`
section 6).

## The carried ship form — adopted (2026-12-21)

The census adoption sequence's ship item (carried by step 58 of
the course-correction plan) names GameRight's carried ship form —
`gameright ship check` / `gameright ship export` — as this
pipeline's replacement, and `tools/build.py` was to retire when
that form was adopted and proved. The adoption's first act stood in
2026-12-19: the ship target is declared in `design/routes.yaml`
(`ship: target: itch, preset: "Windows Desktop", channel:
windows`), and the file's header states both its layers (caps
and ship) openly.

The proof then stopped on two defects in the carried form's own
machinery, found by running its check against this tree
(GameRight 0.3.8): its Godot version parse refused this tree's
two-part 4.8 version string, and its deps finder's
pinned-install resolution picked the older of this machine's two
pinned engines (4.7.2, the frozen demo's), so a bare check
PASSed against an engine this tree does not ship. Both defects
were filed upstream (GameRight #1321, #1322) under the
engine-target ruling below, and the leg stopped where the census
discipline says it stops: nothing retires over an unproved
replacement.

**The engine-target ruling (the Author, 2026-12-19): "Our tools
should target 4.8 with existing 4.7.2 stuff as a legacy support
option."** Recorded on GameRight #1321/#1322 as the cure's
specification: the named-engine check targets 4.8 by rule, and
4.7.2 stands as an explicitly selected legacy option — never a
silent default or a sort-order accident. (This tree's own engine
is 4.8; the frozen demo's 4.7.2 is that tree's business, not this
one's.)

The cure landed upstream 2026-12-21 (GameRight PR #1667, closing
#1321 and #1322): the ship check reads Godot 4.8's two-part
version string, and every ship path compares the resolved engine
against the tree's declared engine before it passes or exports —
proved upstream by the disagreement exercise on this house's
real binaries (the 4.7.2 binary against a 4.8 declaration refused
on all consuming paths, the mirror refused likewise). The
re-proof on this tree ran the same day (the step-79 batch, issue
#438) and is recorded under "Proving a build" below: `gameright
ship check` with the tree's engine named PASSes on the cured
parse, both presets exported through `gameright ship export`,
and the exported Linux build's boot line is identical to the
source control line. The retirement condition this doc carried —
nothing retires over an unproved replacement — is satisfied by
that proof: `tools/build.py` is retired, `export-smoke.yml`
stands re-pointed at the ship form, and this doc's account of
the pipeline below is the standing form in the carried form's
terms.

## Pieces

| Piece | Where |
|---|---|
| Export presets | `export_presets.cfg` (repo root): "Windows Desktop" (the declared ship preset), "macOS" (ship, exported by name) and "Linux (proof)" (pipeline proof only, never shipped) |
| Build tool | GameRight's carried ship form: `gameright ship check` / `gameright ship export` (the local `tools/build.py` retired 2026-12-21, on the re-proof recorded below) |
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
same per-user folder. `gameright ship check` refuses in plain
words when the templates for the binary's version are not
installed — run it before an export on any new machine.

## The presets

`export_presets.cfg` carries three presets:

- **Windows Desktop** — the declared ship preset. x86_64,
  separate `.pck` (no embedding), no console wrapper, no code
  signing. Its `application/icon` is `res://icon.ico`.
- **macOS** — a ship preset beside the declared one (issue
  #460). A universal binary (arm64 and x86_64 in one bundle),
  the `.pck` inside the bundle's Resources, ad-hoc signed by
  the exporter's built-in signing — no developer identity
  stands in this pipeline, and ad-hoc is the form that runs on
  Apple Silicon without one. Its icon is generated by the
  exporter from `assets/branding/logo_grok.png`, the asset
  `icon.ico` was generated from; its bundle identifier is
  `io.itch.viraxvespa.whatdwellsbelow`. It is exported by name
  and uploaded beside the Windows build (see the release
  steps).
- **Linux (proof)** — exists so a build can be *executed* where it
  was built (this VM, CI) and boot-smoked as pipeline proof. It is
  never uploaded anywhere.

All three presets carry `include_filter="*.json"`, which is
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
gameright ship export                            # the declared ship preset (Windows Desktop)
gameright ship export --zip                      # …plus the upload zip
gameright ship export --preset "macOS"           # the macOS ship build, exported by name
gameright ship export --preset "Linux (proof)" --zip
```

The ship form checks the tree's declared engine against the
resolved binary, imports the project headlessly, exports the
preset, verifies the artifacts it promised, and stamps the
export folder with the version. Output lands in `build/`:

- `build/WhatDwellsBelow-windows/What Dwells Below.exe` plus its
  `.pck` beside it (the Linux preset's folder is
  `build/WhatDwellsBelow-linux/`; the macOS preset's folder is
  `build/WhatDwellsBelow-macos/`, holding `What Dwells Below.app`);
- with `--zip`, `build/WhatDwellsBelow-<version>-windows.zip` —
  the export folder's contents zipped, which is the unit an itch
  upload takes. The zip takes the declared channel's name
  whichever preset built it, so the macOS upload unit is the
  exported `.app` zipped from its own folder at release time
  (see the release steps), not a `--zip` product.

The version comes from the changelog scheme — GameRight's
carried changelog capability (`gameright doc changelog`;
`protocol/changelog-mechanics.md`): the derived next version
(today: 0.1.2), stamped into the export folder as `version.json`
by the export itself.

A build contains exactly the tree's content (roadmap item 11.1's
rule): the tool adds nothing and stages nothing into the project.
What the tree holds — the ingested DepthDriver export included —
is what the export packs.

## Proving a build

A Windows `.exe` cannot run on this Linux VM, so the proof has two
halves:

1. The Windows export completes and its artifacts are real
   (`.exe` + `.pck`, sane sizes) — checked by `gameright ship
   export` itself on every run.
2. The same tree exported with the Linux (proof) preset *runs*:
   boot it headlessly through the game's own boot-smoke seam and
   require the OK line with zero data problems —

   ```
   gameright ship export --preset "Linux (proof)"
   build/WhatDwellsBelow-linux/what-dwells-below.x86_64 \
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

**Re-proof run (2026-12-21, the carried ship form; the step-79
batch, issue #438).** With the upstream cure landed (GameRight
PR #1667), `gameright ship check` with the tree's engine named
(`GODOT_BIN` at the pinned Godot 4.8 binary) reads: *"engine:
resolved 4.8 matches the tree's declared 4.8"* — RESULT PASS.
Both presets then exported through `gameright ship export`
(version 0.1.2, the carried derivation): `What Dwells Below.exe`
104,424,448 bytes + `.pck` 82,827,084 bytes for Windows; the
Linux proof build's boot line is byte-identical to the source
control line — `WDB BOOT OK spaces=splash,main_menu,
character_creator,hub,dungeon,dungeon,hub,main_menu strings=393
subjects=9 sets=10 exports=2 data_problems=0` — the counts moved
since 2026-12-08 (strings 262 → 393) with the tree's ingests,
and the exported build carries all of them. On this proof
`tools/build.py` retired and `export-smoke.yml` re-pointed at
the ship form, in the same change. What remains NOT proven is
unchanged from 2026-12-08: the Windows `.exe` running — that
needs a Windows machine (Vira's laptop), and the icon's visual
embedding rides along with that check at release time.

**macOS proof (2026-12-30, issue #460).** The macOS preset's
export ran on this VM through the carried form:
`gameright ship export --preset "macOS"` — RESULT PASS.
`What Dwells Below.app` stands at 232,358,681 bytes: a Mach-O
universal binary (arm64 + x86_64) in `Contents/MacOS`, the
`.pck` in `Contents/Resources` beside the generated
`icon.icns`, the bundle identifier
`io.itch.viraxvespa.whatdwellsbelow` in its Info.plist, the
ad-hoc signature in place. That is the first proof half — the
export completes and its artifacts are real — standing for
macOS as it stands for Windows. The second half, the exported
macOS build *running*, cannot stand on this Linux VM: it is
the platform sweep's macOS case (`design/platform_cases.yaml`,
which now exports and boots the macOS build on that platform),
run on macOS hardware on its own course.

## Release time: the itch steps (not done by this pipeline)

The changelog scheme decides *when*: a release whose entries
include a `ship: yes` rebuilds and uploads (see
`protocol/changelog-mechanics.md`). When a release is assembled
and tagged:

1. Build the upload units from the tagged tree:
   `gameright ship export --zip` for the declared Windows
   build, and `gameright ship export --preset "macOS"` for the
   macOS build; zip the exported `What Dwells Below.app` from
   `build/WhatDwellsBelow-macos/` as the macOS upload unit.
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
   platform box on the file, and save. Upload the macOS unit
   the same way, tick the **macOS** platform box on that file,
   and save.
5. Verify from the page (signed out, or a private window): the
   files download and unzip, the `.exe` starts on a Windows
   machine, and the `.app` starts on a Mac. A download that has
   not been run is not a verified ship.
6. Record the release in the roadmap (item 11.2's Feedback) and
   in the release's changelog file: version, date, page URL.

Step 5 needs a Windows machine — on this VM it cannot be done;
Vira's laptop is the verification machine when the time comes.
Its macOS half needs a Mac, which this house does not hold; the
exported build's boot stands proved by the platform sweep's
macOS case (see "Proving a build"), and the page-side run check
stands as the release-time remainder beside it.

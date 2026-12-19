# The GameRight shot protocol — the game-side half

Status: settled — implemented in this PR (2026-12-07). This is the
contract the game answers to when GameRight's `gameright shot` driver
(GameRight repo, `packages/gameright-godot-shot`) launches it. The
driver lives in GameRight and drives the game externally, per the
repo's working shape (root `AGENTS.md`); only the flag handler lives
here, because only the game can route its own flow, pose its own
player, and grab its own framebuffer. The handler is debug tooling:
it sits behind the Dbg door (design/systems/boot-and-flow.md — live
code never names debug code), in the separated `game/debug/` area,
and in a release build the door opens onto nothing.

This doc records the game-side half only. The driver's half (flag
emission, run assessment, the survey/evidence modes) is GameRight's
`gameright-godot-shot` README and protocol module, which are the
source this half was written against.

## The flag family

**Where the spellings live (amended 2026-12-13, GameRight #284 /
#477):** the flag spellings have a single source of truth —
GameRight's `protocol.py`. This tree does not spell them out in
code: `game/debug/shot_args.gd` reads them from the emitted
artifact at `game/debug/shot_protocol.json`, written by
`gameright shot protocol-emit game/debug/shot_protocol.json`.
A protocol rename lands here by re-emitting the artifact, never
by editing the driver; the game's checks
(`tests/shot_protocol_check.gd`, `tests/test_shot_protocol.py`)
fail in plain words when the artifact is missing, unstamped,
hand-edited, or missing a source the driver reads, and no `.gd`
file under `game/` may carry a spelling literal. The table below
records what each flag *means here* — the game's semantics,
which stay the game's; the spelling strings are the artifact's.

A run is a shot run when `--gameright-shot` is present in the user
arguments. The full family the driver emits:

| Flag | Meaning here |
|---|---|
| `--gameright-shot` | Shot mode on. |
| `--gameright-shot-scene=` | `dungeon`, `camp`, `title`, `splash`, or `fs_gate` (the driver's scene mapping sends nothing else). |
| `--gameright-shot-seed=` | Accepted and reported; the game's content is not seed-generated yet, so it changes nothing today. `0` reads as `1` (the demo's convention). |
| `--gameright-shot-floor=` | The floor the dungeon routing descends to (default 1). |
| `--gameright-shot-out=` | Where the capture PNG is written. Default `user://gameright_shot.png`. |
| `--gameright-shot-show=` | The run's show id (default 0); reported in marks, used by the driver's show bookkeeping. |
| `--gameright-shot-scale=` | Percent the grabbed frame is scaled by before writing (1–100, default 100). |
| `--gameright-shot-settle-ms=` | Real-time settle before a still capture (default 1000). |
| `--gameright-shot-zoom=` | Camera zoom for world spaces (default 1.0) — see Pose. |
| `--gameright-shot-hud=` | 1 shows the space's UI chrome, 0 hides it (default: shown). |
| `--gameright-shot-width=` / `--gameright-shot-height=` | Window size for the run (0 = project size). |
| `--gameright-shot-px=` / `--gameright-shot-pz=` | Player ground position for the pose. This game is 2D: `px` is the world X, `pz` is the world Y. |
| `--gameright-shot-steps=` | A flow file (JSON) to run instead of a still capture. |
| `--gameright-shot-frames=` | The directory flow frames and reports are written into. |
| `--gameright-shot-nopix=1` | No-pixels run: steps and asserts only, no PNG is written or required. |
| `--gameright-shot-texts=1` | Every `shot` step also dumps `<NN>-<name>.texts.json` and `<NN>-<name>.cover.json` beside the frame. |
| `--gameright-shot-aim=0` | Aim assist off (the driver's default for captures). There is no aim assist in this game yet; accepted, reported, nothing to disable. |
| `--gameright-shot-dpr=` | Display-scale override for text measurement. This game has no DPR text layer yet (nothing scales text by display scale), so the value is accepted and reported in a mark; the texts dumps carry raw window pixels, which is what the driver's text-size mode converts with its own configured dpr. |

Movie runs add Godot's own `--write-movie <stem>` and `--fixed-fps`;
the game needs no movie code beyond the `mark` step op below, whose
`SHOT: mark name=<n> frame=<f>` lines are what the driver cuts on.

## Scene routing

The handler drives the REAL game: the composer's own services and
flow legs, never a test scene.

- `title` — the game boots to the main menu as usual; the capture or
  steps run there.
- `camp` — the driver first rebinds flow to a shot-rooted save
  service (see Isolation), seeds a shot character through the roster,
  then walks the real title → hub leg. The hub is this game's camp.
- `dungeon` — the same, then the real hub → dungeon leg at the
  requested floor. Today's dungeon space is the code-built
  placeholder floor (design/systems/dungeon-generation.md defers the
  generator); a dungeon capture is an honest picture of that
  placeholder, and the `sweep` op refuses (below).
- `splash` / `fs_gate` — **refused plainly**: both screens exist
  (the credit splash and the web fullscreen gate, built to
  design/content/audio-visual-splash.md, codemap row
  CM-ui-splash), but they are stages of flow's boot sequence
  (boot → gate → splash → title), not scenes on flow's legs —
  the handler drives the legs over spaces, and the boot sequence
  has already played by the time it composes. The handler prints
  `SHOT: ok=false err=no_such_scene scene=<name> …` and exits 1.
  Faking a capture by re-presenting a boot stage out of sequence
  is not an option; the refusal is the protocol working as
  intended. (Until the screens were built, this refusal stood on
  the 2026-12-07 ground that the design had ditched both by
  name; the refusal stands — its ground is the routing, not the
  screens' existence.)

## Isolation

A shot run must never touch the player's saves. Before any leg
walks, the driver rebinds flow's save-facing services to copies
rooted at `user://wdb_shot/` — the boot smoke's smoke-root
discipline, applied to the whole domain roster (progression,
quests, combat, inventory, making, hub, roster). A save guard
signatures the player's real save root at arm time and checks it
again before the run reports success; any change fails the run with
`SHOT: ok=false err=save_guard …`. The seeded character is named
"Shot Delver" and is reused across runs inside the shot root.

## The return contract

- A still capture writes the PNG to the out path and prints
  `SHOT: ok=true path=<out> w=<w> h=<h> bytes=<n>`, then exits 0.
  A failure prints `SHOT: ok=false err=<why>` and exits 1.
- A flow run writes `flow.json` (per-step records, checks, frame
  list) into the frames directory, copies its last frame to the out
  path when pixels are on, prints
  `SHOT: ok=<bool> path=<out> steps=<n> frames=<n> fail=<step|>` and
  exits 0/1 on the run's own verdict.
- Marks print as `SHOT: mark <what>=<value> …` lines
  (`SHOT: mark name=<n> frame=<f>` for movie cuts).

## Step ops

Flow files are JSON: header keys (`scene`, `hud`, `zoom`,
`settle_ms`, `seed`, `floor`, `px`, `pz`, `width`, `height`,
`fixed_fps`) plus `steps`. The runner supports the demo's
vocabulary, reworked onto this game's seams:

- `wait` {ms|frames}, `settle`, `log` {msg}, `seed` {value}
- `shot` {name, crop?, pad?} — grabs the frame as `<NN>-<name>.png`
  in the frames directory; with texts mode on, also the texts/cover
  dumps. `crop` names a Control by ref path; `pad` grows the crop.
- `press` {pad|action|key, times} — synthetic input through the
  input service's playtester seam (`inject_event`), never a
  test-only path (design/systems/state-packets.md).
- `device` {kind: pad|key} — flips the prompt scheme by injecting a
  harmless event of that device class through the same seam.
- `drive` {move|stick, ms|frames}, `tap` {action|pad} — held or
  tapped input through the same seam.
- `walk_to` {x, y|px, pz, tol?, frames?} — steers the player by
  injected stick events until it arrives; refuses plainly in a
  space with no player.
- `call` {target, method, args}, `set` {target, value},
  `assert` {target, equals|not_equals|contains|gt|lt|is_null}
- `texts` / `assert_texts` {contains|must_contain|absent, min_px?}
- `interact` {kind|target, near} — calls `interact(player)` on the
  found node; refuses plainly when no node matches (no node in this
  game carries the interact surface yet).
- `hud` {on} — toggles the space's UI chrome nodes.
- `freeze` {group, on} — stops/starts a node group's processing.
- `mark` {name} — the movie cut mark.
- `repeat` {max, until{…}} wraps any step.

Ops that need content this game does not have **refuse plainly**,
in the run's own terms (the step fails with the reason, the flow
reports it, the exit code is 1):

- `sweep` — the full-map sweep needs a generated floor with floor
  data, a player, and a camera rig. The placeholder floor has none
  of these; the op fails with
  `sweep: needs a dungeon floor with data, a player and a camera`.
- `camera` — the 2D spaces frame by window; there is no camera rig
  for an op to drive. Fails with
  `camera: this game's spaces have no camera rig`.

## Ref resolution

Step targets resolve against roots: `host` (the space flow is
currently showing — it changes as legs walk), `flow` (the flow
service), `main` (the composer node), `shot` (the driver itself —
`shot.character_id`, `shot.scene`, …), `kind:<K>` (first node under
the current space whose `kind` property equals K), `group:<G>`,
`node:<path>` (a child path under the current space), and
`script:<path>` (a fresh instance of `res://game/debug/<path>.gd`).
Remaining dot segments walk properties, methods (a trailing `()`
calls), child nodes, dictionary keys, array indices, and Vector2
components. JSON values are cleaned the demo's way (integral floats
become ints; `{"v2":[x,y]}` becomes a Vector2, `{"v3":[…]}` a
Vector3).

## Pose

For a still capture (and a flow's header pose): `px`/`pz` place the
player where the space has one (the hub's practice yard hosts the
combat core — the pose sets the core's position); a space with no
player reports `applied=0` in a `SHOT: mark=pose …` line rather than
pretending. `zoom` ≠ 1 in a Node2D space installs a driver-owned
Camera2D centred on the player (or the space's centre) for the run.
`hud` toggles the space's chrome (the nodes named `hud`, `hint`,
`prompt`, `map_layer`, `UI` where present).

## Harness data in this tree

GameRight reads its per-project data from this repo's `tools/data/`:
flow files and the state survey's sources under
`tools/data/shot-flows/`, the text-size mode's config at
`tools/data/text-size.json`. Files for modes the game has no content
for are NOT invented: there is no `tools/data/movies.json` (no movie
catalogue exists) and no `tools/data/tutorial_shots.json` (the game
has no How-to-Play topics yet), so those driver modes report their
own "this tree has none" — the honest result, recorded in the
retest that landed this protocol.

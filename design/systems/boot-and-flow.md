# Boot, flow, and services

Status: not started.

How the game boots and moves between its major states (title, hub,
dungeon), and the services layout that replaces the demo's App state hub.
The architecture rules it works under are in `design/architecture.md` §1.
Settled stance: the App pattern is banned and stays banned — this doc
names the replacement shape in full: a **closed service roster**, **zero
autoloads**, a **leg layer** above spaces, the **modal stack on flow**,
and **run state scoped to the campaign session**. The project skeleton
already implements the composer + spaces + injection pattern this doc
ratifies (codemap rows CM-systems-boot and CM-systems-flow); the doc's
job is to complete it, not redesign it.

## Settled: the service roster is closed

Decided (Vira, 2026-12-07, flow/UI talk-through). These services exist.
**Anything not on this list does not exist**; a new service is added by
amending this doc, never by accretion — accretion is precisely how the
demo's App happened.

| Service | Owns |
|---|---|
| **flow** | Which space is showing, the legs between spaces, the modal stack, and the loader/transition overlay. |
| **localization** | The string tables and the one-door lookup every text in the game goes through (`design/systems/localization.md`). |
| **game-data** | The game-repo data layer: per-subject files, schemas, and lookup (`design/systems/data-model.md`). |
| **export reader** | The single door through which DepthDriver export content enters the game (`design/content/content-pipeline.md`). |
| **save** | The profile/character/run stores, their schema versions, migrations, and atomic writes (`design/systems/save.md`). |
| **settings/profile** | The profile's settings and their application — including applying saved display/UI settings at boot, which was an App chore in the demo and belongs here so it never lands in the boot scene by default (codemap row: CM-systems-settings-profile). |
| **run/campaign** | The campaign session and its run state (see *Run state* below). |
| **audio** | Music and sound state and playback (direction in `design/content/audio.md`). |
| **bug-report** | Outbound player reports to the relay — the payload, the state report, the crash marker, and the send (`design/systems/bug-report.md`). A leaf service that owns no game state; rostered 2026-12-29, when its design record landed — it stood composed in code from the Report Bug build without a roster row, and this amendment is the roster law's own cure for that omission. |
| **UI/modal coordination** | The modal discipline menus live under — discharged **by flow**, which owns the stack (see *The modal stack* below). Menus register their layers here; nothing else keeps a "a menu is up" flag. This is a named responsibility on the roster, not a tenth state owner beside flow. |

Boot is: construct the services (the composer) → load the profile and
apply settings → flow's boot sequence (the web fullscreen gate where
a web build runs, then the credit splash) → title. There is no other
boot path. The sequence's stages are the splash design's (codemap
row: CM-ui-splash); flow owns their presentation.

## Settled: zero autoloads

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **There are no autoloads. None.** The composer in the game's root
  constructs the services and hands them to spaces through the
  `setup()` injection the skeleton already uses; callers hold a
  reference to the service they actually need.
- Any future exception argues its way in by amending this doc. The
  burden of proof is on the exception, and "convenient" is not proof —
  the demo's App began as convenience too.

## Settled: legs above spaces

Decided (Vira, 2026-12-07, flow/UI talk-through). Spaces are what is on
screen; **legs are the transitions between them**, and legs are flow
operations with guarantees — not something each space improvises for
itself (the skeleton's flow layer shows spaces; this layer is what the
demo's leg discipline becomes on top of it).

- **The leg set is closed — exactly five legs:**
  1. **title → hub** (a character is chosen; the campaign session is
     created, then the hub builds)
  2. **hub → dungeon** (descend at the chosen floor)
  3. **next floor** (within a run)
  4. **run end** (extraction, death, or "Dispel" → recap → hub)
  5. **any → title** (the campaign session is destroyed)
- **Every leg follows the same step discipline, in order:**
  **cover/transition → save at the seam → build/load → warm-up →
  reveal.** The demo learned this ordering the hard way; it is the
  flow contract. In particular, **hub → dungeon guarantees the
  campaign is saved before the floor builds** — entering the dungeon
  saves, always, at the seam.
- **Waits are bounded.** A leg that cannot complete in bounded time
  is a bug to surface, never a hang to sit in.
- **The loader is flow's.** The loader/transition overlay is the one
  thing that persists across legs, so flow owns it. Its behaviour is
  UX law carried from the demo: weighted milestones, a
  **never-backwards** progress bar, per-step easing. (Presentation
  detail lives in `design/ui/menus-and-hud.md`.)

## Settled: the modal stack lives on flow

Decided (Vira, 2026-12-07, flow/UI talk-through):

- Flow owns **which space is showing and which modal is over it** —
  one stack. Menus and overlays register with it (the UI/modal
  coordination roster entry above); input gating, look-mode
  suppression, and HUD hiding all read modal state through the input
  service's seam (`design/systems/input.md`).
- This is the named replacement for the demo's `App.ui_open` — a
  single global "a menu is up" flag that at least four demo systems
  polled. The flag is **ditched**; the stack is the answer, and no
  system keeps its own private copy of "something is open."

## Settled: run state is scoped to the campaign session

Decided (Vira, 2026-12-07, flow/UI talk-through):

- Run state lives in the **run/campaign service's session object**,
  **created when a character is chosen and destroyed at
  return-to-title or character switch** (codemap row:
  CM-systems-campaign). It is handed to spaces through the same
  `setup()` injection as every other service.
- Scoped this way, two characters' runs can never alias — which
  matters now that one profile holds multiple characters, each with
  its own campaign (`design/systems/save.md`). The resumable run a
  campaign carries is persisted by the save service; the *live* run
  state is the session's.
- Run state is never a longer-lived singleton. A service that outlives
  the session and quietly accumulates run state is the App pattern
  regrowing, and is refused on sight.

## Settled: the two sanctioned doors carry

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **CliArgs carries**: one door for launch arguments. Any flag that
  changes normal play is a `--wdb-*` debug feature; the tools harness
  already drives the game through exactly this seam.
- **The Dbg shim principle carries**: live code never names debug
  code. One door, and in release builds the door opens onto nothing
  (codemap row: CM-systems-shot-protocol). This is the mechanism
  that enforces the architecture's separation
  rule (the playtester and harness live in a separated non-shipping
  area) from the game side.

## Settled: playtester attach points

Decided (Vira, 2026-12-07, flow/UI talk-through). The playtester
(`design/systems/state-packets.md`) attaches at exactly two named
points, so it never needs a back door into spaces:

- **Packet emission** from run/telemetry state — the game emits the
  packets; the playtester consumes them.
- **Input injection** at the input service — synthetic input enters
  as events through the same facades a device uses
  (`design/systems/input.md`).

## Ditched, by name

Decided (Vira, 2026-12-07, flow/UI talk-through). The App facade is
banned (architecture §1, §10); these are its *habits*, each ditched
with its replacement named, so the pattern can't regrow under a new
name:

- **Global reach-in** — any system calling into a hub for state that
  isn't the hub's. *Replacement:* `setup()` injection of narrow
  services.
- **The child-node warehouse** — pause, recap, music, and loader as
  children of one hub node. *Replacement:* each overlay is owned by
  the service or space that uses it; flow owns only the
  loader/transition overlay.
- **`App.ui_open`** — see *The modal stack*, above.
- **Global save verbs** (`save_now()` / `wipe_save()` on a hub).
  *Replacement:* the save service's own API, called at flow seams.
- **One-line delegates in a state file.** *Replacement:* no facade at
  all.
- **The web fullscreen gate and splash routing** in boot — ditched
  here in 2026-12-07, when there was no web target; the ditching
  stands **reversed** by the splash settlement: both screens are
  built (the credit splash and the web gate, to
  `design/content/audio-visual-splash.md`, codemap row:
  CM-ui-splash) and flow's boot sequence presents them — gate,
  then splash, then title. What survives of the original entry is
  its caution: the gate and the splash are boot stages owned by
  flow, not routing targets — no leg routes to them, and the shot
  handler refuses them on exactly that ground
  (`protocol/shot-protocol.md`). (The gate's *focus discipline* —
  first focus stays on the card's button — survives as a general
  menu law in `design/ui/menus-and-hud.md`.)
- **Smoke-host scenes inside the game tree** — the harness drives
  from outside, through launch flags, as the skeleton already does.

## Still open

- Co-op's flow questions (host model, drop-in/drop-out, a guest's
  run state) were named open follow-ons in `design/overview.md`
  and are now settled in `design/systems/co-op.md` (runs only;
  ready-up between runs; the party locked for the run; guests
  bring their own characters). Legs and session scoping above
  are written single-player-first and must still be revisited —
  by amending this doc — when co-op implementation reaches
  them; the answers they must land are the co-op doc's, not
  assumed here.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the demo's app-flow legs, load graph, and edge-case catalogue are reference material for this system's implementation — used for reference, with improvement planned across the board at implementation time. This is not a port: nothing in the demo's flow design binds this doc.

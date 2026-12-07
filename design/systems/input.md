# Input

Status: not started.

Input and binds. Settled stance: **the demo's input system carries
essentially whole** — it is finished, playtested design, and this doc's
work is re-emphasis, reconciliation, and deletion, not redesign. The
full game's differences: the gamepad layout is the **canonical
reference** (not one of three), prompt glyphs are **DepthDriver
content**, and the design-inbox amendments (Abilities on RB/LB/Y, Use
on X, Jump on A) are recorded on top of the demo map. Codemap row:
CM-systems-input.

## Settled: the architecture carries

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The layering rule carries.** Input sits *below* screens and
  world — nothing in it loads UI, world, or service code. Screens
  call exactly three facades: **Pad** (device mode, aim, tab deltas),
  **Binds** (collect/apply/register/reset), **Prompts** (glyphs and
  labels for the current scheme).
- **Modal state reaches input through one seam.** Whether a menu is
  up — and look mode's suppression under any menu — reads the modal
  stack owned by flow (`design/systems/boot-and-flow.md`), never a
  polled global flag.

## Settled: the bind table is the single home

Decided (Vira, 2026-12-07, flow/UI talk-through). Every rule in this
section is a demo carry, unchanged:

- **One table lists every action once**: id, label, default
  keys/mouse/pad buttons/axes, and which pools may rebind it. The
  input map is filled from it, Reset Controls restocks from it, the
  Controls page lists from it, saves cover its ids. **No other place
  names a bind.**
- **Two pools** (keyboard/mouse, gamepad), **two slots** per action.
- **Collision rules:** a same-pool collision **swaps** with the other
  action; a swap that would orphan an action is **refused**; both
  outcomes toast.
- **Capture safety nets:** capture takes the next input before any
  menu handler, so anything (Esc/Start/B/LB/RB) can be bound. The
  other pool's Back cancels capture; re-clicking the capturing slot
  cancels; leaving the page ends capture; there is **no timeout**;
  binding a key that is currently Back asks for confirmation first.
- **Fixed on purpose:** the gamepad sticks, menu navigation
  (`ui_*`), and Alt+Enter — the root of interfacing with the game,
  so no rebinding can lock a player out. (Space never confirms in
  menus; that exclusion carries too.)
- **Layout-aware binding:** play binds use physical position;
  mnemonic rows use the key label, with a fallback to a free near key
  on clashing layouts. Default changes bump the table's layout
  version, and migration touches **only pools the player never
  changed** — customized pools are left alone.

## Settled: prompts follow the last-used input

Decided (Vira, 2026-12-07, flow/UI talk-through):

- Prompts follow the **last-used input**: using the pad flips every
  glyph host (footer, tab chips, paging, confirm strips) to the pad
  scheme; using keyboard/mouse flips them back.
- **Glyphs are never baked into text.** Button captions are verbs
  only; hints are written as `{action_id}` tokens and resolved
  through Prompts at display time.

## Settled: the gamepad map is the canonical reference

Decided (Vira, 2026-12-07, flow/UI talk-through):

- With Xbox primary, the pad layout is **the reference binding set**
  and keyboard/mouse is the alternate pool. **New actions are
  designed pad-first** and added to the table when their systems
  land (the Abilities bindings and character-creator navigation
  arrive this way) — never mapped from keys after the fact.
- **View and Menu are called by their platform names.** The demo's
  habit of calling View "Back" in places does not carry; on real
  hardware the names are View and Menu.
- **The Controls page keeps both pools.** On Xbox the keyboard pool
  is simply inert; the page design does not change.
- The demo's map is the base: LS move, RS aim; B back-only (the
  world never consumes B); LB/RB tab cycling in menus; LT/RT bow
  aim/fire; D-pad Down target-lock, Right potion, Left food, Up
  map; R3 look mode; View opens pause on Inventory; Menu pauses —
  **as amended below**.

## Settled amendments on the demo map (design inbox)

Decided (Vira, 2026-12-07, design inbox; recorded here because this
doc owns the map). These supersede the demo's face-button map where
they conflict; the raw demo map is **not** current and must not be
presented as such:

- **Player Abilities are bindable to RB / LB / Y.** Unlocked Player
  Abilities (the skills system's threshold unlocks) are bound by the
  player to RB, LB, or Y. They join the bind table as actions when
  the abilities system lands; collisions — RB also carries dash —
  are governed by the table's existing swap/refuse rules, not by
  special cases. Menu tab cycling on LB/RB is menu-context and
  unaffected: menu-opening presses never bleed into world actions
  (see *Menu universals*).
- **Use is on X.** (The demo's X hold-to-attack and Y interact do
  not carry as mapped.)
- **Jump is on A.** (The demo's A special/menu-confirm mapping does
  not carry; menu confirm keeps its fixed `ui_*` home.) Jump exists
  because traversal uses it — jump-enabled traversal and per-biome
  pitfalls are dungeon-generation's and combat's design; this doc
  owns only the binding.

## Settled: look mode carries

Decided (Vira, 2026-12-07, flow/UI talk-through): look mode (R3,
session-only) carries — the right stick is repurposed while it is
held, and aim returns zero while look mode eats the stick. It is
**suppressed whenever any menu is up**, and opening a menu clears it.

## Settled: menu universals

Decided (Vira, 2026-12-07, flow/UI talk-through). These are contracts
`design/ui/menus-and-hud.md` cites rather than restates:

- Every tabbed menu takes its tab deltas from Pad (LB/RB).
- **B/Esc backs one layer, and closes at the root.**
- **A menu-opening press never bleeds into a world action**, and a
  menu-closing press never becomes a dash.

## Settled: prompt glyphs are DepthDriver content

Decided (Vira, 2026-12-07, flow/UI talk-through; the two-platform
requirement is Vira's addition):

- Prompt glyphs are UI art, and UI art arrives **through the
  DepthDriver export** like everything else
  (`design/content/ui-art.md`). The demo's local glyph-generation
  path does **not** regrow.
- **DD-side obligation, flagged:** DepthDriver must produce
  **approved button glyph sets for Xbox and for PlayStation**,
  meeting each platform's first-party requirements, alongside the
  keyboard/mouse schemes. The sets are DD content with a compliance
  bar — a glyph set that fails a platform's requirements is a
  content bug on the DD side, recorded here so the obligation is
  not lost. (This lands on the DD-integration roadmap as DD-facing
  work; this doc owns the game's consumption contract.)

## Settled: the playtester's synthetic input

Decided (Vira, 2026-12-07, flow/UI talk-through): the playtester's
synthetic input enters **as events through the same Pad/Binds
facades, indistinguishable from a device** (`design/systems/state-packets.md`).
The player never knows a tester exists; there is no test-only input
path, and none may be added.

## Notes and exceptions

- **Per-weapon aim exceptions** (the longbow's LT/RT pattern and
  anything the new weapon types need) are owned by
  `design/systems/combat.md` and recorded **as exceptions in the
  table** — not as per-weapon input modes invented here. The default
  (RS-aim, the map above) holds unless combat records an exception.

## Ditched, by name

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The web pad** — browser gamepad polling, flag-polled buttons,
  canvas-click-to-focus, fullscreen-gate pad waking. There is no web
  target; native joypad handling on Xbox/PC replaces it wholesale.
- **The touch overlay and its input half** — virtual stick, wells,
  pinch. **Touch: none. The question is closed.** If a future
  platform ever wants it, the demo design is archived in the demo
  repo and reopening is cheap; nothing here pre-builds for it.
- **Web F1-as-extra-pause** and the other web-only rows in the
  defaults table.
- **The Animation Browser's chord exceptions** — that viewer was
  demo debug tooling; the DepthDriver studio's animation system
  replaces it on the DD side. If an in-game debug viewer ever
  returns, it defines its chords in its own doc.

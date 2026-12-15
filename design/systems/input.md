# Input

Status: not started.

Input and binds. Settled stance: **the demo's input system carries
essentially whole** — it is finished, playtested design, and this doc's
work is re-emphasis, reconciliation, and deletion, not redesign. The
full game's differences: the gamepad layout is the **canonical
reference** (not one of three), prompt glyphs are **DepthDriver
content**, and the design-inbox amendments (Use on X, Jump on A;
the shoulder cluster for attacks/abilities with dash on B; and, as
of 2026-12-14, the full gameplay map) are recorded on top of the
demo map. Codemap row: CM-systems-input.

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
- The demo's map is the base — LS move, RS aim, LB/RB tab cycling
  in menus — **as amended below**. The 2026-12-14 full gameplay
  map (below) supersedes the demo's face-button, shoulder, D-pad,
  stick-click, and View/Menu assignments in nearly every
  particular (B back-only, LT/RT bow aim/fire, the D-pad homes,
  R3 look mode, View opening pause on Inventory); the demo map is
  **not** current and must not be presented as such.

## Settled amendments on the demo map (design inbox)

Decided (Vira, 2026-12-07, design inbox; recorded here because this
doc owns the map). These supersede the demo's face-button map where
they conflict; the raw demo map is **not** current and must not be
presented as such:

- **Player Abilities on RB / LB / Y — superseded (2026-12-14).**
  The 2026-12-07 amendment bound unlocked Player Abilities (the
  skills system's threshold unlocks) to RB, LB, or Y, with the RB
  dash collision governed by the bind table's swap/refuse rules.
  The ruling below replaces it whole: abilities live in the
  shoulder cluster and dash moves to B, so the collision it
  governed no longer exists.
- **LB/RB/LT/RT are the attacks/abilities cluster; B is dash.**
  (Vira, 2026-12-14, design inbox.) The four shoulder buttons are
  one cluster holding the primary attack, the special, and the
  player's bound abilities; dash is on B. This supersedes: dash on
  RB (the demo); Abilities bindable to RB/LB/Y, with attack on Y
  and the special on RT as separate homes; and the demo's rule
  that the world never consumes B — the world now consumes B as
  dash. B in menus is unchanged (menu-context back, *Menu
  universals* below): the standing rule that a menu-closing press
  never becomes a dash now binds B itself, the button that is
  dash. The bind table's swap/refuse collision rules stand for
  rebinding generally; they no longer govern any dash/ability
  pairing, because there is none. Menu tab cycling on LB/RB is
  likewise menu-context and unaffected: menu-opening presses never
  bleed into world actions (see *Menu universals*). The ruling's
  open joints are carried by the full gameplay map entry below,
  which settles the in-cluster assignment.
- **Use is on X.** (The demo's X hold-to-attack and Y interact do
  not carry as mapped.) Restated in the full gameplay map below.
- **Jump is on A.** (The demo's A special/menu-confirm mapping does
  not carry; menu confirm keeps its fixed `ui_*` home.) Jump exists
  because traversal uses it — jump-enabled traversal and per-biome
  pitfalls are dungeon-generation's and combat's design; this doc
  owns only the binding. Restated in the full gameplay map below.
- **The full gameplay map.** (Vira, 2026-12-14, design inbox —
  her settled text, recorded verbatim in the inbox.) Gameplay
  controls (menus and other areas vary):
  - **LT** = Primary Weapon Skill · **RT** = Secondary
    Weapon/Off-Hand Skill · **LB** = Character Ability A ·
    **RB** = Character Ability B.
  - **A** = Jump · **B** = Dash · **X** = Use · **Y** = Swap
    Ability Sets — contextually overridden by alternate Use/Talk
    when near an interactable NPC or a second, overlapping use
    target.
  - **Menu** = Pause · **View** = Map.
  - **D-Up** = Potion · **D-Down** = Food · **D-Left** =
    Inventory (or another customizable bound menu) · **D-Right**
    = View Control Mode, toggling the left stick's behaviour to
    camera zoom until toggled again (or a D-pad control swap, if
    more controls are needed).
  - **L3** = Minimap Zoom · **R3** = Target Mode: tap toggles
    target lock; double-tap swaps to alternate control methods
    (such as a bow mode from the demo).
  This settles the shoulder cluster's internal assignment (weapon
  skills split by hand on the triggers, character abilities on
  the bumpers) and the ability-count question: **two sets of
  Character Abilities A/B**, swapped on Y. It supersedes: the
  demo's D-pad consumable homes (Right potion, Left food — now
  Up potion, Down food); the demo's split map homes (D-Up map and
  View opening pause on Inventory — now View is Map, Menu is
  Pause); D-Down target lock (now R3 tap); and R3 look mode as
  bound (now R3 Target Mode — see *Look mode* below).
  Two of its questions were answered the same morning (Vira,
  2026-12-14, design inbox): **View Control Mode is Look Mode** —
  "It's Look Mode, but I used different words" (see *Look mode*
  below); and **inside bow mode, LT/RT return to aim/fire as in
  the demo, and the displaced secondary/off-hand skill becomes a
  double tap of RT** — "The displaced special becomes a double
  tap of RT" — which closes the longbow's displaced-bindings item
  in shape (see *Notes and exceptions*).
  **The set swap, ruled (Vira, 2026-12-14, main chat — the
  set-swap ruling).** What the swap changes: the LB/RB
  character-ability
  pair and the equipped special — each set has its own
  special. The LT/RT weapon skills stay fixed, and
  movement-state attack variants are untouched by the set.
  Cooldowns: the swap itself carries no cooldown; each set's
  ability and special cooldowns are its own, tick
  independently while the set is inactive, and stand exactly
  as they were on swap-back — no reset, no sharing. Combat's
  standing rule (a special on cooldown cannot be swapped out)
  governs re-equipping a special within a set; it never blocks
  the set swap. Context: a tap of Y is Use/Talk in a Use/Talk
  context and the swap out of one; a hold of Y swaps in any
  context — the swap is always a hold away. (The remaining
  open item from this entry is the keyboard-pool home for
  dash, parked to the input workshop.)

## Settled: look mode carries — as View Control Mode

Decided (Vira, 2026-12-07, flow/UI talk-through): look mode (R3,
session-only) carries — the right stick is repurposed while it is
held, and aim returns zero while look mode eats the stick. It is
**suppressed whenever any menu is up**, and opening a menu clears it.

The 2026-12-14 full gameplay map moves look mode's **binding** —
R3 is Target Mode now — and names the D-Right camera control
"View Control Mode". Vira settled the identification the same
morning (2026-12-14, design inbox): **View Control Mode is Look
Mode** — "It's Look Mode, but I used different words." One system,
not two: it carries under the map's name and the map's form
(D-Right toggles it; the left stick is given to camera zoom until
toggled again), superseding the 2026-12-07 form's particulars
(R3, held, right stick). The suppression contract stands:
suppressed whenever any menu is up, and opening a menu clears it.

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

- **Per-weapon aim exceptions** (the longbow's LT/RT pattern —
  displaced by the 2026-12-14 shoulder-cluster ruling, and closed
  in shape by her ruling the same morning: R3 double-tap enters
  bow mode; inside it LT/RT are aim/fire as in the demo, and the
  displaced secondary/off-hand skill becomes a double tap of RT —
  and anything the new weapon types need) are owned by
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

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the input system as settled here — the 2026-12-07 talk-through and the 2026-12-14 control-map rulings — stands. The demo-only residue (the full bind tables, the keyboard/mouse detail, and the rebind/prompt mechanics at spec level) does not port now; it is parked for a dedicated input workshop at implementation time.

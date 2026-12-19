# Menus and HUD

Status: not started.

The menu set, the HUD, and title/display flow at full-game scope.
Settled stance: the data/UI layer is **rewritten around
DepthDriver**, not ported — menus and HUD are **authored scenes**
(`design/architecture.md` §12), after the demo's code-built UI proved
a major cost driver. The demo's UI family is a scope and pattern
reference, not a port list. Codemap row: CM-ui-menus-and-hud (the
skeleton's authored spaces are CM-ui-spaces).

## The closed menu inventory

Decided (Vira, 2026-12-07, flow/UI talk-through). This table is the
complete menu set. **Anything not in the table is out of scope until
this doc is amended** — that is what fixes the demo's own
contradiction (its pause doc said exactly three tabs while its
run-flow doc used a Quest tab) by construction.

| Screen | Contents | Owner | Entry point |
|---|---|---|---|
| **Title** | Play/Continue, Characters, Updates, Settings, Quit | flow | boot → title |
| **Pause** | Five pages: Inventory, Abilities, Skills, Quests, Settings (below) | flow (modal stack) | Menu button / View (Inventory) |
| **Notice board** | Quest offers — three posters (`design/systems/quests.md`) | hub space | in-world interact in Vylenheim |
| **Guild hall** | Guild surface, including the guild's upgrades surface (Soulshard track) | hub space | in-world interact |
| **Floor Crystal** | The loadout surface — the demo crystal board's successor: starting configuration review, tool+kit lock, descend | hub space | in-world interact |
| **Forge** | The forge/anvil surface (Analyze → book → forge) | hub space | in-world interact |
| **Vendor** | The vendor's shop surface | hub space | in-world interact |
| **Character roster** | The characters home — create / select / delete (`design/ui/character-creation.md`) | hub space / title | Title → Characters; the hub's roster home |
| **Extraction Gate** | The extractable list, per-item or Send All, confirmation | run (session) | in-world interact at a gate |
| **Ghost Shop** | The depths' shop (2–4 artifacts, snacks, pawn) | run (session) | in-world interact |
| **Recap** | The run-end sequence (below) | flow (run-end leg) | run end, automatically |
| **Large map** | The full-map view (fog, markers, zoom) | run (session) | D-pad Up |

Hub *places* that are not menus (Farming's dedicated area, the test
dummy, the dumpster) are hub content, owned by `design/world/hub.md`,
and do not enter this inventory. The gear board itself (the
paper-doll inventory presentation) is owned by
`design/systems/inventory-and-gear.md`; this doc owns the pause
chrome around it.

## Settled: the pause menu

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **Five pages, in play-first order: Inventory, Abilities, Skills,
  Quests, Settings.** The set is closed by the inventory above; the
  order is fixed here so screens are not built piecemeal against
  different orders.
- **Plain pause opens on the last-used page**, falling back to
  Inventory. **View opens pause on Inventory** — the demo's shortcut
  keeps; it is a muscle-memory feature. (The demo's Settings-default
  landing is retired: it put the least-used page first.)
- **The Abilities page** presents the player's available abilities
  and sets the **one equipped special** (the rule is combat's —
  `design/systems/combat.md` — including the cooldown binding: a
  special on cooldown cannot be swapped out, and a newly equipped
  special starts a fresh cooldown when pause closes). This doc owns
  only its presentation and placement. The name is deliberate:
  weapon and off-hand attacks are **abilities**, not skills, so
  this page never clashes with the Skills page.
- **The Skills page lists the standalone skills — no umbrella.**
  Each of the nine skills is its own entry with its level and
  progress (`design/systems/skills.md`); any drill-in (a skill's
  recipes, its detail) is a **layer** under the page, per the
  back-layer rule below. There is no disciplines grouping to drill
  through.

## Settled: Settings

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **Settings lives on the title screen as well as in pause.** A
  first-run player must be able to set volumes, HUD scale, and
  controls before starting; the demo could lean on the hub, the
  full game's character-first flow cannot.
- **The page inventory carries** from the demo — Gameplay, Audio,
  Graphics, UI, Controls, Report Bug (below) — minus the web rows,
  with the demo's **live-apply rules** (zoom, HUD scale, and display
  apply without restart) and **danger weight** for destructive
  leaves.
- **Character identity does not live in Settings.** The demo's
  Settings → Gameplay character-type switch is **ditched by name**:
  identity belongs to character creation and the roster
  (`design/ui/character-creation.md`), and appearance changes
  happen at a deliberate hub surface, never in a settings page.
- **Deletion semantics are not specified here** — per-character
  delete and profile reset belong to `design/systems/save.md`;
  this doc owns only the confirm chrome that fronts them.

## Settled: Report Bug — the demo's relay behaviour, restored

Decided (Vira, 2026-12-07, flow/UI talk-through): **Report Bug is
kept as a feature.** It stays in the Settings inventory above.
*(The flow/UI audit recommended cutting the page; Vira's amendment
keeps it — recorded here so the recommendation is not mistaken
for the decision.)*

Decided (Vira, 2026-12-08): **bugs go through the in-game Report
Bug system, configured as the demo's was — players need no
GitHub account and can opt in to email updates on their report;
everything else goes through itch** (comments for
feedback/discussion, devlogs for announcements). This closes
the open design point this section previously carried; the
mechanism is the demo's, restored (codemap row: CM-ui-report-bug):

- **The form lives in Settings** (title and pause): an optional
  one-line summary (the report's title), Door and Job pickers,
  a "what happened" quick pick (so a report can go without
  typing), optional details, an optional email with an explicit
  email-updates opt-in, a screenshot attach, and — when the
  previous session crashed — the offered crash-log attach.
- **Submission POSTs to the same relay the demo shipped
  against** (health-checked live on 2026-12-08: answering, with
  email sending on). The game holds no token, only the relay's
  URL. The relay files the report as an issue carrying a
  reporter code, never the email; the email stays private with
  the relay, and the opt-in is what lets it mail updates.
- **Categories are the relay's accepted set**: no door (the
  relay files it as triage), a door, or a door.job from the set
  the relay validates against. The pickers offer exactly that
  set and the client validates before sending, so a category
  the relay would refuse cannot be sent. The category *keys*
  carry from the demo because they are the relay's contract;
  the demo's picker *names* were generated from its doc library
  and do not carry — the pickers speak this game's own strings.
- **The state report carries only the relay's state keys**
  (version, platform, build kind, where the player is, and the
  rest of the relay's list) — no logs, no names, no machine
  paths. The email rides only in the payload's email field,
  and the opt-in rides only with an email.
- **A stable install id** (generated once, kept in the user
  folder) identifies the install to the relay's rate limits
  and duplicate check. It names no player.
- **Crash marker**: a session marker is written at boot and
  removed on a clean exit. A surviving marker means the last
  session crashed; the tail of its rotated log, scrubbed of
  machine paths, is **offered** as an opt-in attachment at the
  next report — never attached unasked. Session tracking is
  skipped on web and in smokes, as the demo skipped it.
- **The send lives above the menus**: the report client is a
  leaf service composed with the other services, not machinery
  inside a page, so closing the pause menu never kills a send
  in flight (the demo hung its request on its App hub for the
  same reason). No roster service owns outbound player
  reports; the client is named here and in the codemap rather
  than added by accretion.
- **Failure is plain words to the player** — sent (with the
  reporter code), already sent, too many for now, a bad email,
  or could-not-reach-the-server. Nothing fails silently and
  nothing crashes.

### Localization reports

Decided (Vira, 2026-12-08, identity-audit ruling R2): **0.1.0
ships all nine languages with honest copy, and localization
issues have a reporting route of their own.** The shipped
non-English tables are machine drafts (the translation
pipeline marks them [MT-DRAFT]); the copy says so rather
than dressing them up as finished translations.

- **The route is Report Bug.** The "what happened" quick
  pick carries "A translation is wrong"; picking it routes
  the report to the relay's localization door, and the Door
  row shows Localization — where the report files is visible
  on the form, not hidden behind the pick. No GitHub account
  is needed, the email opt-in works as it does for any
  report, and the state report already carries the player's
  locale in its settings block, so the report names the
  language in play without the player having to type it.
- **The relay constraint:** the localization door is in the
  relay's accepted set today, with no jobs under it —
  verified against the live relay's dry-run on 2026-12-08:
  the category renders as a would-be issue labelled for the
  localization door, and an unknown door or job is refused
  (422, bad_category). The route needs no relay change. If
  the door ever leaves the accepted set, the fallback is
  itch comments — the channel everything that is not a bug
  already uses — until the door is restored; the client's
  mirrored category set is updated in the same act, so the
  pick degrades to triage rather than a refused send.
- **Honest copy at the picker:** beside the language picker
  in Settings, any non-English language is labelled in
  plain words as a machine draft still being improved,
  with the Report Bug route named. English, the source
  table, is not a draft and carries no such note.

## Settled: shared chrome, back layers, transitions

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **Shared chrome is authored, reusable components** — the
  journal/panel frame, the tab strip, the footer strip, the confirm
  slip — composed by pages, not rebuilt per screen. (This is where
  the demo spent its UI effort in code; authored components are the
  full game's answer.)
- **Footer law:** the prompt footer shows Select + Back with the
  current scheme's glyphs (`design/systems/input.md`); **button
  captions are verbs only** — glyphs are never baked into text.
- **Focus-on-open law:** when a screen or card opens, first focus
  stays on its primary button (the demo web gate's one surviving
  discipline, generalized).
- **The back-layer rule:** B/Esc backs **one layer**, and closes at
  the root; **each screen owns its layer state** (the demo crystal
  board's page-string model is named as the cleanest pattern).
  There is no shared back stack to improvise against.
- **Transition law:** every menu layer fades through **one helper**;
  **input never waits for a fade**; a closing layer becomes a
  non-processing ghost; tab/page changes inside a menu stay
  instant. (The demo retrofitted this after a playtest complaint
  about menus "flash-banging"; here it is law from day one.)
- **The "what's new" overlay carries**: a version-gated changelog
  overlay on the title screen, fed by this repo's changelog
  mechanics; dismissing it records the seen version.
- **Ditched:** Archives as a title entry (there are no archives in
  this repo — the demo repo is the only archive) and the Patreon
  leaf. No external-link leaf is adopted: on Xbox, opening a system
  browser from a game is constrained, and any such leaf is a
  decision, not an inheritance.

## Settled: the recap sequence

Decided (Vira, 2026-12-07, flow/UI talk-through): the recap is the
emotional payoff of the extraction loop and carries **step-for-step**
from the demo, in order:

1. Run stats.
2. The per-skill XP drain animation — run XP resolving into
   permanent totals (with the death/"Dispel" fragment rule applied,
   per `design/systems/progression.md`).
3. New totals and levels.
4. Extracted gold and items.
5. Title/subtitle variants, including the verge states.
6. The locked floor-1 empty-bag line (`design/overview.md`).
7. The wake-up sequence.
8. Continue, in the footer.

## Settled: the HUD — elements are law

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The demo's mandatory-element list carries as law.** The HUD
  starts from this list and argues deviations in this doc — never
  from a blank page:
  - Player portrait, with HP-state art (bruise/cut/blood states).
  - HP bar **with numeric value**; mana under HP.
  - Potion quick-slot with cooldown sweep and stack count.
  - Dash and special cooldown indicators — **the *equipped*
    special is what the HUD shows** (two-handers have two special
    options and one equipped; the unequipped option has no HUD
    presence).
  - Gathering tool + kit state.
  - Level display (combat level, weapon-style level).
  - Gold; ore/wood counts.
  - Floor number **and biome context** (new at full scope: in a
    100-floor descent, which biome you are in is HUD information).
  - Shrine buff icon + timer; equipped food + stack.
  - Low-HP red border glow.
  - Boss/guardian/Gate Master HP bar — **only while engaged**.
  - Interact prompt: **glyph + verb on a dark plate**.
  - Minimap with the marker taxonomy: **shape primary, colour
    secondary — colour-blind safe**.
- **Cooldowns are glanceable sweeps.** A cooldown the player cannot
  read at a glance fails this law, whatever it looks like zoomed
  in.
- **Danger read:** the composition carries a danger indication
  comparing the floor's threat to the player's combat level (the
  demo's danger gem); the read is part of the element law, its
  rendering is composition.

## The iron card is a starting composition — not a lock

Decided (Vira, 2026-12-07, flow/UI talk-through):

- The **iron card** (the demo's metal-chain card composition) is
  the **primary starting composition** — the DD UI-art pass
  produces art against it, so art is not wasted on two candidate
  layouts.
- **The composition is NOT a locked design. It can and should be
  improved when the HUD is built.** What is law is the element list
  and the bans above and below; the card is a starting point that
  implementation is expected to better, and no one has to defend it
  as settled. Improvements land by amending this section, with the
  element law unchanged.

## Bag fullness, as amended

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **No persistent bag-fullness indicator.** An indicator may exist
  that **remains hidden until the bag is full and appears only
  then**.
- This **amends** the demo's absolute ban ("no bag-fullness
  indicator, ever"): the ban survives against a permanent indicator
  and is lifted for the appears-only-when-full case. Recorded as an
  amendment so neither version is mistaken for current law.

## Settled: the mechanical rule for UI art and strings

Decided (Vira, 2026-12-07, flow/UI talk-through): every menu scene
consumes **DepthDriver-exported UI art** (`design/content/ui-art.md`)
and **LocService strings** (`design/systems/localization.md`) — **no
literal strings, no ad-hoc art paths in any menu scene**. The
skeleton's spaces already follow this; the rule is stated here so no
later screen quietly opts out.

## Still open

- **When the Abilities page may be opened mid-run** — freely, only
  out of combat, or only at set points — is **not yet specified**
  (the equip rule and its cooldown binding are settled in combat;
  availability is not). Flagged for Vira; nothing here assumes an
  answer.
- **Large-map modes — a build-time check, flagged.** The demo's map
  behaviour carries (reveal fog, marker taxonomy, zoom modes,
  look-mode interplay), but its modal surface is large (map states
  × zoom modes × look mode). The modes are **re-verified at build
  time** against playtest use rather than shipped all by default;
  if players use one path, this doc is amended to cut the others.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling: a lot of the demo's per-unit UI residue will be driven by DepthDriver; the remainder is parked for a dedicated workshop at implementation time. The boundary is not itemized; it is drawn when the work happens.

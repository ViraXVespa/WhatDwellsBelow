# Character creation and customization

Status: not started.

The character creation/customization flow. This is a **from-scratch
design**: the demo had no creation flow — its "character selection"
was one binary pick (male/female), made on first load, re-pickable at
the Floor Crystal, and switchable from Settings. None of that is a
flow to port. Settled stance (Vira): this flow exists in the full
game and **doubles as the testbed for DepthDriver's
paperdoll/customization system** — it is where that system's in-game
implementation is exercised and verified, as Phase 9 of the
DD-integration roadmap (`protocol/dd-integration-roadmap.md`), the
capstone, deliberately last. Codemap row: CM-ui-character-creation
(the skeleton's placeholder creator scene is CM-ui-spaces).

## Settled: parity is law

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The creator may only offer what the pipeline can fully
  support.** Every option on every axis needs **complete art and
  audio parity** — full animation sets, full voice sets, nothing
  optional, derivative, or second-class. This generalizes the demo's
  male/female parity rule to the whole paperdoll system, and it is
  a **constraint on scope**: parity is what decides how many axes
  the creator may have, not the other way round.
- **Silhouette-honest collision carries:** body bounds follow the
  assembled paperdoll silhouette. Customization makes silhouettes
  variable, which is exactly when games quietly revert to a fixed
  cylinder — this doc forbids that in advance.
- **The locked demo characters are restyled to the fidelity
  lock (Vira, 2026-12-07):** the demo's locked female/male
  character designs carry into the new game, restyled to match
  the generic fidelity reference (see the fidelity lock in
  `design/content/content-pipeline.md`) **as closely as
  possible**, with whatever tweaks are required to make them
  fit the fidelity level that reference establishes. Their
  designs are the starting point — recognizably the same
  characters at the new fidelity, not new characters.
- **The female character's established traits are preserved
  (Vira, 2026-12-07, standing instruction for the
  checklist/generation phase):** the demo's female character
  is **the most established character in the game**. Through
  the fidelity-lock restyle above and all later DepthDriver
  generation work, her feminine figure, her movement, and
  her booty are established traits to **preserve** — not
  details for the restyle or for generation to flatten or
  lose. This stands as a check on that work: the generation
  checklist's entries for her must carry it when the
  checklist is built (M.3 in the content migration +
  generation-checklist phase,
  `protocol/dd-integration-roadmap.md`).

## Settled: few axes, fully realized

Decided (Vira, 2026-12-07, flow/UI talk-through):

- The creator offers **few axes, fully realized**:
  - **Body type.**
  - **A small set of layered appearance axes** — hair, face,
    colours/outfit pieces — each an axis of **DepthDriver
    subjects** (the paperdoll system's layers and variants).
  - **A name** (see *Name entry*).
  - **The starting weapon configuration** (settled below).
- **Any axis DepthDriver cannot yet produce is a named later
  addition, not a designed-but-unfeedable option.** Later additions
  enter this doc by amendment when the pipeline can produce them
  with full parity — the known first candidate is voice selection,
  whose cost conversation belongs to the audio doc (see the
  cross-doc flag below). The binary-only scope of the demo is
  **not** the ceiling; it was the demo's entire customization, and
  treating it as the design target would waste the paperdoll system
  this flow exists to test.

## Settled: the starting weapon is picked in this flow

Decided (Vira, 2026-12-07, combat talk-through): the player picks
their **starting weapon configuration** as part of this
creation/customization flow — three two-handed options (great axe,
greatstaff, longbow) and three one-hand combos (sword and shield,
wand and tome, shortbow and quiver). The configurations themselves
are settled in `design/systems/combat.md`; this doc owns how the
pick is presented and made as part of creating a character.

Decided (Vira, 2026-12-07, flow/UI talk-through): **creation ends by
confirming the starting configuration.** The demo put identity and
run loadout on one surface (the Floor Crystal); the full game
separates them — creation is per-character, once; loadout is
per-run — but the two moments stay connected: the configuration
confirmed here is the one the character first descends with, and
the hub's crystal surface (`design/ui/menus-and-hud.md`) is where
loadout is reviewed per run from then on. (Weapons change mid-run
per the combat decisions; only the gathering tool+kit locks
pre-run, per `design/systems/inventory-and-gear.md`.)

## Settled: the character record

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **A character record is a list of DepthDriver subject ids plus
  the chosen variant/tunable values — never baked art.** It
  persists in the character's campaign save
  (`design/systems/save.md`), and the assembled appearance is
  **always re-derived** from the export + the record.
- This is decision 6 applied (the subject-attachment rule,
  `design/architecture.md` §3): tunables live with the DD subject
  record; the *choices among* them are game-side save data. Saves
  stay small, art updates never strand a character, and the
  re-derivation is precisely the round-trip the testbed exists to
  prove (below).

## Settled: one flow family — title → characters → creator

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **Create / select / delete character is one flow family** with
  creation: title → characters → creator. Each character has its
  own campaign (one profile, multiple characters —
  `design/systems/save.md`, which owns deletion semantics; this doc
  owns the flow, not the semantics).
- **The first-run flow is title → create character** — a real flow,
  not a gate. The demo's **first-load forced binary pick is ditched
  by name**: nothing blocks the title screen demanding a choice
  before the player knows what a character is.
- The roster also has a home in the hub (the character
  roster/creation surface in `design/world/hub.md`); the two entry
  points open the same family.

## Settled: post-creation changes happen at a hub surface only

Decided (Vira, 2026-12-07, flow/UI talk-through):

- Appearance may change after creation **only at a deliberate hub
  surface** (a mirror/guild service in Vylenheim), which **reuses
  the creator's assembly UI in an edit mode**. Its fiction is the
  hub doc's to settle; the surface's existence and its reuse of
  this flow are settled here.
- **The starting weapon is not re-decided there** — weapons change
  through normal gear play, not at the mirror.
- **Character type as a settings toggle is ditched by name.** The
  demo's Pause → Settings → Gameplay body switch is incompatible
  with persistent characters and must not be re-added out of habit
  (`design/ui/menus-and-hud.md` records the same ditch from the
  Settings side).

## Settled: name entry

Decided (Vira, 2026-12-07, flow/UI talk-through):

- On Xbox, name entry uses the **platform's on-screen keyboard**.
- **Typing is skippable:** a generated/suggested delver-names
  fallback is always offered, so no player is blocked on a keyboard
  to start playing. (The demo never faced this — it had no names at
  all.)

## Settled: the preview is a real scene

Decided (Vira, 2026-12-07, flow/UI talk-through): the creator's
preview is an **authored scene** — a lit, in-world presentation of
the assembled character (the hub's world, the demo's
transfer/wake-up theatre language), not a flat UI doll pasted on a
panel. Menus are authored scenes at full scope (§12); the creator
is where that buys the most.

## Settled: the testbed acceptance checklist

Decided (Vira, 2026-12-07, flow/UI talk-through). "Testbed" has a
done-state: the Phase 9 build of this flow is verified against this
exercise matrix. Each row must be provable **in-game, through this
flow** — a capability the creator cannot exercise is a gap, not a
pass.

| DD paperdoll capability | Proven by |
|---|---|
| Layer ordering | Assembling a character whose layers must stack in the system's order, in the preview and in-game |
| Variant swapping | Changing a variant on an axis and seeing the assembled character update everywhere it appears |
| Per-subject tunable application | A chosen tunable value from the record visibly applied on the derived appearance |
| Export round-trip | A chosen configuration saved as a record, re-derived from the export + record alone, identical |

- **Feedback loop:** gaps found here go back to DepthDriver through
  the DD-integration roadmap's existing mechanism — the item's
  **Feedback** field records the friction/gap, filed as DD issues
  and fixed via DD's own PR process (the co-ownership split). There
  is **no creation-specific channel**, and none may be invented.

## Cross-doc flag (not decided here)

- **Voice/audio parity cost as axes multiply** is the audio doc's
  conversation (`design/content/audio.md`). The demo required full
  voice-over sets per character type; if body/voice axes multiply,
  parity law (above) makes that cost real. Flagged here as a
  dependency — the axes this doc may offer are bounded by what
  audio can hold parity on, and that bound is settled there, not
  assumed here.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14), a split ruling for the UI and menus area: a lot of the demo's per-unit UI residue will be driven by DepthDriver; the remainder is parked for a dedicated workshop at implementation time. The boundary is not itemized; it is drawn when the work happens.

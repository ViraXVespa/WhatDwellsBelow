# Save

Status: not started.

Saving for a full campaign (codemap row: CM-systems-save): how
saves are structured, what they
hold, how they survive version changes, and how playtest fixtures
and the Xbox platform shape them. The data homes and store rules
this doc works under are settled in
`design/systems/data-model.md` — domain stores hold runtime and
save state, one store per domain, each owned by its domain's
service. This doc owns the save shape those stores are persisted
in: the profile and campaign structure, run persistence,
migration, fixtures, and platform placement.

Settled stance carried from the stub: the demo's save-store
**pattern carries over** — its clean internal split is the other
half of the domain-store pattern the data-model doc settles — and
the decisions below are the campaign and slot rework built on it.

## Settled: structure — one profile, multiple characters

Decided (Vira, 2026-12-07, save talk-through):

- There is **one profile**. Under it, the player has **multiple
  characters, each with its own campaign**.
- The demo's single live slot is what this grows from: one slot
  holding one delver becomes a profile holding many characters,
  each campaign a full playthrough's state for one character.
- The three data scopes the data-model doc fixes — **profile**
  data, **character** data, and **run** data — map onto this
  structure directly: the profile is the player's container, a
  character record identifies a character and its choices, and
  the character's campaign is its domain stores (which hold its
  progression and, per the run-persistence decision below, its
  resumable run).

## Settled: what the profile holds

Decided (Vira, 2026-12-07, save talk-through):

- The profile holds **settings** and **anything shared between
  characters**.
- **As of now, nothing is shared between characters.** Every
  piece of progression, gear, and campaign state is
  per-character. That is the current design, stated plainly so
  no system assumes a shared pool that does not exist.
- That will **probably change**: when a system is designed that
  is genuinely shared between characters, its shared state lives
  at the profile level. The profile is the designated home for
  shared things when they arrive — a system introducing shared
  state says so in its own doc and places that state here, under
  the data-model doc's rules for introducing new data.
  Cross-run growth's shape is `design/systems/meta-progression.md`'s
  question; this doc fixes only where shared state would live.

## Settled: run state persists

Decided (Vira, 2026-12-07, save talk-through):

- **Quitting mid-run resumes the run where the player left it.**
  A run in progress is part of what a campaign saves, not
  something abandoned at quit.
- The campaign save therefore carries a **resumable run state**:
  the floor's generation state, the player's state, and the run
  inventory — enough to rebuild the run in progress exactly as
  it was left.
- This is **new over the demo**, which never persisted a run in
  progress: the demo saved the banked state around runs, and a
  run existed only while it was being played. The full game's
  save shape is designed for the resumable run from the start;
  how the generation state is represented inside it is
  implementation's detail under this requirement, not a
  different decision.

## Settled: the store pattern carries

Carried with the structure above (the stub's settled stance, and
`design/systems/data-model.md`):

- **State is split by domain, one store per domain**, each store
  owned by its domain's service and reached through that
  service's seam. The save system persists the stores; it does
  not merge them into one global state object, and there is no
  global save blob the stores all hang off.
- The demo save store's **clean internal split** — the separation
  between the store's mechanics, its data shapes, and its
  defaults — carries as the shape each store is built in.
- The **save-format version stays distinct from the game
  version**, as in the demo: a store's schema version says what
  shape its data is in; the game version is a release label. The
  demo's practice of remembering the last game version the
  player saw, for the title screen's what's-new overlay, carries
  as demo practice on the profile's settings side — it is not a
  save-format signal and is never used as one.

## Settled: versioning and migration — the robust scheme

Decided (Vira, 2026-12-07, save talk-through): Vira picked the
**full robust scheme** over formalizing the demo's approach
(a format version plus per-key defaults). The demo's approach
handles additive changes and nothing else — a renamed or
re-purposed key would silently produce wrong values. The scheme
below is what replaces it:

- **Per-store schema versions.** Each domain store's persisted
  shape versions on its own (the data-model doc's domain split
  makes this possible); no migration ever has to move every
  domain at once.
- **Migration steps are append-only.** Each version bump of a
  store is **one small, pure transform** from that version to
  the next. A step is **never edited after it ships**; a fix is
  a new step, not a rewrite of history. An old save walks the
  chain of steps from its version to the current one.
- **Golden saves.** A fixture save from **every shipped version**
  lives in the repo. CI loads each golden save, migrates it to
  current, and validates the result — a migration that breaks an
  old save fails CI before it can ship.
- **Validate after migrate, commit only on success.** Migration
  runs **on a copy**; the migrated result is **schema-validated**
  (the data-model doc's JSON Schema discipline), and only a
  valid result is committed. A failed migration leaves the
  on-disk save untouched.
- **Atomic writes.** A save is written to a temporary file and
  **renamed into place**, so a crash mid-write can never corrupt
  the real save.
- **Checksums and rotating backups.** Each save carries a
  checksum, and backups **rotate** — more than the demo's single
  backup. The demo's discipline carries as the floor of this:
  a primary save and a backup of the last successfully loaded
  save, with **automatic fallback** to the backup when the
  primary is missing, corrupted, or fails to parse.
- **Unknown keys are preserved** through migration. A migration
  step transforms the keys it knows; data it does not recognize
  is carried through untouched, not dropped.
- **A minimum-supported-version floor.** Below the floor, the
  game **refuses plainly** — it tells the player the save is
  from an unsupported version — rather than migrating garbage
  into a broken campaign. The floor's existence is settled
  here; its value is a release-time call (see Open questions).
- **Per-key defaults remain the tool for purely additive
  changes.** When a newer save shape only adds keys, a missing
  key takes its default, as in the demo — defaults are the right
  mechanism in their proper place, inside the scheme above, not
  a substitute for it.

## Settled: playtest profiles carry

Decided (Vira, 2026-12-07, save talk-through), carrying the
demo's pattern (save-tech design family, demo reference below):

- The demo's three isolated fixtures carry into the full game:
  a **fresh** profile (repeatedly cleared), a **progressed**
  profile (a fixed, resettable progressed state), and a
  **persistent campaign** profile (created once, then loaded and
  continued, never wiped by the fixture system).
- Fixtures **never interact with the player's saves**: they are
  isolated from the profile and its characters, and they follow
  the **same backup discipline** as real saves.
- Without a web target, fixtures are **plain save files in an
  isolated location**, living **with the playtester in the game's
  non-shipping area** (the playtester's placement is settled in
  the repo's agent protocol and `design/systems/state-packets.md`'s
  contract is what it consumes). Fixtures are data in the stores'
  own shapes, selected as profiles — per the data-model doc, not
  a parallel fixture format.
- The **progressed fixture is defined against the full game's
  systems as they are built**: what "progressed" means grows
  with the systems it has to exercise, under this same shape.

## Settled: the Xbox shape

Decided (Vira, 2026-12-07, save talk-through) — the shape, with
platform specifics deliberately not invented:

- Saves live in the **signed-in Xbox profile's storage
  container**. A different Xbox user is a **wholly separate save
  set**: the profile, its characters, and their campaigns in
  this doc's structure are per Xbox user, inside that user's
  container.
- **Cloud sync is the platform's job, never the game's.** The
  game does not build, supplement, or second-guess its own sync;
  it writes saves in the container and the platform moves them.
- The settled discipline above — per-store versions, migration,
  atomic writes, checksums, rotating backups — **operates inside
  that container**, unchanged. The platform decides where the
  container lives and how it syncs; the save shape inside it is
  this doc's.
- The **specifics** of the platform's requirements — container
  quotas, connected-storage behaviour, certification
  expectations — are **flagged for verification against Xbox's
  actual requirements at certification prep**. They are not
  designed from assumption here, and nothing in this doc depends
  on a guessed value.

## Open questions

- **The minimum-supported-version floor's value** — which shipped
  version becomes the floor is a release-time call, made
  deliberately when the first release ships and revisited
  deliberately after, not a number this doc fixes in advance.
- **Whether anything becomes shared between characters** — the
  profile is the designated home if it does (settled above);
  whether it happens, and what it is, belongs to the docs that
  introduce shared systems — cross-run growth's shape is
  `design/systems/meta-progression.md`'s open question.
- **Xbox certification specifics** — flagged for verification at
  certification prep (above), not open design: the shape is
  settled, the platform's numbers are to be confirmed against
  the platform's own requirements when that work comes.

## Demo reference

The demo's save-tech design family — its persistence doc
(primary + backup with automatic fallback, per-key defaults for
missing settings, the save-format version kept distinct from the
game version, and the isolated fresh / progressed / campaign
playtest saves) and the save store itself: the pattern source
this doc grows from, to be re-checked piece by piece as it is
ported.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the demo's save persistence and runtime specifics are reference material for this system's implementation — used for reference, with improvement planned across the board at implementation time. This is not a port: nothing in the demo's save design binds this doc.

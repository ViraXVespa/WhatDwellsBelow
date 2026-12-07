# Data model

Status: foundation — written 2026-12-07 from settled decisions. Where
a choice is still Vira's, it is named as an open question, not
answered.

This doc owns the cross-cutting data layer: **where every kind of
data in the game lives, what shape it has, and how it is looked up.**
System docs own their own systems' data in detail; this doc owns the
placement rules and the shared shapes they all work under. The rules
themselves are settled in `design/architecture.md` §2 (content), §3
(data placement), and §7 (localization); this doc is those rules
worked out into a model.

## The three homes

Every piece of data in the game lives in exactly one of three homes:

| Home | What lives there | Who authors it |
|---|---|---|
| **DepthDriver subject records** | Everything tied to a DepthDriver subject: the subject's content and its subject-related tunables. | DepthDriver, tuned through `dd` calls. Reaches this repo only through the export. |
| **Game-repo data files** | Gamewide data, and game-side data about subjects that is not subject-attached: per-subject data files and named gamewide data sets, all under schema, plus the string data. | This repo, as data files — never as code. |
| **Domain stores** | Runtime and save state: what the player has, has done, and is carrying. | The game itself, at runtime; persisted by the save system. |

Content is not a fourth home: art and the content built on it enter
only through DepthDriver's export (see "Content: stored vs
consumed" below). A piece of data whose home is unclear is placed by
the attachment test in the next section, and the doc that introduces
it names the home and the reason.

## Settled: the subject-attachment rule (decision 6)

Decided (Vira, 2026-12-07). The dividing line is **subject
attachment**, not data kind:

- **Subject-related tunables live in DepthDriver**, with the
  subject's record. DepthDriver is the one-stop location for
  everything about its subjects; tuning a subject is a `dd` call,
  not a repo hop.
- **Gamewide data, and anything not tied to a specific subject,
  lives in this repo** — as per-subject data files with a schema and
  a lookup, never as giant code-as-data tables of the kind the
  demo's balance schemas became.

Applied to a subject the game also has opinions about, the split
looks like this:

- The subject's **DepthDriver record** carries the subject itself
  and the tunables that belong to the subject.
- The subject's **game-side data file** carries what the game
  attaches to that subject from its own side — the bindings and
  facts that belong to game systems, not to the subject. Which
  fields those are is decided by the system doc that introduces
  them, under this rule.
- The two sides are joined by the **subject's identity**: the same
  subject id names the record in DepthDriver and the data file in
  this repo. Neither side duplicates the other's data. If a field
  could live in either, the attachment test decides: is it about
  the subject, or about the game?

## Settled: the per-subject data file layer

The game-repo side of the split is a designed layer, not a pile of
files:

- **One file per subject.** A subject's game-side data lives in its
  own file, keyed by subject id. Gamewide data that attaches to no
  subject lives in **named data sets** under the same discipline:
  a declared schema, and access through the same lookup.
- **Every data kind has a declared schema**: its fields, their
  types, which are required, and what values are allowed. A file
  that fails its schema is invalid data — validation catches it in
  the prove gates before it can ship, not at runtime in front of a
  player. A schema is versioned; changing a schema names how
  existing files move to the new version.
- **Lookup is a single seam.** Systems ask the lookup for a
  subject's game-side data by subject id (codemap row:
  CM-systems-data-model) and receive schema-validated data. No
  system scans the data files itself, embeds a copy of a table, or
  reads a file by an ad-hoc path. A subject with no game-side file
  is a normal answer from the lookup, not an error — most subjects
  may not need one.
- **Data files are data, not code.** The demo kept balance in giant
  GDScript tables; that pattern is explicitly not inherited
  (`design/architecture.md` §3). Files in this layer are plain data
  that both the game and the tooling can read, diff cleanly in
  version control, and validate mechanically. The format pick is
  settled under "Serialization" below.

## Settled: serialization — JSON under JSON Schema

Picked at implementation time (2026-12-07, roadmap item 2.2),
under the constraints this doc settled — plain data, diffable in
version control, mechanically validatable against a schema,
readable by both the game and the Python tooling:

- **Format: JSON**, one file per subject and one per named set.
  The game reads it with its built-in JSON parser; the tooling
  reads it with Python's.
- **Schemas: JSON Schema** (draft 2020-12), one per data kind,
  stored beside the data they govern. Each file carries the
  `schema_version` it is written against; changing a schema bumps
  its version, and the new version's schema description names how
  existing files move to it.
- **Validation runs on both sides of the same rules:** the Python
  validator is the mechanical prove gate in tests and review; the
  game enforces a mirror of the schemas at load and reports
  violations through the boot smoke's `data_problems` count, so a
  bad file fails the boot check rather than surfacing mid-game.

## Settled: content — what the game stores vs what it consumes

Decided (Vira, 2026-12-06, decision 1; `design/architecture.md` §2):

- **DepthDriver's export is the only content source.** There is no
  second content pipeline and no bridge format; the bridge format
  is retired. No art is referenced by ad-hoc paths.
- What this repo **stores** is its own authored data: the per-subject
  data files and named sets above, the string data below, and —
  at runtime — save data. What it **consumes** is the export: a
  build/run-time input produced by DepthDriver, never edited,
  patched, or supplemented from inside this repo.
- A **single reader** consumes the export (codemap row:
  CM-content); the contract it reads is designed in
  `design/content/content-pipeline.md`. The join between exported
  content and this repo's data happens at that reader and at the
  lookup: an exported subject and its game-side data file meet by
  subject id, and no system assembles that join privately.
- The boundary rule for anything new: if it is **content**, it
  arrives through the export; if it is **data about** content or
  about the game, it follows the homes above.

## Settled: save and progression data — the domain-split stores

The demo's organizational pattern carries over; the demo audit
called the domain-split progress stores a genuine organizational
win, and the save store's clean internal split is the other half of
the pattern. The full game's state is shaped by it:

- **State is split by domain, one store per domain.** The demo's
  splits (combat, forge, gear, quest) are the starting roster. Each
  new system with persistent state gets its own store under the
  same split — the Skills store is the settled example: Crafting's
  one progression lives in a single store, per
  `design/systems/progression.md`. The full roster of stores is
  owned by `design/systems/progression.md` and
  `design/systems/save.md`; this doc fixes the rule, not the
  roster.
- **A store is owned by its domain's service.** Other systems reach
  a store's data through the owning service's seam, never by
  reaching into the store — the store split and the no-state-hub
  rule (`design/architecture.md` §1) are the same discipline seen
  from two sides. There is no global state object the stores all
  hang off.
- **Meta progression is deliberately separate.** Cross-run growth
  is its own system and its own store, designed in
  `design/systems/meta-progression.md` — it is not a section of
  the per-run stores, and the two do not blur.
- **Playtest profiles are the same shapes.** The demo's save system
  doubled as its playtest fixture system (fresh / progressed /
  campaign profiles). That carries: fixtures are data in the
  stores' own shapes, selected as profiles — not a parallel fixture
  format. Slot, campaign, and platform specifics are
  `design/systems/save.md`'s to design.
- Because the split is by domain, **each store's persisted shape
  can version on its own**; how saves migrate between game
  versions is save's question (below), but no migration ever has
  to move every domain at once.

## Settled: string data — localization is a data shape

Decided (Vira, 2026-12-07; `design/architecture.md` §7):

- **No player-visible string lives in code.** Every string the
  player can read is string data, looked up by key. This is what
  makes the translation pipeline possible at all.
- **Shape:** each string has a **stable key** that never changes
  once shipped; its text is stored **per language**, keyed
  identically across languages. String data is grouped by area
  (mirroring the domain discipline above) into schema'd data
  files under the same validation discipline as the rest of the
  game-repo layer: a key is either present in a language's set or
  visibly absent, never silently duplicated with different text.
- **Lookup** is by key, through the localization service — the
  standalone leaf the architecture names as the starting shape —
  and callers ask for a key, never for a language's file.
- **The starter language list is settled:** Spanish, French,
  German, Brazilian Portuguese, Japanese, Simplified Chinese,
  Korean, Russian, and Swedish. The source-language set is the
  authored set; the **automated translation pipeline** produces
  the other sets over the same keys — source strings out,
  translated sets in. Adding a language later is a new set over
  the existing keys: a pipeline run, not a redesign and not a code
  change.
- The pipeline's end-to-end design, and how partial or unreviewed
  translations are handled at ship time, are
  `design/systems/localization.md`'s to answer.
- **Subject-attached text** — a subject's name, description, and
  dialogue are string data whose keys are derived from the
  subject's identity (`subject.<subject-id>.<field-path>`); the
  source wording is authored with the subject in DepthDriver
  and ingested from the export into the source table, which
  stays the only place display text is read from. The junction
  is settled between `design/content/content-pipeline.md` and
  `design/systems/localization.md` (roadmap item 2.3).

## Settled: character and player data, at the structural level

The character creation/customization flow is designed in
`design/ui/character-creation.md`; this doc fixes only how its
data is shaped:

- A **character record** holds the character's identity and
  choices: the customization choices made in the creation flow,
  and the **starting weapon configuration pick** (settled
  2026-12-07: one of the six starting configurations in
  `design/systems/combat.md`).
- Customization choices are represented **as DepthDriver
  subjects** (the creation flow is the paperdoll testbed,
  `design/architecture.md` §5): the character record stores the
  choices and the subject ids they refer to — never copies of the
  content itself. What renders the character arrives through the
  export like all content; what the player chose is game data.
- Character data sits in **three scopes**, kept distinct:
  **profile** data (the player: settings, profile and playtest-
  profile selection), **character** data (a created character:
  identity, choices, and its links into the domain stores), and
  **run** data (per-run state, which lives in the domain stores,
  not in the character record). Which store holds a character's
  progression is the domain stores' business; the character record
  identifies the character, it does not swallow its state.

## Rules for introducing new data

Any doc or system that introduces a piece of data answers, in its
own doc:

1. **Which home, and why** — DepthDriver record, per-subject file,
   named gamewide set, string data, or a domain store — placed by
   the attachment test.
2. **What schema** — fields, types, required vs optional, allowed
   values; and its schema version.
3. **What lookup** — how a system asks for it, through the single
   seams above, citing the codemap row.

And the standing prohibitions: no code-as-data tables, no
player-visible strings in code, no content outside the export, no
persistent state outside a domain store.

## Open questions

These are Vira's to decide, or are owned by the doc named — this
doc does not answer them by assumption:

- **Economy specifics** — currencies, vendors, and sinks are
  unmade design (`design/systems/economy.md`). This doc only
  guarantees a currency's numbers will live in a domain store and
  its tuning data in the game-repo layer, wherever economy puts
  them.
- **The rarity ladder above blue** — its shape and values are
  Vira's call (`design/systems/inventory-and-gear.md`); gear data
  placement follows the attachment rule either way.
- **Meta progression's shape** — what persists cross-run is
  unmade (`design/systems/meta-progression.md`); only its
  separateness is settled here.
- **The serialization format** for the per-subject data files and
  string data: picked at implementation time (2026-12-07) —
  JSON under JSON Schema, settled above under this doc's
  constraints.
- **Save versioning and migration specifics** — which save data is
  versioned and how saves migrate between game versions is
  `design/systems/save.md`'s question; the domain split above is
  the shape it will answer within.

## Demo reference

The demo's data layer: the domain-split progress stores and the
save store (the patterns carried), and the giant code-as-data
balance schemas (the pattern deliberately not carried).

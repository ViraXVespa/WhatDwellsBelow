# DepthDriver integration — the content pipeline

Status: not started.

How the game and DepthDriver meet: what flows between them, on what
terms, and what happens when it doesn't. Settled stance (Vira):
**DepthDriver's export is the only content source**, a single reader
consumes it, and the integration is designed so the demo's failure
mode — three content pipelines coexisting, only the legacy one ever
carrying content, DepthDriver configured but never used — cannot
recur. The architecture rules this doc builds on are in
`design/architecture.md` §2, §3, §5, and §11.

## Settled: the export is the only content source

Decided (Vira, 2026-12-06, audit decision 1; `design/architecture.md`
§2):

- All game content — art and the content built on it — enters this
  repo through **DepthDriver's export**, and through nothing else.
  There is no second content pipeline and no bridge format; the
  demo's unified-pipeline bridge is retired and is not rebuilt here.
- **A single reader consumes the export** (codemap row:
  CM-content). Systems ask the reader for content; no system reads
  export files directly, and no art is referenced by ad-hoc paths
  the way the demo's shipped sprites were.
- A content need DepthDriver cannot yet meet is a **DepthDriver
  gap**, raised as DepthDriver feedback through DepthDriver's own
  process (see the coupling rules below). It is never a reason to
  start a side pipeline, hand-place an asset, or add a fallback
  path in the game. That discipline is the point: in the demo,
  every workaround became a pipeline, and the pipelines are why
  the configured one carried nothing.

## Settled: the consumption contract

What an export is, and how the game takes it in:

- **An export is a versioned handoff of subjects.** For each
  subject it carries the subject's identity and type, its
  generated assets, and the subject-record data the game needs at
  runtime — including the subject's tunables, exported as data
  (see subject attachment, below). Each of the export's documents
  carries its own schema/version identification, which the reader
  checks before consuming anything (see the export contract,
  below).
- **The contract's starting point is the demo's declared
  configuration**: 15 content types (character, customization,
  npc, enemy, sub-boss, boss, equipment, item, projectile,
  decoration, resource, ui, biome, building, vfx), per-type style
  locks, and an export targeted at the game's engine and tree.
  The full game starts from the demo's list as-is (decided,
  Vira, 2026-12-07). The list is a starting point, not a
  permanent commitment: types can be added or dropped later, by
  decision, as the game's needs settle.
- **DepthDriver is an authoring-time tool, not a runtime
  dependency.** The game at runtime reads only the ingested
  export in its own tree. Nothing in a running build reaches back
  into DepthDriver.

How content gets from DepthDriver into a build, step by step:

1. Subjects are authored and tuned in DepthDriver (the studio and
   the `dd` surface), where their records live.
2. An export is produced from DepthDriver and lands in this repo's
   tree at the contracted location, as part of a deliberate change
   to this repo — content arrives by decision, not by drift.
3. The single reader **validates the export before anything
   consumes it**: present, version-compatible, and complete (see
   the export contract, below).
4. Systems consume content through the reader only.
5. Builds are made from the ingested export in the tree; a build
   contains exactly the content the export carried.

## Settled: missing or invalid content fails loud

- If the export is **missing, stale, version-mismatched, or fails
  validation**, development stops on a plain-words error naming
  what is missing or mismatched. That is a content problem to fix
  at the source — in DepthDriver or in the export step — never
  something the game papers over.
- **There is no silent fallback**: no placeholder art standing in
  for a missing subject, no second pipeline to fall back to, no
  hardcoded path that bypasses the reader. A fallback would hide
  exactly the failures this integration exists to surface, and in
  the demo the fallbacks became the real pipeline.
- **An incomplete export fails loud the same way** — and is
  reported as what it is. If the export's documents disagree with
  each other about which subjects the export contains, that is
  incompleteness, not corruption (see the export contract,
  below): the reader names it in plain words, and nothing is
  consumed from a partial export.

## Settled: the export contract

Decided (Vira, 2026-12-07, roadmap item 1.3 — specified jointly
with the DepthDriver side). The contract's DepthDriver-side home
is DepthDriver's `docs/EXPORT.md` together with its `schemas/`
files; this section states the same contract as the game's
requirement. The two statements are one contract: neither side
drifts from it silently (see "keeping the two in step", below).

### The three documents

An export is a folder of JSON documents — nothing else is part of
the contract:

- **`index.json`** — schema **`dd.export.index/1`**. One row per
  subject whose subject export has run: its id, type, name, and
  export stamp, sorted by id. A row promises the subject's
  document exists.
- **`<type>/<id>.json`** — schema **`dd.export/1`**, one subject
  document per indexed subject. It carries the subject's
  identity, its canvas and draw scale, exactly the sections its
  `areas` list names (no more, no fewer), and the lifted keys —
  `frames`, `sheets`, `paperdoll`, `rules`, `dialog`, `audio`,
  `stats` — always present, empty when nothing qualifies.
  Three more keys are optional: `views` — the subject's linked
  view set, present only when the subject declares one;
  `panels` — the subject's panel set, present only when a
  carried section declares a `panels` table (a story scene's
  panels): a list of rows `{id, picture}`, where `picture` is
  the file name of the panel's newest approved picture and is
  present only when such a picture exists — a panel framed as
  a character slot carries a `slot` object instead,
  `{name, x, y, scale, behind, front, mask}`, naming the slot
  and its placement and layers; and `bypassed`, present only
  when an export ran past redo flags at the exporter's
  explicit request. The reader ignores all three.
  Section contents and facet shapes are the type's own business,
  carried verbatim; this contract does not enumerate them.
- **`data.json`** — schema **`dd.data-export/1`**. Every subject
  in the store, exported or not, sorted by id, each with its
  facets and links — the record data the game needs at runtime.
  It carries no timestamps, so an unchanged store regenerates it
  identically. It also carries the game's authored story-state
  definitions under three top-level keys — **`flags`**,
  **`conditions`**, and **`relations`**: the progression flags,
  the named compound conditions, and the relation catalog,
  declared in the store's progression and relations catalogs and
  carried as declared. A condition's tree may include a `picked`
  leaf — `{picked: {subject, decision, option}}` (DD PR #326) —
  naming an authored dialogue decision on a subject and one of
  its options; the leaf holds when the game's records say the
  player picked that option at that decision. They are definitions only — which flags a
  playthrough has set, and which interactions its log holds, are
  save state and never appear in this document. All three keys
  are always present, as empty lists when the game declares
  none; the reader does not consume them today and tolerates
  them under the compatible-change rules below.

### Versioning

- **Each document versions independently.** The number in a
  document's schema string is that document's contract version.
- **Compatible changes stay within the version**: a new optional
  key at any level, a new lifted key, new content inside the
  carried-verbatim areas, and **new content types** (below). The
  reader-side rule that makes this work: **ignore keys you don't
  know**, everywhere.
- **Breaking changes bump the number** — removing or renaming a
  guaranteed key, changing a guaranteed key's kind or meaning,
  changing a file's name or place, dropping the sorting promise.
  A bump ships as a new schema string; a published version's
  meaning never changes underneath its readers. A document whose
  schema string is not exactly a version the reader supports
  refuses the whole export.
- **New content types arrive inside the existing documents** —
  new `type` values with that type's own sections and facets —
  and need no bump. A subject of a type the game does not consume
  is **validated like everything else, skipped in consumption,
  and named in the reader's report**: never a reason to refuse an
  export, never silently swallowed.

### Completeness: a gate, not corruption

The index and the data document are produced by different steps
at different moments, so between those moments they legitimately
name different subject sets. A **complete export** is one where
they agree — every subject in the data document also appears in
the index. (Whether the data document is *current* is the
producer's half of the gate, verified by DepthDriver's check
before the tree lands; the set agreement is the half the reader
can check, and it is exactly the check that catches a tree copied
or committed mid-work.)

So the reader keeps two failure kinds apart:

- **Corruption** — a document missing, unreadable, malformed,
  carrying the wrong schema identification, or breaking a
  guaranteed shape (a promised subject document absent, ids or
  types disagreeing, a guaranteed key missing or of the wrong
  kind). The export is broken; fix it at the source.
- **Incompleteness** — the index and the data document name
  different subject sets. The export is not broken, it is
  unfinished: it is reported in plain words as an **incomplete
  export**, never as corruption, and **nothing is consumed from
  it** — no partial reads. The fix is to land a complete export:
  export the subjects, regenerate the data export, and land the
  whole tree together.

### Keeping the two in step

There is no pin to move: the contract travels with the coupled
tree (above), and this game consumes the tree as it stands. A
DepthDriver-side contract change reaches this game as the
coupled tree **advances** to include it: the change that takes
the advance reviews this section against DepthDriver's export
doc and schemas, and updates the reader and its fixtures in the
same change if the contract moved. If the two statements of the
contract are ever found to disagree, that is a defect to fix in
whichever side drifted — never a discrepancy to code around.

## Settled: the coupling arrangement

Decided (Vira, 2026-12-06 / 2026-12-07; `design/architecture.md`
§2), and settled in its present form when the submodule
arrangement was superseded: there is no pin — a gitlink is a pin
in effect, and the pin is abolished.

- DepthDriver is a **coupled sibling checkout** of this repo: a
  live checkout beside this one, **editable in place** — in its
  own tree — so issues found in real use can be worked on where
  they are found (codemap row: CM-content-depthdriver).
- **The tree is the version.** No version is named anywhere and
  nothing is pinned: the coupled tree advances as DepthDriver's
  own work lands, this repo's hooks advance the checkout on
  every pull, and the tooling this repo consumes from it runs
  from that tree.
- **Fixes land upstream, through DepthDriver's own PR process.**
  An in-place edit is a working convenience, not a fork: the game
  repo never patches a vendored copy as a permanent state and
  never carries a local DepthDriver divergence. When a fix lands
  in DepthDriver, the coupled tree carries it here on its next
  advance.
- The same rule covers gaps, not just bugs: something the game
  needs DepthDriver to do is DepthDriver feedback (see the
  paperdoll testbed, below), not a silent game-side workaround.

## Settled: the store's readable history

Decided (2026-12-08, DD-surface audit finding F11 — the wiring
landed before the first subject, while it still costs nothing):

The game's store is the SQLite backend, so its records live in one
committed binary, `depthdriver/subjects.sqlite`. A binary's git
history says only "the store changed", so the readable history is
carried separately, by the mechanism DepthDriver's storage design
provides (DepthDriver `docs/STORAGE.md`, "The readable
changelog"): the backend keeps an append-only change record of
every save — subject records and marks alike — and the coupled
DepthDriver renders it as deterministic markdown in
`depthdriver/changelog/`, one file per month.

- **The binary is never reviewed directly.** A change that touches
  the store is reviewed through its rendered changelog diff.
- **Any change that lands a store change** — a subject authored or
  edited through DepthDriver, a marks change, a store migration —
  **regenerates the changelog in the same change** and commits the
  rendered files alongside the database:

  ```
  ~/.venvs/depthdriver/bin/dd data changelog --game .
  ```

- **Roll-up is occasional maintenance, not per-change:**
  `dd data changelog --roll-up` folds a finished year into its
  archive file once it is older than `[storage]
  changelog_keep_months` (default 12). The change record itself is
  never rolled up; only the rendering is.
- **Regeneration is deliberately manual.** DepthDriver offers an
  opt-in pre-commit hook (`dd data install-changelog-hook`) that
  regenerates and stages the changelog whenever a commit stages
  the database — but a hook lives in a clone's own `.git/hooks`,
  which no repo can carry, and it runs the clone owner's own
  Python environment. So the hook stays a per-clone convenience
  (the README's Setup section names it), and the discipline above
  — the command run as part of the change — is what this repo
  relies on.

## Settled: subject attachment at integration time

Decided (Vira, 2026-12-07, decision 6; `design/architecture.md`
§3). The dividing line is attachment — is a piece of data about a
DepthDriver subject, or about the game?

- **At authoring time**, everything about a subject — including
  its subject-related tunables — lives in the subject's
  DepthDriver record. Tuning a subject is a `dd` call against
  that record, not a repo hop into this repo.
- **What ships in the export** is the subject's assets plus the
  record data the game needs at runtime, tunables included,
  carried as exported data — so the runtime rule above holds and
  the game never queries DepthDriver live.
- **On the game side**, gamewide data and anything not tied to a
  specific subject lives in this repo as per-subject data files
  with a schema and a lookup — never as giant code-as-data tables.
  The doc that introduces a piece of data names which side it
  lands on and why.
- Per-system applications of this rule are decided where they
  belong: combat's data split, for example, is deferred to
  implementation in `design/systems/combat.md`, not settled here.

## Settled: subject-attached text — the text-key junction

Settled between this doc and `design/systems/localization.md`
(roadmap item 2.3, 2026-12-07). A subject's name, description,
and dialogue are player-visible, so they are string data under
the localization layer's law: no player-visible string lives
outside the string tables, and text is displayed only through
the one lookup door (codemap row: CM-systems-loc). But a
subject's text is also *about the subject* — authored with it in
DepthDriver under the subject-attachment rule above. The
junction is the seam where those two settled rules meet. This
section settles it from the export side; the localization doc
settles the string side of the same junction.

### Keys are derived, never authored

- Every player-visible text field of a subject is addressed by
  a **derived key**: `subject.<subject-id>.<field-path>` — the
  area segment `subject`, the subject's id verbatim, and the
  dotted path of the text field within the subject's record
  data. The key is a pure function of the subject's identity
  and its record's shape: nobody authors a key string anywhere,
  so no key can drift, be typo'd in one place only, or be
  claimed by two subjects.
- The key derives from the subject's **identity only**, not its
  type. Subject ids are unique across an export (the reader
  already treats a duplicate id as an export problem), and the
  id is the join everywhere else in the data model; a subject
  whose type is reclassified keeps its keys.
- **Field paths are stable** in the same way keys are: renaming
  a text field's path in a subject record is a breaking
  authoring change, equivalent to renaming a key, and is made
  by decision, not drift.
- The standard text fields are the ones the export already
  carries: the subject's **name** (`name`) and its **lore
  description** (`facets.lore.description`). An icon's label is
  the subject's `name` — icons are text-free art
  (`design/content/ui-art.md`); the words rendered beside an
  icon are the name string, looked up like any other. If a type
  ever needs a distinct short label, it is one more text field
  (`label`) on the record under the same derivation — a field
  addition, not a new mechanism.
- **Dialogue rides the same junction.** The story doc
  (`design/world/story-and-dialogue.md`) settles that trees
  hold keys and structure, never words. A dialogue tree is
  subject content whose lines are identified by line ids in
  the tree; each line's key is
  `subject.<subject-id>.dialog.<line-id>`, and its source text
  is a text entry of the speaking subject, like any other
  field. Branch structure never carries wording.

### What each side carries, and who is authoritative

- **At authoring time**, a subject's text is authored with the
  subject, in its DepthDriver record, in the source language —
  decision 6's one-stop rule: naming a subject or writing its
  lore is a `dd` act, not a repo hop into this repo's tables.
- **The export carries text entries**: for each subject, its
  text fields as field-path → source-language string pairs,
  riding the subject's record data — the data document of the
  settled export contract above (`dd.data-export/1`), which
  carries every subject's facets (codemap row: CM-content).
  The export does not carry translations, and it never carries
  key strings — keys are derived on both sides from the same
  rule. The contract pins the envelope these entries ride in;
  the junction fixes what they mean. Two shapes were considered and rejected: references
  only (keys with no source wording) would strand the source
  text game-side and break one-stop authoring; full
  per-language text in the export would duplicate the string
  layer and its pipeline inside the content source.
- **The string tables carry the words for every language**,
  including the source table's `subject.*` family — which is
  **ingested from the export, never hand-authored**. The
  namespace splits ownership mechanically: `subject.*` keys in
  the source table are export-owned; every other key is
  game-owned. Neither side hand-edits the other's family.
- **Authority.** The export is authoritative for *which*
  subject text exists (the set of derived keys) and for the
  source wording as authored with the subject. The string
  tables are authoritative for *what is displayed*, in every
  language including the source, once ingested. A running game
  displays text only from the tables, through the one door —
  there is no path that renders an export's raw text.
- **Disagreement** between an export text entry and the source
  table — a key missing on either side, or source wording that
  differs — means the ingest is stale or incomplete: a data
  problem (validation, below), fixed by re-running the ingest
  in a deliberate change, never by hand-editing either side
  into agreement.

### The ingest is the junction's moving part

What roadmap item 3.3 builds, fixed here so its work is an
implementation, not a design:

1. **When an export lands** (step 2 of the consumption
   contract above — a deliberate change to this repo), a
   game-side tooling step extracts every text entry from the
   ingested export and rewrites the source string table's
   `subject.*` family to match it exactly: new keys added,
   changed source wording updated, and keys no current export
   entry derives removed — orphan cleanup rides the same
   change, visible in its diff like any content landing.
2. **Non-source tables are not touched by the ingest.** The
   translation pipeline (roadmap item 3.2) covers `subject.*`
   keys like any other source keys; until a language's set
   covers them, the fallback chain reads them as English.
3. **At runtime there is no new machinery.** A system gets a
   subject from the reader; the reader names the subject's
   text keys — the derivation lives at the reader, so no
   system concatenates keys privately (the data model's rule
   that no system assembles the export/data join privately).
   The words themselves come only from the localization
   service, by key.
4. Game-side strings that take a subject's name as an argument
   (quest offer titles are the standing example) fill the
   argument by resolving the subject's `name` key through the
   same door — there is no second path to a subject's name.

### Validation at the junction

The junction is checked mechanically, as data problems in the
boot-counted sense — the same problems surface in the prove
gate over the tree and in the boot data check, following the
data layer's two-sided validation pattern:

- **Dangling subject text** — an export text entry whose
  derived key is absent from the source string table, or whose
  source-table value differs from the export's source string:
  the ingest is incomplete. A data problem, reported in plain
  words naming the subject and field.
- **Orphaned subject string** — a `subject.*` key in the
  source table that no current export entry derives: the
  subject (or the field) left, and its strings did not. A data
  problem. (The string layer's existing orphan rule — a key in
  a non-source table but not in the source table — is
  unchanged and covers the remaining direction.)
- **Per-language completeness is not a data problem.** A
  subject key absent from a non-source table is the pipeline's
  normal state and reads as English through the fallback
  chain. Coverage of subject strings is the translation
  pipeline's report, never a boot count — stated here so it is
  not later "fixed" into an error.
- **Key legality** — a subject id or field path that cannot
  form a legal key under the string layer's convention
  (lowercase dotted segments) makes the export invalid at the
  reader, in the same family as a duplicate subject id.

### Failure at the junction

The two halves keep their own settled failure modes, and the
junction adds none of its own. Export-side junction failures
(dangling text, orphaned strings, illegal keys) are data
problems: counted by the boot data check and caught by the
prove gate — development sees them in plain words before a
player does. Lookup-side, if a subject key nonetheless
resolves in no language at runtime, the localization layer's
settled terminal behaviour applies unchanged: the key itself
renders, visibly, and the miss is a counted data problem —
never a silent blank, never a crash, and never a fallback to
the export's raw text, which no code path reads for display.
A missing or invalid export wholesale remains the reader's
existing fail-loud stop, unchanged.

## Settled: the portable Godot testbed — the game's side

The portable Godot testbed (scenes and scripts for testing how
DepthDriver content is implemented in-game) is a **DepthDriver-side
deliverable**; this game is its **first consumer**
(`design/architecture.md` §11). What the game must provide, from
this side of the integration:

- The testbed's content is consumed **as delivered by
  DepthDriver** — not rewritten or forked game-side. Its
  delivery into the running project is by **copy or link, as a
  setup step** (decided, Vira, 2026-12-07): the testbed is not
  loaded from inside the coupled tree, whose tree the engine
  does not scan. A project setup step copies or links the
  testbed out of the coupled DepthDriver checkout into the game
  tree; the step runs at project setup and again whenever the
  coupled tree has advanced past the delivered copy, and
  the copy in the game tree is the one that runs — the game
  tree owns that copy. Refreshing it is re-running the step,
  never hand-editing the copy; changes to the testbed itself
  are DepthDriver-side, through DepthDriver's process.
- That copy/link step is not local to this game: it is part of
  **DepthDriver's own setup steps for Godot projects**
  generally. This integration places that requirement on
  DepthDriver's Godot-project setup, and it is recorded here so
  it is not lost; implementing it is DepthDriver-side work,
  through DepthDriver's own process.
- It runs against **real game content through the real path**:
  subjects loaded from the same export, by the same single
  reader, that the game itself uses. A test-only content path
  would prove nothing about the integration.
- Its job from the game's side is to make integration failures
  visible early and in isolation: exported subjects appearing and
  rendering correctly in-engine, customization and paperdoll
  layering working (see below), consumption problems surfacing
  before they reach systems work.
- What it finds splits by owner: a DepthDriver-side failure is
  DepthDriver feedback, fixed through DepthDriver's PR process;
  a game-side consumption failure is a bug in the reader, fixed
  here.

## Settled: character creation is the paperdoll testbed

The character creation/customization flow doubles as the testbed
for DepthDriver's paperdoll/customization system
(`design/architecture.md` §5). The flow itself is designed in
`design/ui/character-creation.md`; the integration requirements
from this side are:

- The flow **exercises DepthDriver's customization support
  in-game** — it is where that support is verified, not merely
  used. What the flow needs the support to do (layering,
  variants, per-subject tunables) is specified in the
  character-creation doc.
- Everything the flow shows comes through the same export and
  the same reader as all other content — including the settled
  starting-weapon pick, whose weapon subjects are ordinary
  exported subjects.
- **Gaps the flow exposes are DepthDriver feedback**, sent back
  through DepthDriver's process. The flow does not grow game-side
  workarounds that hide a paperdoll gap; a hidden gap would stay
  broken for every DepthDriver user, not just this game.

## Settled: the state-packet surface belongs to this integration

The game emits **machine-readable game-state packets** as a
designed surface of the game itself, and the local AI playtester
(which lives in this repo, in a separated non-shipping area)
consumes them and drives actual gameplay inputs
(`design/architecture.md` §4). The packet schema — contents,
cadence, versioning — is designed in
`design/systems/state-packets.md`. This doc fixes only the
surface's place in the integration:

- The packet surface is part of the **integration pass**, built
  alongside the first real content flow, not bolted on after the
  systems exist.
- It is a **contract**: versioned, and changed by decision, not
  drift — the same discipline as the export contract above.
- The playtester drives inputs through the game's normal input
  path; the packet surface does not come with a second,
  test-only way into the game.

## Dependency: the dungeon-generation retune happens here

The general dungeon-generation retune — DepthDriver tilesets in
place of the demo's one-complex scope, and **water with fishing
nodes** folded in — happens **at DepthDriver integration time**
(settled in `design/systems/dungeon-generation.md`, which owns the
retune itself). This doc records the dependency, not the design:

- The retune cannot start before the export contract and the
  single reader exist: generated floors consume tilesets through
  the same reader as everything else.
- It is sequenced with the integration pass, not scheduled as a
  standalone task before it.

## Settled: this integration is DepthDriver's field test

Decided (Vira, 2026-12-07):

- Setting up this repo **is** DepthDriver's thorough field test:
  whether DepthDriver serves its intended purpose gets answered
  by real content flowing into a real game, not by inspection.
- The **demo's art is the baseline**; the aim for the new game's
  content is a **more cohesive and polished** result than that
  baseline.
- **Fidelity references are created by Vira herself**, through
  the DepthDriver studio once it is live on her machine. They
  are the yardstick the field test is measured against — the
  fixed reference points for judging whether the integrated
  result is in fact more cohesive and polished than the demo's.
- **The generic fidelity lock (Vira, 2026-12-07):** ahead of
  the per-content studio references, Vira has provided one
  generic fidelity reference — a top-down pixel-art market
  scene (dense environment dressing, soft painterly shading,
  detailed props, muted natural palette). **The new game's art
  style generically matches this reference's level of graphical
  fidelity: it is the fidelity lock for the game's art** — the
  standing target every style lock and generated subject is
  judged against for fidelity level, distinct from the
  per-content references that pin specific subjects' looks.
  The reference image was held in the rebuild's goal files
  (`fidelity-reference-market.jpg` in the hub's goal workspace)
  until the store type pass (2026-12-07) ingested it as
  DepthDriver style-lock material: it now sits in the store's
  style references (`depthdriver/style/refs/`) and the
  game-wide style lock names it.
- The feedback loop is the coupling rule, applied generally:
  what the field test exposes — bugs, gaps, friction — goes back
  to DepthDriver through its own process. The field test only
  tests anything if its findings land there.

## Questions this doc must still answer

Open questions — Vira's to decide, or to be specified with the
DepthDriver side when the integration is built. Nothing here is
filled in by assumption:

- **Shipped-build behaviour on invalid content — ANSWERED
  (Vira, 2026-12-08): "It should crash and fail loudly."**
  Development fails loud (settled above), and a shipped build
  does the same: when its ingested content fails validation,
  the build crashes and fails loudly. No degraded-mode
  shipping, no silent content loss.
- **What the testbed ships.** Its contents are a DepthDriver-side
  design; this doc fixes what the game must provide it (above),
  not what it contains.

## Demo reference

The demo's DepthDriver configuration (15 declared types, authored
recipes, no subjects, no export), its unused bridge reader, and
its legacy media pipeline — the contract starting point, and the
cautionary tale this design exists to not repeat.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the demo's content-pipeline and media design documents are scrapped — superseded by DepthDriver, they die with the demo, and nothing in them ports. The pipeline design settled here stands.

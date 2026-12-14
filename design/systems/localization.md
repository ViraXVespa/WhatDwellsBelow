# Localization

Status: foundation — the string layer is live (written 2026-12-07
from settled decisions), and the translation pipeline designed
below is built (roadmap item 3.2). Where a choice is still Vira's,
it is named as an open question, not answered.

This doc owns how the game's text exists as data: the string-data
shape, the key convention, the language set, and how systems look
strings up. The placement rule it works under — string data is one
of the game-repo data homes, grouped by area under the same
validation discipline as the rest of that layer — is settled in
`design/systems/data-model.md`; the stance (multi-language from the
start, automated translation, no player-visible string in code) is
`design/architecture.md` §7.

## Settled: no player-visible string lives in code

Decided (Vira, 2026-12-07). Every string the player can read is
string data, looked up by key through the localization service
(codemap row: CM-systems-loc). Code holds keys, never text. This is
what makes the translation pipeline possible at all, and it is a
standing prohibition in the data model, not a style preference.

## Settled: the string-data format

The data model's serialization constraints are settled (plain data,
diffable in version control, mechanically validatable against a
declared shape, readable by both the game and the Python tooling);
the format itself was left as an implementation-time pick under
those constraints. For string data the pick is **JSON**, the shape
the skeleton scaffold established:

- **One table per language**, a flat JSON object mapping keys to
  strings — nothing nested, nothing else. Flat keeps diffs
  one-line-per-string and makes two tables mechanically comparable
  key by key.
- **The source language's table defines the key set.** A key is
  either present in a language's table or visibly absent from it;
  a key present in a non-source table but absent from the source
  table is an **orphan** — invalid data, caught by validation,
  never silently shipped. Translations carry keys; they never
  invent them.
- **Every value is a string.** A non-string value is invalid data.

## Settled: the key convention

- A key is **dot-namespaced by area**: lowercase segments joined
  with dots (`menu.new_game`, `character.title`). The first segment
  names the area the string belongs to, mirroring the domain
  discipline the data model groups string data by; deeper segments
  name the string within the area.
- A key is **stable**: once a key ships, it never changes and is
  never reused for different text. Wording changes edit the value,
  never the key.
- A key is **never the text**: no key is, or contains, the English
  (or any language's) wording. Keys name meaning, not copy — copy
  lives only in values.
- Keys are unique within a table by construction (a JSON object),
  and the prove-gate lint checks the raw files for duplicates the
  parser would otherwise collapse silently.

## Settled: the language registry and the starter set

The shipped languages are **data, not code**: a language registry
beside the tables names the source language and every shipped
language, by code. Adding a language later is a registry row plus
one more table in the same shape — a pipeline run and a data drop,
never a code change and never a redesign.

- **Source language: English.** The authored set; every other set
  is produced over its keys.
- **Starter set (decided, Vira 2026-12-07):** Spanish (`es`),
  French (`fr`), German (`de`), Brazilian Portuguese (`pt-BR`),
  Japanese (`ja`), Simplified Chinese (`zh-Hans`), Korean (`ko`),
  Russian (`ru`), and Swedish (`sv`).

## Settled: lookup and fallback

Lookup is **one door**: the localization service (CM-systems-loc).
Callers ask for a key in the active language; they never name a
language's file, never read a table themselves.

- **Fallback chain: active language → source language → fail
  loud.** A key absent from the active language's table resolves
  to the source string. That absence is the pipeline's normal
  state — a language the pipeline has not filled yet simply reads
  as English — and is *not* a data problem.
- **A key absent from the source table is broken data.** It is
  recorded as a data problem and counted by the boot data check,
  alongside the layer's other validation failures: a registered
  language with no table, a table that is not a flat
  string-to-string object, an orphan key, a malformed registry.
  At runtime the key itself renders, so the gap is visible in-game
  rather than silent — but the data check is where it is caught,
  not the player's screen.
- Selecting a language the registry does not name is likewise a
  data problem; lookups continue in the source language.

## Settled: subject-attached text — the string side of the junction

Settled with `design/content/content-pipeline.md` (roadmap
item 2.3, 2026-12-07); that doc owns the junction from the
export side — the derivation rule, what the export carries,
and the ingest. The string side:

- Subject text lives in the **`subject.*` key family**: keys
  derived from the subject's identity and record shape
  (`subject.<subject-id>.<field-path>`), computed — never
  authored as key strings anywhere.
- The source table's `subject.*` entries are **ingested from
  the DepthDriver export** when an export lands, and are
  export-owned: never hand-authored or hand-edited in this
  repo. Every other key is game-owned. The families are
  disjoint by namespace, so ownership never needs adjudicating.
- Once ingested, a subject string is an **ordinary string of
  this layer**: looked up through the one door, translated by
  the pipeline over the source keys, carried by the fallback
  chain. A subject key absent from a non-source table is the
  pipeline's normal state — it reads as English and is **not**
  a data problem; per-language completeness for subject
  strings is pipeline coverage (item 3.2), not a boot count.
- This layer's validation gains the junction's two checks
  (specified in the pipeline doc): a derived subject key
  missing from the source table — or holding different source
  wording than the export carries — is a **dangling** data
  problem; a `subject.*` key in the source table that no
  current export entry derives is an **orphaned subject
  string**, likewise a data problem. The existing orphan rule
  (a key in a non-source table but not in the source table)
  is unchanged and covers the remaining direction.
- If a subject key nonetheless resolves in no language at
  runtime, this layer's settled terminal behaviour applies
  unchanged: the key renders, visibly, and the miss is a
  counted data problem. There is no fallback to the export's
  raw text — display text comes from these tables or nowhere.

## The translation pipeline (built, roadmap item 3.2)

The pipeline is a tool over the string data (its own module in
the repo's tooling, beside the data validator). This doc fixed
its shape before it was built, so the layer above never had to
change when it arrived:

- **Input:** the source table — the full key set with its English
  strings — plus the registry's language list.
- **Process:** an automated translation step produces, per target
  language, a table over exactly the source keys. A **review
  step** sits between production and shipping: machine output is
  reviewed (by a person, or by a reviewed-sample gate) before a
  set is treated as final. The pipeline is re-runnable — when
  source strings change, it re-runs and refreshes the sets;
  adding a language is one more run, not new machinery.
- **Output:** one table per language, in the settled format
  above, dropped beside the source table. The game cannot tell a
  pipeline-produced table from a hand-written one, and does not
  need to: validation treats them identically.
- **Tooling home:** the pipeline is a tool over data files, in
  the spirit of the repo's other data tooling — it is not part of
  the game, and the game never invokes it at runtime.

As built, the translation step sits behind a pluggable **engine
seam** (one translate method per engine), because the repo takes
no hard external-service dependency: the engine that ships is a
deterministic **offline draft engine**, which returns the source
text unchanged, and the pipeline **marks** every string it
produces — an `[MT-DRAFT] ` prefix in the value itself — so
unreviewed machine text is identifiable in the data, never
silently presented as final. Provenance lives in a state file
beside the tables (per key: draft / final / stale, the source
text it was made from, the engine): a source change refreshes
that key's drafts and flags its reviewed translations stale
without touching their text, and review is **adoption by edit** —
a reviewer replaces a draft value in the table, the next run
records it as final, and finals are never overwritten. The
pipeline also enforces the layer's discipline mechanically:
every source key present in every table, orphans removed and
reported, and placeholder tokens (`{name}`-style arguments,
`%`-format codes) matching the source per key, failing loud on a
mismatch. Its `--check` mode is the prove gate over the same
rules.

Before the pipeline existed, the non-source tables shipped empty
and the fallback chain carried those languages in English. That
remains a supported state of the layer, not a placeholder for it:
a language the pipeline has not filled yet simply reads as
English, and absence is never a data problem.

## Open questions

These are Vira's to decide, or are owned by the doc named — this
doc does not answer them by assumption:

- **Partial or unreviewed translations at ship time** — whether a
  release may ship a language whose set is incomplete or
  unreviewed, and what the player sees if it does (the fallback
  chain already guarantees they never see a missing string; the
  question is the release policy, not the mechanism). Vira's call.
## Demo reference

The demo's localization framework (string routing and its single
shipped language) — the pattern source, not the content model.
The demo proved the routing shape — strings behind one lookup,
keyed — at one language; the full game keeps the shape and makes
the data multi-language from the start.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): the demo's localization residue — its older tr()/key and .po machinery design — is scrapped; it dies with the demo. The localization design settled here stands on its own.

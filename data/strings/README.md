# String data

Every player-visible string in the game lives here, keyed — never in
code (architecture §7). One JSON table per language: `<code>.json`, a
flat object of `"area.name"` keys to strings, keyed identically
across languages. The English table is the source set: it defines
the keys every other language carries.

`languages.json` is the language registry: the source language plus
every shipped language (the settled starter set — Spanish, French,
German, Brazilian Portuguese, Japanese, Simplified Chinese, Korean,
Russian, Swedish). Adding a language is a registry row plus one more
table in this exact shape — data, never a code change.

The automated translation pipeline (`tools/translate.py`, designed
in `design/systems/localization.md`) keeps the non-English tables
complete over the source keys. Until a real translation pass
reviews them, every non-English string is a machine draft produced
by the pipeline's offline engine: its value carries an
`[MT-DRAFT] ` marker ahead of the source text, so unreviewed
machine text is identifiable in the data and never silently
presented as a final translation. Review is adoption by edit —
replace a draft's value with the reviewed text and re-run the
pipeline, which records it as final and never overwrites it.
`translation-state.json`, kept beside the tables, is the pipeline's
provenance record (per key: draft / final / stale, and the source
text it was made from); it is data about the tables, not a table.
A key in a non-source table that the source set does not define is
an orphan and fails validation — translations never invent keys.

The source table's `subject.*` family is not hand-authored: it is
ingested from the DepthDriver export by the subject-string ingest
(`tools/ingest_strings.py`, designed in
`design/content/content-pipeline.md` — the text-key junction), which
rewrites that family to match the export exactly. Edit a subject's
wording in DepthDriver and re-run the ingest; never edit a
`subject.*` value here.

Code looks strings up through the localization service (codemap row
CM-systems-loc), never by reading these files. Lookup order: active
language, then the source language. A key missing from the source
set is a data problem — the boot data check counts it — and renders
as the key itself, so the gap is visible rather than silent.

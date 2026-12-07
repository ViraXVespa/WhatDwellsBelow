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

The non-English tables ship empty. The automated translation
pipeline designed in `design/systems/localization.md` fills them
over the source keys; until it does, lookups in those languages fall
back to English. A key in a non-source table that the source set
does not define is an orphan and fails validation — translations
never invent keys.

Code looks strings up through the localization service (codemap row
CM-systems-loc), never by reading these files. Lookup order: active
language, then the source language. A key missing from the source
set is a data problem — the boot data check counts it — and renders
as the key itself, so the gap is visible rather than silent.

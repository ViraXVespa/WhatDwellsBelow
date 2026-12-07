# String data

Every player-visible string in the game lives here, keyed — never in
code (architecture §7). One JSON table per locale: `<locale>.json`, a
flat object of `"area.name"` keys to strings.

Only `en.json` ships in the skeleton. The starter language set
(Spanish, French, German, Brazilian Portuguese, Japanese, Simplified
Chinese, Korean, Russian, Swedish) is produced by the automated
translation pipeline designed in `design/systems/localization.md`;
each new language is another table in this exact shape.

Code looks strings up through the localization service (codemap row
CM-systems-loc). An unknown key renders as the key itself, so a missing
string is visible in-game rather than silent.

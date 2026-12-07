# Per-subject game data

One JSON file per subject, named after the subject id, validated
against `subject.schema.json`, read only through the game-data
lookup (codemap row CM-systems-game-data). Adding a subject is
adding a file — never a code-as-data table.

Every file carries `id`, `kind` (one of the starting content
types), and `schema_version` — the version of the schema it is
written against. Further fields are introduced by the system doc
that owns them, under the data-model doc's rules for introducing
new data; the schema declares the ones that exist (today:
`hand_role` for equipment subjects, from the combat doc's hand-slot
rules).

What belongs here is decided by the subject-attachment rule
(architecture §3):

- **Here:** data about the *game* — anything gamewide, and per-subject
  data that is not a DepthDriver generation tunable.
- **In DepthDriver, not here:** tunables tied to a DepthDriver subject,
  which live with that subject's record and are tuned through `dd`.

`_template.json` is the starting shape; files whose names start with
an underscore are documentation, not subjects.

Validation runs two ways, on the same rules: `tools/validate_data.py`
is the mechanical prove gate, and the game enforces a mirror of the
schema at load, reporting violations through the boot smoke's
`data_problems` count.

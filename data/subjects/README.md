# Per-subject game data

One JSON file per subject, validated against `subject.schema.json`,
read only through the game-data lookup (codemap row
CM-systems-game-data). Adding a subject is adding a file — never a
code-as-data table.

What belongs here is decided by the subject-attachment rule
(architecture §3):

- **Here:** data about the *game* — anything gamewide, and per-subject
  data that is not a DepthDriver generation tunable.
- **In DepthDriver, not here:** tunables tied to a DepthDriver subject,
  which live with that subject's record and are tuned through `dd`.

`_template.json` is the starting shape; files whose names start with
an underscore are documentation, not subjects.

# Hand-made INCOMPLETE export fixture — the completeness gate

A test fixture for the export reader, shaped to the settled contract
(see `tests/fixtures/export/README.md`) with one deliberate defect:
**the export index and the data document name different subject
sets** —

- `ghost-lantern` is in the index (and has a subject document) but
  is missing from the data document: its data export was never
  regenerated after it was exported.
- `spike-check-pebble` is in the data document but has no index row
  and no subject document: it was never exported.

Every document in this tree is individually well-formed, so the
reader must report **no corruption** — and exactly two
**incompleteness** problems, one per direction, and consume nothing.
That distinction is the completeness gate (roadmap item 1.4): an
index↔data disagreement is an incomplete export, not a corrupt one.

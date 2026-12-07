# Hand-made export fixture — a type this build does not consume

A test fixture for the export reader, shaped to the settled contract
(see `tests/fixtures/export/README.md`). The export is complete and
well-formed, but one subject — `first-panel` — has type
`story-scene`, which is not one of this build's content types (the
contract's own example of a type on its way; DepthDriver's
`docs/EXPORT.md` names it).

The reader's contract behaviour for an unknown type: validate the
subject exactly like everything else, skip consuming it, and name
the skip in its report. The export stays ready, the known subject
(`camp-candle`) is consumable, and `first-panel` appears in the
reader's skipped-subjects report — never in its problems.

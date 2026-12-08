# Hand-made export fixture — a type this build does not consume

A test fixture for the export reader, shaped to the settled contract
(see `tests/fixtures/export/README.md`). The export is complete and
well-formed, but one subject — `first-panel` — has type
`cutscene`, which is not one of this game's subject kinds: the
contract's compatible-change case, an export carrying a content
type from a DepthDriver newer than the game's type set.

(The fixture originally used `story-scene` in this role, when the
game's set did not carry it. The store type pass made story-scene
a settled game type, so the reader now consumes it — audit F1's
drift, in fixture form — and the role moved to a type no current
DepthDriver declares for this game.)

The reader's contract behaviour for an unknown type: validate the
subject exactly like everything else, skip consuming it, and name
the skip in its report. The export stays ready, the known subject
(`camp-candle`) is consumable, and `first-panel` appears in the
reader's skipped-subjects report — never in its problems.

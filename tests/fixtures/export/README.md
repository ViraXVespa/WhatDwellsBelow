# Hand-made export fixture — shaped to the settled contract, not content

This folder is a **test fixture** for the export reader
(`game/services/export_reader.gd`, CM-content). It is **not** a real
DepthDriver export and must never be treated as game content: nothing
in the running game loads it except the boot smoke's reader check and
the reader's behavioural check.

The export contract is settled (roadmap item 1.3): three documents,
each with its own schema identification —

- `index.json` — schema `dd.export.index/1`, one row per exported
  subject, sorted by id.
- `<type>/<id>.json` — schema `dd.export/1`, the subject's export
  document (sections, the lifted keys, the export stamp).
- `data.json` — schema `dd.data-export/1`, every subject's facets
  and links in one document.

The contract's joint source is DepthDriver's `docs/EXPORT.md` and its
`schemas/` files; the game's statement of it is the export-contract
section of `design/content/content-pipeline.md`. This fixture is
shaped by hand to those documents — and the pinned DepthDriver's
export writers were verified to produce exactly these shapes — so the
reader's tests exercise the real contract, not invented ones.

A real export replaces this fixture when the first subjects are
authored and landed (roadmap item 1.5) on a pin that carries the
settled contract. Sibling fixtures cover the other reader cases:
`tests/fixtures/export-incomplete/` (the completeness gate) and
`tests/fixtures/export-unknown-type/` (a type this build does not
consume).

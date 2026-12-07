# Hand-made export fixture — a stand-in, not content

This folder is a **test fixture** for the export reader
(`game/services/export_reader.gd`, CM-content). It is **not** a real
DepthDriver export and must never be treated as game content: nothing
in the running game loads it except the boot smoke's reader check.

Why it exists: the export's exact schema and version numbering are
still an open question, to be specified with the DepthDriver side at
integration-build time (roadmap item 1.3; `design/content/
content-pipeline.md`). Until that contract settles, the reader is
built and tested against this fixture, which is shaped by hand from
what the **pinned DepthDriver revision actually writes today**:

- `index.json` — schema `dd.export.index/1`, one row per subject.
- `<type>/<id>.json` — schema `dd.export/1`, the subject's export
  document (sections, frames, stats, …).
- `data.json` — schema `dd.data-export/1`, every subject's facets
  and links in one document.

Those shapes were read from the pinned DepthDriver's export code
(and a real round-trip through its data layer) when this fixture was
made. When item 1.3 settles the contract, this fixture is the thing
that changes — the reader's one-door, fail-loud shape does not.

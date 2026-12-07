# Localization

Status: not started.

Multi-language support from the start. Settled stance (Vira): strings
are externalized into string data, translations are produced by an
**automated translation pipeline** over that data, and the demo's small
localization framework pattern carries over.

## Questions this doc must answer

- What is the string-data format, and how do systems look strings up?
  (No player-visible string may live in code.)
- What does the automated translation pipeline look like end to end —
  source strings out, translated sets in, review step, shipping format?
- **What is the starter language list?** *Vira's call — the pipeline
  design cannot be finished until the list is picked.*
- How are partial or unreviewed translations handled at ship time?

## Demo reference

The demo's localization framework (string routing and its single
shipped language) — the pattern source, not the content model.

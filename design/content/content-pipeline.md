# Content pipeline — consuming the DepthDriver export

Status: not started.

How the game takes in content. Settled stance (Vira): **DepthDriver's
export is the only content source**, and a single reader consumes it.
No second pipeline, no bridge format, no hardcoded art paths — the three
failure modes the demo demonstrated.

## Questions this doc must answer

- What is the export contract this repo consumes (layout, schemas,
  versioning), and which DepthDriver content types does the full game
  use? (The demo's config declared 15 types; the full game's list is to
  be confirmed here.)
- What is the single reader's shape, and how do systems ask it for
  content? (Codemap row: CM-content.)
- What happens when the export is missing, stale, or fails validation?
- How does content get from DepthDriver into a build, step by step?

## Demo reference

The demo's DepthDriver config and its (unused) bridge reader — the
contract starting point and the cautionary tale, respectively.

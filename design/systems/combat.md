# Combat

Status: not started.

The combat core: feel, hits, and weapons. Settled stance: **port with
rework** — the demo's tuned feel is the game's identity and is expensive
to rediscover; the rework is DepthDriver-fed data and full-game scale.

## Questions this doc must answer

- Which feel elements are pillars (telegraphs, hit-stop, knockback,
  Adrenaline Rush) and what exactly is ported for each?
- How do weapons and enemies become DepthDriver-fed data instead of
  hand-tuned code, without losing the tuning?
- How does combat scale beyond the demo's 3 weapons and 5 floors?
- Where do combat tunables live under the subject-attachment rule
  (`design/architecture.md` §3)?

## Demo reference

The demo's combat design family and combat code — the porting source,
to be re-checked piece by piece as it is ported.

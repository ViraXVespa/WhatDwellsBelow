# Lighting and rendering

Status: not started.

The bespoke 2D lighting stack — the game's visual identity. Settled
stance: **carry over with rework**. It would be costly to rediscover;
the rework is validation at full-game content volume against the
performance bar on the primary platform.

## Questions this doc must answer

- What exactly ports from the demo stack, and what is reworked?
- What is the performance bar on Xbox-class hardware with full-game
  content volume (more biomes, more actors, bigger floors)?
- How does lighting consume DepthDriver-produced art and tilesets?
- What is the fallback if the stack misses the bar at scale?

## Demo reference

The demo's graphics design docs and lighting stack — proven at demo
scale, unproven at full-game scale.

# Enemy and NPC content

Status: not started.

Enemy, sub-boss, boss, and NPC content as **DepthDriver subjects**.
Settled stance: **rebuild around DepthDriver** — in the demo this
content was role templates, palette swaps, and hardcoded sprite paths;
in the full game it is authored as subjects, with their tunables living
in DepthDriver under the subject-attachment rule.

## Questions this doc must answer

- Which subject types cover enemies, bosses, and NPCs, and what does
  each subject carry (art, stats, tunables)?
- How do guardians and named monsters become subjects?
- How does the game request and receive a subject's full content set
  through the pipeline (`design/content/content-pipeline.md`)?

## Demo reference

The demo's roster and its DepthDriver type definitions for enemy,
sub-boss, boss, and npc — authored but never populated with subjects.

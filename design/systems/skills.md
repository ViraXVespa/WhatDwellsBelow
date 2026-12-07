# Skills

Status: not started.

The skill system at full-game depth. Settled stance: **carry over with
rework** — the demo's bounded set and its design docs are a starting
point; the depth is new design work.

## Settled: weapon skills attach to types; Crafting is an umbrella skill

Decided (Vira, 2026-12-07, design inbox):

- **Weapon and off-hand skills are associated with types**, not with
  individual items. The hand-slot rules that decide how many skills a
  build carries — two for a two-hander; one each for a one-hander and
  a sidearm, with the sidearm's slot optionally holding a second
  primary weapon skill instead — are settled in
  `design/systems/combat.md`.
- **Crafting is one umbrella skill in this system**, with **Smithing,
  Cooking, and Kit-making** as disciplines specializing underneath
  it — one Crafting progression, not three parallel skills. The
  disciplines themselves are designed in
  `design/systems/crafting-and-gathering.md`.
- Gathering is not a hand-slot skill concern: the gathering tool+kit
  occupy their own separate slot, so gathering never takes a weapon
  skill slot.

## Questions this doc must answer

- What is the full skill set, and how do skills grow (acquisition,
  ranks, synergies)?
- How does specialization inside Crafting's one progression work —
  how deep can a discipline run before it is its own track in all
  but name?
- How do skills interact with progression and meta progression?
- Which skills are DepthDriver subjects, and which are pure game data
  under the subject-attachment rule?

## Demo reference

The demo's skills design family.

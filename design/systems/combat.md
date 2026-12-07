# Combat

Status: not started.

The combat core: feel, hits, and weapons. Settled stance: **port with
rework** — the demo's tuned feel is the game's identity and is expensive
to rediscover; the rework is DepthDriver-fed data and full-game scale.

## Settled: two hand slots, and weapon skills by type

Decided (Vira, 2026-12-07, design inbox):

- The loadout has **two independent hand slots**.
- A **two-hander occupies both slots** and carries **two skills** by
  default.
- A **one-hander and a sidearm occupy one slot each** and carry **one
  skill each** by default — so a build carries two skills either way;
  neither configuration is a skill ahead of the other.
- **Skills are associated with weapon and off-hand types**, not with
  individual items: a skill belongs to a type, and any weapon of that
  type can carry it.
- A **sidearm's skill slot may instead hold a second primary weapon
  skill**, if the player prefers — the sidearm gives up its own skill
  to deepen the primary weapon's set.
- The gathering loadout is **not part of this**: gathering tool+kit
  live in a separate slot entirely and never compete with the hand
  slots (settled in `design/systems/crafting-and-gathering.md`).

How these slots are carried, shown, and locked is inventory's side of
the same rules, recorded in `design/systems/inventory-and-gear.md`;
the skill system itself is designed in `design/systems/skills.md`.

## Questions this doc must answer

- Which feel elements are pillars (telegraphs, hit-stop, knockback,
  Adrenaline Rush) and what exactly is ported for each?
- Within the settled hand-slot rules: how are the two skills of a
  two-hander chosen and used, and can a weapon's loadout change
  mid-run, or is it fixed when the run starts? (The gathering
  tool+kit lock is settled; the weapon side is not yet.)
- How do weapons and enemies become DepthDriver-fed data instead of
  hand-tuned code, without losing the tuning?
- How does combat scale beyond the demo's 3 weapons and 5 floors?
- Where do combat tunables live under the subject-attachment rule
  (`design/architecture.md` §3)?

## Demo reference

The demo's combat design family and combat code — the porting source,
to be re-checked piece by piece as it is ported.

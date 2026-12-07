# Inventory, gear, and forge

Status: not started.

Carrying, gear, rolls, affixes, and the forge. Settled stance: **carry
over with rework** — the gear-board and roll/affix machinery works; the
rework is the rarity cap, sink depth, and DepthDriver-fed item content.

## Settled: the loadout's slots, the gathering lock, and mid-run weapon changes

Decided (Vira, 2026-12-07, design inbox):

- The carried loadout has **two hand slots** plus **one separate
  gathering slot**. A two-hander fills both hand slots; a one-hander
  and a sidearm fill one each. The gathering slot holds the gathering
  tool and its paired kit, and never competes with the hand slots.
  (The ability counts each configuration carries are settled in
  `design/systems/combat.md`.)

### Gather equipment: tool+kit pairings, owned here

The gather equipment rules are an inventory consideration, and this
doc owns them. Each gathering activity pairs its tool with a
secondary **kit**. The kit is the in-world reason the pairing cannot
be swapped mid-run: the tool is only field-ready together with the
kit that supports it.

| Gathering activity | Tool pairs with |
|---|---|
| Fishing | Tackle Box |
| Woodcutting | Lumber Toolsack |
| Mining | Prospector Kit |

- **The gathering tool+kit loadout is locked before a dungeon run
  starts — no mid-dungeon swapping.** What you bring is what you
  gather with for that run. This lock applies to the gathering slot
  only (see the weapon rule below).
- Kits are inventory in their own right: crafted items that a run's
  loadout is built around, not consumables spent by gathering. They
  are crafted under the Kit-making discipline of Crafting, from
  recipes that drop in dungeons — the crafting side is designed in
  `design/systems/skills/kit-making.md`; the gathering skills
  themselves are in `design/systems/skills/fishing.md`,
  `design/systems/skills/woodcutting.md`, and
  `design/systems/skills/mining.md`.

### Weapons can be changed mid-run

- **Weapons CAN be changed mid-run** (settled by Vira, 2026-12-07),
  as in the demo. The pre-run lock does **not** extend to the hand
  slots: only the gathering tool+kit locks before a run.

## Questions this doc must answer

- What is the rarity ladder above blue, and what is endgame gear?
  *The ladder's shape is Vira's design call.*
- How do rolls and affixes scale to the full item pool?
- How does the forge grow with hub upgrades (`design/world/hub.md`)?
- Which gear data is DepthDriver-subject data and which is gamewide
  (subject-attachment rule, `design/architecture.md` §3)?

## Demo reference

The demo's inventory/gear design family, gear board, and affix system.

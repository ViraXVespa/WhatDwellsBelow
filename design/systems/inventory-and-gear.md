# Inventory, gear, and forge

Status: not started.

Carrying, gear, rolls, affixes, and the forge. Settled stance: **carry
over with rework** — the gear-board and roll/affix machinery works; the
rework is the rarity cap, sink depth, and DepthDriver-fed item content.

## Settled: the loadout's slots, and the gathering lock

Decided (Vira, 2026-12-07, design inbox):

- The carried loadout has **two hand slots** plus **one separate
  gathering slot**. A two-hander fills both hand slots; a one-hander
  and a sidearm fill one each. The gathering slot holds the gathering
  tool and its paired kit, and never competes with the hand slots.
  (The skill counts each configuration carries are settled in
  `design/systems/combat.md`.)
- **The gathering tool+kit loadout is locked before a dungeon run
  starts — no mid-dungeon swapping.** The kit is the reason: a tool
  is only field-ready together with the kit that supports it
  (Fishing → Tackle Box, Woodcutting → Lumber Toolsack, Mining →
  Prospector Kit). The pairings and the kits' crafting are designed
  in `design/systems/crafting-and-gathering.md`.
- Kits are inventory in their own right: crafted items (Kit-making,
  from recipes that drop in dungeons) that a run's loadout is built
  around, not consumables spent by gathering.

## Questions this doc must answer

- What is the rarity ladder above blue, and what is endgame gear?
  *The ladder's shape is Vira's design call.*
- Does the pre-run lock extend to the hand slots, or can weapons and
  sidearms be swapped mid-run from what the player carries? (The
  gathering lock above is settled; this side is not.)
- How do rolls and affixes scale to the full item pool?
- How does the forge grow with hub upgrades (`design/world/hub.md`)?
- Which gear data is DepthDriver-subject data and which is gamewide
  (subject-attachment rule, `design/architecture.md` §3)?

## Demo reference

The demo's inventory/gear design family, gear board, and affix system.

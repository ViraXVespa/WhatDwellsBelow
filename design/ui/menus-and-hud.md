# Menus and HUD

Status: not started.

The menu set (pause pages: inventory, quests, skills, abilities,
settings), the HUD, and title/display flow at full-game scope.
Settled stance: the data/UI layer is **rewritten around
DepthDriver**, not ported.

## Settled: the Abilities menu

Decided (Vira, 2026-12-07, combat talk-through): there is a new
menu page, the **Abilities menu**. Its job:

- **Setting the equipped special.** The player equips exactly one
  special attack at a time (the equip rule itself is settled in
  `design/systems/combat.md`); this menu is where they set it,
  choosing from the special options their current weapon
  configuration provides.
- **Presenting the player's available abilities** — the primary
  and special abilities their configuration carries, so the choice
  above is made with the full set in view.

Decided (Vira, 2026-12-07, combat talk-through): the Abilities
menu is used **through the pause menu** — it is a pause page, not
a separate mid-run screen. Changing the equipped special from
this menu follows the cooldown rules settled in
`design/systems/combat.md`: the equipped special cannot be
changed while it is on cooldown, and a different special, once
equipped, starts a fresh cooldown when the pause menu is closed.

The name is deliberate: weapon and off-hand attacks are
**abilities**, not skills, so this menu never clashes with the
Skills page, which covers the game's actual Skills
(`design/systems/skills.md`).

## Questions this doc must answer

- What is the full menu and HUD set at full scope?
- Menus and HUD are **authored scenes** (structured spaces), per the
  hybrid stance in `design/architecture.md` §12 — decided by Vira
  (2026-12-07), after the demo's code-built UI proved a major cost
  driver.
- How does UI consume DepthDriver art (`design/content/ui-art.md`) and
  localized strings (`design/systems/localization.md`) from day one?

## Demo reference

The demo's UI design family and pause-menu structure — scope and
pattern reference.

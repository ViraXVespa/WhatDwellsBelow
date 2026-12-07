# Menus and HUD

Status: not started.

The menu set (pause pages: inventory, quests, skills, settings), the
HUD, and title/display flow at full-game scope. Settled stance: the
data/UI layer is **rewritten around DepthDriver**, not ported.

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

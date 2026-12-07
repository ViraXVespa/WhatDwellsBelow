# Menus and HUD

Status: not started.

The menu set (pause pages: inventory, quests, skills, settings), the
HUD, and title/display flow at full-game scope. Settled stance: the
data/UI layer is **rewritten around DepthDriver**, not ported.

## Questions this doc must answer

- What is the full menu and HUD set at full scope?
- Authored scenes or code-built UI? The demo built everything in code
  (7 scenes in the whole game) and it was a major cost driver; the full
  game's stance is an open decision (see `design/architecture.md` §12).
  *Vira's call, made here.*
- How does UI consume DepthDriver art (`design/content/ui-art.md`) and
  localized strings (`design/systems/localization.md`) from day one?

## Demo reference

The demo's UI design family and pause-menu structure — scope and
pattern reference.

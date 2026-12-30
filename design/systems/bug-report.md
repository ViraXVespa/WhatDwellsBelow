# The bug-report service

Status: the service is built and live; this piece is its design
record, written 2026-12-29 (the design-coverage census's
WhatDwellsBelow item 20 — the service stood in a shipped build
with no design record naming what it collects, where reports go,
or who reads them).

The bug-report service is the game's one outbound player-report
service (codemap row: CM-ui-report-bug): a leaf service composed
at boot with the other services, owning everything about a
player's bug report after the player fills the form — the
payload, the state report, the crash marker, and the send. The
form itself, and the player's side of the mechanism — the picks,
the pickers, the visible routing, the plain-words outcome lines —
stand designed in `design/ui/menus-and-hud.md` (the Report Bug
section, and the Localization reports subsection beneath it) and
are not restated here. This piece carries the service-level
record that section does not: the whole collection inventory,
the relay on the far side of the send, and the reading side.

## Settled: what a report collects

Decided (Vira, 2026-12-08): bugs go through the in-game system,
configured as the demo's was. The payload the service builds is
the whole of what a report ever carries:

- **The player's own words**: a one-line summary, capped at 80
  characters (it becomes the filed issue's title; empty, the
  quick pick's text stands in its place), and free details,
  capped at 3,800 characters.
- **The category**: no door (the relay files it as triage), a
  door, or a door.job, drawn only from the relay's accepted set.
  The client validates the category against its mirror of that
  set before sending, and an unaccepted category degrades to
  triage rather than failing the send — a category the relay
  would refuse can never be sent. The quick "what happened" pick
  rides as the report's kind; the translation pick routes to
  the relay's localization door, and the form shows that routing
  on its Door row (menus-and-hud carries the pick design).
- **The state report**, in the relay's keys only — the relay
  drops anything else, and the client never builds anything
  else: the game version, the platform, the build kind, the
  space the player is in, and — while a run is active — the
  floor, the run's seed, the player's position, and the loadout
  (the starting configuration and the equipped special); a
  recent-context stub naming the current space; performance
  figures (frame rate, renderer, graphics adapter, window size);
  the settings block (camera zoom, HUD scale, sprite filter,
  display mode, and the player's locale — which is how a
  translation report names its language without the player
  typing it); the run state (whether a run is active, the
  character's deepest floor); and the session's uptime.
- **The stable install id**: generated once, kept in the user
  folder, read back on every later boot. It identifies the
  install to the relay's rate limits and duplicate check. It
  names no player.

**The negative list is design, not omission.** A report carries
no logs unasked, no player names, and no machine paths. The game
holds no credential of any kind — only the relay's URL.

## Settled: the two opt-in attachments

Each attachment rides only with the player's explicit
acceptance, offered on the form; neither is ever attached
unasked.

- **The screenshot**: the current game view with the menu layer
  hidden, captured for the report. It is width-capped at 1,280
  pixels and size-capped (about 1.4 MB as encoded); a view that
  cannot be taken within the caps — headless, empty, or over the
  size cap — is simply omitted, never forced.
- **The crashed session's log**: when the previous session ended
  without quitting (the session-marker discipline stands in
  menus-and-hud), the tail of its rotated log — the last 16,000
  characters — is the offered attachment. The text is scrubbed
  of machine paths before it can be offered: the user-data path
  is replaced by its in-game name and the home directory by a
  tilde, so no OS user name or machine layout leaves the game
  inside a log.

## Settled: the email stays with the relay

An email rides only in the payload's email field, and only when
the player gives one; the updates opt-in rides only with an
email, never alone. The relay keeps the email private: it never
appears on the filed issue, and the opt-in is what lets the
relay mail the player updates on their report. No other part of
the system ever sees the address.

## Settled: where reports go — the relay

Reports are POSTed to **the house's bug relay** — the same relay
the demo shipped against, a standing service of the Author's,
health-checked live on 2026-12-08 (menus-and-hud records the
check). The relay holds the only credential in the system; the
game holds none.

- The relay files each accepted report as an issue on this
  game's board, labelled for its category's door, carrying a
  **reporter code** — the code the player's success line names,
  and the player's handle on the thread.
- The relay refuses a category outside its accepted set; the
  client's mirror of the set exists so the refusal never has to
  happen.
- The relay answers a duplicate (same install, same report) and
  rate-limits per install, both keyed on the stable install id;
  the player's outcome lines for those answers stand in
  menus-and-hud.
- The relay supports a **dry-run mode** that renders the would-be
  issue without filing it — the mode the category set and the
  localization door were verified against on 2026-12-08.

## Settled: who reads them

The house, through the board. A filed report is an ordinary
filing on the game's board and is triaged by its door in the
ordinary course, like any other filing; nothing about a report
is read anywhere else, and no second store of reports exists.
A player who gave an email and opted in hears back through the
relay's updates as the issue moves; a player who did not is
served by the reporter code, which names their report on the
board.

## Settled: the send outlives the menus

The request is the service's own child, and the service is
composed above the menus as a boot-level leaf — so closing the
pause menu, or any menu, cannot kill a send in flight (the demo
hung its request on its always-alive home for exactly this
reason). A send that gets no answer resolves to the offline
wording; a send never fails silently and never crashes. The
outcome lines themselves stand in menus-and-hud.

## Still open

Nothing in the service's standing form. The relay's own internals
are the relay's record, not this corpus's; if the relay's contract
ever changes — its accepted set, its state keys, its answers —
this piece and the codemap row are amended in the same act, the
way the category set's verification is recorded above.

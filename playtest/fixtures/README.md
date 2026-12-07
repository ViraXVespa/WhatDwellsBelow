# Playtest fixtures

This directory is part of the game's separated non-shipping area
(architecture §11): the playtester lives here, and so do its save
fixtures. Nothing under `playtest/` ships in the game build.

The fixtures are the demo's playtest-profile pattern carried over
(design/systems/save.md): three isolated profiles, each a plain
save-root in the save service's own layout — store files in the
stores' own envelope shapes, under the same backup discipline as
real saves. Fixtures never interact with the player's saves: a
fixture is used by pointing a `SaveService` at the fixture's
directory as its root (the behavioural check in
`tests/save_service_check.gd` does exactly this, on a copy).

| Fixture | Shape |
|---|---|
| `fresh/` | Repeatedly cleared — intentionally holds no store files, so loading it yields fresh defaults. |
| `progressed/` | A fixed, resettable progressed state: one character (`progressed-delver`) mid-campaign, with a run in progress on floor 23. Hand-authored against the current stores; what "progressed" means grows with the systems it has to exercise. |
| `campaign/` | A persistent campaign profile: created once, then loaded and continued — the fixture system never wipes it. Holds `campaign-delver`, between runs. |

The golden saves the migration CI guards live separately, in
`tests/fixtures/saves/golden/` — those are per-store version
fixtures, not playtest profiles.

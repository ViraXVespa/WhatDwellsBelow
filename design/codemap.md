# Codemap

Status: foundation — format defined, rows seeded per area. There is no
code in this repo yet, so most rows have no code location; rows are
completed as code lands.

## The rule

Design docs **never name code file paths**. A design doc that needs to
point at code references a codemap row by its ID. This file is the one
place that maps design areas to code locations, so when code moves, only
this file changes.

## Row format

| Column | Meaning |
|---|---|
| ID | Stable identifier, `CM-<area>-<name>`, lowercase with hyphens. IDs never change once a design doc cites them; a retired row is marked retired, not deleted. |
| Area | The design area the row belongs to (systems, content, world, ui, graphics). |
| Design doc | The doc in `design/` that owns this piece of the design. |
| Code | Where the code lives. The only column that may name code locations. `—` while no code exists. |
| Status | `planned` (designed or queued, no code), `active` (code exists and matches), `retired` (kept for reference). |

## Seed rows

One row per top-level area, so design docs have something to cite from
the start. Per-system rows are added when a system's design doc is
written or its code lands, whichever comes first.

| ID | Area | Design doc | Code | Status |
|---|---|---|---|---|
| CM-systems | systems | design/systems/ (per-system docs) | — | planned |
| CM-content | content | design/content/ (per-topic docs) | game/services/export_reader.gd (the single export reader; its catalog load lives in game/services/export_catalogs.gd); ingested export lands in depthdriver/export/ | active |
| CM-world | world | design/world/ (per-topic docs) | — | planned |
| CM-ui | ui | design/ui/ (per-topic docs) | — | planned |
| CM-graphics | graphics | design/graphics/lighting.md | — | planned |
| CM-systems-data-model | systems | design/systems/data-model.md | — | planned |
| CM-systems-dungeon-generation | systems | design/systems/dungeon-generation.md | — | planned |
| CM-systems-progression | systems | design/systems/progression.md | game/services/progression.gd (the progression service: the grant API and pairing rules, run-end resolution, Combat Level, the stat layer, and the progression domain store it registers); game/progression/xp_curve.gd (the pure curve math); the progression named set in data/sets/ (curve, keep fraction, venue rates, kill bonus, weapon pairing table) | active |
| CM-systems-economy | systems | design/systems/economy.md | — | planned |
| CM-systems-meta-progression | systems | design/systems/meta-progression.md | — | planned |
| CM-systems-co-op | systems | design/systems/co-op.md | — | planned |
| CM-systems-save | systems | design/systems/save.md | game/services/save.gd (the save service: store registry, migration chain, atomic writes, backups); playtest fixtures in playtest/fixtures/; golden saves in tests/fixtures/saves/golden/ | active |
| CM-systems-skills | systems | design/systems/skills.md | — | planned |
| CM-systems-smithing | systems | design/systems/skills/smithing.md | the making systems in game/services/making.gd over the recipe records in game/making/recipe_record.gd and the recipes named set in data/sets/ — Smithing's own maker list (gathering tools, tool upgrades, fittings) as recipes, its Analyze-style learning through the teach door the forge's analyze event feeds; the forge's gear-rolling stays the inventory service's machinery, and Smithing's modifier layer on it awaits its numbers (the doc's open question) | active |
| CM-systems-woodcutting | systems | design/systems/skills/woodcutting.md | the shared gathering mechanics in game/services/gathering.gd (the pre-run loadout lock and its kit pairing, the hit resolution, yields through the inventory's material door, XP through progression, the quest system's resource_extracted notes) over the node model in game/gathering/gather_node.gd; the oak-stand fixture family (the demo's 8 hits at 1.2 s, ~32% per hit, Roots as its rare secondary) in data/sets/gathering.json | active |
| CM-systems-mining | systems | design/systems/skills/mining.md | the shared gathering mechanics in game/services/gathering.gd (the pre-run loadout lock, the pickaxe's associated-skill gate read at the lock, the hit resolution, yields through the inventory's material door, XP through progression, the quest system's resource_extracted notes) over the node model in game/gathering/gather_node.gd; the iron-vein fixture family (the demo's 4 hits at 2.4 s, 65% per hit, ore grade keyed to depth) in data/sets/gathering.json | active |
| CM-systems-skills-crafting | systems | design/systems/skills/crafting.md | the making systems in game/services/making.gd over the recipe records in game/making/recipe_record.gd and the recipes named set in data/sets/ — the one craft door (known, level, and associated-skill gates; inputs and outputs through the inventory's doors), the dungeon-dropped kit recipes taught through the teach door, and the made kits as records the gathering loadout lock consumes | active |
| CM-systems-skills-cooking | systems | design/systems/skills/cooking.md | the making systems in game/services/making.gd — Cooking's trial-and-error discovery (an attempted combination matching a discoverable recipe's ingredient set teaches and makes it; an unmatched attempt consumes the ingredients and produces the set's botched-meal failure food), its drop and dialogue teach doors, and meals landing as food stacks through the inventory's consumable door | active |
| CM-systems-skills-alchemy | systems | design/systems/skills/alchemy.md | the making systems in game/services/making.gd — Alchemy's brewing through the craft door (potions landing as fully charged instances through the inventory's consumable door) and its charge model over the inventory's potion instances (refill brews topping held kinds up through the inventory's refill door, equipped first; the mid-run pickup door stays the equipped-only rule) | active |
| CM-systems-skills-fishing | systems | design/systems/skills/fishing.md | the shared gathering mechanics in game/services/gathering.gd (the cast resolution — a cast always produces, the quality-weighted catch table decides what, depth moving the table through grade eligibility) over the node model in game/gathering/gather_node.gd; the still-pool fixture family in data/sets/gathering.json | active |
| CM-systems-skills-foraging | systems | design/systems/skills/foraging.md | the shared gathering mechanics in game/services/gathering.gd (the harvest resolution over the shared profile, no tool — its doc settles no tool or kit pairing) over the node model in game/gathering/gather_node.gd; the herb-patch fixture family (Roots dual-sourced here as in woodcutting) in data/sets/gathering.json | active |
| CM-systems-skills-farming | systems | design/systems/skills/farming.md | — | planned |
| CM-world-hub | world | design/world/hub.md | game/services/hub.gd (the hub service: milestone-gated construction over the hub_growth tables — gates read from the progression service's descent record, costs consumed through the inventory service's material door, the tier's upgrade-before-new ordering enforced at the build door; the guild upgrades track and the per-character Soulshard balance it spends, the wallet living in the hub domain store it registers; effects as data — inventory upgrades applied through the inventory service's upgrade door, unlock flags read through is_unlocked); the growth records in game/hub/hub_record.gd; the tables in data/sets/hub_growth.json (framework fixtures — the tier list, costs, and guild list are the doc's open questions); the hub space itself stays the skeleton's authored yard (game/spaces/hub.gd) — visual growth consumes the service's built state when hub art lands | active |
| CM-world-biomes-and-regions | world | design/world/biomes-and-regions.md | — | planned |
| CM-world-story-and-dialogue | world | design/world/story-and-dialogue.md | game/services/story.gd, game/services/dialogue.gd, game/menus/dialogue_box.gd | active |
| CM-systems-combat | systems | design/systems/combat.md | the combat core in game/combat/ (player_combat.gd the ticked state machine — movement and the dash with its i-frames, the primary/special attack machine, mana and cooldowns, the one equipped special and its swap rule, Adrenaline Rush, hit-stop through world_dt, damage intake from enemy strike contracts; ability_sets.gd the two ability sets as data — each set's ability pair, equipped special and pending choice, the set swap, and the per-set cooldown store; weapon_attacks.gd the loadout assembly — attack definitions are data, never per-weapon code; texel_hit.gd the opaque-texel hit model and its fixture sprites); game/services/combat.gd (the combat service: opens the core on the chosen character at flow's title → hub seam, the Abilities page's and the practice yard's one door); the attack definitions and player tuning in data/sets/combat.json; the arena in game/spaces/practice_yard.gd (the hub test dummy's yard, hosting the core against the dummy and fixture enemies) | active |
| CM-systems-enemy-ai | systems | design/systems/enemy-ai.md | the behaviour library in game/enemies/ (behaviour_block.gd the block schema — primitives, telegraph profile, named tunables, validated fail-loud; floor_grid.gd the baked walkable floor: LOS, BFS, the spawn placement law; enemy_body.gd the shared body — damage through the one-shot guard hook in one_shot_guard.gd, poise, knockback; enemy_brain.gd the engine — the aggro/hunt/leash contract, the telegraph law, the composed primitives, the death sequence; encounter_group.gd the flee event's group accounting; spawn_ecology.gd the one placement ecology — caps, XP budgets, safe-room guarantee, pack templates, pressure, reinforcements as floor state; boss_encounter.gd the boss ritual; training_dummy.gd the fixture dummy); the ecology's tuning in data/sets/enemy_tuning.json | active |
| CM-content-enemies-and-npcs | content | design/content/enemies-and-npcs.md | — | planned |
| CM-systems-inventory-and-gear | systems | design/systems/inventory-and-gear.md | game/services/inventory.gd (the inventory service: the domain store, the stakes loop's tags, Analyze → the forge book → the forge, opt-in salvage, the bag and its upgrade API, the potion/food distinction, the reforge/augment refusal seams); the record and the roll engine in game/inventory/ (gear_record.gd the instance shape and event vocabulary, roll_engine.gd the band/pool/value dice over the rules set); the rules in data/sets/gear_rules.json (ladder, affix pools, source bands, forge formulas, bag steps) | active |
| CM-content-items-and-equipment | content | design/content/items-and-equipment.md | — | planned |
| CM-content-tilesets | content | design/content/tilesets.md | — | planned |
| CM-content-ui-art | content | design/content/ui-art.md | — | planned |
| CM-content-audio | content | design/content/audio.md | game/services/audio.gd (the audio service shell: music/sfx/voice bus layout and the one cue door over the cue table — empty until the Phase 5 audio rungs land cue content) | active |
| CM-systems-quests | systems | design/systems/quests.md | game/services/quests.gd (the quest service: the domain store, the board discipline, event intake, the spawn lock); the generator and the record in game/quests/ (quest_generator.gd, quest_record.gd); the generator's tuning in data/sets/quest_tuning.json | active |
| CM-systems-state-packets | systems | design/systems/state-packets.md | playtest/packets/packet.schema.json (the packet schema, v1) with its golden fixtures in playtest/packets/fixtures/; tools/validate_packets.py (the validator — schema plus per-kind/per-phase rules, the version refusal, the latest-packet view); the emission surface itself is roadmap 8.2, not yet built | active |
| CM-overview | overview | design/overview.md | — | planned |
| CM-systems-input | systems | design/systems/input.md | game/services/input.gd (the input service); the facades and mechanics in game/input/ (bind_table.gd the single home for binds, binds.gd, bind_pool.gd, bind_migrate.gd, letter_fit.gd, pad.gd, prompts.gd, look.gd, capture.gd) | active |
| CM-ui-menus-and-hud | ui | design/ui/menus-and-hud.md | game/menus/pause_menu.gd (the pause shell: the five pages in the settled order over flow's modal stack, the last-used page memory, the View shortcut); the shared chrome in game/menus/chrome/ (panel_frame, tab_strip, footer_strip, confirm_slip, list_row, frame_draw, menu_fade); the five pages in game/menus/pages/; game/ui/recap.gd (the recap screen: the run-end sequence, owned by flow's run-end leg and presented over its modal stack); game/menus/board_screen.gd (the notice board: the quest service's offers as posters, accept/abandon through the service's doors, hosted by the hub); game/menus/roster_screen.gd (the character roster home: list / select-by-leg / delete over the roster service, hosted by the title and the hub); game/menus/updates_screen.gd (the title's what's-new layer over the changelog mechanics' assembled releases) | active |
| CM-ui-report-bug | ui | design/ui/menus-and-hud.md (the Report Bug section) | game/services/bug_report.gd (the report client: the stable install id, the payload and its category discipline over the relay's accepted set, the state report in the relay's keys only, the crash marker and its scrubbed offered log, the send that outlives the menus, the plain-words outcomes); the Report Bug form as the Settings page's report layer in game/menus/pages/page_settings.gd | active |
| CM-ui-splash | ui | design/content/audio-visual-splash.md | game/spaces/splash.gd and game/spaces/splash.tscn (the credit splash: the portrait, the production line, the Shamelessly credit, the design's timing, skip on interact / pause / accept / click); game/spaces/fs_gate.gd and game/spaces/fs_gate.tscn (the web fullscreen gate: title-card layout, platform copy, the fullscreen gesture and Continue, once per browser session, web feature builds only); the boot sequence shows in game/services/flow.gd (boot → gate → splash → title) | active |
| CM-ui-character-creation | ui | design/ui/character-creation.md | game/services/roster.gd (the character roster plumbing: create / list / select / delete over the save service's character stores, selection through the campaign session lifecycle; the creator flow itself is Phase 9) | active |

## Skeleton rows (landed with the project skeleton)

| ID | Area | Design doc | Code | Status |
|---|---|---|---|---|
| CM-systems-boot | systems | design/systems/boot-and-flow.md | game/main.gd, game/main.tscn | active |
| CM-systems-flow | systems | design/systems/boot-and-flow.md | game/services/flow.gd (the closed leg set over spaces, the modal stack, the campaign session lifecycle); game/services/flow_loader.gd (the flow-owned loader/transition overlay: weighted milestones, never-backwards bar) | active |
| CM-systems-campaign | systems | design/systems/boot-and-flow.md | game/services/campaign.gd (the campaign session: live run/campaign state scoped per character, created at character choice, destroyed at title) | active |
| CM-systems-settings-profile | systems | design/systems/boot-and-flow.md | game/services/settings.gd (the settings/profile service: a facade over the profile store; loads and applies settings at boot) | active |
| CM-systems-loc | systems | design/systems/localization.md | game/services/loc.gd; string tables in data/strings/; translation pipeline tools/translate.py; subject-string ingest tools/ingest_strings.py | active |
| CM-systems-game-data | systems | design/architecture.md §3 | game/services/game_data.gd; per-subject files in data/subjects/; named sets in data/sets/; validator in tools/validate_data.py | active |
| CM-ui-spaces | ui | design/ui/menus-and-hud.md, design/ui/character-creation.md, design/world/hub.md | game/spaces/ (authored scenes: main menu, hub, character creator) | active |
| CM-systems-dungeon-entry | systems | design/systems/dungeon-generation.md | game/dungeon/dungeon_builder.gd (code-built floor entry; placeholder generation) | active |
| CM-content-depthdriver | content | design/content/content-pipeline.md | the coupled DepthDriver sibling checkout (protocol/coupling.md; its dd tooling runs from the prescribed venv ~/.venvs/depthdriver); the game's DepthDriver config and store live in depthdriver.toml and depthdriver/ at the repo root; export reader: CM-content | active |

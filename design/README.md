# Design index

This is the design work queue for the full game. Every document the full
game needs is listed here, grouped by area. Design comes before code: a
system's doc is written (and its open questions answered by Vira) before
its system is built.

Status key: **foundation** = written as part of the repo foundation;
**not started** = queued. Every queued doc exists as a stub naming the
questions it must answer — the stub is the queue entry, not a design.

Rules that apply to every doc here (from Vira's design-doc notes):

- Never name code file paths — reference codemap rows (`design/codemap.md`).
- Game design docs live here; agent protocol docs live in `protocol/`.
  Never mix the two in one file.
- A design choice that is Vira's and unmade stays an open question in the
  doc. It is never filled in by assumption.

## Foundation documents (in place)

| Doc | What it is |
|---|---|
| `architecture.md` | The settled architecture rules every system is designed under. |
| `codemap.md` | The one mapping from design areas to code; the only place code locations are named. |
| `changelog/` | The repo's change history: one plain-words entry per change in `changelog/unreleased/`, assembled into one file per release. The entry guide is `changelog/README.md`; the mechanics are settled in `protocol/changelog-mechanics.md`. |

## Overview

| Doc | Covers | Status |
|---|---|---|
| `overview.md` | Vision and pillars for the full game; what "full game" means now that the demo's non-goals are lifted. | not started |

## Systems (`systems/`)

| Doc | Covers | Status |
|---|---|---|
| `systems/data-model.md` | Where every kind of data lives: the subject-attachment split (DepthDriver records vs game-repo files), the per-subject file layer with schema and lookup, the domain-split stores, and the string-data shape. Written 2026-12-07 from settled decisions. | foundation |
| `systems/boot-and-flow.md` | Boot, flow, and the services layout that replaces the App hub. | not started |
| `systems/combat.md` | Combat core: feel pillars, hits, weapons as DepthDriver-fed data. Port with rework. Hand slots, starting configurations, the primary/special ability split, the one-equipped-special rule (set in the Abilities menu), and the feel pillars settled (2026-12-07); combat-data split and enemy-side scaling deferred to implementation. | not started |
| `systems/enemy-ai.md` | Enemy behaviour: roles, guardians, named monsters at full-game scale. Settled 2026-12-07: the demo's behaviour contracts carry (telegraph law, LOS aggro + hunt + leash flee-guarantee as one contract, the flee-for-reinforcements event with its spawn-placement law, the spawn ecology as one capped and XP-budgeted system with safe rooms always enemy-free, the boss ritual, boss poise as a named per-boss tunable, the one-shot guard recorded as intent); behaviour is primitives in code composed by per-subject behaviour blocks; six roles (Bruiser, Tank, Ranged, Mage, Support, Skirmisher — Summoner folded into Support's primitives, not a role); variety is a layered stack (biome rosters, per-type behaviour variants, one signature mechanic per 25-floor band) replacing palette/stat swaps, which are retired as a variety mechanism; the roster grows by bands (core 12 as the floors 1–25 backbone, 3–5 new types per band, retire nothing, ≥5 types per floor pool, role coverage per band — per-floor role quotas considered and not adopted); pack templates compose encounters, enemy bases first; boss grammar (guardians no phases, Gate Masters one phase shift or signature mechanic, the 25-floor additions and floor-100 big bad fully authored and multi-phase, floor-sharing separate rooms and sequential); named enemies are DepthDriver-driven (variant + name + size bump + drop bonus, per-band appearance budget, never guardians, the vanquish quest lock carried); enemies get proper authored death animations; HP orbs and potion recharge coexist (recharge much rarer than orbs — replacing orbs with recharge considered and not adopted; mana orbs stay, boss kills guarantee a recharge, pressure/ambush kills roll it at a reduced rate); traps obey the readability law, enemies trigger them and can be knocked in, trap kills credit in full; scaling shapes recorded with numbers deferred to implementation; NPCs are fixtures for now, with combat/action-capable NPCs explicitly not prohibited; the endgame cycle owes enemy design nothing new. | not started |
| `systems/dungeon-generation.md` | Procedural generation and streaming at full-game breadth. Port with rework. Finite biome descent settled — 100 floors, 20 biomes of 5, the demo's endless cycle kept as the endgame mode — with the carve discipline carried as pillars plus DepthDriver-compatibility, artistic-interest, and per-biome tweakability adjustments; boss placement settled (guardians every floor, Gate Masters at biome ends, added boss types every 25 floors, the final boss at floor 100); the placement roster carried and varied per biome; pacing settled as time-to-Extraction-Gate, not floor completion (all 2026-12-07). Water/fishing nodes settled as part of the DepthDriver-integration retune (2026-12-07). | not started |
| `systems/progression.md` | In-run and per-run progression: XP resolves at run end (extraction keeps all; death/Dispel keep a 20% fragment), hub and dungeon gain rates differ, combat skills + weapon proficiencies in two layers with paired XP, Combat Level as the per-style average, the demo's curve fully uncapped, one stat layer for telemetry and achievements. Settled 2026-12-07. | not started |
| `systems/meta-progression.md` | Cross-run permanent growth — thin meta settled 2026-12-07: no separate system and no meta currency; the settled pieces (permanent skill levels, deepest-floor unlocks, Soulshard guild upgrades, milestone-achievement bonuses, per-character hub growth) are the layer, and this doc coordinates them, owning the interaction rules and the bonus ledger. Bonuses are decided one by one — no standing horizontal-vs-power rule; everything per-character. | not started |
| `systems/quests.md` | The quest system as an expansion of the rolled-errand model. | not started |
| `systems/skills.md` | The Skills door doc: the nine-skill landscape — all standalone, no umbrella (corrected 2026-12-07): four gathering, four making, one production (Farming); a skill's levels unlock its recipes, with item gates by associated skill. Weapon abilities (not Skills) attach to types, with the primary/special split and the one-equipped-special rule settled. Points to one doc per skill, below. | not started |
| `systems/skills/crafting.md` | Crafting: a standalone making skill — crafts the gathering kits (from dungeon-dropped recipes) and general goods. Kit-making folded in 2026-12-07; the landscape has no umbrella (corrected 2026-12-07). | not started |
| `systems/skills/smithing.md` | Smithing: a standalone making skill. Split identity settled 2026-12-07 — the forge keeps gear-rolling; Smithing bends the forge and makes the non-gear metal list (tools, upgrades, fittings), learning its recipes Analyze-style. | not started |
| `systems/skills/cooking.md` | Cooking: a standalone making skill, fed by Fishing's catch and Farming's produce; recipes learned by trial and error, enemy drops, and NPC dialogue. Settled 2026-12-07. | not started |
| `systems/skills/alchemy.md` | Alchemy: a standalone making skill; crafts the potions (charge-based, recharged by drops from enemies and destructibles). Added 2026-12-07. | not started |
| `systems/skills/fishing.md` | Fishing: a gathering skill; feeds Cooking; quality-weighted catch table on a slow profile. Settled 2026-12-07. | not started |
| `systems/skills/woodcutting.md` | Woodcutting: a standalone gathering skill. Write-up basis settled 2026-12-07: a wood family per biome, primary + rare-secondary yields, depth-keyed grades, shared gathering XP profile; the demo's hit-based node system is the reference. | not started |
| `systems/skills/mining.md` | Mining: a standalone gathering skill. Write-up basis settled 2026-12-07: a mining family per biome, primary + rare-secondary yields, depth-keyed grades, shared gathering XP profile; the demo's hit-based node system is the reference. | not started |
| `systems/skills/foraging.md` | Foraging: a gathering skill — a dungeon gather system, the fourth gathering skill. Added 2026-12-07. | not started |
| `systems/skills/farming.md` | Farming: a production skill — time-based growing of Cooking and Crafting resources in a dedicated area of the Vylenheim hub. Added 2026-12-07. | not started |
| `systems/save.md` | Save shape for a campaign: slots, profiles, the playtest-profile pattern. One profile holding multiple characters, each with its own campaign, settled (2026-12-07); the profile holds settings and anything shared between characters — nothing is shared yet, and the profile is the designated home when that changes; run state persists, so a campaign carries a resumable run; versioning and migration settled as the full robust scheme (per-store schema versions, append-only migration steps, golden saves in CI, validate-after-migrate with atomic writes, checksums and rotating backups, unknown keys preserved, a minimum-supported-version floor); the demo's playtest fixtures carry; saves live in the signed-in Xbox profile's container, its specifics flagged for certification prep. | not started |
| `systems/inventory-and-gear.md` | Inventory, gear, and forge — including rarity above blue and endgame gear. Loadout slots, the gather equipment (tool+kit pairings and the pre-run lock), and mid-run weapon changes settled (2026-12-07). | not started |
| `systems/economy.md` | Currencies, vendors, and sinks at full-game depth. Sinks and resources settled (2026-12-07): hub construction and forge growth drive the sink side over a differentiated resource system — typed gather resources, each required for different purposes and gated by gathering skill level; roots are a working resource for other skills, dual-sourced from Woodcutting and Foraging; extraction banking with the mail-legal list, the vendor, the ghost shop, and the boss-chest guarantee carry; Soulshards (enemy-dropped) fund guild upgrades only, per character; a lossy conversion valve was considered and not adopted. | not started |
| `systems/input.md` | Input and binds, gamepad-first for Xbox. | not started |
| `systems/localization.md` | String externalization and the automated translation pipeline. The string layer settled and live (2026-12-07): JSON tables keyed identically per language, the dot-namespaced stable-key convention, the language registry (English source plus the nine starter languages as data), one-door lookup with active → source → fail-loud fallback, and validation counted by the boot data check. The pipeline is designed as shape (source strings out, translated sets in, a review step); partial/unreviewed translations at ship time and the subject-attached text-key junction stay open. | not started |
| `systems/state-packets.md` | The machine-readable state-packet contract the playtester consumes. | not started |

## World (`world/`)

| Doc | Covers | Status |
|---|---|---|
| `world/hub.md` | The hub — Vylenheim, a growing guild foothold settled 2026-12-07: starts as a camp and grows per character by milestone-gated construction (descent milestones unlock buildable tiers, typed resources execute them), with Soulshard guild upgrades as their own track at the guild. The demo's Placeholdia roster carries (Floor Crystal, forge/anvil, vendor, guild hall + receptionist, notice board, test dummy, dumpster) under the single-layout-spec discipline and the wake-block rule; new surfaces are Farming's dedicated area, the character roster/creation home, and the guild's upgrades surface. Within a tier, upgrading existing units comes before new construction. | not started |
| `world/biomes-and-regions.md` | Biomes and regions beyond the demo's one complex. Structure settled 2026-12-07: all 20 biomes get unique art/tilesets (art-family sharing considered and not adopted; each biome a full DepthDriver biome subject, so the lighting evaluation judges 20 unique looks); a strictly linear spine ordered by an ornate/diversity gradient — a simple classic dungeon at the start, unworldly biomes (a sky palace the named example) at the end, explicitly not a journey-downward narrative; per-biome difficulty bands with capstone spikes at biome ends and the 25-floor marks (scaling math deferred to implementation); title cards at biome transitions; run starts at any reached floor with biome starts as the primary bookmarks. The biome list itself is Vira's — the doc records the two register anchors and leaves the remaining slots open. | not started |
| `world/story-and-dialogue.md` | Story and dialogue at full-game scope. Settled 2026-12-07: a full narrative with branching dialogue (the audit's two-tier linear shape considered and not adopted) — chosen because branching is vital to exercise DepthDriver's dialogue systems at full complexity, making dialogue trees a real DD-integration surface, with the line-count × 9-language cost accepted. The demo's tone law carries verbatim as product law (light/irreverent surface, serious depths, never grimdark, contrast MUST be preserved). The lore's load-bearing mysteries (the crystal's origin, the living dungeon, floor 100's identity, death and return, the guild/lord arrangement) are recorded as questions; Vira settles the answers in the doc as she designs, and recorded answers are canon beats may not contradict. The demo's talk-pool system carries as the ambient layer — one format the branching system supports — and all dialogue text flows through the localization string layer by key. The cast carries (receptionist, vendor, ghost shopkeep — the shopkeep developed as the depths' voice) and grows by Vira's design. | not started |

## Content (`content/`)

| Doc | Covers | Status |
|---|---|---|
| `content/content-pipeline.md` | How the game consumes DepthDriver's export: the single reader and the contract. Integration rules settled (2026-12-07): export as the only content source with fail-loud validation and no silent fallback, the submodule/pin and upstream-fix rules, subject attachment at integration time, the testbed and paperdoll-testbed surfaces from the game's side, the state-packet surface's place in the integration, the dungeon-generation retune dependency, and the field-test/fidelity stance. | not started |
| `content/enemies-and-npcs.md` | Enemy, boss, and NPC content as DepthDriver subjects. Settled 2026-12-07: four subject types (enemy, sub-boss, boss, npc) at the demo's draw scales (1×/2×/4×); one subject is one enemy's full content set — art, stats, tunables, role, behaviour block, drop rolls — and the demo's three-file definition split is ditched explicitly; the core 12 and band additions are enemy subjects with their behaviour variants in the subject data, and biome rosters are carried with the biome's own record; Gate Masters are per-biome authored boss subjects (20), guardians are sub-boss subjects by promotion-with-a-twist (biome type + boss stats + one guardian-only variant), and the 25-floor additions plus the big bad are fully authored unique boss subjects; named enemies are authored DepthDriver content (variant + name + size bump + drop bonus), not runtime-rolled; authored death animations are required content on every enemy subject; NPC subjects carry art, dialogue/shop links, and tunables, with the training dummy recorded as an npc-side fixture subject (same hit model, no knockback, refills); content is framed by per-subject cost and the silhouette-is-the-hitbox rules (telegraph readable as silhouette, size a combat stat), with the sole/footprint question noted as a lighting-evaluation dependency, not a blocker. | not started |
| `content/items-and-equipment.md` | Item and equipment content as DepthDriver subjects. Gathering tools, kits, kit recipes, catches, and meals settled as content (2026-12-07); starting weapon types and the shield/tome/quiver off-hand types settled as content (2026-12-07). | not started |
| `content/tilesets.md` | Tileset production through DepthDriver, including seam work. | not started |
| `content/ui-art.md` | UI art as DepthDriver content. | not started |
| `content/audio.md` | Music and sound direction; generation through DepthDriver's audio setup. | not started |

## UI (`ui/`)

| Doc | Covers | Status |
|---|---|---|
| `ui/menus-and-hud.md` | Menus, pause pages, and HUD at full-game scope. The Abilities menu (setting the one equipped special) settled as a new page (2026-12-07). | not started |
| `ui/character-creation.md` | The character customization/creation flow — also the DepthDriver paperdoll testbed. The starting-weapon pick settled as part of this flow (2026-12-07). | not started |

## Graphics (`graphics/`)

| Doc | Covers | Status |
|---|---|---|
| `graphics/lighting.md` | Lighting and rendering. The demo's light-RT system is recorded as the baseline reference; Vira settled (2026-12-07) that the approach is evaluated — RT, real dynamic lighting, and hybrids — at DepthDriver-integration time, with the contrast law, the source roster, and squash-mark shadows all part of the evaluation rather than settled carries. Nothing about lighting is settled until the evaluation reports. | not started |

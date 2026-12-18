# Economy

Status: not started.

Currencies, resources, vendors, and sinks at full-game depth:
what the player earns, what it is for, and where it drains away
(codemap row: CM-systems-economy).
The economy feeds hub growth (`design/world/hub.md`) and the
forge (`design/systems/inventory-and-gear.md`), and it is bounded
by the progression shape in `design/systems/progression.md` and
the per-character campaign shape in `design/systems/save.md`.
Economy state lives in the domain stores under the pattern
`design/systems/data-model.md` and `design/systems/save.md`
settle — one store per domain, each owned by its domain's
service.

The demo's economy was deliberately shallow — a vendor and an
anvil, no sinks beyond them, no meta progression to feed — and
the demo has no economy doc; this doc is the designed economy
the audit called for. The decisions below are the full-game
shape settled in the economy talk-through; the demo's economy
behaviour is the starting point named at the end, not the
design.

## Settled: the sinks — hub construction and forge growth drive them

Decided (Vira, 2026-12-07, economy talk-through):

- **Hub construction and forge growth are the economy's
  driving sinks.** The demo's three sinks (vendor, forge, ghost
  shop) were shallow and nothing ate resources at late-game
  scale; these two are the scale answer.
- **Hub construction** spends gathered resources and gold on
  building and growing the hub. Hub growth is **per-character**
  (settled with the audit-flag rulings, 2026-12-07 — see the
  Soulshards section below), so construction is a per-campaign
  sink that keeps pace with a character's own gathering.
- **Forge growth** is the demo's proven sink grown up: forge
  costs grow into the **rarity ladder above blue** (the ladder
  itself is `design/systems/inventory-and-gear.md`'s design),
  so the forge keeps draining gold and materials as gear
  climbs. Analyze-gating ties that drain to dungeon play, as
  the demo's forge did.
- The carried vendor and ghost shop (below) remain sinks, but
  they are not the drivers; construction and forge growth are
  what the resource system is sized against.

## Settled: resources are differentiated — typed, purposed, skill-gated

Decided (Vira, 2026-12-07, economy talk-through):

- **Gather resources come in different types, and the types
  are not interchangeable.** Each type is **required for
  different things** — specific construction and forge
  purposes call for specific resources, so a surplus of one
  type does not substitute for a shortage of another.
- **Each type requires a different skill level to obtain.**
  Gathering is the gate: a resource type is earned through its
  gathering skill, and higher types sit behind higher levels
  of that skill. This is the resource side of the settled
  skill landscape — per-biome material identity and
  depth-keyed grade tiers (the gathering skills' docs) supply
  the types, and crafted-item gating by associated-skill level
  (`design/systems/skills.md`) is the same principle on the
  making side.
- Gold remains the general currency the typed resources
  convert into (through the vendor, below); the typed
  resources are the economy's substance, gold its lubricant.

## Settled: roots are a working resource, dual-sourced

Decided (Vira, 2026-12-07, economy talk-through):

- **Roots are a resource for other skills** — an input with
  real sinks in the skills that consume them, not the demo's
  sink-less banked resource. The audit flagged the demo's root
  as earning and banking with nothing that spends it; that
  shape does not carry.
- **Roots are obtainable from both Woodcutting and
  Foraging.** Two gathering skills yield them, so a character
  is not locked out of root-fed skills by their gathering
  build.

## Settled: the stakes loop and the carried vendors

Decided (Vira, 2026-12-07, economy talk-through; the shapes
are the demo's, carried):

- **Extraction is banking, and carried goods are AT RISK
  until then.** What a run carries out is only safe once
  extracted. The **mail-legal list** carries: ore, wood, root,
  gold, and bag items are mail-legal; **artifacts and forge
  holds are unmailable**. That split — goods yes, artifacts and
  holds no — is the extraction tension in one rule, and it
  carries unchanged.
- **The vendor carries** as the resource-to-gold converter
  plus consumables, with **restock-on-return** and its **free
  floor**: a limited free restock when the player returns
  broke, so the economy cannot soft-lock a campaign.
- **The ghost shop carries** as the run-only, in-dungeon gold
  sink — gold spent inside a run, on that run's terms.
- **The boss chest guarantee carries**: guardians and Gate
  Masters drop guaranteed equipment plus an Artifact, making
  boss floors reliable beats inside a random economy (boss
  placement is settled in
  `design/systems/dungeon-generation.md`).

## Settled: Soulshards — guild upgrades only, per character

Settled (Vira, 2026-12-07, design inbox and the audit-flag
rulings; recorded here as this doc's currency):

- **Soulshards are the enemy-dropped currency spent on guild
  upgrades — and on nothing else.** Their one use is settled;
  they do not compete with gold or with the typed resources.
- **Guild upgrades are per-character.** Each character's
  Soulshard balance and guild upgrade tree is their own, like
  hub growth: the profile holds settings and anything shared
  between characters, and **nothing is shared yet** (the save
  doc's settled shape). A veteran character's Soulshards do
  not fund a new character's guild.
- The name is **Soulshards** — renamed from "crystals" so the
  currency cannot be confused with the descent's transport
  crystals and the Floor Crystal, which keep the crystal name.

## Considered and not adopted: a conversion valve

Raised by the audit and **not adopted** (Vira, 2026-12-07,
economy talk-through): a lossy exchange that converts one
resource type into another at a bad rate, as a pressure valve
for surplus. With typed resources each having designed
purposes, surplus has somewhere to go by construction; the
valve is not needed and is recorded here so it does not
resurface as an economy gap.

## Questions this doc must still answer

- **The exact resource type list.** Which typed resources
  exist grows with the biomes and the gathering skills' docs;
  this doc settles the differentiated shape, not the roster.
- **Construction cost shapes.** What each stage of hub
  construction costs, in which resource types and gold, is
  open — it is sized with the hub doc's growth shape.
- **Gold's faucet rates.** How fast gold enters (enemy drops,
  vendor conversion prices, quest and chest rewards) against
  the settled sinks is tuning this doc owns but has not yet
  set.
- **Soulshard drop rates.** How often enemies drop Soulshards,
  and whether the rate varies by enemy or depth, is open;
  the guild upgrade costs they are tuned against belong to
  the hub and meta-progression design.
- **Pricing scale across the descent.** Vendor and forge
  prices across 100 floors — the curves, not the shapes,
  which are settled above.

## Demo reference

The demo's economy behaviour — gold, ore, wood, and root;
extraction banking with the mail-legal list; the vendor, the
anvil/forge, and the ghost shop as its only sinks — as
documented across the demo's design docs. A starting point,
not a design: the full game's economy above is built where
the demo deliberately had none.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14; the tunables ruling as she corrected it the same morning): the economy design settled here stands. The demo's tunables are not a blanket scrap — a lot of them will live in DepthDriver, and demo values may be ported over as reference where they would be handy as a baseline; she did not mean a full retune from zero.

# Named gamewide data sets

Gamewide data that attaches to no single subject lives here as
**named data sets** (design/systems/data-model.md): one JSON file
per set, a declared schema beside it (`<name>.schema.json`), and
access through the same game-data lookup as the per-subject files
(`get_set` / `get_set_value` in the game-data service, codemap row
CM-systems-game-data). Adding a set is adding a file pair — never a
code-as-data table.

Every set carries `schema_version`, the version of its schema it is
written against. Changing a schema bumps its version, and the new
version's description names how existing files move to it.

The starting sets, each grounded in a settled design doc:

- `descent_structure` — the finite descent's shape (100 floors, 20
  biomes of 5, milestone bosses every 25 floors, the final boss at
  floor 100), from design/systems/dungeon-generation.md.
- `quest_tuning` — the quest generator's tuning: the offer
  parameters (3 offers, one active at ship), template weights,
  the depth bands needs and rewards scale by, and the target
  pools quests draw from, from design/systems/quests.md. Pool
  entries are subject ids; the pools ship empty until
  DepthDriver content flows.
- `starting_configurations` — the six starting weapon
  configurations picked at character creation, from
  design/systems/combat.md. Its pieces are subject ids in
  data/subjects/; validation checks that every piece resolves.
- `progression` — the progression framework's numbers, from
  design/systems/progression.md: the XP curve (first step 100,
  doubling every 14 levels, fully uncapped), the run-end keep
  fraction (0.2), the per-venue gain rates, the flat kill bonus
  for Hitpoints/Defense, and the weapon pairing table (each
  weapon type's style and the partner skill its basic attacks
  feed).
- `gear_rules` — the gear system's rules, from
  design/systems/inventory-and-gear.md: the six-tier rarity
  ladder (bonus affix counts, base multipliers, forge lock
  counts), the affix table and the per-slot-family pools with
  their primaries, the explicit per-source rarity bands drops
  roll within, the forge's cost/time formulas and luck window,
  bag capacity and its upgrade steps, the forge's widening
  upgrades, and the salvage Smithing-XP table. The classes the
  rules roll for are DepthDriver subjects, never rows here.
- `gathering` — the gathering mechanics' shared numbers, from
  design/systems/skills.md and the four gathering skill docs:
  the one rate profile the four skills share (XP per hit, cast,
  and harvest, the depletion bonus, how yield chance scales
  with level and tool Quality), the material grade bands keyed
  to descent depth, the settled tool+kit pairings (Tackle Box,
  Lumber Toolsack, Prospector Kit), and one fixture node family
  per skill — the demo's mining and woodcutting reference
  numbers carried as the split. Per-biome families are
  DepthDriver subjects; the mechanics spawn nodes from records
  of this same shape.

- `recipes` — the making skills' recipe records, from
  design/systems/skills.md and the four making skill docs:
  each recipe's owning skill, its level requirement in that
  skill, an optional gate in the made item's associated
  skill, its inputs, its output, how it arrives (levels
  unlock recipes; Smithing learns Analyze-style; Cooking
  discovers by trial and error and is also taught by drops
  and dialogue; Crafting's kit recipes drop in dungeons),
  and the XP a make pays — plus Cooking's discovery failure
  food, the botched meal a failed experiment produces. The
  recipes here are framework fixtures; the makeable items
  themselves are DepthDriver subjects, and their full lists
  arrive as records of this same shape.

- `hub_growth` — the hub's growth model, from
  design/world/hub.md (with design/systems/economy.md's sinks
  and Soulshard currency): the construction table — each
  buildable entry's unit, whether it upgrades an existing
  unit or is new construction, its tier, the entry it
  requires first, the descent milestone that opens it
  (deepest-floor bands, and biomes out-levelled under
  progression's determination — the Gate Master beats), its
  typed-resource costs and gold, and its effects as data (an
  inventory upgrade applied through the inventory service's
  door, or an unlock flag the built state grants) — and the
  guild upgrades track, Soulshard-priced on its own terms.
  The tier list, costs, and guild upgrade list shipped here
  are framework fixtures: the docs leave the tables open,
  and the real tables arrive as records of this same shape.

Validation runs two ways, on the same rules: `tools/validate_data.py`
is the mechanical prove gate, and the game enforces a mirror of the
schemas at load, reporting violations through the boot smoke's
`data_problems` count.

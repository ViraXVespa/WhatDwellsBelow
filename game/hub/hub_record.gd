class_name HubRecord
extends RefCounted

## The hub growth record (design/world/hub.md,
## CM-world-hub; the sinks and the Soulshard currency are
## design/systems/economy.md's, the per-bonus discipline
## design/systems/meta-progression.md's).
##
## Two record shapes, both gamewide data — the `hub_growth`
## named set (data/sets/) — in the fixture sense the recipes
## set's records are: the systems are built and proven against
## these, and the real tables (hub.md leaves the tier list,
## the costs, and the guild upgrade list OPEN) arrive as
## records of this same shape when the design lands. This
## module is the shapes' one home: the vocabularies, and the
## validators the set's mirror check and the service both run.
##
## A CONSTRUCTION entry: the unit it grows, whether it
## upgrades a unit the hub already has or is new construction
## (hub.md's growth principle — within a tier, upgrading comes
## before new construction — is stated over this field), its
## tier, the entry that must be built before it (`requires`,
## "" for none), the descent MILESTONE that opens it, its
## typed-resource costs (plus gold — see the service's header
## for the wallet seam), and its EFFECTS.
##
## A milestone is one of the descent's own beats, in the two
## shapes the landed systems can already read off the
## progression record (hub.md's milestone set — Gate Masters,
## the 25/50/75 bosses, the big bad, deepest-floor bands —
## expressed through them):
## - "deepest_floor" {floor}: the character's deepest floor
##   has reached `floor`. The boss beats ride this shape: the
##   stairs stay locked until a floor's boss falls
##   (dungeon-generation.md), so standing on floor 26 IS
##   having beaten the floor-25 boss.
## - "biome_outlevelled" {biome, final_floor}: the character
##   out-levels the named biome under progression's own
##   determination — deepest floor past the biome's final
##   floor, which under the stairs rule means its Gate Master
##   has fallen. The biome id and its final floor ride the
##   record (biome spans are content, not framework — the
##   caller-supplied-definitions pattern progression itself
##   documents).
##
## A GUILD UPGRADE entry: its Soulshard price, the guild
## entry that must be owned before it (`requires`), and its
## effects. The track is its own (hub.md): no milestone, no
## construction gate — Soulshards buy guild function on their
## own terms.
##
## EFFECTS are data, never code paths — a closed vocabulary
## of what built/purchased state grants, read by other
## systems through their own doors:
## - "inventory_upgrade" {upgrade}: one of the gear rules
##   set's bag steps or forge widenings, applied through the
##   inventory service's apply_upgrade door (bag capacity,
##   forge caps and lanes derive from the applied set there).
## - "unlock" {flag}: a named availability the built state
##   grants — the farming area is the doc's example — read
##   through the hub service's is_unlocked door by the
##   systems and screens that consume it.
## An effect carries exactly the field its kind names; the
## other field is "".

## What a construction entry does to its unit: deepens a unit
## the hub already has, or builds a genuinely new one.
const KIND_UPGRADE := "upgrade"
const KIND_NEW := "new"
const ENTRY_KINDS: Array[String] = [KIND_UPGRADE, KIND_NEW]

## The milestone shapes (see the header).
const MILESTONE_DEEPEST_FLOOR := "deepest_floor"
const MILESTONE_BIOME_OUTLEVELLED := "biome_outlevelled"
const MILESTONE_KINDS: Array[String] = [
	MILESTONE_DEEPEST_FLOOR, MILESTONE_BIOME_OUTLEVELLED,
]

## The effect vocabulary (see the header).
const EFFECT_INVENTORY_UPGRADE := "inventory_upgrade"
const EFFECT_UNLOCK := "unlock"
const EFFECT_KINDS: Array[String] = [
	EFFECT_INVENTORY_UPGRADE, EFFECT_UNLOCK,
]

## Events the hub systems emit, in the established style
## (the inventory and making services' dictionaries are the
## pattern; the state-packet stream carries the same names).
const EVENT_CONSTRUCTION_BUILT := "construction_built"
const EVENT_GUILD_UPGRADE_PURCHASED := "guild_upgrade_purchased"
const EVENT_SOULSHARDS_AWARDED := "soulshards_awarded"


## Validate one construction entry whole. Returns the
## problems (empty = valid) — the game-data mirror, the set's
## own discipline, and the service's config check all run
## this, so a malformed entry fails the same way everywhere.
## Cross-entry rules (unique ids, `requires` naming a real
## entry) are the callers' — they need the whole table.
static func validate_construction(entry: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not GearRecord.is_id(str(entry.get("id", ""))):
		problems.append("construction id must be a kebab-case id")
	if not GearRecord.is_id(str(entry.get("unit", ""))):
		problems.append("construction unit must be a kebab-case unit id")
	if not ENTRY_KINDS.has(str(entry.get("kind", ""))):
		problems.append("construction kind must be one of %s" % ", ".join(ENTRY_KINDS))
	if not GearRecord.is_int_value(entry.get("tier")) \
			or int(entry.get("tier", 0)) < 1:
		problems.append("construction tier must be a positive integer")
	var requires := str(entry.get("requires", ""))
	if requires != "" and not GearRecord.is_id(requires):
		problems.append("construction requires must be a kebab-case id or empty")
	if requires != "" and requires == str(entry.get("id", "")):
		problems.append("a construction entry cannot require itself")
	problems.append_array(validate_milestone(entry.get("milestone")))
	problems.append_array(validate_costs(entry.get("costs")))
	if not GearRecord.is_int_value(entry.get("gold")) \
			or int(entry.get("gold", -1)) < 0:
		problems.append("construction gold must be a non-negative integer")
	problems.append_array(validate_effects(entry.get("effects")))
	return problems


## Validate one guild upgrade entry whole (see
## validate_construction for the discipline).
static func validate_guild_upgrade(entry: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not GearRecord.is_id(str(entry.get("id", ""))):
		problems.append("guild upgrade id must be a kebab-case id")
	if not GearRecord.is_int_value(entry.get("soulshard_cost")) \
			or int(entry.get("soulshard_cost", 0)) < 1:
		problems.append("guild upgrade soulshard_cost must be a positive integer")
	var requires := str(entry.get("requires", ""))
	if requires != "" and not GearRecord.is_id(requires):
		problems.append("guild upgrade requires must be a kebab-case id or empty")
	if requires != "" and requires == str(entry.get("id", "")):
		problems.append("a guild upgrade cannot require itself")
	problems.append_array(validate_effects(entry.get("effects")))
	return problems


## One milestone's shape: the fields its kind reads must be
## set, and the fields it does not read must be at their
## neutral values — a record never carries a half-stated
## milestone another reader could misread.
static func validate_milestone(milestone: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(milestone) != TYPE_DICTIONARY:
		problems.append("milestone must be a record")
		return problems
	var row: Dictionary = milestone
	var kind := str(row.get("kind", ""))
	if not MILESTONE_KINDS.has(kind):
		problems.append("milestone kind must be one of %s" % ", ".join(MILESTONE_KINDS))
		return problems
	match kind:
		MILESTONE_DEEPEST_FLOOR:
			if not GearRecord.is_int_value(row.get("floor")) \
					or int(row.get("floor", 0)) < 1:
				problems.append("a deepest_floor milestone needs a positive floor")
			if str(row.get("biome", "")) != "" \
					or int(row.get("final_floor", 0)) != 0:
				problems.append("a deepest_floor milestone carries no biome fields")
		MILESTONE_BIOME_OUTLEVELLED:
			if not GearRecord.is_id(str(row.get("biome", ""))):
				problems.append("a biome_outlevelled milestone names its biome")
			if not GearRecord.is_int_value(row.get("final_floor")) \
					or int(row.get("final_floor", 0)) < 1:
				problems.append("a biome_outlevelled milestone needs the biome's positive final floor")
			if int(row.get("floor", 0)) != 0:
				problems.append("a biome_outlevelled milestone carries no floor field")
	return problems


## The typed-resource costs: a non-empty list of {item,
## count} rows, each item named once — the shape the making
## system's inputs already use, so a cost reads the same way
## everywhere.
static func validate_costs(costs: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(costs) != TYPE_ARRAY or (costs as Array).is_empty():
		problems.append("costs must be a non-empty list of {item, count}")
		return problems
	var seen: Dictionary = {}
	for entry in costs:
		if typeof(entry) != TYPE_DICTIONARY:
			problems.append("costs are {item, count} records")
			return problems
		var row: Dictionary = entry
		if not GearRecord.is_id(str(row.get("item", ""))):
			problems.append("cost item must be a kebab-case material id")
		if not GearRecord.is_int_value(row.get("count")) \
				or int(row.get("count", 0)) < 1:
			problems.append("cost count must be a positive integer")
		if seen.has(str(row.get("item", ""))):
			problems.append("cost '%s' is named twice" % str(row.get("item", "")))
		seen[str(row.get("item", ""))] = true
	return problems


## The effect list: non-empty, each effect of a known kind
## carrying exactly its own field.
static func validate_effects(effects: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(effects) != TYPE_ARRAY or (effects as Array).is_empty():
		problems.append("effects must be a non-empty list of effect records")
		return problems
	for entry in effects:
		if typeof(entry) != TYPE_DICTIONARY:
			problems.append("effects are records")
			return problems
		var row: Dictionary = entry
		var kind := str(row.get("kind", ""))
		if not EFFECT_KINDS.has(kind):
			problems.append("effect kind must be one of %s" % ", ".join(EFFECT_KINDS))
			continue
		match kind:
			EFFECT_INVENTORY_UPGRADE:
				if not GearRecord.is_id(str(row.get("upgrade", ""))):
					problems.append("an inventory_upgrade effect names its upgrade id")
				if str(row.get("flag", "")) != "":
					problems.append("an inventory_upgrade effect carries no flag")
			EFFECT_UNLOCK:
				if not GearRecord.is_id(str(row.get("flag", ""))):
					problems.append("an unlock effect names its flag")
				if str(row.get("upgrade", "")) != "":
					problems.append("an unlock effect carries no upgrade")
	return problems

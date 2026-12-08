class_name GearRecord
extends RefCounted

## The gear instance record (design/systems/inventory-and-gear.md,
## CM-systems-inventory-and-gear).
##
## A specific piece's rolled state — its class, item level,
## rarity, Quality, Luck, and affix rows — is per-instance state:
## neither subject data nor gamewide data (the doc's data split).
## Instances live in the inventory domain store as plain
## dictionaries of this shape; this module is the shape's one
## home — the field list, the vocabularies, and the validator the
## store's own validator runs over every instance it persists.
##
## Combat reads only a piece's affix rows (the doc's roll
## machinery): every row is {id, value}, the value already the
## rolled `base(item level, rarity) × Quality × Luck` product.
## Legacy flat-key affix state is ditched by design — rows are
## the only representation, from the start.
##
## A piece's class is a DepthDriver subject. The record carries
## the class id and validates it by SHAPE only (a kebab-case id),
## never for existence — the same discipline as the quest
## record's target_subject: DD content does not flow yet, and a
## class's game-side properties arrive with its subject record
## through the export, not from a second registry here.

## The six-tier ladder (inventory-and-gear.md; Vira's
## construction). Index in this list is the tier's rank.
const RARITIES: Array[String] = [
	"white", "green", "blue", "purple", "orange", "red",
]

## What kind of thing an instance is. The potion/food distinction
## is locked by the doc: a potion is equipment (a charged slot),
## a food is a stack. Artifacts are run-only set items; uniques
## are authored pieces at the ladder's top.
const KIND_GEAR := "gear"
const KIND_POTION := "potion"
const KIND_FOOD := "food"
const KIND_ARTIFACT := "artifact"
const KIND_UNIQUE := "unique"
## A gathered material (ore, wood, a catch, a herb): cargo, not
## gear — a stack counted in `count`, like food, but it rides the
## stakes loop the way gear does: what a run gathers is AT RISK
## until it is mailed or extracted, because it is exactly what
## the loop is about (the mail-legal list is ore, wood, root,
## gold, and bag items — economy.md owns the list).
const KIND_MATERIAL := "material"
const KINDS: Array[String] = [
	KIND_GEAR, KIND_POTION, KIND_FOOD, KIND_ARTIFACT, KIND_UNIQUE,
	KIND_MATERIAL,
]

## Where an instance sits. The bag is what a run carries (and
## what death can take); the bank is hub storage; a hold is a
## forged hold — the only death-proof gear; a starter is the
## white/starter path's permanent piece for its type; the anvil
## holds a finished forge batch awaiting the results screen's
## hold picks.
const LOC_BAG := "bag"
const LOC_BANK := "bank"
const LOC_HOLD := "hold"
const LOC_STARTER := "starter"
const LOC_ANVIL := "anvil"
const LOCATIONS: Array[String] = [
	LOC_BAG, LOC_BANK, LOC_HOLD, LOC_STARTER, LOC_ANVIL,
]

## The slot families gear rolls for — the pool families of the
## gear rules set (mirrored in game_data.gd's GEAR_SLOT_FAMILIES).
const SLOT_FAMILIES: Array[String] = [
	"weapon", "armor", "tool", "shield", "tome", "quiver",
]

## Events the inventory system emits, in the established style
## (the quest system's emitted dictionaries are the pattern; the
## state-packet stream carries the same names). Operations return
## them and the service's outbox collects them for drains.
const EVENT_ITEM_PICKED_UP := "item_picked_up"
const EVENT_MATERIAL_RECEIVED := "material_received"
const EVENT_MATERIAL_CONSUMED := "material_consumed"
const EVENT_ITEM_ANALYZED := "item_analyzed"
const EVENT_ITEM_FORGED := "item_forged"
const EVENT_FORGE_COMPLETED := "forge_completed"
const EVENT_ITEM_SALVAGED := "item_salvaged"
const EVENT_ITEM_LOST := "item_lost"
const EVENT_POTION_RECHARGED := "potion_recharged"
const EVENT_STARTER_SET := "starter_set"
const EVENT_STARTER_CONVERTED := "starter_converted"

## Every field an instance carries, in one list — the store
## validator and the golden-save test both pin against it.
const FIELDS: Array[String] = [
	"id", "class_id", "slot", "type", "kind", "item_level",
	"rarity", "quality", "luck", "affixes", "location", "at_risk",
	"set_id", "selectable_starter", "charges", "charge_cap",
	"heal_amount", "heal_speed", "count",
]


## A fresh instance skeleton with the neutral values; callers
## (the roll engine, the service's receive doors) fill the rolled
## or authored parts in. `id` is assigned by the service when the
## instance enters the store.
static func blank() -> Dictionary:
	return {
		"id": "", "class_id": "", "slot": "", "type": "",
		"kind": KIND_GEAR, "item_level": 1, "rarity": "",
		"quality": 1.0, "luck": 1.0, "affixes": [],
		"location": LOC_BAG, "at_risk": false, "set_id": "",
		"selectable_starter": false, "charges": 0, "charge_cap": 0,
		"heal_amount": 0.0, "heal_speed": 0.0, "count": 1,
	}


## A class descriptor is what a roll is made FROM: the class id
## plus the class properties the machinery reads — its slot
## family and type (the forge book's key parts), whether it is
## one of the selectable starting classes (the white path), and,
## for potion kinds, the authored heal profile and charge cap.
## In production the descriptor is built from the class's
## DepthDriver subject record at the export seam; the machinery
## validates its shape here and never asks where it came from.
static func validate_descriptor(descriptor: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not is_id(str(descriptor.get("class_id", ""))):
		problems.append("descriptor class_id must be a kebab-case subject id")
	if not SLOT_FAMILIES.has(str(descriptor.get("slot", ""))):
		problems.append("descriptor slot must be one of the slot families")
	if not is_id(str(descriptor.get("type", ""))):
		problems.append("descriptor type must be a kebab-case item type")
	return problems


## The store validator's per-instance half: the full field list
## with the right kinds, the vocabularies respected, and the
## doc's invariants — rolled kinds carry a ladder rarity, the
## rest carry none; only gear and material cargo in the bag or
## bank can be at risk (holds, starters, and artifacts never
## are); a potion's charges never exceed its cap.
static func validate_instance(instance: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for field in FIELDS:
		if not instance.has(field):
			problems.append("instance is missing field '%s'" % field)
			return problems
	if not is_id(str(instance["id"])):
		problems.append("instance id must be a kebab-case id")
	if not is_id(str(instance["class_id"])):
		problems.append("instance class_id must be a kebab-case subject id")
	if not SLOT_FAMILIES.has(str(instance["slot"])):
		problems.append("instance slot must be one of the slot families")
	if not is_id(str(instance["type"])):
		problems.append("instance type must be a kebab-case item type")
	var kind := str(instance["kind"])
	if not KINDS.has(kind):
		problems.append("instance kind must be one of %s" % ", ".join(KINDS))
	if not is_int_value(instance["item_level"]) or int(instance["item_level"]) < 1:
		problems.append("instance item_level must be a positive integer")
	var rarity := str(instance["rarity"])
	if kind in [KIND_GEAR, KIND_UNIQUE]:
		if not RARITIES.has(rarity):
			problems.append("a %s instance's rarity must be a ladder tier" % kind)
	elif rarity != "":
		problems.append("a %s instance carries no ladder rarity" % kind)
	for field in ["quality", "luck", "heal_amount", "heal_speed"]:
		if typeof(instance[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(instance[field]) < 0.0:
			problems.append("instance %s must be a non-negative number" % field)
	if typeof(instance["affixes"]) != TYPE_ARRAY:
		problems.append("instance affixes must be a list of rows")
	else:
		var seen: Dictionary = {}
		for row in instance["affixes"]:
			if typeof(row) != TYPE_DICTIONARY \
					or not is_affix_id(str((row as Dictionary).get("id", ""))) \
					or typeof((row as Dictionary).get("value")) not in [TYPE_INT, TYPE_FLOAT]:
				problems.append("affix rows are {id, value} with an affix id and a number")
				break
			var affix_id := str((row as Dictionary)["id"])
			# The no-duplicate rule and its exception, as a store
			# invariant: Damage and Defense may appear twice (the
			# primary plus one bonus re-roll); nothing else may
			# repeat at all.
			var allowed := 2 if affix_id in ["damage", "defense"] else 1
			seen[affix_id] = int(seen.get(affix_id, 0)) + 1
			if int(seen[affix_id]) > allowed:
				problems.append("affix '%s' appears more often than the rules allow" % affix_id)
	if not LOCATIONS.has(str(instance["location"])):
		problems.append("instance location must be one of %s" % ", ".join(LOCATIONS))
	if typeof(instance["at_risk"]) != TYPE_BOOL:
		problems.append("instance at_risk must be a boolean")
	elif bool(instance["at_risk"]):
		if str(instance["location"]) not in [LOC_BAG, LOC_BANK]:
			problems.append("only a bag or bank piece can be at risk")
		if kind not in [KIND_GEAR, KIND_UNIQUE, KIND_MATERIAL]:
			problems.append("a %s instance is never at risk" % kind)
	if str(instance["set_id"]) != "" and not is_id(str(instance["set_id"])):
		problems.append("instance set_id must be a kebab-case id or empty")
	if typeof(instance["selectable_starter"]) != TYPE_BOOL:
		problems.append("instance selectable_starter must be a boolean")
	for field in ["charges", "charge_cap", "count"]:
		if not is_int_value(instance[field]) or int(instance[field]) < 0:
			problems.append("instance %s must be a non-negative integer" % field)
	if int(instance["count"]) < 1:
		problems.append("instance count must be at least 1")
	if kind == KIND_POTION and int(instance["charges"]) > int(instance["charge_cap"]):
		problems.append("a potion's charges never exceed its cap")
	return problems


## The ladder rank of a tier, or -1 for a non-tier.
static func rarity_rank(rarity: String) -> int:
	return RARITIES.find(rarity)


## JSON numbers arrive as floats from Godot's parser; an
## integer field is a whole number under either storage type
## (the game-data layer's discipline, mirrored here).
static func is_int_value(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return float(value) == floor(float(value))
	return false


## Kebab-case id shape — the same discipline the game-data layer
## applies to subject ids (letters, digits, single hyphens,
## never leading/trailing).
static func is_id(id: String) -> bool:
	if id.is_empty():
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "-":
			return false
	return not id.begins_with("-") and not id.ends_with("-")


## Affix ids are snake_case identifiers (life_steal,
## cooldown_reduction) — the rules set's own vocabulary, not
## subject ids, so they follow the identifier shape instead.
static func is_affix_id(id: String) -> bool:
	if id.is_empty():
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_":
			return false
	return not id.begins_with("_") and not id.ends_with("_")

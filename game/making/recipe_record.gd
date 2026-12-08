class_name RecipeRecord
extends RefCounted

## The recipe record (design/systems/skills.md and the four
## making skill docs: crafting.md, smithing.md, cooking.md,
## alchemy.md).
##
## A recipe is a record: an id, the making skill that owns it,
## a level requirement in that skill, the inputs it consumes,
## the output it produces, and how it ARRIVES. Records are
## gamewide data — the `recipes` named set (data/sets/) — in
## the fixture sense the gathering set's families are: the
## mechanics are built and proven against these, and the full
## recipe content (the makeable items themselves are
## DepthDriver subjects, per the smithing doc's subject split)
## arrives as records of this same shape when content flows.
## This module is the shape's one home: the vocabularies, the
## validator the set's mirror check and the service both run,
## and the discovery key cooking's trial and error matches on.
##
## Arrival is per-skill identity, settled in the docs so each
## making skill teaches a different rule for growing its list:
## - "level"    the landscape rule (crafting.md): a skill's
##              levels unlock its recipes. Level arrival is
##              DERIVED from the character's level — it is
##              never taught and never stored.
## - "analyze"  Smithing's rule: analyzing an item teaches the
##              recipes that name it in `learn_from`.
## - "discovery" Cooking's rule: trial and error — attempting
##              the recipe's exact ingredient set teaches it.
## - "drop"     a recipe item drops (Crafting's kit recipes in
##              dungeons; Cooking's enemy drops) and is taught
##              through the teach door when the loot lands.
## - "dialogue" taught through the same door when NPC dialogue
##              unlocks it (Cooking's third source).
## The validator enforces the two identities the docs state
## outright — analyze is Smithing's (and names what is
## analyzed), discovery is Cooking's — and leaves drop and
## dialogue to the skills the docs give them to.
##
## An item a recipe makes can ALSO be gated by a level
## requirement in the item's ASSOCIATED skill (the landscape
## rule: a pickaxe is made by Smithing and can be gated on
## Mining; a kit for a gathering skill can ask for depth in
## that skill before Crafting may make it). That gate rides
## the recipe as `gate_skill` / `gate_level`, separate from
## the recipe's own level requirement in its making skill.

## The four making skills (the making third of the nine).
const SKILLS: Array[String] = [
	"crafting", "smithing", "cooking", "alchemy",
]

## How a recipe arrives (see the header). Level arrival is
## derived, never taught; the other four are teach sources.
const ARRIVAL_LEVEL := "level"
const ARRIVAL_ANALYZE := "analyze"
const ARRIVAL_DISCOVERY := "discovery"
const ARRIVAL_DROP := "drop"
const ARRIVAL_DIALOGUE := "dialogue"
const ARRIVALS: Array[String] = [
	ARRIVAL_LEVEL, ARRIVAL_ANALYZE, ARRIVAL_DISCOVERY,
	ARRIVAL_DROP, ARRIVAL_DIALOGUE,
]
## The sources a teach door can carry (level is not one).
const TEACH_SOURCES: Array[String] = [
	ARRIVAL_ANALYZE, ARRIVAL_DISCOVERY, ARRIVAL_DROP, ARRIVAL_DIALOGUE,
]

## What a recipe's output is. Materials, food, and potions are
## bag things and land through the inventory service's doors;
## a potion refill tops up held potion instances' charges;
## tools, kits, and fittings are the making store's own
## records (the gathering loadout consumes the tool and kit
## records directly — see the making service's header).
const OUTPUT_MATERIAL := "material"
const OUTPUT_FOOD := "food"
const OUTPUT_POTION := "potion"
const OUTPUT_POTION_REFILL := "potion_refill"
const OUTPUT_TOOL := "tool"
const OUTPUT_KIT := "kit"
const OUTPUT_FITTING := "fitting"
const OUTPUT_KINDS: Array[String] = [
	OUTPUT_MATERIAL, OUTPUT_FOOD, OUTPUT_POTION,
	OUTPUT_POTION_REFILL, OUTPUT_TOOL, OUTPUT_KIT, OUTPUT_FITTING,
]

## Events the making system emits, in the established style
## (the inventory and gathering services' dictionaries are the
## pattern; the state-packet stream carries the same names).
const EVENT_RECIPE_LEARNED := "recipe_learned"
const EVENT_RECIPE_CRAFTED := "recipe_crafted"
const EVENT_EXPERIMENT_FAILED := "experiment_failed"
const EVENT_POTION_REFILLED := "potion_refilled"


## Validate one recipe record whole. Returns the problems
## (empty = valid) — the game-data mirror, the set's own
## discipline, and the service's config check all run this, so
## a malformed recipe fails the same way everywhere.
static func validate_recipe(recipe: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not GearRecord.is_id(str(recipe.get("id", ""))):
		problems.append("recipe id must be a kebab-case id")
	var skill := str(recipe.get("skill", ""))
	if not SKILLS.has(skill):
		problems.append("recipe skill must be one of the four making skills")
	if not GearRecord.is_int_value(recipe.get("level_requirement")) \
			or int(recipe.get("level_requirement", 0)) < 1:
		problems.append("recipe level_requirement must be a positive integer")
	var gate_skill := str(recipe.get("gate_skill", ""))
	var gate_level: Variant = recipe.get("gate_level", 0)
	if gate_skill != "" and not ProgressionService.SKILLS.has(gate_skill):
		problems.append("recipe gate_skill must be one of the nine skills or empty")
	if not GearRecord.is_int_value(gate_level) or int(gate_level) < 0:
		problems.append("recipe gate_level must be a non-negative integer")
	elif int(gate_level) > 0 and gate_skill == "":
		problems.append("recipe gate_level names no gate_skill to read it against")
	var arrival := str(recipe.get("arrival", ""))
	if not ARRIVALS.has(arrival):
		problems.append("recipe arrival must be one of %s" % ", ".join(ARRIVALS))
	var learn_from := str(recipe.get("learn_from", ""))
	if arrival == ARRIVAL_ANALYZE:
		if skill != "smithing":
			problems.append("analyze arrival is Smithing's rule (smithing.md)")
		if not GearRecord.is_id(learn_from):
			problems.append("an analyze recipe names the class its analysis teaches from in learn_from")
	elif learn_from != "":
		problems.append("learn_from belongs to analyze recipes only")
	if arrival == ARRIVAL_DISCOVERY and skill != "cooking":
		problems.append("discovery arrival is Cooking's rule (cooking.md)")
	if typeof(recipe.get("xp")) not in [TYPE_INT, TYPE_FLOAT] \
			or float(recipe.get("xp", -1.0)) < 0.0:
		problems.append("recipe xp must be a non-negative number")
	problems.append_array(_validate_inputs(recipe.get("inputs")))
	problems.append_array(_validate_output(recipe.get("output")))
	return problems


static func _validate_inputs(inputs: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(inputs) != TYPE_ARRAY or (inputs as Array).is_empty():
		problems.append("recipe inputs must be a non-empty list of {item, count}")
		return problems
	var seen: Dictionary = {}
	for entry in inputs:
		if typeof(entry) != TYPE_DICTIONARY:
			problems.append("recipe inputs are {item, count} records")
			return problems
		var row: Dictionary = entry
		if not GearRecord.is_id(str(row.get("item", ""))):
			problems.append("recipe input item must be a kebab-case material id")
		if not GearRecord.is_int_value(row.get("count")) \
				or int(row.get("count", 0)) < 1:
			problems.append("recipe input count must be a positive integer")
		if seen.has(str(row.get("item", ""))):
			problems.append("recipe input '%s' is named twice" % str(row.get("item", "")))
		seen[str(row.get("item", ""))] = true
	return problems


static func _validate_output(output: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(output) != TYPE_DICTIONARY:
		problems.append("recipe output must be a record")
		return problems
	var out: Dictionary = output
	var kind := str(out.get("kind", ""))
	if not OUTPUT_KINDS.has(kind):
		problems.append("recipe output kind must be one of %s" % ", ".join(OUTPUT_KINDS))
		return problems
	if not GearRecord.is_id(str(out.get("class_id", ""))):
		problems.append("recipe output class_id must be a kebab-case id")
	match kind:
		OUTPUT_MATERIAL, OUTPUT_FOOD, OUTPUT_POTION:
			if not GearRecord.is_int_value(out.get("count")) \
					or int(out.get("count", 0)) < 1:
				problems.append("a %s output needs a positive count" % kind)
		OUTPUT_POTION_REFILL:
			if not GearRecord.is_int_value(out.get("charges")) \
					or int(out.get("charges", 0)) < 1:
				problems.append("a potion_refill output needs a positive charges count")
		OUTPUT_TOOL:
			if not GatherNode.SKILLS.has(str(out.get("skill", ""))):
				problems.append("a tool output's skill must be one of the four gathering skills")
			if not GearRecord.is_id(str(out.get("tool_family", ""))):
				problems.append("a tool output's tool_family must be a kebab-case tool id")
			if not GearRecord.is_int_value(out.get("gate_level")) \
					or int(out.get("gate_level", 0)) < 0:
				problems.append("a tool output's gate_level must be a non-negative integer")
			if out.has("quality") and (typeof(out["quality"]) not in [TYPE_INT, TYPE_FLOAT]
					or float(out["quality"]) <= 0.0):
				problems.append("a tool output's quality must be a positive number")
	if kind in [OUTPUT_FOOD, OUTPUT_POTION]:
		for field in ["heal_amount", "heal_speed"]:
			if typeof(out.get(field)) not in [TYPE_INT, TYPE_FLOAT] \
					or float(out.get(field, -1.0)) < 0.0:
				problems.append("a %s output needs a non-negative %s" % [kind, field])
	if kind == OUTPUT_POTION:
		if not GearRecord.is_int_value(out.get("charge_cap")) \
				or int(out.get("charge_cap", 0)) < 1:
			problems.append("a potion output needs a positive charge_cap")
	return problems


## The canonical key of an ingredient multiset — sorted
## "item:count" pairs — the form cooking's trial and error
## matches attempted combinations against recipe inputs in.
## Two ingredient lists with the same key are the same
## combination, whatever order they were stated in.
static func combination_key(inputs: Array) -> String:
	var counts: Dictionary = {}
	for entry in inputs:
		var item := ""
		var count := 1
		if typeof(entry) == TYPE_DICTIONARY:
			item = str((entry as Dictionary).get("item", ""))
			count = int((entry as Dictionary).get("count", 1))
		else:
			item = str(entry)
		if item == "":
			continue
		counts[item] = int(counts.get(item, 0)) + count
	var items := counts.keys()
	items.sort()
	var parts: Array[String] = []
	for item in items:
		parts.append("%s:%d" % [str(item), int(counts[item])])
	return ",".join(parts)

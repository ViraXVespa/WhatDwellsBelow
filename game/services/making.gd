class_name MakingService
extends RefCounted

## The making skills' systems (design/systems/skills.md and
## the four making skill docs: crafting.md, smithing.md,
## cooking.md, alchemy.md).
##
## Owns the systems layer the four making skills share: the
## recipe records and how they arrive, the per-character
## recipes store (which recipes the character has been TAUGHT,
## and the tools, kits, and fittings they have made), the one
## crafting door every making skill works through, Cooking's
## trial-and-error discovery, and Alchemy's charge model over
## the inventory's potion instances. XP goes through the
## progression service at the HUB venue — making is hub work;
## the one settled exception (a fishing player cooking
## in-dungeon beside a geared woodcutting partner, co-op
## exclusive with no solo fallback — cooking.md) is a session
## shape no service models yet, and is NOT built here.
##
## Recipes are records (RecipeRecord): id, owning skill, a
## level requirement in that skill, inputs, output, arrival
## source, and optionally a gate in the item's ASSOCIATED
## skill. The records shipped here are the `recipes` named
## set's fixtures — one working set per skill, shaped like the
## docs' examples (the pickaxe gated on Mining; the three
## gathering kits; a catch cooked two ways). The makeable
## items themselves are DepthDriver subjects; the service
## works from records, so the source can change without the
## systems moving.
##
## Arrival, per the docs' per-skill identity:
## - Levels unlock recipes (the landscape rule): a
##   level-arrival recipe is known the moment the character's
##   PERMANENT level in its skill reaches its requirement.
##   Derived, never stored.
## - Smithing learns Analyze-style: teach_from_analysis() is
##   the door the forge's analyze event feeds (the inventory
##   service's item_analyzed event carries the analyzed
##   class id; analyzing it teaches every Smithing recipe
##   naming that class in learn_from). WHICH of Smithing's
##   own items are analyzed to learn the rest is the doc's
##   open question — the door takes any class id and the
##   records name their sources, so the answer lands as data.
## - Cooking learns by trial and error (attempt_combination),
##   and by the teach door from enemy drops and NPC dialogue.
## - Crafting's kit recipes drop in dungeons: the teach door
##   from loot, source "drop".
## - ALCHEMY'S distinctive arrival rule is UNMADE in its doc
##   (alchemy.md names the question). Its fixture recipes ride
##   the landscape's level rule; no Alchemy-specific arrival
##   is invented here.
##
## Smithing's split identity is respected: the forge's
## gear-rolling is the inventory service's machinery and is
## not duplicated or wrapped here — Smithing's systems are
## its own maker list (gathering tools, tool upgrades,
## fittings/reinforcements, as recipes) and its Analyze-style
## learning. Smithing's MODIFIER layer on the forge (its
## level bending forge quality, cost, and craft-beat) is
## settled as EXISTENCE in smithing.md but its effects and
## numbers are the doc's open question — no modifier numbers
## are invented here; the layer lands with its design.
## (The forge already pays Smithing XP for its finished
## pieces, through the inventory service — the demo's feed.)
##
## Where outputs live: materials, food, and potions are bag
## things and move ONLY through the inventory service's
## doors (receive_material / receive_consumable /
## consume_material / refill_potion). Tools, kits, and
## fittings are not bag instances in the landed machinery —
## the gathering loadout lock takes a tool DESCRIPTOR and a
## kit id, not instances — so made tools, kits, and fittings
## are records in this service's store, in exactly the shapes
## the lock consumes: tool_record() returns a tool record the
## gathering service's lock validates as-is, and a kit
## record's class_id is the lock's kit argument. Inputs are
## worked from the BAG (material_count's home): what a run
## gathers is at the workbench; banked stock is storage, and
## no doc settles making drawing on it directly.
##
## Every refusal is a plain-words record ({"status":
## "refused", "reason": ...}), in the gathering service's
## style: unknown recipe, unlearned recipe, the making
## skill's level, the associated skill's gate, missing
## inputs, a full bag, a duplicate make. Crafting is
## all-or-nothing, checked before anything is consumed: an
## output that cannot land refuses the whole craft and every
## input stays in the bag — nothing is consumed into a void
## and no output ever vanishes.

const STORE_ID := "recipes"
const STORE_VERSION := 1

var _save: SaveService
var _game_data: GameDataService
var _progression: ProgressionService = null
var _inventory: InventoryService = null

var _config_ok := false
var _recipes: Dictionary = {}
var _failure_food: Dictionary = {}

var _character_id := ""
var _state: Dictionary = {}
var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the save service (its
## domain store) and the game-data service (the recipes set).
## Binding loads the set; a malformed set is recorded in
## problems() and the systems refuse work rather than
## inventing recipes.
func bind(save: SaveService, game_data: GameDataService) -> void:
	_save = save
	_game_data = game_data
	_load_config()


## The progression service: recipe gates read its permanent
## levels and crafting XP grants go through it (hub venue).
## Optional in the inventory service's sense — unbound, the
## systems still resolve; gates above the level-1 floor refuse
## as uncheckable and grants are what is lost.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## The inventory service: every input and bag output moves
## through its doors. Required for work — a craft with no bag
## to draw from or land in is refused, never half-done.
func bind_inventory(inventory: InventoryService) -> void:
	_inventory = inventory


## Register the recipes domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("making service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_store"))


static func default_state() -> Dictionary:
	return {"known": [], "owned": []}


func problems() -> Array[String]:
	return _problems.duplicate()


## Drain the event outbox: the events operations have emitted
## since the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


func _load_config() -> void:
	_config_ok = false
	_recipes.clear()
	if _game_data == null:
		_add_problem("making service bound without game data")
		return
	var set: Dictionary = _game_data.get_set("recipes")
	if set.is_empty():
		_add_problem("recipes data set is not loaded; the making systems have no recipes")
		return
	var kit_ids: Dictionary = {}
	var gathering: Dictionary = _game_data.get_set("gathering")
	for skill in (gathering.get("kits", {}) as Dictionary).keys():
		kit_ids[str(gathering["kits"][skill])] = true
	for entry in set.get("recipes", []):
		if typeof(entry) != TYPE_DICTIONARY:
			_add_problem("recipes set: a recipe is not a record")
			return
		var recipe: Dictionary = entry
		var recipe_problems := RecipeRecord.validate_recipe(recipe)
		if not recipe_problems.is_empty():
			_add_problem("recipes set: recipe '%s': %s"
					% [str(recipe.get("id", "?")), recipe_problems[0]])
			return
		var id := str(recipe["id"])
		if _recipes.has(id):
			_add_problem("recipes set: duplicate recipe id '%s'" % id)
			return
		var output: Dictionary = recipe["output"]
		if str(output["kind"]) == RecipeRecord.OUTPUT_KIT \
				and not kit_ids.has(str(output["class_id"])):
			_add_problem("recipes set: recipe '%s' makes kit '%s', which the "
					+ "gathering set's pairings do not name" % [id, str(output["class_id"])])
			return
		_recipes[id] = recipe.duplicate(true)
	if _recipes.is_empty():
		_add_problem("recipes set: no recipes are declared")
		return
	var discovery: Dictionary = set.get("discovery", {})
	_failure_food = (discovery.get("failure_food", {}) as Dictionary).duplicate(true)
	if not GearRecord.is_id(str(_failure_food.get("class_id", ""))):
		_add_problem("recipes set: discovery.failure_food names no food class")
		return
	_config_ok = true


# --- Character lifecycle ----------------------------------------------

## Open a character's recipes: load the domain store through
## the save service's normal discipline and make it current.
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("making service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("recipes store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("recipes save for %s refused: %s"
				% [character_id, str(result.get("problems", []))])
		return false
	_character_id = character_id
	_state = (result["data"] as Dictionary).duplicate(true)
	return true


## Persist the store and close it out.
func close_character() -> bool:
	if _character_id == "":
		return true
	var ok := _persist()
	_character_id = ""
	_state = {}
	return ok


func is_open() -> bool:
	return _character_id != ""


func character_id() -> String:
	return _character_id


func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	if not _save.save_store(STORE_ID, _state, _character_id):
		_add_problem("recipes for %s failed to persist" % _character_id)
		return false
	return true


# --- Recipe reads -------------------------------------------------------

## The fixture recipe ids the set ships (sorted).
func recipe_ids() -> Array[String]:
	var ids: Array[String] = []
	for recipe_id in _recipes.keys():
		ids.append(str(recipe_id))
	ids.sort()
	return ids


## One recipe record (a copy), or {} for an unknown id.
func recipe(recipe_id: String) -> Dictionary:
	var record: Dictionary = _recipes.get(recipe_id, {})
	return record.duplicate(true)


## The taught entries the store holds (copies): {recipe,
## source} — what arrived by analyze, discovery, drop, or
## dialogue. Level arrival is derived and never appears here.
func taught() -> Array:
	return (_state.get("known", []) as Array).duplicate(true)


## Whether the character knows a recipe: taught through a
## door, or a level-arrival recipe whose requirement the
## character's permanent level in its skill has reached.
func knows(recipe_id: String) -> bool:
	var record: Dictionary = _recipes.get(recipe_id, {})
	if record.is_empty():
		return false
	if str(record["arrival"]) == RecipeRecord.ARRIVAL_LEVEL:
		return _skill_level(str(record["skill"])) \
				>= int(record["level_requirement"])
	for entry in _state.get("known", []):
		if str((entry as Dictionary).get("recipe", "")) == recipe_id:
			return true
	return false


## Every recipe the character knows (sorted): the taught set
## plus the level-arrival recipes their levels have unlocked.
func known_recipes() -> Array[String]:
	var known: Array[String] = []
	for recipe_id in _recipes.keys():
		if knows(str(recipe_id)):
			known.append(str(recipe_id))
	known.sort()
	return known


## The made things the store holds (copies): tool, kit, and
## fitting records, in the order they were made.
func owned_items() -> Array:
	return (_state.get("owned", []) as Array).duplicate(true)


## One made thing by class id (a copy), or {} when the
## character has not made it.
func owned_item(class_id: String) -> Dictionary:
	for entry in _state.get("owned", []):
		if str((entry as Dictionary).get("class_id", "")) == class_id:
			return (entry as Dictionary).duplicate(true)
	return {}


## A made tool as the gathering loadout's descriptor: exactly
## the shape GatheringService.lock_loadout validates — the
## class id, its associated gathering skill, its tool family,
## its Quality, and the associated-skill gate it carries as
## data. {} when the character has not made that tool.
func tool_record(class_id: String) -> Dictionary:
	var owned := owned_item(class_id)
	if owned.is_empty() or str(owned.get("kind", "")) != RecipeRecord.OUTPUT_TOOL:
		return {}
	return {
		"class_id": str(owned["class_id"]),
		"skill": str(owned["skill"]),
		"tool_family": str(owned["tool_family"]),
		"quality": float(owned.get("quality", 1.0)),
		"gate_level": int(owned.get("gate_level", 0)),
	}


# --- Teach doors ----------------------------------------------------------

## The one teach door every non-level arrival comes through:
## enemy drops and NPC dialogue for Cooking, dungeon recipe
## drops for Crafting. The source must be the recipe's own
## arrival — a drop cannot teach an analyze recipe — and
## teaching a recipe already known is a plain refusal, not a
## silent duplicate. Returns {"status": "taught", ...}.
func teach(recipe_id: String, source: String) -> Dictionary:
	if not is_open() or not _config_ok:
		return _refuse("teaching refused: the making systems are not open and configured")
	var record: Dictionary = _recipes.get(recipe_id, {})
	if record.is_empty():
		return _refuse("teaching refused: unknown recipe '%s'" % recipe_id)
	if not RecipeRecord.TEACH_SOURCES.has(source):
		return _refuse("teaching refused: '%s' is not a way recipes arrive" % source)
	if str(record["arrival"]) != source:
		return _refuse(("teaching refused: '%s' arrives by %s, not by %s — "
				+ "each making skill grows its list its own way")
				% [recipe_id, str(record["arrival"]), source])
	if knows(recipe_id):
		return _refuse("teaching refused: '%s' is already known" % recipe_id)
	(_state["known"] as Array).append({"recipe": recipe_id, "source": source})
	_emit({"event": RecipeRecord.EVENT_RECIPE_LEARNED,
		"recipe": recipe_id, "skill": str(record["skill"]), "source": source})
	_persist()
	return {"status": "taught", "recipe": recipe_id, "source": source}


## Smithing's Analyze-style learning: analyzing `class_id`
## (the forge's item_analyzed event carries the class) teaches
## every Smithing recipe naming that class in learn_from.
## Returns the recipe ids learned (empty when the analysis
## taught nothing, or the systems are not open).
func teach_from_analysis(class_id: String) -> Array[String]:
	var learned: Array[String] = []
	if not is_open() or not _config_ok:
		return learned
	for recipe_id in recipe_ids():
		var record: Dictionary = _recipes[recipe_id]
		if str(record["arrival"]) != RecipeRecord.ARRIVAL_ANALYZE:
			continue
		if str(record.get("learn_from", "")) != class_id:
			continue
		if knows(recipe_id):
			continue
		(_state["known"] as Array).append(
				{"recipe": recipe_id, "source": RecipeRecord.ARRIVAL_ANALYZE})
		learned.append(recipe_id)
		_emit({"event": RecipeRecord.EVENT_RECIPE_LEARNED,
			"recipe": recipe_id, "skill": str(record["skill"]),
			"source": RecipeRecord.ARRIVAL_ANALYZE, "from": class_id})
	if not learned.is_empty():
		_persist()
	return learned


# --- Crafting ---------------------------------------------------------------

## Make one recipe's output: the one door Crafting, Smithing,
## Cooking (for known recipes), and Alchemy (brewing) all work
## through. Every check runs before anything is consumed —
## known, the making skill's level, the associated skill's
## gate, the inputs held, the output's landing — and a refusal
## at any of them changes nothing. Returns {"status":
## "crafted", ...} with the output and the XP applied.
func craft(recipe_id: String) -> Dictionary:
	var record: Dictionary = _recipes.get(recipe_id, {})
	if record.is_empty():
		return _refuse("craft refused: unknown recipe '%s'" % recipe_id)
	return _craft(record, false)


## Cooking's trial and error: attempt a combination of
## ingredients (a list of material ids; repeats count). An
## attempt matching a discoverable Cooking recipe's exact
## ingredient set DISCOVERS it — learned on the spot, then
## made through the craft door (its gates still apply: a
## discovered recipe whose level the cook has not reached
## stays learned but unmade, and the attempt reports both
## facts). An attempt matching nothing is the error half of
## trial and error: the ingredients are consumed and a
## botched meal — the recipes set's failure food, a real food
## stack with a meagre profile — is what comes back. (What a
## failed experiment costs is cooking.md's open question; the
## ingredients-and-a-botched-meal shape is the nearest settled
## one — food is a stack, and the error is edible — flagged
## here so the reading is visible.) An attempt whose
## ingredients are not held refuses and consumes nothing.
func attempt_combination(ingredients: Array) -> Dictionary:
	if not is_open() or not _config_ok:
		return _refuse("experiment refused: the making systems are not open and configured")
	if _inventory == null or not _inventory.is_open():
		return _refuse("experiment refused: the bag is not open — ingredients have nowhere to come from")
	if ingredients.is_empty():
		return _refuse("experiment refused: an empty combination experiments with nothing")
	var key := RecipeRecord.combination_key(ingredients)
	for recipe_id in recipe_ids():
		var record: Dictionary = _recipes[recipe_id]
		if str(record["arrival"]) != RecipeRecord.ARRIVAL_DISCOVERY:
			continue
		if RecipeRecord.combination_key(record["inputs"]) != key:
			continue
		var discovered := false
		if not knows(recipe_id):
			(_state["known"] as Array).append(
					{"recipe": recipe_id, "source": RecipeRecord.ARRIVAL_DISCOVERY})
			_persist()
			discovered = true
			_emit({"event": RecipeRecord.EVENT_RECIPE_LEARNED,
				"recipe": recipe_id, "skill": "cooking",
				"source": RecipeRecord.ARRIVAL_DISCOVERY})
		var result := _craft(record, true)
		result["discovered"] = discovered
		return result
	# No match: the error. The ingredients must be held (a
	# combination is stated in counts, as recipes are).
	var counts: Dictionary = {}
	for entry in ingredients:
		counts[str(entry)] = int(counts.get(str(entry), 0)) + 1
	for item in counts.keys():
		if _inventory.material_count(str(item)) < int(counts[item]):
			return _refuse("experiment refused: the bag holds no %s to experiment with"
					% str(item))
	# The botched meal needs a tile unless a stack of it is
	# already held or a consumed stack frees one.
	var needs_tile := _inventory.food_count(str(_failure_food["class_id"])) == 0
	if needs_tile:
		for item in counts.keys():
			if _inventory.material_count(str(item)) == int(counts[item]):
				needs_tile = false
	if needs_tile and _inventory.bag_is_full():
		return _refuse("experiment refused: the bag is full — there is no room even for the mess")
	for item in counts.keys():
		_inventory.consume_material(str(item), int(counts[item]))
	_inventory.receive_consumable(
			{"class_id": str(_failure_food["class_id"]), "slot": "tool",
				"type": "food",
				"heal_amount": float(_failure_food.get("heal_amount", 0.0)),
				"heal_speed": float(_failure_food.get("heal_speed", 0.0))},
			GearRecord.KIND_FOOD, 1, GearRecord.LOC_BAG)
	_emit({"event": RecipeRecord.EVENT_EXPERIMENT_FAILED,
		"ingredients": counts.duplicate(), "produced": str(_failure_food["class_id"])})
	return {"status": "failed", "produced": str(_failure_food["class_id"]),
		"reason": "nothing those ingredients make — the experiment produced a %s"
			% str(_failure_food["class_id"])}


## The craft pipeline both doors share. `via_discovery` marks
## a craft attempted in the same breath that discovered it —
## the known check is already satisfied by the discovery.
func _craft(record: Dictionary, via_discovery: bool) -> Dictionary:
	var recipe_id := str(record["id"])
	var skill := str(record["skill"])
	if not is_open() or not _config_ok:
		return _refuse("craft refused: the making systems are not open and configured")
	if _inventory == null or not _inventory.is_open():
		return _refuse("craft refused: the bag is not open — inputs and outputs have nowhere to move")
	if not via_discovery and not knows(recipe_id):
		match str(record["arrival"]):
			RecipeRecord.ARRIVAL_LEVEL:
				return _refuse(("craft refused: '%s' unlocks at %s %d; "
						+ "this delver is %s %d")
						% [recipe_id, skill.capitalize(),
							int(record["level_requirement"]),
							skill.capitalize(), _skill_level(skill)])
			RecipeRecord.ARRIVAL_ANALYZE:
				return _refuse(("craft refused: '%s' is learned by analyzing "
						+ "a %s at the forge, and has not been")
						% [recipe_id, str(record.get("learn_from", ""))])
			RecipeRecord.ARRIVAL_DISCOVERY:
				return _refuse(("craft refused: '%s' is discovered by "
						+ "experimenting with its ingredients, and has not been")
						% recipe_id)
			_:
				return _refuse(("craft refused: '%s' arrives by %s, and "
						+ "has not yet") % [recipe_id, str(record["arrival"])])
	var level := _skill_level(skill)
	if level < int(record["level_requirement"]):
		return _refuse(("craft refused: '%s' takes %s %d; this delver "
				+ "is %s %d") % [recipe_id, skill.capitalize(),
					int(record["level_requirement"]),
					skill.capitalize(), level])
	var gate_skill := str(record.get("gate_skill", ""))
	var gate_level := int(record.get("gate_level", 0))
	if gate_skill != "" and gate_level > 0:
		var gate_standing := _skill_level(gate_skill)
		if gate_standing < gate_level:
			return _refuse(("craft refused: '%s' is gated on %s %d; "
					+ "this delver is %s %d")
					% [recipe_id, gate_skill.capitalize(), gate_level,
						gate_skill.capitalize(), gate_standing])
	for entry in record["inputs"]:
		var row: Dictionary = entry
		if _inventory.material_count(str(row["item"])) < int(row["count"]):
			return _refuse(("craft refused: '%s' needs %d %s; the bag "
					+ "holds %d") % [recipe_id, int(row["count"]),
						str(row["item"]),
						_inventory.material_count(str(row["item"]))])
	var landing := _check_landing(record)
	if not landing.is_empty():
		return landing
	for entry in record["inputs"]:
		var row: Dictionary = entry
		_inventory.consume_material(str(row["item"]), int(row["count"]))
	var produced := _produce(record)
	var xp := float(record["xp"])
	var applied := -1.0
	if _progression != null and _progression.character_id() == _character_id \
			and _character_id != "":
		applied = _progression.grant(skill, xp, ProgressionService.VENUE_HUB)
	var event := {"event": RecipeRecord.EVENT_RECIPE_CRAFTED,
		"recipe": recipe_id, "skill": skill,
		"output": produced.duplicate(), "xp": xp, "xp_applied": applied}
	_emit(event)
	return {"status": "crafted", "recipe": recipe_id, "skill": skill,
		"output": produced, "xp": xp, "xp_applied": applied}


## The output's landing, checked before anything is consumed:
## returns {} when the output can land, else the refusal.
func _check_landing(record: Dictionary) -> Dictionary:
	var output: Dictionary = record["output"]
	var kind := str(output["kind"])
	var class_id := str(output["class_id"])
	match kind:
		RecipeRecord.OUTPUT_MATERIAL:
			if _inventory.material_count(class_id) == 0 and _inventory.bag_is_full():
				return _refuse(("craft refused: the bag is full — the %s "
						+ "would have nowhere to land") % class_id)
		RecipeRecord.OUTPUT_FOOD:
			if _inventory.food_count(class_id) == 0 and _inventory.bag_is_full():
				return _refuse(("craft refused: the bag is full — the %s "
						+ "would have nowhere to land") % class_id)
		RecipeRecord.OUTPUT_POTION:
			var free := _inventory.bag_capacity() - _inventory.bag_count()
			if free < int(output["count"]):
				return _refuse(("craft refused: the bag has room for %d "
						+ "more, and a brewed %s takes a tile each") % [free, class_id])
		RecipeRecord.OUTPUT_POTION_REFILL:
			var held := _potion_instances(class_id)
			if held.is_empty():
				return _refuse(("brew refused: no %s is held to refill — "
						+ "brew the potion itself first") % class_id)
			var missing := 0
			for piece in held:
				missing += int((piece as Dictionary)["charge_cap"]) \
						- int((piece as Dictionary)["charges"])
			if missing <= 0:
				return _refuse("brew refused: every held %s is already full" % class_id)
		RecipeRecord.OUTPUT_TOOL, RecipeRecord.OUTPUT_KIT, \
				RecipeRecord.OUTPUT_FITTING:
			if not owned_item(class_id).is_empty():
				return _refuse(("craft refused: a %s is already made — "
						+ "one is what a delver carries") % class_id)
	return {}


## Produce the output of a craft whose landing was checked and
## whose inputs are consumed. Returns the output record as it
## landed (the inventory instance for bag things, the owned
## record for made things, the refill summary for refills).
func _produce(record: Dictionary) -> Dictionary:
	var output: Dictionary = record["output"]
	var kind := str(output["kind"])
	var class_id := str(output["class_id"])
	match kind:
		RecipeRecord.OUTPUT_MATERIAL:
			return _inventory.receive_material(class_id, int(output["count"]))
		RecipeRecord.OUTPUT_FOOD:
			return _inventory.receive_consumable(
					{"class_id": class_id, "slot": "tool", "type": "food",
						"heal_amount": float(output["heal_amount"]),
						"heal_speed": float(output["heal_speed"])},
					GearRecord.KIND_FOOD, int(output["count"]), GearRecord.LOC_BAG)
		RecipeRecord.OUTPUT_POTION:
			var last: Dictionary = {}
			for i in int(output["count"]):
				last = _inventory.receive_consumable(
						{"class_id": class_id, "slot": "tool", "type": "potion",
							"heal_amount": float(output["heal_amount"]),
							"heal_speed": float(output["heal_speed"]),
							"charge_cap": int(output["charge_cap"])},
						GearRecord.KIND_POTION, 1, GearRecord.LOC_BAG)
			return last
		RecipeRecord.OUTPUT_POTION_REFILL:
			var budget := int(output["charges"])
			var added := 0
			for piece in _potion_instances(class_id):
				if budget <= 0:
					break
				var got: int = _inventory.refill_potion(
						str((piece as Dictionary)["id"]), budget)
				added += got
				budget -= got
			_emit({"event": RecipeRecord.EVENT_POTION_REFILLED,
				"class_id": class_id, "charges_added": added})
			return {"class_id": class_id, "kind": kind, "charges_added": added}
		RecipeRecord.OUTPUT_TOOL:
			var tool := {"class_id": class_id, "kind": kind,
				"skill": str(output["skill"]),
				"tool_family": str(output["tool_family"]),
				"gate_level": int(output["gate_level"]),
				"quality": float(output.get("quality", 1.0))}
			(_state["owned"] as Array).append(tool)
			_persist()
			return tool.duplicate(true)
		RecipeRecord.OUTPUT_KIT, RecipeRecord.OUTPUT_FITTING:
			var made := {"class_id": class_id, "kind": kind}
			(_state["owned"] as Array).append(made)
			_persist()
			return made.duplicate(true)
	return {}


## Held potion instances of a kind, the equipped one first —
## the order a refill fills in (the equipped kind is the one
## a run spends, so it is topped up before the benched ones).
func _potion_instances(class_id: String) -> Array:
	var equipped: Array = []
	var rest: Array = []
	var equipped_potion := _inventory.equipped_potion()
	for piece in _inventory.instances():
		var held: Dictionary = piece
		if str(held["kind"]) != GearRecord.KIND_POTION \
				or str(held["class_id"]) != class_id:
			continue
		if not equipped_potion.is_empty() \
				and str(held["id"]) == str(equipped_potion["id"]):
			equipped.append(held)
		else:
			rest.append(held)
	return equipped + rest


## A skill's PERMANENT level for gate and unlock checks —
## making is hub work, and the gates read the same permanent
## standing the gathering loadout's gate reads. Without an
## open progression the standing is the level-1 floor every
## character starts at (progression's own floor rule).
func _skill_level(skill: String) -> int:
	if _progression == null or _progression.character_id() != _character_id \
			or _character_id == "":
		return 1
	return _progression.permanent_level(skill)


func _emit(event: Dictionary) -> void:
	_events.append(event)


func _refuse(reason: String) -> Dictionary:
	_add_problem(reason)
	return {"status": "refused", "reason": reason}


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("MakingService: " + problem)


# --- Store validation -----------------------------------------------------

## The store validator (the runtime mirror of the record
## shapes): taught entries naming real recipes with the
## source they arrived by (never "level" — level arrival is
## derived, not stored), and owned records of the made kinds
## with the fields their consumers read, one per class.
func _validate_store(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if typeof(data.get("known")) != TYPE_ARRAY:
		problems.append("recipes.known must be a list of taught entries")
	else:
		var seen: Dictionary = {}
		for entry in data["known"]:
			if typeof(entry) != TYPE_DICTIONARY:
				problems.append("recipes.known holds a non-record")
				continue
			var row: Dictionary = entry
			var recipe_id := str(row.get("recipe", ""))
			if not GearRecord.is_id(recipe_id):
				problems.append("taught entry names no recipe id")
			if not RecipeRecord.TEACH_SOURCES.has(str(row.get("source", ""))):
				problems.append("taught entry for '%s' names a source recipes do not arrive by" % recipe_id)
			if seen.has(recipe_id):
				problems.append("recipe '%s' is taught twice" % recipe_id)
			seen[recipe_id] = true
	if typeof(data.get("owned")) != TYPE_ARRAY:
		problems.append("recipes.owned must be a list of made records")
	else:
		var seen: Dictionary = {}
		for entry in data["owned"]:
			if typeof(entry) != TYPE_DICTIONARY:
				problems.append("recipes.owned holds a non-record")
				continue
			var row: Dictionary = entry
			var class_id := str(row.get("class_id", ""))
			if not GearRecord.is_id(class_id):
				problems.append("owned record names no class id")
			var kind := str(row.get("kind", ""))
			if kind not in [RecipeRecord.OUTPUT_TOOL, RecipeRecord.OUTPUT_KIT,
					RecipeRecord.OUTPUT_FITTING]:
				problems.append("owned record '%s' is not a tool, kit, or fitting" % class_id)
			elif kind == RecipeRecord.OUTPUT_TOOL:
				if not GatherNode.SKILLS.has(str(row.get("skill", ""))):
					problems.append("owned tool '%s' names no gathering skill" % class_id)
				if not GearRecord.is_id(str(row.get("tool_family", ""))):
					problems.append("owned tool '%s' names no tool family" % class_id)
				if not GearRecord.is_int_value(row.get("gate_level")) \
						or int(row.get("gate_level", 0)) < 0:
					problems.append("owned tool '%s' gate_level must be a non-negative integer" % class_id)
			if seen.has(class_id):
				problems.append("owned record '%s' appears twice" % class_id)
			seen[class_id] = true
	return problems

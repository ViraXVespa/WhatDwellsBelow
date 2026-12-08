class_name InventoryService
extends RefCounted

## The inventory & gear service (design/systems/inventory-and-gear.md,
## CM-systems-inventory-and-gear).
##
## Owns the inventory domain store and everything that moves it:
## rolled item instances, the stakes loop's tags, Analyze → the
## forge book → the forge, opt-in salvage, the bag, and the
## potion/food distinction. Other systems reach gear state only
## through this seam (data-model.md: a store is owned by its
## domain's service) — there is no global inventory state.
##
## The store (id "inventory", per-character, schema version 1):
##   instances       every piece the character owns, as
##                   GearRecord dictionaries — bank, bag, holds,
##                   starters, and the anvil's awaiting results.
##                   Per-instance rolled state is save data,
##                   neither subject data nor gamewide data (the
##                   doc's data split, stated plainly so the
##                   demo's blur does not return).
##   forge_book      the Analyze book, keyed "slot:type:rarity":
##                   {max_item_level, luck_peak, affixes:
##                   {affix_id: best luck seen on it}}. Per-
##                   character campaign save data (the doc), so
##                   it lives here, in the domain store.
##   forge_queue     forge jobs in submission order; a job's
##                   cost_paid is the quote it was started at —
##                   the record the refund rule pays back from.
##                   (Charging a wallet is the economy's seam
##                   when it lands; this machinery quotes,
##                   records, and refunds amounts.)
##   upgrades        hub/kit upgrade ids already applied (bag
##                   steps and the forge's widening list) — the
##                   growth API's memory.
##   equipped_potion the instance id in the potion slot, "" for
##                   none. Charges live on the instance.
##   forge_paused    the queue's pause flag (pause-and-resume is
##                   the queue's settled cancel-adjacent rule).
##   next_seq        the instance id counter.
##
## The rules are gamewide data: the `gear_rules` named set
## (ladder, pools, bands, forge formulas, bag steps) arrives
## through the game-data service, and rolls run through the
## RollEngine built from it. Named item classes are DepthDriver
## subjects; the machinery validates class ids by shape only
## (GearRecord) and takes class descriptors from its callers —
## in production they are built from subject records at the
## export seam.
##
## Smithing XP: the forge's finished pieces, salvage breakdowns,
## and starter conversions pay Smithing XP (the doc + the demo's
## recycling rule). When a progression service is bound and open
## on the same character, grants go through its hub venue (the
## forge is a hub system); the amounts ride every event either
## way, so an unbound build loses nothing but the grant itself.
##
## Events: operations append GearRecord-vocabulary event
## dictionaries to an outbox; consumers drain it with
## drain_events() (the state-packet surface will read the same
## names, as the quest system's emitted events do).

const STORE_ID := "inventory"
const STORE_VERSION := 1

var _save: SaveService
var _game_data: GameDataService
var _progression: ProgressionService = null
var _settings: SettingsService = null
var _engine: RollEngine = null
var _rules: Dictionary = {}
var _config_ok := false
var _rng := RandomNumberGenerator.new()
var _character_id := ""
var _state: Dictionary = {}
var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init() -> void:
	_rng.randomize()


## The composer hands the service what it works through: the
## save service (persistence) and the game-data service (the
## gear rules set). Binding loads the rules and builds the roll
## engine; a malformed set is recorded in problems() and the
## machinery refuses rolls rather than inventing numbers.
func bind(save: SaveService, game_data: GameDataService) -> void:
	_save = save
	_game_data = game_data
	_load_config()


## The progression service, for Smithing XP grants (the forge
## is a hub system; its XP is hub-venue XP). Optional: unbound,
## the machinery still reports every amount on its events.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## The settings service, read live for the salvage discipline
## (the "Salvage spare gear" toggle and its two keep-bars are
## profile settings). Optional: unbound, salvage stays off —
## its settled default.
func bind_settings(settings: SettingsService) -> void:
	_settings = settings


## Register the inventory domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("inventory service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_store"))


static func default_state() -> Dictionary:
	return {"instances": [], "forge_book": {}, "forge_queue": [],
		"upgrades": [], "equipped_potion": "", "forge_paused": false,
		"next_seq": 1}


## Deterministic rolls for tests and fixtures; the live game
## leaves the service's RNG randomized.
func seed_rng(seed_value: int) -> void:
	_rng.seed = seed_value


func problems() -> Array[String]:
	return _problems.duplicate()


# --- Rules ------------------------------------------------------------

func _load_config() -> void:
	_config_ok = false
	_engine = null
	if _game_data == null:
		_add_problem("inventory service bound without game data")
		return
	_rules = _game_data.get_set("gear_rules")
	if _rules.is_empty():
		_add_problem("gear rules set is not loaded; the gear machinery has no numbers")
		return
	var ladder: Array = []
	for tier in _rules.get("rarity_order", []):
		ladder.append(str(tier))
	if ladder != GearRecord.RARITIES:
		_add_problem("gear rules set: rarity_order is not the settled six-tier ladder")
		return
	for family in GearRecord.SLOT_FAMILIES:
		if not (_rules.get("slot_families", {}) as Dictionary).has(family):
			_add_problem("gear rules set: slot family '%s' is missing" % family)
			return
	if (_rules.get("sources", {}) as Dictionary).is_empty():
		_add_problem("gear rules set: no drop sources are declared")
		return
	var forge: Dictionary = _rules.get("forge", {})
	if int(forge.get("holds_per_type", 0)) < 1:
		_add_problem("gear rules set: forge.holds_per_type must be at least 1")
		return
	var floor_factor := float(forge.get("luck_window_floor", 0.0))
	if floor_factor <= 0.0 or floor_factor > 1.0:
		_add_problem("gear rules set: forge.luck_window_floor must lie in (0, 1]")
		return
	_engine = RollEngine.new(_rules)
	_config_ok = true


## The ladder, in order (a copy).
func rarity_ladder() -> Array[String]:
	return GearRecord.RARITIES.duplicate()


## The tiers a drop source can produce (its explicit band).
func source_band(source_id: String) -> Array[String]:
	if _engine == null:
		return []
	return _engine.source_band(source_id)


func source_ids() -> Array[String]:
	if _engine == null:
		return []
	return _engine.source_ids()


# --- Character lifecycle ----------------------------------------------

## Open a character's inventory: load the store through the
## save service's normal discipline and make it current. A
## refused (below-floor) save refuses here too.
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("inventory service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("inventory store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("inventory save for %s refused: %s"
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
		_add_problem("inventory for %s failed to persist" % _character_id)
		return false
	return true


# --- Instance access ----------------------------------------------------

## Every instance the character owns (copies — write through
## the operations below).
func instances() -> Array:
	return (_state.get("instances", []) as Array).duplicate(true)


## One instance by id (a copy), or an empty Dictionary.
func instance(instance_id: String) -> Dictionary:
	var found := _find(instance_id)
	return found.duplicate(true) if not found.is_empty() else {}


## Instances at one location (copies).
func instances_at(location: String) -> Array:
	var out: Array = []
	for entry in _state.get("instances", []):
		if str((entry as Dictionary).get("location", "")) == location:
			out.append((entry as Dictionary).duplicate(true))
	return out


## The live record (internal: mutations write through it and
## persist via the calling operation).
func _find(instance_id: String) -> Dictionary:
	for entry in _state.get("instances", []):
		if str((entry as Dictionary).get("id", "")) == instance_id:
			return entry
	return {}


func _remove(instance_id: String) -> Dictionary:
	var list: Array = _state["instances"]
	for i in list.size():
		if str((list[i] as Dictionary).get("id", "")) == instance_id:
			var removed: Dictionary = list[i]
			list.remove_at(i)
			return removed
	return {}


func _admit(fields: Dictionary) -> Dictionary:
	fields["id"] = "piece-%06d" % int(_state["next_seq"])
	_state["next_seq"] = int(_state["next_seq"]) + 1
	(_state["instances"] as Array).append(fields)
	return fields


# --- Events ---------------------------------------------------------------

## Drain the event outbox: the events operations have emitted
## since the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


func _emit(event: Dictionary) -> void:
	_events.append(event)


## Pay Smithing XP for gear work (forge pieces, salvage,
## starter conversions): through the bound progression service
## at the hub venue when it is open on this character. The
## amount rides the caller's event either way.
func _grant_smithing(amount: float, event: Dictionary) -> void:
	event["smithing_xp"] = amount
	if amount <= 0.0:
		return
	if _progression != null and _progression.character_id() == _character_id \
			and _character_id != "":
		_progression.grant("smithing", amount, ProgressionService.VENUE_HUB)


# --- Receiving pieces ---------------------------------------------------

## Roll a dungeon drop from a source and take it into the bag.
## The tier comes only from the source's explicit band (the
## engine's construction), the item level is the dropping
## enemy's (or the area's) combat level, per the doc. A full
## bag refuses: walk-over loot stays on the ground (the pickup
## rule carries; growth changes the cap, not the rule).
## Returns the rolled instance (a copy), or {} when refused.
func roll_drop(source_id: String, descriptor: Dictionary, item_level: int) -> Dictionary:
	if not is_open() or not _config_ok:
		_add_problem("drop refused: the gear machinery is not open and configured")
		return {}
	var descriptor_problems := GearRecord.validate_descriptor(descriptor)
	if not descriptor_problems.is_empty():
		_add_problem("drop refused: %s" % descriptor_problems[0])
		return {}
	if _engine.source_band(source_id).is_empty():
		_add_problem("drop refused: unknown source '%s'" % source_id)
		return {}
	if bag_is_full():
		return {}
	var rolled := _engine.roll_drop(descriptor, source_id, item_level, _rng)
	if rolled.is_empty():
		_add_problem("drop refused: source '%s' produced no roll" % source_id)
		return {}
	rolled["location"] = GearRecord.LOC_BAG
	var admitted := _admit(rolled)
	_emit({"event": GearRecord.EVENT_ITEM_PICKED_UP,
		"instance_id": str(admitted["id"]),
		"class_id": str(admitted["class_id"]),
		"rarity": str(admitted["rarity"]), "source": source_id})
	_persist()
	return admitted.duplicate(true)


## Receive an authored piece: a named unique, a gear-set piece,
## or an artifact — content whose affix character is authored,
## not rolled (items-and-equipment.md). The caller states the
## tier (uniques and set pieces sit on the ladder), the item
## level, and the authored affix rows; the machinery validates
## the record whole and places it. Artifacts arrive in the bag
## (they are run-only and can never leave the run); authored
## gear arrives in the bank unless the caller says the bag.
## Returns the instance (a copy), or {} when refused.
func receive_authored(descriptor: Dictionary, kind: String, rarity: String,
		item_level: int, affix_rows: Array, set_id: String = "",
		location: String = GearRecord.LOC_BANK) -> Dictionary:
	if not is_open():
		_add_problem("authored piece refused: no character is open")
		return {}
	var descriptor_problems := GearRecord.validate_descriptor(descriptor)
	if not descriptor_problems.is_empty():
		_add_problem("authored piece refused: %s" % descriptor_problems[0])
		return {}
	if kind not in [GearRecord.KIND_UNIQUE, GearRecord.KIND_GEAR, GearRecord.KIND_ARTIFACT]:
		_add_problem("authored piece refused: kind '%s' is not an authored kind" % kind)
		return {}
	if kind == GearRecord.KIND_ARTIFACT:
		location = GearRecord.LOC_BAG
		rarity = ""
	elif not GearRecord.RARITIES.has(rarity):
		_add_problem("authored piece refused: rarity '%s' is not a ladder tier" % rarity)
		return {}
	if location == GearRecord.LOC_BAG and bag_is_full():
		return {}
	var fields := GearRecord.blank()
	fields["class_id"] = str(descriptor.get("class_id", ""))
	fields["slot"] = str(descriptor.get("slot", ""))
	fields["type"] = str(descriptor.get("type", ""))
	fields["kind"] = kind
	fields["item_level"] = maxi(1, item_level)
	fields["rarity"] = rarity
	fields["affixes"] = affix_rows.duplicate(true)
	fields["location"] = location
	fields["set_id"] = set_id
	fields["selectable_starter"] = bool(descriptor.get("selectable_starter", false))
	var problems := GearRecord.validate_instance(_with_probe_id(fields))
	if not problems.is_empty():
		_add_problem("authored piece refused: %s" % problems[0])
		return {}
	var admitted := _admit(fields)
	_emit({"event": GearRecord.EVENT_ITEM_PICKED_UP,
		"instance_id": str(admitted["id"]),
		"class_id": str(admitted["class_id"]),
		"rarity": str(admitted["rarity"]), "source": "authored"})
	_persist()
	return admitted.duplicate(true)


## Receive a consumable: a potion kind or a food kind, from its
## class descriptor (Alchemy crafts them; the vendor stocks
## them; the descriptor carries the authored heal profile and,
## for potions, the charge cap). Potions are equipment — each
## kind held is its own instance, arriving fully charged. Food
## is a stack — receiving merges into the held stack of the
## kind (preferring the bag's, the run's working stack) or
## starts one. Returns the instance (a copy), or {} refused.
func receive_consumable(descriptor: Dictionary, kind: String, count: int = 1,
		location: String = GearRecord.LOC_BANK) -> Dictionary:
	if not is_open():
		_add_problem("consumable refused: no character is open")
		return {}
	var descriptor_problems := GearRecord.validate_descriptor(descriptor)
	if not descriptor_problems.is_empty():
		_add_problem("consumable refused: %s" % descriptor_problems[0])
		return {}
	if kind not in [GearRecord.KIND_POTION, GearRecord.KIND_FOOD]:
		_add_problem("consumable refused: kind '%s' is not a consumable kind" % kind)
		return {}
	if count < 1:
		_add_problem("consumable refused: count must be at least 1")
		return {}
	var class_id := str(descriptor.get("class_id", ""))
	if kind == GearRecord.KIND_FOOD:
		for entry in _state["instances"]:
			var held: Dictionary = entry
			if str(held["kind"]) == GearRecord.KIND_FOOD \
					and str(held["class_id"]) == class_id:
				held["count"] = int(held["count"]) + count
				_persist()
				return held.duplicate(true)
	var fields := GearRecord.blank()
	fields["class_id"] = class_id
	fields["slot"] = str(descriptor.get("slot", ""))
	fields["type"] = str(descriptor.get("type", ""))
	fields["kind"] = kind
	fields["location"] = location
	fields["heal_amount"] = float(descriptor.get("heal_amount", 0.0))
	fields["heal_speed"] = float(descriptor.get("heal_speed", 0.0))
	if kind == GearRecord.KIND_POTION:
		fields["charge_cap"] = int(descriptor.get("charge_cap", 0))
		fields["charges"] = int(descriptor.get("charge_cap", 0))
	else:
		fields["count"] = count
	var problems := GearRecord.validate_instance(_with_probe_id(fields))
	if not problems.is_empty():
		_add_problem("consumable refused: %s" % problems[0])
		return {}
	var admitted := _admit(fields)
	_persist()
	return admitted.duplicate(true)


## Receive a gathered material: ore, wood, a catch, a herb —
## the gathering system's yields land here. A material is a
## stack (one bag tile however deep it runs, like food):
## receiving merges into the held stack of the class at the
## location, or starts one. A stack started in the bag during a
## run is tagged AT RISK by the caller (the gathering system's
## venue decides) — and a yield merged into an at-risk stack is
## at risk with it: the stack is one tile of cargo, and what the
## bag carries below is what death takes. A full bag refuses a
## NEW stack: the yield stays in its node, it does not vanish.
## (Merging into a held stack needs no tile and always lands.)
## Returns the stack (a copy), or {} when refused.
func receive_material(class_id: String, count: int = 1, at_risk: bool = false,
		location: String = GearRecord.LOC_BAG) -> Dictionary:
	if not is_open():
		_add_problem("material refused: no character is open")
		return {}
	if not GearRecord.is_id(class_id):
		_add_problem("material refused: class_id must be a kebab-case subject id")
		return {}
	if count < 1:
		_add_problem("material refused: count must be at least 1")
		return {}
	if not GearRecord.LOCATIONS.has(location):
		_add_problem("material refused: unknown location '%s'" % location)
		return {}
	for entry in _state["instances"]:
		var held: Dictionary = entry
		if str(held["kind"]) == GearRecord.KIND_MATERIAL \
				and str(held["class_id"]) == class_id \
				and str(held["location"]) == location:
			held["count"] = int(held["count"]) + count
			if at_risk and location == GearRecord.LOC_BAG:
				held["at_risk"] = true
			_emit({"event": GearRecord.EVENT_MATERIAL_RECEIVED,
				"instance_id": str(held["id"]), "class_id": class_id,
				"count": count, "at_risk": bool(held["at_risk"])})
			_persist()
			return held.duplicate(true)
	if location == GearRecord.LOC_BAG and bag_is_full():
		return {}
	var fields := GearRecord.blank()
	fields["class_id"] = class_id
	fields["slot"] = "tool"
	fields["type"] = "material"
	fields["kind"] = GearRecord.KIND_MATERIAL
	fields["location"] = location
	fields["count"] = count
	fields["at_risk"] = at_risk and location in [
		GearRecord.LOC_BAG, GearRecord.LOC_BANK]
	var problems := GearRecord.validate_instance(_with_probe_id(fields))
	if not problems.is_empty():
		_add_problem("material refused: %s" % problems[0])
		return {}
	var admitted := _admit(fields)
	_emit({"event": GearRecord.EVENT_MATERIAL_RECEIVED,
		"instance_id": str(admitted["id"]), "class_id": class_id,
		"count": count, "at_risk": bool(admitted["at_risk"])})
	_persist()
	return admitted.duplicate(true)


## Consume gathered materials: the making systems' inputs
## leave through this door, the mirror of receive_material —
## crafting never reaches into the store behind the service.
## All-or-nothing: a stack short of the count consumes
## nothing and returns false, so a craft that cannot be paid
## for in full leaves every input exactly where it was. A
## stack consumed to zero leaves the bag (its tile frees).
## Returns whether the full count was consumed.
func consume_material(class_id: String, count: int = 1,
		location: String = GearRecord.LOC_BAG) -> bool:
	if not is_open():
		_add_problem("material consumption refused: no character is open")
		return false
	if not GearRecord.is_id(class_id):
		_add_problem("material consumption refused: class_id must be a kebab-case subject id")
		return false
	if count < 1:
		_add_problem("material consumption refused: count must be at least 1")
		return false
	if material_count(class_id, location) < count:
		return false
	# A class at a location is one stack (receive_material
	# merges), so the consumption lands on that one record.
	for entry in _state["instances"]:
		var held: Dictionary = entry
		if str(held["kind"]) != GearRecord.KIND_MATERIAL \
				or str(held["class_id"]) != class_id \
				or str(held["location"]) != location:
			continue
		held["count"] = int(held["count"]) - count
		if int(held["count"]) <= 0:
			_remove(str(held["id"]))
		break
	_emit({"event": GearRecord.EVENT_MATERIAL_CONSUMED,
		"class_id": class_id, "count": count, "location": location})
	_persist()
	return true


## How much of a material the character holds at a location
## (the gathering system's landing check reads it, and the
## forge's material costs will when the economy lands).
func material_count(class_id: String, location: String = GearRecord.LOC_BAG) -> int:
	var total := 0
	for entry in _state.get("instances", []):
		var held: Dictionary = entry
		if str(held["kind"]) == GearRecord.KIND_MATERIAL \
				and str(held["class_id"]) == class_id \
				and str(held["location"]) == location:
			total += int(held["count"])
	return total


## Validation needs a well-formed id before the service assigns
## the real one; probe with a placeholder of the right shape.
func _with_probe_id(fields: Dictionary) -> Dictionary:
	var probe := fields.duplicate(true)
	probe["id"] = "piece-probe"
	return probe


# --- The bag ------------------------------------------------------------------

## The bag's capacity: the base from the rules set plus every
## applied bag upgrade's step. Growth is data-driven and comes
## only through apply_upgrade() — hub and kit systems call in;
## nothing here hardcodes a step.
func bag_capacity() -> int:
	var capacity := int((_rules.get("bag", {}) as Dictionary).get("base_capacity", 0))
	var steps: Dictionary = (_rules.get("bag", {}) as Dictionary).get("upgrades", {})
	for upgrade in _state.get("upgrades", []):
		if steps.has(str(upgrade)):
			capacity += int(steps[str(upgrade)])
	return capacity


## How many bag tiles are taken: bag instances, one tile each
## (a food stack is one tile however deep it runs).
func bag_count() -> int:
	return instances_at(GearRecord.LOC_BAG).size()


func bag_is_full() -> bool:
	return bag_count() >= bag_capacity()


# --- The stakes loop ----------------------------------------------------------

## Take a banked piece below: it moves to the bag and is tagged
## AT RISK (lost on death or Dispel unless mailed out first).
## Forged holds are never taken this way — they are already
## death-proof and travel as holds; starters are permanent kit,
## not cargo. Artifacts move to the bag untagged: they are
## never AT RISK, they simply can never leave the run.
func note_taken_below(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["location"]) != GearRecord.LOC_BANK:
		return false
	if bag_is_full():
		return false
	piece["location"] = GearRecord.LOC_BAG
	if str(piece["kind"]) in [GearRecord.KIND_GEAR, GearRecord.KIND_UNIQUE,
			GearRecord.KIND_MATERIAL]:
		piece["at_risk"] = true
	_persist()
	return true


## Mail a piece out at an Extraction Gate: it reaches the bank
## and is safe (mail-legal goods only — the list is economy's;
## this door is the inventory half). Mailing is also salvage's
## trigger: a mailed duplicate is evaluated against the opt-in
## salvage discipline the moment it lands.
func note_mailed(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["location"]) != GearRecord.LOC_BAG:
		return false
	if str(piece["kind"]) == GearRecord.KIND_ARTIFACT:
		return false  # Artifacts never mail; they can never leave the run.
	piece["location"] = GearRecord.LOC_BANK
	piece["at_risk"] = false
	_persist()
	_sent_up(instance_id)
	if not _find(instance_id).is_empty() and salvage_enabled() \
			and is_duplicate(_find(instance_id)):
		salvage_piece(instance_id)
	return true


## Extract with a piece: the run ends and what was carried
## reaches the bank, safe. The white/starter path reads pieces
## as they are sent up (below), by extraction as by mail.
func note_extracted(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["location"]) != GearRecord.LOC_BAG:
		return false
	if str(piece["kind"]) == GearRecord.KIND_ARTIFACT:
		return false  # Artifacts cannot be extracted — run-only, by definition.
	piece["location"] = GearRecord.LOC_BANK
	piece["at_risk"] = false
	_persist()
	_sent_up(instance_id)
	return true


## The white/starter path, applied as a piece is sent up
## (inventory-and-gear.md): whites are starter-only — never
## banked. The first white of a type sent up becomes that
## type's starter; a later higher-item-level white raises the
## starter's item level instead; any other white sent up is
## converted to Smithing XP (the doc's named case is the
## selectable starter; the never-banked rule leaves no other
## home for the rest). The sent-up piece is consumed in the
## second and third cases.
func _sent_up(instance_id: String) -> void:
	var piece := _find(instance_id)
	if piece.is_empty():
		return
	if str(piece["kind"]) != GearRecord.KIND_GEAR or str(piece["rarity"]) != "white":
		return
	var starter := _starter_of(str(piece["type"]))
	if starter.is_empty():
		piece["location"] = GearRecord.LOC_STARTER
		piece["at_risk"] = false
		_emit({"event": GearRecord.EVENT_STARTER_SET,
			"instance_id": str(piece["id"]), "type": str(piece["type"]),
			"item_level": int(piece["item_level"]), "raised": false})
		_persist()
		return
	if int(piece["item_level"]) > int(starter["item_level"]) and _engine != null:
		var rebuilt := _engine.make_white({
			"class_id": str(starter["class_id"]), "slot": str(starter["slot"]),
			"type": str(starter["type"]),
			"selectable_starter": bool(starter["selectable_starter"]),
		}, int(piece["item_level"]))
		starter["item_level"] = int(rebuilt["item_level"])
		starter["affixes"] = rebuilt["affixes"]
		_remove(instance_id)
		_emit({"event": GearRecord.EVENT_STARTER_SET,
			"instance_id": str(starter["id"]), "type": str(starter["type"]),
			"item_level": int(starter["item_level"]), "raised": true})
		_persist()
		return
	_remove(instance_id)
	var event := {"event": GearRecord.EVENT_STARTER_CONVERTED,
		"instance_id": instance_id, "class_id": str(piece["class_id"]),
		"type": str(piece["type"])}
	_grant_smithing(float(_rules.get("starter_conversion_xp", 0.0)), event)
	_emit(event)
	_persist()


## The starter piece for a type, or an empty Dictionary (the
## live record — internal use).
func _starter_of(type_id: String) -> Dictionary:
	for entry in _state.get("instances", []):
		var piece: Dictionary = entry
		if str(piece["location"]) == GearRecord.LOC_STARTER \
				and str(piece["type"]) == type_id:
			return piece
	return {}


## The starter piece for a type (a copy), or {} when the type
## has no starter yet.
func starter_for(type_id: String) -> Dictionary:
	var starter := _starter_of(type_id)
	return starter.duplicate(true) if not starter.is_empty() else {}


## Death or Dispel — the only two loss events (the doc's
## reconciliation): the bag's at-risk gear is lost, and its
## artifacts with it (run-only means run-only). Holds, starters,
## the bank, and the potion slot's kind are untouched: holds
## always return to the hub, and a potion is never at risk.
## Returns the lost instances (copies).
func apply_run_loss() -> Array:
	var lost: Array = []
	if not is_open():
		return lost
	var doomed: Array[String] = []
	for entry in _state.get("instances", []):
		var piece: Dictionary = entry
		if str(piece["location"]) != GearRecord.LOC_BAG:
			continue
		if bool(piece["at_risk"]) or str(piece["kind"]) == GearRecord.KIND_ARTIFACT:
			doomed.append(str(piece["id"]))
	for instance_id in doomed:
		var removed := _remove(instance_id)
		if removed.is_empty():
			continue
		lost.append(removed.duplicate(true))
		_emit({"event": GearRecord.EVENT_ITEM_LOST,
			"instance_id": instance_id,
			"class_id": str(removed["class_id"]), "kind": str(removed["kind"])})
	if not doomed.is_empty():
		_persist()
	return lost


# --- Analyze and the forge book ----------------------------------------------

## The book key (the doc): slot:type:rarity.
static func book_key(slot_id: String, type_id: String, rarity: String) -> String:
	return "%s:%s:%s" % [slot_id, type_id, rarity]


## The whole forge book (a copy).
func forge_book() -> Dictionary:
	return (_state.get("forge_book", {}) as Dictionary).duplicate(true)


## One book entry (a copy), or {} when the type + rarity has
## never been analyzed — which is also the forge's unlock test:
## a rarity unlocks for a type only after a piece of that type
## + rarity has been analyzed.
func book_entry(slot_id: String, type_id: String, rarity: String) -> Dictionary:
	var book: Dictionary = _state.get("forge_book", {})
	var entry: Variant = book.get(book_key(slot_id, type_id, rarity), {})
	return (entry as Dictionary).duplicate(true) if typeof(entry) == TYPE_DICTIONARY else {}


func forge_unlocked(slot_id: String, type_id: String, rarity: String) -> bool:
	return not book_entry(slot_id, type_id, rarity).is_empty()


## Book coverage, surfaced as data (the doc: the collection
## game gets a progress bar): the share of the type + rarity's
## affix pool — the slot family's primaries and pool together —
## the book has analyzed.
func book_coverage(slot_id: String, type_id: String, rarity: String) -> Dictionary:
	var family: Dictionary = (_rules.get("slot_families", {}) as Dictionary).get(slot_id, {})
	var universe: Dictionary = {}
	for affix_id in family.get("primaries", []):
		universe[str(affix_id)] = true
	for affix_id in family.get("pool", []):
		universe[str(affix_id)] = true
	var entry := book_entry(slot_id, type_id, rarity)
	var analyzed := 0
	if not entry.is_empty():
		for affix_id in (entry.get("affixes", {}) as Dictionary).keys():
			if universe.has(str(affix_id)):
				analyzed += 1
	var total := universe.size()
	return {"analyzed": analyzed, "pool": total,
		"fraction": float(analyzed) / float(total) if total > 0 else 0.0}


## Whether a piece can be analyzed (the doc's list, exactly):
## green-and-above gear that is not a hold and not a starter.
## Holds, starters, whites, artifacts, potions, and food are
## never analyzable.
func is_analyzable(instance: Dictionary) -> bool:
	if str(instance.get("kind", "")) != GearRecord.KIND_GEAR:
		return false
	if GearRecord.rarity_rank(str(instance.get("rarity", ""))) \
			< GearRecord.rarity_rank("green"):
		return false
	return str(instance.get("location", "")) not in [GearRecord.LOC_HOLD, GearRecord.LOC_STARTER]


## The pre-destroy readout (the doc's addition over the demo):
## what the book WOULD gain from analyzing this piece — the
## item-level gain, the new affix categories, and the luck
## peaks it would set — computed without destroying anything.
## An empty Dictionary when the piece is not analyzable.
func analyze_preview(instance_id: String) -> Dictionary:
	var piece := _find(instance_id)
	if piece.is_empty() or not is_analyzable(piece):
		return {}
	var entry := book_entry(str(piece["slot"]), str(piece["type"]), str(piece["rarity"]))
	var known: Dictionary = entry.get("affixes", {}) if not entry.is_empty() else {}
	var new_affixes: Array[String] = []
	var luck_peaks: Dictionary = {}
	for row in piece["affixes"]:
		var affix_id := str((row as Dictionary)["id"])
		if not known.has(affix_id):
			if not new_affixes.has(affix_id):
				new_affixes.append(affix_id)
			luck_peaks[affix_id] = float(piece["luck"])
		elif float(piece["luck"]) > float(known[affix_id]):
			luck_peaks[affix_id] = float(piece["luck"])
	var current_max := int(entry.get("max_item_level", 0)) if not entry.is_empty() else 0
	return {
		"item_level_gain": maxi(0, int(piece["item_level"]) - current_max),
		"new_affixes": new_affixes,
		"luck_peaks": luck_peaks,
		"would_unlock": entry.is_empty(),
	}


## Analyze a piece: it is destroyed, and the book learns from
## it permanently — per type + rarity, the piece's item level
## (the book keeps the max), each affix category on the piece,
## and the maximum luck seen on those affixes. Returns the
## readout of what the book actually gained (the preview's
## shape), or {} when the piece is not analyzable.
func analyze(instance_id: String) -> Dictionary:
	if not is_open():
		return {}
	var readout := analyze_preview(instance_id)
	if readout.is_empty():
		return {}
	var piece := _find(instance_id).duplicate(true)
	var key := book_key(str(piece["slot"]), str(piece["type"]), str(piece["rarity"]))
	var book: Dictionary = _state["forge_book"]
	var entry: Dictionary = book.get(key, {"max_item_level": 0, "luck_peak": 0.0, "affixes": {}})
	entry["max_item_level"] = maxi(int(entry["max_item_level"]), int(piece["item_level"]))
	entry["luck_peak"] = maxf(float(entry["luck_peak"]), float(piece["luck"]))
	var affixes: Dictionary = entry["affixes"]
	for row in piece["affixes"]:
		var affix_id := str((row as Dictionary)["id"])
		affixes[affix_id] = maxf(float(affixes.get(affix_id, 0.0)), float(piece["luck"]))
	entry["affixes"] = affixes
	book[key] = entry
	_state["forge_book"] = book
	_remove(instance_id)
	_emit({"event": GearRecord.EVENT_ITEM_ANALYZED,
		"instance_id": instance_id, "class_id": str(piece["class_id"]),
		"slot": str(piece["slot"]), "type": str(piece["type"]),
		"rarity": str(piece["rarity"]), "readout": readout.duplicate(true)})
	_persist()
	return readout


# --- The forge ------------------------------------------------------------------

## The forge's hold cap for one type in one slot: the rules'
## per-type count, widened by the extra-hold upgrade when it
## has been applied (hub upgrades widen; they never deepen).
func holds_cap() -> int:
	var cap := int((_rules.get("forge", {}) as Dictionary).get("holds_per_type", 0))
	if (_state.get("upgrades", []) as Array).has("extra-hold"):
		var upgrade: Dictionary = (_rules.get("forge_upgrades", {}) as Dictionary).get("extra-hold", {})
		cap += int(upgrade.get("holds_bonus", 0))
	return cap


## How many forge jobs run at once: one queue, plus the
## second-queue upgrade's lane when applied.
func forge_lanes() -> int:
	var lanes := 1
	if (_state.get("upgrades", []) as Array).has("second-queue"):
		var upgrade: Dictionary = (_rules.get("forge_upgrades", {}) as Dictionary).get("second-queue", {})
		lanes += int(upgrade.get("extra_lanes", 0))
	return lanes


func _lock_multiplier() -> float:
	var multiplier := float((_rules.get("forge", {}) as Dictionary).get("lock_cost_multiplier", 1.0))
	if (_state.get("upgrades", []) as Array).has("lock-relief"):
		var upgrade: Dictionary = (_rules.get("forge_upgrades", {}) as Dictionary).get("lock-relief", {})
		multiplier = float(upgrade.get("lock_cost_multiplier", multiplier))
	return multiplier


## Quote a forge batch: the gold and time the picks cost, or
## {} when the batch cannot be forged — the type + rarity is
## not unlocked in the book, the item level exceeds the book's
## analyzed max for the type (the clamp carries: the forge
## approaches peaks, it never sets them), the rarity is white
## (whites are never forged), a lock names a trait the book
## has not analyzed for the type + rarity, or the locks exceed
## the tier's lock count. Cost: the per-piece base for the
## rarity plus the per-level step, times quantity, with each
## lock multiplying the total by the lock multiplier (locks
## multiply cost sharply; lock-relief relieves exactly that).
func quote_forge(descriptor: Dictionary, rarity: String, item_level: int,
		quantity: int, locks: Array = []) -> Dictionary:
	if not _config_ok:
		_add_problem("forge quote refused: the gear machinery is not configured")
		return {}
	var descriptor_problems := GearRecord.validate_descriptor(descriptor)
	if not descriptor_problems.is_empty():
		_add_problem("forge quote refused: %s" % descriptor_problems[0])
		return {}
	if rarity == "white" or not GearRecord.RARITIES.has(rarity):
		_add_problem("forge quote refused: rarity '%s' cannot be forged" % rarity)
		return {}
	if quantity < 1:
		_add_problem("forge quote refused: quantity must be at least 1")
		return {}
	var slot_id := str(descriptor.get("slot", ""))
	var type_id := str(descriptor.get("type", ""))
	var entry := book_entry(slot_id, type_id, rarity)
	if entry.is_empty():
		_add_problem("forge quote refused: %s:%s:%s is not unlocked in the forge book"
				% [slot_id, type_id, rarity])
		return {}
	if item_level < 1 or item_level > int(entry["max_item_level"]):
		_add_problem("forge quote refused: item level %d is outside 1..%d (the book's analyzed max)"
				% [item_level, int(entry["max_item_level"])])
		return {}
	var tier: Dictionary = (_rules.get("rarity_tiers", {}) as Dictionary).get(rarity, {})
	if locks.size() > int(tier.get("forge_locks", 0)):
		_add_problem("forge quote refused: %d locks exceed the tier's %d"
				% [locks.size(), int(tier.get("forge_locks", 0))])
		return {}
	var known: Dictionary = entry.get("affixes", {})
	var seen_locks: Dictionary = {}
	for lock in locks:
		if not known.has(str(lock)):
			_add_problem("forge quote refused: lock '%s' is not analyzed for %s:%s:%s"
					% [str(lock), slot_id, type_id, rarity])
			return {}
		if seen_locks.has(str(lock)):
			_add_problem("forge quote refused: lock '%s' is named twice" % str(lock))
			return {}
		seen_locks[str(lock)] = true
	var forge: Dictionary = _rules.get("forge", {})
	var cost: Dictionary = forge.get("cost_gold", {})
	var per_piece_gold := int((cost.get("base_by_rarity", {}) as Dictionary).get(rarity, 0)) \
			+ int(cost.get("per_item_level", 0)) * item_level
	var gold := int(round(float(per_piece_gold * quantity) \
			* pow(_lock_multiplier(), float(locks.size()))))
	var time_table: Dictionary = forge.get("time_seconds", {})
	var per_piece_seconds := float((time_table.get("base_by_rarity", {}) as Dictionary).get(rarity, 0)) \
			+ float(time_table.get("per_item_level", 0)) * float(item_level)
	return {"gold": gold, "seconds": per_piece_seconds * float(quantity),
		"per_piece_seconds": per_piece_seconds}


## Start a forge batch: the quote is computed and recorded on
## the job as cost_paid — the record the refund rule pays back
## from — and the job joins the queue. Returns the job (a
## copy), or {} when the quote refuses.
func start_forge(descriptor: Dictionary, rarity: String, item_level: int,
		quantity: int, locks: Array = []) -> Dictionary:
	if not is_open():
		_add_problem("forge refused: no character is open")
		return {}
	var quote := quote_forge(descriptor, rarity, item_level, quantity, locks)
	if quote.is_empty():
		return {}
	var job := {
		"id": "job-%06d" % int(_state["next_seq"]),
		"class_id": str(descriptor.get("class_id", "")),
		"slot": str(descriptor.get("slot", "")),
		"type": str(descriptor.get("type", "")),
		"selectable_starter": bool(descriptor.get("selectable_starter", false)),
		"rarity": rarity, "item_level": item_level, "quantity": quantity,
		"made": 0, "locks": locks.duplicate(), "pieces": [],
		"cost_paid": int(quote["gold"]),
		"seconds_total": float(quote["seconds"]), "seconds_done": 0.0,
		"state": "working",
	}
	_state["next_seq"] = int(_state["next_seq"]) + 1
	(_state["forge_queue"] as Array).append(job)
	_persist()
	return job.duplicate(true)


## The queue (copies), in submission order.
func forge_queue() -> Array:
	return (_state.get("forge_queue", []) as Array).duplicate(true)


## Pause or resume the whole queue (the doc's reworked cancel
## rule: pausing or leaving pauses the queue and resumes it —
## nothing is dropped, nothing is lost).
func set_forge_paused(paused: bool) -> void:
	if not is_open():
		return
	_state["forge_paused"] = paused
	_persist()


func forge_paused() -> bool:
	return bool(_state.get("forge_paused", false))


## Advance the queue's work by elapsed seconds (the hub calls
## this as time passes; the service owns no clock). Active
## jobs — the first forge_lanes() working jobs — each accrue
## the full span (lanes run in parallel). A piece finishes
## each per-piece interval: it is rolled through the forge
## path (the luck window against the book's current peak) and
## waits at the anvil for the results screen, and grants its
## Smithing XP. A finished job emits forge_completed.
func advance_forge(seconds: float) -> void:
	if not is_open() or not _config_ok or seconds <= 0.0:
		return
	if forge_paused():
		return
	var lanes := forge_lanes()
	var active := 0
	var changed := false
	for job in _state["forge_queue"]:
		if active >= lanes:
			break
		if str((job as Dictionary)["state"]) != "working":
			continue
		active += 1
		var record: Dictionary = job
		record["seconds_done"] = float(record["seconds_done"]) + seconds
		changed = true
		var per_piece := float(record["seconds_total"]) / float(record["quantity"])
		while int(record["made"]) < int(record["quantity"]) \
				and float(record["seconds_done"]) >= per_piece * float(int(record["made"]) + 1):
			record["made"] = int(record["made"]) + 1
			_forge_one_piece(record)
		if int(record["made"]) >= int(record["quantity"]):
			record["state"] = "done"
			_emit({"event": GearRecord.EVENT_FORGE_COMPLETED,
				"job_id": str(record["id"]),
				"pieces": (record["pieces"] as Array).duplicate()})
	if changed:
		_persist()


## Roll one finished piece of a job onto the anvil.
func _forge_one_piece(job: Dictionary) -> void:
	var entry := book_entry(str(job["slot"]), str(job["type"]), str(job["rarity"]))
	var forge: Dictionary = _rules.get("forge", {})
	var rolled := _engine.roll_forged({
		"class_id": str(job["class_id"]), "slot": str(job["slot"]),
		"type": str(job["type"]),
		"selectable_starter": bool(job["selectable_starter"]),
	}, str(job["rarity"]), int(job["item_level"]), job["locks"],
		float(entry.get("luck_peak", 0.0)),
		float(forge.get("luck_window_floor", 1.0)), _rng)
	rolled["location"] = GearRecord.LOC_ANVIL
	var admitted := _admit(rolled)
	(job["pieces"] as Array).append(str(admitted["id"]))
	var event := {"event": GearRecord.EVENT_ITEM_FORGED,
		"instance_id": str(admitted["id"]), "job_id": str(job["id"]),
		"class_id": str(admitted["class_id"]), "rarity": str(admitted["rarity"])}
	_grant_smithing(float(forge.get("smithing_xp_per_piece", 0.0)), event)
	_emit(event)


## Cancel a working job: the pieces already made stay at the
## anvil (they were finished), and the unfinished share of the
## job's recorded cost is refunded — the doc's reworked rule:
## an unfinished piece is refunded, not dropped with its
## materials kept. Returns {refund_gold, made: [instance ids]},
## or {} when the job is not working.
func cancel_forge_job(job_id: String) -> Dictionary:
	if not is_open():
		return {}
	var queue: Array = _state["forge_queue"]
	for i in queue.size():
		var job: Dictionary = queue[i]
		if str(job["id"]) != job_id or str(job["state"]) != "working":
			continue
		var unmade := int(job["quantity"]) - int(job["made"])
		var refund := int(round(float(int(job["cost_paid"]) * unmade) \
				/ float(int(job["quantity"]))))
		var made_ids: Array = (job["pieces"] as Array).duplicate()
		queue.remove_at(i)
		_persist()
		return {"refund_gold": refund, "made": made_ids}
	return {}


## The finished batches awaiting the results screen: the
## anvil's instances (copies).
func forge_results() -> Array:
	return instances_at(GearRecord.LOC_ANVIL)


## Pick a results-screen piece as a forged hold — the only
## death-proof gear. The per-type-per-slot cap is a rule over
## the holds, enforced here. Returns false when the piece is
## not at the anvil or the cap is reached (the player releases
## an old hold, or keeps the old holds and resolves instead).
func pick_hold(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["location"]) != GearRecord.LOC_ANVIL:
		return false
	var held := 0
	for entry in _state["instances"]:
		var other: Dictionary = entry
		if str(other["location"]) == GearRecord.LOC_HOLD \
				and str(other["slot"]) == str(piece["slot"]) \
				and str(other["type"]) == str(piece["type"]):
			held += 1
	if held >= holds_cap():
		return false
	piece["location"] = GearRecord.LOC_HOLD
	piece["at_risk"] = false
	_persist()
	return true


## Release a hold back to the bank (it becomes ordinary gear
## again — at risk the next time it is taken below).
func release_hold(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["location"]) != GearRecord.LOC_HOLD:
		return false
	piece["location"] = GearRecord.LOC_BANK
	_persist()
	return true


## Resolve the results screen without (further) picks — "keep
## old holds" is the escape: every remaining anvil piece moves
## to the bank as ordinary forged gear. Returns how many moved.
func resolve_forge_results() -> int:
	if not is_open():
		return 0
	var moved := 0
	for entry in _state["instances"]:
		var piece: Dictionary = entry
		if str(piece["location"]) == GearRecord.LOC_ANVIL:
			piece["location"] = GearRecord.LOC_BANK
			moved += 1
	if moved > 0:
		_persist()
	return moved


# --- Salvage ---------------------------------------------------------------------

## Whether opt-in salvage is on: the profile setting, off by
## default (its settled default). Unbound settings read as off.
func salvage_enabled() -> bool:
	if _settings == null:
		return false
	return bool(_settings.get_setting("salvage_spare_gear"))


## The keep-bars, from the profile settings: a duplicate
## meeting either bar is kept.
func salvage_keep_bars() -> Dictionary:
	if _settings == null:
		return {"finish": 0.0, "fortune": 0.0}
	return {"finish": float(_settings.get_setting("salvage_finish_at_least")),
		"fortune": float(_settings.get_setting("salvage_fortune_at_least"))}


## Duplicate detection (the doc, exactly): a piece is a
## duplicate only if its item level is at or under the book's
## max for its type (any rarity — the type's depth in the
## book), every affix on it already exists in the book for its
## type + rarity, and no affix's luck beats the book's recorded
## peak for that affix. A piece with a new trait, a higher item
## level, or a luck roll beating the book is never a duplicate.
func is_duplicate(instance: Dictionary) -> bool:
	if str(instance.get("kind", "")) != GearRecord.KIND_GEAR:
		return false
	var slot_id := str(instance.get("slot", ""))
	var type_id := str(instance.get("type", ""))
	var type_max := 0
	var entry: Dictionary = {}
	var book: Dictionary = _state.get("forge_book", {})
	for key in book.keys():
		var parts := str(key).split(":")
		if parts.size() == 3 and parts[0] == slot_id and parts[1] == type_id:
			type_max = maxi(type_max, int((book[key] as Dictionary).get("max_item_level", 0)))
			if parts[2] == str(instance.get("rarity", "")):
				entry = book[key]
	if entry.is_empty() or type_max == 0:
		return false
	if int(instance.get("item_level", 0)) > type_max:
		return false
	var known: Dictionary = entry.get("affixes", {})
	for row in instance.get("affixes", []):
		var affix_id := str((row as Dictionary).get("id", ""))
		if not known.has(affix_id):
			return false
		if float(instance.get("luck", 0.0)) > float(known[affix_id]):
			return false
	return true


## Break a duplicate down for Smithing XP. The keep-bars are
## the player's protection: a duplicate meeting either bar
## (Quality at least the Finish bar, or Luck at least the
## Fortune bar) is kept, and this refuses. Non-duplicates
## refuse outright — salvage never touches a piece the book
## would learn from. Returns whether the piece was broken down.
func salvage_piece(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty():
		return false
	if str(piece["location"]) in [GearRecord.LOC_HOLD, GearRecord.LOC_STARTER]:
		return false
	if not is_duplicate(piece):
		return false
	var bars := salvage_keep_bars()
	if float(piece["quality"]) >= float(bars["finish"]) \
			and float(bars["finish"]) > 0.0:
		return false
	if float(piece["luck"]) >= float(bars["fortune"]) \
			and float(bars["fortune"]) > 0.0:
		return false
	if float(bars["finish"]) <= 0.0 and float(bars["fortune"]) <= 0.0:
		return false  # No bar set: nothing defines "spare" yet — keep.
	var table: Dictionary = (_rules.get("salvage", {}) as Dictionary).get("smithing_xp_by_rarity", {})
	var xp := float(table.get(str(piece["rarity"]), 0.0))
	var removed := _remove(instance_id)
	var event := {"event": GearRecord.EVENT_ITEM_SALVAGED,
		"instance_id": instance_id, "class_id": str(removed["class_id"]),
		"rarity": str(removed["rarity"])}
	_grant_smithing(xp, event)
	_emit(event)
	_persist()
	return true


# --- Potions and food ------------------------------------------------------------

## Equip a held potion kind in the potion slot (one equipped
## per run, as in the demo). The instance stays where it is;
## the slot names it.
func equip_potion(instance_id: String) -> bool:
	if not is_open():
		return false
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["kind"]) != GearRecord.KIND_POTION:
		return false
	_state["equipped_potion"] = instance_id
	_persist()
	return true


## The equipped potion instance (a copy), or {} when the slot
## is empty.
func equipped_potion() -> Dictionary:
	var id := str(_state.get("equipped_potion", ""))
	if id == "":
		return {}
	return instance(id)


## Refill at the start of a run (the doc): every held potion
## kind returns to its charge cap.
func note_run_started() -> void:
	if not is_open():
		return
	var changed := false
	for entry in _state["instances"]:
		var piece: Dictionary = entry
		if str(piece["kind"]) == GearRecord.KIND_POTION \
				and int(piece["charges"]) != int(piece["charge_cap"]):
			piece["charges"] = int(piece["charge_cap"])
			changed = true
	if changed:
		_persist()


## Use the equipped potion: spends a charge and returns its
## authored heal profile ({heal_amount, heal_speed,
## charges_left}) for the healing side to apply. An empty slot
## or an empty potion returns {} — the slot model has no
## benched-kind fallback (the doc: a benched kind has no
## meaning in the slot).
func use_potion() -> Dictionary:
	if not is_open():
		return {}
	var piece := _find(str(_state.get("equipped_potion", "")))
	if piece.is_empty() or int(piece["charges"]) <= 0:
		return {}
	piece["charges"] = int(piece["charges"]) - 1
	_persist()
	return {"heal_amount": float(piece["heal_amount"]),
		"heal_speed": float(piece["heal_speed"]),
		"charges_left": int(piece["charges"])}


## A recharge pickup (the drop side is the enemy drop table's;
## this is the API it consumes): tops up the EQUIPPED potion
## to its charge cap only — no overcharge, and no recharging
## benched kinds mid-run. Returns the charges added (0 when
## the slot is empty or already full).
func recharge_pickup() -> int:
	if not is_open():
		return 0
	var piece := _find(str(_state.get("equipped_potion", "")))
	if piece.is_empty():
		return 0
	var added := int(piece["charge_cap"]) - int(piece["charges"])
	if added <= 0:
		return 0
	piece["charges"] = int(piece["charge_cap"])
	_emit({"event": GearRecord.EVENT_POTION_RECHARGED,
		"instance_id": str(piece["id"]), "amount": added})
	_persist()
	return added


## Refill a named held potion's charges, up to its cap: the
## brewing side's door (Alchemy's charge model works through
## it), distinct from recharge_pickup — a pickup tops up the
## EQUIPPED potion only, mid-run; a brewer at the hub refills
## the kind they brewed for, equipped or benched. Returns the
## charges actually added (0 when the instance is not a held
## potion, the ask is empty, or the potion is already full).
func refill_potion(instance_id: String, charges: int) -> int:
	if not is_open() or charges < 1:
		return 0
	var piece := _find(instance_id)
	if piece.is_empty() or str(piece["kind"]) != GearRecord.KIND_POTION:
		return 0
	var added := mini(charges, int(piece["charge_cap"]) - int(piece["charges"]))
	if added <= 0:
		return 0
	piece["charges"] = int(piece["charges"]) + added
	_emit({"event": GearRecord.EVENT_POTION_RECHARGED,
		"instance_id": str(piece["id"]), "amount": added})
	_persist()
	return added


## How many of a food kind the character holds (the stack's
## count, 0 when none).
func food_count(class_id: String) -> int:
	for entry in _state.get("instances", []):
		var piece: Dictionary = entry
		if str(piece["kind"]) == GearRecord.KIND_FOOD \
				and str(piece["class_id"]) == class_id:
			return int(piece["count"])
	return 0


## Take one from a food stack: returns the kind's authored
## heal profile ({heal_amount, heal_speed}) for the healing
## side, or {} when the stack is empty. (Whether a same-kind
## effect already ticking makes a use free is the healing
## side's runtime rule — the stack itself just counts.)
func consume_food(class_id: String) -> Dictionary:
	if not is_open():
		return {}
	for entry in _state["instances"]:
		var piece: Dictionary = entry
		if str(piece["kind"]) == GearRecord.KIND_FOOD \
				and str(piece["class_id"]) == class_id:
			var profile := {"heal_amount": float(piece["heal_amount"]),
				"heal_speed": float(piece["heal_speed"])}
			piece["count"] = int(piece["count"]) - 1
			if int(piece["count"]) <= 0:
				_remove(str(piece["id"]))
			_persist()
			return profile
	return {}


# --- Upgrades (bag steps and the forge's widening list) ---------------------------

## Apply a hub/kit upgrade by id: a bag capacity step from the
## rules' bag table, or one of the forge's widening upgrades.
## This is the growth API hub construction and kit systems call
## when they land — capacity and caps derive from the applied
## set, never from hardcoded steps. Refuses unknown ids and
## re-application.
func apply_upgrade(upgrade_id: String) -> bool:
	if not is_open():
		return false
	var known := false
	if ((_rules.get("bag", {}) as Dictionary).get("upgrades", {}) as Dictionary).has(upgrade_id):
		known = true
	if (_rules.get("forge_upgrades", {}) as Dictionary).has(upgrade_id):
		known = true
	if not known:
		_add_problem("upgrade refused: '%s' is not a bag step or a forge widening" % upgrade_id)
		return false
	if (_state["upgrades"] as Array).has(upgrade_id):
		return false
	(_state["upgrades"] as Array).append(upgrade_id)
	_persist()
	return true


## The applied upgrade ids (a copy).
func upgrades() -> Array:
	return (_state.get("upgrades", []) as Array).duplicate()


# --- Set membership (data surfaces; bonuses are authored content) -----------------

## Artifact set counts for the current run: pieces count while
## carried (the doc) — the bag's artifacts, by set. The bonuses
## themselves are authored on the artifact subjects' records
## (items-and-equipment.md); this surface only counts.
func artifact_set_counts() -> Dictionary:
	var counts: Dictionary = {}
	for entry in _state.get("instances", []):
		var piece: Dictionary = entry
		if str(piece["kind"]) == GearRecord.KIND_ARTIFACT \
				and str(piece["location"]) == GearRecord.LOC_BAG \
				and str(piece["set_id"]) != "":
			counts[str(piece["set_id"])] = int(counts.get(str(piece["set_id"]), 0)) + 1
	return counts


## Gear set counts across everything owned (bank, bag, holds):
## the permanent axis's membership surface, by set. How these
## sets relate to the run-only artifact sets is the docs'
## named open question — the two surfaces are kept separate
## here, deliberately, until it settles.
func gear_set_counts() -> Dictionary:
	var counts: Dictionary = {}
	for entry in _state.get("instances", []):
		var piece: Dictionary = entry
		if str(piece["kind"]) in [GearRecord.KIND_GEAR, GearRecord.KIND_UNIQUE] \
				and str(piece["set_id"]) != "":
			counts[str(piece["set_id"])] = int(counts.get(str(piece["set_id"]), 0)) + 1
	return counts


# --- Reforge and augment (settled existence, undesigned mechanics) ----------------

## Reforge a top-end piece. Its existence and role are settled
## (inventory-and-gear.md: the top end's progression path for
## red-tier pieces, uniques, and sets); its mechanics are
## later design, named in the doc's open questions. Until they
## land, this door refuses plainly and changes nothing — the
## seam exists so callers can be written against the settled
## shape, not against an invented mechanic.
func reforge(instance_id: String) -> Dictionary:
	return _top_end_refusal("reforge", instance_id)


## Augment a top-end piece. See reforge() — the same settled
## existence, the same undesigned mechanics, the same refusal.
func augment(instance_id: String) -> Dictionary:
	return _top_end_refusal("augment", instance_id)


## Whether a piece walks the top-end paths at all: the ladder's
## top tier, a named unique, or a set piece.
func top_end_eligible(instance: Dictionary) -> bool:
	if str(instance.get("kind", "")) == GearRecord.KIND_UNIQUE:
		return true
	if str(instance.get("set_id", "")) != "":
		return true
	return str(instance.get("rarity", "")) == "red"


func _top_end_refusal(operation: String, instance_id: String) -> Dictionary:
	var piece := _find(instance_id)
	if piece.is_empty():
		return {"status": "refused", "operation": operation,
			"reason": "no such piece: %s" % instance_id}
	if not top_end_eligible(piece):
		return {"status": "refused", "operation": operation,
			"reason": "%s is a top-end path: only red-tier pieces, named uniques, and set pieces walk it" % operation}
	return {"status": "not_designed", "operation": operation,
		"reason": "%s's existence and role are settled, but its mechanics are later design (inventory-and-gear.md) — nothing was changed" % operation}


# --- Store validation ---------------------------------------------------------------

## The store validator (the runtime mirror of the record
## shapes): every instance a valid GearRecord with a unique
## id; book entries of the settled shape under well-formed
## keys; queue jobs of the settled shape; the equipped potion
## naming a held potion (or none).
func _validate_store(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if typeof(data.get("instances")) != TYPE_ARRAY:
		problems.append("inventory.instances must be a list of instances")
		return problems
	var ids: Dictionary = {}
	for entry in data["instances"]:
		if typeof(entry) != TYPE_DICTIONARY:
			problems.append("inventory.instances holds a non-record")
			continue
		for problem in GearRecord.validate_instance(entry):
			problems.append("inventory.instances: %s" % problem)
		var id := str((entry as Dictionary).get("id", ""))
		if ids.has(id):
			problems.append("instance id '%s' appears twice" % id)
		ids[id] = entry
	if typeof(data.get("forge_book")) != TYPE_DICTIONARY:
		problems.append("inventory.forge_book must be an object")
	else:
		for key in (data["forge_book"] as Dictionary).keys():
			var parts := str(key).split(":")
			if parts.size() != 3 or not GearRecord.SLOT_FAMILIES.has(parts[0]) \
					or not GearRecord.is_id(parts[1]) \
					or not GearRecord.RARITIES.has(parts[2]):
				problems.append("forge book key '%s' is not slot:type:rarity" % str(key))
				continue
			var entry: Variant = data["forge_book"][key]
			if typeof(entry) != TYPE_DICTIONARY:
				problems.append("forge book entry '%s' must be an object" % str(key))
				continue
			var row: Dictionary = entry
			if not GearRecord.is_int_value(row.get("max_item_level")) \
					or int(row.get("max_item_level", 0)) < 0:
				problems.append("forge book entry '%s': max_item_level must be a non-negative integer" % str(key))
			if typeof(row.get("luck_peak")) not in [TYPE_INT, TYPE_FLOAT] \
					or float(row.get("luck_peak", 0.0)) < 0.0:
				problems.append("forge book entry '%s': luck_peak must be a non-negative number" % str(key))
			if typeof(row.get("affixes")) != TYPE_DICTIONARY:
				problems.append("forge book entry '%s': affixes must be an object" % str(key))
			else:
				for affix_id in (row["affixes"] as Dictionary).keys():
					var peak: Variant = row["affixes"][affix_id]
					if not GearRecord.is_affix_id(str(affix_id)) \
							or typeof(peak) not in [TYPE_INT, TYPE_FLOAT] \
							or float(peak) < 0.0:
						problems.append("forge book entry '%s': affix peaks are numbers by affix id" % str(key))
	if typeof(data.get("forge_queue")) != TYPE_ARRAY:
		problems.append("inventory.forge_queue must be a list of jobs")
	else:
		for job in data["forge_queue"]:
			if typeof(job) != TYPE_DICTIONARY:
				problems.append("inventory.forge_queue holds a non-record")
				continue
			var row: Dictionary = job
			for field in ["id", "class_id", "slot", "type", "rarity", "state"]:
				if typeof(row.get(field)) != TYPE_STRING:
					problems.append("forge job: '%s' must be a string" % field)
			for field in ["item_level", "quantity", "made", "cost_paid"]:
				if not GearRecord.is_int_value(row.get(field)):
					problems.append("forge job: '%s' must be an integer" % field)
			for field in ["seconds_total", "seconds_done"]:
				if typeof(row.get(field)) not in [TYPE_INT, TYPE_FLOAT]:
					problems.append("forge job: '%s' must be a number" % field)
			if typeof(row.get("locks")) != TYPE_ARRAY or typeof(row.get("pieces")) != TYPE_ARRAY:
				problems.append("forge job: locks and pieces must be lists")
			if str(row.get("state", "")) not in ["working", "done"]:
				problems.append("forge job: state must be working or done")
	if typeof(data.get("upgrades")) != TYPE_ARRAY:
		problems.append("inventory.upgrades must be a list of upgrade ids")
	if typeof(data.get("forge_paused")) != TYPE_BOOL:
		problems.append("inventory.forge_paused must be a boolean")
	if not GearRecord.is_int_value(data.get("next_seq")) or int(data.get("next_seq", 0)) < 1:
		problems.append("inventory.next_seq must be a positive integer")
	var equipped := str(data.get("equipped_potion", ""))
	if typeof(data.get("equipped_potion")) != TYPE_STRING:
		problems.append("inventory.equipped_potion must be a string")
	elif equipped != "":
		if not ids.has(equipped) \
				or str((ids[equipped] as Dictionary).get("kind", "")) != GearRecord.KIND_POTION:
			problems.append("inventory.equipped_potion does not name a held potion")
	return problems


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("InventoryService: " + problem)

class_name QuestGenerator
extends RefCounted

## The quest generator (design/systems/quests.md, CM-systems-quests).
##
## A parameterized roll over a TEMPLATE REGISTRY — not the demo's
## closed pool of four hardcoded templates and its hardcoded
## 7-type target list, both ditched explicitly. Systems register
## errand templates as they land; a roll picks a template, draws a
## target from the template's pool in the tuning data, and builds
## a quest record whose needs and rewards scale with depth.
##
## Placement of the pieces (quests.md, the decision-6 boundary
## case, settled explicitly):
## - Templates are registered in code, by the systems that own
##   the verbs — the registry is this class; registering is the
##   only way in, there is no central list to amend.
## - Tuning — template weights, needs curves, reward tables,
##   offer parameters, and the target pools themselves — is
##   game-side data (the `quest_tuning` named set, read through
##   the game-data lookup), because it is gamewide balance.
## - Every referent is a DepthDriver subject id. Pool entries are
##   validated for shape, never for existence: DD content does
##   not flow yet, so the shipped pools are empty and every roll
##   over them honestly produces no offers.
##
## The roll context is the caller's statement of the player's
## position, and it is data, not a reach into other systems:
##   deepest_floor       the deepest floor the player has
##                       reached; an errand whose floor band
##                       starts deeper is never offerable
##   outlevelled_biomes  the biome subject ids the caller has
##                       determined the player out-levels — the
##                       gate for guardian targets. Progression
##                       makes the determination (its
##                       deepest-floor reading — see
##                       game/services/progression.gd); the
##                       generator consumes it, it does not
##                       invent the formula. The quest service
##                       builds this context from progression
##                       when the caller does not supply one.
##
## Boss targets (quests.md): Gate Masters and milestone bosses
## are NEVER valid targets — pool entries classed as either are
## filtered out of every roll, whatever pool or template names
## them. Guardians are valid only for the guardian-cull template,
## and only for biomes the context says the player out-levels.

var _tuning: Dictionary = {}
var _templates: Dictionary = {}
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init(tuning: Dictionary = {}) -> void:
	_tuning = tuning.duplicate(true)


## --- The registry ---------------------------------------------------

## Register one errand template. A template is the verb's shape:
## which canonical event advances it, which tuning pool its
## targets come from, its base need (before depth scaling), its
## progress mode, and how its reward is composed. Returns false
## (and records a problem) for a malformed template or a
## duplicate id — the registry does not silently rewrite a verb.
func register_template(template: Dictionary) -> bool:
	var problems := validate_template(template, _tuning)
	if not problems.is_empty():
		for problem in problems:
			_add_problem("template '%s': %s" % [str(template.get("id", "?")), problem])
		return false
	var id := str(template["id"])
	if _templates.has(id):
		_add_problem("template already registered: %s" % id)
		return false
	_templates[id] = template.duplicate(true)
	return true


## The starter registrations (quests.md): the demo's four verbs
## reworked — cull, extract, fetch, vanquish — plus the verbs the
## settled systems bring: gather-wood, fish/cook, clear-an-enemy-
## base, deliver/retrieve, and guardian culls. These are SHAPES
## over the tuning pools; with the shipped (empty) pools they
## roll nothing, which is the honest state until DD content
## flows and the pools are authored.
func register_starter_templates() -> void:
	register_template({
		"id": "cull", "event": QuestRecord.EVENT_ENEMY_KILLED,
		"pool": "cull_targets", "base_need": 5,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.cull",
		"xp_skill": "", "pays_gold": true, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "extract", "event": QuestRecord.EVENT_RESOURCE_EXTRACTED,
		"pool": "extract_resources", "base_need": 8,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.extract",
		"xp_skill": "", "pays_gold": true, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "fetch", "event": QuestRecord.EVENT_ITEM_RETRIEVED,
		"pool": "fetch_items", "base_need": 1,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.fetch",
		"xp_skill": "", "pays_gold": false, "pays_gear": true,
		"places_object": true, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "vanquish", "event": QuestRecord.EVENT_ENEMY_KILLED,
		"pool": "named_targets", "base_need": 1,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.vanquish",
		"xp_skill": "", "pays_gold": true, "pays_gear": false,
		"places_object": false, "spawn_lock": true, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "gather_wood", "event": QuestRecord.EVENT_RESOURCE_EXTRACTED,
		"pool": "gather_resources", "base_need": 6,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.gather_wood",
		"xp_skill": "woodcutting", "pays_gold": false, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	# Fish/cook advances on resource_extracted in this skeleton:
	# a catch IS a resource gained, and the canonical vocabulary
	# has no catch event of its own. Whether the vocabulary grows
	# one is the fishing system's question when it lands — flagged
	# here rather than silently extending the canonical list.
	register_template({
		"id": "fish_cook", "event": QuestRecord.EVENT_RESOURCE_EXTRACTED,
		"pool": "catch_resources", "base_need": 4,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.fish_cook",
		"xp_skill": "fishing", "pays_gold": false, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "clear_base", "event": QuestRecord.EVENT_BASE_CLEARED,
		"pool": "base_targets", "base_need": 1,
		"progress_mode": QuestRecord.MODE_SINGLE_DELVE,
		"title_key": "quest.title.clear_base",
		"xp_skill": "", "pays_gold": true, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "", "bonus_kind": "",
	})
	register_template({
		"id": "deliver", "event": QuestRecord.EVENT_ITEM_RETRIEVED,
		"pool": "delivery_items", "base_need": 1,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.deliver",
		"xp_skill": "", "pays_gold": false, "pays_gear": false,
		"places_object": true, "spawn_lock": false, "boss_gate": false,
		"bonus_pool": "recipe_rewards", "bonus_kind": "recipe",
	})
	register_template({
		"id": "guardian_cull", "event": QuestRecord.EVENT_GUARDIAN_KILLED,
		"pool": "guardian_targets", "base_need": 1,
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.guardian_cull",
		"xp_skill": "", "pays_gold": true, "pays_gear": false,
		"places_object": false, "spawn_lock": false, "boss_gate": true,
		"bonus_pool": "", "bonus_kind": "",
	})


func template_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in _templates.keys():
		ids.append(str(id))
	ids.sort()
	return ids


func has_template(id: String) -> bool:
	return _templates.has(id)


## The template shape's structural check. When the tuning names
## pools, the template's pools must be among them — a template
## pointing at an undeclared pool would roll nothing forever,
## silently.
static func validate_template(template: Dictionary, tuning: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if str(template.get("id", "")).is_empty():
		problems.append("template without an id")
	if not QuestRecord.INTAKE_EVENTS.has(str(template.get("event", ""))):
		problems.append("event '%s' is not a canonical intake event"
				% str(template.get("event", "")))
	var pools: Dictionary = tuning.get("pools", {})
	if str(template.get("pool", "")).is_empty():
		problems.append("template without a target pool")
	elif not pools.is_empty() and not pools.has(str(template["pool"])):
		problems.append("target pool '%s' is not declared in the tuning data"
				% str(template["pool"]))
	if not QuestRecord._is_int_value(template.get("base_need")) \
			or int(template.get("base_need", 0)) < 1:
		problems.append("base_need must be a positive integer")
	if not QuestRecord.PROGRESS_MODES.has(str(template.get("progress_mode", ""))):
		problems.append("progress_mode must be one of %s"
				% ", ".join(QuestRecord.PROGRESS_MODES))
	if str(template.get("title_key", "")).is_empty():
		problems.append("template without a title_key")
	for flag in ["pays_gold", "pays_gear", "places_object", "spawn_lock", "boss_gate"]:
		if typeof(template.get(flag, false)) != TYPE_BOOL:
			problems.append("'%s' must be a boolean" % flag)
	var bonus_kind := str(template.get("bonus_kind", ""))
	if not ["", "recipe", "materials", "unlock"].has(bonus_kind):
		problems.append("bonus_kind '%s' is not a bonus reward kind" % bonus_kind)
	if bonus_kind != "" and str(template.get("bonus_pool", "")).is_empty():
		problems.append("a bonus_kind without a bonus_pool pays nothing")
	if bonus_kind != "" and not pools.is_empty() \
			and not pools.has(str(template.get("bonus_pool", ""))):
		problems.append("bonus pool '%s' is not declared in the tuning data"
				% str(template.get("bonus_pool", "")))
	var pays_something := str(template.get("xp_skill", "")) != "" \
		or bool(template.get("pays_gold", false)) \
		or bool(template.get("pays_gear", false)) or bonus_kind != ""
	if not pays_something:
		problems.append("template declares no reward source (a quest always pays something)")
	return problems


## --- Offer parameters (tuning, with the doc's shipped values as
## the fallback when the set failed to load — the failure itself
## is a game-data problem at boot, recorded there) ---------------

func offer_count() -> int:
	return maxi(1, int(_tuning.get("offer_count", 3)))


func active_cap() -> int:
	return maxi(1, int(_tuning.get("active_cap", 1)))


func template_weight(id: String) -> float:
	var weights: Dictionary = _tuning.get("template_weights", {})
	return float(weights.get(id, 0.0))


## Each guardian-pool biome's final floor: for every biome the
## guardian targets name, the deepest floor the pool places that
## biome's boss content at. This is the caller-supplied span map
## progression's out-levelling determination reads (biome spans
## are content, and the pools are where this repo's content
## states them) — with the shipped (empty) pools it is empty,
## and no biome is out-levelled.
func guardian_biome_final_floors() -> Dictionary:
	var pools: Dictionary = _tuning.get("pools", {})
	var finals: Dictionary = {}
	for raw_entry in pools.get("guardian_targets", []):
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		var biome := str(entry.get("biome", ""))
		if biome == "":
			continue
		var top := int(entry.get("floor_max", 0))
		if top > int(finals.get(biome, 0)):
			finals[biome] = top
	return finals


## The depth band a floor falls in (bands are the tuning's needs/
## reward keying: needs curves and reward tables are functions of
## depth band). Out-of-range floors clamp to the nearest band.
func band_for_floor(floor_number: int) -> Dictionary:
	var bands: Array = _tuning.get("depth_bands", [])
	if bands.is_empty():
		return {}
	for entry in bands:
		var band: Dictionary = entry
		if floor_number >= int(band.get("floor_min", 1)) \
				and floor_number <= int(band.get("floor_max", 0)):
			return band.duplicate(true)
	if floor_number < int((bands[0] as Dictionary).get("floor_min", 1)):
		return (bands[0] as Dictionary).duplicate(true)
	return (bands[bands.size() - 1] as Dictionary).duplicate(true)


## --- The roll -------------------------------------------------------

## Roll a fresh set of offers for the board: up to `offer_count`
## records, at most one per template (the demo's board never
## showed two posters of a kind, and the discipline carries).
## Templates whose pools filter to nothing — empty pools, only
## unreachable targets, only forbidden bosses — simply do not
## appear; with the shipped placeholder pools the honest result
## is an empty board.
func roll_offers(context: Dictionary, rng: RandomNumberGenerator) -> Array:
	var available: Array = []
	for id in template_ids():
		if template_weight(id) <= 0.0:
			continue
		var template: Dictionary = _templates[id]
		var entries := _filtered_entries(template, context)
		if entries.is_empty():
			continue
		available.append({"template": template, "entries": entries})
	var offers: Array = []
	while offers.size() < offer_count() and not available.is_empty():
		var pick := _weighted_pick(available, rng)
		var chosen: Dictionary = available[pick]
		available.remove_at(pick)
		var entries: Array = chosen["entries"]
		var entry: Dictionary = entries[rng.randi() % entries.size()]
		var record := _build_record(chosen["template"], entry, context, rng)
		var problems := QuestRecord.validate_record(record)
		if problems.is_empty():
			offers.append(record)
		else:
			for problem in problems:
				_add_problem("roll produced an invalid record: %s" % problem)
	return offers


func _weighted_pick(available: Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for candidate in available:
		total += template_weight(str((candidate["template"] as Dictionary)["id"]))
	var roll := rng.randf() * total
	for i in available.size():
		roll -= template_weight(str((available[i]["template"] as Dictionary)["id"]))
		if roll < 0.0:
			return i
	return available.size() - 1


## The target filter, where the settled rules bite:
## - boss classes: a boss-gated template (guardian culls) draws
##   ONLY guardian-class entries, and only in biomes the context
##   says the player out-levels; every other template draws only
##   class "none". Gate Master and milestone entries pass NO
##   filter — they are progression gates, never bounties.
## - reachability: an entry whose floor band starts deeper than
##   the player has reached is never offerable.
func _filtered_entries(template: Dictionary, context: Dictionary) -> Array:
	var pools: Dictionary = _tuning.get("pools", {})
	var raw: Array = pools.get(str(template["pool"]), [])
	var deepest := int(context.get("deepest_floor", 1))
	var outlevelled: Array = context.get("outlevelled_biomes", [])
	var boss_gate := bool(template.get("boss_gate", false))
	var entries: Array = []
	for raw_entry in raw:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		var boss_class := str(entry.get("boss_class", QuestRecord.BOSS_NONE))
		if boss_gate:
			if boss_class != QuestRecord.BOSS_GUARDIAN:
				continue
			if not outlevelled.has(str(entry.get("biome", ""))):
				continue
		elif boss_class != QuestRecord.BOSS_NONE:
			continue
		if int(entry.get("floor_min", 0)) > deepest:
			continue
		entries.append(entry)
	return entries


func _build_record(template: Dictionary, entry: Dictionary,
		context: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var deepest := int(context.get("deepest_floor", 1))
	var floor_min := int(entry.get("floor_min", 0))
	var floor_max := int(entry.get("floor_max", 0))
	var depth_floor := floor_min if floor_min > 0 else maxi(1, deepest)
	var band := band_for_floor(depth_floor)
	# Needs scale with depth — except single-target errands
	# (vanquish, fetch, a guardian cull): one named foe is one
	# named foe at any depth, so a base need of 1 never scales.
	var base_need := int(template["base_need"])
	var need := base_need
	if base_need > 1:
		need = maxi(1, int(round(float(base_need) * float(band.get("need_scale", 1.0)))))
	var placement := 0
	if bool(template.get("places_object", false)):
		var lo := maxi(1, floor_min)
		var hi := floor_max if floor_max > 0 else deepest
		hi = mini(hi, deepest)
		if hi < lo:
			hi = lo
		placement = rng.randi_range(lo, hi)
	var record := {
		"id": "%s-%08x" % [str(template["id"]), rng.randi()],
		"kind": str(template["id"]),
		"source": QuestRecord.SOURCE_BOARD,
		"event": str(template["event"]),
		"target_subject": str(entry["subject"]),
		"target_name": str(entry.get("name", "")),
		"need": need,
		"have": 0,
		"floor": placement,
		"where": {"biome": str(entry.get("biome", "")),
			"floor_min": floor_min, "floor_max": floor_max},
		"progress_mode": str(template["progress_mode"]),
		"reward": _build_reward(template, band, need, rng),
		"title_key": str(template["title_key"]),
		"title_args": {"target": str(entry["subject"]), "count": need},
		"spawn_lock": bool(template.get("spawn_lock", false)),
	}
	if bool(template.get("spawn_lock", false)):
		record["title_args"]["name"] = str(entry.get("name", ""))
	return record


## The reward, composed from the template's declared sources and
## the depth band's table — aimable by construction: an XP
## component exists only with its skill named, gear names its
## rarity rung, and the bonus draw (recipe / materials / unlock)
## comes from the template's bonus pool when it has entries.
func _build_reward(template: Dictionary, band: Dictionary,
		need: int, rng: RandomNumberGenerator) -> Dictionary:
	var reward: Dictionary = {}
	var skill := str(template.get("xp_skill", ""))
	if skill != "":
		reward["xp"] = [{"skill": skill, "amount": int(band.get("xp", 0))}]
	if bool(template.get("pays_gold", false)):
		reward["gold"] = int(band.get("gold", 0))
	if bool(template.get("pays_gear", false)):
		reward["gear"] = {"rarity": str(band.get("gear_rarity", "green"))}
	var bonus_kind := str(template.get("bonus_kind", ""))
	if bonus_kind != "":
		var pools: Dictionary = _tuning.get("pools", {})
		var bonus: Array = pools.get(str(template.get("bonus_pool", "")), [])
		if not bonus.is_empty():
			var entry: Dictionary = bonus[rng.randi() % bonus.size()]
			match bonus_kind:
				"recipe":
					reward["recipe"] = str(entry["subject"])
				"materials":
					reward["materials"] = [{"subject": str(entry["subject"]), "count": need}]
				"unlock":
					reward["unlock"] = str(entry["subject"])
	return reward


func problems() -> Array[String]:
	return _problems.duplicate()


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("QuestGenerator: " + problem)

class_name GameDataService
extends RefCounted

## Per-subject game-data lookup (design/systems/data-model.md,
## CM-systems-game-data).
##
## Owns the game-side data layer: the data that is about the game,
## not about a DepthDriver subject's generation. (Subject tunables
## live in DepthDriver with the subject's record and arrive through
## the export; this service never reaches into the submodule.)
##
## Shape (data-model doc, "the per-subject data file layer"):
## - one JSON file per subject in `data/subjects/`, named after the
##   subject id, under the declared schema in
##   `data/subjects/subject.schema.json`;
## - named gamewide data sets in `data/sets/`, each with its own
##   declared schema beside it (`<name>.schema.json`);
## - access only through the lookups below — no system reads the
##   files itself.
##
## Validation has two sides. The prove gate is
## `tools/validate_data.py`, which checks the full schemas
## mechanically. This service enforces a mirror of the same rules at
## load and records every violation in `problems()`; the boot smoke
## prints that count as data_problems, so bad data fails the boot
## check instead of surfacing mid-game. Keep the mirror and the
## schema files in step: the schemas are the contract other tools
## read; this mirror is what the game enforces.
##
## Lookup discipline:
## - `get_subject` / `get_set` answer "what is there": a subject
##   with no game-side file is a normal answer (an empty Dictionary),
##   not an error — most subjects may not need one.
## - `get_value` / `get_set_value` / `require_subject` are the
##   fail-loud door for data a system *requires*: a missing subject,
##   set, or key pushes an error in plain words and returns null.
##   There are no silent defaults for required data.

const SUBJECTS_DIR := "res://data/subjects"
const SETS_DIR := "res://data/sets"
## The schema version this build reads (the `version` declared by
## the schema files; files carry it as their `schema_version`).
const SCHEMA_VERSION := 1
## The game's subject kinds: DepthDriver's type set for this
## game, exactly as `depthdriver.toml`'s `[types] order` declares
## it — the one vocabulary both this service's per-subject file
## validation and the export reader's consumption gate speak
## (a subject's game-side file names its DepthDriver type as its
## `kind`; an exported subject's `type` is the same word). The
## list has ONE source (the store's type set) and two mirrors —
## this constant and subject.schema.json's `kind` enum — tied
## together by a suite check (tests/test_data_layer.py) so the
## three cannot drift apart again: they did once, when the store
## type pass (PR #84) grew the set to 17 and this mirror stayed
## at 15, leaving `lore` and `story-scene` subjects to be
## validated by the reader and then silently skipped (DD-surface
## audit F1). The set grows only when the store's does.
const SUBJECT_KINDS: Array[String] = [
	"character", "customization", "npc", "enemy", "sub-boss", "boss",
	"equipment", "item", "projectile", "decoration", "resource",
	"biome", "building", "ui", "vfx", "lore", "story-scene",
]
## Allowed `hand_role` values, mirrored from subject.schema.json.
const HAND_ROLES: Array[String] = ["two_handed", "one_hand", "off_hand"]
## Required integer fields of the descent_structure set, mirrored
## from data/sets/descent_structure.schema.json.
const DESCENT_FIELDS: Array[String] = [
	"total_floors", "biome_count", "floors_per_biome",
	"milestone_boss_interval_floors", "final_floor",
]
## Allowed `hands` values in the starting_configurations set,
## mirrored from its schema.
const CONFIG_HANDS: Array[String] = ["two_handed", "one_hand_combo"]
## The quest tuning set's pool names, mirrored from
## data/sets/quest_tuning.schema.json. Every pool is a declared
## part of the set's shape; the generator draws only from these.
const QUEST_POOLS: Array[String] = [
	"cull_targets", "extract_resources", "fetch_items", "named_targets",
	"gather_resources", "catch_resources", "base_targets",
	"delivery_items", "guardian_targets", "recipe_rewards",
]
## Allowed `boss_class` values on quest pool entries, mirrored
## from the quest tuning schema: how the generator's boss-target
## filter classifies a pool entry (quests.md, "boss targets").
const QUEST_BOSS_CLASSES: Array[String] = [
	"none", "guardian", "gate_master", "milestone",
]
## The rarity ladder gear rewards name, mirrored from the quest
## tuning schema (the ladder itself is inventory-and-gear.md's).
const QUEST_RARITY_LADDER: Array[String] = [
	"white", "green", "blue", "purple", "orange", "red",
]
## Allowed style values in the progression set's weapon pairing
## table, mirrored from data/sets/progression.schema.json and
## design/systems/progression.md (the three combat styles).
const PROGRESSION_STYLES: Array[String] = ["strength", "magic", "ranged"]
## The gear rules set's slot families, mirrored from
## data/sets/gear_rules.schema.json: the pool families gear rolls
## draw from (inventory-and-gear.md's per-slot primaries).
const GEAR_SLOT_FAMILIES: Array[String] = [
	"weapon", "armor", "tool", "shield", "tome", "quiver",
]
## The most bonus affixes any tier carries (red's primary + 5):
## a slot family's pool must be able to fill it — the doc's
## rollability guardrail, mirrored here and in the schema's
## discipline (the gear service checks it again at bind).
const GEAR_MAX_BONUS_AFFIXES := 5
## The six settled enemy roles (design/systems/enemy-ai.md),
## mirrored from data/sets/enemy_tuning.schema.json: pack
## templates compose encounters from role slots, and only these
## roles may fill one.
const ENEMY_ROLES: Array[String] = [
	"bruiser", "tank", "ranged", "mage", "support", "skirmisher",
]
## The nine weapon and off-hand types combat defines attacks
## for (design/systems/combat.md): the six main-hand types of
## the starting configurations plus the three off-hand types.
## Mirrored from data/sets/combat.schema.json; the progression
## set's pairing table covers the main-hand six.
const COMBAT_WEAPON_TYPES: Array[String] = [
	"great-axe", "greatstaff", "longbow", "sword", "wand", "shortbow",
	"shield", "tome", "quiver",
]
## The attack kinds a definition may take (combat.md's attack
## shapes, as data): a melee arc, a projectile, an area, or a
## lunge that closes distance and strikes.
const COMBAT_ATTACK_KINDS: Array[String] = [
	"melee_arc", "projectile", "area", "lunge",
]

var _subjects: Dictionary = {}
var _sets: Dictionary = {}
var _problems: Array[String] = []


func _init() -> void:
	reload()


## (Re)loads every subject file and named set. Files that fail
## validation are skipped and recorded in `problems()` — bad data
## degrades loudly at boot, never silently mid-game.
func reload() -> void:
	_subjects.clear()
	_sets.clear()
	_problems.clear()
	_load_subjects()
	_load_sets()
	_check_starting_configurations()


func _load_subjects() -> void:
	var dir := DirAccess.open(SUBJECTS_DIR)
	if dir == null:
		_problems.append("subjects directory missing: %s" % SUBJECTS_DIR)
		return
	for file_name in dir.get_files():
		# Documentation, not subjects: the schema, the template, and
		# any other underscore-prefixed file.
		if not file_name.ends_with(".json"):
			continue
		if file_name.begins_with("_") or file_name == "subject.schema.json":
			continue
		_load_subject_file(SUBJECTS_DIR.path_join(file_name), file_name)


func _load_subject_file(path: String, file_name: String) -> void:
	var record: Variant = _read_json_object(path)
	if record == null:
		return
	for field in ["id", "kind", "schema_version"]:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return
	if typeof(record["id"]) != TYPE_STRING or not _is_subject_id(str(record["id"])):
		_problems.append("%s: 'id' must be a kebab-case string" % path)
		return
	var id := str(record["id"])
	if file_name != id + ".json":
		_problems.append("%s: file name does not match subject id '%s'" % [path, id])
		return
	if typeof(record["kind"]) != TYPE_STRING or not SUBJECT_KINDS.has(str(record["kind"])):
		_problems.append("%s: 'kind' must be one of the game's subject kinds (the DepthDriver type set)" % path)
		return
	if not _is_int_value(record["schema_version"]) or int(record["schema_version"]) != SCHEMA_VERSION:
		_problems.append("%s: 'schema_version' must be %d" % [path, SCHEMA_VERSION])
		return
	if record.has("hand_role"):
		if typeof(record["hand_role"]) != TYPE_STRING or not HAND_ROLES.has(str(record["hand_role"])):
			_problems.append("%s: 'hand_role' must be one of %s" % [path, ", ".join(HAND_ROLES)])
			return
	if _subjects.has(id):
		_problems.append("%s: duplicate subject id '%s'" % [path, id])
		return
	_subjects[id] = record


func _load_sets() -> void:
	var dir := DirAccess.open(SETS_DIR)
	if dir == null:
		_problems.append("sets directory missing: %s" % SETS_DIR)
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".json") or file_name.ends_with(".schema.json"):
			continue
		_load_set_file(SETS_DIR.path_join(file_name), file_name.trim_suffix(".json"))


func _load_set_file(path: String, set_name: String) -> void:
	if not FileAccess.file_exists(path.trim_suffix(".json") + ".schema.json"):
		_problems.append("%s: named set has no schema beside it" % path)
		return
	var record: Variant = _read_json_object(path)
	if record == null:
		return
	if not record.has("schema_version") or not _is_int_value(record["schema_version"]) \
			or int(record["schema_version"]) != SCHEMA_VERSION:
		_problems.append("%s: 'schema_version' must be %d" % [path, SCHEMA_VERSION])
		return
	match set_name:
		"descent_structure":
			for field in DESCENT_FIELDS:
				if not record.has(field) or not _is_int_value(record[field]) or int(record[field]) < 1:
					_problems.append("%s: '%s' must be a positive integer" % [path, field])
					return
		"starting_configurations":
			if not _check_configurations_shape(path, record):
				return
		"quest_tuning":
			if not _check_quest_tuning_shape(path, record):
				return
		"progression":
			if not _check_progression_shape(path, record):
				return
		"gear_rules":
			if not _check_gear_rules_shape(path, record):
				return
		"enemy_tuning":
			if not _check_enemy_tuning_shape(path, record):
				return
		"combat":
			if not _check_combat_shape(path, record):
				return
		"gathering":
			if not _check_gathering_shape(path, record):
				return
		"recipes":
			if not _check_recipes_shape(path, record):
				return
		"hub_growth":
			if not _check_hub_growth_shape(path, record):
				return
	_sets[set_name] = record


func _check_configurations_shape(path: String, record: Dictionary) -> bool:
	if not record.has("configurations") or typeof(record["configurations"]) != TYPE_ARRAY \
			or (record["configurations"] as Array).is_empty():
		_problems.append("%s: 'configurations' must be a non-empty array" % path)
		return false
	var seen: Dictionary = {}
	for entry in record["configurations"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each configuration must be an object" % path)
			return false
		var config: Dictionary = entry
		for field in ["id", "hands", "pieces"]:
			if not config.has(field):
				_problems.append("%s: configuration missing required field '%s'" % [path, field])
				return false
		if seen.has(str(config["id"])):
			_problems.append("%s: duplicate configuration id '%s'" % [path, str(config["id"])])
			return false
		seen[str(config["id"])] = true
		if not CONFIG_HANDS.has(str(config["hands"])):
			_problems.append("%s: configuration '%s' has unknown 'hands' value" % [path, str(config["id"])])
			return false
		if typeof(config["pieces"]) != TYPE_ARRAY or (config["pieces"] as Array).is_empty():
			_problems.append("%s: configuration '%s' must name at least one piece" % [path, str(config["id"])])
			return false
	return true


## The quest tuning set's shape, mirrored from
## data/sets/quest_tuning.schema.json: offer parameters, template
## weights, depth bands, and pools of subject-id entries. Pool
## entries name DepthDriver subjects — they are checked for SHAPE
## only, never for existence (quests.md: the game-side data names
## subjects, it does not redefine them; DD content does not flow
## yet, so the shipped pools are empty).
func _check_quest_tuning_shape(path: String, record: Dictionary) -> bool:
	for field in ["offer_count", "active_cap"]:
		if not record.has(field) or not _is_int_value(record[field]) \
				or int(record[field]) < 1:
			_problems.append("%s: '%s' must be a positive integer" % [path, field])
			return false
	if not record.has("template_weights") \
			or typeof(record["template_weights"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'template_weights' must be an object" % path)
		return false
	for template_id in (record["template_weights"] as Dictionary).keys():
		var weight: Variant = record["template_weights"][template_id]
		if typeof(weight) not in [TYPE_INT, TYPE_FLOAT] or float(weight) < 0.0:
			_problems.append("%s: template weight for '%s' must be a non-negative number"
					% [path, str(template_id)])
			return false
	if not record.has("depth_bands") or typeof(record["depth_bands"]) != TYPE_ARRAY \
			or (record["depth_bands"] as Array).is_empty():
		_problems.append("%s: 'depth_bands' must be a non-empty array" % path)
		return false
	for entry in record["depth_bands"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each depth band must be an object" % path)
			return false
		var band: Dictionary = entry
		for field in ["floor_min", "floor_max", "xp", "gold"]:
			if not band.has(field) or not _is_int_value(band[field]):
				_problems.append("%s: depth band '%s' needs an integer '%s'"
						% [path, str(band.get("id", "?")), field])
				return false
		if int(band["floor_min"]) < 1 or int(band["floor_max"]) < int(band["floor_min"]):
			_problems.append("%s: depth band '%s' has an empty floor range"
					% [path, str(band.get("id", "?"))])
			return false
		if not band.has("need_scale") or typeof(band["need_scale"]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(band["need_scale"]) < 0.0:
			_problems.append("%s: depth band '%s' needs a non-negative 'need_scale'"
					% [path, str(band.get("id", "?"))])
			return false
		if not QUEST_RARITY_LADDER.has(str(band.get("gear_rarity", ""))):
			_problems.append("%s: depth band '%s' has an unknown 'gear_rarity'"
					% [path, str(band.get("id", "?"))])
			return false
	if not record.has("pools") or typeof(record["pools"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'pools' must be an object" % path)
		return false
	for pool_name in QUEST_POOLS:
		var pools: Dictionary = record["pools"]
		if not pools.has(pool_name) or typeof(pools[pool_name]) != TYPE_ARRAY:
			_problems.append("%s: 'pools.%s' must be an array" % [path, pool_name])
			return false
		for entry in pools[pool_name]:
			if typeof(entry) != TYPE_DICTIONARY \
					or not _is_subject_id(str((entry as Dictionary).get("subject", ""))):
				_problems.append("%s: pool '%s' entry without a subject id"
						% [path, pool_name])
				return false
			var boss_class := str((entry as Dictionary).get("boss_class", "none"))
			if not QUEST_BOSS_CLASSES.has(boss_class):
				_problems.append("%s: pool '%s' entry '%s' has an unknown boss_class"
						% [path, pool_name, str(entry["subject"])])
				return false
	return true


## The progression set's shape, mirrored from its schema and
## design/systems/progression.md: the curve's two numbers, the
## keep fraction in [0, 1], a positive rate per venue, the kill
## bonus's two non-negative amounts, and a pairing table whose
## styles are the three combat styles.
func _check_progression_shape(path: String, record: Dictionary) -> bool:
	for field in ["curve", "run_end_keep_fraction", "venue_rates",
			"kill_bonus_xp", "weapon_styles"]:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return false
	if typeof(record["curve"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'curve' must be an object" % path)
		return false
	var curve: Dictionary = record["curve"]
	for field in ["xp_unit", "double_every_levels"]:
		if not curve.has(field) or typeof(curve[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(curve[field]) < 1.0:
			_problems.append("%s: 'curve.%s' must be a number >= 1" % [path, field])
			return false
	if typeof(record["run_end_keep_fraction"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(record["run_end_keep_fraction"]) < 0.0 \
			or float(record["run_end_keep_fraction"]) > 1.0:
		_problems.append("%s: 'run_end_keep_fraction' must lie in [0, 1]" % path)
		return false
	if typeof(record["venue_rates"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'venue_rates' must be an object" % path)
		return false
	var rates: Dictionary = record["venue_rates"]
	for venue in ["hub", "dungeon"]:
		if not rates.has(venue) or typeof(rates[venue]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(rates[venue]) <= 0.0:
			_problems.append("%s: 'venue_rates.%s' must be a positive number" % [path, venue])
			return false
	if typeof(record["kill_bonus_xp"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'kill_bonus_xp' must be an object" % path)
		return false
	var bonus: Dictionary = record["kill_bonus_xp"]
	for key in ["hitpoints", "defense"]:
		if not bonus.has(key) or typeof(bonus[key]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(bonus[key]) < 0.0:
			_problems.append("%s: 'kill_bonus_xp.%s' must be a non-negative number" % [path, key])
			return false
	if typeof(record["weapon_styles"]) != TYPE_DICTIONARY \
			or (record["weapon_styles"] as Dictionary).is_empty():
		_problems.append("%s: 'weapon_styles' must be a non-empty object" % path)
		return false
	var table: Dictionary = record["weapon_styles"]
	for weapon in table.keys():
		if typeof(table[weapon]) != TYPE_DICTIONARY:
			_problems.append("%s: 'weapon_styles.%s' must be an object" % [path, weapon])
			return false
		var row: Dictionary = table[weapon]
		for field in ["style", "attack_partner"]:
			if not PROGRESSION_STYLES.has(str(row.get(field, ""))):
				_problems.append("%s: 'weapon_styles.%s.%s' must be one of %s"
						% [path, weapon, field, ", ".join(PROGRESSION_STYLES)])
				return false
	return true


## The gear rules set's shape, mirrored from
## data/sets/gear_rules.schema.json and
## design/systems/inventory-and-gear.md: the ladder is exactly
## the six tiers in order with non-decreasing bonus counts; every
## source band names ladder tiers in order and weights only
## tiers inside its band (bands are explicit, never shrugged);
## every family's primaries and pool name affixes in the affix
## table; and the rollability guardrail — each family's pool,
## plus the Damage/Defense duplicate exception where it applies,
## can fill the top tier's bonus count.
func _check_gear_rules_shape(path: String, record: Dictionary) -> bool:
	for field in ["rarity_order", "rarity_tiers", "white_fixed",
			"quality_range", "luck_range", "affixes", "slot_families",
			"sources", "forge", "bag", "forge_upgrades", "salvage",
			"starter_conversion_xp"]:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return false
	var ladder: Array = []
	for tier in record["rarity_order"]:
		ladder.append(str(tier))
	if ladder != QUEST_RARITY_LADDER:
		_problems.append("%s: 'rarity_order' must be the settled six-tier ladder" % path)
		return false
	if typeof(record["rarity_tiers"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'rarity_tiers' must be an object" % path)
		return false
	var tiers: Dictionary = record["rarity_tiers"]
	var last_bonus := -1
	for tier in ladder:
		if not tiers.has(tier) or typeof(tiers[tier]) != TYPE_DICTIONARY:
			_problems.append("%s: 'rarity_tiers.%s' must be an object" % [path, tier])
			return false
		var row: Dictionary = tiers[tier]
		for field in ["bonus_affixes", "forge_locks"]:
			if not row.has(field) or not _is_int_value(row[field]) or int(row[field]) < 0:
				_problems.append("%s: 'rarity_tiers.%s.%s' must be a non-negative integer"
						% [path, tier, field])
				return false
		if not row.has("base_multiplier") \
				or typeof(row["base_multiplier"]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(row["base_multiplier"]) <= 0.0:
			_problems.append("%s: 'rarity_tiers.%s.base_multiplier' must be positive"
					% [path, tier])
			return false
		if int(row["bonus_affixes"]) < last_bonus:
			_problems.append("%s: bonus affix counts must not decrease up the ladder" % path)
			return false
		last_bonus = int(row["bonus_affixes"])
	if last_bonus != GEAR_MAX_BONUS_AFFIXES:
		_problems.append("%s: the top tier must carry %d bonus affixes"
				% [path, GEAR_MAX_BONUS_AFFIXES])
		return false
	if typeof(record["affixes"]) != TYPE_DICTIONARY \
			or (record["affixes"] as Dictionary).is_empty():
		_problems.append("%s: 'affixes' must be a non-empty object" % path)
		return false
	var affixes: Dictionary = record["affixes"]
	for affix_id in affixes.keys():
		if not _is_affix_id(str(affix_id)):
			_problems.append("%s: affix id '%s' is not a snake-case affix id" % [path, str(affix_id)])
			return false
		if typeof(affixes[affix_id]) != TYPE_DICTIONARY:
			_problems.append("%s: 'affixes.%s' must be an object" % [path, str(affix_id)])
			return false
		var arow: Dictionary = affixes[affix_id]
		for field in ["base", "per_item_level"]:
			if not arow.has(field) or typeof(arow[field]) not in [TYPE_INT, TYPE_FLOAT] \
					or float(arow[field]) < 0.0:
				_problems.append("%s: 'affixes.%s.%s' must be a non-negative number"
						% [path, str(affix_id), field])
				return false
	if typeof(record["slot_families"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'slot_families' must be an object" % path)
		return false
	var families: Dictionary = record["slot_families"]
	for family in GEAR_SLOT_FAMILIES:
		if not families.has(family) or typeof(families[family]) != TYPE_DICTIONARY:
			_problems.append("%s: 'slot_families.%s' must be an object" % [path, family])
			return false
		var frow: Dictionary = families[family]
		for field in ["primaries", "pool"]:
			if not frow.has(field) or typeof(frow[field]) != TYPE_ARRAY:
				_problems.append("%s: 'slot_families.%s.%s' must be an array"
						% [path, family, field])
				return false
		if str(frow.get("primary_pick", "")) not in ["all", "one"]:
			_problems.append("%s: 'slot_families.%s.primary_pick' must be 'all' or 'one'"
					% [path, family])
			return false
		if (frow["primaries"] as Array).is_empty():
			_problems.append("%s: 'slot_families.%s' needs at least one primary"
					% [path, family])
			return false
		var named: Dictionary = {}
		for field in ["primaries", "pool"]:
			for affix_id in frow[field]:
				if not affixes.has(str(affix_id)):
					_problems.append("%s: 'slot_families.%s.%s' names unknown affix '%s'"
							% [path, family, field, str(affix_id)])
					return false
				if field == "pool":
					if named.has(str(affix_id)):
						_problems.append("%s: 'slot_families.%s.pool' repeats '%s'"
								% [path, family, str(affix_id)])
						return false
					named[str(affix_id)] = true
		# The guardrail: the pool (plus the Damage/Defense
		# exception, when one of them is this family's primary)
		# must be able to fill the top tier's bonus count.
		var reachable := (frow["pool"] as Array).size()
		for primary in frow["primaries"]:
			if str(primary) in ["damage", "defense"]:
				reachable += 1
				break
		if reachable < GEAR_MAX_BONUS_AFFIXES:
			_problems.append(
				"%s: 'slot_families.%s' pool cannot fill the top tier's %d bonus affixes"
				% [path, family, GEAR_MAX_BONUS_AFFIXES])
			return false
	if typeof(record["sources"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'sources' must be an object" % path)
		return false
	for source in (record["sources"] as Dictionary).keys():
		var band: Variant = record["sources"][source]
		if typeof(band) != TYPE_DICTIONARY:
			_problems.append("%s: 'sources.%s' must be an object" % [path, str(source)])
			return false
		var brow: Dictionary = band
		var lo := ladder.find(str(brow.get("min_tier", "")))
		var hi := ladder.find(str(brow.get("max_tier", "")))
		if lo < 0 or hi < lo:
			_problems.append("%s: 'sources.%s' band is not a ladder range in order"
					% [path, str(source)])
			return false
		if typeof(brow.get("weights")) != TYPE_DICTIONARY:
			_problems.append("%s: 'sources.%s.weights' must be an object" % [path, str(source)])
			return false
		var weights: Dictionary = brow["weights"]
		for i in range(lo, hi + 1):
			var w: Variant = weights.get(ladder[i], 0)
			if typeof(w) not in [TYPE_INT, TYPE_FLOAT] or float(w) <= 0.0:
				_problems.append("%s: 'sources.%s' gives tier '%s' no positive weight"
						% [path, str(source), ladder[i]])
				return false
		for tier in weights.keys():
			if ladder.find(str(tier)) < lo or ladder.find(str(tier)) > hi:
				_problems.append("%s: 'sources.%s' weights tier '%s' outside its band"
						% [path, str(source), str(tier)])
				return false
	for section in ["white_fixed", "quality_range", "luck_range"]:
		if typeof(record[section]) != TYPE_DICTIONARY:
			_problems.append("%s: '%s' must be an object" % [path, section])
			return false
	for field in ["quality", "luck"]:
		var wf: Dictionary = record["white_fixed"]
		if not wf.has(field) or typeof(wf[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(wf[field]) <= 0.0:
			_problems.append("%s: 'white_fixed.%s' must be positive" % [path, field])
			return false
	for section in ["quality_range", "luck_range"]:
		var range_row: Dictionary = record[section]
		if not range_row.has("min") or not range_row.has("max") \
				or typeof(range_row["min"]) not in [TYPE_INT, TYPE_FLOAT] \
				or typeof(range_row["max"]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(range_row["min"]) <= 0.0 \
				or float(range_row["max"]) < float(range_row["min"]):
			_problems.append("%s: '%s' must be a positive min..max range" % [path, section])
			return false
	if typeof(record["forge"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'forge' must be an object" % path)
		return false
	var forge: Dictionary = record["forge"]
	if not forge.has("holds_per_type") or not _is_int_value(forge["holds_per_type"]) \
			or int(forge["holds_per_type"]) < 1:
		_problems.append("%s: 'forge.holds_per_type' must be a positive integer" % path)
		return false
	for field in ["luck_window_floor", "lock_cost_multiplier", "smithing_xp_per_piece"]:
		if not forge.has(field) or typeof(forge[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(forge[field]) < 0.0:
			_problems.append("%s: 'forge.%s' must be a non-negative number" % [path, field])
			return false
	if float(forge["luck_window_floor"]) <= 0.0 or float(forge["luck_window_floor"]) > 1.0:
		_problems.append("%s: 'forge.luck_window_floor' must lie in (0, 1]" % path)
		return false
	for field in ["cost_gold", "time_seconds"]:
		if not forge.has(field) or typeof(forge[field]) != TYPE_DICTIONARY:
			_problems.append("%s: 'forge.%s' must be an object" % [path, field])
			return false
		var table: Dictionary = forge[field]
		if typeof(table.get("base_by_rarity")) != TYPE_DICTIONARY:
			_problems.append("%s: 'forge.%s.base_by_rarity' must be an object" % [path, field])
			return false
		for tier in ladder:
			if tier == "white":
				continue
			var v: Variant = (table["base_by_rarity"] as Dictionary).get(tier, -1)
			if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or float(v) < 0.0:
				_problems.append("%s: 'forge.%s.base_by_rarity.%s' must be a non-negative number"
						% [path, field, tier])
				return false
	if typeof(record["bag"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'bag' must be an object" % path)
		return false
	var bag: Dictionary = record["bag"]
	if not bag.has("base_capacity") or not _is_int_value(bag["base_capacity"]) \
			or int(bag["base_capacity"]) < 1:
		_problems.append("%s: 'bag.base_capacity' must be a positive integer" % path)
		return false
	if typeof(bag.get("upgrades")) != TYPE_DICTIONARY:
		_problems.append("%s: 'bag.upgrades' must be an object" % path)
		return false
	for upgrade in (bag["upgrades"] as Dictionary).keys():
		var delta: Variant = bag["upgrades"][upgrade]
		if not _is_subject_id(str(upgrade)) or not _is_int_value(delta) or int(delta) < 1:
			_problems.append("%s: 'bag.upgrades.%s' must be a positive capacity step"
					% [path, str(upgrade)])
			return false
	if typeof(record["forge_upgrades"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'forge_upgrades' must be an object" % path)
		return false
	if typeof(record["salvage"]) != TYPE_DICTIONARY \
			or typeof((record["salvage"] as Dictionary).get("smithing_xp_by_rarity")) != TYPE_DICTIONARY:
		_problems.append("%s: 'salvage.smithing_xp_by_rarity' must be an object" % path)
		return false
	for tier in ladder:
		if tier == "white":
			continue
		var xp: Variant = (record["salvage"]["smithing_xp_by_rarity"] as Dictionary).get(tier, -1)
		if typeof(xp) not in [TYPE_INT, TYPE_FLOAT] or float(xp) < 0.0:
			_problems.append("%s: 'salvage.smithing_xp_by_rarity.%s' must be a non-negative number"
					% [path, tier])
			return false
	if typeof(record["starter_conversion_xp"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(record["starter_conversion_xp"]) < 0.0:
		_problems.append("%s: 'starter_conversion_xp' must be a non-negative number" % path)
		return false
	return true


## Tree-level cross-check, mirrored from tools/validate_data.py:
## every piece a starting configuration names must resolve to a
## subject file.
## The enemy tuning set's shape, mirrored from
## data/sets/enemy_tuning.schema.json (design/systems/enemy-ai.md):
## the spawn ecology's caps, the per-floor XP budget's composition,
## the pressure rule, the placement numbers, and the pack templates
## whose slots may only name the six settled roles. The caps and
## the budget's existence are the contract; the numbers are tuning.
func _check_enemy_tuning_shape(path: String, record: Dictionary) -> bool:
	for field in ["caps", "xp_budget", "pressure", "placement", "pack_templates"]:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return false
	if typeof(record["caps"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'caps' must be an object" % path)
		return false
	var caps: Dictionary = record["caps"]
	for field in ["max_active_enemies", "ambushes_per_floor",
			"pressure_waves_per_floor", "flee_events_per_floor",
			"reinforcements_per_flee", "summons_per_encounter"]:
		if not caps.has(field) or not _is_int_value(caps[field]) or int(caps[field]) < 0:
			_problems.append("%s: 'caps.%s' must be a non-negative integer" % [path, field])
			return false
	if int(caps["max_active_enemies"]) < 1:
		_problems.append("%s: 'caps.max_active_enemies' must be at least 1" % path)
		return false
	if typeof(record["xp_budget"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'xp_budget' must be an object" % path)
		return false
	var budget: Dictionary = record["xp_budget"]
	for field in ["room", "ambush", "pressure"]:
		if not budget.has(field) or not _is_int_value(budget[field]) or int(budget[field]) < 0:
			_problems.append("%s: 'xp_budget.%s' must be a non-negative integer" % [path, field])
			return false
	if typeof(record["pressure"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'pressure' must be an object" % path)
		return false
	var pressure: Dictionary = record["pressure"]
	if not pressure.has("idle_seconds") \
			or typeof(pressure["idle_seconds"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(pressure["idle_seconds"]) <= 0.0:
		_problems.append("%s: 'pressure.idle_seconds' must be positive" % path)
		return false
	if not pressure.has("wave_size") or not _is_int_value(pressure["wave_size"]) \
			or int(pressure["wave_size"]) < 1:
		_problems.append("%s: 'pressure.wave_size' must be a positive integer" % path)
		return false
	if typeof(record["placement"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'placement' must be an object" % path)
		return false
	var placement: Dictionary = record["placement"]
	for field in ["spawn_min_distance", "spawn_max_distance", "traveller_spacing"]:
		if not placement.has(field) or not _is_int_value(placement[field]) \
				or int(placement[field]) < 0:
			_problems.append("%s: 'placement.%s' must be a non-negative integer" % [path, field])
			return false
	if int(placement["spawn_max_distance"]) < int(placement["spawn_min_distance"]):
		_problems.append("%s: 'placement.spawn_max_distance' must not be below the minimum" % path)
		return false
	if not placement.has("activation_rate_per_second") \
			or typeof(placement["activation_rate_per_second"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(placement["activation_rate_per_second"]) <= 0.0:
		_problems.append("%s: 'placement.activation_rate_per_second' must be positive" % path)
		return false
	if typeof(record["pack_templates"]) != TYPE_ARRAY \
			or (record["pack_templates"] as Array).is_empty():
		_problems.append("%s: 'pack_templates' must be a non-empty array" % path)
		return false
	var seen: Dictionary = {}
	for entry in record["pack_templates"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each pack template must be an object" % path)
			return false
		var template: Dictionary = entry
		for field in ["id", "slots"]:
			if not template.has(field):
				_problems.append("%s: pack template missing required field '%s'" % [path, field])
				return false
		if seen.has(str(template["id"])):
			_problems.append("%s: duplicate pack template id '%s'" % [path, str(template["id"])])
			return false
		seen[str(template["id"])] = true
		if typeof(template["slots"]) != TYPE_ARRAY or (template["slots"] as Array).is_empty():
			_problems.append("%s: pack template '%s' must name at least one role slot"
					% [path, str(template["id"])])
			return false
		for slot in template["slots"]:
			if not ENEMY_ROLES.has(str(slot)):
				_problems.append("%s: pack template '%s' has unknown role slot '%s'"
						% [path, str(template["id"]), str(slot)])
				return false
	return true


## The combat set's shape, mirrored from
## data/sets/combat.schema.json: the player body's tuning and
## the attack definitions for the nine weapon/off-hand types.
## The settled shape the mirror guards: every type carries at
## least one special; the six main-hand types carry a primary
## (the off-hand three carry none — their one ability is their
## special); special ids are unique per type and each names its
## string through an ability.* key; attack kinds are the closed
## vocabulary. Numbers are tuning and are only checked sane
## (non-negative, fractions in range).
func _check_combat_shape(path: String, record: Dictionary) -> bool:
	if not record.has("player") or typeof(record["player"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'player' must be an object" % path)
		return false
	var player: Dictionary = record["player"]
	for field in ["max_hp", "mana_max", "mana_regen", "move_speed", "radius",
			"hurt_iframe_seconds", "dash_speed_mult", "dash_duration",
			"dash_cooldown", "hitstop_seconds", "attack_move_mult",
			"xp_use", "xp_kill", "respawn_seconds"]:
		if not player.has(field) or typeof(player[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(player[field]) < 0.0:
			_problems.append("%s: 'player.%s' must be a non-negative number" % [path, field])
			return false
	if not player.has("adrenaline") or typeof(player["adrenaline"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'player.adrenaline' must be an object" % path)
		return false
	var rush: Dictionary = player["adrenaline"]
	for field in ["window_seconds", "speed_mult", "xp_stack", "xp_max", "timeout_seconds"]:
		if not rush.has(field) or typeof(rush[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(rush[field]) < 0.0:
			_problems.append("%s: 'player.adrenaline.%s' must be a non-negative number"
					% [path, field])
			return false
	if not rush.has("kills") or not _is_int_value(rush["kills"]) or int(rush["kills"]) < 1:
		_problems.append("%s: 'player.adrenaline.kills' must be a positive integer" % path)
		return false
	if not record.has("weapons") or typeof(record["weapons"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'weapons' must be an object" % path)
		return false
	var weapons: Dictionary = record["weapons"]
	for type_id in COMBAT_WEAPON_TYPES:
		if not weapons.has(type_id) or typeof(weapons[type_id]) != TYPE_DICTIONARY:
			_problems.append("%s: 'weapons' has no definition for type '%s'" % [path, type_id])
			return false
		var weapon: Dictionary = weapons[type_id]
		var off_hand := type_id in ["shield", "tome", "quiver"]
		if off_hand and weapon.has("primary"):
			_problems.append("%s: off-hand type '%s' must not define a primary" % [path, type_id])
			return false
		if not off_hand:
			if not weapon.has("primary") or typeof(weapon["primary"]) != TYPE_DICTIONARY:
				_problems.append("%s: main-hand type '%s' must define a primary" % [path, type_id])
				return false
			if not _check_attack_def(path, type_id, "primary", weapon["primary"], false):
				return false
		if not weapon.has("specials") or typeof(weapon["specials"]) != TYPE_ARRAY \
				or (weapon["specials"] as Array).is_empty():
			_problems.append("%s: type '%s' must define at least one special" % [path, type_id])
			return false
		var seen: Dictionary = {}
		for entry in weapon["specials"]:
			if typeof(entry) != TYPE_DICTIONARY:
				_problems.append("%s: type '%s' has a special that is not an object"
						% [path, type_id])
				return false
			var special: Dictionary = entry
			if not _check_attack_def(path, type_id, str(special.get("id", "?")), special, true):
				return false
			if seen.has(str(special["id"])):
				_problems.append("%s: type '%s' repeats special id '%s'"
						% [path, type_id, str(special["id"])])
				return false
			seen[str(special["id"])] = true
	return true


## One attack definition's shape (a primary, or a special when
## `special` is set — specials additionally carry their id,
## name key, mana cost, cooldown, and windup: the fields the
## one-equipped-special rule binds).
func _check_attack_def(path: String, type_id: String, label: String,
		def: Dictionary, special: bool) -> bool:
	var where := "%s: type '%s' attack '%s'" % [path, type_id, label]
	if not def.has("kind") or not COMBAT_ATTACK_KINDS.has(str(def["kind"])):
		_problems.append("%s: 'kind' must be one of %s" % [where, ", ".join(COMBAT_ATTACK_KINDS)])
		return false
	if not def.has("damage") or typeof(def["damage"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(def["damage"]) < 0.0:
		_problems.append("%s: 'damage' must be a non-negative number" % where)
		return false
	for field in ["range", "arc_degrees", "duration_seconds", "knockback",
			"poise_damage", "projectile_speed", "spread_degrees", "radius",
			"target_distance", "lunge_distance"]:
		if def.has(field) and (typeof(def[field]) not in [TYPE_INT, TYPE_FLOAT]
				or float(def[field]) < 0.0):
			_problems.append("%s: '%s' must be a non-negative number" % [where, field])
			return false
	if def.has("hit_at") and (typeof(def["hit_at"]) not in [TYPE_INT, TYPE_FLOAT]
			or float(def["hit_at"]) < 0.0 or float(def["hit_at"]) > 1.0):
		_problems.append("%s: 'hit_at' must be a fraction in [0, 1]" % where)
		return false
	if def.has("arc_degrees") and float(def["arc_degrees"]) > 360.0:
		_problems.append("%s: 'arc_degrees' must not exceed 360" % where)
		return false
	if special:
		for field in ["id", "name_key"]:
			if not def.has(field) or typeof(def[field]) != TYPE_STRING \
					or str(def[field]).is_empty():
				_problems.append("%s: a special must carry a non-empty '%s'" % [where, field])
				return false
		if not str(def["name_key"]).begins_with("ability."):
			_problems.append("%s: 'name_key' must be an ability.* string key" % where)
			return false
		for field in ["mana_cost", "cooldown_seconds", "windup_seconds"]:
			if not def.has(field) or typeof(def[field]) not in [TYPE_INT, TYPE_FLOAT] \
					or float(def[field]) < 0.0:
				_problems.append("%s: '%s' must be a non-negative number" % [where, field])
				return false
	return true


## The gathering set's shape, mirrored from
## data/sets/gathering.schema.json: the shared gathering
## profile (the four skills' one rate profile — non-negative
## amounts and a chance cap in (0, 1]), the grade bands
## ascending by floor, the settled tool+kit pairings naming
## gathering skills and kit ids, and the fixture families —
## each validated by the node record's own validator, the one
## shape both the set's fixtures and a DepthDriver subject's
## family record answer to. At least one family per gathering
## skill must be present: the carry package's floor (one mining
## and one wood family per biome in full content; here, one
## fixture family per skill).
func _check_gathering_shape(path: String, record: Dictionary) -> bool:
	for field in ["profile", "grade_bands", "kits", "families"]:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return false
	if typeof(record["profile"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'profile' must be an object" % path)
		return false
	var profile: Dictionary = record["profile"]
	for field in ["xp_per_hit", "xp_on_deplete", "xp_per_cast", "xp_per_harvest",
			"chance_per_level", "chance_per_quality", "chance_cap"]:
		if not profile.has(field) or typeof(profile[field]) not in [TYPE_INT, TYPE_FLOAT] \
				or float(profile[field]) < 0.0:
			_problems.append("%s: 'profile.%s' must be a non-negative number" % [path, field])
			return false
	if float(profile["chance_cap"]) <= 0.0 or float(profile["chance_cap"]) > 1.0:
		_problems.append("%s: 'profile.chance_cap' must lie in (0, 1]" % path)
		return false
	if typeof(record["grade_bands"]) != TYPE_ARRAY \
			or (record["grade_bands"] as Array).is_empty():
		_problems.append("%s: 'grade_bands' must be a non-empty array" % path)
		return false
	var last_floor := 0
	for band in record["grade_bands"]:
		if typeof(band) != TYPE_DICTIONARY \
				or not _is_int_value((band as Dictionary).get("min_floor")) \
				or int((band as Dictionary)["min_floor"]) <= last_floor \
				or not _is_int_value((band as Dictionary).get("grade")) \
				or int((band as Dictionary)["grade"]) < 1:
			_problems.append("%s: 'grade_bands' must ascend by min_floor with grades >= 1"
					% path)
			return false
		last_floor = int((band as Dictionary)["min_floor"])
	if typeof(record["kits"]) != TYPE_DICTIONARY:
		_problems.append("%s: 'kits' must be an object" % path)
		return false
	for skill in (record["kits"] as Dictionary).keys():
		if not GatherNode.SKILLS.has(str(skill)) \
				or not _is_subject_id(str((record["kits"] as Dictionary)[skill])):
			_problems.append("%s: 'kits.%s' must name a gathering skill's kit id"
					% [path, str(skill)])
			return false
	if typeof(record["families"]) != TYPE_DICTIONARY \
			or (record["families"] as Dictionary).is_empty():
		_problems.append("%s: 'families' must be a non-empty object" % path)
		return false
	var skills_seen: Dictionary = {}
	for family_id in (record["families"] as Dictionary).keys():
		if not _is_subject_id(str(family_id)):
			_problems.append("%s: family id '%s' must be a kebab-case id"
					% [path, str(family_id)])
			return false
		var family: Dictionary = (record["families"] as Dictionary)[family_id]
		var family_problems := GatherNode.validate_family(family)
		if not family_problems.is_empty():
			_problems.append("%s: family '%s': %s" % [path, str(family_id), family_problems[0]])
			return false
		skills_seen[str(family["skill"])] = true
	for skill in GatherNode.SKILLS:
		if not skills_seen.has(skill):
			_problems.append("%s: no fixture family for the %s skill" % [path, skill])
			return false
	return true


## The recipes set's shape, mirrored from
## data/sets/recipes.schema.json: the making skills' recipe
## records — each validated whole by the recipe record's own
## validator, the one shape the set's fixtures and the records
## DepthDriver content will supply answer to — with unique ids
## and at least one fixture recipe per making skill, plus
## Cooking's discovery failure food (the botched meal a failed
## experiment produces) naming a food class with its profile.
func _check_recipes_shape(path: String, record: Dictionary) -> bool:
	if typeof(record.get("recipes")) != TYPE_ARRAY \
			or (record["recipes"] as Array).is_empty():
		_problems.append("%s: 'recipes' must be a non-empty array" % path)
		return false
	var seen: Dictionary = {}
	var skills_seen: Dictionary = {}
	for entry in record["recipes"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each recipe must be an object" % path)
			return false
		var recipe: Dictionary = entry
		var recipe_problems := RecipeRecord.validate_recipe(recipe)
		if not recipe_problems.is_empty():
			_problems.append("%s: recipe '%s': %s"
					% [path, str(recipe.get("id", "?")), recipe_problems[0]])
			return false
		if seen.has(str(recipe["id"])):
			_problems.append("%s: duplicate recipe id '%s'" % [path, str(recipe["id"])])
			return false
		seen[str(recipe["id"])] = true
		skills_seen[str(recipe["skill"])] = true
	for skill in RecipeRecord.SKILLS:
		if not skills_seen.has(skill):
			_problems.append("%s: no fixture recipe for the %s skill" % [path, skill])
			return false
	var discovery: Dictionary = record.get("discovery", {})
	var failure: Dictionary = discovery.get("failure_food", {})
	if not _is_subject_id(str(failure.get("class_id", ""))):
		_problems.append("%s: 'discovery.failure_food' must name a food class" % path)
		return false
	for field in ["heal_amount", "heal_speed"]:
		if typeof(failure.get(field)) not in [TYPE_INT, TYPE_FLOAT] \
				or float(failure.get(field, -1.0)) < 0.0:
			_problems.append("%s: 'discovery.failure_food.%s' must be a non-negative number"
					% [path, field])
			return false
	return true


## The hub growth set's shape, mirrored from
## data/sets/hub_growth.schema.json (design/world/hub.md):
## the construction table and the guild upgrades track —
## each entry validated whole by the hub record's own
## validators, the one shape the set's fixtures and the
## tables the design lands later answer to — with unique ids
## per table and every `requires` naming a real entry in its
## own table. Whether an effect's inventory upgrade exists
## is the hub service's bind-time cross-check against the
## gear rules (the mirror does not read across sets).
func _check_hub_growth_shape(path: String, record: Dictionary) -> bool:
	for field in ["construction", "guild_upgrades"]:
		if typeof(record.get(field)) != TYPE_ARRAY \
				or (record[field] as Array).is_empty():
			_problems.append("%s: '%s' must be a non-empty array" % [path, field])
			return false
	var construction_ids: Dictionary = {}
	for entry in record["construction"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each construction entry must be an object" % path)
			return false
		var row: Dictionary = entry
		var entry_problems := HubRecord.validate_construction(row)
		if not entry_problems.is_empty():
			_problems.append("%s: construction '%s': %s"
					% [path, str(row.get("id", "?")), entry_problems[0]])
			return false
		if construction_ids.has(str(row["id"])):
			_problems.append("%s: duplicate construction id '%s'" % [path, str(row["id"])])
			return false
		construction_ids[str(row["id"])] = true
	var guild_ids: Dictionary = {}
	for entry in record["guild_upgrades"]:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("%s: each guild upgrade must be an object" % path)
			return false
		var row: Dictionary = entry
		var entry_problems := HubRecord.validate_guild_upgrade(row)
		if not entry_problems.is_empty():
			_problems.append("%s: guild upgrade '%s': %s"
					% [path, str(row.get("id", "?")), entry_problems[0]])
			return false
		if guild_ids.has(str(row["id"])):
			_problems.append("%s: duplicate guild upgrade id '%s'" % [path, str(row["id"])])
			return false
		guild_ids[str(row["id"])] = true
	for entry in record["construction"]:
		var requires := str((entry as Dictionary).get("requires", ""))
		if requires != "" and not construction_ids.has(requires):
			_problems.append("%s: construction '%s' requires unknown '%s'"
					% [path, str((entry as Dictionary).get("id", "?")), requires])
			return false
	for entry in record["guild_upgrades"]:
		var requires := str((entry as Dictionary).get("requires", ""))
		if requires != "" and not guild_ids.has(requires):
			_problems.append("%s: guild upgrade '%s' requires unknown '%s'"
					% [path, str((entry as Dictionary).get("id", "?")), requires])
			return false
	return true


func _check_starting_configurations() -> void:
	if not _sets.has("starting_configurations"):
		return
	for entry in _sets["starting_configurations"]["configurations"]:
		for piece in entry["pieces"]:
			if not _subjects.has(str(piece)):
				_problems.append(
					"starting_configurations '%s': piece '%s' has no subject file in data/subjects/"
					% [str(entry["id"]), str(piece)])


func _read_json_object(path: String) -> Variant:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_problems.append("%s: not a JSON object" % path)
		return null
	return parsed


## JSON numbers arrive as floats from Godot's parser; an integer
## field is a whole number under either storage type.
func _is_int_value(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return float(value) == floor(float(value))
	return false


func _is_subject_id(id: String) -> bool:
	if id.is_empty():
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "-":
			return false
	return not id.begins_with("-") and not id.ends_with("-")


## Affix ids in the gear rules set are snake_case identifiers
## (life_steal, node_preservation) — the rules' own vocabulary,
## not subject ids.
func _is_affix_id(id: String) -> bool:
	if id.is_empty():
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_":
			return false
	return not id.begins_with("_") and not id.ends_with("_")


## The lookup surface. Systems ask; they never read the files
## directly.

## A subject's game-side data, or an empty Dictionary when the
## subject has no game-side file (a normal answer, not an error).
func get_subject(id: String) -> Dictionary:
	return _subjects.get(id, {})


func has_subject(id: String) -> bool:
	return _subjects.has(id)


func subject_ids() -> Array:
	var ids := _subjects.keys()
	ids.sort()
	return ids


## A named gamewide set, or an empty Dictionary when absent.
func get_set(set_name: String) -> Dictionary:
	return _sets.get(set_name, {})


func set_names() -> Array:
	var names := _sets.keys()
	names.sort()
	return names


## The fail-loud door for required data: returns the subject's
## value for `key`, or pushes an error in plain words and returns
## null when the subject or the key is absent. No silent defaults.
func get_value(subject_id: String, key: String) -> Variant:
	if not _subjects.has(subject_id):
		push_error("GameData: required subject '%s' has no game-side data file" % subject_id)
		return null
	var record: Dictionary = _subjects[subject_id]
	if not record.has(key):
		push_error("GameData: subject '%s' has no '%s' in its game-side data" % [subject_id, key])
		return null
	return record[key]


## The fail-loud door for a whole required subject record.
func require_subject(subject_id: String) -> Dictionary:
	if not _subjects.has(subject_id):
		push_error("GameData: required subject '%s' has no game-side data file" % subject_id)
		return {}
	return _subjects[subject_id]


## The fail-loud door for required values in a named set.
func get_set_value(set_name: String, key: String) -> Variant:
	if not _sets.has(set_name):
		push_error("GameData: required data set '%s' is not loaded" % set_name)
		return null
	var record: Dictionary = _sets[set_name]
	if not record.has(key):
		push_error("GameData: data set '%s' has no '%s'" % [set_name, key])
		return null
	return record[key]


func problems() -> Array[String]:
	return _problems

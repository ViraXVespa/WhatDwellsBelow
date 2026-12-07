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
## Allowed `kind` values, mirrored from subject.schema.json: the
## starting content types. The list grows by design decision.
const SUBJECT_KINDS: Array[String] = [
	"character", "customization", "npc", "enemy", "sub-boss", "boss",
	"equipment", "item", "projectile", "decoration", "resource", "ui",
	"biome", "building", "vfx",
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
		_problems.append("%s: 'kind' must be one of the starting content types" % path)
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


## Tree-level cross-check, mirrored from tools/validate_data.py:
## every piece a starting configuration names must resolve to a
## subject file.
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

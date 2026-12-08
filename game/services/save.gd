class_name SaveService
extends RefCounted

## Save service (design/systems/save.md, CM-systems-save).
##
## Owns the persistence discipline for the domain stores: one
## profile store (settings + the designated home for anything
## shared between characters, when a shared system arrives) and
## per-character campaign stores, one store per domain. The service
## persists stores; it never merges them into a global state object
## (architecture §1, data-model.md's domain split).
##
## Every store file is a JSON envelope:
##   {"format": ..., "store": <id>, "schema_version": <n>,
##    "checksum": <sha256 of the canonical data>, "data": {...}}
## The checksum is computed over a canonical serialization of the
## data alone (keys sorted, integral numbers without a fraction),
## so it can be recomputed by any tool that follows the same rules.
##
## The settled robust scheme (save.md) is implemented here:
## per-store schema versions; append-only migration steps (a step
## is a pure v_n -> v_n+1 transform, registered once and never
## edited — registering a second step for the same version is
## refused); load migrates a COPY through the chain, validates the
## result, and only then commits it; writes are atomic (temp file +
## rename) with rotating backups (.bak1, .bak2) and automatic
## fallback through them; unknown keys are preserved end to end;
## a save below a store's minimum supported version is refused
## plainly, through the localization door, never silently loaded.
##
## Domain stores plug in through register_store()/register_migration()
## as their systems land; the core roster (profile, character, run)
## is registered by register_core_stores().

const FORMAT := "wdb.save.store/1"
const SCOPE_PROFILE := "profile"
const SCOPE_CHARACTER := "character"
const REFUSAL_KEY := "save.unsupported_version"
const BACKUP_SUFFIXES: Array[String] = [".bak1", ".bak2"]

var _root: String
var _loc: LocService
var _stores: Dictionary = {}
var _migrations: Dictionary = {}
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init(root: String = "user://saves") -> void:
	_root = root


## The composer hands the save service the localization leaf so a
## version refusal can be phrased through the one string door.
func bind_loc(loc: LocService) -> void:
	_loc = loc


func problems() -> Array[String]:
	return _problems.duplicate()


# --- Store registry -------------------------------------------------

## Register a domain store. `defaults` is the fresh-state shape and
## the source of per-key defaults for purely additive changes;
## `validator` is a Callable(Dictionary) -> Array[String] returning
## problems (empty = valid) — the runtime mirror of the schema
## discipline. Returns false (and records a problem) if the id is
## already registered: a store's definition, like a migration step,
## is not rewritten in place.
func register_store(id: String, scope: String, current_version: int,
		defaults: Dictionary, validator: Callable,
		min_supported: int = 1) -> bool:
	if _stores.has(id):
		_add_problem("save store already registered: %s" % id)
		return false
	if scope != SCOPE_PROFILE and scope != SCOPE_CHARACTER:
		_add_problem("save store %s: unknown scope %s" % [id, scope])
		return false
	if current_version < 1 or min_supported < 1 or min_supported > current_version:
		_add_problem("save store %s: bad version bounds (current %d, floor %d)"
				% [id, current_version, min_supported])
		return false
	_stores[id] = {
		"scope": scope,
		"current_version": current_version,
		"min_supported": min_supported,
		"defaults": defaults.duplicate(true),
		"validator": validator,
	}
	return true


## Register the migration step that takes a store from
## `from_version` to `from_version + 1`. Steps are APPEND-ONLY:
## registering a step for a version that already has one is refused,
## so shipped history can only ever be extended, never edited.
func register_migration(id: String, from_version: int, step: Callable) -> bool:
	if not _stores.has(id):
		_add_problem("migration for unknown store: %s" % id)
		return false
	var steps: Dictionary = _migrations.get(id, {})
	if steps.has(from_version):
		_add_problem("migration step already registered for %s v%d (steps are append-only)"
				% [id, from_version])
		return false
	if from_version < 1 or from_version >= int(_stores[id]["current_version"]):
		_add_problem("migration step for %s v%d is outside the store's version range"
				% [id, from_version])
		return false
	steps[from_version] = step
	_migrations[id] = steps
	return true


func store_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in _stores.keys():
		ids.append(str(id))
	ids.sort()
	return ids


func current_version(id: String) -> int:
	if not _stores.has(id):
		return 0
	return int(_stores[id]["current_version"])


## The core roster that exists before any domain system lands: the
## profile store, the character record store, and the run store
## that carries the resumable run state (save.md: run state
## persists). Domain stores (progression, economy, ...) register
## themselves through the same door as their systems are built.
func register_core_stores() -> void:
	register_store("profile", SCOPE_PROFILE, 1,
			{"settings": {"language": "en", "last_seen_version": ""},
				"shared": {}},
			Callable(self, "_validate_profile"))
	register_store("character", SCOPE_CHARACTER, 1,
			{"id": "", "name": "", "starting_configuration": "",
				"customization": {}, "created_with_version": ""},
			Callable(self, "_validate_character"))
	register_store("run", SCOPE_CHARACTER, 1,
			{"in_run": false,
				"floor": {"floor_number": 0, "generation": {}},
				"player": {}, "run_inventory": {}},
			Callable(self, "_validate_run"))


func _validate_profile(data: Dictionary) -> Array[String]:
	return _check_types(data, {"settings": TYPE_DICTIONARY, "shared": TYPE_DICTIONARY})


func _validate_character(data: Dictionary) -> Array[String]:
	return _check_types(data, {
		"id": TYPE_STRING, "name": TYPE_STRING,
		"starting_configuration": TYPE_STRING,
		"customization": TYPE_DICTIONARY,
		"created_with_version": TYPE_STRING})


func _validate_run(data: Dictionary) -> Array[String]:
	return _check_types(data, {
		"in_run": TYPE_BOOL, "floor": TYPE_DICTIONARY,
		"player": TYPE_DICTIONARY, "run_inventory": TYPE_DICTIONARY})


## Structural mirror of a store's schema: known keys, when present,
## must hold the declared kind of value. Unknown keys are NOT a
## problem — they are preserved data (save.md), not errors.
func _check_types(data: Dictionary, kinds: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key in kinds.keys():
		if data.has(key) and typeof(data[key]) != int(kinds[key]):
			problems.append("key %s: expected %s, got %s" % [
				str(key), type_string(int(kinds[key])),
				type_string(typeof(data[key]))])
	return problems


# --- Paths ----------------------------------------------------------

func _store_path(id: String, character_id: String) -> String:
	var def: Dictionary = _stores[id]
	if str(def["scope"]) == SCOPE_PROFILE:
		return _root.path_join("profile").path_join(id + ".json")
	return _root.path_join("characters").path_join(character_id).path_join(id + ".json")


func _valid_character_id(character_id: String) -> bool:
	if character_id.is_empty():
		return false
	for ch in character_id:
		if not ("abcdefghijklmnopqrstuvwxyz0123456789-_".contains(ch)):
			return false
	return true


func list_characters() -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(_root.path_join("characters"))
	if dir != null:
		for name in dir.get_directories():
			if _valid_character_id(name):
				found.append(name)
	found.sort()
	return found


# --- Load -----------------------------------------------------------

## Load a store. The result is a Dictionary:
##   status: "ok" | "fresh" | "unsupported" | "unregistered"
##   data: the store's data (defaults on "fresh"; empty on
##         "unsupported" — a refused save is never half-exposed;
##         empty on "unregistered" — the store is not in the
##         registry, so there are no defaults to hand out, and
##         the status says so rather than dressing the refusal
##         up as a fresh store)
##   version: the schema version the data now conforms to
##   source: "primary" | "bak1" | "bak2" | "defaults" | ""
##   found_version / min_supported: set on "unsupported"
##   problems: what went wrong along the way (also in problems())
func load_store(id: String, character_id: String = "") -> Dictionary:
	if not _stores.has(id):
		_add_problem("load of unregistered store: %s" % id)
		return {"status": "unregistered", "data": {}, "version": 0,
			"source": "", "problems": ["unregistered store: %s" % id]}
	var def: Dictionary = _stores[id]
	if str(def["scope"]) == SCOPE_CHARACTER and not _valid_character_id(character_id):
		_add_problem("store %s needs a valid character id, got: %s" % [id, character_id])
		return {"status": "fresh", "data": {}, "version": 0,
			"source": "", "problems": ["invalid character id"]}
	var base := _store_path(id, character_id)
	var candidates: Array[String] = [base]
	for suffix in BACKUP_SUFFIXES:
		candidates.append(base + suffix)
	var any_file := false
	var load_problems: Array[String] = []
	for i in candidates.size():
		var path := candidates[i]
		if not FileAccess.file_exists(path):
			continue
		any_file = true
		var outcome := _load_candidate(id, path)
		if bool(outcome.get("unsupported", false)):
			# A below-floor save refuses plainly and immediately:
			# backups are older still, and no fresh state may
			# overwrite the refused save by accident.
			return {"status": "unsupported", "data": {},
				"version": int(outcome["version"]),
				"source": "",
				"found_version": int(outcome["version"]),
				"min_supported": int(def["min_supported"]),
				"problems": [str(outcome["problem"])]}
		if bool(outcome.get("ok", false)):
			var data: Dictionary = outcome["data"]
			var source := "primary" if i == 0 else str(BACKUP_SUFFIXES[i - 1]).trim_prefix(".")
			if source != "primary" or int(outcome["found_version"]) != int(def["current_version"]):
				# Commit only on success: a validated result that
				# came from a backup or an older version is written
				# back as the primary, without rotating the good
				# backups away.
				_write_envelope(base, make_envelope(id, int(def["current_version"]), data), false)
			return {"status": "ok", "data": data,
				"version": int(def["current_version"]),
				"source": source, "problems": load_problems}
		load_problems.append("%s: %s" % [path.get_file(), str(outcome["problem"])])
		_add_problem("store %s: %s" % [id, str(outcome["problem"])])
	if any_file:
		_add_problem("store %s: every copy failed; starting fresh" % id)
	return {"status": "fresh",
		"data": (def["defaults"] as Dictionary).duplicate(true),
		"version": int(def["current_version"]),
		"source": "defaults", "problems": load_problems}


## One candidate file through the full discipline: parse, envelope
## shape, floor, checksum, migrate a copy, fill additive defaults,
## validate. Returns {ok} or {problem} (or {unsupported, version}).
func _load_candidate(id: String, path: String) -> Dictionary:
	var def: Dictionary = _stores[id]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"problem": "%s does not parse as a save envelope" % path.get_file()}
	var envelope: Dictionary = parsed
	if str(envelope.get("format", "")) != FORMAT or str(envelope.get("store", "")) != id:
		return {"problem": "%s is not a %s envelope for store %s" % [path.get_file(), FORMAT, id]}
	if typeof(envelope.get("data")) != TYPE_DICTIONARY:
		return {"problem": "%s carries no data object" % path.get_file()}
	var version := int(envelope.get("schema_version", 0))
	if version < int(def["min_supported"]):
		return {"unsupported": true, "version": version,
			"problem": "version %d is below the supported floor %d"
				% [version, int(def["min_supported"])]}
	if version > int(def["current_version"]):
		return {"problem": "version %d is newer than this build's %d"
			% [version, int(def["current_version"])]}
	var data: Dictionary = (envelope["data"] as Dictionary).duplicate(true)
	if str(envelope.get("checksum", "")) != checksum_of(data):
		return {"problem": "%s failed its checksum" % path.get_file()}
	# Migrate the copy, step by step; the on-disk file is untouched
	# until a validated result is committed by the caller.
	var steps: Dictionary = _migrations.get(id, {})
	var v := version
	while v < int(def["current_version"]):
		if not steps.has(v):
			return {"problem": "no migration step registered for %s v%d -> v%d" % [id, v, v + 1]}
		var migrated: Variant = (steps[v] as Callable).call(data.duplicate(true))
		if typeof(migrated) != TYPE_DICTIONARY:
			return {"problem": "migration step %s v%d -> v%d did not return data" % [id, v, v + 1]}
		data = migrated
		v += 1
	_fill_defaults(data, def["defaults"])
	var validation: Array[String] = (def["validator"] as Callable).call(data)
	if not validation.is_empty():
		return {"problem": "validation failed: %s" % ["; ".join(validation)]}
	return {"ok": true, "data": data, "version": v, "found_version": version}


## Per-key defaults for purely additive changes: a key the data
## lacks takes its default (recursively, for nested shapes);
## a key the data HAS is never overwritten — defaults fill gaps,
## they do not edit values.
func _fill_defaults(data: Dictionary, defaults: Variant) -> void:
	if typeof(defaults) != TYPE_DICTIONARY:
		return
	for key in (defaults as Dictionary).keys():
		if not data.has(key):
			data[key] = (defaults as Dictionary)[key].duplicate(true) \
				if typeof((defaults as Dictionary)[key]) in [TYPE_DICTIONARY, TYPE_ARRAY] \
				else (defaults as Dictionary)[key]
		elif typeof(data[key]) == TYPE_DICTIONARY and typeof((defaults as Dictionary)[key]) == TYPE_DICTIONARY:
			_fill_defaults(data[key], (defaults as Dictionary)[key])


# --- Save -----------------------------------------------------------

## Persist a store's data at its current schema version. Missing
## keys are filled from defaults, the result is validated, and only
## a valid envelope is written — atomically, with the previous
## primary rotated into the backup chain.
func save_store(id: String, data: Dictionary, character_id: String = "") -> bool:
	if not _stores.has(id):
		_add_problem("save of unregistered store: %s" % id)
		return false
	var def: Dictionary = _stores[id]
	if str(def["scope"]) == SCOPE_CHARACTER and not _valid_character_id(character_id):
		_add_problem("store %s needs a valid character id, got: %s" % [id, character_id])
		return false
	var filled := data.duplicate(true)
	_fill_defaults(filled, def["defaults"])
	var validation: Array[String] = (def["validator"] as Callable).call(filled)
	if not validation.is_empty():
		_add_problem("store %s refused to save invalid data: %s" % [id, "; ".join(validation)])
		return false
	return _write_envelope(_store_path(id, character_id),
			make_envelope(id, int(def["current_version"]), filled), true)


## Atomic write: serialize to a temp file in the same directory,
## then rename into place — a crash mid-write can never corrupt
## the real save. With rotation, the outgoing primary becomes
## .bak1 and the old .bak1 becomes .bak2 first.
func _write_envelope(base_path: String, envelope: Dictionary, rotate: bool) -> bool:
	DirAccess.make_dir_recursive_absolute(base_path.get_base_dir())
	var tmp := base_path + ".tmp"
	var out := FileAccess.open(tmp, FileAccess.WRITE)
	if out == null:
		_add_problem("cannot open temp save file: %s" % tmp)
		return false
	out.store_string(JSON.stringify(envelope, "\t"))
	out.close()
	if rotate:
		var bak1 := base_path + BACKUP_SUFFIXES[0]
		var bak2 := base_path + BACKUP_SUFFIXES[1]
		if FileAccess.file_exists(bak2):
			DirAccess.remove_absolute(bak2)
		if FileAccess.file_exists(bak1):
			DirAccess.rename_absolute(bak1, bak2)
		if FileAccess.file_exists(base_path):
			DirAccess.rename_absolute(base_path, bak1)
	elif FileAccess.file_exists(base_path):
		DirAccess.remove_absolute(base_path)
	if DirAccess.rename_absolute(tmp, base_path) != OK:
		_add_problem("cannot move temp save into place: %s" % base_path)
		return false
	return true


# --- Character removal --------------------------------------------------

## Remove every persisted store for one character: the character's
## whole directory under the save root — its stores and their
## rotating backups — and nothing else. The profile and every other
## character are untouched. Returns false when the id is invalid or
## no such character exists on disk.
##
## The save service owns the mechanics because it owns the paths;
## whether a character MAY be removed (the roster's guards, the
## confirm chrome) is the caller's decision — menus-and-hud.md
## assigns deletion semantics to save.md, which fixes the structure
## this serves (one profile, per-character store sets) without
## mechanics of its own.
func delete_character_data(character_id: String) -> bool:
	if not _valid_character_id(character_id):
		_add_problem("delete needs a valid character id, got: %s" % character_id)
		return false
	var dir_path := _root.path_join("characters").path_join(character_id)
	if not DirAccess.dir_exists_absolute(dir_path):
		return false
	_remove_dir_recursive(dir_path)
	if DirAccess.dir_exists_absolute(dir_path):
		_add_problem("could not fully remove character data: %s" % character_id)
		return false
	return true


func _remove_dir_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_remove_dir_recursive(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


# --- Run state --------------------------------------------------------

## Whether a character has a run in progress to resume (save.md:
## run state persists). Reads the run store through the normal
## load discipline.
func has_active_run(character_id: String) -> bool:
	var result := load_store("run", character_id)
	if str(result["status"]) != "ok" and str(result["status"]) != "fresh":
		return false
	return bool((result["data"] as Dictionary).get("in_run", false))


# --- Refusal ----------------------------------------------------------

## The plain-words refusal for a below-floor save, phrased through
## the localization door (never a hardcoded player-visible string).
func refusal_message(result: Dictionary) -> String:
	if _loc != null:
		return _loc.text(REFUSAL_KEY)
	return REFUSAL_KEY


# --- Envelope + checksum (static, so tooling shares the format) -------

static func make_envelope(id: String, version: int, data: Dictionary) -> Dictionary:
	return {"format": FORMAT, "store": id, "schema_version": version,
		"checksum": checksum_of(data), "data": data.duplicate(true)}


static func checksum_of(data: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical_json(data).to_utf8_buffer())
	return ctx.finish().hex_encode()


## Canonical serialization for checksums: dictionary keys sorted,
## integral numbers written without a fraction, no incidental
## whitespace. Any tool following these rules recomputes the same
## checksum from the same data (the Python suite does exactly this
## over the golden saves).
static func canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_DICTIONARY:
			var dict := value as Dictionary
			var keys: Array[String] = []
			for key in dict.keys():
				keys.append(str(key))
			keys.sort()
			var parts: Array[String] = []
			for key in keys:
				parts.append(JSON.stringify(key) + ":" + canonical_json(dict[key]))
			return "{" + ",".join(parts) + "}"
		TYPE_ARRAY:
			var parts: Array[String] = []
			for item in (value as Array):
				parts.append(canonical_json(item))
			return "[" + ",".join(parts) + "]"
		TYPE_STRING:
			return JSON.stringify(value)
		TYPE_INT:
			return str(value)
		TYPE_FLOAT:
			var f := float(value)
			if f == floor(f) and absf(f) < 9007199254740992.0:
				return str(int(f))
			return str(f)
		TYPE_BOOL:
			return "true" if bool(value) else "false"
		TYPE_NIL:
			return "null"
	return JSON.stringify(str(value))


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("SaveService: " + problem)

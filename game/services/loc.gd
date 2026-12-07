class_name LocService
extends RefCounted

## Localization leaf service (design/architecture.md §7,
## design/systems/localization.md, CM-systems-loc).
##
## Owns the language registry, the string tables, and the active
## locale — and nothing else. It is a standalone leaf in the spirit
## of the demo's App-repair split: any system may be handed a
## reference, but the service reaches into no other system.
##
## Strings are keyed data, never embedded in code. One JSON table
## per language lives in `data/strings/<code>.json`, a flat object
## of "area.name" keys to strings, keyed identically across
## languages. `data/strings/languages.json` is the registry: the
## source language plus every shipped language. Adding a language
## is adding a registry row and a table — data, never code.
##
## Lookup is the one door: text(key) tries the active language,
## then the source language (English). A key absent from a
## non-source language is the translation pipeline's normal state
## and falls back silently; a key absent from the SOURCE table is
## broken data — it is recorded in problems(), counted by the boot
## data check, and the key itself renders so the gap is visible
## rather than silent.

const STRINGS_DIR := "res://data/strings"
const REGISTRY_PATH := STRINGS_DIR + "/languages.json"
## Used only if the registry itself is unreadable; the registry is
## the authority whenever it loads.
const FALLBACK_SOURCE := "en"

var _source: String = FALLBACK_SOURCE
var _locales: Array[String] = []
var _tables: Dictionary = {}
var _active: String = FALLBACK_SOURCE
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init() -> void:
	_load_registry()
	_load_tables()
	_active = _source


## --- Registry and tables -------------------------------------------

func _load_registry() -> void:
	if not FileAccess.file_exists(REGISTRY_PATH):
		_add_problem("language registry missing: %s" % REGISTRY_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		_add_problem("%s: not a JSON object" % REGISTRY_PATH)
		return
	var registry: Dictionary = parsed
	_source = str(registry.get("source", FALLBACK_SOURCE))
	var languages: Variant = registry.get("languages", [])
	if typeof(languages) != TYPE_ARRAY:
		_add_problem("%s: 'languages' is not a list" % REGISTRY_PATH)
		return
	for entry in languages:
		if typeof(entry) != TYPE_DICTIONARY or not entry.has("code"):
			_add_problem("%s: language entry without a 'code'" % REGISTRY_PATH)
			continue
		var code := str(entry["code"])
		if _locales.has(code):
			_add_problem("%s: duplicate language code '%s'" % [REGISTRY_PATH, code])
			continue
		_locales.append(code)
	if not _locales.has(_source):
		_add_problem("%s: source language '%s' is not in the language list"
				% [REGISTRY_PATH, _source])


func _load_tables() -> void:
	# The source table loads first: it defines the key set every
	# other language is validated against.
	var order: Array[String] = [_source]
	for code in _locales:
		if code != _source:
			order.append(code)
	for code in order:
		_load_table(code)


func _load_table(code: String) -> void:
	var path := "%s/%s.json" % [STRINGS_DIR, code]
	if not FileAccess.file_exists(path):
		_add_problem("registered language '%s' has no string table: %s" % [code, path])
		_tables[code] = {}
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_add_problem("%s: not a JSON object" % path)
		_tables[code] = {}
		return
	var source_keys: Dictionary = _tables.get(_source, {})
	var table: Dictionary = {}
	for key in parsed:
		var value: Variant = parsed[key]
		if typeof(value) != TYPE_STRING:
			_add_problem("%s: key '%s' is not a string" % [path, key])
			continue
		if code != _source and not source_keys.has(key):
			# A translation may only ever carry keys the source set
			# defines; anything else is an orphan, not a string.
			_add_problem("%s: key '%s' has no source string (orphan)" % [path, key])
			continue
		table[key] = value
	_tables[code] = table


## --- The lookup surface --------------------------------------------
## Systems ask for a key; they never read a language's file.

## Switches the active language. An unregistered language is broken
## data: it is recorded, and lookups keep using the source table.
func load_locale(locale: String) -> void:
	if not _tables.has(locale):
		_add_problem("locale '%s' is not in the language registry" % locale)
		_active = _source
		return
	_active = locale


func locale() -> String:
	return _active


func source_locale() -> String:
	return _source


func registered_locales() -> Array[String]:
	return _locales.duplicate()


## The one lookup every system uses: Loc.text("menu.title").
## Active language first, source language second; a key missing
## from both is a data problem and returns the key itself.
func text(key: String) -> String:
	var active_table: Dictionary = _tables.get(_active, {})
	if active_table.has(key):
		return str(active_table[key])
	var source_table: Dictionary = _tables.get(_source, {})
	if source_table.has(key):
		return str(source_table[key])
	_add_problem("missing string key '%s' (absent from source language '%s')"
			% [key, _source])
	return key


func has(key: String) -> bool:
	var active_table: Dictionary = _tables.get(_active, {})
	if active_table.has(key):
		return true
	var source_table: Dictionary = _tables.get(_source, {})
	return source_table.has(key)


## How many distinct keys resolve in the active language (its own
## strings plus everything it falls back to).
func key_count() -> int:
	var keys: Dictionary = {}
	var source_table: Dictionary = _tables.get(_source, {})
	for key in source_table:
		keys[key] = true
	var active_table: Dictionary = _tables.get(_active, {})
	for key in active_table:
		keys[key] = true
	return keys.size()


## Every data problem found while loading the registry and tables,
## plus every source-missing key a lookup has hit. The boot data
## check counts these; a healthy tree reports none.
func problems() -> Array[String]:
	return _problems


func _add_problem(message: String) -> void:
	if _problem_seen.has(message):
		return
	_problem_seen[message] = true
	_problems.append(message)

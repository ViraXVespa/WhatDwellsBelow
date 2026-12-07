class_name LocService
extends RefCounted

## Localization leaf service (design/architecture.md §7, CM-systems-loc).
##
## Owns the string table and the active locale — and nothing else. It is
## a standalone leaf in the spirit of the demo's App-repair split: any
## system may be handed a reference, but the service reaches into no
## other system.
##
## Strings are keyed data, never embedded in code. Tables live in
## `data/strings/<locale>.json`. Only English ships in the skeleton;
## the 9-language starter set (design/systems/localization.md) arrives
## through the automated translation pipeline, which writes more tables
## in exactly this shape — adding a language is a data drop, not a code
## change.

const STRINGS_DIR := "res://data/strings"
const DEFAULT_LOCALE := "en"

var _locale: String = DEFAULT_LOCALE
var _table: Dictionary = {}


func _init() -> void:
	load_locale(DEFAULT_LOCALE)


## Loads (or reloads) the string table for `locale`. A missing table is
## not an error at skeleton stage: lookups fall back to the key itself,
## so a missing string is visible rather than silent.
func load_locale(locale: String) -> void:
	_locale = locale
	_table = {}
	var path := "%s/%s.json" % [STRINGS_DIR, locale]
	if not FileAccess.file_exists(path):
		push_warning("LocService: no string table at %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		_table = parsed
	else:
		push_warning("LocService: string table at %s is not a JSON object" % path)


func locale() -> String:
	return _locale


## The one lookup every system uses: Loc.text("menu.title").
## Unknown keys return the key itself (plain-words degradation).
func text(key: String) -> String:
	var value: Variant = _table.get(key, key)
	return str(value)


func has(key: String) -> bool:
	return _table.has(key)


func key_count() -> int:
	return _table.size()

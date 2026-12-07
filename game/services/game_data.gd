class_name GameDataService
extends RefCounted

## Per-subject game-data lookup (design/architecture.md §3,
## CM-systems-game-data).
##
## Owns the game-side data files for subjects — the data that is about
## the game, not about a DepthDriver subject's generation. (Subject
## tunables live in DepthDriver with the subject's record; this service
## never reaches into the submodule.)
##
## Shape: one JSON file per subject in `data/subjects/`, validated
## against the required-field schema mirrored from
## `data/subjects/subject.schema.json`, read through the lookups below.
## No code-as-data tables: adding a subject is adding a file.

const SUBJECTS_DIR := "res://data/subjects"
## Required fields per data/subjects/subject.schema.json. Keep the two
## in step: the schema file is the contract other tools read; this list
## is what the game enforces at load.
const REQUIRED_FIELDS: Array[String] = ["id", "kind"]

var _subjects: Dictionary = {}
var _problems: Array[String] = []


func _init() -> void:
	reload()


## (Re)loads every subject file. Files that fail validation are skipped
## and recorded in `problems()` — a bad data file degrades loudly at
## boot, never silently mid-game.
func reload() -> void:
	_subjects.clear()
	_problems.clear()
	var dir := DirAccess.open(SUBJECTS_DIR)
	if dir == null:
		_problems.append("subjects directory missing: %s" % SUBJECTS_DIR)
		return
	for file_name in dir.get_files():
		# Documentation, not subjects: the schema, the template, and any
		# other underscore-prefixed file.
		if not file_name.ends_with(".json"):
			continue
		if file_name.begins_with("_") or file_name == "subject.schema.json":
			continue
		_load_subject_file(SUBJECTS_DIR.path_join(file_name))


func _load_subject_file(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_problems.append("%s: not a JSON object" % path)
		return
	var record: Dictionary = parsed
	for field in REQUIRED_FIELDS:
		if not record.has(field):
			_problems.append("%s: missing required field '%s'" % [path, field])
			return
	var id := str(record["id"])
	if _subjects.has(id):
		_problems.append("%s: duplicate subject id '%s'" % [path, id])
		return
	_subjects[id] = record


## The lookup surface. Systems ask; they never read the files directly.
func get_subject(id: String) -> Dictionary:
	return _subjects.get(id, {})


func has_subject(id: String) -> bool:
	return _subjects.has(id)


func subject_ids() -> Array:
	var ids := _subjects.keys()
	ids.sort()
	return ids


func problems() -> Array[String]:
	return _problems

class_name ExportReaderService
extends RefCounted

## The single DepthDriver export reader (design/content/content-pipeline.md,
## CM-content).
##
## The one door through which exported content enters the game. Systems
## ask this reader for subjects by type and id; no system reads export
## files directly, and there is no second path, no placeholder fallback,
## and no ad-hoc file reference — the failure mode the integration design
## exists to prevent.
##
## The reader validates the whole export at load, before anything
## consumes it: the index, the data document, and every subject document
## must be present, parse, carry the expected schema identification, and
## agree with each other. Anything missing, malformed, or mismatched is
## recorded in `problems()` in plain words — content problems are fixed
## at the source (in DepthDriver or the export step), never papered
## over here.
##
## STAND-IN NOTE: the export's exact schema and version numbering are
## still an open question, specified with the DepthDriver side at
## integration-build time (roadmap item 1.3). The shapes validated below
## are the ones the pinned DepthDriver revision writes today —
## `dd.export.index/1`, `dd.export/1`, `dd.data-export/1` — and the test
## fixture under `tests/fixtures/export/` is hand-made from them and
## marked as a stand-in. When the contract settles, the fixture and
## these schema constants are what change; the one-door, fail-loud
## shape of this reader does not.

const DEFAULT_EXPORT_DIR := "res://depthdriver/export"
const FIXTURE_EXPORT_DIR := "res://tests/fixtures/export"
const INDEX_SCHEMA := "dd.export.index/1"
const SUBJECT_SCHEMA := "dd.export/1"
const DATA_SCHEMA := "dd.data-export/1"

var _export_dir: String
var _subjects: Dictionary = {}
var _records: Dictionary = {}
var _problems: Array[String] = []


func _init(export_dir: String = DEFAULT_EXPORT_DIR) -> void:
	_export_dir = export_dir
	reload()


## (Re)loads and validates the whole export. A bad export degrades
## loudly here, at load, in `problems()` — never silently mid-game.
func reload() -> void:
	_subjects.clear()
	_records.clear()
	_problems.clear()
	var index := _load_document(_export_dir.path_join("index.json"), INDEX_SCHEMA, "export index")
	if index.is_empty():
		return
	var entries: Variant = index.get("subjects")
	if typeof(entries) != TYPE_ARRAY:
		_problems.append("export index %s: 'subjects' is not a list" % _export_dir.path_join("index.json"))
		return
	var data := _load_document(_export_dir.path_join("data.json"), DATA_SCHEMA, "export data document")
	if not data.is_empty():
		_load_records(data)
	for entry in entries:
		_load_subject(entry)
	# The index and the data document must name the same subjects: a
	# subject on only one side means the export was cut mid-write or
	# assembled from two different exports.
	for id in _records:
		if not _subjects.has(id):
			_problems.append("export data document names subject '%s' that the export index does not" % id)


func _load_records(data: Dictionary) -> void:
	var records: Variant = data.get("subjects")
	if typeof(records) != TYPE_ARRAY:
		_problems.append("export data document %s: 'subjects' is not a list" % _export_dir.path_join("data.json"))
		return
	for record in records:
		if typeof(record) != TYPE_DICTIONARY:
			_problems.append("export data document: a subject record is not an object")
			continue
		var id := str(record.get("id", ""))
		if id.is_empty():
			_problems.append("export data document: a subject record has no id")
			continue
		if _records.has(id):
			_problems.append("export data document: duplicate subject id '%s'" % id)
			continue
		_records[id] = record


func _load_subject(entry: Variant) -> void:
	if typeof(entry) != TYPE_DICTIONARY:
		_problems.append("export index: a subject entry is not an object")
		return
	var id := str(entry.get("id", ""))
	var type := str(entry.get("type", ""))
	if id.is_empty() or type.is_empty():
		_problems.append("export index: a subject entry is missing its id or type")
		return
	if _subjects.has(id):
		_problems.append("export index: duplicate subject id '%s'" % id)
		return
	var path := _export_dir.path_join(type).path_join(id + ".json")
	var doc := _load_document(path, SUBJECT_SCHEMA, "subject '%s'" % id)
	if doc.is_empty():
		return
	if str(doc.get("id", "")) != id or str(doc.get("type", "")) != type:
		_problems.append(
			"subject document %s: its id/type ('%s'/'%s') do not match the export index ('%s'/'%s')"
			% [path, str(doc.get("id", "")), str(doc.get("type", "")), id, type])
		return
	if not _records.has(id):
		_problems.append("export index names subject '%s' that the export data document does not" % id)
		return
	_subjects[id] = doc


## Reads one JSON document and checks its schema identification. Every
## failure is a plain-words problem and an empty return — the caller
## stops there rather than consuming a document it could not validate.
func _load_document(path: String, expected_schema: String, what: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_problems.append("%s missing: %s — no DepthDriver export has landed there" % [what, path])
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_problems.append("%s at %s is not readable JSON" % [what, path])
		return {}
	var doc: Dictionary = parsed
	var schema := str(doc.get("schema", ""))
	if schema != expected_schema:
		_problems.append(
			"%s at %s: schema is '%s', expected '%s' — the export and this reader disagree on the contract"
			% [what, path, schema if not schema.is_empty() else "(none)", expected_schema])
		return {}
	return doc


## The lookup surface. Systems ask; they never read the files directly.

## The subject's export document (sections, frames, stats, …), or an
## empty Dictionary when the export holds no such subject.
func get_subject(type: String, id: String) -> Dictionary:
	var doc: Dictionary = _subjects.get(id, {})
	if doc.is_empty() or str(doc.get("type", "")) != type:
		return {}
	return doc


## The subject's data-export record (facets and links — the record data
## the game needs at runtime), or an empty Dictionary.
func get_record(id: String) -> Dictionary:
	return _records.get(id, {})


func has_subject(type: String, id: String) -> bool:
	return not get_subject(type, id).is_empty()


## Subject ids in the export, sorted; pass a type to narrow to it.
func subject_ids(type: String = "") -> Array:
	var ids: Array = []
	for id in _subjects:
		if type.is_empty() or str(_subjects[id].get("type", "")) == type:
			ids.append(id)
	ids.sort()
	return ids


func problems() -> Array[String]:
	return _problems

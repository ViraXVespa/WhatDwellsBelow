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
## THE CONTRACT (roadmap item 1.3, settled): the export is three JSON
## documents, each carrying its own schema identification, versioned
## independently — `index.json` (`dd.export.index/1`), one subject
## document per exported subject at `<type>/<id>.json` (`dd.export/1`),
## and `data.json` (`dd.data-export/1`). The contract's joint source is
## DepthDriver's `docs/EXPORT.md` and its `schemas/` files; the game's
## statement of it is the export-contract section of the content-pipeline
## design. Compatible changes stay within a version (new optional keys,
## new lifted keys, new content types), so this reader ignores keys it
## does not know, everywhere. Breaking changes bump the document's own
## number, and a schema string that is not exactly a supported version
## refuses the whole export.
##
## The reader validates the whole export at load, before anything
## consumes it, and keeps two kinds of failure apart:
##
## - CORRUPTION — a document missing, unreadable, malformed, carrying
##   the wrong schema identification, or breaking a guaranteed shape
##   (a promised subject document absent, ids or types disagreeing,
##   a guaranteed key missing or of the wrong kind). `corruption_problems()`.
## - INCOMPLETENESS — the export index and the data document name
##   different subject sets: the tree was landed before the data
##   export was regenerated, or copied mid-work. That is a
##   completeness gate, not corruption: it is reported in plain words
##   as an incomplete export (`completeness_problems()`), and the fix
##   is at the source — land a complete export.
##
## Nothing is consumed from an export that is corrupt or incomplete:
## every lookup answers empty until `is_ready()`. A subject whose type
## this build does not consume is validated like everything else,
## skipped in consumption, and named in `skipped_subjects()` — never a
## reason to refuse the export, and never silently swallowed.
##
## The data document's catalog keys — `flags`, `conditions` and
## `relations` (DepthDriver PR #297, the interaction-history design)
## — are carried and shape-checked like everything else, and read
## through the accessors below: they are the definitions the story
## service's condition evaluator walks (the game owns the facts and
## the evaluation; DepthDriver authors the definitions). A fixture
## or an older export without the keys reads as empty catalogs.
##
## The fixtures under `tests/fixtures/export*` are hand-made to these
## documented shapes (they are test fixtures, never content) — except
## `tests/fixtures/export-pinned`, which is a real export produced by
## the pinned DepthDriver from a scratch store, carrying real
## `flags`, `conditions` and `relations` keys so the reader's
## handling of them is proven against the producer's own output. A
## real export of the game's own subjects replaces the hand-made
## fixtures when the first subjects land (roadmap item 1.5).

const DEFAULT_EXPORT_DIR := "res://depthdriver/export"
const FIXTURE_EXPORT_DIR := "res://tests/fixtures/export"
const FIXTURE_INCOMPLETE_DIR := "res://tests/fixtures/export-incomplete"
const FIXTURE_UNKNOWN_TYPE_DIR := "res://tests/fixtures/export-unknown-type"
const FIXTURE_PINNED_DIR := "res://tests/fixtures/export-pinned"
const FIXTURE_DIALOGUE_DIR := "res://tests/fixtures/export-dialogue"
const INDEX_SCHEMA := "dd.export.index/1"
const SUBJECT_SCHEMA := "dd.export/1"
const DATA_SCHEMA := "dd.data-export/1"

var _export_dir: String
var _subjects: Dictionary = {}
var _records: Dictionary = {}
var _flags: Array = []
var _conditions: Array = []
var _relations: Array = []
var _problems: Array[String] = []
var _incomplete: Array[String] = []
var _skipped: Array[String] = []


func _init(export_dir: String = DEFAULT_EXPORT_DIR) -> void:
	_export_dir = export_dir
	reload()


## (Re)loads and validates the whole export. A bad export degrades
## loudly here, at load, in the problem lists — never silently mid-game.
func reload() -> void:
	_subjects.clear()
	_records.clear()
	_flags.clear()
	_conditions.clear()
	_relations.clear()
	_problems.clear()
	_incomplete.clear()
	_skipped.clear()
	var index := _load_document(_export_dir.path_join("index.json"), INDEX_SCHEMA, "export index")
	if index.is_empty():
		return
	var entries := _index_entries(index)
	if entries.is_empty() and not _problems.is_empty():
		return
	var data := _load_document(_export_dir.path_join("data.json"), DATA_SCHEMA, "export data document")
	if data.is_empty():
		# Without the data document the export cannot be judged
		# complete or consumed at all; the missing document is the
		# problem to report, not one complaint per subject.
		return
	_load_records(data)
	_load_catalogs(data)
	for entry in entries:
		_load_subject(entry)
	_check_completeness(entries)
	_note_skipped()


## The index's subject rows, shape-checked. A row that breaks the
## guaranteed shape is corruption; the export stops there.
func _index_entries(index: Dictionary) -> Array:
	var entries: Variant = index.get("subjects")
	if typeof(entries) != TYPE_ARRAY:
		_problems.append("export index %s: 'subjects' is not a list" % _export_dir.path_join("index.json"))
		return []
	var rows: Array = []
	var seen: Dictionary = {}
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			_problems.append("export index: a subject entry is not an object")
			continue
		var id := str(entry.get("id", ""))
		var type := str(entry.get("type", ""))
		if id.is_empty() or type.is_empty() \
				or typeof(entry.get("name")) != TYPE_STRING \
				or typeof(entry.get("exported_at")) != TYPE_STRING:
			_problems.append("export index: a subject entry is missing its id, type, name, or export stamp")
			continue
		if seen.has(id):
			_problems.append("export index: duplicate subject id '%s'" % id)
			continue
		seen[id] = true
		rows.append(entry)
	return rows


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
		if id.is_empty() or typeof(record.get("type")) != TYPE_STRING \
				or typeof(record.get("name")) != TYPE_STRING \
				or typeof(record.get("facets")) != TYPE_DICTIONARY \
				or typeof(record.get("links")) != TYPE_ARRAY:
			_problems.append(
				"export data document: subject record '%s' is missing a guaranteed key or carries one of the wrong kind (id, type, name, facets, links)"
				% (id if not id.is_empty() else "(no id)"))
			continue
		var links_ok := true
		for link in record["links"]:
			if typeof(link) != TYPE_DICTIONARY \
					or typeof(link.get("rel")) != TYPE_STRING \
					or typeof(link.get("id")) != TYPE_STRING:
				links_ok = false
		if not links_ok:
			_problems.append(
				"export data document: subject record '%s' has a link that is not an object with a relation and a target id" % id)
			continue
		if _records.has(id):
			_problems.append("export data document: duplicate subject id '%s'" % id)
			continue
		_records[id] = record


## The data document's catalogs (DepthDriver PR #297): the flag
## catalog (`flags`: plain flags, and stage flags with their stages
## in order), the named conditions (`conditions`: one definition
## tree each), and the relation catalog (`relations`, including
## each relation's recordable `interactions`). Definitions only —
## DepthDriver holds no playthrough state; the story service keeps
## the facts and walks the trees. The keys are a compatible
## addition: an export without them reads as empty catalogs, and a
## key of the wrong kind, an entry without its id, or a duplicate
## id is corruption, in plain words, like every shape break here.
## What a condition tree MEANS is the evaluator's business; this
## reader checks only that each definition is an object with an id
## and exactly one tree shape at its top. The shape vocabulary is
## the condition vocabulary's one list (ConditionVocabulary —
## shared with the story service's evaluator, so the two cannot
## drift apart; it carries the `picked` leaf of DD PR #326 beside
## the original shapes).
func _load_catalogs(data: Dictionary) -> void:
	if data.has("flags"):
		var flags: Variant = data["flags"]
		if typeof(flags) != TYPE_ARRAY:
			_problems.append("export data document %s: 'flags' is not a list" % _export_dir.path_join("data.json"))
		else:
			var seen: Dictionary = {}
			for entry in flags:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					_problems.append("export data document: a flag entry is not an object with an id")
					continue
				var flag_id := str(entry["id"])
				if entry.has("stages"):
					var stages: Variant = entry["stages"]
					var stages_ok := typeof(stages) == TYPE_ARRAY
					if stages_ok:
						for stage in stages:
							if typeof(stage) != TYPE_STRING:
								stages_ok = false
					if not stages_ok:
						_problems.append(
							"export data document: flag '%s' carries 'stages' that is not a list of stage names" % flag_id)
						continue
				if seen.has(flag_id):
					_problems.append("export data document: duplicate flag id '%s'" % flag_id)
					continue
				seen[flag_id] = true
				_flags.append(entry)
	if data.has("conditions"):
		var conditions: Variant = data["conditions"]
		if typeof(conditions) != TYPE_ARRAY:
			_problems.append("export data document %s: 'conditions' is not a list" % _export_dir.path_join("data.json"))
		else:
			var seen: Dictionary = {}
			for entry in conditions:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					_problems.append("export data document: a condition entry is not an object with an id")
					continue
				var condition_id := str(entry["id"])
				var shapes := 0
				for shape in ConditionVocabulary.SHAPE_KEYS:
					if entry.has(shape):
						shapes += 1
				if shapes != 1:
					_problems.append(
						"export data document: condition '%s' does not carry exactly one condition tree" % condition_id)
					continue
				if seen.has(condition_id):
					_problems.append("export data document: duplicate condition id '%s'" % condition_id)
					continue
				seen[condition_id] = true
				_conditions.append(entry)
	if data.has("relations"):
		var relations: Variant = data["relations"]
		if typeof(relations) != TYPE_ARRAY:
			_problems.append("export data document %s: 'relations' is not a list" % _export_dir.path_join("data.json"))
		else:
			var seen: Dictionary = {}
			for entry in relations:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					_problems.append("export data document: a relation entry is not an object with an id")
					continue
				var relation_id := str(entry["id"])
				var shape_ok := true
				for key in ["from", "to", "interactions"]:
					if entry.has(key):
						if typeof(entry[key]) != TYPE_ARRAY:
							shape_ok = false
						else:
							for member in entry[key]:
								if typeof(member) != TYPE_STRING:
									shape_ok = false
				if not shape_ok:
					_problems.append(
						"export data document: relation '%s' carries a 'from', 'to' or 'interactions' that is not a list of names"
						% relation_id)
					continue
				if seen.has(relation_id):
					_problems.append("export data document: duplicate relation id '%s'" % relation_id)
					continue
				seen[relation_id] = true
				_relations.append(entry)


func _load_subject(entry: Dictionary) -> void:
	var id := str(entry.get("id", ""))
	var type := str(entry.get("type", ""))
	var path := _export_dir.path_join(type).path_join(id + ".json")
	var doc := _load_document(path, SUBJECT_SCHEMA, "subject '%s'" % id)
	if doc.is_empty():
		return
	if str(doc.get("id", "")) != id or str(doc.get("type", "")) != type:
		_problems.append(
			"subject document %s: its id/type ('%s'/'%s') do not match the export index ('%s'/'%s')"
			% [path, str(doc.get("id", "")), str(doc.get("type", "")), id, type])
		return
	if not _check_subject_shape(doc, path):
		return
	_subjects[id] = doc


## The subject document's guaranteed shape, per the settled contract:
## the identity keys, the canvas, the section names and the sections
## themselves (exactly the sections `areas` names — no more, no
## fewer), the lifted keys always present, and the export stamp.
## Keys this reader does not know are ignored, by the contract's
## compatible-change rule. Every break is corruption, in plain words.
func _check_subject_shape(doc: Dictionary, path: String) -> bool:
	var ok := true
	for key in ["id", "type", "name", "exported_at"]:
		if typeof(doc.get(key)) != TYPE_STRING:
			_problems.append("subject document %s: guaranteed key '%s' is missing or is not text" % [path, key])
			ok = false
	if not _is_integer(doc.get("canvas")):
		_problems.append("subject document %s: guaranteed key 'canvas' is missing or is not a whole number" % path)
		ok = false
	var areas: Variant = doc.get("areas")
	if typeof(areas) != TYPE_ARRAY:
		_problems.append("subject document %s: guaranteed key 'areas' is missing or is not a list" % path)
		ok = false
	var sections: Variant = doc.get("sections")
	if typeof(sections) != TYPE_DICTIONARY:
		_problems.append("subject document %s: guaranteed key 'sections' is missing or is not an object" % path)
		ok = false
	if typeof(areas) == TYPE_ARRAY and typeof(sections) == TYPE_DICTIONARY:
		var named: Array = []
		for area in areas:
			if typeof(area) != TYPE_STRING:
				_problems.append("subject document %s: 'areas' names a section that is not text" % path)
				ok = false
			else:
				named.append(str(area))
		var carried: Array = []
		for key in sections.keys():
			carried.append(str(key))
		named.sort()
		carried.sort()
		if named != carried:
			_problems.append(
				"subject document %s: its sections (%s) are not exactly the sections its 'areas' names (%s)"
				% [path, ", ".join(PackedStringArray(carried)), ", ".join(PackedStringArray(named))])
			ok = false
	if typeof(doc.get("frames")) != TYPE_DICTIONARY:
		_problems.append("subject document %s: lifted key 'frames' is missing or is not an object" % path)
		ok = false
	for key in ["sheets", "paperdoll", "rules", "dialog", "audio"]:
		if typeof(doc.get(key)) != TYPE_ARRAY:
			_problems.append("subject document %s: lifted key '%s' is missing or is not a list" % [path, key])
			ok = false
	if typeof(doc.get("stats")) != TYPE_DICTIONARY:
		_problems.append("subject document %s: lifted key 'stats' is missing or is not an object" % path)
		ok = false
	if doc.has("draw_scale") and not _is_number(doc.get("draw_scale")):
		_problems.append("subject document %s: 'draw_scale' is present but is not a number" % path)
		ok = false
	if doc.has("bypassed") and typeof(doc.get("bypassed")) != TYPE_ARRAY:
		_problems.append("subject document %s: 'bypassed' is present but is not a list" % path)
		ok = false
	return ok


## THE COMPLETENESS GATE. The index and the data document are written
## by two different steps, so a tree landed between them — or copied
## mid-work — names different subject sets on each side. That is an
## incomplete export, not a corrupt one: each disagreement is reported
## as incompleteness, in plain words, and (like corruption) it means
## nothing is consumed. Whether the data document is *current* is the
## producer's side of the gate (`dd check` before the tree lands);
## the set agreement is the half a reader can check, and checks.
func _check_completeness(entries: Array) -> void:
	var index_ids: Dictionary = {}
	for entry in entries:
		index_ids[str(entry.get("id", ""))] = true
	for entry in entries:
		var id := str(entry.get("id", ""))
		if not _records.has(id):
			_incomplete.append(
				"the export is incomplete: the index names subject '%s', but the data document does not — the data export was not regenerated after this subject was exported, or the tree was copied mid-work. Land a complete export: export the subjects, regenerate the data export, then land the whole tree together"
				% id)
	for id in _records:
		if not index_ids.has(id):
			_incomplete.append(
				"the export is incomplete: the data document names subject '%s', but the export index does not — it has no exported subject document. Land a complete export: export the subjects, regenerate the data export, then land the whole tree together"
				% id)


## Subjects of a type this build does not consume are validated like
## everything else, then skipped — and the skip is reported, never
## silent. The known types are the game's own list (the game-data
## service's mirror of the subject schema's kinds).
func _note_skipped() -> void:
	for id in _subjects:
		var type := str(_subjects[id].get("type", ""))
		if not GameDataService.SUBJECT_KINDS.has(type):
			_skipped.append(
				"subject '%s' has type '%s', which this build does not consume — validated, and skipped rather than consumed"
				% [id, type])


## Reads one JSON document and checks its schema identification. Every
## failure is a plain-words corruption problem and an empty return —
## the caller stops there rather than consuming a document it could
## not validate.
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


func _is_integer(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and float(value) == floorf(float(value))


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


## The state of the export. `problems()` is every problem of both
## classes, for the boot count; the two classes stay separable,
## because an incomplete export and a corrupt one are different
## conversations with the source.

## Corruption: missing, malformed, or shape-breaking documents.
func corruption_problems() -> Array[String]:
	return _problems


## Incompleteness: the index and the data document disagree on the
## subject set. A completeness gate, not corruption.
func completeness_problems() -> Array[String]:
	return _incomplete


## Every problem, corruption first, then incompleteness.
func problems() -> Array[String]:
	var all: Array[String] = []
	all.append_array(_problems)
	all.append_array(_incomplete)
	return all


## The plain-words report of validated-but-skipped subjects (types
## this build does not consume). Not problems: a skip is a visible
## fact about the build, not a failure of the export.
func skipped_subjects() -> Array[String]:
	return _skipped


func is_valid() -> bool:
	return _problems.is_empty()


func is_complete() -> bool:
	return _incomplete.is_empty()


## The consumption gate: the export is whole — valid and complete —
## and may be consumed. Anything less, and every lookup answers empty.
func is_ready() -> bool:
	return is_valid() and is_complete()


## The lookup surface. Systems ask; they never read the files directly.
## Every answer is empty until the export `is_ready()`, and subjects of
## types this build does not consume are skipped (see
## `skipped_subjects()`).

## The subject's export document (sections, frames, stats, …), or an
## empty Dictionary when the export holds no such consumable subject.
func get_subject(type: String, id: String) -> Dictionary:
	if not is_ready():
		return {}
	var doc: Dictionary = _subjects.get(id, {})
	if doc.is_empty() or str(doc.get("type", "")) != type:
		return {}
	if not GameDataService.SUBJECT_KINDS.has(type):
		return {}
	return doc


## The subject's data-export record (facets and links — the record data
## the game needs at runtime), or an empty Dictionary.
func get_record(id: String) -> Dictionary:
	if not is_ready():
		return {}
	var record: Dictionary = _records.get(id, {})
	if record.is_empty():
		return {}
	if not GameDataService.SUBJECT_KINDS.has(str(record.get("type", ""))):
		return {}
	return record


func has_subject(type: String, id: String) -> bool:
	return not get_subject(type, id).is_empty()


## The data document's catalogs (see _load_catalogs): the flag
## definitions, the condition definitions, and the relation
## definitions, in authored order. Definitions only — the facts
## they judge live in the story service's store. Empty until the
## export `is_ready()`, like every lookup here.
func flags() -> Array:
	if not is_ready():
		return []
	return _flags.duplicate(true)


func conditions() -> Array:
	if not is_ready():
		return []
	return _conditions.duplicate(true)


func relations() -> Array:
	if not is_ready():
		return []
	return _relations.duplicate(true)


## Subject ids this build consumes from the export, sorted; pass a
## type to narrow to it.
func subject_ids(type: String = "") -> Array:
	var ids: Array = []
	if not is_ready():
		return ids
	for id in _subjects:
		var subject_type := str(_subjects[id].get("type", ""))
		if not GameDataService.SUBJECT_KINDS.has(subject_type):
			continue
		if type.is_empty() or subject_type == type:
			ids.append(id)
	ids.sort()
	return ids

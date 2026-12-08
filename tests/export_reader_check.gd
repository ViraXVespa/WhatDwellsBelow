extends SceneTree

## Behavioural check for the single export reader
## (design/content/content-pipeline.md, CM-content) against the
## settled export contract (roadmap items 1.3 + 1.4).
##
## The Python suite (tests/test_export_reader.py) guards the
## fixtures' shapes structurally; this script proves the reader's
## behaviour over them:
##
## - the well-formed fixture loads ready and answers lookups;
## - the incomplete fixture (index and data document naming
##   different subject sets) is reported as INCOMPLETENESS — the
##   completeness gate — with zero corruption problems, and nothing
##   is consumed from it;
## - the unknown-type fixture stays ready: the unknown subject is
##   validated, skipped, and named in the skipped report, and the
##   known subject is consumable;
## - the pinned fixture — a real export produced by the pinned
##   DepthDriver from a scratch store — loads ready and is consumed,
##   its data document carrying the `flags`, `conditions` and
##   `relations` keys (DepthDriver PR #297) that the reader does not
##   consume and must tolerate;
## - corrupted copies (malformed JSON, a wrong schema string, a
##   missing guaranteed key, sections that are not exactly the
##   `areas` list, a missing subject document, a duplicate index
##   id) are reported as CORRUPTION, never as incompleteness, and
##   nothing is consumed from them either.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/export_reader_check.gd
##
## Prints "WDB EXPORT READER CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise. All
## mutated copies live under user://export_reader_check/ — the
## committed fixtures are never touched.

var _failures: Array[String] = []


func _init() -> void:
	_good_fixture()
	_incomplete_fixture()
	_unknown_type_fixture()
	_pinned_fixture()
	_missing_export()
	_corrupt_variants()
	if _failures.is_empty():
		print("WDB EXPORT READER CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _good_fixture() -> void:
	var reader := ExportReaderService.new(ExportReaderService.FIXTURE_EXPORT_DIR)
	_expect(reader.is_ready(), "good fixture: export is not ready: %s" % [reader.problems()])
	_expect(reader.problems().is_empty(), "good fixture: problems reported")
	_expect(reader.corruption_problems().is_empty(), "good fixture: corruption reported")
	_expect(reader.completeness_problems().is_empty(), "good fixture: incompleteness reported")
	_expect(reader.skipped_subjects().is_empty(), "good fixture: subjects skipped")
	_expect(reader.subject_ids() == ["camp-candle", "spike-check-pebble"],
		"good fixture: subject ids are %s" % [reader.subject_ids()])
	var pebble := reader.get_subject("item", "spike-check-pebble")
	_expect(not pebble.is_empty(), "good fixture: pebble subject not exposed")
	_expect(int((pebble.get("stats", {}) as Dictionary).get("weight", 0)) == 1,
		"good fixture: pebble's lifted stats did not ride along")
	_expect(reader.get_subject("decoration", "spike-check-pebble").is_empty(),
		"good fixture: a lookup under the wrong type answered")
	_expect(reader.has_subject("decoration", "camp-candle"),
		"good fixture: camp-candle not exposed")
	var record := reader.get_record("camp-candle")
	_expect(not record.is_empty(), "good fixture: camp-candle record not exposed")
	_expect(str(((record.get("facets", {}) as Dictionary).get("lore", {}) as Dictionary)
		.get("description", "")).begins_with("A candle"),
		"good fixture: camp-candle's facets did not ride along")


func _incomplete_fixture() -> void:
	var reader := ExportReaderService.new(ExportReaderService.FIXTURE_INCOMPLETE_DIR)
	_expect(not reader.is_ready(), "incomplete fixture: export reads as ready")
	_expect(reader.is_valid(), "incomplete fixture: reported as corrupt: %s"
		% [reader.corruption_problems()])
	_expect(reader.corruption_problems().is_empty(),
		"incomplete fixture: corruption problems reported: %s" % [reader.corruption_problems()])
	_expect(not reader.is_complete(), "incomplete fixture: reported as complete")
	var completeness := reader.completeness_problems()
	_expect(completeness.size() == 2,
		"incomplete fixture: expected 2 completeness problems, got %d: %s"
		% [completeness.size(), completeness])
	var joined := "\n".join(completeness)
	_expect(joined.contains("ghost-lantern"),
		"incomplete fixture: the index-only subject is not named: %s" % joined)
	_expect(joined.contains("spike-check-pebble"),
		"incomplete fixture: the data-only subject is not named: %s" % joined)
	_expect(joined.contains("incomplete"),
		"incomplete fixture: the report does not say the export is incomplete: %s" % joined)
	_expect(reader.problems().size() == 2,
		"incomplete fixture: problems() is not exactly the completeness set")
	_expect(reader.subject_ids().is_empty(),
		"incomplete fixture: subjects were consumed from a partial export")
	_expect(reader.get_subject("decoration", "camp-candle").is_empty(),
		"incomplete fixture: a subject document was consumed from a partial export")
	_expect(reader.get_record("camp-candle").is_empty(),
		"incomplete fixture: a data record was consumed from a partial export")


func _unknown_type_fixture() -> void:
	var reader := ExportReaderService.new(ExportReaderService.FIXTURE_UNKNOWN_TYPE_DIR)
	_expect(reader.is_ready(), "unknown-type fixture: export is not ready: %s" % [reader.problems()])
	_expect(reader.problems().is_empty(),
		"unknown-type fixture: an unknown type was reported as a problem: %s" % [reader.problems()])
	var skipped := reader.skipped_subjects()
	_expect(skipped.size() == 1,
		"unknown-type fixture: expected 1 skipped subject, got %d: %s" % [skipped.size(), skipped])
	if skipped.size() == 1:
		_expect(skipped[0].contains("first-panel") and skipped[0].contains("cutscene"),
			"unknown-type fixture: the skip report does not name the subject and its type: %s" % skipped[0])
	_expect(reader.subject_ids() == ["camp-candle"],
		"unknown-type fixture: consumed ids are %s" % [reader.subject_ids()])
	_expect(reader.get_subject("cutscene", "first-panel").is_empty(),
		"unknown-type fixture: the unknown subject was consumed")
	_expect(reader.get_record("first-panel").is_empty(),
		"unknown-type fixture: the unknown subject's record was consumed")
	_expect(not reader.get_record("camp-candle").is_empty(),
		"unknown-type fixture: the known subject's record was not consumed")


func _pinned_fixture() -> void:
	# The tolerance is only proven if the new keys were really in
	# front of the reader: read the raw data document first and
	# confirm the produced tree carries them, non-empty.
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(
		ExportReaderService.FIXTURE_PINNED_DIR.path_join("data.json")))
	_expect(raw is Dictionary, "pinned fixture: data document does not parse")
	if raw is Dictionary:
		for key in ["flags", "conditions", "relations"]:
			var value: Variant = (raw as Dictionary).get(key)
			_expect(value is Array and not (value as Array).is_empty(),
				"pinned fixture: data document's '%s' is missing or empty" % key)
	var reader := ExportReaderService.new(ExportReaderService.FIXTURE_PINNED_DIR)
	_expect(reader.is_ready(), "pinned fixture: export is not ready: %s" % [reader.problems()])
	_expect(reader.problems().is_empty(), "pinned fixture: problems reported")
	_expect(reader.skipped_subjects().is_empty(), "pinned fixture: subjects skipped")
	_expect(reader.subject_ids() == ["pin-check-keeper", "pin-check-lantern", "pin-check-token"],
		"pinned fixture: subject ids are %s" % [reader.subject_ids()])
	_expect(reader.has_subject("decoration", "pin-check-lantern"),
		"pinned fixture: lantern not exposed")
	_expect(reader.has_subject("item", "pin-check-token"),
		"pinned fixture: token not exposed")
	_expect(reader.has_subject("npc", "pin-check-keeper"),
		"pinned fixture: keeper not exposed")
	var record := reader.get_record("pin-check-lantern")
	_expect(not record.is_empty(), "pinned fixture: lantern record not exposed")
	var links: Variant = record.get("links", [])
	_expect(links is Array and (links as Array).size() == 1,
		"pinned fixture: lantern record does not carry its one link")
	if links is Array and (links as Array).size() == 1:
		var link: Dictionary = (links as Array)[0]
		_expect(str(link.get("rel", "")) == "wards"
			and str(link.get("id", "")) == "pin-check-token",
			"pinned fixture: the link is not the wards link to the token: %s" % [link])


func _missing_export() -> void:
	var reader := ExportReaderService.new("user://export_reader_check/no-such-export")
	_expect(not reader.is_ready(), "missing export: reads as ready")
	_expect(not reader.corruption_problems().is_empty(),
		"missing export: no corruption problem reported")
	_expect(reader.completeness_problems().is_empty(),
		"missing export: reported as incomplete rather than missing")


func _corrupt_variants() -> void:
	for case_name in ["malformed", "bad_schema", "missing_key",
			"areas_mismatch", "missing_doc", "duplicate_id"]:
		var dir: String = "user://export_reader_check/" + case_name
		_wipe_dir(dir)
		_copy_dir(ExportReaderService.FIXTURE_EXPORT_DIR, dir)
		match case_name:
			"malformed":
				_write_file(dir.path_join("item/spike-check-pebble.json"), "{ this is not json")
			"bad_schema":
				_rewrite_file(dir.path_join("index.json"),
					"dd.export.index/1", "dd.export.index/999")
			"missing_key":
				_mutate_json(dir.path_join("decoration/camp-candle.json"),
					func(doc: Dictionary) -> void: doc.erase("stats"))
			"areas_mismatch":
				_mutate_json(dir.path_join("item/spike-check-pebble.json"),
					func(doc: Dictionary) -> void:
						(doc["sections"] as Dictionary)["extra"] = {"data": {}})
			"missing_doc":
				DirAccess.remove_absolute(dir.path_join("decoration/camp-candle.json"))
			"duplicate_id":
				_mutate_json(dir.path_join("index.json"),
					func(doc: Dictionary) -> void:
						(doc["subjects"] as Array).append((doc["subjects"] as Array)[0]))
		var reader := ExportReaderService.new(dir)
		_expect(not reader.is_ready(), "corrupt %s: reads as ready" % case_name)
		_expect(not reader.corruption_problems().is_empty(),
			"corrupt %s: no corruption problem reported" % case_name)
		_expect(reader.completeness_problems().is_empty(),
			"corrupt %s: reported as incomplete rather than corrupt: %s"
			% [case_name, reader.completeness_problems()])
		_expect(reader.subject_ids().is_empty()
			and reader.get_record("camp-candle").is_empty(),
			"corrupt %s: content was consumed" % case_name)


func _wipe_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe_dir(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	if dir == null:
		return
	for name in dir.get_directories():
		_copy_dir(from.path_join(name), to.path_join(name))
	for name in dir.get_files():
		if name.ends_with(".json"):
			_write_file(to.path_join(name), FileAccess.get_file_as_string(from.path_join(name)))


func _write_file(path: String, text: String) -> void:
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(text)


func _rewrite_file(path: String, needle: String, replacement: String) -> void:
	_write_file(path, FileAccess.get_file_as_string(path).replace(needle, replacement))


func _mutate_json(path: String, mutate: Callable) -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	mutate.call(doc)
	_write_file(path, JSON.stringify(doc))

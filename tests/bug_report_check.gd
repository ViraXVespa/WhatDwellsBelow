extends SceneTree

## Behavioural check for Report Bug (design/ui/menus-and-hud.md,
## the Report Bug section; CM-ui-report-bug).
##
## The Python suite (tests/test_bug_report.py) guards the code
## shape structurally; this script proves the behaviour against
## the real services over smoke roots: the install id's
## stability, the payload's shape and opt-in semantics, the
## state report's key discipline (only the relay's keys, and
## nothing in it leaks a machine path or the player's
## identity), the category discipline, the crash marker's
## lifecycle (a clean exit removes it; a surviving marker
## offers the scrubbed log tail, never attached unasked), the
## plain-words send outcomes (including a real send attempted
## against a dead address failing as "offline", never a
## crash), the Settings page's Report Bug form wired over
## the service, and the localization route (issue #126): the
## translation quick pick filing under the relay's
## localization door, and the machine-draft note at the
## language picker.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/bug_report_check.gd
##
## Prints "WDB BUG REPORT CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise. All
## state lives under user://bug_report_check/ — player saves
## and the player's own install id are never touched.

const PAGE_SCENE := "res://game/menus/pages/page_settings.tscn"
const ROOT := "user://bug_report_check"

var _failures: Array[String] = []
var _loc: LocService
var _save: SaveService
var _settings: SettingsService
var _bug: BugReportService


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	_loc = LocService.new()
	_save = SaveService.new(ROOT.path_join("saves"))
	_save.bind_loc(_loc)
	_save.register_core_stores()
	_settings = SettingsService.new()
	_settings.bind(_save, _loc)
	_settings.load_profile()
	_bug = BugReportService.new(ROOT)
	_bug.bind(_loc, _settings)
	root.add_child(_bug)
	_install_id()
	_payload_shape()
	_state_discipline()
	_categories()
	_crash_lifecycle()
	await _send_outcomes()
	await _page_form()
	await _draft_note()
	if _failures.is_empty():
		print("WDB BUG REPORT CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


# --- Install id ---------------------------------------------------------

func _install_id() -> void:
	var first := _bug.install_id()
	_expect(BugReportService.valid_id(first), "install id has the valid shape")
	_expect(_bug.install_id() == first, "install id is stable within a session")
	var fresh := BugReportService.new(ROOT)
	_expect(fresh.install_id() == first,
			"install id survives a fresh service (read back from disk)")
	fresh.free()
	# A corrupt id file is replaced, never trusted.
	var path := ROOT.path_join("install_id.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not a valid id!!")
	f.close()
	var other := BugReportService.new(ROOT)
	var replaced := other.install_id()
	_expect(replaced != "not a valid id!!" and BugReportService.valid_id(replaced),
			"a corrupt install id is replaced with a valid one")
	other.free()


# --- Payload --------------------------------------------------------------

func _payload_shape() -> void:
	var form := {"summary": "  Smoke summary  ", "door": "ui",
		"job": "hud", "kind": 1, "details": "smoke details",
		"email": "smoke.player@example.com", "opt_in": true,
		"crash": false}
	var body := _bug.payload(form, "", true)
	_expect(str(body.get("title", "")) == "Smoke summary",
			"the summary is the title, trimmed")
	_expect(str(body.get("category", "")) == "ui.hud",
			"door and job compose the category")
	_expect(bool(body.get("dry_run", false)), "dry_run rides when asked")
	_expect(str(body.get("email", "")) == "smoke.player@example.com"
			and bool(body.get("opt_in", false)),
			"email and opt-in ride together when an email is given")
	var kind_text := _loc.text("bug_report.kind_stuck")
	_expect(str(body.get("description", "")).begins_with(kind_text),
			"the description opens with the picked kind")
	_expect(str(body.get("description", "")).ends_with("smoke details"),
			"the details close the description")
	# No email: no email block at all — the opt-in never rides
	# alone, however the form was left.
	var bare := _bug.payload({"kind": 0, "opt_in": true}, "", false)
	_expect(not bare.has("email") and not bare.has("opt_in"),
			"no email given, no email block (opt-in included)")
	_expect(not bare.has("dry_run"), "dry_run absent unless asked")
	_expect(str(bare.get("title", "")) == _loc.text("bug_report.kind_looks_wrong"),
			"an empty summary falls back to the kind as the title")
	_expect(str(bare.get("description", ""))
			.ends_with(_loc.text("bug_report.no_details")),
			"empty details fall back to the no-details line")
	# An unaccepted category degrades to triage, never a bad send.
	var junk := _bug.payload({"door": "nope", "job": "nada"}, "", false)
	_expect(str(junk.get("category", "")) == "",
			"an unknown door degrades the category to triage")
	# A screenshot rides when captured; the crash block needs
	# both the opt-in and a crashed log (none here).
	var shot := _bug.payload({"kind": 0, "crash": true}, "AAAA", false)
	_expect(str(shot.get("screenshot", "")) == "AAAA",
			"a captured screenshot rides")
	_expect(not shot.has("crash") and not shot.has("log"),
			"no crashed log on file, no crash block even when asked")


# --- State report -----------------------------------------------------------

func _state_discipline() -> void:
	var state := _bug.build_state()
	_expect(state.size() == BugReportService.STATE_KEYS.size(),
			"the state report carries the relay's whole key set")
	for key in state:
		_expect(BugReportService.STATE_KEYS.has(key),
				"state key is one of the relay's: " + str(key))
	# Nothing in the report may leak where the game lives or
	# who the player is: no user folder, no home path.
	var blob := JSON.stringify(state)
	_expect(not blob.contains(OS.get_user_data_dir()),
			"the state report carries no user-data path")
	var home := OS.get_environment("HOME")
	if home.length() > 3:
		_expect(not blob.contains(home),
				"the state report carries no home path")
	_expect(str(state.get("platform", "")) in
			["windows", "linux", "macos", "web", "android", "ios"],
			"the platform is one of the relay's values")
	_expect(str(state.get("build", "")) in ["release", "debug", "dev"],
			"the build kind is one of the relay's values")


# --- Categories -------------------------------------------------------------

func _categories() -> void:
	_expect(BugReportService.valid_category(""), "triage is a valid category")
	_expect(BugReportService.valid_category("combat"),
			"a bare door is a valid category")
	_expect(BugReportService.valid_category("hub.guild"),
			"a door.job is a valid category")
	_expect(not BugReportService.valid_category("hub.nope"),
			"an unknown job is refused")
	_expect(not BugReportService.valid_category("nope"),
			"an unknown door is refused")
	_expect(not BugReportService.valid_category("ui.pause.extra"),
			"a three-part category is refused")
	_expect(BugReportService.category("", "hud") == "",
			"a job without a door is no category")
	_expect(BugReportService.category("ui", "") == "ui",
			"a door alone is its category")
	# Every door and job the picker can offer has a name in the
	# string tables — a missing name renders as its key, which
	# the loc layer records as a problem.
	var before := _loc.problems().size()
	for door in BugReportService.door_ids():
		_loc.text("bug_report.door." + door)
		for job in BugReportService.job_ids(door):
			_loc.text("bug_report.job." + door + "." + job)
	_expect(_loc.problems().size() == before,
			"every door and job in the accepted set has a string")
	# The localization route (issue #126, ruling R2): the
	# translation quick pick routes to the localization door;
	# every other pick routes nowhere in particular. The
	# routed payload carries the category the live relay's
	# dry-run accepted on 2026-12-08.
	var translation := BugReportService.KINDS.find(
			"bug_report.kind_translation")
	_expect(translation >= 0, "the quick picks carry the translation pick")
	_expect(BugReportService.LOCALIZATION_DOOR == "localization"
			and BugReportService.valid_category(
					BugReportService.LOCALIZATION_DOOR),
			"the localization door is an accepted category")
	_expect(BugReportService.kind_door(translation)
			== BugReportService.LOCALIZATION_DOOR,
			"the translation pick routes to the localization door")
	for i in BugReportService.KINDS.size():
		if i != translation:
			_expect(BugReportService.kind_door(i) == "",
					"only the translation pick routes: " + str(i))
	var routed := _bug.payload({"kind": translation,
			"door": BugReportService.kind_door(translation),
			"details": "the word on the sign is wrong"}, "", true)
	_expect(str(routed.get("category", "")) == "localization",
			"a translation report's payload files under localization")
	_expect(str(routed.get("description", "")).begins_with(
			_loc.text("bug_report.kind_translation")),
			"the translation report opens with its kind")
	_expect(bool(routed.get("dry_run", false)),
			"the routed payload can ride a dry run")


# --- Crash marker -----------------------------------------------------------

func _crash_lifecycle() -> void:
	var mark := ROOT.path_join("session_open.txt")
	_expect(not FileAccess.file_exists(mark), "no marker before the session")
	_bug.begin_session(null)
	_expect(FileAccess.file_exists(mark), "the session writes its marker")
	_bug.end_session()
	_expect(not FileAccess.file_exists(mark), "a clean exit removes the marker")
	# A surviving marker + a rotated log with machine paths in
	# it: the next session offers the tail, scrubbed.
	var f := FileAccess.open(mark, FileAccess.WRITE)
	f.store_string("earlier")
	f.close()
	DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path("user://logs"))
	# The planted name wears the engine's real rotated shape:
	# Godot 4.7 renames the previous session's godot.log to
	# godot<timestamp>.log at startup, and last_log() only
	# considers *.log names. (The old godot.log.1 plant was
	# filtered out, so on a fresh machine — CI — the offer came
	# up empty; on dev machines the check passed by reading
	# whatever real rotated log happened to be lying around.)
	var log_path := "user://logs/godot2026-01-01T00.00.00.log"
	var lf := FileAccess.open(log_path, FileAccess.WRITE)
	lf.store_string("boot at " + OS.get_user_data_dir() + "/saves and home "
			+ OS.get_environment("HOME") + " done")
	lf.close()
	var next := BugReportService.new(ROOT)
	root.add_child(next)
	next.begin_session(null)
	_expect(next.has_crash_log(), "a surviving marker offers the crashed log")
	var offered := next.crashed_log()
	_expect(not offered.contains(OS.get_user_data_dir()),
			"the offered log is scrubbed of the user-data path")
	if OS.get_environment("HOME").length() > 3:
		_expect(not offered.contains(OS.get_environment("HOME")),
				"the offered log is scrubbed of the home path")
	# The log rides only when the player opts in.
	var with := next.payload({"kind": 3, "crash": true}, "", false)
	_expect(bool(with.get("crash", false)) and str(with.get("log", "")) == offered,
			"the crash block rides when the player opts in")
	var without := next.payload({"kind": 3, "crash": false}, "", false)
	_expect(not without.has("crash") and not without.has("log"),
			"the crash block stays home when the player does not")
	next.end_session()
	next.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(log_path))
	_expect(not BugReportService.scrub("x").contains("user://logs"),
			"scrub leaves plain text alone")


# --- Send outcomes ------------------------------------------------------------

func _send_outcomes() -> void:
	_expect(_bug.status_text(201, {"reporter": "R-1234"})
			== _loc.text("bug_report.sent") % "R-1234",
			"a created report names its reporter code")
	_expect(_bug.status_text(200, {}) == _loc.text("bug_report.sent_dry"),
			"a dry run reads as a test acceptance")
	_expect(_bug.status_text(409, {}) == _loc.text("bug_report.dupe"),
			"a duplicate reads plainly")
	_expect(_bug.status_text(429, {}) == _loc.text("bug_report.rate"),
			"a rate limit reads plainly")
	_expect(_bug.status_text(422, {"error": "bad_email"})
			== _loc.text("bug_report.bad_email"),
			"a refused email reads plainly")
	_expect(_bug.status_text(500, {}) == _loc.text("bug_report.failed") % 500,
			"any other failure names its code")
	# A real send against a dead address: the outcome is the
	# offline wording (code 0), delivered — never a hang, never
	# a crash. Port 9 (discard) on loopback refuses at once.
	_bug.relay_url = "http://127.0.0.1:9/report"
	var outcome := {"done": false, "code": -1}
	_bug.post(_bug.payload({"kind": 0}, "", false),
			func(code: int, _data: Dictionary) -> void:
		outcome["done"] = true
		outcome["code"] = code)
	var guard := 0
	while not bool(outcome["done"]) and guard < 600:
		await process_frame
		guard += 1
	_expect(bool(outcome["done"]), "a dead-address send still completes")
	_expect(int(outcome["code"]) == 0, "a dead address answers code 0")
	_expect(_bug.status_text(0, {}) == _loc.text("bug_report.offline"),
			"code 0 reads as the offline wording")
	_bug.relay_url = BugReportService.RELAY_URL


# --- The page form --------------------------------------------------------------

func _page_form() -> void:
	var page := (load(PAGE_SCENE) as PackedScene).instantiate()
	page.setup(_loc, _settings, null, _bug)
	root.add_child(page)
	await process_frame
	page._layer = "report_bug"
	page.refresh()
	await process_frame
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var names: Array[String] = []
	var send_row: ListRow = null
	var door_row: ListRow = null
	for child in rows.get_children():
		if child is ListRow:
			names.append((child as ListRow).row_name())
			if (child as ListRow).row_name() == _loc.text("bug_report.send"):
				send_row = child as ListRow
			if (child as ListRow).row_name() == _loc.text("bug_report.door"):
				door_row = child as ListRow
	_expect(send_row != null, "the form carries a Send row")
	_expect(door_row != null, "the form carries the Door picker")
	_expect(names.has(_loc.text("bug_report.job")),
			"the form carries the Job picker")
	# Cycling the door lands a real category on the service's
	# terms and resets the job.
	door_row.adjust.emit(1)
	await process_frame
	_expect(str(page._form_door) != ""
			and BugReportService.valid_category(str(page._form_door)),
			"the Door picker cycles onto an accepted door")
	_expect(str(page._form_job) == "", "picking a door resets the job")
	# Cycling the quick pick onto the translation pick routes
	# the form to the localization door, visibly: the Door
	# row's state is the routed door, job cleared.
	var guard := 0
	while BugReportService.kind_door(int(page._form_kind)) == "" \
			and guard <= BugReportService.KINDS.size():
		var kind_row: ListRow = null
		for child in rows.get_children():
			if child is ListRow and (child as ListRow).row_name() \
					== _loc.text("bug_report.kind") % _loc.text(
							BugReportService.KINDS[int(page._form_kind)]):
				kind_row = child as ListRow
		_expect(kind_row != null, "the form carries the quick-pick row")
		if kind_row == null:
			break
		kind_row.pressed.emit()
		await process_frame
		guard += 1
	_expect(BugReportService.kind_door(int(page._form_kind))
			== BugReportService.LOCALIZATION_DOOR,
			"cycling the quick pick reaches the translation pick")
	_expect(str(page._form_door) == "localization"
			and str(page._form_job) == "",
			"the translation pick routes the form to the localization door")
	page.queue_free()


# --- The draft-translation note ------------------------------------------------

## Honest copy at the language picker (ruling R2): the note
## appears under a shipped non-English language and only
## there — English is the source table, not a draft.
func _draft_note() -> void:
	var page := (load(PAGE_SCENE) as PackedScene).instantiate()
	page.setup(_loc, _settings, null, _bug)
	root.add_child(page)
	await process_frame
	page._layer = "gameplay"
	page.refresh()
	await process_frame
	_expect(not _has_draft_note(page),
			"the source language carries no draft note")
	_loc.load_locale("es")
	page.refresh()
	await process_frame
	_expect(_has_draft_note(page),
			"a shipped non-English language is labelled a machine draft")
	_loc.load_locale("en")
	page.queue_free()


func _has_draft_note(page: Control) -> bool:
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	for child in rows.get_children():
		if child is Label and (child as Label).text \
				== _loc.text("settings.translation_draft"):
			return true
	return false


# --- Helpers ----------------------------------------------------------------------

func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)
	for sub in dir.get_directories():
		_wipe(path.path_join(sub))
		dir.remove(sub)

extends PanelFrame

## The pause/title Settings page (design/ui/menus-and-hud.md:
## Settings lives on the title screen as well as in pause; the
## page inventory carries from the demo — Gameplay, Audio,
## Graphics, UI, Controls, Report Bug — minus the web rows, with
## live-apply rules and danger weight for destructive leaves.
## Character identity does NOT live here — the demo's Settings
## body switch is ditched by name.)
##
## Layers: the category list is the page's root layer; each
## category is a layer under it (the back-layer rule — each
## screen owns its layer state). What is wired is what is
## LANDED: the settings the SettingsService owns (language,
## display mode, sprite filter, camera zoom, HUD scale) apply
## live and persist through the service. Two categories are
## honest notes, not invented controls:
## - Audio: the audio service owns buses and the cue door; no
##   volume state exists anywhere yet, so there is nothing true
##   to wire a slider to.
## - Report Bug: the real form, over the report service
##   (menus-and-hud.md, the Report Bug section): summary, the
##   relay's category set as Door/Job pickers, the "what
##   happened" quick pick, details, email with its opt-in,
##   the screenshot and crashed-log attaches, and Send — the
##   service owns everything past the form (payload, state
##   report, the send that outlives the menu).
## Controls lists the landed bind table read-only (labels and
## current binds through the input service's doors); the rebind
## interaction is the capture machine's own future page work.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

const CATEGORIES: Array[String] = [
	"gameplay", "audio", "graphics", "ui", "controls", "report_bug",
]
const DISPLAY_MODES: Array[String] = ["windowed", "fullscreen"]
const SPRITE_FILTERS: Array[String] = ["nearest", "linear"]

var _loc: LocService
var _settings: SettingsService
var _input: InputService
var _bug: BugReportService
var _rows: VBoxContainer
var _layer := ""

## The Report Bug form's state lives on the page (the demo
## kept its form the same way): a rebuild — a picker cycle, a
## send completing — never loses what the player typed.
var _form_summary := ""
var _form_door := ""
var _form_job := ""
var _form_kind := 0
var _form_details := ""
var _form_email := ""
var _form_opt_in := false
var _form_shot := true
var _form_crash := true
var _report_status := ""
var _report_busy := false


func setup(loc: LocService, settings: SettingsService, input: InputService,
		bug_report: BugReportService) -> void:
	_loc = loc
	_settings = settings
	_input = input
	_bug = bug_report


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	refresh()


func refresh() -> void:
	if _loc == null or _settings == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.settings")
	for child in _rows.get_children():
		child.queue_free()
	if _layer == "":
		for category in CATEGORIES:
			var row := _row()
			row.setup(_loc.text("settings.category." + category))
			row.pressed.connect(func() -> void:
				_layer = category
				refresh())
			_rows.add_child(row)
		return
	_rows.add_child(_header(_loc.text("settings.category." + _layer)))
	match _layer:
		"gameplay":
			_gameplay_rows()
		"audio":
			_rows.add_child(_note(_loc.text("settings.audio.note")))
		"graphics":
			_graphics_rows()
		"ui":
			_ui_rows()
		"controls":
			_controls_rows()
		"report_bug":
			_report_rows()


func layer_open() -> bool:
	return _layer != ""


## The shell's back route: leave the category layer if one is up.
func back_layer() -> bool:
	if not layer_open():
		return false
	_layer = ""
	refresh()
	return true


# --- Category rows ----------------------------------------------------

func _gameplay_rows() -> void:
	var locales := _loc.registered_locales()
	var row := _value_row(_loc.text("settings.language"), _loc.locale())
	row.adjust.connect(func(direction: int) -> void:
		var index := locales.find(_loc.locale())
		index = wrapi(index + direction, 0, locales.size())
		_settings.set_setting("language", locales[index])
		_loc.load_locale(locales[index])
		refresh())
	_rows.add_child(row)
	# Honest copy (ruling R2): a shipped non-English language
	# is a machine draft, and the picker says so in plain
	# words, with the reporting route named. English is the
	# source table, not a draft, and carries no note.
	if _loc.locale() != _loc.source_locale():
		_rows.add_child(_note(_loc.text("settings.translation_draft")))


func _graphics_rows() -> void:
	var mode_row := _value_row(_loc.text("settings.display_mode"),
			_loc.text("settings.display." + _settings.display_mode()))
	mode_row.adjust.connect(func(direction: int) -> void:
		var index := DISPLAY_MODES.find(_settings.display_mode())
		index = wrapi(index + direction, 0, DISPLAY_MODES.size())
		_settings.set_setting("display_mode", DISPLAY_MODES[index])
		_apply_display_mode(DISPLAY_MODES[index])
		refresh())
	_rows.add_child(mode_row)
	var filter_row := _value_row(_loc.text("settings.sprite_filter"),
			_loc.text("settings.filter." + _settings.sprite_filter()))
	filter_row.adjust.connect(func(direction: int) -> void:
		var index := SPRITE_FILTERS.find(_settings.sprite_filter())
		index = wrapi(index + direction, 0, SPRITE_FILTERS.size())
		_settings.set_setting("sprite_filter", SPRITE_FILTERS[index])
		refresh())
	_rows.add_child(filter_row)


func _ui_rows() -> void:
	var zoom_row := _value_row(_loc.text("settings.camera_zoom"),
			_num(_settings.camera_zoom()))
	zoom_row.adjust.connect(func(direction: int) -> void:
		_settings.set_setting("camera_zoom",
				snappedf(clampf(_settings.camera_zoom() + 0.25 * direction, 0.5, 2.5), 0.25))
		refresh())
	_rows.add_child(zoom_row)
	var hud_row := _value_row(_loc.text("settings.hud_scale"),
			_num(_settings.hud_scale()))
	hud_row.adjust.connect(func(direction: int) -> void:
		_settings.set_setting("hud_scale",
				snappedf(clampf(_settings.hud_scale() + 0.05 * direction, 0.5, 2.0), 0.05))
		refresh())
	_rows.add_child(hud_row)


func _controls_rows() -> void:
	for entry in BindTable.rebindable():
		var action := str(entry["id"])
		var row := _row()
		row.setup(_input.label(action), _input.prompts().chip(action))
		row.set_display_only()
		_rows.add_child(row)


## Display applies without restart (the demo's live-apply rule,
## carried); headless runs record the value and move on, exactly
## as the settings service's boot application does.
func _apply_display_mode(mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# --- Report Bug ---------------------------------------------------------

## The form (menus-and-hud.md, the Report Bug section): an
## optional one-line summary (the report's title), Door and
## Job pickers over the relay's accepted category set, the
## "what happened" quick pick (so a report can go without
## typing), optional details and email, the opt-in, the
## attaches, and Send. The translation quick pick routes the
## report to the relay's localization door (the service's
## kind_door): picking it sets the Door row to Localization,
## visibly — where the report will file is on the form, not
## hidden behind the pick. Everything past the form —
## payload, state report, the send itself — is the report
## service's.
func _report_rows() -> void:
	if _bug == null:
		_rows.add_child(_note(_loc.text("bug_report.unavailable")))
		return
	var summary := LineEdit.new()
	summary.placeholder_text = _loc.text("bug_report.summary_hint")
	summary.text = _form_summary
	summary.max_length = 80
	summary.text_changed.connect(
			func(t: String) -> void: _form_summary = t)
	_rows.add_child(summary)
	_rows.add_child(_door_row())
	_rows.add_child(_job_row())
	var kind_row := _row()
	kind_row.setup(_loc.text("bug_report.kind")
			% _loc.text(BugReportService.KINDS[_form_kind]))
	kind_row.pressed.connect(func() -> void:
		_form_kind = wrapi(_form_kind + 1, 0,
				BugReportService.KINDS.size())
		var routed := BugReportService.kind_door(_form_kind)
		if routed != "":
			_form_door = routed
			_form_job = ""
		refresh())
	_rows.add_child(kind_row)
	var details := TextEdit.new()
	details.placeholder_text = _loc.text("bug_report.details_hint")
	details.text = _form_details
	details.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	details.custom_minimum_size = Vector2(0, 110)
	details.set("tab_input_mode", false)
	details.text_changed.connect(
			func() -> void: _form_details = details.text)
	_rows.add_child(details)
	var email := LineEdit.new()
	email.placeholder_text = _loc.text("bug_report.email_hint")
	email.text = _form_email
	email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	email.text_changed.connect(
			func(t: String) -> void: _form_email = t)
	_rows.add_child(email)
	var opt_row := _value_row(_loc.text("bug_report.opt_in"),
			_on_off(_form_opt_in and _form_email != ""))
	opt_row.adjust.connect(func(_direction: int) -> void:
		if _form_email == "":
			return
		_form_opt_in = not _form_opt_in
		refresh())
	_rows.add_child(opt_row)
	var shot_row := _value_row(_loc.text("bug_report.shot"),
			_on_off(_form_shot))
	shot_row.adjust.connect(func(_direction: int) -> void:
		_form_shot = not _form_shot
		refresh())
	_rows.add_child(shot_row)
	if _bug.has_crash_log():
		var crash_row := _value_row(_loc.text("bug_report.crash"),
				_on_off(_form_crash))
		crash_row.adjust.connect(func(_direction: int) -> void:
			_form_crash = not _form_crash
			refresh())
		_rows.add_child(crash_row)
	var send_row := _row()
	send_row.setup(_loc.text("bug_report.send"))
	send_row.pressed.connect(func() -> void: _send_report())
	_rows.add_child(send_row)
	_rows.add_child(_note(_loc.text("bug_report.privacy")))
	if _report_status != "":
		_rows.add_child(_note(_report_status))


## Door: "" (triage) or one of the relay's doors, cycled.
## Picking a door resets the job — a job belongs to its door.
func _door_row() -> ListRow:
	var doors: Array[String] = [""]
	doors.append_array(BugReportService.door_ids())
	var row := _value_row(_loc.text("bug_report.door"),
			_loc.text("bug_report.door_none") if _form_door == ""
			else _loc.text("bug_report.door." + _form_door))
	row.adjust.connect(func(direction: int) -> void:
		var index := wrapi(doors.find(_form_door) + direction,
				0, doors.size())
		_form_door = doors[index]
		_form_job = ""
		refresh())
	return row


## Job: the picked door's jobs. With no door there is no job
## to pick — the row says so and takes no input.
func _job_row() -> ListRow:
	if _form_door == "":
		var idle := _row()
		idle.setup(_loc.text("bug_report.job"),
				_loc.text("bug_report.job_pick_door"))
		idle.set_display_only()
		return idle
	var jobs: Array[String] = [""]
	jobs.append_array(BugReportService.job_ids(_form_door))
	var row := _value_row(_loc.text("bug_report.job"),
			_loc.text("bug_report.job_none") if _form_job == ""
			else _loc.text("bug_report.job." + _form_door + "." + _form_job))
	row.adjust.connect(func(direction: int) -> void:
		var index := wrapi(jobs.find(_form_job) + direction,
				0, jobs.size())
		_form_job = jobs[index]
		refresh())
	return row


func _on_off(on: bool) -> String:
	return _loc.text("bug_report.on" if on else "bug_report.off")


## Send: validate the email in plain words first, capture the
## view if the attach is on (the menu layer hides for it),
## then hand the payload to the service — its send outlives
## this menu, and the outcome lands here as a status line
## whenever it arrives.
func _send_report() -> void:
	if _report_busy or _bug == null:
		return
	if not BugReportService.email_ok(_form_email):
		_report_status = _loc.text("bug_report.bad_email")
		refresh()
		return
	_report_busy = true
	_report_status = _loc.text("bug_report.sending")
	refresh()
	var shot := ""
	if _form_shot:
		var layer := _menu_layer()
		if layer != null:
			shot = await _bug.capture(layer)
	var form := {"summary": _form_summary, "door": _form_door,
		"job": _form_job, "kind": _form_kind,
		"details": _form_details, "email": _form_email,
		"opt_in": _form_opt_in, "crash": _form_crash}
	_bug.post(_bug.payload(form, shot, false),
			func(code: int, data: Dictionary) -> void:
		_report_busy = false
		if code == 201:
			_form_summary = ""
			_form_details = ""
		_report_status = _bug.status_text(code, data)
		refresh())


## The menu layer this page sits in (the pause shell, or the
## title's Settings layer): the capture hides it so the shot
## shows the game, not the form.
func _menu_layer() -> CanvasLayer:
	var node: Node = self
	while node != null:
		if node is CanvasLayer:
			return node as CanvasLayer
		node = node.get_parent()
	return null


# --- Row plumbing -------------------------------------------------------

func _row() -> ListRow:
	return (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow


func _value_row(name_text: String, value_text: String) -> ListRow:
	var row := _row()
	row.setup(name_text, value_text)
	row.set_adjustable(true)
	return row


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _num(value: float) -> String:
	return str(snappedf(value, 0.01))

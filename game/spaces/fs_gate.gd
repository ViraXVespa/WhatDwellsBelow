class_name FsGateScreen
extends Control

## The web fullscreen gate (design/content/audio-visual-splash.md,
## CM-ui-splash) — the boot sequence's first step on web builds:
## boot → gate → splash → title, once per browser session when
## the gate still wants to show. Desktop and Xbox feature-tag
## builds skip it entirely (flow asks wants_to_show(), which is
## false off the web feature), and this tree ships no web
## preset (architecture §6) — the gate stands so the sequence
## the design settles is whole wherever a web build runs.
##
## Title-card layout: the game's name, the platform headline
## and copy, the fullscreen action, and Continue. The action is
## a real user gesture, which is what a web fullscreen request
## needs; Continue leaves without it, and arriving fullscreen
## (or the action landing it) leaves at once. First focus stays
## on the card's action button (the focus discipline
## menus-and-hud.md keeps as a general menu law).
##
## Once per browser session: the seen mark lives in the
## browser's session storage when the platform offers it, with
## a run-scoped static behind it — a fresh page load is a fresh
## run, and the storage is what survives it inside the session.

signal finished

const SESSION_KEY := "wdb.fs_gate.seen"

static var _seen := false

var _flow: FlowService
var _loc: LocService
var _done := false
var _kind := "web"
var _action: Button
var _continue: Button
var _note: Label


static func wants_to_show() -> bool:
	if not OS.has_feature("web"):
		return false
	if _seen:
		return false
	return not _session_seen()


static func mark_seen() -> void:
	_seen = true
	var bridge := Engine.get_singleton("JavaScriptBridge")
	if bridge != null:
		bridge.call("eval", "sessionStorage.setItem('%s','1')" % SESSION_KEY)


static func _session_seen() -> bool:
	var bridge := Engine.get_singleton("JavaScriptBridge")
	if bridge == null:
		return false
	var value: Variant = bridge.call("eval",
			"sessionStorage.getItem('%s')" % SESSION_KEY)
	return value != null and str(value) == "1"


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	_kind = _detect_kind()
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.01, 0.05, 1)
	add_child(bg)

	var card := VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -320.0
	card.offset_right = 320.0
	card.offset_top = -260.0
	card.offset_bottom = 260.0
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 16)
	add_child(card)

	card.add_child(_lab(_loc.text("game.title"), 40, Color(0.98, 0.86, 0.38)))
	card.add_child(_lab(_loc.text(_headline_key()), 26, Color(0.86, 0.82, 0.9)))
	var body := _lab(_loc.text(_body_key()), 18, Color(0.78, 0.72, 0.82))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(body)

	_note = _lab("", 16, Color(0.7, 0.68, 0.74, 0.85))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(_note)
	_update_note()

	_action = Button.new()
	_action.text = _loc.text(_action_key())
	_action.custom_minimum_size = Vector2(280, 56)
	_action.focus_mode = Control.FOCUS_ALL
	_action.pressed.connect(_on_action)
	card.add_child(_action)

	_continue = Button.new()
	_continue.text = _loc.text("menu.continue")
	_continue.custom_minimum_size = Vector2(280, 56)
	_continue.focus_mode = Control.FOCUS_ALL
	_continue.pressed.connect(_on_continue)
	card.add_child(_continue)

	card.add_child(_hint())

	_action.grab_focus.call_deferred()


## The boot smoke's seam (and Continue's own door): leave the
## gate for the splash, marking the session as served.
func continue_now() -> void:
	_leave()


func _process(_delta: float) -> void:
	if _done:
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		_leave()
		return
	if _kind != "ios":
		var size := DisplayServer.window_get_size()
		_note.text = _loc.text("fs_gate.rotate_the_device_to_landscape") \
				if size.x < size.y else ""


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused == _continue:
			_on_continue()
		else:
			_on_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_on_continue()
		get_viewport().set_input_as_handled()


func _on_action() -> void:
	if _done:
		return
	if _kind == "ios":
		_note.text = _loc.text("fs_gate.safari_cannot_open_add_to")
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_continue() -> void:
	_leave()


func _leave() -> void:
	if _done:
		return
	_done = true
	mark_seen()
	finished.emit()


func _update_note() -> void:
	# The note starts empty: on iOS it carries the Safari
	# instruction only once Try Fullscreen has been pressed
	# (the body above already carries the platform copy).
	_note.text = ""


func _headline_key() -> String:
	match _kind:
		"ios":
			return "fs_gate.fullscreen_on_iphone"
		"android":
			return "fs_gate.play_fullscreen"
		_:
			return "fs_gate.enter_fullscreen"


func _body_key() -> String:
	match _kind:
		"ios":
			return "fs_gate.iphone_safari_cannot_hide"
		"android":
			return "fs_gate.tap_fullscreen_to_hide_the"
		_:
			return "fs_gate.click_fullscreen_to_hide_browser"


func _action_key() -> String:
	match _kind:
		"ios":
			return "fs_gate.try_fullscreen"
		"android":
			return "fs_gate.fullscreen_install"
		_:
			return "fs_gate.fullscreen"


func _detect_kind() -> String:
	var bridge := Engine.get_singleton("JavaScriptBridge")
	if bridge == null:
		return "web"
	var agent := str(bridge.call("eval", "navigator.userAgent"))
	if agent.contains("iPhone") or agent.contains("iPad"):
		return "ios"
	if agent.contains("Android"):
		return "android"
	return "web"


## The focus hint, in the footer law's shape: glyph chips from
## the Prompts facade, verbs as plain text.
func _hint() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var prompts := _flow.input_service().prompts()
	var col := Color(0.7, 0.68, 0.74, 0.85)
	row.add_child(_lab("[%s]" % prompts.chip("ui_accept"), 16, col))
	row.add_child(_lab(_loc.text("fs_gate.confirms_the_focused_button"), 16, col))
	row.add_child(_lab("[%s]" % prompts.chip("ui_cancel"), 16, col))
	row.add_child(_lab(_loc.text("fs_gate.continues"), 16, col))
	return row


func _lab(text: String, font_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	l.add_theme_constant_override("outline_size", 8 if font_px >= 28 else 5)
	return l

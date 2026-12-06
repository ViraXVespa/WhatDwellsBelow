extends Object

const Pad := preload("res://scripts/input/pad.gd")
const TouchPad := preload("res://scripts/input/touch_pad.gd")

const DIR := "res://assets/ui/prompts/"
const DEBOUNCE := 0.12

static var _scheme := "kb"
static var _hold := 0.0
static var _shown := "kb"

static func tick(delta: float) -> void:
	var want := "pad" if Pad.mode else "kb"
	if want == _scheme:
		_hold = 0.0
		return
	_hold += delta
	if _hold >= DEBOUNCE:
		_scheme = want
		_hold = 0.0

static func scheme() -> String:
	return "pad" if Pad.mode else "kb"

static func dirty() -> bool:
	var now := scheme() + ("+touch" if TouchPad.wants_show() else "")
	if now == _shown:
		return false
	_shown = now
	return true

## Gear stats card page turn (binds/table.gd MENU: Q / E, LT / RT).
static func page_prev() -> String:
	return "page_prev"

static func page_next() -> String:
	return "page_next"

static func event_for(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var events: Array = InputMap.action_get_events(action)
	if scheme() == "pad":
		return _event_for_pad(events)
	var direct: InputEvent = _kb_direct(action, events)
	if direct != null:
		return direct
	return _kb_fallback(action, events)

static func _event_for_pad(events: Array) -> InputEvent:
	for e in events:
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return e
	return null

static func _is_enter(code: int, phys: int) -> bool:
	return code == KEY_ENTER or phys == KEY_ENTER or code == KEY_KP_ENTER or phys == KEY_KP_ENTER

static func _kb_direct(action: String, events: Array) -> InputEvent:
	for e in events:
		if e is InputEventMouseButton:
			if action != "interact" and action != "ui_accept":
				return e
		if e is InputEventKey:
			if _key_returns_at_once(action, e):
				return e
	return null

static func _key_returns_at_once(action: String, e: InputEventKey) -> bool:
	var code := int(e.keycode)
	var phys := int(e.physical_keycode)
	if action == "ui_accept":
		return _is_enter(code, phys)
	if _is_enter(code, phys):
		return false
	if action == "interact" or action == page_next():
		return code == KEY_E or phys == KEY_E
	if action == page_prev():
		return code == KEY_Q or phys == KEY_Q
	return false

static func _kb_fallback(action: String, events: Array) -> InputEvent:
	for e in events:
		if e is InputEventMouseButton:
			return e
		if e is InputEventKey:
			var code := int(e.keycode)
			var phys := int(e.physical_keycode)
			if action != "ui_accept" and _is_enter(code, phys):
				continue
			return e
	return null

static func id_for_event(e: InputEvent) -> String:
	if e == null:
		return ""
	if e is InputEventJoypadButton:
		return _joy_btn(int(e.button_index))
	if e is InputEventJoypadMotion:
		return _joy_axis(int(e.axis), e.axis_value)
	if e is InputEventMouseButton:
		return _mouse(int(e.button_index))
	if e is InputEventKey:
		return _key(e)
	return ""

static func path_for(action: String) -> String:
	return path_for_event(event_for(action), scheme())

static func path_for_event(e: InputEvent, pool: String = "") -> String:
	var id: String = id_for_event(e)
	if id == "":
		return ""
	var use_pad: bool = (pool == "pad") if pool != "" else scheme() == "pad"
	if id.begins_with("mouse/"):
		return DIR + id + ".png"
	if use_pad:
		return DIR + "pad/" + id + ".png"
	return DIR + "kb/" + id + ".png"

## Touch play (touch HUD up): an action with a touch button reads as that button's word (Use, Attack, Dash), not a
## pad glyph; "" otherwise. Menus are unaffected (the touch HUD hides while one is open).
static func touch_word(action: String) -> String:
	if not TouchPad.wants_show():
		return ""
	var labels: Dictionary = TouchPad.LABELS
	return App.tr(labels[action]) if labels.has(action) else ""

## A prompt chip's word label: in touch play a touch-button action gets the button's ring (hud_draw.gd look).
static func word_chip(action: String, l: Label) -> Label:
	if touch_word(action) == "":
		return l
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.04, 0.42)
	sb.border_color = Color(0.98, 0.93, 0.82, 0.62)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(64)
	sb.set_content_margin_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 0.97))
	return l

static func texture_for(action: String) -> Texture2D:
	if touch_word(action) != "":
		return null
	var p := path_for(action)
	if p != "" and ResourceLoader.exists(p):
		return load(p)
	return null

static func texture_for_event(e: InputEvent, pool: String = "") -> Texture2D:
	var p: String = path_for_event(e, pool)
	if p != "" and ResourceLoader.exists(p):
		return load(p)
	return null

static func chip_for(action: String) -> String:
	var tw := touch_word(action)
	if tw != "":
		return tw
	var id := id_for_event(event_for(action))
	if id == "":
		return action
	if id.begins_with("mouse/"):
		return id.substr(6).to_upper()
	return id.to_upper()

## Readable name of one event ("Esc", "Start", "RT", "D-pad Up", "LMB"). Pure text, derived from the bind.
static func _label_key(id: String) -> String:
	if id == "lbracket":
		return "["
	if id == "rbracket":
		return "]"
	return id.to_upper() if id.length() == 1 or (id.length() == 2 and id[1].is_valid_int()) else id.capitalize()

static func label_for_event(e: InputEvent) -> String:
	var id := id_for_event(e)
	if e == null or id == "":
		return ""
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		return _label_pad(e, id)
	if id.begins_with("mouse/"):
		return id.substr(6).to_upper()
	return _label_key(id)

static func _label_pad(e: InputEvent, id: String) -> String:
	const NAMES := {"menu": "Start", "view": "View", "ls": "L3", "rs": "R3"}
	if e is InputEventJoypadMotion and id in ["ls", "rs"]:
		return "L-stick" if id == "ls" else "R-stick"
	if NAMES.has(id):
		return NAMES[id]
	if id.begins_with("dpad_"):
		return "D-pad " + id.substr(5).capitalize()
	return id.to_upper()

## Name of the current scheme's bind for an action (follows rebinding); the action id when unbound.
static func label(action: String) -> String:
	var s := label_for_event(event_for(action))
	return s if s != "" else action.replace("_", " ")

## Replaces {action_id} tokens in hint text with label(action_id). Other braces ({sha}) are left alone.
static func fmt(text: String) -> String:
	var out := ""
	var rest := text
	while true:
		var a := rest.find("{")
		var b := rest.find("}", a + 1)
		if a < 0 or b < 0:
			break
		var name := rest.substr(a + 1, b - a - 1)
		out += rest.substr(0, a) + (label(name) if InputMap.has_action(name) else "{" + name + "}")
		rest = rest.substr(b + 1)
	return out + rest

static func _joy_btn(i: int) -> String:
	match i:
		JOY_BUTTON_A:
			return "a"
		JOY_BUTTON_B:
			return "b"
		JOY_BUTTON_X:
			return "x"
		JOY_BUTTON_Y:
			return "y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "lb"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "rb"
		JOY_BUTTON_BACK:
			return "view"
		JOY_BUTTON_START:
			return "menu"
		JOY_BUTTON_LEFT_STICK:
			return "ls"
		JOY_BUTTON_RIGHT_STICK:
			return "rs"
		JOY_BUTTON_DPAD_UP:
			return "dpad_up"
		JOY_BUTTON_DPAD_DOWN:
			return "dpad_down"
		JOY_BUTTON_DPAD_LEFT:
			return "dpad_left"
		JOY_BUTTON_DPAD_RIGHT:
			return "dpad_right"
	return "a"

static func _joy_axis(axis: int, value: float) -> String:
	if axis == JOY_AXIS_TRIGGER_LEFT:
		return "lt"
	if axis == JOY_AXIS_TRIGGER_RIGHT:
		return "rt"
	return "ls" if value < 0.0 else "rs"

static func _mouse(i: int) -> String:
	if i == MOUSE_BUTTON_LEFT:
		return "mouse/lmb"
	if i == MOUSE_BUTTON_RIGHT:
		return "mouse/rmb"
	return "mouse/mmb"

static func _layout_code(e: InputEventKey) -> int:
	var phys: int = int(e.physical_keycode)
	if phys != 0:
		if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
			return phys  # headless and web have no keyboard layout query (engine logs an error); same result as mapped == 0
		var mapped: int = int(DisplayServer.keyboard_get_keycode_from_physical(phys as Key))
		if mapped != 0:
			return mapped
		return phys
	return int(e.keycode)

const NAMED_KEYS := {
	KEY_ESCAPE: "esc",
	KEY_TAB: "tab",
	KEY_SHIFT: "shift",
	KEY_CTRL: "ctrl",
	KEY_ALT: "alt",
	KEY_BACKSPACE: "backspace",
	KEY_DELETE: "del",
	KEY_ENTER: "enter",
	KEY_KP_ENTER: "enter",
	KEY_SPACE: "space",
	KEY_PAGEUP: "pageup",
	KEY_PAGEDOWN: "pagedown",
	KEY_MINUS: "minus",
	KEY_EQUAL: "equal",
	KEY_COMMA: "comma",
	KEY_PERIOD: "period",
	KEY_BRACKETLEFT: "lbracket",
	KEY_BRACKETRIGHT: "rbracket",
	KEY_LEFT: "left",
	KEY_RIGHT: "right",
	KEY_UP: "up",
	KEY_DOWN: "down",
}

static func _key(e: InputEventKey) -> String:
	var code: int = _layout_code(e)
	var phys: int = int(e.physical_keycode)
	if phys == KEY_BRACKETLEFT or code == KEY_BRACKETLEFT:
		return "lbracket"
	if phys == KEY_BRACKETRIGHT or code == KEY_BRACKETRIGHT:
		return "rbracket"
	if NAMED_KEYS.has(code):
		return String(NAMED_KEYS[code])
	return _key_os_string(code)

static func _key_os_string(code: int) -> String:
	var s: String = OS.get_keycode_string(code).to_lower()
	s = s.replace(" ", "")
	if s == "bracketleft" or s == "braceleft":
		return "lbracket"
	if s == "bracketright" or s == "braceright":
		return "rbracket"
	if s == "escape":
		return "esc"
	return s

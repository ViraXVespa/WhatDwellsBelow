class_name Prompts
extends RefCounted

## The Prompts facade (design/systems/input.md, CM-systems-input).
##
## One of the three facades screens may call (Pad / Binds /
## Prompts). Owns glyphs and labels for the current scheme:
## prompts follow the last-used input (Pad's device mode, with a
## short debounce so a stray wiggle doesn't flicker every glyph
## host), button captions are verbs only, and hints are written
## as {action_id} tokens that fmt() resolves at display time —
## glyphs are never baked into text.
##
## Glyph ART is DepthDriver content (input.md): it arrives
## through the DD export, keyed by the glyph ids this facade
## reports (glyph_id / glyph_id_for_event, under the current
## scheme). No art path is constructed here — the demo's local
## glyph directory does not regrow. Until the export carries
## the sets, screens fall back to label() / chip() text, which
## follows the same binds.

const DEBOUNCE := 0.12

var _pad: Pad
var _scheme := "kb"
var _hold := 0.0
var _shown := "kb"


## The input service hands Prompts the Pad facade it follows.
func bind(pad: Pad) -> void:
	_pad = pad
	_scheme = scheme()
	_shown = _scheme


func tick(delta: float) -> void:
	var want := "pad" if _pad != null and _pad.mode else "kb"
	if want == _scheme:
		_hold = 0.0
		return
	_hold += delta
	if _hold >= DEBOUNCE:
		_scheme = want
		_hold = 0.0


## The current scheme, following the last-used input at once
## (hosts that repaint on Pad.mode_changed read this).
func scheme() -> String:
	return "pad" if _pad != null and _pad.mode else "kb"


## True when the displayed scheme changed since the last call —
## glyph hosts poll it to know a repaint is due.
func dirty() -> bool:
	var now := _scheme
	if now == _shown:
		return false
	_shown = now
	return true


# --- Which event represents an action -------------------------------------

## Gear stats card page turn (the table's MENU rows).
func page_prev() -> String:
	return "page_prev"


func page_next() -> String:
	return "page_next"


func event_for(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var events: Array = InputMap.action_get_events(action)
	if scheme() == "pad":
		return _event_for_pad(events)
	var direct: InputEvent = _kb_direct(action, events)
	if direct != null:
		return direct
	return _kb_fallback(action, events)


func _event_for_pad(events: Array) -> InputEvent:
	for e in events:
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return e
	return null


func _is_enter(code: int, phys: int) -> bool:
	return code == KEY_ENTER or phys == KEY_ENTER \
		or code == KEY_KP_ENTER or phys == KEY_KP_ENTER


func _kb_direct(action: String, events: Array) -> InputEvent:
	for e in events:
		if e is InputEventMouseButton:
			if action != "use" and action != "ui_accept":
				return e
		if e is InputEventKey:
			if _key_returns_at_once(action, e):
				return e
	return null


func _key_returns_at_once(action: String, e: InputEventKey) -> bool:
	var code := int(e.keycode)
	var phys := int(e.physical_keycode)
	if action == "ui_accept":
		return _is_enter(code, phys)
	if _is_enter(code, phys):
		return false
	if action == "use" or action == page_next():
		return code == KEY_E or phys == KEY_E
	if action == page_prev():
		return code == KEY_Q or phys == KEY_Q
	return false


func _kb_fallback(action: String, events: Array) -> InputEvent:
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


# --- Glyph ids (the DD export's key space) --------------------------------

## The glyph id for an event: "a", "lb", "dpad_up", "lmb",
## "esc", ... — the id the DepthDriver glyph sets are keyed by
## (per scheme: scheme() says which set). "" for no event.
func glyph_id_for_event(e: InputEvent) -> String:
	if e == null:
		return ""
	if e is InputEventJoypadButton:
		return _joy_btn(int((e as InputEventJoypadButton).button_index))
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		return _joy_axis(int(m.axis), m.axis_value)
	if e is InputEventMouseButton:
		return _mouse(int((e as InputEventMouseButton).button_index))
	if e is InputEventKey:
		return _key(e as InputEventKey)
	return ""


func glyph_id(action: String) -> String:
	return glyph_id_for_event(event_for(action))


# --- Text labels ------------------------------------------------------------

## A short text chip for an action ("RB", "LMB", "ESC") — the
## fallback while glyph art is not yet in the export, and the
## Controls page's row text.
func chip(action: String) -> String:
	var id := glyph_id(action)
	if id == "":
		return action
	if id.begins_with("mouse/"):
		return id.substr(6).to_upper()
	return id.to_upper()


## The action Y's prompt speaks for (the set-swap ruling):
## the button is constant — its glyph and chip are swap_sets'
## in both cases — but the verb follows the context: in a
## Use/Talk context Y's tap performs Use/Talk, so the prompt
## names `use`; out of one, it names the swap. A prompt host
## pairs glyph_id("swap_sets") with the label of the action
## this answers.
func y_action(use_context: bool) -> String:
	return "use" if use_context else "swap_sets"


## Readable name of one event ("Esc", "Menu", "RT", "D-pad Up",
## "LMB"). Pure text, derived from the bind. View and Menu are
## called by their platform names (input.md).
func label_for_event(e: InputEvent) -> String:
	var id := glyph_id_for_event(e)
	if e == null or id == "":
		return ""
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		return _label_pad(e, id)
	if id.begins_with("mouse/"):
		return id.substr(6).to_upper()
	return _label_key(id)


func _label_pad(e: InputEvent, id: String) -> String:
	const NAMES := {"menu": "Menu", "view": "View", "ls": "L3", "rs": "R3"}
	if e is InputEventJoypadMotion and id in ["ls", "rs"]:
		return "L-stick" if id == "ls" else "R-stick"
	if NAMES.has(id):
		return str(NAMES[id])
	if id.begins_with("dpad_"):
		return "D-pad " + id.substr(5).capitalize()
	return id.to_upper()


func _label_key(id: String) -> String:
	if id == "lbracket":
		return "["
	if id == "rbracket":
		return "]"
	return id.to_upper() if id.length() == 1 \
		or (id.length() == 2 and id[1].is_valid_int()) else id.capitalize()


## Name of the current scheme's bind for an action (follows
## rebinding); the action id, words spaced, when unbound.
func label(action: String) -> String:
	var s := label_for_event(event_for(action))
	return s if s != "" else action.replace("_", " ")


## Replaces {action_id} tokens in hint text with label(action_id).
## Braces that name no action ({sha}) are left alone.
func fmt(text: String) -> String:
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


# --- Id tables ---------------------------------------------------------------

const JOY_BTN := {
	JOY_BUTTON_A: "a",
	JOY_BUTTON_B: "b",
	JOY_BUTTON_X: "x",
	JOY_BUTTON_Y: "y",
	JOY_BUTTON_LEFT_SHOULDER: "lb",
	JOY_BUTTON_RIGHT_SHOULDER: "rb",
	JOY_BUTTON_BACK: "view",
	JOY_BUTTON_START: "menu",
	JOY_BUTTON_LEFT_STICK: "ls",
	JOY_BUTTON_RIGHT_STICK: "rs",
	JOY_BUTTON_DPAD_UP: "dpad_up",
	JOY_BUTTON_DPAD_DOWN: "dpad_down",
	JOY_BUTTON_DPAD_LEFT: "dpad_left",
	JOY_BUTTON_DPAD_RIGHT: "dpad_right",
}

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


static func _joy_btn(i: int) -> String:
	return str(JOY_BTN.get(i, "a"))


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
		if DisplayServer.get_name() == "headless":
			# No layout query headless (the engine logs an error);
			# the physical code is the answer, as on the demo.
			return phys
		var mapped: int = int(DisplayServer.keyboard_get_keycode_from_physical(phys as Key))
		if mapped != 0:
			return mapped
		return phys
	return int(e.keycode)


static func _key(e: InputEventKey) -> String:
	var code: int = _layout_code(e)
	var phys: int = int(e.physical_keycode)
	if phys == KEY_BRACKETLEFT or code == KEY_BRACKETLEFT:
		return "lbracket"
	if phys == KEY_BRACKETRIGHT or code == KEY_BRACKETRIGHT:
		return "rbracket"
	if NAMED_KEYS.has(code):
		return str(NAMED_KEYS[code])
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

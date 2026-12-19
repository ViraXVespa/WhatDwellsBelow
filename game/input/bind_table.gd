class_name BindTable
extends RefCounted

## The bind table (design/systems/input.md, CM-systems-input).
##
## The single home for input bindings: every action is listed once
## — id, label key, default keys / mouse / pad buttons / axes, and
## which pools the Controls page may rebind. The InputMap is filled
## from here, Reset Controls restocks from here, the Controls page
## lists from here, saves cover these ids. No other place names a
## bind (the [input] section of project.godot is deliberately
## empty of game actions).
##
## Pools: "kb" (keyboard + mouse) and "pad" (gamepad buttons +
## axes), two slots per action per pool. rebind is "both" | "kb" |
## "pad" | "" (fixed on purpose: the sticks, the aim directions,
## and the menu rows below). kb rows bind by physical position
## (WASD stays put on AZERTY); "letter" rows bind by the key's
## printed label (P / F / T mnemonics stay on P / F / T), with the
## letter-fit fallback in letter_fit.gd. "alt_kb" rows bind by
## keycode with Alt held — the chord vocabulary, present for the
## one engine row whose binding is a chord (ui_toggle_fullscreen
## in MENU below); play rows do not use it. Axis rows are
## [axis, sign].
##
## The gamepad map is the canonical reference (input.md): the
## demo's map is the base, with the settled design-inbox amendments
## on top — Use on X, Jump on A, Player Abilities bindable to
## RB / LB / Y when the abilities system lands (the set-swap row
## below is the first ability row, on Y). Two displacements the
## amendments caused are recorded
## here rather than silently resolved:
##   - Attack's pad home: the demo's X hold-to-attack does not
##     carry as mapped; Use "swaps to X" (Vira's wording), so
##     attack takes interact's old Y. Flagged for Vira's confirm.
##   - Special's pad home: the demo's A was taken by Jump; Vira
##     settled the replacement 2026-12-07 — special's pad default
##     is RT (mouse RMB carries it in the kb pool). It stays
##     rebindable in the pad pool.
##   - The longbow's triggers: RT settling on special displaces
##     the longbow's LT / RT aim / fire pair (the aim and fire
##     rows below still carry their demo defaults). The pair's
##     new home is an OPEN item owned by the combat / input
##     docs — recorded here, deliberately not resolved.
## The keyboard pool is the alternate pool; where the pad-first
## amendments displaced a kb default (Jump takes Space), the kb
## rows follow: dash moves to Shift, and bow aim's kb Shift is
## displaced with it (its pad LT default is untouched).

const ROWS: Array = [
	{"id": "move_up", "label": "input.move_up", "rebind": "kb", "kb": [KEY_W, KEY_UP], "axis": [[JOY_AXIS_LEFT_Y, -1.0]]},
	{"id": "move_down", "label": "input.move_down", "rebind": "kb", "kb": [KEY_S, KEY_DOWN], "axis": [[JOY_AXIS_LEFT_Y, 1.0]]},
	{"id": "move_left", "label": "input.move_left", "rebind": "kb", "kb": [KEY_A, KEY_LEFT], "axis": [[JOY_AXIS_LEFT_X, -1.0]]},
	{"id": "move_right", "label": "input.move_right", "rebind": "kb", "kb": [KEY_D, KEY_RIGHT], "axis": [[JOY_AXIS_LEFT_X, 1.0]]},
	{"id": "aim_left", "axis": [[JOY_AXIS_RIGHT_X, -1.0]]},
	{"id": "aim_right", "axis": [[JOY_AXIS_RIGHT_X, 1.0]]},
	{"id": "aim_up", "axis": [[JOY_AXIS_RIGHT_Y, -1.0]]},
	{"id": "aim_down", "axis": [[JOY_AXIS_RIGHT_Y, 1.0]]},
	{"id": "attack", "label": "input.attack", "rebind": "both", "mouse": [MOUSE_BUTTON_LEFT], "pad": [JOY_BUTTON_Y]},
	{"id": "special", "label": "input.special", "rebind": "both", "mouse": [MOUSE_BUTTON_RIGHT], "axis": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"id": "jump", "label": "input.jump", "rebind": "both", "kb": [KEY_SPACE], "pad": [JOY_BUTTON_A]},
	{"id": "use", "label": "input.use", "rebind": "both", "kb": [KEY_E], "pad": [JOY_BUTTON_X]},
	{"id": "swap_sets", "label": "input.swap_sets", "rebind": "both", "kb": [KEY_Y], "pad": [JOY_BUTTON_Y]},
	{"id": "dash", "label": "input.dash", "rebind": "both", "kb": [KEY_SHIFT], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	{"id": "aim", "label": "input.aim", "rebind": "both", "axis": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	{"id": "fire", "label": "input.fire", "rebind": "pad", "axis": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"id": "target_lock", "label": "input.target_lock", "rebind": "both", "letter": [KEY_T], "pad": [JOY_BUTTON_DPAD_DOWN]},
	{"id": "map_view", "label": "input.map_view", "rebind": "both", "kb": [KEY_M], "pad": [JOY_BUTTON_DPAD_UP]},
	{"id": "inventory", "label": "input.inventory", "rebind": "both", "kb": [KEY_I], "pad": [JOY_BUTTON_BACK]},
	{"id": "potion", "label": "input.potion", "rebind": "both", "letter": [KEY_P], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	{"id": "food", "label": "input.food", "rebind": "both", "letter": [KEY_F], "pad": [JOY_BUTTON_DPAD_LEFT]},
	{"id": "look_mode", "label": "input.look_mode", "rebind": "pad", "pad": [JOY_BUTTON_RIGHT_STICK]},
	{"id": "pause", "label": "input.pause", "rebind": "both", "kb": [KEY_ESCAPE], "pad": [JOY_BUTTON_START]},
	{"id": "tab_left", "label": "input.tab_left", "rebind": "both", "kb": [KEY_BRACKETLEFT], "pad": [JOY_BUTTON_LEFT_SHOULDER]},
	{"id": "tab_right", "label": "input.tab_right", "rebind": "both", "kb": [KEY_BRACKETRIGHT], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	{"id": "gear_tip", "label": "input.gear_tip", "rebind": "both", "kb": [KEY_Y], "pad": [JOY_BUTTON_Y]},
	{"id": "gear_drop", "label": "input.gear_drop", "rebind": "both", "kb": [KEY_X], "pad": [JOY_BUTTON_X]},
	{"id": "crystal_zoom", "label": "input.crystal_zoom", "rebind": "both", "kb": [KEY_TAB], "pad": [JOY_BUTTON_Y]},
]

## Fixed menu navigation (the engine's ui_* actions plus the gear
## card's page turns). Not rebindable — the root of interfacing
## with the game, so no rebinding can lock a player out. Space is
## stripped from ui_accept / ui_select at registration: Space never
## confirms in menus.
##
## The last row is the engine's own fullscreen toggle (Godot
## 4.8's built-in, adopted WDB #402): Alt+Enter is the engine's
## default, restated here so the binding stands as the project's
## record and is ensured at boot like the other ui_* rows — the
## 4.8 migration guide's rebind act, in the home this table
## gives engine actions (project.godot declares none, by tested
## rule). The macOS Ctrl+Cmd+F chord is the engine's
## platform-conditional default and is not carried: the table
## has no platform axis, and no macOS build ships (the export
## presets are Windows and Linux). MENU rows are ensured, never
## saved or migrated — bind_migrate iterates ROWS only — so this
## row takes no LAYOUT bump: LAYOUT versions the saved pools.
const MENU: Array = [
	{"id": "ui_accept", "kb": [KEY_ENTER, KEY_KP_ENTER], "pad": [JOY_BUTTON_A]},
	{"id": "ui_cancel", "kb": [KEY_ESCAPE, KEY_BACKSPACE], "pad": [JOY_BUTTON_B]},
	{"id": "ui_left", "kb": [KEY_LEFT, KEY_A], "pad": [JOY_BUTTON_DPAD_LEFT]},
	{"id": "ui_right", "kb": [KEY_RIGHT, KEY_D], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	{"id": "ui_up", "kb": [KEY_UP, KEY_W], "pad": [JOY_BUTTON_DPAD_UP]},
	{"id": "ui_down", "kb": [KEY_DOWN, KEY_S], "pad": [JOY_BUTTON_DPAD_DOWN]},
	{"id": "page_prev", "kb": [KEY_Q], "axis": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	{"id": "page_next", "kb": [KEY_E], "axis": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"id": "ui_toggle_fullscreen", "alt_kb": [KEY_ENTER]},
]

## The table's layout version. A change to any default above bumps
## this, and bind_migrate.gd moves untouched saved pools from the
## older defaults (its LEGACY registry gains the old defaults at
## the same time). Layout 1 is this table's first version: no
## legacy exists yet.
const LAYOUT := 1


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for r: Dictionary in ROWS:
		out.append(str(r.id))
	return out


static func row(id: String) -> Dictionary:
	for r: Dictionary in ROWS:
		if str(r.id) == id:
			return r
	return {}


## Rows the Controls page lists (and Reset / swap act on).
static func rebindable() -> Array:
	var out: Array = []
	for r: Dictionary in ROWS:
		if str(r.get("rebind", "")) != "":
			out.append(r)
	return out


static func can_rebind(id: String, pool: String) -> bool:
	var m: String = str(row(id).get("rebind", ""))
	return m == "both" or m == pool


## The label key for an action's Controls-page row ("" for rows
## that are never listed: the fixed aim directions).
static func label_key(id: String) -> String:
	return str(row(id).get("label", ""))


## Default events of one action in one pool ("kb" = keys + mouse,
## "pad" = buttons + axes).
static func stock(r: Dictionary, pool: String) -> Array:
	var out: Array = []
	if pool == "kb":
		for k: int in r.get("kb", []):
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			out.append(e)
		for k: int in r.get("letter", []):
			var lk := InputEventKey.new()
			lk.keycode = k as Key
			out.append(lk)
		for k: int in r.get("alt_kb", []):
			var ak := InputEventKey.new()
			ak.keycode = k as Key
			ak.alt_pressed = true
			out.append(ak)
		for b: int in r.get("mouse", []):
			var m := InputEventMouseButton.new()
			m.button_index = b as MouseButton
			out.append(m)
		return out
	for b: int in r.get("pad", []):
		out.append(_joy(b))
	for a: Array in r.get("axis", []):
		var jm := InputEventJoypadMotion.new()
		jm.axis = int(a[0]) as JoyAxis
		jm.axis_value = float(a[1])
		out.append(jm)
	return out


static func _joy(b: int) -> InputEventJoypadButton:
	var jb := InputEventJoypadButton.new()
	jb.button_index = b as JoyButton
	return jb

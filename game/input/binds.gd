class_name Binds
extends RefCounted

## The Binds facade (design/systems/input.md, CM-systems-input).
##
## One of the three facades screens may call (Pad / Binds /
## Prompts). Owns the live InputMap's relationship with the bind
## table: registration at boot, collect/apply for saves, the slot
## write behind the Controls page, and reset. The pure mechanics
## live in bind_pool.gd / bind_migrate.gd / letter_fit.gd; this
## facade is the door to them, and the only place that knows a
## change should be persisted (through the `changed` hook the
## input service wires to the profile store).

const REFUSED := BindPool.REFUSED
const BOUND := BindPool.BOUND
const SWAPPED := BindPool.SWAPPED

## Called after any successful bind change (bind_slot BOUND or
## SWAPPED, reset, apply). The input service wires this to the
## profile store; unbound, changes simply live for the session.
var changed: Callable = Callable()


## Fill the InputMap from the table: every play row restocked to
## its defaults, the fixed menu rows ensured alongside the
## engine's own ui_* events, and Space stripped from ui_accept /
## ui_select (Space never confirms in menus).
func register() -> void:
	for extra in ["weapon_1", "weapon_2", "weapon_3"]:
		if InputMap.has_action(extra):
			InputMap.erase_action(extra)
	for r: Dictionary in BindTable.ROWS:
		var a: String = str(r.id)
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a, 0.25)
		for pool in ["kb", "pad"]:
			for e: InputEvent in BindTable.stock(r, pool):
				InputMap.action_add_event(a, e)
	for m: Dictionary in BindTable.MENU:
		var a: String = str(m.id)
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.5)
		for pool in ["kb", "pad"]:
			for e: InputEvent in BindTable.stock(m, pool):
				_ensure(a, e)
	_strip_key("ui_accept", KEY_SPACE)
	_strip_key("ui_select", KEY_SPACE)
	LetterFit.fit()


func _ensure(action: String, ev: InputEvent) -> void:
	for e in InputMap.action_get_events(action):
		if BindPool.events_equal(e, ev):
			return
	InputMap.action_add_event(action, ev)


func _strip_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: int = k.physical_keycode if k.physical_keycode != 0 else k.keycode
			if int(code) == keycode:
				InputMap.action_erase_event(action, e)


# --- Saves ------------------------------------------------------------

## Every table action, as saved rows (the shape the profile store
## carries under "binds"). A fitted letter default saves as its
## letter, so it re-fits on the next machine's layout.
func collect() -> Array:
	var out: Array = [{"action": BindMigrate.LAYOUT_ROW, "v": BindTable.LAYOUT}]
	for a in BindTable.ids():
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			var row: Dictionary = _row_for(a, e)
			if not row.is_empty():
				out.append(row)
	return out


func _row_for(a: String, e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return _row_key(a, e as InputEventKey)
	if e is InputEventJoypadButton:
		return {"action": a, "type": "joy",
			"code": (e as InputEventJoypadButton).button_index, "pool": "pad"}
	if e is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = e as InputEventJoypadMotion
		return {"action": a, "type": "axis", "code": m.axis,
			"value": m.axis_value, "pool": "pad"}
	if e is InputEventMouseButton:
		return {"action": a, "type": "mouse",
			"code": (e as InputEventMouseButton).button_index, "pool": "kb"}
	return {}


func _row_key(a: String, k: InputEventKey) -> Dictionary:
	var row: Dictionary = {"action": a, "type": "key", "pool": "kb"}
	row["code"] = k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var fit: Array = LetterFit.fitted.get(a, [])
	if not fit.is_empty() and int(k.physical_keycode) == int(fit[1]):
		row["code"] = int(fit[0])
	if k.physical_keycode == 0 or (not fit.is_empty() and int(k.physical_keycode) == int(fit[1])):
		row["letter"] = true
	return row


## Load saved rows into the InputMap. Older layouts migrate first
## (bind_migrate.gd: untouched pools move to current defaults,
## customized pools are left alone). Rows naming no table action
## are ignored — a save may outlive an action, never corrupt one.
func apply(rows: Array) -> void:
	if rows.is_empty():
		return
	var migrated: Array = BindMigrate.migrate(rows)
	var seen: Dictionary = {}
	for row in migrated:
		if not (row is Dictionary):
			continue
		var a: String = str((row as Dictionary).get("action", ""))
		if a == "" or BindTable.ids().find(a) < 0:
			continue
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.25)
		if not seen.has(a):
			InputMap.action_erase_events(a)
			seen[a] = true
		var ev: InputEvent = bind_event(row)
		if ev:
			InputMap.action_add_event(a, ev)
	LetterFit.fitted.clear()
	LetterFit.fit()
	_notify_changed()


## One saved row back into a live event (null for the "none"
## clear marker migration emits, and for unknown types).
static func bind_event(row: Dictionary) -> InputEvent:
	var t: String = str(row.get("type", ""))
	if t == "key":
		var e := InputEventKey.new()
		if bool(row.get("letter", false)):
			e.keycode = int(row.get("code", 0)) as Key
		else:
			e.physical_keycode = int(row.get("code", 0)) as Key
		return e
	if t == "joy":
		var jb := InputEventJoypadButton.new()
		jb.button_index = int(row.get("code", 0)) as JoyButton
		return jb
	if t == "axis":
		var jm := InputEventJoypadMotion.new()
		jm.axis = int(row.get("code", 0)) as JoyAxis
		jm.axis_value = float(row.get("value", 1.0))
		return jm
	if t == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = int(row.get("code", 1)) as MouseButton
		return mb
	return null


# --- The Controls page's surface --------------------------------------

## Write one captured event into one slot (bind_pool.gd's swap /
## refuse law). Returns BindPool's REFUSED / BOUND / SWAPPED; on a
## refusal or swap, last_other() names the action that held the
## event. Successful writes persist through the changed hook.
func bind_slot(action: String, pool: String, slot: int, ev: InputEvent) -> int:
	var result: int = BindPool.bind_slot(action, pool, slot, ev)
	if result != REFUSED:
		_notify_changed()
	return result


func last_other() -> String:
	return BindPool.last_other


func slot_event(action: String, pool: String, slot: int) -> InputEvent:
	return BindPool.slot_event(action, pool, slot)


func event_in_pool(e: InputEvent, pool: String) -> bool:
	return BindPool.event_in_pool(e, pool)


func reset_pool(pool: String) -> void:
	BindPool.reset_pool(pool)
	_notify_changed()


## Full restock: every action back to the table's defaults.
func reset() -> void:
	for a in BindTable.ids():
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
	register()
	_notify_changed()


## Learns the keyboard layout from a key press (Colemak's F sits
## on QWERTY's E); true when the binds changed.
func learn_letter(event: InputEvent) -> bool:
	return LetterFit.learn(event)


# --- Table reads (the Controls page lists from here, never the
## table file directly) ----------------------------------------------

func actions() -> PackedStringArray:
	return BindTable.ids()


func row(id: String) -> Dictionary:
	return BindTable.row(id)


func rebindable() -> Array:
	return BindTable.rebindable()


func can_rebind(id: String, pool: String) -> bool:
	return BindTable.can_rebind(id, pool)


func layout() -> int:
	return BindTable.LAYOUT


func _notify_changed() -> void:
	if changed.is_valid():
		changed.call()

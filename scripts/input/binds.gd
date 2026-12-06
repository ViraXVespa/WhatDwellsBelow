extends RefCounted

const Pool := preload("res://scripts/input/binds/binds_pool.gd")
const Defaults := preload("res://scripts/input/binds/defaults.gd")
const Table := preload("res://scripts/input/binds/table.gd")
const Migrate := preload("res://scripts/input/binds/migrate.gd")
const LetterFit := preload("res://scripts/input/binds/letter_fit.gd")
const REFUSED := Pool.REFUSED
const BOUND := Pool.BOUND
const SWAPPED := Pool.SWAPPED

## Saved / reset actions: every row of table.gd (the single home for bindings).
static func actions() -> PackedStringArray:
	return Table.ids()

static func collect() -> Array:
	var out: Array = [{"action": Migrate.LAYOUT_ROW, "v": Table.LAYOUT}]
	for a in actions():
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			var row: Dictionary = _row_for(a, e)
			if not row.is_empty():
				out.append(row)
	return out

static func _row_for(a: String, e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return _row_key(a, e as InputEventKey)
	if e is InputEventJoypadButton:
		return {"action": a, "type": "joy", "code": (e as InputEventJoypadButton).button_index, "pool": "pad"}
	if e is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = e as InputEventJoypadMotion
		return {"action": a, "type": "axis", "code": m.axis, "value": m.axis_value, "pool": "pad"}
	if e is InputEventMouseButton:
		return {"action": a, "type": "mouse", "code": (e as InputEventMouseButton).button_index, "pool": "kb"}
	return {}

static func _row_key(a: String, k: InputEventKey) -> Dictionary:
	var row: Dictionary = {"action": a, "type": "key", "pool": "kb"}
	row["code"] = k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var fit: Array = LetterFit.fitted.get(a, [])
	if not fit.is_empty() and int(k.physical_keycode) == int(fit[1]):
		row["code"] = int(fit[0])  # a fitted letter default saves as its letter (refits on load)
	if k.physical_keycode == 0 or not fit.is_empty() and int(k.physical_keycode) == int(fit[1]):
		row["letter"] = true
	return row

static func apply(rows: Array) -> void:
	if rows.is_empty():
		return
	rows = Migrate.migrate(rows)
	var seen: Dictionary = {}
	for row in rows:
		if not (row is Dictionary):
			continue
		var a: String = str(row.get("action", ""))
		if a == "" or actions().find(a) < 0:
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

static func event_in_pool(e: InputEvent, pool: String) -> bool:
	return Pool.event_in_pool(e, pool)

static func slot_event(action: String, pool: String, slot: int) -> InputEvent:
	return Pool.slot_event(action, pool, slot)

static func bind_slot(action: String, pool: String, slot: int, ev: InputEvent) -> int:
	return Pool.bind_slot(action, pool, slot, ev)

## Action that shared the last bound / refused event ("" when none).
static func last_other() -> String:
	return Pool.last_other

static func reset_pool(pool: String) -> void:
	Pool.reset_pool(pool)

## Learns the keyboard layout from a key press (Colemak F on E); true when the binds changed.
static func learn_letter(event: InputEvent) -> bool:
	return LetterFit.learn(event)

static func reset() -> void:
	for a in actions():
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
	register()

static func register() -> void:
	Defaults.register()

## Rebind page reads (binds_page.gd calls these, not binds/table.gd).
static func row(id: String) -> Dictionary:
	return Table.row(id)

static func rebindable() -> Array:
	return Table.rebindable()

static func can_rebind(id: String, pool: String) -> bool:
	return Table.can_rebind(id, pool)

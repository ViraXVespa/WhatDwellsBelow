class_name BindPool
extends RefCounted

## Pool mechanics over the live InputMap (design/systems/input.md,
## CM-systems-input): which pool an event belongs to, when two
## events are the same bind, and the slot write behind rebinding.
##
## The collision law (input.md, a demo carry): writing an event
## into a slot swaps with the action that already holds it; a swap
## that would orphan the other action — it holds nothing else in
## that pool to fall back on — is REFUSED and nothing changes.
## Fixed rows, the other pool's events, and stick axes can never
## be written at all: the sticks are fixed on purpose.

const REFUSED := 0
const BOUND := 1
const SWAPPED := 2

## The action that held the event during the last bind_slot call
## ("" when none); names the partner of a swap or a refusal.
static var last_other := ""


static func event_in_pool(e: InputEvent, pool: String) -> bool:
	if e == null:
		return false
	if pool == "pad":
		return e is InputEventJoypadButton or e is InputEventJoypadMotion
	return e is InputEventKey or e is InputEventMouseButton


static func events_equal(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		return _keys_equal(a as InputEventKey, b as InputEventKey)
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return _motion_equal(a as InputEventJoypadMotion, b as InputEventJoypadMotion)
	return false


static func _key_code(k: InputEventKey) -> int:
	return int(k.physical_keycode) if k.physical_keycode != 0 else int(k.keycode)


static func _keys_equal(a: InputEventKey, b: InputEventKey) -> bool:
	var code: int = _key_code(a)
	return code != 0 and code == _key_code(b)


static func _motion_equal(a: InputEventJoypadMotion, b: InputEventJoypadMotion) -> bool:
	return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)


static func pool_events(action: String, pool: String) -> Array:
	var out: Array = []
	if not InputMap.has_action(action):
		return out
	for e in InputMap.action_get_events(action):
		if event_in_pool(e, pool):
			out.append(e)
	return out


static func slot_event(action: String, pool: String, slot: int) -> InputEvent:
	var evs: Array = pool_events(action, pool)
	if slot < 0 or slot >= evs.size():
		return null
	return evs[slot]


static func _is_stick_axis(ev: InputEvent) -> bool:
	if ev is InputEventJoypadMotion:
		var ax: int = (ev as InputEventJoypadMotion).axis
		return ax == JOY_AXIS_LEFT_X or ax == JOY_AXIS_LEFT_Y \
			or ax == JOY_AXIS_RIGHT_X or ax == JOY_AXIS_RIGHT_Y
	return false


static func _bind_refused(action: String, pool: String, ev: InputEvent) -> bool:
	if not BindTable.can_rebind(action, pool) or not event_in_pool(ev, pool):
		return true
	return _is_stick_axis(ev)


static func _find_swap_partner(action: String, pool: String, slot: int, ev: InputEvent) -> Dictionary:
	for r: Dictionary in BindTable.rebindable():
		var a: String = str(r.id)
		var evs: Array = pool_events(a, pool)
		for i: int in evs.size():
			if events_equal(evs[i], ev) and not (a == action and i == slot):
				return {"act": a, "slot": i}
	return {"act": "", "slot": -1}


## Writes ev into one slot of one action in one pool. Returns
## BOUND, SWAPPED (the other action took the displaced event), or
## REFUSED (no change: fixed pool, stick axis, or a swap that
## would leave the other action unbound in that pool).
static func bind_slot(action: String, pool: String, slot: int, ev: InputEvent) -> int:
	last_other = ""
	if _bind_refused(action, pool, ev):
		return REFUSED
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	var found: Dictionary = _find_swap_partner(action, pool, slot, ev)
	var other_act: String = str(found["act"])
	var other_slot: int = int(found["slot"])
	var displaced: InputEvent = slot_event(action, pool, slot)
	last_other = other_act
	if other_act == action and displaced == null:
		# The event already sits in this action's other slot and
		# this slot is empty: writing it here would duplicate it.
		last_other = ""
		return REFUSED
	if other_act != "" and displaced == null and pool_events(other_act, pool).size() < 2:
		# The swap would hand the other action an empty slot while
		# it holds nothing else in this pool: orphaned. Refused.
		return REFUSED
	_write_slot(action, pool, slot, ev)
	if other_act != "":
		_write_slot(other_act, pool, other_slot, displaced)
		return SWAPPED
	return BOUND


static func _write_slot(action: String, pool: String, slot: int, ev: InputEvent) -> void:
	var keep: Array = []
	for e in InputMap.action_get_events(action):
		if not event_in_pool(e, pool):
			keep.append(e)
	var pool_evs: Array = pool_events(action, pool)
	while pool_evs.size() < 2:
		pool_evs.append(null)
	slot = clampi(slot, 0, 1)
	pool_evs[slot] = ev
	InputMap.action_erase_events(action)
	for e: Variant in keep:
		InputMap.action_add_event(action, e)
	for e: Variant in pool_evs:
		if e:
			InputMap.action_add_event(action, e)


## Restock one pool of every rebindable action from the table.
static func reset_pool(pool: String) -> void:
	for r: Dictionary in BindTable.rebindable():
		var a: String = str(r.id)
		if not InputMap.has_action(a):
			continue
		var keep: Array = []
		for e in InputMap.action_get_events(a):
			if not event_in_pool(e, pool):
				keep.append(e)
		InputMap.action_erase_events(a)
		for e: Variant in keep:
			InputMap.action_add_event(a, e)
		for e: InputEvent in BindTable.stock(r, pool):
			InputMap.action_add_event(a, e)

extends SceneTree

## Behavioural check for the input system (design/systems/input.md,
## CM-systems-input).
##
## The Python suite (tests/test_input_system.py) validates the
## committed shapes structurally; this script proves the behaviour:
## the table's integrity, registration into the InputMap, the
## swap / refuse collision law, collect/apply round-trips, the
## layout migration (untouched pools move, customized pools are
## left alone), the letter-fit plan, prompt schemes and the
## {action_id} formatter, the rebind capture safety nets, look
## mode's menu suppression, and bind persistence through the
## profile store. The synthetic-input seam itself is exercised by
## the boot smoke (game/main.gd), which has frames to parse
## events through.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/input_service_check.gd
##
## Prints "WDB INPUT CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All writes happen
## under user://input_check/ — player saves are never touched.

var _failures: Array[String] = []
var _loc: LocService


func _init() -> void:
	_loc = LocService.new()
	_table_integrity()
	_registration()
	_swap_and_refuse()
	_collect_apply()
	_migration()
	_letter_fit()
	_prompts()
	_capture()
	_look_mode()
	_persistence()
	if _failures.is_empty():
		print("WDB INPUT CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _key_event(physical: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = physical as Key
	e.pressed = true
	return e


func _joy_event(button: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button as JoyButton
	e.pressed = true
	return e


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


# --- Cases ----------------------------------------------------------

func _table_integrity() -> void:
	var seen: Dictionary = {}
	for r: Dictionary in BindTable.ROWS:
		var id := str(r.id)
		_expect(not seen.has(id), "table: duplicate action id %s" % id)
		seen[id] = true
		var label := str(r.get("label", ""))
		if label != "":
			_expect(_loc.has(label), "table: label key resolves: %s" % label)
			_expect(_loc.text(label) != label, "table: label has text: %s" % label)
	for m: Dictionary in BindTable.MENU:
		_expect(not seen.has(str(m.id)), "table: menu id collides with a play row: %s" % str(m.id))
	for r: Dictionary in BindTable.rebindable():
		var total: int = BindTable.stock(r, "kb").size() + BindTable.stock(r, "pad").size()
		_expect(total >= 1, "table: rebindable action has a default: %s" % str(r.id))
	# The recorded displacements (bind_table.gd's header): attack
	# swapped to Y with Use; special's pad default is RT.
	var attack_pad: Array = BindTable.stock(BindTable.row("attack"), "pad")
	_expect(attack_pad.size() == 1
			and (attack_pad[0] as InputEventJoypadButton).button_index == JOY_BUTTON_Y,
			"table: attack's pad default is Y (the Use swap)")
	var special_pad: Array = BindTable.stock(BindTable.row("special"), "pad")
	_expect(special_pad.size() == 1
			and (special_pad[0] as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_RIGHT,
			"table: special's pad default is RT (settled by Vira)")
	_expect(BindTable.stock(BindTable.row("special"), "kb").size() == 1,
			"table: special keeps its mouse default")
	var jump_pad: Array = BindTable.stock(BindTable.row("jump"), "pad")
	_expect(jump_pad.size() == 1
			and (jump_pad[0] as InputEventJoypadButton).button_index == JOY_BUTTON_A,
			"table: Jump is on pad A")
	var use_pad: Array = BindTable.stock(BindTable.row("use"), "pad")
	_expect(use_pad.size() == 1
			and (use_pad[0] as InputEventJoypadButton).button_index == JOY_BUTTON_X,
			"table: Use is on pad X")


func _registration() -> void:
	var binds := Binds.new()
	binds.register()
	for action in BindTable.ids():
		_expect(InputMap.has_action(action), "register: action exists: %s" % action)
		_expect(not InputMap.action_get_events(action).is_empty(),
				"register: action has events: %s" % action)
	# Space never confirms in menus.
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventKey:
			var k := e as InputEventKey
			_expect(int(k.physical_keycode) != KEY_SPACE and int(k.keycode) != KEY_SPACE,
					"register: Space is stripped from ui_accept")
	# The fixed rows are fixed.
	_expect(not BindTable.can_rebind("aim_left", "pad"), "register: aim directions are fixed")
	_expect(not BindTable.can_rebind("move_up", "pad"), "register: move pad (sticks) is fixed")
	_expect(BindTable.can_rebind("move_up", "kb"), "register: move kb is rebindable")


func _swap_and_refuse() -> void:
	var binds := Binds.new()
	binds.register()
	# Swap: dash's kb slot 0 (Shift) takes target_lock's T; the
	# displaced Shift lands in target_lock's slot.
	var result: int = binds.bind_slot("dash", "kb", 0, _key_event(KEY_T))
	_expect(result == Binds.SWAPPED, "swap: result is SWAPPED")
	_expect(binds.last_other() == "target_lock", "swap: partner is target_lock")
	var dash_ev := binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(dash_ev != null and int(dash_ev.physical_keycode) == KEY_T,
			"swap: dash now holds T")
	var lock_ev := binds.slot_event("target_lock", "kb", 0) as InputEventKey
	_expect(lock_ev != null and int(lock_ev.physical_keycode) == KEY_SHIFT,
			"swap: target_lock took the displaced Shift")
	# Plain bind into a free slot: use's empty kb slot 1 takes F9,
	# which nobody holds.
	binds.register()
	result = binds.bind_slot("use", "kb", 1, _key_event(KEY_F9))
	_expect(result == Binds.BOUND, "bind: free event into a free slot is BOUND")
	# Orphan refusal: use's kb slot 1 is still free after restock;
	# binding map_view's only kb key (M) there would take M from
	# map_view and hand it an empty slot — refused, nothing moves.
	binds.register()
	result = binds.bind_slot("use", "kb", 1, _key_event(KEY_M))
	_expect(result == Binds.REFUSED, "refuse: orphaning swap is REFUSED")
	_expect(binds.last_other() == "map_view", "refuse: partner is map_view")
	var map_ev := binds.slot_event("map_view", "kb", 0) as InputEventKey
	_expect(map_ev != null and int(map_ev.physical_keycode) == KEY_M,
			"refuse: map_view kept its key")
	_expect(binds.slot_event("use", "kb", 1) == null, "refuse: the slot stayed empty")
	# Fixed rows, stick axes, and the wrong pool all refuse.
	_expect(binds.bind_slot("aim_left", "pad", 0, _joy_event(JOY_BUTTON_B)) == Binds.REFUSED,
			"refuse: a fixed row cannot be bound")
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 1.0
	_expect(binds.bind_slot("dash", "pad", 0, motion) == Binds.REFUSED,
			"refuse: a stick axis cannot be bound")
	_expect(binds.bind_slot("dash", "kb", 0, _joy_event(JOY_BUTTON_B)) == Binds.REFUSED,
			"refuse: a pad event cannot enter the kb pool")
	# The event already in the action's other slot refuses too.
	binds.register()
	_expect(binds.bind_slot("dash", "pad", 1, _joy_event(JOY_BUTTON_RIGHT_SHOULDER)) == Binds.REFUSED,
			"refuse: duplicating the action's own other slot")


func _collect_apply() -> void:
	var binds := Binds.new()
	binds.register()
	binds.bind_slot("dash", "kb", 0, _key_event(KEY_T))
	var rows: Array = binds.collect()
	_expect(str((rows[0] as Dictionary).get("action", "")) == BindMigrate.LAYOUT_ROW,
			"collect: the layout row leads")
	_expect(int((rows[0] as Dictionary).get("v", 0)) == BindTable.LAYOUT,
			"collect: the layout row carries the table's layout")
	binds.register()  # restock: the swap is gone
	var back := binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(back != null and int(back.physical_keycode) == KEY_SHIFT,
			"collect: restock restored the default before apply")
	binds.apply(rows)
	var dash_ev := binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(dash_ev != null and int(dash_ev.physical_keycode) == KEY_T,
			"apply: the saved swap is back")
	# Rows naming no table action are ignored, never corrupting.
	binds.apply([{"action": "no_such_action", "type": "key", "code": KEY_F9, "pool": "kb"}])
	_expect(not InputMap.has_action("no_such_action"),
			"apply: unknown actions are ignored")


## A synthetic layout 0: dash's pad default was B, and jump did
## not exist. Proves the migration algorithm before the first
## real layout bump needs it.
func _legacy_spec() -> Dictionary:
	return {0: {
		"rows": {"dash": {"id": "dash", "label": "input.dash", "rebind": "both",
				"kb": [KEY_SHIFT], "pad": [JOY_BUTTON_B]}},
		"new": ["jump"],
	}}


func _saved_rows(legacy: Dictionary, mutate: Callable) -> Array:
	var spec: Dictionary = (legacy[0] as Dictionary)["rows"]
	var new_actions: Array = (legacy[0] as Dictionary)["new"]
	var rows: Array = [{"action": BindMigrate.LAYOUT_ROW, "v": 0}]
	for r: Dictionary in BindTable.ROWS:
		var id := str(r.id)
		if new_actions.has(id):
			continue
		var fragment: Dictionary = spec.get(id, r)
		for pool in ["kb", "pad"]:
			for e: InputEvent in BindTable.stock(fragment, pool):
				rows.append(BindMigrate.row_of(id, e, pool))
	return mutate.call(rows)


func _sig_set(rows: Array, action: String, pool: String) -> Dictionary:
	var out: Dictionary = {}
	for r: Variant in rows:
		if r is Dictionary and str((r as Dictionary).get("action", "")) == action \
				and str((r as Dictionary).get("pool", "")) == pool:
			out[BindMigrate.sig_row(r)] = true
	return out


func _current_sig_set(action: String, pool: String) -> Dictionary:
	var out: Dictionary = {}
	for e: InputEvent in BindTable.stock(BindTable.row(action), pool):
		out[BindMigrate.sig_row(BindMigrate.row_of(action, e, pool))] = true
	return out


func _identity_rows(rs: Array) -> Array:
	return rs


func _customized_rows(rs: Array) -> Array:
	for r: Variant in rs:
		var d := r as Dictionary
		if str(d.get("action", "")) == "dash" and str(d.get("type", "")) == "key":
			d["code"] = KEY_F7
		if str(d.get("action", "")) == "potion" and str(d.get("type", "")) == "key":
			d["code"] = KEY_SPACE
			d.erase("letter")
	return rs


func _migration() -> void:
	var legacy := _legacy_spec()
	# Untouched pools move to the current defaults whole.
	var rows: Array = _saved_rows(legacy, Callable(self, "_identity_rows"))
	var migrated: Array = BindMigrate.migrate(rows, legacy)
	_expect(BindMigrate.layout_of(migrated) == BindTable.LAYOUT,
			"migrate: the result is at the current layout")
	for action in BindTable.ids():
		for pool in ["kb", "pad"]:
			_expect(_sig_set(migrated, action, pool) == _current_sig_set(action, pool),
					"migrate: untouched %s/%s took current defaults" % [action, pool])
	# A customized pool keeps the player's rows; the new action's
	# defaults join only where they do not collide.
	var custom: Array = _saved_rows(legacy, Callable(self, "_customized_rows"))
	migrated = BindMigrate.migrate(custom, legacy)
	var dash_kb := _sig_set(migrated, "dash", "kb")
	_expect(dash_kb.has("key:%d" % KEY_F7), "migrate: the customized rebind survives")
	_expect(_sig_set(migrated, "dash", "pad") == _current_sig_set("dash", "pad"),
			"migrate: the untouched pad pool still moved")
	# Jump is new in the current layout: its pad default (A) is
	# free and joins; its kb default (Space) collides with the
	# player's potion rebind and is dropped.
	_expect(_sig_set(migrated, "jump", "pad") == _current_sig_set("jump", "pad"),
			"migrate: the new action's free default joins")
	_expect(_sig_set(migrated, "jump", "kb").is_empty(),
			"migrate: the new action's colliding default is dropped")
	# Rows already at the current layout pass through untouched.
	var current: Array = [{"action": BindMigrate.LAYOUT_ROW, "v": BindTable.LAYOUT}]
	_expect(BindMigrate.migrate(current, legacy) == current,
			"migrate: current-layout rows are the identity")


func _letter_fit() -> void:
	_expect(LetterFit.plan({}).is_empty(), "letter-fit: QWERTY needs no fallback")
	# Colemak prints F on QWERTY's E — the Use key. Food falls
	# back to the first free near key (G).
	var plan: Dictionary = LetterFit.plan({KEY_F: KEY_E})
	_expect(int(plan.get("food", 0)) == KEY_G, "letter-fit: food falls back to G")
	# Two clashing letters take distinct fallbacks (in table
	# order: potion claims the first free key, food the next).
	plan = LetterFit.plan({KEY_F: KEY_E, KEY_P: KEY_E})
	_expect(int(plan.get("potion", 0)) == KEY_G and int(plan.get("food", 0)) == KEY_H,
			"letter-fit: clashing letters take distinct fallbacks")


func _prompts() -> void:
	Binds.new().register()  # restock: earlier cases swapped the live map
	var pad := Pad.new()
	var prompts := Prompts.new()
	prompts.bind(pad)
	_expect(prompts.scheme() == "kb", "prompts: the scheme starts on kb")
	_expect(prompts.glyph_id("use") == "e", "prompts: kb glyph for Use is E")
	_expect(prompts.label("pause") == "Esc", "prompts: kb label for pause is Esc")
	_expect(prompts.fmt("Press {dash} to dash; {nope} stays")
			== "Press Shift to dash; {nope} stays",
			"prompts: fmt resolves action tokens and leaves other braces")
	pad.note_event(_joy_event(JOY_BUTTON_A))
	_expect(pad.mode, "pad: a joypad press flips the device mode")
	_expect(prompts.scheme() == "pad", "prompts: the scheme follows the pad")
	_expect(prompts.glyph_id("use") == "x", "prompts: pad glyph for Use is X")
	_expect(prompts.label("inventory") == "View", "prompts: View is called View")
	_expect(prompts.label("pause") == "Menu", "prompts: Menu is called Menu")
	pad.note_event(_key_event(KEY_W))
	_expect(not pad.mode, "pad: a key press flips the device mode back")


func _capture() -> void:
	var binds := Binds.new()
	binds.register()
	var capture := RebindCapture.new()
	capture.bind(binds)
	var outcomes: Array = []
	var asks: Array = []
	capture.on_outcome = func(result: int, other: String) -> void:
		outcomes.append([result, other])
	capture.on_confirm_needed = func(_event: InputEvent) -> void:
		asks.append(true)
	# A bind through capture. B is itself a Back input (ui_cancel),
	# so even here the ask comes first; accepting binds it.
	capture.click_slot("dash", "pad", 0)
	_expect(capture.active(), "capture: click begins capture")
	_expect(capture.feed(_joy_event(JOY_BUTTON_B)), "capture: the event is consumed")
	_expect(capture.asking and asks.size() == 1, "capture: binding a Back input asks first")
	capture.resolve_ask(true)
	_expect(not capture.active(), "capture: binding ends capture")
	_expect(outcomes.size() == 1 and int(outcomes[0][0]) == Binds.BOUND,
			"capture: the outcome is BOUND")
	var dash_ev := binds.slot_event("dash", "pad", 0) as InputEventJoypadButton
	_expect(dash_ev != null and dash_ev.button_index == JOY_BUTTON_B,
			"capture: dash now holds B")
	# Re-clicking the capturing slot cancels.
	capture.click_slot("dash", "kb", 1)
	capture.click_slot("dash", "kb", 1)
	_expect(not capture.active(), "capture: re-click cancels")
	# The other pool's Back cancels at once.
	capture.click_slot("dash", "kb", 0)
	_expect(capture.feed(_joy_event(JOY_BUTTON_B)), "capture: other-pool Back is consumed")
	_expect(not capture.active(), "capture: other-pool Back cancels")
	var dash_kb := binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(dash_kb != null and int(dash_kb.physical_keycode) == KEY_SHIFT,
			"capture: the cancelled capture bound nothing")
	# A stick axis is never captured.
	capture.click_slot("dash", "pad", 0)
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 1.0
	_expect(not capture.feed(motion), "capture: a stick axis is not consumed")
	_expect(capture.active(), "capture: still waiting after the stick axis")
	capture.cancel()
	# Binding a current Back asks first; declining keeps the binds.
	asks.clear()
	capture.click_slot("dash", "kb", 0)
	_expect(capture.feed(_key_event(KEY_ESCAPE)), "capture: the Back key is consumed")
	_expect(capture.asking and asks.size() == 1, "capture: binding Back asks first")
	capture.resolve_ask(false)
	_expect(not capture.active(), "capture: declining the ask ends capture")
	dash_kb = binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(dash_kb != null and int(dash_kb.physical_keycode) == KEY_SHIFT,
			"capture: the declined ask bound nothing")
	# Accepting binds it (swapping with pause, which held Esc).
	outcomes.clear()
	capture.click_slot("dash", "kb", 0)
	capture.feed(_key_event(KEY_ESCAPE))
	capture.resolve_ask(true)
	_expect(outcomes.size() == 1 and int(outcomes[0][0]) == Binds.SWAPPED
			and str(outcomes[0][1]) == "pause",
			"capture: the accepted ask swaps with pause")
	dash_kb = binds.slot_event("dash", "kb", 0) as InputEventKey
	_expect(dash_kb != null and int(dash_kb.physical_keycode) == KEY_ESCAPE,
			"capture: dash now holds Esc")


func _look_mode() -> void:
	var look := LookMode.new()
	look.tick(false, true)
	_expect(look.mode, "look: the toggle turns it on")
	_expect(look.eats_aim(false), "look: it eats aim while on")
	look.tick(true, false)
	_expect(not look.mode, "look: opening a menu clears it")
	_expect(not look.eats_aim(true), "look: a menu suppresses it outright")
	look.tick(false, true)
	look.tick(false, false)
	look.tick(false, true)
	_expect(not look.mode, "look: the toggle turns it back off")


func _persistence() -> void:
	var root := "user://input_check/persist"
	_wipe(root)
	var save := SaveService.new(root)
	save.bind_loc(_loc)
	save.register_core_stores()
	var first := InputService.new()
	first.bind(save, _loc)
	_expect(first.label("attack") == "Attack", "service: labels resolve through Loc")
	first.binds().bind_slot("dash", "pad", 0, _joy_event(JOY_BUTTON_B))
	# A second service over the same save root sees the change:
	# binds live in the profile store, not in the service.
	var save2 := SaveService.new(root)
	save2.bind_loc(_loc)
	save2.register_core_stores()
	var second := InputService.new()
	second.bind(save2, _loc)
	var dash_ev := second.binds().slot_event("dash", "pad", 0) as InputEventJoypadButton
	_expect(dash_ev != null and dash_ev.button_index == JOY_BUTTON_B,
			"persistence: the rebound dash survives through the profile store")
	var profile := save2.load_store("profile")
	_expect((profile["data"] as Dictionary).has("binds"),
			"persistence: the profile store carries the binds key")
	_expect(str((profile["data"] as Dictionary).get("settings", {}).get("language", "")) == "en",
			"persistence: the rest of the profile is preserved alongside")

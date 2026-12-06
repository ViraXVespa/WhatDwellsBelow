extends Object

## Menu escape sweep (phase 6, camp). The deep press sweep runs first (smoke_deep.gd). Opens every hub menu, sends each bound Back event
## (ui_cancel and pause, key and pad), and asserts the menu closed, the tree unpaused and
## a focus owner existed while it was open. Then taps the footer Back chip (mouse/touch).
## Prints "P6: esc_<menu>_<how>=true|false" rows and "P6: escape_ok=".

const PromptView := preload("res://scripts/ui/prompt_view.gd")
const Tok: GDScript = preload("res://scripts/ui/ui_tokens.gd")
const Deep := preload("res://scripts/debug/smoke/smoke_deep.gd")

static func run(host: Node) -> void:
	var tree: SceneTree = host.get_tree()
	var ok: bool = await Deep.run(tree, _menus(tree))
	host = tree.current_scene  # a deep press can leave the hub; the sweep goes on in the camp it came back to
	var ui: Variant = host.get("ui")
	ok = await _esc_matrix(host, tree, ok)
	ok = await _tap_accept(tree, ui, ok)
	ok = await _chip_tint(tree, ui, ok)
	ok = await _recap_check(tree, ok)
	var bleed_ok: bool = await _bleed(host, tree, ui)
	printerr("P6: no_bleed_ok=" + str(bleed_ok))
	ok = ok and bleed_ok
	printerr("P6: escape_ok=" + str(ok))
	assert(ok)

static func _esc_matrix(host: Node, tree: SceneTree, ok: bool) -> bool:
	var menus: Array = _menus(tree)
	var hows: Array = []
	for act: String in ["ui_cancel", "pause"]:
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventKey or ev is InputEventJoypadButton:
				hows.append([act + "_" + ev.get_class().replace("InputEvent", "").to_lower(), ev])
	hows.append(["action", null])
	hows.append(["chip_tap", "tap"])
	for m: Array in menus:
		for h: Array in hows:
			ok = await _esc_one(host, tree, m, h, ok)
	return ok

static func _esc_one(host: Node, tree: SceneTree, m: Array, h: Array, ok: bool) -> bool:
	var name: String = str(m[0]) + "_" + str(h[0])
	(m[1] as Callable).call()
	await _esc_wait(tree, 3)
	var focus: Control = host.get_viewport().gui_get_focus_owner()
	var fname: String = str(focus.name) if focus else "none"
	var opened: bool = App.ui_open
	if h[1] is String:
		if not await _esc_chip_close(tree, name):
			return false
	else:
		await _esc_send(tree, h)
	await _esc_wait(tree, 4)
	var row_ok: bool = _esc_result(tree, name, opened, fname)
	ok = ok and row_ok
	_force_close(tree)
	await _esc_wait(tree, 2)
	return ok

static func _esc_wait(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.process_frame

static func _esc_result(tree: SceneTree, name: String, opened: bool, fname: String) -> bool:
	var closed: bool = not App.ui_open and not tree.paused
	var stuck: bool = Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("ui_accept")
	var row_ok: bool = opened and closed and fname != "none" and not stuck
	printerr("P6: esc_%s=%s opened=%s closed=%s stuck=%s focus=%s" % [name, row_ok, opened, closed, stuck, fname])
	return row_ok

static func _esc_chip_close(tree: SceneTree, name: String) -> bool:
	var chip: Control = _chip(tree, "ui_cancel")
	if chip == null:
		printerr("P6: esc_%s=false no_chip" % name)
		_force_close(tree)
		return false
	await _esc_chip_click(tree, chip)
	return true

static func _esc_chip_click(tree: SceneTree, chip: Control) -> void:
	var c: Vector2 = chip.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = c
	mm.global_position = c
	tree.root.push_input(mm, true)
	await tree.process_frame
	_click(c, true)
	await tree.process_frame
	_click(c, false)

static func _esc_send(tree: SceneTree, h: Array) -> void:
	var ev: InputEvent
	if h[1] == null:
		var a := InputEventAction.new()
		a.action = "ui_cancel"
		ev = a
	else:
		ev = (h[1] as InputEvent).duplicate()
	_send(ev, true)
	await tree.process_frame
	_send(ev, false)

static func _tap_accept(tree: SceneTree, ui: Variant, ok: bool) -> bool:
	for m2: Array in [["controls", func(): ui.open_controls()], ["flavor", func(): ui.open_flavor("Dumpster", "x")]]:
		(m2[1] as Callable).call()
		for i: int in 3:
			await tree.process_frame
		var chip2: Control = _chip(tree, "ui_accept")
		if chip2:
			var c2: Vector2 = chip2.get_global_rect().get_center()
			_click(c2, true)
			await tree.process_frame
			_click(c2, false)
			for i: int in 4:
				await tree.process_frame
		var tap_ok: bool = chip2 != null and not App.ui_open
		printerr("P6: tap_accept_%s=%s" % [m2[0], tap_ok])
		ok = ok and tap_ok
		_force_close(tree)
		await tree.process_frame
	return ok

static func _chip_tint(tree: SceneTree, ui: Variant, ok: bool) -> bool:
	ui.open_vendor()
	for i: int in 3:
		await tree.process_frame
	var tc: Control = _chip(tree, "ui_cancel")
	var tint_ok: bool = false
	if tc:
		tc.mouse_entered.emit()
		var hov: bool = tc.modulate == Tok.CHIP_HOVER
		tc.mouse_exited.emit()
		tint_ok = hov and tc.modulate == Tok.CHIP_REST and tc.focus_mode == Control.FOCUS_NONE
	printerr("P6: chip_tint_ok=" + str(tint_ok))
	ok = ok and tint_ok
	_force_close(tree)
	return ok

static func _recap_check(tree: SceneTree, ok: bool) -> bool:
	App.recap.play("death")
	for i: int in 3:
		await tree.process_frame
	var rb: Control = _chip(tree, "ui_cancel")
	var rc: Control = _chip(tree, "ui_accept")
	var cb: Button = App.recap.get("cont_btn") as Button
	# One Continue: the glyph sits on the button (touch-pressable), no separate Continue chip.
	var recap_ok: bool = rb == null and rc == null and cb != null and cb.get_meta("glyph", null) != null and cb.mouse_filter == Control.MOUSE_FILTER_STOP and cb.is_visible_in_tree()
	printerr("P6: recap_no_back=" + str(recap_ok))
	ok = ok and recap_ok
	App.recap.set("open", false)
	App.recap.set("draining", false)
	App.recap.visible = false
	_force_close(tree)
	for i: int in 3:
		await tree.process_frame
	return ok

## Every hub menu opener; each call reads the live camp scene (a deep press can replace it).
static func _menus(tree: SceneTree) -> Array:
	var ui: Callable = func() -> Variant: return tree.current_scene.get("ui")
	return [
		["crystal", func(): load("res://scripts/ui/crystal_ui.gd").open(_spot(tree.current_scene))],
		["inv", func(): ui.call().open_inventory()],
		["extract", func(): ui.call().open_extract("gate", null)],
		["shop", func(): ui.call().open_shop(null)],
		["vendor", func(): ui.call().open_vendor()],
		["controls", func(): ui.call().open_controls()],
		["flavor", func(): ui.call().open_flavor("Dumpster", "x")],
		["quest", func(): ui.call().open_quest()],
		["receptionist", func(): ui.call().open_receptionist()],
		["anvil", func(): ui.call().open_anvil()],
		["loadout", func(): ui.call().open_loadout()],
		["pause", func(): App.pause_menu.show_menu()],
	]

static func _spot(host: Node) -> Node:
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar crystal_cl := 1\n"
	s.reload()
	var n: Node3D = s.new()
	host.add_child(n)
	return n

## The press that closes a menu (a Back-chip click is also the attack mouse button; pad A on Leave) must
## not reach the world while it is still held: no attack or interact, then a fresh press works again.
static func _bleed(host: Node, tree: SceneTree, ui: Variant) -> bool:
	var p: Node = tree.get_first_node_in_group("player")
	var ok: bool = true
	for how: String in ["chip", "pad_a"]:
		await _bleed_wait_idle(tree, p)
		ui.open_flavor("Dumpster", "x")
		for i: int in 3:
			await tree.process_frame
		await _bleed_press(tree, host, how)
		var leak: bool = await _bleed_watch(tree, p, how)
		var closed: bool = not App.ui_open
		Input.action_release("attack")
		Input.action_release("interact")
		var up := InputEventJoypadButton.new()
		up.button_index = JOY_BUTTON_A
		_send(up, false)
		_click(Vector2.ZERO, false)
		for i: int in 3:
			await tree.process_frame
		var fresh: bool = await _bleed_fresh(tree)
		for i: int in 30:
			await tree.process_frame
		printerr("P6: bleed_%s closed=%s leak=%s fresh_ok=%s" % [how, closed, leak, fresh])
		ok = ok and closed and not leak and fresh
		_force_close(tree)
	return ok

static func _bleed_wait_idle(tree: SceneTree, p: Node) -> void:
	var w0: int = 0
	while int(p.get("atk_state")) != 0 and w0 < 240:
		await tree.process_frame
		w0 += 1

static func _bleed_press(tree: SceneTree, host: Node, how: String) -> void:
	if how == "chip":
		Input.action_press("attack")
		var c: Control = _chip(tree, "ui_cancel")
		var at: Vector2 = c.get_global_rect().get_center()
		_click(at, true)
	else:
		Input.action_press("interact")
		var a := InputEventJoypadButton.new()
		a.button_index = JOY_BUTTON_A
		_send(a, true)
		await tree.process_frame
		if App.ui_open:
			var f: Control = host.get_viewport().gui_get_focus_owner()
			if f is BaseButton:
				(f as BaseButton).pressed.emit()

static func _bleed_watch(tree: SceneTree, p: Node, how: String) -> bool:
	var leak: bool = false
	for i: int in 8:
		await tree.process_frame
		var w: Array = [App.pad_held("attack"), App.pad_held("interact"), App.pad_just("interact"), int(p.get("atk_state")), App.ui_open, i]
		if w[0] or w[1] or w[2] or w[3] != 0:
			leak = true
			printerr("P6: leak_%s %s" % [how, w])
	return leak

static func _bleed_fresh(tree: SceneTree) -> bool:
	Input.action_press("attack")
	await tree.process_frame
	var fresh: bool = App.pad_held("attack")
	Input.action_release("attack")
	return fresh

static func _send(ev: InputEvent, down: bool) -> void:
	if ev is InputEventKey:
		(ev as InputEventKey).pressed = down
	elif ev is InputEventJoypadButton:
		(ev as InputEventJoypadButton).pressed = down
	elif ev is InputEventAction:
		(ev as InputEventAction).pressed = down
	Input.parse_input_event(ev)

static func _click(pos: Vector2, down: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.position = pos
	mb.global_position = pos
	(Engine.get_main_loop() as SceneTree).root.push_input(mb, true)

static func _chip(tree: SceneTree, action: String) -> Control:
	for n: Node in tree.root.find_children(PromptView.BAR_NAME, "", true, false):
		# A closed menu still fading out (MenuFade ghost) is drawn but takes no input: its chips do not count.
		if not (n is Control) or not (n as Control).is_visible_in_tree() or not n.can_process():
			continue
		for c: Node in n.get_children():
			if c is Control and str(c.get_meta("prompt_action", "")) == action:
				return c as Control
	return null

static func _force_close(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group("crystal_ui"):
		n.call("close_ui")
	if App.pause_menu and bool(App.pause_menu.get("open")):
		App.pause_menu.close_ui()
	var ui: Node = tree.current_scene.get("ui") if tree.current_scene else null
	if ui and bool(ui.get("open")):
		ui.close_ui()
	if App.present and App.present.visible:
		App.present.hide_overlay()
	App.ui_open = false
	tree.paused = false

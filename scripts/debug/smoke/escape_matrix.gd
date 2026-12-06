extends Object

## Split from smoke_escape.gd: _esc_matrix, _esc_one, _esc_wait....

const PromptView := preload("res://scripts/ui/prompt_view.gd")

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

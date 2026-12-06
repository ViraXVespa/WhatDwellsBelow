extends Object

## Menu escape sweep (phase 6, camp). The deep press sweep runs first (smoke_deep.gd). Opens every hub menu, sends each bound Back event
## (ui_cancel and pause, key and pad), and asserts the menu closed, the tree unpaused and
## a focus owner existed while it was open. Then taps the footer Back chip (mouse/touch).
## Prints "P6: esc_<menu>_<how>=true|false" rows and "P6: escape_ok=".

const PromptView := preload("res://scripts/ui/prompt_view.gd")
const Tok: GDScript = preload("res://scripts/ui/ui_tokens.gd")
const Deep := preload("res://scripts/debug/smoke/smoke_deep.gd")

const Matrix := preload("res://scripts/debug/smoke/escape_matrix.gd")
static func run(host: Node) -> void:
	var tree: SceneTree = host.get_tree()
	var ok: bool = await Deep.run(tree, Matrix._menus(tree))
	host = tree.current_scene  # a deep press can leave the hub; the sweep goes on in the camp it came back to
	var ui: Variant = host.get("ui")
	ok = await Matrix._esc_matrix(host, tree, ok)
	ok = await _tap_accept(tree, ui, ok)
	ok = await _chip_tint(tree, ui, ok)
	ok = await _recap_check(tree, ok)
	var bleed_ok: bool = await _bleed(host, tree, ui)
	printerr("P6: no_bleed_ok=" + str(bleed_ok))
	ok = ok and bleed_ok
	printerr("P6: escape_ok=" + str(ok))
	assert(ok)

static func _tap_accept(tree: SceneTree, ui: Variant, ok: bool) -> bool:
	for m2: Array in [["controls", func(): ui.open_controls()], ["flavor", func(): ui.open_flavor("Dumpster", "x")]]:
		(m2[1] as Callable).call()
		for i: int in 3:
			await tree.process_frame
		var chip2: Control = Matrix._chip(tree, "ui_accept")
		if chip2:
			var c2: Vector2 = chip2.get_global_rect().get_center()
			Matrix._click(c2, true)
			await tree.process_frame
			Matrix._click(c2, false)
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
	var tc: Control = Matrix._chip(tree, "ui_cancel")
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
	var rb: Control = Matrix._chip(tree, "ui_cancel")
	var rc: Control = Matrix._chip(tree, "ui_accept")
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
		Matrix._click(Vector2.ZERO, false)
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
		var c: Control = Matrix._chip(tree, "ui_cancel")
		var at: Vector2 = c.get_global_rect().get_center()
		Matrix._click(at, true)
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
	Matrix._send(ev, down)

static func _force_close(tree: SceneTree) -> void:
	Matrix._force_close(tree)

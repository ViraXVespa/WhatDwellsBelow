extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const Act := preload("res://scripts/ui/gear_board/board_act.gd")
const Build := preload("res://scripts/ui/gear_board/board_build.gd")
const HostBuild := preload("res://scripts/ui/gear_board/host_build.gd")
const Sync := preload("res://scripts/ui/gear_board/host_sync.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _watch_hover(ui: CanvasLayer, b: Control, key: String) -> void:
	b.mouse_entered.connect(func():
		if bool(ui.get("gear_sub")):
			return
		load("res://scripts/ui/gear_board.gd")._flag(ui, "gear_hover", true)
		load("res://scripts/ui/gear_board.gd")._arm_tip(ui)
		ui.inv_sel = key
		Sync.refresh(ui)
	)
	b.mouse_exited.connect(func():
		if bool(ui.get("gear_sub")):
			return
		load("res://scripts/ui/gear_board.gd")._flag(ui, "gear_hover", false)
		var tree := ui.get_tree()
		if tree == null:
			return
		tree.process_frame.connect(func():
			if not is_instance_valid(ui):
				return
			if bool(ui.get("gear_sub")):
				return
			if load("res://scripts/ui/gear_board.gd")._on(ui, "gear_hover"):
				return
			load("res://scripts/ui/gear_board.gd").hide_tip(ui)
		, CONNECT_ONE_SHOT)
	)

static func build(ui: CanvasLayer, mode: String) -> void:
	HostBuild.build(ui, mode)

static func slot_btn(ui: CanvasLayer, slot: String) -> Button:
	return Sync.slot_btn(ui, slot)

static func bag_grid(ui: CanvasLayer) -> void:
	var column: Node = ui.box
	if ui.has_meta("journal_column") and ui.get_meta("journal_column") is Node:
		column = ui.get_meta("journal_column")
	column.add_child(ThemeS.lab(LocS.translate("board_host.bag"), 20, ThemeS.INK))
	var grid := GridContainer.new()
	grid.columns = 7
	var gap: int = 6 if ui.has_meta("journal_sheet") else 8
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	var cap: int = maxi(int(App.bal.bag_cap), App.prog.bag.size())
	if str(ui.get("gear_mode")) == "extract":
		cap = maxi(7, App.prog.bag.size())
	for i: int in cap:
		var it: Dictionary = {}
		if i < App.prog.bag.size() and App.prog.bag[i] is Dictionary:
			it = App.prog.bag[i]
		grid.add_child(bag_cell(ui, it))
	column.add_child(grid)

static func bag_cell(ui: CanvasLayer, it: Dictionary) -> Button:
	var b := Build.build_bag_cell(ui, it)
	if not it.is_empty():
		var key := "bag:" + str(int(it.uid))
		b.set_meta("inv_key", key)
		_watch_hover(ui, b, key)
		b.pressed.connect(func():
			if bool(ui.get("gear_sub")):
				return
			ui.inv_sel = key
			load("res://scripts/ui/gear_board.gd")._arm_tip(ui)
			Sync.refresh(ui)
			if str(ui.get("gear_mode")) == "extract":
				ui.call("inv_send_bag", it)
			else:
				Act.bag_primary(ui)
		)
		b.focus_entered.connect(func():
			if load("res://scripts/ui/gear_board.gd")._on(ui, "gear_sub"):
				return
			ui.inv_sel = key
			if load("res://scripts/ui/gear_board.gd")._on(ui, "gear_booting"):
				return
			load("res://scripts/ui/gear_board.gd")._arm_tip(ui)
			Sync.refresh(ui)
		)
	return b

## First live control under root carrying inv_key, else null.
static func _find_in(root: Node, type: String, key: String) -> Control:
	for n: Node in root.find_children("*", type, true, false):
		if n.is_queued_for_deletion():
			continue
		if str(n.get_meta("inv_key", "")) == key:
			return n as Control
	return null

static func find_sel(ui: CanvasLayer) -> Control:
	if str(ui.inv_sel) == "":
		return null
	var sub: Node = ui.get_node_or_null("gear_sub_panel")
	if sub and not sub.is_queued_for_deletion():
		var hit: Control = _find_in(sub, "Button", str(ui.inv_sel))
		if hit:
			return hit
	if ui.box:
		return _find_in(ui.box, "Control", str(ui.inv_sel))
	return null

static func refresh(ui: CanvasLayer) -> void:
	Sync.refresh(ui)

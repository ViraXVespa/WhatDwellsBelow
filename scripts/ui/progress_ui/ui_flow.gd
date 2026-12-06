extends Object

const Dbg := preload("res://scripts/app/dbg.gd")
const ThemeS := preload("res://scripts/ui/theme.gd")
const Board := preload("res://scripts/ui/gear_board.gd")
const MenuPad := preload("res://scripts/ui/menu_pad.gd")
const Confirm := preload("res://scripts/ui/confirm_dlg.gd")
const UiSession := preload("res://scripts/ui/ui_session.gd")
const Plate := preload("res://scripts/ui/plate_chrome.gd")
const FrameSet: GDScript = preload("res://scripts/ui/progress_ui/frame_set.gd")
const ScrollBox: GDScript = preload("res://scripts/ui/scroll_box.gd")
const DumpsterFrame: GDScript = preload("res://scripts/ui/progress_ui/dumpster_frame.gd")
const ScrollCue: GDScript = preload("res://scripts/ui/scroll_cue.gd")
const Reception := preload("res://scripts/ui/progress_ui/receptionist.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _ready(host: CanvasLayer) -> void:
	host.layer = 45
	host.visible = false
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	Plate.overlay(host, Vector2(360, 80), Vector2(1200, 920), "plate", "plate_edge")
	var scroll := ScrollContainer.new()
	scroll.name = "plate_scroll"
	scroll.position = Vector2(384, 104)
	scroll.size = Vector2(1152, 832)
	host.add_child(scroll)
	FrameSet.mount(host)
	host.box = VBoxContainer.new()
	host.box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.box.add_theme_constant_override("separation", 8)
	scroll.add_child(host.box)
	ScrollCue.attach(scroll)
	ScrollBox.make_tip(host)

static func close_ui(host: CanvasLayer) -> void:
	Dbg.hitch("ui_close_" + str(host.mode))
	if host.mode == "extract" and host.extract_mailed and host.extract_spot and is_instance_valid(host.extract_spot) and host.extract_spot.has_method("mark_spent"):
		host.extract_spot.mark_spent()
	host.extract_spot = null
	host.extract_mailed = false
	host._drop_sub()
	host.open = false
	FrameSet.UiText.cap = 0.0
	host.visible = false
	Confirm.close(host)
	host.anvil_item = {}
	host.anvil_src = ""
	host.gear_hover = false
	if host.gear_tip_host:
		host.gear_tip_host.visible = false
	UiSession.close(host)
	var p := host.get_tree().get_first_node_in_group("player")
	if p:
		p.set("interact_lock", 0.25)
	App.swallow_close_pad()
	App.wake_web_pad()

## Grab focus on a control that is alive, in the tree and focusable; false when there is nothing to grab.
static func _grab_if_focusable(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or c.is_queued_for_deletion():
		return false
	if c.focus_mode == Control.FOCUS_NONE:
		return false
	c.grab_focus()
	return true

static func _focus(host: CanvasLayer) -> void:
	if host._sub_up():
		return
	if host.mode == "loadout" or host.mode == "inv" or host.mode == "anvil":
		if _grab_if_focusable(Board.find_sel(host)):
			return
	_grab_if_focusable(host.focus_btn)

static func open_anvil(host: CanvasLayer) -> void:
	host.mode = "anvil"
	host.anvil_item = {}
	host.anvil_src = ""
	host.anvil_tab = "analyze"
	host.inv_sel = "slot:weapon"
	host._drop_sub()
	host.forge_type = ""
	host.forge_rarity = "green"
	host.forge_ilvl = 1
	host.forge_qty = 1
	host.forge_locks = PackedStringArray()
	host._rebuild_anvil()
	host._show()

static func open_loadout(host: CanvasLayer) -> void:
	host.mode = "loadout"
	host.inv_sel = "slot:weapon"
	host._drop_sub()
	host.loadout_floor = App.prog.start_floor
	host.loadout_tool = App.prog.tool_type
	host.loadout_wpn = str(App.prog.slots.weapon.get("weapon", "great_axe")) if not App.prog.slots.weapon.is_empty() else "great_axe"
	host._rebuild_loadout()
	host._show()

static func open_flavor(host: CanvasLayer, title: String, body: String) -> void:
	host.mode = "flavor"
	host._drop_sub()
	host._clear()
	DumpsterFrame.prepare(host, title, body)
	host.focus_btn = ThemeS.btn(LocS.translate("common.leave"), func(): host.close_ui())
	DumpsterFrame.dress(host.focus_btn)
	host.box.add_child(host.focus_btn)
	host._show()

static func _process(host: CanvasLayer, delta: float) -> void:
	if not host.open and host.forge_t <= 0.0:
		return
	if host.open:
		MenuPad.web_back()
	if host.open and host._gear_busy():
		Board.tick_x(host, delta)
	if host.forge_t <= 0.0:
		return
	host.forge_t = maxf(0.0, host.forge_t - delta)
	if host.status:
		var done: int = maxi(0, host.forge_need - host.forge_left) + 1
		host.status.text = LocS.translate("ui_flow.forging_of_s") % [mini(done, maxi(1, host.forge_need)), maxi(1, host.forge_need), host.forge_t]
	if host.forge_t > 0.0:
		if host.gear_sub:
			Board.forge_refresh_bar(host)
		return
	Board.forge_finish(host)
static func _input(host: CanvasLayer, event: InputEvent) -> void:
	if not host.open or not host._gear_busy():
		return
	if event is InputEventMouse or event is InputEventMouseButton:
		return
	if host.mode == "anvil":
		var td := MenuPad.tab_delta(event)
		if td != 0:
			Board.anvil_cycle_tab(host, td)
			host.get_viewport().set_input_as_handled()
			return
	if Board.handle_event(host, event):
		host.get_viewport().set_input_as_handled()

static func _unhandled_anvil_tab(host: CanvasLayer, event: InputEvent) -> bool:
	if host.mode != "anvil":
		return false
	var td := MenuPad.tab_delta(event)
	if td == 0:
		return false
	Board.anvil_cycle_tab(host, td)
	host.get_viewport().set_input_as_handled()
	return true

static func _cancel_sub(host: CanvasLayer) -> void:
	if host._sub_up() and not Board.swallowing():
		if host.forge_phase == "work":
			Board.forge_cancel(host)
		elif host.forge_phase == "pick":
			Board.forge_keep_old(host)
		else:
			Board.close_sub(host)

static func _unhandled_cancel(host: CanvasLayer, event: InputEvent) -> void:
	if host._sub_up() or Board.swallowing():
		_cancel_sub(host)
		host.get_viewport().set_input_as_handled()
		return
	if Confirm.is_open(host):
		Confirm.close(host)
		App.sfx("ui_cancel")
	elif host.forge_t > 0.0:
		Board.forge_cancel(host)
		App.sfx("ui_cancel")
		host._st(LocS.translate("common.forge_cancelled_materials_stay_s"))
	else:
		App.sfx("ui_cancel")
		if (str(host.mode) == "receptionist" or str(host.mode) == "guide") and Reception.back(host):
			pass
		else:
			host.close_ui()
	host.get_viewport().set_input_as_handled()

static func _unhandled_tail(host: CanvasLayer, event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_unhandled_cancel(host, event)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		host.get_viewport().set_input_as_handled()

static func _unhandled_input(host: CanvasLayer, event: InputEvent) -> void:
	if not host.open:
		return
	if event is InputEventMouse or event is InputEventMouseButton:
		return
	if _unhandled_anvil_tab(host, event):
		return
	if host._gear_busy() and Board.handle_event(host, event):
		host.get_viewport().set_input_as_handled()
		return
	_unhandled_tail(host, event)

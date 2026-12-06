extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const WipeChildren := preload("res://scripts/ui/wipe_children.gd")
const T := preload("res://scripts/data/tunables.gd")
const Board := preload("res://scripts/ui/gear_board.gd")
const Util := preload("res://scripts/ui/pause_menu/menu_util.gd")
const TipHover := preload("res://scripts/ui/tip_hover.gd")
const Pad := preload("res://scripts/ui/menu_pad.gd")
const PromptView := preload("res://scripts/ui/prompt_view.gd")
const UiSession := preload("res://scripts/ui/ui_session.gd")
const UiText := preload("res://scripts/ui/ui_text.gd")
const Disp := preload("res://scripts/display_mode.gd")
const Confirm := preload("res://scripts/ui/confirm_dlg.gd")
const Split := preload("res://scripts/ui/split_menu.gd")
const Journal: GDScript = preload("res://scripts/ui/pause_menu/journal_page.gd")

static func toggle(host: CanvasLayer) -> void:
	if host.open:
		host.close_ui()
	else:
		host.show_menu()

static func show_menu(host: CanvasLayer) -> void:
	host.open = true
	host.visible = true
	UiSession.open(host)
	host.tab = host.TAB_SETTINGS
	host.sys_page = "main"
	host.pending = false
	host.pending_id = ""
	host.rebind_action = ""
	host.inv_sel = "slot:weapon"
	host.gear_mode = "inv"
	host.gear_sub = false
	host.gear_sub_slot = ""
	host.gear_hover = false
	host.set_meta("gear_tip_restore", false)
	TipHover.hide(host)
	Board.hide_tip(host)
	Board._flag(host, "gear_hover", false)
	Board._flag(host, "gear_tip_ready", false)
	host._rebuild()

static func show_inventory(host: CanvasLayer) -> void:
	show_tab(host, host.TAB_INV)

static func show_tab(host: CanvasLayer, id: String) -> void:
	tab_index(host, id)
	if not host.open:
		host.show_menu()
	if host.tab != id:
		host.tab = id
		host.sys_page = "main"
		host._rebuild()

## Position of a tab id in host.TABS. An unknown id is a bug: it fails loudly.
static func tab_index(host: CanvasLayer, id: String) -> int:
	for i: int in host.TABS.size():
		if str(host.TABS[i][0]) == id:
			return i
	assert(false, "pause menu: unknown tab id " + id)
	push_error("pause menu: unknown tab id " + id)
	return 0

## quiet: the hub load warm closes it without the save and input swallow a player close does.
static func close_ui(host: CanvasLayer, quiet: bool = false) -> void:
	host.open = false
	host.visible = false
	host.pending = false
	host.pending_id = ""
	host.rebind_action = ""
	host.sys_page = "main"
	host.gear_sub = false
	host.gear_sub_slot = ""
	host.gear_hover = false
	host.set_meta("gear_tip_restore", false)
	Confirm.close(host)
	var old: Node = host.get_node_or_null("gear_sub_panel")
	if old:
		old.queue_free()
	if host.gear_tip_host:
		host.gear_tip_host.visible = false
	TipHover.hide(host)
	Board.hide_tip(host)
	Board._flag(host, "gear_hover", false)
	Board._flag(host, "gear_tip_ready", false)
	UiSession.close(host)
	if quiet:
		return
	App.save_now()
	App.swallow_close_pad()
	App.wake_web_pad()
	Disp.consume_web_esc()

static func _wipe(_host: CanvasLayer, n: Node) -> void:
	WipeChildren.wipe(n)

static func _store_tip_restore(host: CanvasLayer) -> void:
	var tip: Control = host.gear_tip_host
	host.set_meta("gear_tip_restore", tip != null and tip.visible)

static func _rebuild_reset(host: CanvasLayer) -> void:
	TipHover.hide(host)
	Board.hide_tip(host)
	Board._flag(host, "gear_hover", false)
	Board._flag(host, "gear_tip_ready", false)
	host.gear_sub = false
	host.gear_sub_slot = ""
	var old: Node = host.get_node_or_null("gear_sub_panel")
	if old:
		old.queue_free()
	host._wipe(host.tabs)
	host._wipe(host.box)
	host.focus_btn = null
	host.status = null
	host.inv_detail = null
	host.inv_btn_use = null
	host.inv_btn_equip = null
	host.inv_btn_unequip = null
	host.inv_btn_drop = null
	host.gear_tip = null
	host.gear_stats = null
	host.gear_stats_title = null
	host.gear_page_left = null
	host.gear_page_right = null

static func _rebuild_tab_add(host: CanvasLayer, b: Button, journal: bool, active: bool, last: bool) -> void:
	if journal and not active:
		var hold: MarginContainer = MarginContainer.new()
		hold.size_flags_vertical = Control.SIZE_SHRINK_END
		hold.add_theme_constant_override("margin_bottom", 10)
		hold.add_child(b)
		host.tabs.add_child(hold)
	else:
		host.tabs.add_child(b)
	if journal and not last:
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(10, 1)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.tabs.add_child(gap)

static func _rebuild_tabs(host: CanvasLayer, journal_tabs: bool, count: int, cur: int) -> void:
	for i: int in count:
		var id: String = str(host.TABS[i][0])
		var b: Button = ThemeS.btn(str(host.TABS[i][1]), func():
			if host.tab == host.TAB_INV and id != host.TAB_INV:
				host._store_tip_restore()
			host.tab = id
			host.sys_page = "main"
			host._rebuild()
		)
		var journal: bool = journal_tabs
		var tall: float = 52.0 if i == cur else 38.0
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if journal else Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = UiText.min_size(112.0 if journal else 160.0, tall if journal else 44.0)
		if journal:
			ThemeS.paint_bookmark(b, i == cur)
		else:
			ThemeS.paint_tab(b, i == cur)
		_rebuild_tab_add(host, b, journal, i == cur, i == count - 1)

static func _rebuild_scroll(host: CanvasLayer, cur: int) -> void:
	if not host.tab_scroll:
		return
	var seen: int = 0
	for child: Node in host.tabs.get_children():
		var btn: Button = child as Button
		if child is MarginContainer and child.get_child_count() > 0:
			btn = child.get_child(0) as Button
		if btn == null:
			continue
		if seen == cur:
			host.tab_scroll.ensure_control_visible(btn)
			break
		seen += 1

static func _rebuild(host: CanvasLayer) -> void:
	_rebuild_reset(host)
	var journal_tabs: bool = host.has_meta("journal_sheet")
	if journal_tabs:
		host.tabs.alignment = BoxContainer.ALIGNMENT_BEGIN
	var count: int = host.TABS.size()
	var cur: int = tab_index(host, host.tab)
	_rebuild_tabs(host, journal_tabs, count, cur)
	PromptView.fill(host.tab_left, [{"action": "tab_left"}], 16, ThemeS.INK_SOFT)
	PromptView.fill(host.tab_right, [{"action": "tab_right"}], 16, ThemeS.INK_SOFT)
	host.call(str(host.TABS[cur][2]))
	host._paint_menu_hint()
	_paint_page(host)
	host.call_deferred("_focus")
	_rebuild_scroll(host, cur)

static func _paint_page(host: CanvasLayer) -> void:
	var page: Node = host.get_node_or_null("journal_page")
	if page is CanvasItem:
		(page as CanvasItem).visible = true
		if page.has_method("set_layout"):
			var share: float = Journal.EVEN_LEFT
			if host.tab == host.TAB_SETTINGS:
				share = Journal.SETTINGS_LEFT
			elif host.tab != host.TAB_INV and host.tab != host.TAB_QUEST:
				share = Journal.SKILLS_LEFT
			page.call("set_layout", Journal.KIND_TWO, share)
	var edge: Node = host.get_node_or_null("menu_edge")
	if edge is CanvasItem:
		(edge as CanvasItem).visible = false

static func _paint_menu_hint(host: CanvasLayer) -> void:
	if host.tab == host.TAB_INV:
		return
	PromptView.footer(host)

static func _cycle_tab(host: CanvasLayer, dir: int) -> void:
	if host.tab == host.TAB_INV:
		host._store_tip_restore()
	host.tab = str(host.TABS[posmod(tab_index(host, host.tab) + dir, host.TABS.size())][0])
	host.sys_page = "main"
	host.pending = false
	host.pending_id = ""
	host.rebind_action = ""
	host._rebuild()

static func _focus_inv(host: CanvasLayer) -> bool:
	if host.tab != host.TAB_INV:
		return false
	var hit: Control = host._inv_find_sel()
	if hit and not hit.is_queued_for_deletion():
		hit.grab_focus()
		Board._flag(host, "gear_booting", false)
		if bool(host.get_meta("gear_tip_restore", false)):
			Board._arm_tip(host)
		else:
			Board.hide_tip(host)
			Board._flag(host, "gear_tip_ready", false)
		Board.refresh(host)
		return true
	return false

static func _focus_btn(host: CanvasLayer) -> bool:
	if host.focus_btn and not host.focus_btn.is_queued_for_deletion() and not host.tabs.is_ancestor_of(host.focus_btn):
		host.focus_btn.grab_focus()
		return true
	return false

static func _focus_first_control(host: CanvasLayer) -> bool:
	for n: Node in host.box.find_children("*", "Control", true, false):
		if n.is_queued_for_deletion():
			continue
		if n is BaseButton or n is Range:
			var c: Control = n as Control
			if c.focus_mode == Control.FOCUS_NONE:
				continue
			if n is BaseButton and (n as BaseButton).disabled:
				continue
			c.grab_focus()
			return true
	return false

static func _focus_any_button(host: CanvasLayer) -> void:
	for n: Node in host.find_children("*", "Button", true, false):
		if n.is_queued_for_deletion():
			continue
		(n as Button).grab_focus()
		return

static func _focus(host: CanvasLayer) -> void:
	if _focus_inv(host):
		return
	if _focus_btn(host):
		return
	if _focus_first_control(host):
		return
	if host.focus_btn and not host.focus_btn.is_queued_for_deletion():
		host.focus_btn.grab_focus()
		return
	_focus_any_button(host)

static func _back(host: CanvasLayer) -> void:
	if Confirm.is_open(host):
		Confirm.close(host)
		return
	if host.gear_sub:
		Board.close_sub(host)
		return
	if host.tab == host.TAB_SETTINGS:
		var sh: Node = host._settings_host()
		if sh and Split.back(sh):
			return
	host.close_ui()

static func _process(host: CanvasLayer, delta: float) -> void:
	if host.open and Disp.consume_web_esc():
		if Pad.capture_lock:
			Disp.send_esc()
		else:
			host._back()
	if host.open and host.tab == host.TAB_INV:
		Board.tick_x(host, delta)

static func _input(host: CanvasLayer, event: InputEvent) -> void:
	if not host.open:
		return
	if Confirm.is_open(host):
		if Pad.is_back(event):
			Confirm.close(host)
			host.get_viewport().set_input_as_handled()
		return
	if Pad.typing(host.get_viewport(), event):
		return
	var td := Pad.tab_delta(event)
	if td != 0:
		host._cycle_tab(td)
		host.get_viewport().set_input_as_handled()
		return
	if Pad.is_back(event):
		host._back()
		host.get_viewport().set_input_as_handled()
		return

static func _unhandled_input(host: CanvasLayer, event: InputEvent) -> void:
	if not host.open:
		return
	if host.tab == host.TAB_INV:
		if Board.input_tick(host, event):
			host.get_viewport().set_input_as_handled()
			return

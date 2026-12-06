extends Control

const ThemeS := preload("res://scripts/ui/theme.gd")
const Split := preload("res://scripts/ui/split_menu.gd")
const View := preload("res://scripts/ui/split_menu/split_menu_view.gd")
const Confirm := preload("res://scripts/ui/confirm_dlg.gd")
const BindsPage := preload("res://scripts/ui/binds_page.gd")
const MenuPad := preload("res://scripts/ui/menu_pad.gd")
const Pages := preload("res://scripts/ui/pause_settings/settings_pages.gd")
const PageUi := preload("res://scripts/ui/pause_settings/page_ui.gd")
const PageGameplay := preload("res://scripts/ui/pause_settings/page_gameplay.gd")
const Disp := preload("res://scripts/display_mode.gd")
const PromptView := preload("res://scripts/ui/prompt_view.gd")
const Prompts := preload("res://scripts/input/prompts.gd")
const Journal := preload("res://scripts/ui/pause_menu/journal_page.gd")
const Report := preload("res://scripts/ui/pause_settings/report_page.gd")

var pause: CanvasLayer
var open := true
var selected := 0
var col := "list"
var split_page := "gameplay"
var bind_pool := "kb"
var list_box: VBoxContainer
var info_box: VBoxContainer
var list_btns: Array = []
var info_btns: Array = []
var back_btn: Button
var status: Label
var bind_note := ""
var _list_root: Control
var _info_root: Control
var _list_rule: ColorRect
var _info_rule: ColorRect
var _chevron: Label
var _path: Label

static func build(ui: CanvasLayer) -> void:
	var host: Control = new()
	host.name = "settings_host"
	host.pause = ui
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body_h: float = 800.0
	var span: float = 1752.0
	if ui.scroll:
		ui.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		if ui.scroll.size.y > 1.0:
			body_h = ui.scroll.size.y
		if ui.scroll.size.x > 10.0:
			span = ui.scroll.size.x
	host.custom_minimum_size = Vector2(span, body_h)
	host.size = Vector2(span, body_h)
	ui.box.add_child(host)
	host._setup()

func _setup() -> void:
	open = true
	col = "list"
	selected = 0
	split_page = "gameplay"
	View.setup_embed(self, self)
	Split.rebuild(self)
	_fit_journal_columns()
	_sync_leaf()

func split_rows() -> Array:
	var out: Array = [
		{"id": "gameplay", "label": tr("pause_settings.gameplay"), "kind": "page"},
		{"id": "audio", "label": tr("pause_settings.audio"), "kind": "page"},
		{"id": "graphics", "label": tr("pause_settings.graphics"), "kind": "page"},
		{"id": "ui", "label": tr("pause_settings.ui"), "kind": "page"},
		{"id": "controls", "label": tr("pause_settings.controls"), "kind": "page"},
		{"id": "report", "label": tr("pause_settings.report_bug"), "kind": "page"},
		{"id": "patreon", "label": tr("pause_settings.patreon"), "kind": "leaf"},
	]
	if App.in_dungeon:
		out.append({"id": "leave", "label": tr("pause_settings.dispel"), "kind": "leaf", "role": "danger"})
	else:
		out.append({"id": "leave", "label": tr("common.main_menu"), "kind": "leaf", "role": "danger"})
	if not Disp.is_xbox():
		out.append({"id": "quit", "label": tr("pause_settings.quit"), "kind": "leaf", "role": "danger"})
	return out

func split_back_label() -> String:
	return ""

func split_path_text() -> String:
	return ""

func split_hint() -> void:
	if pause == null:
		return
	var extra: Array = []
	if MenuPad.capture_lock:
		extra.append({"text": Prompts.fmt(tr("binds_page.capture_hint")), "gap": true})
		extra.append({"action": "ui_accept", "hide": true})
		extra.append({"action": "ui_cancel", "hide": true})
	elif col == "list":
		var row: Dictionary = Split.current(self)
		if Split.is_leaf(row):
			extra.append({"action": "ui_accept", "verb": "select", "gap": true})
		else:
			extra.append({"action": "ui_accept", "verb": "open", "gap": true})
		extra.append({"action": "ui_cancel", "verb": "close"})
	else:
		extra.append({"action": "ui_cancel", "verb": "back"})
	if bind_note != "" and str(Split.current(self).get("id", "")) == "controls":
		extra.insert(0, {"text": bind_note})
	PromptView.footer(pause, extra)

func split_close() -> void:
	if pause and pause.has_method("close_ui"):
		pause.close_ui()

func split_activate_leaf(id: String) -> void:
	match id:
		"patreon":
			OS.shell_open(App.T.PATREON_URL)
		"leave":
			if App.in_dungeon:
				Confirm.open(pause, tr("pause_settings.dispel_avatar"), tr("pause_settings.end_this_run_and_return"), func() -> void:
					pause.close_ui()
					App.end_run("dispel")
				, Callable(), "danger")
			else:
				Confirm.open(pause, tr("common.main_menu"), tr("pause_settings.return_to_the_title_screen"), func() -> void:
					pause.close_ui()
					App.go_title()
				, Callable(), "danger")
		"quit":
			Disp.request_quit()

func split_build_page(id: String) -> void:
	View.clear_page(self)
	if not _build_page(id):
		_leaf_page(id)
	View.wire_vert(info_btns)
	View.path_text(self)
	_sync_leaf()
	View.tune_host(self)

func _build_page(id: String) -> bool:
	match id:
		"gameplay":
			PageGameplay.page_gameplay(self)
		"audio":
			Pages.page_audio(self)
		"graphics":
			Pages.page_graphics(self)
		"ui":
			PageUi.page_ui(self)
		"controls":
			BindsPage.build(self)
		"report":
			Report.build(self)
		_:
			return false
	return true

func _leaf_page(id: String) -> void:
	match id:
		"patreon":
			_leaf_copy(tr("pause_settings.support_development_on_patreon_o"))
		"leave":
			if App.in_dungeon:
				_leaf_copy(tr("pause_settings.end_this_run_and_return_2"))
			else:
				_leaf_copy(tr("pause_settings.return_to_the_title_screen_2"))
		"quit":
			_leaf_copy(tr("pause_settings.close_the_game"))
		_:
			pass

func _fit_journal_columns() -> void:
	var span: float = size.x
	if pause and pause.scroll and pause.scroll.size.x > 10.0:
		span = pause.scroll.size.x
	if span < 10.0:
		return
	var cols: Array = Journal.pair(span, Journal.SETTINGS_LEFT)
	var left_box: Rect2 = cols[0]
	var right_box: Rect2 = cols[1]
	var list_end: float = left_box.size.x - 16.0
	var info_x: float = right_box.position.x + 16.0
	var info_end: float = right_box.position.x + right_box.size.x - 10.0
	_span_col(_list_root, 0.0, list_end, 8.0, 0.0)
	_span_col(_list_rule, 0.0, list_end, 0.0, 6.0)
	_span_col(_info_root, info_x, info_end, 8.0, 0.0)
	_span_col(_info_rule, info_x, info_end, 0.0, 6.0)
	if _chevron:
		_chevron.anchor_left = 0.0
		_chevron.anchor_right = 0.0
		_chevron.anchor_bottom = 0.0
		_chevron.offset_left = list_end - 28.0
		_chevron.offset_right = list_end - 4.0

func _span_col(node: Control, x0: float, x1: float, top: float, band_h: float) -> void:
	if node == null:
		return
	node.anchor_left = 0.0
	node.anchor_right = 0.0
	node.anchor_top = 0.0
	node.offset_left = x0
	node.offset_right = x1
	node.offset_top = top
	if band_h > 0.0:
		node.anchor_bottom = 0.0
		node.offset_bottom = top + band_h
	else:
		node.anchor_bottom = 1.0
		node.offset_bottom = -88.0

func _leaf_copy(text: String) -> void:
	var lab: Label = ThemeS.lab(text, 26, ThemeS.INK)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.custom_minimum_size = Vector2(520, 80)
	info_box.add_child(lab)

func _sync_leaf() -> void:
	if _chevron:
		_chevron.visible = Split.is_page(Split.current(self))

func _on_list_pressed(i: int) -> void:
	Split.list_pressed(self, i)
	_sync_leaf()

func _on_list_focus(i: int) -> void:
	if col == "detail":
		return
	Split.preview(self, i)
	var row: Dictionary = Split.row_at(self, i)
	if Split.is_leaf(row):
		split_build_page(str(row.get("id", "")))
	_sync_leaf()

func _on_list_hover(i: int) -> void:
	if col == "detail":
		return
	_on_list_focus(i)

func _focus_col() -> void:
	View.focus_col(self)
	_sync_leaf()

func _place_chevron() -> void:
	View.place_chevron(self)
	_sync_leaf()

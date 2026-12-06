extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const Rows := preload("res://scripts/ui/split_menu/split_rows.gd")
const Chrome := preload("res://scripts/ui/split_menu/chrome.gd")
const Tok: GDScript = preload("res://scripts/ui/ui_tokens.gd")

const Focus := preload("res://scripts/ui/split_menu/view_focus.gd")
const COL_LIVE := Color(1, 1, 1, 1)
const COL_DIM := Color(0.55, 0.52, 0.48, 1)
const RULE_ON: Color = Tok.RULE
const RULE_OFF: Color = Color(Tok.RULE, 0.35)
const GOLD: Color = Tok.INK

static func setup_overlay(host: Node, title_text: String, hint_text: String) -> void:
	if not Focus._live(host):
		return
	Chrome.setup_overlay(host, title_text, hint_text)

static func setup_embed(host: Node, parent: Control) -> void:
	if not Focus._live(host):
		return
	Chrome.setup_embed(host, parent)

static func _col_scroll(host: Node, key: String) -> ScrollContainer:
	if not Focus._live(host):
		return null
	if host.has_meta(key):
		var n: Variant = host.get_meta(key)
		if n is ScrollContainer:
			return n as ScrollContainer
	return null

static func tune_scroll(sc: ScrollContainer) -> void:
	if sc == null or not is_instance_valid(sc):
		return
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = true
	ThemeS.BtnSkin.watch(sc, "scroll")

## Next-frame tune holds the host weakly: a page wiped in the same frame (pause tab switch) is skipped instead of
## calling a lambda whose captured host was freed.
static func _tune_next_frame(host: Node) -> void:
	var held: WeakRef = weakref(host)
	host.get_tree().process_frame.connect(func() -> void:
		var h: Node = held.get_ref() as Node
		if h != null:
			tune_host(h)
	, CONNECT_ONE_SHOT)

static func tune_host(host: Node) -> void:
	if not Focus._live(host):
		return
	tune_scroll(_col_scroll(host, "_list_scroll"))
	tune_scroll(_col_scroll(host, "_info_scroll"))
	fit_list(host)

static func _list_rows(host: Node) -> Array[Button]:
	var rows: Array[Button] = []
	for c: Node in host.list_box.get_children():
		if c is Button and not c.is_queued_for_deletion():
			rows.append(c as Button)
	return rows

## Pack the rows into the pane: tighter gap and shorter rows when the natural height overruns, never under
## the text plus a margin.
static func _pack_rows(host: Node, rows: Array[Button], avail: float) -> void:
	var n: float = float(rows.size())
	var natural: float = ThemeS.UiText.min_size(0.0, 44.0).y
	var sep: int = 10
	if natural * n + 10.0 * (n - 1.0) > avail:
		sep = 4
	var h: float = minf(natural, floorf((avail - float(sep) * (n - 1.0)) / n))
	for b: Button in rows:
		h = maxf(h, float(b.get_theme_font_size("font_size")) + 12.0)
	host.list_box.add_theme_constant_override("separation", sep)
	for b: Button in rows:
		b.custom_minimum_size.y = h

## Every list row stays on screen: when the rows at their usual height (ThemeS.btn, which grows with the text scale
## on a phone) overrun the list pane, they pack (tighter gap, shorter rows, never under the text plus a margin).
static func fit_list(host: Node) -> void:
	var sc: ScrollContainer = _col_scroll(host, "_list_scroll")
	if sc == null or sc.size.y < 40.0 or host.list_box == null:
		return
	var rows: Array[Button] = _list_rows(host)
	if rows.is_empty():
		return
	_pack_rows(host, rows, sc.size.y)

static func rebuild_list(host: Node) -> void:
	if not Focus._live(host) or host.list_box == null:
		return
	for c: Node in host.list_box.get_children():
		c.queue_free()
	host.list_btns.clear()
	host.back_btn = null
	var list: Array = Rows.rows(host)
	var n: int = list.size()
	for i: int in n:
		var row: Dictionary = Rows.row_at(host, i)
		var ii: int = i
		var role: String = str(row.get("role", "secondary"))
		var b: Button = ThemeS.btn(str(row.get("label", row.get("id", ""))), func() -> void: host._on_list_pressed(ii), true, role)
		b.set_meta("role", role)
		b.focus_entered.connect(func() -> void: host._on_list_focus(ii))
		b.mouse_entered.connect(func() -> void: host._on_list_hover(ii))
		host.list_box.add_child(b)
		host.list_btns.append(b)
	var back_lab: String = ""
	if host.has_method("split_back_label"):
		back_lab = str(host.split_back_label())
	if back_lab != "":
		host.back_btn = ThemeS.btn(back_lab, func() -> void: back(host))
		host.list_box.add_child(host.back_btn)
	paint_list(host)
	var chain: Array = []
	for b: Variant in host.list_btns:
		chain.append(b)
	if host.back_btn:
		chain.append(host.back_btn)
	wire_vert(chain)
	if host.get_tree():
		_tune_next_frame(host)

static func clear_page(host: Node) -> void:
	if not Focus._live(host) or host.info_box == null:
		return
	for c: Node in host.info_box.get_children():
		c.queue_free()
	host.info_btns.clear()
	path_text(host)
	if host.get_tree():
		_tune_next_frame(host)

static func add_page_btn(host: Node, b: Button) -> void:
	if not Focus._live(host) or host.info_box == null:
		return
	host.info_box.add_child(b)
	host.info_btns.append(b)

static func paint_list(host: Node) -> void:
	if not Focus._live(host):
		return
	var selected: int = int(host.get("selected"))
	for i: int in host.list_btns.size():
		var b: Button = host.list_btns[i]
		if not is_instance_valid(b):
			continue
		var role: String = str(b.get_meta("role", "secondary"))
		ThemeS.paint_tab(b, i == selected, role)
	if host.has_method("_place_chevron"):
		host.call_deferred("_place_chevron")
	else:
		place_chevron(host)

static func place_chevron(host: Node) -> void:
	if not Focus._live(host) or host._chevron == null or host._list_root == null:
		return
	var y: float = host._list_root.position.y
	var selected: int = int(host.get("selected"))
	if selected >= 0 and selected < host.list_btns.size() and is_instance_valid(host.list_btns[selected]):
		var b: Button = host.list_btns[selected]
		y = host._list_root.position.y + b.position.y + maxf(b.size.y, 44.0) * 0.5 - 16.0
	host._chevron.position.y = y

## Live / dim paint for the list column and its rule.
static func _paint_list_col(host: Node, col: String) -> void:
	if host._list_root:
		host._list_root.modulate = COL_LIVE if col == "list" else COL_DIM
	if host._list_rule:
		host._list_rule.color = RULE_ON if col == "list" else RULE_OFF

## Live / dim paint for the detail column and its rule.
static func _paint_info_col(host: Node, detail_on: bool) -> void:
	if host._info_root:
		host._info_root.modulate = COL_LIVE if detail_on else COL_DIM
	if host._info_rule:
		host._info_rule.color = RULE_ON if detail_on else RULE_OFF

## Live / dim paint for the two columns, their rules and the chevron.
static func _paint_col(host: Node, col: String, leaf: bool) -> void:
	var detail_on: bool = col == "detail" or leaf
	_paint_list_col(host, col)
	_paint_info_col(host, detail_on)
	if host._chevron:
		host._chevron.modulate = GOLD if col == "detail" else Color(0.45, 0.4, 0.3, 1)

static func apply_col(host: Node) -> void:
	if not Focus._live(host):
		return
	var col: String = str(host.get("col"))
	var leaf: bool = Rows.is_leaf(Rows.current(host))
	_paint_col(host, col, leaf)
	set_col_focus(host)
	path_text(host)
	if host.has_method("split_hint"):
		host.split_hint()
	place_chevron(host)
	tune_host(host)

static func set_col_focus(host: Node) -> void:
	Focus.set_col_focus(host)

static func focus_col(host: Node) -> void:
	if not Focus._live(host) or not bool(host.get("open")):
		return
	var col: String = str(host.get("col"))
	var selected: int = int(host.get("selected"))
	if col == "list":
		if selected >= 0 and selected < host.list_btns.size() and is_instance_valid(host.list_btns[selected]):
			(host.list_btns[selected] as Control).grab_focus()
		elif host.back_btn and is_instance_valid(host.back_btn):
			host.back_btn.grab_focus()
	else:
		var c: Control = first_enabled_info(host)
		if c:
			c.grab_focus()
	place_chevron(host)

static func first_enabled_info(host: Node) -> Control:
	return Focus.first_enabled_info(host)

static func wire_vert(btns: Array) -> void:
	Focus.wire_vert(btns)

static func wire_horiz(btns: Array) -> void:
	Focus.wire_horiz(btns)

static func path_text(host: Node) -> void:
	if not Focus._live(host) or host.get("_path") == null:
		return
	if host.has_method("split_path_text"):
		host._path.text = str(host.split_path_text())
		return
	var row: Dictionary = Rows.current(host)
	var lab: String = str(row.get("label", ""))
	if str(host.get("col")) == "list" or lab == "":
		host._path.text = ""
		return
	host._path.text = lab

## List column again (also the facade's enter_list).
static func enter_list(host: Node) -> void:
	host.col = "list"
	apply_col(host)
	focus_col(host)

## Detail -> list, else close the menu (also the facade's back).
static func back(host: Node) -> bool:
	if str(host.get("col")) == "detail":
		enter_list(host)
		return true
	if host.has_method("split_close"):
		host.split_close()
	return false

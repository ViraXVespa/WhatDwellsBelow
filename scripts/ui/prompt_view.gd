extends Object

const Prompts := preload("res://scripts/input/prompts.gd")
const ThemeS := preload("res://scripts/ui/theme.gd")
const WipeChildren := preload("res://scripts/ui/wipe_children.gd")
const Chip := preload("res://scripts/ui/prompt_chip.gd")

const PaintRows := preload("res://scripts/ui/prompt_view/paint_rows.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")
const BAR_NAME := "gear_hint_bar"
const HOST_GROUP := "wdb_prompt_host"
const BAR_W := 620.0
const BAR_H := 40.0
const BAR_INSET := Vector2(28.0, 20.0)

static func fill(host: Control, parts: Array, font_size: int = 16, color: Color = ThemeS.PROMPT_GOLD) -> void:
	if host == null:
		return
	if not host.is_in_group(HOST_GROUP):
		host.add_to_group(HOST_GROUP)
	host.set_meta("prompt_parts", parts)
	host.set_meta("prompt_font", font_size)
	host.set_meta("prompt_color", color)
	_paint(host, parts, font_size, color)

static func footer(ui: CanvasLayer, extra: Array = [], font_size: int = 16, color: Color = ThemeS.PROMPT_GOLD) -> Control:
	var bar := ensure_bar(ui)
	place_bar(ui, bar)
	bar.set_meta("prompt_extra", extra)
	bar.set_meta("prompt_font", font_size)
	bar.set_meta("prompt_color", color)
	fill(bar, merge_parts(extra), font_size, color)
	return bar

static func pulse() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(HOST_GROUP):
		if not (n is Control) or not is_instance_valid(n):
			continue
		if not n.has_meta("prompt_parts"):
			continue
		var parts: Array = n.get_meta("prompt_parts", [])
		var font_px: int = int(n.get_meta("prompt_font", 16))
		var col: Color = n.get_meta("prompt_color", ThemeS.PROMPT_GOLD)
		_paint(n as Control, parts, font_px, col)
	for n: Node in tree.root.find_children(BAR_NAME, "", true, false):
		if not (n is Control):
			continue
		var host := n.get_parent()
		if host is CanvasLayer:
			place_bar(host as CanvasLayer, n as Control)

static func ensure_bar(ui: CanvasLayer) -> Control:
	var bar: Control = ui.get_node_or_null(BAR_NAME)
	if bar == null:
		bar = HBoxContainer.new()
		bar.name = BAR_NAME
		bar.alignment = BoxContainer.ALIGNMENT_END
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.z_index = 30
		ui.add_child(bar)
	if ui.get("gear_hint") != null or "gear_hint" in ui:
		ui.gear_hint = bar
	return bar

static func place_bar(ui: CanvasLayer, bar: Control = null) -> void:
	if bar == null:
		bar = ui.get_node_or_null(BAR_NAME)
	if bar == null:
		return
	var panel := _menu_panel(ui)
	var vp := ui.get_viewport().get_visible_rect().size
	var pos := Vector2.ZERO
	var page: Node = ui.get_node_or_null("journal_page")
	if page is Control and panel:
		var book: Control = page as Control
		var Page: GDScript = load("res://scripts/ui/pause_menu/journal_page.gd")
		var pad: float = float(Page.PAD)
		var gutter: float = float(Page.GUTTER)
		var bottom: float = float(Page.BOTTOM)
		var page_w: float = (book.size.x - pad * 2.0 - gutter) * 0.5
		var bar_w: float = minf(720.0, page_w - 36.0)
		var right_edge: float = book.position.x + pad + page_w + gutter + page_w
		pos = Vector2(right_edge - bar_w - 18.0, book.position.y + book.size.y - bottom - BAR_H - 6.0)
		bar.position = pos
		bar.size = Vector2(bar_w, BAR_H)
		bar.custom_minimum_size = Vector2(bar_w, BAR_H)
		return
	if panel:
		pos = Vector2(
			panel.position.x + panel.size.x - BAR_W - BAR_INSET.x,
			panel.position.y + panel.size.y - BAR_H - BAR_INSET.y
		)
	else:
		pos = Vector2(vp.x - BAR_W - BAR_INSET.x, vp.y - BAR_H - BAR_INSET.y)
	pos.x = clampf(pos.x, 16.0, maxf(16.0, vp.x - BAR_W - 16.0))
	pos.y = clampf(pos.y, 16.0, maxf(16.0, vp.y - BAR_H - 16.0))
	bar.position = pos
	bar.size = Vector2(BAR_W, BAR_H)
	bar.custom_minimum_size = Vector2(BAR_W, BAR_H)

static func _menu_panel(ui: CanvasLayer) -> ColorRect:
	var best: ColorRect = null
	var best_a := 0.0
	for c: Node in ui.get_children():
		if not (c is ColorRect):
			continue
		var r := c as ColorRect
		if r.anchor_left <= 0.01 and r.anchor_right >= 0.99 and r.anchor_top <= 0.01 and r.anchor_bottom >= 0.99:
			continue
		if r.size.y < 64.0 or r.size.x < 200.0:
			continue
		var a := r.size.x * r.size.y
		if a > best_a:
			best = r
			best_a = a
	return best

static func _merge_empty(row: Dictionary, action: String) -> bool:
	return action == "" and str(row.get("text", "")) == "" and not bool(row.get("page_prev", false)) and not bool(row.get("page_next", false))

static func _merge_dropped_action(action: String) -> bool:
	if action == Prompts.page_prev() or action == Prompts.page_next():
		return true
	return action == "tab_left" or action == "tab_right"

static func _merge_keep(row: Dictionary, seen: Dictionary) -> bool:
	var action := str(row.get("action", ""))
	if _merge_empty(row, action):
		return false
	if _merge_dropped_action(action):
		return false
	if action != "" and seen.has(action):
		return false
	if action != "":
		seen[action] = true
	if bool(row.get("hide", false)):
		return false
	return true

static func merge_parts(extra: Array) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for row: Variant in extra:
		if not (row is Dictionary):
			continue
		if not _merge_keep(row, seen):
			continue
		out.append(row)
	if not seen.has("ui_accept"):
		out.insert(0, {"action": "ui_accept", "verb": LocS.translate("common.select"), "gap": true})
	if not seen.has("ui_cancel"):
		out.append({"action": "ui_cancel", "verb": LocS.translate("common.back")})
	return out

static func _paint(host: Control, parts: Array, base_size: int, color: Color) -> void:
	var font_size: int = ThemeS.font_px(base_size, host.name != BAR_NAME)
	var sig := "%s|%d|%s" % [str(parts), font_size, color]
	if host.get_meta("prompt_sig", "") == sig and PaintRows._swap_glyphs(host, font_size, color):
		return
	host.set_meta("prompt_sig", sig)
	WipeChildren.wipe(host)
	for row: Variant in parts:
		if not (row is Dictionary):
			continue
		PaintRows._paint_row(host, row, font_size, color)

## Widest glyph among `actions` at `font_size` (for `glyph_col`).
static func glyph_col(actions: Array, font_size: int) -> float:
	var w := 0.0
	for a: Variant in actions:
		var tex: Texture2D = Prompts.texture_for(str(a))
		if tex and tex.get_size().y > 0.0:
			var h := float(maxi(ThemeS.font_px(font_size) + 14, 28))
			w = maxf(w, h * tex.get_size().x / tex.get_size().y)
	return w

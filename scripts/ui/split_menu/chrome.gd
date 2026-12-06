extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const Plate := preload("res://scripts/ui/plate_chrome.gd")
const Tok: GDScript = preload("res://scripts/ui/ui_tokens.gd")
const ScrollCue: GDScript = preload("res://scripts/ui/scroll_cue.gd")

const COL_LIVE := Color(1, 1, 1, 1)
const COL_DIM := Color(0.55, 0.52, 0.48, 1)
const RULE_ON: Color = Tok.RULE
const RULE_OFF: Color = Color(Tok.RULE, 0.35)
const GOLD: Color = Tok.INK

static func setup_overlay(host: Node, title_text: String, hint_text: String) -> void:
	host.layer = 62
	host.visible = false
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	Plate.dim(host)
	Plate.plate(host, Vector2(160, 70), Vector2(1600, 940))
	Plate.edge(host, Vector2(160, 70), 1600.0)
	var title: Label = ThemeS.lab(title_text, 32, ThemeS.INK)
	title.position = Vector2(192, 92)
	title.size = Vector2(700, 48)
	host.add_child(title)
	var hint: Label = ThemeS.lab(hint_text, 18, ThemeS.INK_SOFT)
	hint.position = Vector2(192, 140)
	hint.size = Vector2(520, 36)
	host.add_child(hint)
	host._path = ThemeS.lab("", 18, ThemeS.INK)
	host._path.position = Vector2(740, 140)
	host._path.size = Vector2(980, 36)
	host.add_child(host._path)
	_mount_columns(host, host, Rect2(192, 190, 520, 720), Rect2(740, 190, 980, 720))
	host._chevron = ThemeS.lab(">", 28, GOLD)
	host._chevron.position = Vector2(716, 190)
	host._chevron.size = Vector2(24, 36)
	host._chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host._chevron)
	host.status = ThemeS.lab("", 18, ThemeS.INK)
	host.status.position = Vector2(192, 920)
	host.status.size = Vector2(1520, 40)
	host.add_child(host.status)

static func setup_embed(host: Node, parent: Control) -> void:
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	if host is Control:
		var shell: Control = host as Control
		shell.set_anchors_preset(Control.PRESET_FULL_RECT)
		shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host._path = ThemeS.lab("", 18, ThemeS.INK)
	host._path.visible = false
	parent.add_child(host._path)
	host._list_rule = ColorRect.new()
	host._list_rule.color = RULE_ON
	_anchor(host._list_rule, Vector4(0.0, 0.29, 0.0, 0.0), Vector4(0.0, -8.0, 0.0, 6.0))
	parent.add_child(host._list_rule)
	host._info_rule = ColorRect.new()
	host._info_rule.color = RULE_OFF
	_anchor(host._info_rule, Vector4(0.31, 1.0, 0.0, 0.0), Vector4(0.0, 0.0, 0.0, 6.0))
	parent.add_child(host._info_rule)
	host._list_root = Control.new()
	host._list_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_anchor(host._list_root, Vector4(0.0, 0.29, 0.0, 1.0), Vector4(0.0, -8.0, 8.0, 0.0))
	parent.add_child(host._list_root)
	host.list_box = _pane(host, host._list_root, "_list_scroll")
	host._info_root = Control.new()
	host._info_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_anchor(host._info_root, Vector4(0.31, 1.0, 0.0, 1.0), Vector4(0.0, 0.0, 8.0, 0.0))
	parent.add_child(host._info_root)
	host.info_box = _pane(host, host._info_root, "_info_scroll")
	host._chevron = ThemeS.lab(">", 28, GOLD)
	host._chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(host._chevron, Vector4(0.29, 0.31, 0.0, 0.0), Vector4(0.0, 0.0, 8.0, 44.0))
	parent.add_child(host._chevron)
	host.status = ThemeS.lab("", 16, ThemeS.INK)
	host.status.visible = false
	parent.add_child(host.status)
	host.list_btns = []
	host.info_btns = []
	host.back_btn = null

## Full-rect scroll (no x scroll, hidden y bar) in `root`, remembered as host meta `meta`; returns its content VBox.
static func _pane(host: Node, root: Control, meta: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	host.set_meta(meta, sc)
	root.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)
	ScrollCue.attach(sc)
	return box

## anchors/offsets as (left, right, top, bottom).
static func _anchor(n: Control, anchors: Vector4, offsets: Vector4) -> void:
	n.anchor_left = anchors.x
	n.anchor_right = anchors.y
	n.anchor_top = anchors.z
	n.anchor_bottom = anchors.w
	n.offset_left = offsets.x
	n.offset_right = offsets.y
	n.offset_top = offsets.z
	n.offset_bottom = offsets.w

## The rules sit 8 px above their column, spanning its width.
static func _mount_columns(host: Node, parent: Node, list: Rect2, info: Rect2) -> void:
	host._list_rule = ColorRect.new()
	host._list_rule.position = Vector2(list.position.x, list.position.y - 8.0)
	host._list_rule.size = Vector2(list.size.x, 6)
	host._list_rule.color = RULE_ON
	parent.add_child(host._list_rule)
	host._info_rule = ColorRect.new()
	host._info_rule.position = Vector2(info.position.x, info.position.y - 8.0)
	host._info_rule.size = Vector2(info.size.x, 6)
	host._info_rule.color = RULE_OFF
	parent.add_child(host._info_rule)
	host._list_root = Control.new()
	host._list_root.position = list.position
	host._list_root.size = list.size
	host._list_root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(host._list_root)
	host.list_box = _pane(host, host._list_root, "_list_scroll")
	host._info_root = Control.new()
	host._info_root.position = info.position
	host._info_root.size = info.size
	host._info_root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(host._info_root)
	host.info_box = _pane(host, host._info_root, "_info_scroll")
	host.list_btns = []
	host.info_btns = []
	host.back_btn = null

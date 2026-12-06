extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const Plate := preload("res://scripts/ui/plate_chrome.gd")
const View := preload("res://scripts/ui/split_menu/split_menu_view.gd")
const PromptView := preload("res://scripts/ui/prompt_view.gd")
const Journal := preload("res://scripts/ui/pause_menu/journal_page.gd")
const MenuFade := preload("res://scripts/ui/menu_fade.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

const NODE_NAME := "confirm_dlg"

static func is_open(parent: Node) -> bool:
	var n: Node = parent.get_node_or_null(NODE_NAME)
	return n != null and n.visible

static func close(parent: Node) -> void:
	var n: Node = parent.get_node_or_null(NODE_NAME)
	if n == null:
		return
	var prev: Variant = n.get_meta("prev_focus") if n.has_meta("prev_focus") else null
	var prev_footer: Variant = n.get_meta("prev_footer") if n.has_meta("prev_footer") else null
	n.queue_free()
	if parent is CanvasLayer:
		var extra: Array = prev_footer if prev_footer is Array else []
		PromptView.footer(parent as CanvasLayer, extra)
	if prev is Control:
		var focus_to: Control = prev as Control
		if is_instance_valid(focus_to) and not focus_to.is_queued_for_deletion():
			focus_to.call_deferred("grab_focus")

static func _open_root(parent: Node) -> Control:
	var prev: Control = parent.get_viewport().gui_get_focus_owner() if parent.get_viewport() else null
	var prev_footer: Array = []
	if parent is CanvasLayer:
		var bar: Control = (parent as CanvasLayer).get_node_or_null(PromptView.BAR_NAME)
		if bar and bar.has_meta("prompt_extra"):
			var stored: Variant = bar.get_meta("prompt_extra")
			if stored is Array:
				prev_footer = stored
	close(parent)
	var root := Control.new()
	root.name = NODE_NAME
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.z_index = 80
	if prev:
		root.set_meta("prev_focus", prev)
	root.set_meta("prev_footer", prev_footer)
	parent.add_child(root)
	MenuFade.pop_in(root)
	Plate.dim(root)
	return root

# The slip is laid out at the 1920x1080 base and centred on wider / taller canvases (a phone); rows taller than the
# base (phone text scale) push the hint and the slip's foot down instead of overlapping the buttons.
static func _open_slip(parent: Node, root: Control) -> Control:
	var slip := Control.new()
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.position = ((parent.get_viewport().get_visible_rect().size - Vector2(1920, 1080)) * 0.5).floor()
	root.add_child(slip)
	return slip

static func _open_lip(parent: Node, slip: Control, card: Vector2, card_sz: Vector2) -> void:
	if not parent.has_meta("journal_sheet"):
		return
	var lip_tones: Array[Color] = [
		Color(0.78, 0.68, 0.52, 1.0),
		Color(0.62, 0.50, 0.36, 1.0),
		Color(0.48, 0.36, 0.24, 1.0),
	]
	for i: int in lip_tones.size():
		var step: float = float(i) * 4.0
		var lip: ColorRect = ColorRect.new()
		lip.color = lip_tones[i]
		lip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lip.position = Vector2(card.x + 12.0, card.y + card_sz.y + step)
		lip.size = Vector2(card_sz.x - 28.0, 4.0)
		slip.add_child(lip)

static func _open_card(parent: Node, slip: Control, card: Vector2, card_sz: Vector2) -> void:
	var back: ColorRect = ColorRect.new()
	back.color = Color(ThemeS.PAPER, 1.0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = card
	back.size = card_sz
	slip.add_child(back)
	_open_lip(parent, slip, card, card_sz)
	var paper := TextureRect.new()
	paper.texture = Journal._tex_at(Journal.PAPER_PATH)
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.position = card
	paper.size = card_sz
	paper.set_meta("paper_tex", true)
	slip.add_child(paper)
	Plate.edge(slip, card, card_sz.x)
	Plate.edge(slip, card + Vector2(0, card_sz.y - 3.0), card_sz.x)
	Plate.edge(slip, card, 3.0, card_sz.y)
	Plate.edge(slip, card + Vector2(card_sz.x - 3.0, 0), 3.0, card_sz.y)

static func _open_labels(slip: Control, title: String, body: String) -> void:
	var cap: Label = ThemeS.lab(title, 28, ThemeS.INK)
	cap.position = Vector2(592, 308)
	cap.size = Vector2(736, 40)
	slip.add_child(cap)
	var msg: Label = ThemeS.lab(body, 20, ThemeS.INK_SOFT)
	msg.position = Vector2(592, 360)
	msg.size = Vector2(736, 120)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slip.add_child(msg)

static func _open_hint(slip: Control, grow: float) -> void:
	var hint := HBoxContainer.new()
	hint.name = "confirm_hint"
	hint.alignment = BoxContainer.ALIGNMENT_END
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.position = Vector2(592, 584 + grow)
	hint.size = Vector2(728, 40)
	slip.add_child(hint)
	PromptView.fill(hint, PromptView.merge_parts([]), 16, ThemeS.PROMPT_GOLD)

## on_no runs when the player cancels (Cancel button, Back or pause key); closing by code does not call it.
static func open(parent: Node, title: String, body: String, on_yes: Callable, on_no: Callable = Callable(), role: String = "primary") -> void:
	var root: Control = _open_root(parent)
	var slip: Control = _open_slip(parent, root)
	var grow: float = maxf(0.0, ThemeS.UiText.min_size(0.0, 44.0).y - 52.0)
	var card := Vector2(560, 280)
	var card_sz := Vector2(800, 360 + grow)
	_open_card(parent, slip, card, card_sz)
	_open_labels(slip, title, body)
	var yes: Button = ThemeS.btn(LocS.translate("confirm_dlg.confirm"), func() -> void:
		close(parent)
		if on_yes.is_valid():
			on_yes.call()
	, true, role)
	yes.position = Vector2(592, 520)
	yes.size = Vector2(340, 52)
	slip.add_child(yes)
	var no: Button = ThemeS.btn(LocS.translate("confirm_dlg.cancel"), func() -> void:
		close(parent)
		if on_no.is_valid():
			on_no.call()
	, true, "secondary")
	no.position = Vector2(980, 520)
	no.size = Vector2(340, 52)
	ThemeS.BtnSkin.watch(root, "panel")
	no.shortcut = _cancel_shortcut()
	slip.add_child(no)
	View.wire_vert([yes, no])
	View.wire_horiz([yes, no])
	_open_hint(slip, grow)
	yes.grab_focus()
	if parent is CanvasLayer:
		PromptView.footer(parent as CanvasLayer, [])
	root.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			close(parent)
			if on_no.is_valid():
				on_no.call()
			root.accept_event()
	)
	App.sfx("ui")

static func _cancel_shortcut() -> Shortcut:
	var sc := Shortcut.new()
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	sc.events.append(ev)
	return sc

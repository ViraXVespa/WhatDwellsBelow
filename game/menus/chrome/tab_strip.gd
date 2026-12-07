class_name TabStrip
extends HBoxContainer

## The tab strip (design/ui/menus-and-hud.md: shared chrome).
## A row of flat tab buttons; the selected tab is underlined in
## the frame's accent and lit, the rest are dim. Switching emits
## tab_selected — what a selection MEANS (which page shows) is
## the composing menu's business, and per the transition law the
## page change itself is instant: no fade lives here.

signal tab_selected(index: int)

var _buttons: Array[Button] = []
var _selected := -1


## Build the strip from already-localized titles (the composing
## menu resolves them through the string door; chrome never names
## a string key).
func setup(titles: Array[String]) -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_selected = -1
	for i in titles.size():
		var button := Button.new()
		button.text = titles[i]
		button.flat = true
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(func() -> void: select(i, true))
		add_child(button)
		_buttons.append(button)
	if not titles.is_empty():
		select(0)


func select(index: int, emit_change: bool = false) -> void:
	if index < 0 or index >= _buttons.size():
		return
	_selected = index
	for i in _buttons.size():
		_paint(_buttons[i], i == index)
	if emit_change:
		tab_selected.emit(index)


func selected() -> int:
	return _selected


func count() -> int:
	return _buttons.size()


## The selected tab's button — the focus-on-open target the
## composing menu grabs when it opens (focus law).
func selected_button() -> Button:
	if _selected < 0 or _selected >= _buttons.size():
		return null
	return _buttons[_selected]


func _paint(button: Button, is_selected: bool) -> void:
	var underline := StyleBoxFlat.new()
	underline.bg_color = Color(0, 0, 0, 0)
	underline.content_margin_left = 10.0
	underline.content_margin_right = 10.0
	underline.content_margin_top = 4.0
	underline.content_margin_bottom = 4.0
	if is_selected:
		underline.border_color = ChromeFrame.ACCENT
		underline.border_width_bottom = 2
	button.add_theme_stylebox_override("normal", underline)
	button.add_theme_stylebox_override("hover", underline)
	button.add_theme_stylebox_override("pressed", underline)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(1, 1, 1, 0.06)
	focus.set_corner_radius_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color",
			ChromeFrame.ACCENT if is_selected else Color(0.62, 0.60, 0.58))
	button.add_theme_color_override("font_hover_color",
			ChromeFrame.ACCENT if is_selected else Color(0.85, 0.83, 0.80))

class_name ListRow
extends Button

## The list row (design/ui/menus-and-hud.md: shared chrome,
## composed by pages). A flat full-width button carrying a name
## on the left and a value on the right — the row shape the
## Skills, Quests, and Settings pages all list with, so no page
## rebuilds it.
##
## A row is either an action (pressed, the Button default), a
## value row (adjustable: ui_left / ui_right while focused emit
## adjust instead of moving focus — value rows live in a column,
## where left/right have no focus meaning), or display-only
## (set_display_only: no focus, no input — a line of data, not a
## control).

signal adjust(direction: int)

var _adjustable := false


func _ready() -> void:
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	var normal := StyleBoxEmpty.new()
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 3.0
	normal.content_margin_bottom = 3.0
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", normal)
	add_theme_stylebox_override("pressed", normal)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(1, 1, 1, 0.07)
	focus.set_corner_radius_all(2)
	focus.content_margin_left = 8.0
	focus.content_margin_right = 8.0
	focus.content_margin_top = 3.0
	focus.content_margin_bottom = 3.0
	add_theme_stylebox_override("focus", focus)


## The row's two texts. The value is display data — a level, an
## XP count, a setting's current state.
func setup(name_text: String, value_text: String = "") -> void:
	(get_node("Body/Name") as Label).text = name_text
	set_value(value_text)


func set_value(value_text: String) -> void:
	(get_node("Body/Value") as Label).text = value_text


func row_name() -> String:
	return (get_node("Body/Name") as Label).text


## Value rows answer ui_left / ui_right with adjust() instead of
## letting focus wander.
func set_adjustable(on: bool) -> void:
	_adjustable = on


## A line of data, not a control: no focus, no input.
func set_display_only() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _gui_input(event: InputEvent) -> void:
	if not _adjustable:
		return
	if event.is_action_pressed("ui_left"):
		adjust.emit(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		adjust.emit(1)
		accept_event()

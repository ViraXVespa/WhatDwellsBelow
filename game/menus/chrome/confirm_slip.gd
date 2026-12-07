class_name ConfirmSlip
extends PanelContainer

## The confirm slip (design/ui/menus-and-hud.md: shared chrome —
## the slip that fronts destructive leaves, with the Settings
## doc's danger weight: a dangerous confirm opens with focus on
## CANCEL, so the destructive verb is never the rested-on
## default; an ordinary confirm opens on its primary button, per
## the focus-on-open law).
##
## The slip is a layer UNDER its composing menu's back rule:
## ui_cancel while it is up answers cancelled, exactly like
## pressing Cancel — the menu routes its back through back()
## below and never stacks a second modal for the slip.

signal confirmed
signal cancelled

var _fade := MenuFade.new()
var _danger := false


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	(get_node("Content/Body/Row/ConfirmButton") as Button).pressed.connect(
			func() -> void: _answer(true))
	(get_node("Content/Body/Row/CancelButton") as Button).pressed.connect(
			func() -> void: _answer(false))


## Show the slip over its menu. Texts arrive resolved (the
## composing menu goes through the string door; chrome names no
## keys). `danger` carries the danger weight described above.
func show_slip(message: String, confirm_text: String, cancel_text: String,
		danger: bool = false) -> void:
	_danger = danger
	(get_node("Content/Body/Message") as Label).text = message
	var confirm := get_node("Content/Body/Row/ConfirmButton") as Button
	var cancel := get_node("Content/Body/Row/CancelButton") as Button
	confirm.text = confirm_text
	cancel.text = cancel_text
	_fade.fade_in(self)
	(cancel if danger else confirm).grab_focus()


func is_up() -> bool:
	return visible


## The composing menu's back route while the slip is up: the
## slip takes the back, answers cancelled, and reports true. At
## rest it reports false and the back is the menu's own.
func back() -> bool:
	if not is_up():
		return false
	_answer(false)
	return true


func _answer(ok: bool) -> void:
	_fade.fade_out(self)
	if ok:
		confirmed.emit()
	else:
		cancelled.emit()

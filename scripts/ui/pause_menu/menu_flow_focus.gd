extends Object

## Split from menu_flow.gd: _focus_inv, _focus_btn, _focus_first_control....

const Board := preload("res://scripts/ui/gear_board.gd")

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

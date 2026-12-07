class_name LookMode
extends RefCounted

## Look mode (design/systems/input.md, CM-systems-input): R3,
## session-only. While it is on, the right stick is repurposed
## (world: HUD scale / camera zoom; large map: zoom / pan — the
## consumers live on their scenes) and Pad.aim() returns zero:
## the stick is not aim. It is suppressed whenever any menu is
## up, and opening a menu clears it. The modal state arrives
## through the seam (the input service's set_modal_open), never
## a polled global.

var mode := false

var _was_toggle := false
var _was_blocked := false


func clear() -> void:
	mode = false
	_was_toggle = false


## True while look mode owns the right stick. A menu being up
## suppresses it outright (and tick() clears the mode itself).
func eats_aim(menu_open: bool) -> bool:
	if menu_open:
		return false
	return mode


## toggle_held: the look_mode action is down this frame (Pad
## passes it in, read through the live InputMap's binds).
func tick(menu_open: bool, toggle_held: bool) -> void:
	if menu_open:
		if not _was_blocked:
			clear()
		_was_blocked = true
		_was_toggle = toggle_held
		return
	_was_blocked = false
	if toggle_held and not _was_toggle:
		mode = not mode
	_was_toggle = toggle_held

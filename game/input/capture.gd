class_name RebindCapture
extends RefCounted

## Rebind capture (design/systems/input.md, CM-systems-input).
##
## The state machine behind the Controls page's "press a key"
## moment — the RULES live here; the page (menus scope) owns only
## the presentation: it calls click_slot() when a slot is clicked,
## shows the confirmation when on_confirm_needed fires, and
## renders toasts from on_outcome. The settled safety nets:
##
##   - Capture takes the next input before any menu handler (the
##     input service feeds events here first), so anything —
##     Esc / Menu / B / LB / RB — can be bound.
##   - That Back input (ui_cancel or pause) from the OTHER pool
##     cancels capture at once.
##   - Re-clicking the capturing slot cancels; leaving the page
##     ends capture (the page calls cancel()); there is NO
##     timeout.
##   - Binding an input that currently goes Back asks for
##     confirmation first: capture parks in `asking` until the
##     page answers through resolve_ask().
##   - Stick axes are never captured (the sticks are fixed), and
##     a trigger pull must pass 0.6 to count as a press.
##
## Outcomes are BindPool's REFUSED / BOUND / SWAPPED, reported
## with the other action's id so the page can toast in words.

var action := ""
var pool := ""
var slot := -1
var asking := false

## (event) — the page shows its confirm dialog; capture waits
## for resolve_ask(). The dialog itself is menus scope.
var on_confirm_needed: Callable = Callable()
## (result, other_action) — after a capture resolves by binding.
var on_outcome: Callable = Callable()

var _binds: Binds
var _pending: InputEvent


func bind(binds: Binds) -> void:
	_binds = binds


func active() -> bool:
	return action != ""


func is_capturing(p_action: String, p_slot: int) -> bool:
	return action == p_action and slot == p_slot


## A click on a slot: begins capture for it, or cancels when the
## click lands on the slot already capturing.
func click_slot(p_action: String, p_pool: String, p_slot: int) -> void:
	if is_capturing(p_action, p_slot):
		cancel()
		return
	action = p_action
	pool = p_pool
	slot = p_slot
	asking = false
	_pending = null


## Ends capture without binding (re-click, other-pool Back,
## leaving the page).
func cancel() -> void:
	action = ""
	pool = ""
	slot = -1
	asking = false
	_pending = null


## The page's answer to on_confirm_needed: true binds the parked
## Back input anyway; false ends capture with nothing bound.
func resolve_ask(accepted: bool) -> void:
	if not asking:
		return
	asking = false
	var event := _pending
	_pending = null
	if accepted and event != null:
		_apply(event)
	else:
		cancel()


## Feed one event. Returns true when capture consumed it (the
## service then marks it handled, ahead of every menu handler).
func feed(event: InputEvent) -> bool:
	if not active() or asking or _binds == null:
		return false
	if event.is_echo() or not event.is_pressed():
		return false
	if _is_stick_axis(event):
		return false
	if not _binds.event_in_pool(event, pool):
		if _is_back(event):
			cancel()
			return true
		return false
	if event is InputEventJoypadMotion \
			and absf((event as InputEventJoypadMotion).axis_value) < 0.6:
		return false
	if _is_back(event):
		asking = true
		_pending = event
		if on_confirm_needed.is_valid():
			on_confirm_needed.call(event)
		return true
	_apply(event)
	return true


func _apply(event: InputEvent) -> void:
	var result: int = _binds.bind_slot(action, pool, slot, event)
	var other := _binds.last_other()
	cancel()
	if on_outcome.is_valid():
		on_outcome.call(result, other)


func _is_back(event: InputEvent) -> bool:
	return event.is_action("ui_cancel") or event.is_action("pause")


func _is_stick_axis(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		var ax: int = (event as InputEventJoypadMotion).axis
		return ax == JOY_AXIS_LEFT_X or ax == JOY_AXIS_LEFT_Y \
			or ax == JOY_AXIS_RIGHT_X or ax == JOY_AXIS_RIGHT_Y
	return false

class_name Pad
extends RefCounted

## The Pad facade (design/systems/input.md, CM-systems-input).
##
## One of the three facades screens may call (Pad / Binds /
## Prompts). Owns the device mode (which device the player last
## used — prompts follow it), the per-frame press edges gameplay
## reads, and the menu-bleed discipline: world actions are
## blocked while a menu is up, and the press that closes a menu
## never becomes a world action.
##
## The input service feeds every event through note_event() and
## calls tick() once a frame; synthetic playtester events arrive
## through the same feed, indistinguishable from a device. Pad
## holds no reference to any screen, service, or world code —
## the modal state arrives through set_menu_open(), the seam
## flow owns (boot-and-flow.md). The demo's web pad and touch
## overlay do not carry (input.md, ditched by name).

## Actions whose press edge Pad tracks. Which pad button or
## trigger drives each comes from the InputMap (the bind table).
const TRACKED: PackedStringArray = [
	"use", "dash", "target_lock", "pause", "map_view", "potion", "food",
	"look_mode", "tab_left", "tab_right", "attack", "special", "aim",
	"fire", "jump", "swap_sets",
]

## World actions a menu blocks and a menu-closing press must not
## bleed into.
const WORLD: PackedStringArray = [
	"dash", "attack", "special", "aim", "fire", "use", "potion",
	"food", "target_lock", "jump", "swap_sets",
]

## How long Y must be held before the press reads as a hold
## (the set-swap ruling, input.md): a release before this is a
## tap; crossing it while still down is the hold.
const SWAP_HOLD_SECONDS := 0.35

## Called when the device mode flips (pad <-> kb). The input
## service wires the prompt repaint here, so input reaches no
## UI code.
var mode_changed: Callable = Callable()

## True while the last-used device is the gamepad.
var mode := false

var _look := LookMode.new()
var _menu_open := false
var _was: Dictionary = {}
var _edge: Dictionary = {}
var _eat_pause := false
var _eat_held: Dictionary = {}
var _tab_delta := 0
var _swap_held_t := 0.0
var _swap_tap := false
var _swap_hold := false

# First-pad / pad-down answers are cached per frame (pad state
# cannot change inside one).
var _id_key: Vector2i = Vector2i(-1, -1)
var _id_val: int = -1
var _down_key: Vector2i = Vector2i(-1, -1)
var _down: Dictionary = {}


# --- The modal seam ---------------------------------------------------

## Flow tells input a menu is up (or no longer is) through here —
## the one seam modal state crosses (boot-and-flow.md). World
## actions block, look mode clears, tab deltas arm.
func set_menu_open(open: bool) -> void:
	if open and not _menu_open:
		_look.clear()
	_menu_open = open


func menu_open() -> bool:
	return _menu_open


func look_mode() -> bool:
	return _look.mode


# --- Event feed ---------------------------------------------------------

## Every input event, device or synthetic, passes through here
## (the service's _input). Only the device-mode bookkeeping lives
## here; edges are computed in tick() from live state.
func note_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_mode(true)
		return
	if event is InputEventJoypadMotion \
			and absf((event as InputEventJoypadMotion).axis_value) >= 0.24:
		_set_mode(true)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_set_mode(false)
		return
	if event is InputEventMouseButton and event.pressed:
		_set_mode(false)
		return
	if event is InputEventMouseMotion \
			and (event as InputEventMouseMotion).relative.length() > 2.0:
		_set_mode(false)


func _set_mode(pad_on: bool) -> void:
	if mode == pad_on:
		return
	mode = pad_on
	if mode_changed.is_valid():
		mode_changed.call()


# --- Per-frame ------------------------------------------------------------

func tick(delta: float) -> void:
	_tick_stick_mode()
	_look.tick(_menu_open, pad_down("look_mode"))
	_tick_edges()
	_tick_swap(delta)
	_tick_eat_pause()


## Y's tap/hold discrimination (the set-swap ruling): a tap
## completes on release under the hold threshold; the hold
## edge fires once, on the frame the threshold is crossed
## while still down. A menu up (or the pause-eating window)
## voids the press entirely — no tap, no hold, no residue.
func _tick_swap(delta: float) -> void:
	_swap_tap = false
	_swap_hold = false
	if blocked("swap_sets") or _eat_pause:
		_swap_held_t = 0.0
		return
	if held("swap_sets"):
		var was := _swap_held_t
		_swap_held_t += delta
		if was < SWAP_HOLD_SECONDS and _swap_held_t >= SWAP_HOLD_SECONDS:
			_swap_hold = true
	else:
		if _swap_held_t > 0.0 and _swap_held_t < SWAP_HOLD_SECONDS:
			_swap_tap = true
		_swap_held_t = 0.0


func _tick_stick_mode() -> void:
	if stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y).length() >= 0.24:
		_set_mode(true)
	elif stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y).length() >= 0.24:
		_set_mode(true)


func _tick_edges() -> void:
	_edge.clear()
	_tab_delta = 0
	for key in TRACKED:
		var now := held(key)
		if now and pad_down(key):
			_set_mode(true)
		if blocked(key) or _eat_pause:
			_edge[key] = false
		else:
			_edge[key] = now and not bool(_was.get(key, false))
		_was[key] = now
	if bool(_edge.get("tab_left", false)):
		_tab_delta -= 1
	if bool(_edge.get("tab_right", false)):
		_tab_delta += 1


func _tick_eat_pause() -> void:
	if _eat_pause and not _close_held():
		_eat_pause = false


func _close_held() -> bool:
	if Input.is_action_pressed("pause") or Input.is_action_pressed("ui_cancel") \
			or Input.is_action_pressed("dash"):
		return true
	return pad_down("pause") or pad_down("ui_cancel")


# --- Reads screens and world code make ------------------------------------

## This frame's tab delta for a tabbed menu (LB/RB through the
## table). Menus read it only while open; the value is computed
## from edges either way, so a world press never leaks in late.
func tab_delta() -> int:
	return _tab_delta


func move() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length() > 0.01:
		return v
	return stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)


## Aim returns zero while look mode eats the right stick.
func aim() -> Vector2:
	if _look.eats_aim(_menu_open):
		return Vector2.ZERO
	var v := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if v.length() > 0.01:
		return v
	return stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)


func stick(lx: JoyAxis, ly: JoyAxis, dead := 0.24) -> Vector2:
	var pid := id()
	if pid < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(pid, lx), Input.get_joy_axis(pid, ly))
	return v if v.length() >= dead else Vector2.ZERO


## First connected pad's id (-1 when none).
func id() -> int:
	var k := _frame_key()
	if k != _id_key:
		_id_key = k
		var pads := Input.get_connected_joypads()
		_id_val = pads[0] if not pads.is_empty() else -1
	return _id_val


func held(action: String) -> bool:
	if _eat_held.has(action):
		if _raw_held(action):
			return false
		_eat_held.erase(action)
	return _raw_held(action)


func _raw_held(action: String) -> bool:
	if Input.is_action_pressed(action):
		return true
	return pad_down(action)


## True while any pad button or trigger bound to `action` (in the
## live InputMap) is down on the first pad.
func pad_down(action: String) -> bool:
	var k := _frame_key()
	if k != _down_key:
		_down_key = k
		_down.clear()
	if _down.has(action):
		return bool(_down[action])
	var v := _pad_down(action)
	_down[action] = v
	return v


func _pad_down(action: String) -> bool:
	var pid := id()
	if pid < 0 or not InputMap.has_action(action):
		return false
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton \
				and Input.is_joy_button_pressed(pid, (e as InputEventJoypadButton).button_index):
			return true
		if e is InputEventJoypadMotion:
			var m := e as InputEventJoypadMotion
			var value := Input.get_joy_axis(pid, m.axis)
			if signf(value) == signf(m.axis_value) and absf(value) > 0.45:
				return true
	return false


## This frame's tap edge for Y (a press released under the
## hold threshold).
func swap_tap_just() -> bool:
	return _swap_tap


## This frame's hold edge for Y (the hold threshold crossed
## while still down; fires once per press).
func swap_hold_just() -> bool:
	return _swap_hold


## The set-swap ruling's resolution, in one place: a hold
## swaps in any context; a tap swaps only out of a Use/Talk
## context (in one, the tap is Use/Talk and never reaches the
## swap). The caller owns knowing whether a context stands.
func swap_just(use_context: bool) -> bool:
	return _swap_hold or (_swap_tap and not use_context)


## The press edge for an action, with the menu discipline
## applied: blocked world actions and the pause-eating window
## report no edge.
func just(action: String) -> bool:
	if _eat_pause and (action == "pause" or action in WORLD):
		return false
	if bool(_edge.get(action, false)):
		return true
	if blocked(action):
		return false
	if bool(_was.get(action, false)):
		return false
	return Input.is_action_just_pressed(action)


func pause_just() -> bool:
	if _menu_open or _eat_pause:
		return false
	return Input.is_action_just_pressed("pause") or just("pause")


func blocked(action: String) -> bool:
	if not _menu_open:
		return false
	return action in WORLD


## Called when a menu closes: every world action (and pause) is
## swallowed until the closing press is fully let go, so the
## close never bleeds into a dash or an attack. Look mode clears
## with the menu, as it does when one opens.
func swallow_close() -> void:
	for action in WORLD + PackedStringArray(["pause"]):
		_edge[action] = false
		_was[action] = true
		if action != "pause" and _raw_held(action):
			_eat_held[action] = true
	_eat_pause = true
	_look.clear()


func _frame_key() -> Vector2i:
	return Vector2i(Engine.get_process_frames(), Engine.get_physics_frames())

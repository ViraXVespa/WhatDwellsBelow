extends RefCounted

## World camera / HUD look mode and map stick/wheel/pinch apply.
## Pad.aim() must treat eats_aim() as "right stick is not aim."

const T := preload("res://scripts/data/tunables.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")

static var mode := false
static var wheel_step := T.LOOK_WHEEL_STEP
static var pinch_gain := T.LOOK_PINCH_GAIN
static var stick_zoom := T.LOOK_STICK_ZOOM
static var stick_hud := T.LOOK_STICK_HUD
static var stick_pan := T.LOOK_STICK_PAN

static var _was_toggle := false
static var _was_blocked := false

static func reset_defaults() -> void:
	wheel_step = T.LOOK_WHEEL_STEP
	pinch_gain = T.LOOK_PINCH_GAIN
	stick_zoom = T.LOOK_STICK_ZOOM
	stick_hud = T.LOOK_STICK_HUD
	stick_pan = T.LOOK_STICK_PAN

static func clear() -> void:
	mode = false
	_was_toggle = false

static func blocked() -> bool:
	if App.ui_open:
		return true
	if App.debug != null and bool(App.debug.get("visible")):
		return true
	if App.recap != null and bool(App.recap.get("visible")):
		return true
	if App.anim_browser != null and bool(App.anim_browser.get("visible")):
		return true
	return false

## The dungeon map layer is up. The map pan / zoom bodies live on the dungeon scene (map_* methods).
static func map_open() -> bool:
	return _map_up(_dungeon())

static func _map_up(host: Node) -> bool:
	if host == null:
		return false
	var layer: CanvasLayer = host.get("map_layer") as CanvasLayer
	return layer != null and layer.visible

static func eats_aim() -> bool:
	if blocked():
		return false
	return mode or map_open()

## pad_look: the look_mode pad button is down this frame (Pad passes it in).
static func tick(delta: float, pad_look: bool = false) -> void:
	var lock := blocked()
	if lock:
		if not _was_blocked:
			clear()
		_was_blocked = true
		_was_toggle = _toggle_held(pad_look)
		return
	_was_blocked = false
	var down := _toggle_held(pad_look)
	if down and not _was_toggle:
		mode = not mode
	_was_toggle = down
	_stick(delta)

static func note_event(event: InputEvent) -> void:
	if blocked():
		return
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var btn := event as InputEventMouseButton
	var step := wheel_step
	if btn.button_index == MOUSE_BUTTON_WHEEL_UP:
		_wheel(step, btn.global_position)
	elif btn.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_wheel(-step, btn.global_position)

static func pinch(factor: float, focus: Vector2) -> void:
	if blocked() or factor <= 0.0:
		return
	var gain := pow(factor, pinch_gain)
	if map_open():
		_dungeon().map_zoom_at(gain, focus)
		return
	var z := App.cam_zoom
	if gain > 1.0:
		z += (gain - 1.0) * 1.6
	else:
		z -= (1.0 - gain) * 1.6
	App.set_zoom(z)

static func _wheel(delta_z: float, focus: Vector2) -> void:
	if map_open():
		var gain := 1.0 + delta_z
		if gain < 0.2:
			gain = 0.2
		_dungeon().map_zoom_at(gain, focus)
		return
	App.set_zoom(App.cam_zoom + delta_z)

static func _stick(delta: float) -> void:
	var v := _rs()
	if v.length() < 0.24:
		return
	var host := _dungeon()
	if _map_up(host):
		if mode:
			host.map_zoom_player(-v.y * stick_zoom * delta)
		else:
			host.map_pan_by(v * stick_pan * delta)
		return
	if not mode:
		return
	App.set_hud_scale(App.hud_scale + v.x * stick_hud * delta)
	App.set_zoom(App.cam_zoom + (-v.y) * stick_zoom * delta)

static func _toggle_held(pad_look: bool) -> bool:
	return Input.is_action_pressed("look_mode") or pad_look

static func _rs() -> Vector2:
	var pid := _pad_id()
	if pid < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(pid, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pid, JOY_AXIS_RIGHT_Y))
	return v if v.length() >= 0.24 else Vector2.ZERO

static func _pad_id() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if not pads.is_empty() else -1

static func _dungeon() -> Node:
	var scene: Node = Touch.scene_host()
	if scene == null:
		return null
	var path := str(scene.scene_file_path)
	if path.ends_with("dungeon.tscn"):
		return scene
	return null

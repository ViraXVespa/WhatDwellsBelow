extends RefCounted

## Synthetic input for steps (protocol/shot-protocol.md): every
## event enters through the input service's playtester seam
## (inject_event — design/systems/state-packets.md: synthetic
## input flows through the same stream as device input, and
## there is no test-only path). Ported from the demo's
## step_input, which fed Input.parse_input_event directly; the
## seam here is the service the design names.

const PAD_BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER,
	"start": JOY_BUTTON_START, "back": JOY_BUTTON_BACK,
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
	"ls": JOY_BUTTON_LEFT_STICK, "rs": JOY_BUTTON_RIGHT_STICK,
}

var _input: Object


func bind(input_service: Object) -> void:
	_input = input_service


func deliver(event: InputEvent) -> void:
	if _input != null and _input.has_method("inject_event"):
		_input.call("inject_event", event)
	else:
		Input.parse_input_event(event)


func pad_event(name: String, pressed: bool) -> InputEvent:
	var ev := InputEventJoypadButton.new()
	ev.button_index = int(PAD_BUTTONS.get(name.to_lower(), JOY_BUTTON_A))
	ev.pressed = pressed
	return ev


func action_event(action: String, pressed: bool, strength := 1.0) -> InputEvent:
	var ev := InputEventAction.new()
	ev.action = StringName(action)
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	return ev


func key_event(key_name: String, pressed: bool) -> InputEvent:
	var ev := InputEventKey.new()
	ev.physical_keycode = OS.find_keycode_from_string(key_name)
	ev.pressed = pressed
	return ev


func motion_event(axis: JoyAxis, value: float) -> InputEvent:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


## One press: down, a frame boundary, up. `spec` is a step's
## press description: {pad|action|key, times}.
func press(spec: Dictionary, tree: SceneTree) -> void:
	var times := int(spec.get("times", 1))
	for i in maxi(1, times):
		var down := _spec_event(spec, true)
		if down == null:
			return
		deliver(down)
		await tree.process_frame
		deliver(_spec_event(spec, false))
		await tree.process_frame


func _spec_event(spec: Dictionary, pressed: bool) -> InputEvent:
	if spec.has("pad"):
		return pad_event(str(spec["pad"]), pressed)
	if spec.has("action"):
		return action_event(str(spec["action"]), pressed)
	if spec.has("key"):
		return key_event(str(spec["key"]), pressed)
	return null

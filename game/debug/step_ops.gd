extends RefCounted

## The step ops (protocol/shot-protocol.md): each op returns ""
## on success or the failure text the runner records. Ported
## from the demo's step_ops/step_play/step_sweep with the App
## seams replaced by this game's: the current space comes from
## flow, synthetic input goes through the input service's
## playtester seam, and the player is the combat core.
##
## The state dict `st` carries: tree, ref (StepRef), input
## (StepInput), texts (StepTexts), pose (ShotPose), flow,
## frames_dir, dump_texts, nopix, scale, shot_count, frames,
## checks.

const ShotCapture := preload("res://game/debug/shot_capture.gd")
const StepRef := preload("res://game/debug/step_ref.gd")


func run_op(st: Dictionary, step: Dictionary) -> String:
	var op := str(step.get("op", ""))
	match op:
		"wait":
			await _wait(st, step)
		"settle":
			await _wait_ms(st, int(step.get("ms", 500)))
		"shot":
			return await _op_shot(st, step)
		"press":
			await (st["input"] as Object).call("press", step, st["tree"])
		"device":
			_op_device(st, step)
		"drive":
			await _op_drive(st, step)
		"tap":
			await _op_tap(st, step)
		"walk_to":
			return await _op_walk_to(st, step)
		"call":
			return _op_call(st, step)
		"set":
			return _op_set(st, step)
		"assert":
			return _op_assert(st, step)
		"texts", "assert_texts":
			return _op_texts(st, step)
		"interact":
			return _op_interact(st, step)
		"hud":
			(st["pose"] as Object).call("set_chrome", _host(st),
					bool(step.get("on", true)))
		"seed":
			seed(int(step.get("value", 1)))
		"freeze":
			_op_freeze(st, step)
		"log":
			(st["checks"] as Array).append("log: %s" % str(step.get("msg", "")))
		"mark":
			printerr("SHOT: mark name=%s frame=%d" % [str(step.get("name", "mark")),
					Engine.get_frames_drawn()])
		"camera":
			return "camera: this game's spaces have no camera rig"
		"sweep":
			return "sweep: needs a dungeon floor with data, a player and a camera"
		_:
			return "unknown op: %s" % op
	return ""


func _host(st: Dictionary) -> Node:
	return (st["ref"] as Object).call("host")


func _wait(st: Dictionary, step: Dictionary) -> void:
	if step.has("ms"):
		await _wait_ms(st, int(step["ms"]))
	else:
		await _wait_frames(st, int(step.get("frames", 1)))


func _wait_ms(st: Dictionary, ms: int) -> void:
	if ms <= 0:
		await (st["tree"] as SceneTree).process_frame
		return
	await (st["tree"] as SceneTree).create_timer(ms / 1000.0).timeout


func _wait_frames(st: Dictionary, frames: int) -> void:
	for i in maxi(1, frames):
		await (st["tree"] as SceneTree).process_frame


# --- Capture ---------------------------------------------------------------

func _op_shot(st: Dictionary, step: Dictionary) -> String:
	var tree := st["tree"] as SceneTree
	st["shot_count"] = int(st["shot_count"]) + 1
	var name := str(step.get("name", "shot"))
	var fname := "%02d-%s.png" % [int(st["shot_count"]), name]
	var frames_dir := str(st["frames_dir"])
	if not bool(st["nopix"]):
		var img := await ShotCapture.grab(tree.root)
		if img == null or img.is_empty():
			return "shot %s: empty frame" % name
		if step.has("crop"):
			img = _crop(st, img, step)
			if img == null:
				return "shot %s: crop target not a Control" % name
		var done := ShotCapture.finish_image(img, int(st["scale"]),
				frames_dir.path_join(fname))
		if not bool(done.get("ok", false)):
			return "shot %s: %s" % [name, str(done.get("err", "write failed"))]
		st["last_shot"] = fname
	(st["frames"] as Array).append(fname)
	if bool(st["dump_texts"]):
		_dump_texts(st, fname)
	return ""


func _crop(st: Dictionary, img: Image, step: Dictionary) -> Image:
	var target: Variant = (st["ref"] as Object).call("resolve", str(step["crop"]))
	if not (target is Control):
		return null
	var rect := (target as Control).get_global_rect()
	var pad := float(step.get("pad", 0))
	rect = rect.grow(pad)
	var full := Rect2i(0, 0, img.get_width(), img.get_height())
	var clipped := Rect2i(rect).intersection(full)
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return null
	return img.get_region(clipped)


func _dump_texts(st: Dictionary, fname: String) -> void:
	var texts := st["texts"] as Object
	var host := _host(st)
	var base := str(st["frames_dir"]).path_join(fname.get_basename())
	_write_json(base + ".texts.json", texts.call("collect", host))
	_write_json(base + ".cover.json", texts.call("cover", host))


func _write_json(path: String, value: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(value))


# --- Input ops ---------------------------------------------------------------

## Flip the prompt scheme the way a player's first touch of that
## device class would: one harmless event through the seam (a
## centred stick for pad, a modifier key for keyboard).
func _op_device(st: Dictionary, step: Dictionary) -> void:
	var input := st["input"] as Object
	if str(step.get("kind", "pad")) == "key":
		input.call("deliver", input.call("key_event", "Shift", true))
		input.call("deliver", input.call("key_event", "Shift", false))
	else:
		input.call("deliver", input.call("motion_event", JOY_AXIS_LEFT_X, 0.0))


## One tap through the seam: the demo's play-op tap, expressed as
## a single press of the named pad button / action / key.
func _op_tap(st: Dictionary, step: Dictionary) -> void:
	var spec := {"times": 1}
	for key in ["pad", "action", "key"]:
		if step.has(key):
			spec[key] = step[key]
	if spec.size() == 1:
		spec["action"] = "attack"
	await (st["input"] as Object).call("press", spec, st["tree"])


## Hold input for a span: {move: <action>} holds an action,
## {dir: [x, y]} holds the move actions that point that way
## (this game's movement reads the move_* actions first, and a
## synthetic stick reports nothing with no pad connected).
func _op_drive(st: Dictionary, step: Dictionary) -> void:
	var input := st["input"] as Object
	var held: Array[String] = []
	if step.has("dir") and typeof(step["dir"]) == TYPE_ARRAY \
			and (step["dir"] as Array).size() == 2:
		var d := Vector2(float(step["dir"][0]), float(step["dir"][1]))
		if d.x > 0.3:
			held.append("move_right")
		elif d.x < -0.3:
			held.append("move_left")
		if d.y > 0.3:
			held.append("move_down")
		elif d.y < -0.3:
			held.append("move_up")
	elif step.has("move"):
		held.append(str(step["move"]))
	for action in held:
		input.call("deliver", input.call("action_event", action, true))
	if step.has("ms"):
		await _wait_ms(st, int(step["ms"]))
	else:
		await _wait_frames(st, int(step.get("frames", 30)))
	for action in held:
		input.call("deliver", input.call("action_event", action, false))


## Steer the player to a point by held move actions, the demo's
## walk_to over this game's input seam. The player is the combat
## core; a space that hosts none refuses plainly.
func _op_walk_to(st: Dictionary, step: Dictionary) -> String:
	var core: Object = (st["pose"] as Object).call("player", st["flow"])
	if core == null:
		return "walk_to: no player in this space"
	var target := Vector2(float(step.get("x", step.get("px", 0.0))),
			float(step.get("y", step.get("pz", 0.0))))
	var tol := float(step.get("tol", 6.0))
	var budget := int(step.get("frames", 600))
	var input := st["input"] as Object
	var tree := st["tree"] as SceneTree
	var held: Array[String] = []
	for i in budget:
		var pos := core.get("position") as Vector2
		var delta := target - pos
		if delta.length() <= tol:
			break
		var want: Array[String] = []
		if delta.x > tol * 0.5:
			want.append("move_right")
		elif delta.x < -tol * 0.5:
			want.append("move_left")
		if delta.y > tol * 0.5:
			want.append("move_down")
		elif delta.y < -tol * 0.5:
			want.append("move_up")
		for action in held:
			if not want.has(action):
				input.call("deliver", input.call("action_event", action, false))
		for action in want:
			if not held.has(action):
				input.call("deliver", input.call("action_event", action, true))
		held = want
		await tree.physics_frame
	for action in held:
		input.call("deliver", input.call("action_event", action, false))
	var end := core.get("position") as Vector2
	if (target - end).length() > tol:
		return "walk_to: stopped at %s, %dpx short" % [str(end),
				int((target - end).length())]
	return ""


# --- Ref ops -----------------------------------------------------------------

func _op_call(st: Dictionary, step: Dictionary) -> String:
	var target: Variant = (st["ref"] as Object).call("resolve", str(step.get("target", "")))
	if typeof(target) != TYPE_OBJECT:
		return "call: no such target %s" % str(step.get("target", ""))
	var method := str(step.get("method", ""))
	if not (target as Object).has_method(method):
		return "call: %s has no method %s" % [str(step.get("target", "")), method]
	(target as Object).callv(method, StepRef.clean_args(step.get("args", [])))
	return ""


func _op_set(st: Dictionary, step: Dictionary) -> String:
	var path := str(step.get("target", ""))
	if not (st["ref"] as Object).call("assign", path, StepRef.clean(step.get("value"))):
		return "set: cannot assign %s" % path
	return ""


func _op_assert(st: Dictionary, step: Dictionary) -> String:
	var path := str(step.get("target", ""))
	var value: Variant = (st["ref"] as Object).call("resolve", path)
	var checks := st["checks"] as Array
	if step.has("equals"):
		var want: Variant = StepRef.clean(step["equals"])
		if str(value) != str(want):
			return "assert %s: got %s, want %s" % [path, str(value), str(want)]
		checks.append("assert %s == %s" % [path, str(want)])
	elif step.has("not_equals"):
		var not_want: Variant = StepRef.clean(step["not_equals"])
		if str(value) == str(not_want):
			return "assert %s: got unwanted %s" % [path, str(not_want)]
		checks.append("assert %s != %s" % [path, str(not_want)])
	elif step.has("contains"):
		if not str(value).contains(str(step["contains"])):
			return "assert %s: %s lacks %s" % [path, str(value), str(step["contains"])]
		checks.append("assert %s contains %s" % [path, str(step["contains"])])
	elif step.has("gt"):
		if not (float(value) > float(step["gt"])):
			return "assert %s: %s not > %s" % [path, str(value), str(step["gt"])]
		checks.append("assert %s > %s" % [path, str(step["gt"])])
	elif step.has("lt"):
		if not (float(value) < float(step["lt"])):
			return "assert %s: %s not < %s" % [path, str(value), str(step["lt"])]
		checks.append("assert %s < %s" % [path, str(step["lt"])])
	elif bool(step.get("is_null", false)):
		if value != null:
			return "assert %s: got %s, want null" % [path, str(value)]
		checks.append("assert %s is null" % path)
	else:
		return "assert %s: no comparison given" % path
	return ""


func _op_texts(st: Dictionary, step: Dictionary) -> String:
	var rows: Array = (st["texts"] as Object).call("collect", _host(st))
	var min_px := float(step.get("min_px", 0.0))
	if min_px > 0.0:
		rows = rows.filter(func(r: Dictionary) -> bool:
				return float(r.get("px", 0.0)) >= min_px)
	var pool := ""
	for row in rows:
		pool += str((row as Dictionary).get("text", "")) + "\n"
	var checks := st["checks"] as Array
	if step.has("contains"):
		if not pool.contains(str(step["contains"])):
			return "texts: no visible text contains %s" % str(step["contains"])
		checks.append("texts contains %s" % str(step["contains"]))
	if step.has("must_contain"):
		var wanted: Array = step["must_contain"] if typeof(step["must_contain"]) == TYPE_ARRAY \
				else [step["must_contain"]]
		for needle in wanted:
			if not pool.contains(str(needle)):
				return "texts: no visible text contains %s" % str(needle)
			checks.append("texts contains %s" % str(needle))
	if step.has("absent"):
		var banned: Array = step["absent"] if typeof(step["absent"]) == TYPE_ARRAY \
				else [step["absent"]]
		for needle in banned:
			if pool.contains(str(needle)):
				return "texts: visible text should not contain %s" % str(needle)
			checks.append("texts absent %s" % str(needle))
	return ""


func _op_interact(st: Dictionary, step: Dictionary) -> String:
	var ref := st["ref"] as Object
	var node: Node = null
	if step.has("target"):
		var found: Variant = ref.call("resolve", str(step["target"]))
		node = found as Node
	elif step.has("kind"):
		node = ref.call("find_kind", str(step["kind"]))
	if node == null:
		return "interact: no node matches %s" % str(step.get("kind",
				step.get("target", "?")))
	if not node.has_method("interact"):
		return "interact: %s has no interact method" % str(node.get_path())
	var core: Object = (st["pose"] as Object).call("player", st["flow"])
	if bool(step.get("near", false)) and core != null and node is Node2D:
		core.set("position", (node as Node2D).global_position + Vector2(0, 40))
	node.call("interact", core)
	return ""


func _op_freeze(st: Dictionary, step: Dictionary) -> void:
	var on := bool(step.get("on", true))
	for node in (st["tree"] as SceneTree).get_nodes_in_group(str(step.get("group", ""))):
		(node as Node).process_mode = Node.PROCESS_MODE_DISABLED if on \
				else Node.PROCESS_MODE_INHERIT

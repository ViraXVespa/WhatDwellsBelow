extends RefCounted

## The shot pose (protocol/shot-protocol.md): place the player,
## set the camera zoom, show or hide the space's UI chrome. This
## game is 2D and frames by window — there is no camera rig — so
## the pose works with what the spaces have: the combat core the
## hub's practice yard hosts is the player; zoom installs a
## driver-owned Camera2D for the run; chrome is the set of nodes
## the demo's pose named, plus the hub's UI control.

const CHROME_NAMES: Array[String] = ["hud", "hint", "prompt", "map_layer", "UI"]

var _camera: Camera2D


## The player the current space hosts, or null. The combat
## service's core is the one player object; spaces host it (the
## yard) or ignore it (menus, the placeholder floor).
func player(flow: Object) -> Object:
	if flow == null or not flow.has_method("combat"):
		return null
	var combat: Object = flow.call("combat")
	if combat == null or not combat.has_method("player"):
		return null
	return combat.call("player")


## Apply a pose config {px, pz, has_pose, zoom, hud} to the space
## `space` (flow for the player lookup). Returns a report the
## driver prints as marks — including applied=0 where a space has
## nothing to pose, rather than pretending.
func apply(flow: Object, space: Node, cfg: Dictionary) -> Dictionary:
	var report := {"player": 0, "zoom": 0, "hud": -1}
	var core := player(flow)
	# The yard hosts the core in its own local coordinates (it
	# draws the player from core.position as a yard child), so a
	# world-space pose converts through the yard's transform.
	var yard: Node2D = null
	if space != null:
		yard = space.find_child("PracticeYard", true, false) as Node2D
	if bool(cfg.get("has_pose", false)) and core != null:
		# px is the world X; pz is the world Y (2D — see the
		# protocol doc).
		var world := Vector2(float(cfg.get("px", 0.0)), float(cfg.get("pz", 0.0)))
		if yard != null:
			core.set("position", yard.global_transform.affine_inverse() * world)
		else:
			core.set("position", world)
		report["player"] = 1
	var zoom := float(cfg.get("zoom", 1.0))
	if space != null and space is Node2D and not is_equal_approx(zoom, 1.0):
		_camera = Camera2D.new()
		_camera.name = "ShotCamera"
		var centre := Vector2(960, 540)
		if core != null:
			centre = core.get("position") as Vector2
			if yard != null:
				centre = yard.global_transform * centre
		_camera.position = centre
		_camera.zoom = Vector2(zoom, zoom)
		space.add_child(_camera)
		_camera.make_current()
		report["zoom"] = 1
	report["hud"] = set_chrome(space, bool(cfg.get("hud", true)))
	return report


## Show or hide the space's chrome nodes; returns how many were
## found (the marks report it, so a hud flag on a chromeless
## space reads as the no-op it is).
func set_chrome(space: Node, on: bool) -> int:
	if space == null:
		return 0
	var found := 0
	for node_name in CHROME_NAMES:
		var node := space.find_child(node_name, true, false)
		if node is CanvasItem:
			(node as CanvasItem).visible = on
			found += 1
	return found

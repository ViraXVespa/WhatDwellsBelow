extends Object

## Split from hub_awning_check.gd: door_faults, _door_face_z, _door_check.

static func door_faults(lift: float) -> String:
	var t := Engine.get_main_loop() as SceneTree
	var pl := t.get_first_node_in_group("player") as Node3D
	var top: float = 1.5
	for c in pl.find_children("*", "CollisionShape3D", true, false):
		var sh: Shape3D = (c as CollisionShape3D).shape
		if sh is BoxShape3D:
			top = (c as Node3D).position.y + (sh as BoxShape3D).size.y * 0.5
	var out: PackedStringArray = PackedStringArray()
	var n: int = 0
	for c in t.root.find_children("FrontFaceCollider", "CollisionShape3D", true, false):
		n += 1
		var fault: String = _door_check(c as CollisionShape3D, top, lift)
		if fault != "":
			out.append(fault)
	if n < 2:
		out.append("door_colliders=%d<2" % n)
	return " ".join(out)

## The face art's z (the widest sprite under the collider's parent) for the door check.
static func _door_face_z(col: CollisionShape3D) -> float:
	var face_z: float = -INF
	var big: int = 0
	for s in col.get_parent().get_children():
		var sp := s as Sprite3D
		if sp != null and sp.texture != null and sp.texture.get_width() > big:  # the face art, not a lamp
			big = sp.texture.get_width()
			face_z = sp.global_position.z
	return face_z

## One door collider's fault ("" when its span covers the body height and its front clears the face art).
static func _door_check(col: CollisionShape3D, top: float, lift: float) -> String:
	var size: Vector3 = (col.shape as BoxShape3D).size
	var p: Vector3 = col.global_position + Vector3(0.0, size.y * lift, 0.0)
	var face_z: float = _door_face_z(col)
	if p.y - size.y * 0.5 > 0.05 or p.y + size.y * 0.5 < top or p.z + size.z * 0.5 < face_z - 0.005:
		return "%s:door y=[%.2f,%.2f] front=%.2f face=%.2f" % [col.get_parent().name, p.y - size.y * 0.5, p.y + size.y * 0.5, p.z + size.z * 0.5, face_z]
	return ""

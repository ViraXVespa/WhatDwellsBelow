extends Object

## Split from hub_shadow_check.gd: faults, _check_prop, prop_fault....

const Build := preload("res://scripts/world/camp_build.gd")
const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")
const T := preload("res://scripts/data/tunables.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")

static var _rows: PackedStringArray = PackedStringArray()

## Mark centre at least this far (m) along SUN_AWAY from the feet; at most this share of mark samples on the face.
const MIN_AWAY := 0.12
const MAX_ON_FACE := 0.2

static func faults(props: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	var seen: PackedStringArray = PackedStringArray()
	for n in props:
		var kind: String = str(n.get("kind"))
		if not Build.MARKED.has(kind) or seen.has(kind):
			continue
		seen.append(kind)
		var why: String = _check_prop(n)
		if why != "":
			out.append(kind + ":" + why)
	for k: String in Build.MARKED:
		if not seen.has(k):
			out.append(k + ":missing")
	return ",".join(out)

## One prop's fault ("" when it passes); appends the FAIL row for the report.
static func _check_prop(n: Node) -> String:
	var spr: Sprite3D = n.get("spr") as Sprite3D
	var lit: Node = (n as Node).get_node_or_null("ActorLit")
	var cam: Camera3D = (n as Node).get_viewport().get_camera_3d()
	var why: String = "no_mark"
	if spr != null and lit != null and cam != null:
		why = prop_fault(n as Node3D, spr, (lit.get("marks") as Array)[0] as MeshInstance3D, cam)
	if why != "":
		_rows.append("%s FAIL %s" % [str(n.get("kind")), why])
	return why

## "" when the mark is fine, else the first rule it breaks (and its numbers).
static func prop_fault(prop: Node3D, spr: Sprite3D, mark: MeshInstance3D, cam: Camera3D) -> String:
	if mark == null or not mark.visible or mark.mesh == null:
		return "hidden"
	var box: AABB = mark.global_transform * mark.mesh.get_aabb()
	if box.size.y > 0.05 or absf(box.position.y - T.FLOOR_Y) > 0.05:
		return "off_ground y=%.2f" % box.position.y
	var feet := Vector2(prop.global_position.x, prop.global_position.z)
	var mid: Vector3 = box.get_center()
	var away: float = (Vector2(mid.x, mid.z) - feet).dot(K.SUN_AWAY)
	if away < MIN_AWAY:
		return "not_sun_side away=%.2f" % away
	var face: Rect2 = face_rect(spr, cam)
	var share: float = _face_share(mark, face, cam)
	_rows.append("%s away=%.2f on_face=%.2f" % [str(prop.get("kind")), away, share])
	if share > MAX_ON_FACE:
		return "on_face share=%.2f away=%.2f" % [share, away]
	return ""

## Share of the mark's sampled surface points that land on the prop's own visible face.
static func _face_share(mark: MeshInstance3D, face: Rect2, cam: Camera3D) -> float:
	var verts: PackedVector3Array = mark.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var xf: Transform3D = mark.global_transform
	var on: int = 0
	var all: int = 0
	for i in 11:
		for j in 11:
			var u: float = float(i) / 10.0
			var v: float = float(j) / 10.0
			var p: Vector3 = (xf * verts[0]).lerp(xf * verts[1], u).lerp((xf * verts[3]).lerp(xf * verts[2], u), v)
			all += 1
			if face.has_point(cam.unproject_position(p)):
				on += 1
	return float(on) / float(maxi(all, 1))

## The sprite's opaque span (Soles) on screen.
static func face_rect(spr: Sprite3D, cam: Camera3D) -> Rect2:
	var span: Vector4 = Soles._span(spr.texture)
	var lb: AABB = spr.get_aabb()
	var x0: float = lerpf(lb.position.x, lb.end.x, span.x)
	var x1: float = lerpf(lb.position.x, lb.end.x, span.z)
	var y0: float = lerpf(lb.end.y, lb.position.y, span.w)
	var y1: float = lerpf(lb.end.y, lb.position.y, span.y)
	var xf: Transform3D = spr.global_transform
	var r := Rect2(cam.unproject_position(xf * Vector3(x0, y0, 0.0)), Vector2.ZERO)
	for c in [Vector3(x1, y0, 0.0), Vector3(x1, y1, 0.0), Vector3(x0, y1, 0.0)]:
		r = r.expand(cam.unproject_position(xf * c))
	return r

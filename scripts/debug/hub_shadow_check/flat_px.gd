extends Object

## Rendered shade-level check: every ground point inside a building shadow polygon (hub_hulls.gd), including the ring
## against the wall base, must be ONE shade level. Buildings and sprites hidden, the ground drawn twice with force_draw:
## as is, and with a white light texture and no hulls (pure albedo). Their ratio is the light factor; inside a hull it
## must sit within TOL of shade_l: higher is a lit gap (the warm sun once read as a lamp pool), lower is two shadows
## stacking. plant "bake": hull_n 0 (bake contour only), which must fail.

const Hulls := preload("res://scripts/graphics/light_rt/hub_hulls.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")
const Chunky := preload("res://scripts/graphics/chunky.gd")
const SHADE_L := 0.46  # ground_shader.gd shade_l default
const TOL := 0.1
const STEP := 0.05
const LIT := 0  # lit points allowed per hull (a gap is lit ground inside the shadow)
const BAD := 0.01  # share of points allowed off level per hull

static func _flat_collect(root: Node) -> Dictionary:
	var mats: Array = []
	var y := 0.0
	var hid: Array = []
	var foot: Array = []
	var grounds: Array = root.get_tree().get_nodes_in_group("hub_ground")
	for n in root.find_children("*", "VisualInstance3D", true, false):
		var v: VisualInstance3D = n as VisualInstance3D
		if grounds.any(func(gn: Node) -> bool: return v.is_ancestor_of(gn)):
			continue
		y = maxf(y, _flat_visit(v, mats, hid, foot))
	return {"mats": mats, "hid": hid, "foot": foot, "y": y}

## One visible node: a ground mesh contributes its shader + height, anything else is hidden (its footprint kept).
## Returns the ground height (0.0 when the node is not ground).
static func _flat_visit(v: VisualInstance3D, mats: Array, hid: Array, foot: Array) -> float:
	if v.is_in_group("hub_ground"):
		var m: ShaderMaterial = (v as MeshInstance3D).material_override as ShaderMaterial
		if m and m.get_shader_parameter("hull_n") != null:
			mats.append(m)
		return v.global_position.y
	if v.visible and v is GeometryInstance3D:
		var bb: AABB = v.global_transform * v.get_aabb()
		if v is MeshInstance3D and (v as MeshInstance3D).mesh is ArrayMesh and bb.size.y >= 0.2:
			foot.append(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(0.05))
		v.visible = false
		hid.append(v)
	return 0.0

static func _flat_capture(root: Node, mats: Array, plant: String) -> Array:
	var keep: Array = mats.map(func(m: ShaderMaterial) -> Array: return [m.get_shader_parameter("light_tex"), m.get_shader_parameter("hull_n"), m.get_shader_parameter("pool_n")])
	var sv: Variant = mats[0].get_shader_parameter("shade_l")
	if sv == null:
		sv = RenderingServer.shader_get_parameter_default(mats[0].shader.get_rid(), "shade_l")
	var shade: float = sv if sv != null else SHADE_L
	for m in mats:
		m.set_shader_parameter("pool_n", 0)  # lantern pools are added light, not a shade level
	if plant == "bake":
		for m in mats:
			m.set_shader_parameter("hull_n", 0)
	RenderingServer.force_draw(false)
	var a: Image = root.get_viewport().get_texture().get_image()
	var white: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	for m in mats:
		m.set_shader_parameter("light_tex", ImageTexture.create_from_image(white))
		m.set_shader_parameter("hull_n", 0)
	RenderingServer.force_draw(false)
	var b: Image = root.get_viewport().get_texture().get_image()
	for i in mats.size():
		mats[i].set_shader_parameter("light_tex", keep[i][0])
		mats[i].set_shader_parameter("hull_n", keep[i][1])
		mats[i].set_shader_parameter("pool_n", keep[i][2] if keep[i][2] != null else 0)
	return [a, b, shade]

## The capture both _flat_score and _flat_score_hull read: the two renders, the play camera, the building
## footprints, the ground height, the cell size and the shade level.
## One ground point's light factor (shaded render over pure albedo), or -1 when the point is skipped.
static func _flat_sample(cap: Dictionary, h: PackedVector2Array, q: Vector2) -> float:
	var foot: Array = cap["foot"]
	var g: float = cap["g"]
	if foot.any(func(f: Rect2) -> bool: return f.has_point(q)) or not _deep(h, q, g):
		return -1.0
	var cam: Camera3D = cap["cam"]
	var a: Image = cap["a"]
	var b: Image = cap["b"]
	var y: float = cap["y"]
	var s: Vector2 = cam.unproject_position(Vector3(q.x, y, q.y))
	if cam.is_position_behind(Vector3(q.x, y, q.y)) or not Rect2(Vector2.ZERO, Vector2(a.get_size() - Vector2i.ONE)).has_point(s):
		return -1.0
	var lb: float = b.get_pixelv(s).get_luminance()
	if lb < 0.05:
		return -1.0
	return a.get_pixelv(s).get_luminance() / lb

static func _flat_score_hull(h: PackedVector2Array, hi: int, cap: Dictionary) -> Array:
	var r := Rect2(h[0], Vector2.ZERO)
	for p in h:
		r = r.expand(p)
	var tot := 0
	var off := 0
	var lit := 0
	var rs: Array = []
	var shade: float = cap["shade"]
	var x := r.position.x
	while x < r.end.x:
		var z := r.position.y
		while z < r.end.y:
			var q := Vector2(x, z)
			z += STEP
			var ratio: float = _flat_sample(cap, h, q)
			if ratio < 0.0:
				continue
			tot += 1
			rs.append(ratio)
			if ratio > shade + TOL:
				lit += 1
			if absf(ratio - shade) > TOL:
				off += 1
		x += STEP
	if tot > 0 and (float(off) / tot > BAD or lit > LIT):
		rs.sort()
		return ["h%d=%d/%d lit%d med%.2f p5 %.2f p95 %.2f sh%.2f" % [hi, off, tot, lit, rs[int(tot / 2.0)], rs[int(tot / 20.0)], rs[int(tot * 19 / 20.0)], shade], tot]
	return ["", tot]

static func _flat_score(hs: Array, cap: Dictionary) -> Dictionary:
	var bad := PackedStringArray()
	var used := 0
	for hi in hs.size():
		var h: PackedVector2Array = hs[hi]
		var scored: Array = _flat_score_hull(h, hi, cap)
		used += int(scored[1])
		if str(scored[0]) != "":
			bad.append(str(scored[0]))
	return {"bad": bad, "used": used}

static func run(plant: String = "") -> String:
	var root: Node = Touch.scene_host()
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var hs: Array = Hulls.build(root)
	var g: float = Chunky.GRID_M
	var collected: Dictionary = _flat_collect(root)
	var mats: Array = collected["mats"]
	var hid: Array = collected["hid"]
	var foot: Array = collected["foot"]
	var y: float = collected["y"]
	if mats.is_empty():
		for v in hid:
			v.visible = true
		return "no_ground"
	var captured: Array = _flat_capture(root, mats, plant)
	var a: Image = captured[0]
	var b: Image = captured[1]
	var shade: float = captured[2]
	for v in hid:
		v.visible = true
	var scored: Dictionary = _flat_score(hs, {"a": a, "b": b, "cam": cam, "foot": foot, "y": y, "g": g, "shade": shade})
	var bad: PackedStringArray = scored["bad"]
	var used: int = scored["used"]
	if used < 50:
		return "no_points"
	return ", ".join(bad)

## q inside the convex hull h by at least m (positive-area hull: inside is left of every edge).
static func _deep(h: PackedVector2Array, q: Vector2, m: float) -> bool:
	for i in h.size():
		var e: Vector2 = (h[(i + 1) % h.size()] - h[i]).normalized()
		if -e.orthogonal().dot(q - h[i]) < m:
			return false
	return true

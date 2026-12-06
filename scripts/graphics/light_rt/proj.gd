extends Object

## Split from hub_shadow.gd: _hub_project_mesh, _hub_project_sprite, _hub_fill....

const HubCast := preload("res://scripts/graphics/light_rt/hub_cast.gd")
const Roof := preload("res://scripts/graphics/light_rt/hub_roof.gd")

static func _hub_project_mesh(img: Image, org: Vector2, sub: float, node: MeshInstance3D, ctx: Dictionary) -> int:
	var xf: Transform3D = node.global_transform
	var wrote: int = 0
	for si in node.mesh.get_surface_count():
		var arrays: Array = node.mesh.surface_get_arrays(si)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var raw = arrays[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = raw if raw != null else PackedInt32Array()
		var n: int = idx.size() if raw != null else verts.size()
		var t: int = 0
		while t + 2 < n:
			var w: Array[Vector3] = []
			for k in 3:
				w.append(xf * verts[idx[t + k] if raw != null else t + k])
			wrote += _hub_fill(img, org, sub, w, ctx)
			t += 3
	return wrote

## A Sprite3D is an opaque quad (the building art): two triangles from its local bounds.
static func _hub_project_sprite(img: Image, org: Vector2, sub: float, spr: Sprite3D, ctx: Dictionary) -> int:
	var lb: AABB = spr.get_aabb()
	var xf: Transform3D = spr.global_transform
	var p0: Vector3 = xf * Vector3(lb.position.x, lb.position.y, 0.0)
	var p1: Vector3 = xf * Vector3(lb.end.x, lb.position.y, 0.0)
	var p2: Vector3 = xf * Vector3(lb.end.x, lb.end.y, 0.0)
	var p3: Vector3 = xf * Vector3(lb.position.x, lb.end.y, 0.0)
	return _hub_fill(img, org, sub, [p0, p1, p2], ctx) + _hub_fill(img, org, sub, [p0, p2, p3], ctx)

## Fills one projected triangle at pixel centres (closed edges, so neighbours leave no cracks). The caster height is
## interpolated per pixel and sets the shade, so a shadow is darkest at the wall and lightens toward its tip. Inside a
## receiver roof the triangle is read where the ray meets the roof (pixel + Roof.shift(roof height)), above it only.
static func _hub_fill(img: Image, org: Vector2, sub: float, w: Array, ctx: Dictionary) -> int:
	var a: Vector2 = _hub_ground(w[0])
	var b: Vector2 = _hub_ground(w[1])
	var c: Vector2 = _hub_ground(w[2])
	var area: float = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
	if absf(area) < 0.0001:
		return 0
	var recv: Array = ctx["recv"]
	var back: Vector2 = Roof.shift(Roof.reach(recv))
	var px0: int = clampi(int(floor((minf(a.x, minf(b.x, c.x)) - back.x - org.x) * sub)) - 1, 0, img.get_width() - 1)
	var px1: int = clampi(int(ceil((maxf(a.x, maxf(b.x, c.x)) - org.x) * sub)) + 1, 0, img.get_width())
	var pz0: int = clampi(int(floor((minf(a.y, minf(b.y, c.y)) - back.y - org.y) * sub)) - 1, 0, img.get_height() - 1)
	var pz1: int = clampi(int(ceil((maxf(a.y, maxf(b.y, c.y)) - org.y) * sub)) + 1, 0, img.get_height())
	var top: float = ctx["top"]
	var cap: float = ctx["cap"]
	var wrote: int = 0
	for y in range(pz0, pz1):
		var wz: float = org.y + (float(y) + 0.5) / sub
		for x in range(px0, px1):
			var wx: float = org.x + (float(x) + 0.5) / sub
			if _hub_in(ctx["skip"], wx, wz):
				continue
			var rp: Dictionary = _roof_point(recv, wx, wz)
			var g: Vector2 = rp["g"]
			var floor_h: float = rp["floor_h"]
			var l: Vector3 = _bary(a, b, c, g, area)
			if l.x < -0.0001 or l.y < -0.0001 or l.z < -0.0001:
				continue
			var h: float = maxf(0.0, l.x * w[0].y + l.y * w[1].y + l.z * w[2].y)
			if bool(rp["on_roof"]) and h <= floor_h + 0.001:
				continue
			var shade: float = HubCast.shade_at(minf(h, cap) / top)
			wrote += _darken(img, x, y, shade)
	return wrote

## Barycentric weights of g in triangle a/b/c (area is its signed double area).
static func _bary(a: Vector2, b: Vector2, c: Vector2, g: Vector2, area: float) -> Vector3:
	var l0: float = ((b.x - g.x) * (c.y - g.y) - (c.x - g.x) * (b.y - g.y)) / area
	var l1: float = ((c.x - g.x) * (a.y - g.y) - (a.x - g.x) * (c.y - g.y)) / area
	return Vector3(l0, l1, 1.0 - l0 - l1)

## Ground point of a pixel under a receiver roof: the ray meets the roof there, so the point shifts
## with the roof height; on open ground it is the pixel itself. Returns g, floor_h, on_roof.
static func _roof_point(recv: Array, wx: float, wz: float) -> Dictionary:
	var g := Vector2(wx, wz)
	var floor_h: float = 0.0
	var on_roof: bool = false
	if not recv.is_empty():
		var roof: Dictionary = Roof.at(recv, wx, wz)
		if not roof.is_empty():
			floor_h = Roof.height(roof, wz)
			g += Roof.shift(floor_h)
			on_roof = true
	return {"g": g, "floor_h": floor_h, "on_roof": on_roof}

## Darken one pixel to at most shade; returns 1 when it wrote.
static func _darken(img: Image, x: int, y: int, shade: float) -> int:
	var col: Color = img.get_pixel(x, y)
	if col.r > shade:
		img.set_pixel(x, y, Color(minf(col.r, shade), minf(col.g, shade), minf(col.b, shade), 1.0))
		return 1
	return 0

static func _hub_in(rects: Array, wx: float, wz: float) -> bool:
	for r: Rect2 in rects:
		if wx >= r.position.x and wx <= r.end.x and wz >= r.position.y and wz <= r.end.y:
			return true
	return false

static func _hub_ground(v: Vector3) -> Vector2:
	var h: float = maxf(v.y, 0.0) * HubCast.REACH
	return Vector2(v.x + HubCast.AWAY.x * h, v.z + HubCast.AWAY.y * h)

extends Object

## Split from mark_matrix.gd: foot_faults, _foot_check, _grounded_fault....

const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")
const T := preload("res://scripts/data/tunables.gd")
const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")

static var last_gaps: Array[float] = [0.0, 0.0]

const CELL := K.GRID_M
const RAISED := K.RAISED_M / K.GRID_M
const TOL := 1.25  # one texel cell plus sub-cell pin rounding (camera drop at 1/82.6 m cells)
## Most a grounded pin tucks under its boot, in cells (Geo: 2-3 sprite px + 2 cells) plus one cell of snap.
const TUCK := 6.0
const LIFT_K := 0.5
const MIN_GAP := 0.5
const REACH_K := 3.0

## Per foot, measured on the LIVE mark mesh (lit._process just ran): the foot's sole texel mapped through the
## quad's triangles (as the GPU interpolates UV) to the ground, projected, vs the foot's own screen pixel (flip_h
## honoured). Grounded: within TOL cells. Raised: gap matching its lift. Plants move the drawn mesh itself.
static func foot_faults(lit: Node, spr: Sprite3D, cam: Camera3D, tex: Texture2D, plant: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	lit._process(0.0)
	var m: MeshInstance3D = lit.marks[0]
	if not m.visible or m.mesh == null:
		return PackedStringArray(["no_mark"])
	var arr: Array = m.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var xf: Transform3D = m.global_transform
	if plant == "offset":
		xf.origin += Vector3(0.0, 0.0, 3.0 * CELL)
	var s: Vector4 = Soles._soles(tex)
	var tw: float = tex.get_width()
	var th: float = tex.get_height()
	var px: float = spr.pixel_size
	var sole_y: float = maxf(s.y, s.w)
	var c0: Vector3 = Vector3(spr.global_position.x, T.FLOOR_Y, spr.global_position.z)
	var cell: float = cam.unproject_position(c0).distance_to(cam.unproject_position(c0 + Vector3(CELL, 0.0, 0.0)))
	for f in 2:
		var fault: String = _foot_check(f, xf, vs, uv, spr, cam, s, tw, th, px, sole_y, cell, plant)
		if fault != "":
			out.append(fault)
	return out

## One foot's fault ("" when it passes): grounded pins attach, raised feet show a lift-sized gap.
static func _foot_check(f: int, xf: Transform3D, vs: PackedVector3Array, uv: PackedVector2Array, spr: Sprite3D, cam: Camera3D, s: Vector4, tw: float, th: float, px: float, sole_y: float, cell: float, plant: String) -> String:
	var tx: float = (s.x if f == 0 else s.z) + 0.5
	var ty: float = (s.y if f == 0 else s.w) + 0.5
	var lift: float = (sole_y - ty + 0.5) * px / CELL
	var hit: Vector3 = xf * _uv_world(vs, uv, Vector2(tx / tw, minf(ty, sole_y + 0.5) / th))
	var foot: Vector2 = cam.unproject_position(_foot_world(spr, tx, ty, tw, th))
	var mark: Vector2 = cam.unproject_position(hit)
	if plant == "glue" and lift >= RAISED:
		mark = foot  # a raised foot glued to its mark
	var gap: float = foot.distance_to(mark) / maxf(cell, 0.01)
	var lifted: float = foot.distance_to(cam.unproject_position(_foot_world(spr, tx, sole_y + 0.5, tw, th))) / maxf(cell, 0.01)
	var foot_name: String = "L" if f == 0 else "R"
	last_gaps[f] = gap
	var dx: float = (mark.x - foot.x) / maxf(cell, 0.01)
	var dy: float = (mark.y - foot.y) / maxf(cell, 0.01)
	if lift < RAISED:
		return _grounded_fault(foot_name, gap, dx, dy)
	return _raised_fault(foot_name, gap, lifted)

## Grounded: the pin may tuck up-screen under the boot (Geo tuck, hidden by the boot) but never sit below
## it or beside it; what the eye sees is checked on rendered pixels (feet_px.gd).
static func _grounded_fault(foot_name: String, gap: float, dx: float, dy: float) -> String:
	if dy > TOL or dy < -TUCK or absf(dx) > 2.0 * TOL:
		return "%s_detached gap=%.1f dx=%.1f dy=%.1f" % [foot_name, gap, dx, dy]
	return ""

## Raised: a gap at least half the lift and at most lift plus its sun reach (REACH_K lifts; the shadow of a
## lifted point lands along the light as well as below it).
static func _raised_fault(foot_name: String, gap: float, lifted: float) -> String:
	if gap < maxf(MIN_GAP, LIFT_K * lifted) or gap > REACH_K * lifted + TOL:
		return "%s_raised gap=%.1f want=%.1f" % [foot_name, gap, lifted]
	return ""

## Ground point of a texture UV on the mark quad (verts 0..3, triangles 0-1-2 and 0-2-3, affine per triangle).
static func _uv_world(vs: PackedVector3Array, uv: PackedVector2Array, at: Vector2) -> Vector3:
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector2 = uv[tri[0]]
		var b: Vector2 = uv[tri[1]]
		var c: Vector2 = uv[tri[2]]
		var w: Vector3 = _bary(at, a, b, c)
		if w.x >= -1e-4 and w.y >= -1e-4 and w.z >= -1e-4:
			return vs[tri[0]] * w.x + vs[tri[1]] * w.y + vs[tri[2]] * w.z
	return vs[0]

static func _bary(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0: Vector2 = b - a
	var v1: Vector2 = c - a
	var v2: Vector2 = p - a
	var d: float = v0.x * v1.y - v1.x * v0.y
	if absf(d) < 1e-9:
		return Vector3(-1, -1, -1)
	var v: float = (v2.x * v1.y - v1.x * v2.y) / d
	var w: float = (v0.x * v2.y - v2.x * v0.y) / d
	return Vector3(1.0 - v - w, v, w)

static func _foot_world(spr: Sprite3D, tx: float, ty: float, tw: float, th: float) -> Vector3:
	var ox: float = spr.offset.x - (tw * 0.5 if spr.centered else 0.0)
	var oy: float = spr.offset.y - (th * 0.5 if spr.centered else 0.0)
	var cam: Camera3D = spr.get_viewport().get_camera_3d()
	var axis: Vector3 = cam.global_transform.basis.x
	var g: float = (tw - tx) if spr.flip_h else tx
	return spr.global_position + axis * (ox + g) * spr.pixel_size + Vector3(0.0, (oy + th - ty) * spr.pixel_size, 0.0)

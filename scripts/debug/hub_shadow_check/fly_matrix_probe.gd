extends Object

## Split from fly_matrix.gd: probe, _fly_case_why, _fly_gap_why....

const Emis := preload("res://scripts/graphics/actor_lit/lit_emis.gd")
const Geo := preload("res://scripts/graphics/actor_lit/lit_geo.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")
const T := preload("res://scripts/data/tunables.gd")
const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")

const CELL := K.GRID_M
const MIN_GAP := 0.5

## One laid frame: [ok, gap_cells, along_m, lateral_m, scale, alpha, lift, why].
static func probe(body: Node3D, cam: Camera3D, lay: bool = true) -> Dictionary:
	var lit: Node = body.get_node("ActorLit")
	if lay:
		lit._process(1.0 / 60.0)
	# A glow body returns its node to the pool, so an empty slot is the hidden mark.
	var m: MeshInstance3D = lit.marks[0] as MeshInstance3D
	var out := {"why": ""}
	var rule: String = Emis.rule_of(body)
	if m == null or not m.visible or m.mesh == null:
		out.why = "hidden"
		return out
	var spr: Sprite3D = lit.spr
	var tex: Texture2D = spr.texture
	var s: Vector4 = Soles._soles(tex)
	var sole: Vector3 = Geo._sole_world(lit, Vector2((s.x + s.z) * 0.5, maxf(s.y, s.w)), Vector2(tex.get_width(), tex.get_height()))
	var p: Vector3 = body.global_position
	var c0: Vector3 = Vector3(p.x, T.FLOOR_Y, p.z)
	var cell: float = cam.unproject_position(c0).distance_to(cam.unproject_position(c0 + Vector3(CELL, 0.0, 0.0)))
	var box: AABB = m.global_transform * m.mesh.get_aabb()
	var top: float = INF
	for i in 8:
		top = minf(top, cam.unproject_position(box.get_endpoint(i) * Vector3(1, 0, 1)).y)
	var dir: Vector2 = lit._biased(lit._away_at[0])
	var c: Vector3 = box.get_center()
	var off: Vector2 = Vector2(c.x - p.x, c.z - p.z)
	out.gap = (top - cam.unproject_position(sole).y) / maxf(cell, 0.01)
	out.along = off.dot(dir)
	out.lateral = absf(off.dot(Vector2(-dir.y, dir.x)))
	out.half = maxf(box.size.x, box.size.z) * 0.5
	out.scale = m.global_transform.basis.x.length()
	out.alpha = (m.material_override as ShaderMaterial).get_shader_parameter("shade").a
	out.lift = float(lit.get("lift"))
	var want: Vector3 = Vector3(p.x, T.FLOOR_Y, p.z) + Vector3(dir.x, 0.0, dir.y) * Geo._reach(out.lift, lit._stretch_at[0], lit._src_at[0])
	out.stale = m.global_transform.origin.distance_to(want) / CELL
	return out

static func _fly_case_why(kind: String, r: Dictionary, last: Dictionary) -> String:
	var why: String = r.why
	if str(K.GLOW.get(kind, "")) == "glow":
		return "" if why == "hidden" else "glow_casts"  # an all-glow body (wisp) casts no mark
	if why != "":
		return why
	why += _fly_gap_why(r)
	why += _fly_falloff_why(r, last)
	why += _fly_along_why(r, last)
	return why

## Attached to the body, or off to the side of it.
static func _fly_gap_why(r: Dictionary) -> String:
	var why := ""
	if r.gap < MIN_GAP:
		why = "attached gap=%.1f" % r.gap
	if r.lift <= 0.0 or r.lateral > r.half + CELL:
		why += " off_body lat=%.2f" % r.lateral
	return why

## The mark must detach further, shrink and dim as the flyer climbs between frames.
static func _fly_falloff_why(r: Dictionary, last: Dictionary) -> String:
	if last.is_empty():
		return ""
	if r.gap <= last.gap or r.scale > last.scale or r.alpha > last.alpha or r.along <= last.along:
		return " no_falloff gap=%.1f/%.1f s=%.2f/%.2f a=%.2f/%.2f" % [last.gap, r.gap, last.scale, r.scale, last.alpha, r.alpha]
	return ""

## The mark travels along the light 0.4-1.4x the lift per unit of lift.
static func _fly_along_why(r: Dictionary, last: Dictionary) -> String:
	if last.is_empty():
		return ""
	var d: float = (r.along - last.along) / maxf(r.lift - last.lift, 1e-3)
	if d < 0.4 or d > 1.4:
		return " along/lift=%.2f" % d
	return ""

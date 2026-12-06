extends Object

## Split from actor_lit.gd: _place, _biased.

const Pool := preload("res://scripts/graphics/actor_lit/lit_pool.gd")
const Emis := preload("res://scripts/graphics/actor_lit/lit_emis.gd")
const Geo := preload("res://scripts/graphics/actor_lit/lit_geo.gd")
const Hulls := preload("res://scripts/graphics/light_rt/hub_hulls.gd")
const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")
const T := preload("res://scripts/data/tunables.gd")
const Slots := preload("res://scripts/graphics/actor_lit/slots.gd")

static func _place(host: Node, tex: Texture2D, feet: Vector2) -> void:
	var t0: int = host._mark_t()
	var t_sole: int = host._mark_t()
	var soles: Vector4 = Soles._soles(tex)
	host._mark_us(9, t_sole)
	var tw: float = float(maxi(1, tex.get_width()))
	var th: float = float(maxi(1, tex.get_height()))
	var px: float = host.spr.pixel_size
	# Both pins on the grounded (lowest) sole row: a raised foot keeps its x but not its lift, so it shows a gap
	# above the mark in proportion to the lift (hub_shadow_check/mark_matrix.gd).
	var sole_y: float = maxf(soles.y, soles.w)
	var up: float = K.RAISED_M / maxf(host.spr.pixel_size, 1e-5)
	var gl: bool = _foot_grounded(soles.y, sole_y, up, host.plant_flat)
	var gr: bool = _foot_grounded(soles.w, sole_y, up, host.plant_flat)
	# A grounded foot pins at its own sole (contact) row; the shader (lit_k feet) casts its rows from there.
	var t_pin: int = host._mark_t()
	var tex_size := Vector2(tw, th)
	var fl: Vector2 = Geo.pin_xz(host, Vector2(soles.x, soles.y if gl else sole_y), tex_size, gl, feet)
	var fr: Vector2 = Geo.pin_xz(host, Vector2(soles.z, soles.w if gr else sole_y), tex_size, gr, feet)
	var air: Dictionary = _air_lift(host, soles, tex_size, Vector4(fl.x, fl.y, fr.x, fr.y), feet)
	host.lift = float(air["lift"])
	fl = air["fl"]
	fr = air["fr"]
	host._mark_us(10, t_pin)
	var s_air: float = clampf(1.0 - host.lift / K.AIR_S_M, K.AIR_S_MIN, 1.0)
	var a_air: float = clampf(1.0 - host.lift / K.AIR_A_M, K.AIR_A_MIN, 1.0)
	var origin: Vector3 = Vector3(feet.x, T.FLOOR_Y, feet.y)
	var scale: float = _ink_scale(host)
	var glow: bool = Emis.rule_of(host.get_parent()) == "glow"
	host._mark_us(2, t0)
	## One frame's placement state for every slot: the sticker, its pins, and the air/scale/glow lifts.
	var frame: Dictionary = {
		"tex": tex, "soles": soles, "pins": Vector4(fl.x, fl.y, fr.x, fr.y), "px": px,
		"feet": feet, "origin": origin, "s_air": s_air, "a_air": a_air, "scale": scale, "glow": glow,
	}
	for slot in K.MARK_N:
		_place_slot(host, slot, frame)

static func _foot_grounded(sole: float, sole_y: float, up: float, plant_flat: bool) -> bool:
	return sole_y - sole < up and not (plant_flat and sole < sole_y)

static func _air_lift(host: Node, soles: Vector4, tex_size: Vector2, pins: Vector4, feet: Vector2) -> Dictionary:
	var lift: float = 0.0
	var fl := Vector2(pins.x, pins.y)
	var fr := Vector2(pins.z, pins.w)
	var sole_y: float = maxf(soles.y, soles.w)
	var kind: Variant = host.get_parent().get("move_kind")
	if host.air_force or kind == "fly" or kind == "hop":
		# Straight-down pins (no camera drop, no tuck): the mark stays under the body, detached by the altitude.
		var wl: Vector3 = Geo._sole_world(host, Vector2(soles.x, sole_y), tex_size)
		var wr: Vector3 = Geo._sole_world(host, Vector2(soles.z, sole_y), tex_size)
		if minf(wl.y, wr.y) - T.FLOOR_Y > K.AIR_MIN:
			lift = minf(wl.y, wr.y) - T.FLOOR_Y
			fl = Geo.air_pin(host, Vector2(soles.x, sole_y), tex_size, feet)
			fr = Geo.air_pin(host, Vector2(soles.z, sole_y), tex_size, feet)
	return {"lift": lift, "fl": fl, "fr": fr}

static func _ink_scale(host: Node) -> float:
	var ink: float = 0.0
	if App.in_dungeon:
		for slot in K.MARK_N:
			if host._alpha_at[slot] >= K.HIDE_A:
				ink += host._alpha_at[slot]
	if App.in_dungeon and host._ink_budget > 0.001 and ink > host._ink_budget:
		return host._ink_budget / ink
	return 1.0

static func _place_slot(host: Node, slot: int, frame: Dictionary) -> void:
	var glow: bool = frame["glow"]
	var live: bool = host._alpha_at[slot] >= K.HIDE_A and not glow
	if not live:
		Pool._release(host, slot)
		return
	var node: MeshInstance3D = host.marks[slot]
	if node == null:
		node = Pool._claim(host, slot)
	var dir: Vector2 = _biased(host, host._away_at[slot])
	Slots._sync_slot(host, slot, dir, frame)
	var ts: int = host._mark_t()
	var at: Vector3 = frame["origin"]
	if host.lift > 0.0:
		var run: Vector2 = dir * Geo._reach(host.lift, host._stretch_at[slot], host._src_at[slot])
		at += Vector3(run.x, 0.0, run.y)
	var s_air: float = frame["s_air"]
	node.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(s_air, 1.0, s_air)), at)
	_apply_shade(host, slot, node, float(frame["scale"]), float(frame["a_air"]))
	node.visible = true
	host._mark_us(6, ts)

static func _apply_shade(host: Node, slot: int, node: MeshInstance3D, scale: float, a_air: float) -> void:
	var shade_mat: ShaderMaterial = node.material_override as ShaderMaterial
	if shade_mat == null:
		return
	_push_shade(shade_mat, host, slot, scale, a_air)
	_push_sun(shade_mat, host, slot)
	_push_hull(shade_mat, host, slot)
	_push_grid(shade_mat, host, slot)

## The mark's shade colour (alpha is the slot alpha, scaled by the ink budget and the air fade).
static func _push_shade(shade_mat: ShaderMaterial, host: Node, slot: int, scale: float, a_air: float) -> void:
	var shown: float = host._alpha_at[slot] * scale * a_air
	var shade: Color = Color(0.02, 0.02, 0.02, shown)
	if not host._shade_set[slot] or shade != host._shade_at[slot]:
		shade_mat.set_shader_parameter("shade", shade)
		host._shade_at[slot] = shade
		host._shade_set[slot] = true

## Slot 0 cancels the hub sun in the dungeon; outside it, the sun is the mark.
static func _push_sun(shade_mat: ShaderMaterial, host: Node, slot: int) -> void:
	var sun_c: float = 1.0 if slot == 0 and not App.in_dungeon else 0.0
	if sun_c != host._sun_at[slot]:
		shade_mat.set_shader_parameter("sun_cancel", sun_c)
		host._sun_at[slot] = sun_c

## Slot 0 rebinds the hull mask when the hull set changed.
static func _push_hull(shade_mat: ShaderMaterial, host: Node, slot: int) -> void:
	if slot == 0 and host._hull_n != Hulls._n:
		Hulls.bind(shade_mat)
		host._hull_n = Hulls._n

## The hub grid overlay, on hub cells only.
static func _push_grid(shade_mat: ShaderMaterial, host: Node, slot: int) -> void:
	var grid_v: float = K.HUB_GRID if K.on_grid() else 0.0
	if grid_v != host._grid_at[slot]:
		shade_mat.set_shader_parameter("grid", grid_v)
		host._grid_at[slot] = grid_v

static func _biased(_host: Node, away: Vector2) -> Vector2:
	# Keep a little Z so a side-on light does not flatten the quad.
	# Sign follows the light so a source toward the camera can cast up-screen.
	var dir: Vector2 = away
	if dir.length_squared() < 0.0004:
		dir = K.SUN_AWAY
	else:
		dir = dir.normalized()
	if absf(dir.y) < K.MIN_DOWN:
		dir.y = K.MIN_DOWN if dir.y >= 0.0 else -K.MIN_DOWN
	return dir.normalized()

## Fill the pin and sun-quad caches for the sticker's current frame. Gameplay lays then only look up.
static func warm(host: Node) -> void:
	var spr: Sprite3D = _warm_sprite(host)
	if spr == null:
		return
	var body: Node3D = host.get_parent() as Node3D
	if body == null:
		return
	Soles.warm()
	var tex: Texture2D = spr.texture
	var soles: Vector4 = Soles._soles(tex)
	var tw: float = float(maxi(1, tex.get_width()))
	var th: float = float(maxi(1, tex.get_height()))
	var px: float = spr.pixel_size
	var sole_y: float = maxf(soles.y, soles.w)
	var up: float = K.RAISED_M / maxf(px, 1e-5)
	var gl: bool = _foot_grounded(soles.y, sole_y, up, host.plant_flat)
	var gr: bool = _foot_grounded(soles.w, sole_y, up, host.plant_flat)
	var feet: Vector2 = Vector2(body.global_position.x, body.global_position.z)
	var tex_size := Vector2(tw, th)
	var fl: Vector2 = Geo.pin_xz(host, Vector2(soles.x, soles.y if gl else sole_y), tex_size, gl, feet)
	var fr: Vector2 = Geo.pin_xz(host, Vector2(soles.z, soles.w if gr else sole_y), tex_size, gr, feet)
	Geo.sun_mesh(host, tex, soles, fl, fr)

## The sticker, only when it is ready to cache pins for (texture, viewport, camera all live).
static func _warm_sprite(host: Node) -> Sprite3D:
	var spr: Sprite3D = host.spr as Sprite3D
	if spr == null or spr.texture == null or spr.get_viewport() == null:
		return null
	if spr.get_viewport().get_camera_3d() == null:
		return null
	return spr

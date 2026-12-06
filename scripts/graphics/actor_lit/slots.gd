extends Object

## Split from actor_lit.gd: _sync_slot.

const Contact := preload("res://scripts/graphics/actor_lit/lit_contact.gd")
const Emis := preload("res://scripts/graphics/actor_lit/lit_emis.gd")
const Geo := preload("res://scripts/graphics/actor_lit/lit_geo.gd")
const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")

static func _sync_slot(host: Node, slot: int, dir: Vector2, frame: Dictionary) -> void:
	var t0: int = host._mark_t()
	var node: MeshInstance3D = host.marks[slot]
	if node == null:
		host._mark_us(3, t0)
		return
	var tex: Texture2D = frame["tex"]
	var soles: Vector4 = frame["soles"]
	var pins: Vector4 = frame["pins"]
	var fl := Vector2(pins.x, pins.y)
	var fr := Vector2(pins.z, pins.w)
	var px: float = frame["px"]
	var feet: Vector2 = frame["feet"]
	var src: Vector2 = Vector2.ZERO
	if host._src_at[slot].length_squared() > 0.0004:
		src = host._src_at[slot] - feet
	var reach: Vector2 = dir * host._stretch_at[slot]
	var key: Array = [
		tex.get_instance_id(), px, host._flip,
		snappedf(fl.x, 0.01), snappedf(fl.y, 0.01),
		snappedf(fr.x, 0.01), snappedf(fr.y, 0.01),
		snappedf(reach.x, 0.01), snappedf(reach.y, 0.01),
		snappedf(src.x, 0.05), snappedf(src.y, 0.05),
	]
	var mat: ShaderMaterial = node.material_override as ShaderMaterial
	if mat != null:
		_apply_material(host, slot, src, dir, frame)
	if key == host._key_at[slot] and node.mesh != null:
		host._mark_us(3, t0)
		return
	host._key_at[slot] = key
	var tq: int = host._mark_t()
	node.mesh = Geo.sun_mesh(host, tex, soles, fl, fr)
	host._mark_us(5, tq)
	host._mark_us(3, t0)

static func _apply_material(host: Node, slot: int, src: Vector2, dir: Vector2, frame: Dictionary) -> void:
	var mat: ShaderMaterial = host.marks[slot].material_override as ShaderMaterial
	if mat == null:
		return
	var tex: Texture2D = frame["tex"]
	var px: float = frame["px"]
	var aim: Vector2 = _aim_dir(dir)
	var elev: float = _aim_elev(src)
	var shear: float = _slot_shear(host, slot)
	mat.set_shader_parameter("live_shear", shear)
	mat.set_shader_parameter("aim", aim)
	mat.set_shader_parameter("stretch", host._stretch_at[slot])
	mat.set_shader_parameter("elev", elev)
	var t_albedo: int = host._mark_t()
	var albedo: Texture2D = Soles._solid(tex, host.solid) if host.solid != "" else Emis.mask(tex, Emis.rule_of(host.get_parent()))
	host._mark_us(7, t_albedo)
	var aid: int = albedo.get_instance_id() if albedo != null else 0
	if aid != host._albedo_id[slot]:
		mat.set_shader_parameter("albedo_tex", albedo)
		host._albedo_id[slot] = aid
	_sync_foot(host, slot, tex)
	var t_contact: int = host._mark_t()
	var per_col: bool = host.solid == "" and K.on_grid()
	var contact_flag: float = 1.0 if per_col else 0.0
	if contact_flag != host._contact_on[slot]:
		mat.set_shader_parameter("contact_on", contact_flag)
		host._contact_on[slot] = contact_flag
	if per_col:
		_sync_contact(host, slot, tex, px, mat)
	host._mark_us(8, t_contact)

static func _aim_dir(dir: Vector2) -> Vector2:
	if dir.length_squared() < 0.0004:
		return K.SUN_AWAY
	return dir.normalized()

static func _aim_elev(src: Vector2) -> float:
	if src.length_squared() > 0.0004:
		return 0.85
	return K.SUN_ELEV

static func _slot_shear(host: Node, slot: int) -> float:
	if slot == 0 and not App.in_dungeon:
		return 0.0
	return 1.0

static func _sync_foot(host: Node, slot: int, tex: Texture2D) -> void:
	if host.solid == "profile":
		var tf: int = host._mark_t()
		host.foot = Soles._foot(tex)
		host._mark_us(4, tf)
	else:
		host.foot = 0

static func _sync_contact(host: Node, slot: int, tex: Texture2D, px: float, mat: ShaderMaterial) -> void:
	var ctex: Texture2D = Contact.tex(tex, Soles._soles(tex), px, host.plant_flat)
	var cid: int = ctex.get_instance_id() if ctex != null else 0
	if cid != host._contact_id[slot]:
		mat.set_shader_parameter("contact_tex", ctex)
		host._contact_id[slot] = cid

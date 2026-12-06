extends Object

## Hub bake only: building shadows projected from the real meshes onto the yard image (the 3x3 blur: hub_blur.gd).
## Direction, reach and shade: hub_cast.gd (AWAY, REACH, shade_at).

const HubCast := preload("res://scripts/graphics/light_rt/hub_cast.gd")
const RT_PATH := "res://scripts/graphics/light_rt.gd"
const SKIP_H := 0.2
const PROPS_PATH := "res://scripts/graphics/light_rt/hub_props.gd"
const Roof := preload("res://scripts/graphics/light_rt/hub_roof.gd")
const Proj := preload("res://scripts/graphics/light_rt/proj.gd")
## Last bake's footprints (hub_blur.gd zones).
static var prot_rects: Array = []

## Darkens img under every shadow-casting mesh and building sprite below the Layout's parent (the camp in the tree).
## A building's parts (siblings under one body) share one top, so a wall and its roof fade as one shadow; a roof
## (covering mesh) shades no lighter than its body's wall top (eave), so the gable outline reads past the walls.
## Awnings are not protected (the yard under them is shaded; the cloth samples inside its wall, mesh_mat.awning_mat).
## Nothing is written inside a body's own footprint (its roof samples the atlas there). Another body's footprint with
## a roof is a receiver (hub_roof.gd): it is shaded where the ray clears that roof; other footprints stay clear.
## Returns pixels written.
static func _hub_mesh_shadows(img: Image, org: Vector2, layout: Node) -> int:
	var root: Node = layout.get_parent() if layout != null else null
	if root == null:
		printerr("bake_camp: no_scene")
		return 0
	var sub: float = float(load(RT_PATH).HUB_SUB)
	var collected: Dictionary = _collect_casters(root)
	var casters: Array[GeometryInstance3D] = collected["casters"]
	var tops: Dictionary = collected["tops"]
	var eaves: Dictionary = collected["eaves"]
	var feet: Dictionary = collected["feet"]
	var covers: Dictionary = collected["covers"]
	var prot: Array = feet.values()
	prot_rects = prot
	var recv: Array = _roof_receivers(feet, covers)
	_debug_sprites(root)
	_debug_casters(casters)
	var wrote: int = _project_casters(img, org, sub, collected, recv)
	var fence_ctx: Dictionary = {"top": layout.fence_shadow_top(), "cap": layout.fence_shadow_top(), "skip": prot, "recv": []}
	var fence_px: int = _project_fences(img, org, sub, root, fence_ctx)
	wrote += fence_px + Roof.slopes(img, org, sub, recv)
	printerr("bake_camp: fence_px=%d" % fence_px)
	printerr("bake_camp: shadow_casters=%d" % casters.size())
	printerr("bake_camp: lamp_n=%d" % load(PROPS_PATH).lamp_count(root))
	load(PROPS_PATH).overlay_dbg(org, sub, root, layout)
	return wrote

static func _collect_casters(root: Node) -> Dictionary:
	var casters: Array[GeometryInstance3D] = []
	var tops: Dictionary = {}
	var eaves: Dictionary = {}
	var covers: Dictionary = {}
	var feet: Dictionary = {}
	for found in root.find_children("*", "GeometryInstance3D", true, false):
		var node := found as GeometryInstance3D
		if not _hub_casts(node):
			continue
		casters.append(node)
		var bb: AABB = node.global_transform * node.get_aabb()
		var key: Node = node.get_parent()
		tops[key] = maxf(bb.end.y, float(tops.get(key, 0.5)))
		if _is_covering(node.name):
			covers[key] = (covers[key] as AABB).merge(bb) if covers.has(key) else bb
		else:
			eaves[key] = maxf(bb.end.y, float(eaves.get(key, 0.0)))
		# Ground-level parts OR elevated covering meshes (tarp/roof/gable/awning) protect their XZ footprint.
		if bb.position.y < SKIP_H or _is_covering(node.name):
			var fp := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
			feet[key] = (feet[key] as Rect2).merge(fp) if feet.has(key) else fp
	return {"casters": casters, "tops": tops, "eaves": eaves, "covers": covers, "feet": feet}

static func _roof_receivers(feet: Dictionary, covers: Dictionary) -> Array:
	var recv: Array = []
	for k in feet:
		var r: Rect2 = feet[k]
		printerr("bake_dbg: prot %s %.3f %.3f %.3f %.3f" % [(k as Node).name, r.position.x, r.position.y, r.size.x, r.size.y])
		if covers.has(k):
			recv.append(Roof.make(k, r, covers[k]))
			printerr("bake_camp: roof_recv %s eave=%.3f ridge=%.3f" % [(k as Node).name, recv[-1]["eave"], recv[-1]["ridge"]])
	return recv

static func _debug_sprites(root: Node) -> void:
	for sp in root.find_children("*", "SpriteBase3D", true, false):
		var sb: AABB = (sp as Node3D).global_transform * (sp as VisualInstance3D).get_aabb()
		printerr("bake_dbg: spr %s/%s %.3f %.3f %.3f %.3f %.3f %.3f" % [sp.get_parent().name, sp.name, sb.position.x, sb.position.y, sb.position.z, sb.size.x, sb.size.y, sb.size.z])

static func _debug_casters(casters: Array[GeometryInstance3D]) -> void:
	for node in casters:
		var cb: AABB = node.global_transform * node.get_aabb()
		printerr("bake_dbg: cast %s/%s %.3f %.3f %.3f %.3f %.3f" % [node.get_parent().name, node.name, cb.position.x, cb.position.z, cb.size.x, cb.size.z, cb.end.y])

static func _project_casters(img: Image, org: Vector2, sub: float, collected: Dictionary, recv: Array) -> int:
	var casters: Array[GeometryInstance3D] = collected["casters"]
	var tops: Dictionary = collected["tops"]
	var eaves: Dictionary = collected["eaves"]
	var feet: Dictionary = collected["feet"]
	var wrote: int = 0
	for node in casters:
		var key: Node = node.get_parent()
		var ctx: Dictionary = _ctx(key, float(tops[key]), feet, recv)
		if _is_covering(node.name):
			ctx["cap"] = float(eaves.get(key, ctx["top"]))
		if node is MeshInstance3D:
			wrote += Proj._hub_project_mesh(img, org, sub, node, ctx)
		else:
			wrote += Proj._hub_project_sprite(img, org, sub, node, ctx)
	return wrote

static func _project_fences(img: Image, org: Vector2, sub: float, root: Node, fence_ctx: Dictionary) -> int:
	# Fence boxes skip live shadows (cast_shadow off) but are real rails and posts: project them as they are.
	var fence_px: int = 0
	for body in root.get_tree().get_nodes_in_group("hub_fence"):
		for mi in (body as Node).find_children("*", "MeshInstance3D", true, false):
			fence_px += Proj._hub_project_mesh(img, org, sub, mi, fence_ctx)
	return fence_px

## Fill context for one caster body: its own footprint and roofless footprints are skipped, other roofs receive.
static func _ctx(key: Node, top: float, feet: Dictionary, recv: Array) -> Dictionary:
	var skip: Array = []
	var others: Array = []
	for r: Dictionary in recv:
		if r["body"] != key:
			others.append(r)
	for k in feet:
		if k == key or not others.any(func(r: Dictionary) -> bool: return r["body"] == k):
			skip.append(feet[k])
	return {"top": top, "cap": top, "skip": skip, "recv": others}

static func _is_covering(name: String) -> bool:
	var n := name.to_lower()
	return n.contains("pitch") or n.contains("gable") or n.contains("roof") or n.contains("tarp")
static func _hub_casts(node: GeometryInstance3D) -> bool:
	if node == null or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return false
	if not node.is_visible_in_tree() and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	if node is Sprite3D:
		if (node as Sprite3D).texture == null:
			return false
	elif not (node is MeshInstance3D) or (node as MeshInstance3D).mesh == null or (node as MeshInstance3D).mesh is PlaneMesh:
		return false
	return (node.global_transform * node.get_aabb()).size.y >= SKIP_H
static func _hub_ground(v: Vector3) -> Vector2:
	return Proj._hub_ground(v)

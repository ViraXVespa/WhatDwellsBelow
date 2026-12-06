extends Object

const T := preload("res://scripts/data/tunables.gd")
const MeshS := preload("res://scripts/world/camp_build/mesh.gd")
const EnvKit := preload("res://scripts/graphics/env_kit.gd")
const LayoutS := preload("res://scripts/world/camp/layout.gd")
const Spec := preload("res://scripts/world/camp/layout_spec.gd")
const Util := preload("res://scripts/world/camp_build/build_util.gd")
const Parts := preload("res://scripts/world/camp_build/build_parts.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func generated(host: Node3D) -> Node3D:
	var n: Node = host.get_node_or_null("Generated")
	if n is Node3D:
		return n as Node3D
	var node: Node3D = Node3D.new()
	node.name = "Generated"
	host.add_child(node)
	return node

static func clear_generated(host: Node3D) -> Node3D:
	var node: Node3D = generated(host)
	for child in node.get_children():
		node.remove_child(child)
		child.free()
	return node

static func realize_editor(host: Node3D, _layout: Node3D) -> void:
	var bucket: Node3D = clear_generated(host)
	ground(bucket)
	buildings(bucket)
	strip_building_cubes(host)
	dump_meshes(host)
	var ViewS: GDScript = load("res://scripts/world/camp/camp_view.gd") as GDScript
	ViewS.fence(bucket)
static func world(host: Node3D) -> void:
	var sun: Dictionary = Spec.SUN
	EnvKit.apply(host, sun["bg"], sun["ambient"], sun["ambient_energy"], sun["rot"], sun["energy"])

static func ground(host: Node3D) -> void:
	MeshS.ground(host)

static func buildings(host: Node3D) -> void:
	hall(host)
	wing(host)
	stall(host)

static func hall(host: Node3D) -> void:
	Parts.guild_hall(host)

static func wing(host: Node3D) -> void:
	Parts.guild_wing(host)

static func stall(host: Node3D) -> void:
	Parts.stall(host)

static func quiet_shadows(host: Node3D) -> void:
	var stack: Array[Node] = [host]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
		if n is GeometryInstance3D:
			var geo := n as GeometryInstance3D
			geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for c in n.get_children():
			stack.append(c)

static func strip_building_cubes(root: Node) -> int:
	var cut: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child in n.get_children():
			stack.append(child)
		var mi := n as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh):
			continue
		var sz: Vector3 = (mi.mesh as BoxMesh).size
		print(
			LocS.translate("camp_build.camp_mesh_box_parent"),
			String(n.get_parent().name) if n.get_parent() else "?",
			" size=",
			sz
		)
		if sz.x < 2.0 or sz.z < 2.0 or sz.y < 1.0:
			continue
		var parent: Node = n.get_parent()
		if parent == null:
			continue
		parent.remove_child(n)
		n.free()
		cut += 1
	print("CAMP_MESH stripped_building_cubes=", cut)
	return cut

static func dump_meshes(root: Node) -> void:
	var stack: Array[Node] = [root]
	var boxes: int = 0
	var sprites: int = 0
	var other: int = 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child in n.get_children():
			stack.append(child)
		if n is Sprite3D:
			sprites += 1
			var spr := n as Sprite3D
			print("CAMP_MESH sprite parent=", String(n.get_parent().name) if n.get_parent() else "?", " pos=", spr.position, " px=", spr.pixel_size)
			continue
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if mi.mesh is BoxMesh:
			boxes += 1
			print("CAMP_MESH keep_box parent=", String(n.get_parent().name) if n.get_parent() else "?", " size=", (mi.mesh as BoxMesh).size)
		else:
			other += 1
			print("CAMP_MESH other name=", n.name, " mesh=", mi.mesh.get_class() if mi.mesh else "null")
	print("CAMP_MESH totals boxes=", boxes, " sprites=", sprites, " other=", other)

## Yard props with the player's hard mark (ActorLit) instead of a baked projection; cast_shadow off keeps them out of the bake.
const MARKED: Array[String] = ["anvil", "quest_board", "dumpster", "billboard"]
static func mark_props(host: Node3D) -> void:
	for n in host.get_children():
		var spr: Sprite3D = n.get("spr") as Sprite3D
		if spr == null or not MARKED.has(str(n.get("kind"))) or n.has_node("ActorLit"):
			continue
		load("res://scripts/graphics/actor_lit/prop_mark.gd").apply(n, spr, {"anvil": "profile", "dumpster": "raised"}.get(str(n.get("kind")), ""))
	# Everything else in the hub (characters, NPCs, signs, fences, goods) at the ground pixel size too.
	for spr in host.find_children("*", "Sprite3D", true, false):
		if spr.texture != null:
			spr.texture = load("res://scripts/graphics/chunky.gd").tex(spr.texture, spr.pixel_size)

static func stamp_actor_blobs(host: Node3D) -> void:
	if host == null:
		return
	# Actors (player, vendor, dummy) and the yard props in MARKED (banner: banner.gd) get the player's ActorLit mark. Only the stall goods keep a blob.
	mark_props(host)
	var goods: Array = host.find_children("*", "Sprite3D", true, false)
	var g: int = 0
	while g < goods.size():
		var spr: Sprite3D = goods[g]
		g += 1
		if spr == null or spr.get_parent() == null:
			continue
		var parent_name: String = str(spr.get_parent().name).to_lower()
		var spr_name: String = str(spr.name).to_lower()
		if parent_name.find("stall") < 0 and spr_name.find("good") < 0 and spr_name.find("ware") < 0:
			continue
		var at: Vector3 = spr.global_position
		Util._blob(host, Vector3(at.x, 0.0, at.z))

## Bake mode (app_bake.gd): realize the hub layout on an unscripted camp.tscn and rebake hub_light.png.
static func bake_light(camp: Node) -> void:
	var layout = LayoutS.on_camp(camp)
	layout.ensure_tree()
	realize_editor(camp, layout)
	var HubLight = load("res://scripts/graphics/light_rt.gd")
	HubLight.rebuild_hub(
		Rect2i(
			int(layout.aabb_x0()),
			int(layout.aabb_z0()),
			int(layout.aabb_x1()) - int(layout.aabb_x0()),
			int(layout.aabb_z1()) - int(layout.aabb_z0())
		),
		Vector2(layout.spot_pos("Crystal").x, layout.spot_pos("Crystal").z),
		layout
	)
	HubLight.save_hub_bake()

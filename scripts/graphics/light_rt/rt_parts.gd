extends Object

## Split from hub_hulls.gd: _is_shadow_part, _mesh_hull, _hull_owner.

const Shadow := preload("res://scripts/graphics/light_rt/hub_shadow.gd")

static func _is_shadow_part(mi: MeshInstance3D, fence: Array) -> bool:
	# Runtime hub meshes cast no live shadow (the bake does), so pick the building parts directly: every solid mesh
	# (array walls, gables, awnings, roofs, tarps, kept boxes) at least SKIP_H tall; flat quads (face art, lamps) and
	# fences stay on the bake.
	if mi.mesh == null or mi.mesh is PlaneMesh or mi.mesh is QuadMesh or not mi.is_visible_in_tree() or (mi.global_transform * mi.get_aabb()).size.y < Shadow.SKIP_H:
		return false
	if fence.any(func(f: Node) -> bool: return f.is_ancestor_of(mi)):
		return false
	return true

static func _mesh_hull(mi: MeshInstance3D) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for v in mi.mesh.get_faces():
		pts.append(Shadow._hub_ground(mi.global_transform * v))
	var h: PackedVector2Array = Geometry2D.convex_hull(pts)
	if h.size() < 4:
		return PackedVector2Array()
	h.remove_at(h.size() - 1)  # convex_hull repeats the first point
	var area := 0.0
	for i in h.size():
		area += h[i].cross(h[(i + 1) % h.size()])
	if area < 0.0:
		h.reverse()  # the shader wants positive cross products inside
	return h

static func _hull_owner(mi: MeshInstance3D) -> Node:
	var top: Node = mi
	while top != null and not (top is StaticBody3D):
		top = top.get_parent()
	return top if top != null else mi

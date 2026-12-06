extends Object

## Span ribbons, one per wall. Ortho faces only when a chunk has no outline spans.
## UV runs along the span and up the wall. Visible side looks at the floor.

const T := preload("res://scripts/data/tunables.gd")
const Quad := preload("res://scripts/graphics/wall_mesh/mesh_quad.gd")
const Span := preload("res://scripts/graphics/wall_mesh/mesh_span.gd")
const Faces := preload("res://scripts/graphics/wall_mesh/faces.gd")
const Fold := preload("res://scripts/graphics/wall_mesh/mesh_fold.gd")
const Commit := preload("res://scripts/graphics/mesh_commit.gd")

static func from_faces(runs: Array[Dictionary]) -> ArrayMesh:
	var ortho: Array[Dictionary] = []
	var delta: Array[Dictionary] = []
	for run in runs:
		if run.has("delta"):
			delta.append(run)
		else:
			ortho.append(run)
	var ribbons: Array[Dictionary] = Fold.prepare(delta)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var _uv2s: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	Quad._uv2_buf = PackedVector2Array()
	Quad._uv2_in = Vector2.ZERO
	var faced: Dictionary = {}
	var topped: Dictionary = {}
	var cells: Dictionary = {}
	## One sink for every emitter: the four arrays are shared references, so appends land in the locals below.
	var sink: Dictionary = {"verts": verts, "norms": norms, "uvs": uvs, "indices": indices}
	for run in ortho:
		Faces._mark_faces(run, faced)
		Faces._mark_cells(run, cells)
	Span._weld_joins(ribbons, sink)
	for run in ribbons:
		Span._push_span(run, sink)
	if ribbons.is_empty():
		for run in ortho:
			Faces._push_face(run, sink)
			Faces._push_top(run, topped, sink)
			Faces._push_ends(run, faced, sink)
		if not ortho.is_empty():
			Faces._push_void(cells, faced, sink)
	return Commit.commit(verts, norms, uvs, indices, Quad._uv2_buf)
## Fold stair teeth and duplicate opposite spans before the chunk is skinned.
static func prepare(raw: Array) -> Array[Dictionary]:
	return Fold.prepare(raw)

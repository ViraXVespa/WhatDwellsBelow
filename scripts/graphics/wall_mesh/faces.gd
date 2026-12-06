extends Object

## Ortho wall faces, tops, ends, and void fill.

const T := preload("res://scripts/data/tunables.gd")
const Quad := preload("res://scripts/graphics/wall_mesh/mesh_quad.gd")

static func _push_void(cells: Dictionary, faced: Dictionary, sink: Dictionary) -> void:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for key in cells.keys():
		var cell: Vector2i = key
		for n2 in dirs:
			var next: Vector2i = cell + n2
			if cells.has(next):
				continue
			var ni: int = Quad._ni(n2)
			if faced.has(Vector3i(cell.x, cell.y, ni)):
				continue
			faced[Vector3i(cell.x, cell.y, ni)] = true
			var x0: float = float(cell.x)
			var z0: float = float(cell.y)
			var x1: float = x0 + 1.0
			var z1: float = z0 + 1.0
			Quad._quad(Quad._corners(n2, Vector3(x0, 0.0, z0), Vector3(x1, T.WALL_H, z1)), Vector3(float(n2.x), 0.0, float(n2.y)), sink)
			Quad._uv4(sink, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, T.WALL_H), Vector2(0.0, T.WALL_H))
static func _push_face(run: Dictionary, sink: Dictionary) -> void:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	var n2: Vector2i = run["normal"] as Vector2i
	if span_cells.x < 1 or span_cells.y < 1:
		return
	var x0: float = float(origin.x)
	var z0: float = float(origin.y)
	var x1: float = x0 + float(span_cells.x)
	var z1: float = z0 + float(span_cells.y)
	var n: Vector3 = Vector3(float(n2.x), 0.0, float(n2.y))
	Quad._quad(Quad._corners(n2, Vector3(x0, 0.0, z0), Vector3(x1, T.WALL_H, z1)), n, sink)
	var along: float = float(maxi(span_cells.x, span_cells.y))
	Quad._uv4(sink, Vector2(0.0, 0.0), Vector2(along, 0.0), Vector2(along, T.WALL_H), Vector2(0.0, T.WALL_H))
static func _push_top(run: Dictionary, topped: Dictionary, sink: Dictionary) -> void:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	for z in range(origin.y, origin.y + span_cells.y):
		for x in range(origin.x, origin.x + span_cells.x):
			var key: Vector2i = Vector2i(x, z)
			if topped.has(key):
				continue
			topped[key] = true
			var x0: float = float(x)
			var z0: float = float(z)
			var x1: float = x0 + 1.0
			var z1: float = z0 + 1.0
			var y1: float = T.WALL_H
			var top: PackedVector3Array = PackedVector3Array()
			top.append(Vector3(x0, y1, z0))
			top.append(Vector3(x1, y1, z0))
			top.append(Vector3(x1, y1, z1))
			top.append(Vector3(x0, y1, z1))
			Quad._quad(top, Vector3.UP, sink)
			Quad._uv4(sink, Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1))
static func _push_ends(run: Dictionary, faced: Dictionary, sink: Dictionary) -> void:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	var n2: Vector2i = run["normal"] as Vector2i
	if span_cells.x < 1 or span_cells.y < 1:
		return
	var yrange := Vector2(0.0, T.WALL_H)
	if absi(n2.x) > 0:
		_end_row(Rect2i(origin.x, origin.y, span_cells.x, 1), Vector2i(0, -1), faced, yrange, sink)
		_end_row(Rect2i(origin.x, origin.y + span_cells.y - 1, span_cells.x, 1), Vector2i(0, 1), faced, yrange, sink)
	else:
		_end_col(Rect2i(origin.x, origin.y, 1, span_cells.y), Vector2i(-1, 0), faced, yrange, sink)
		_end_col(Rect2i(origin.x + span_cells.x - 1, origin.y, 1, span_cells.y), Vector2i(1, 0), faced, yrange, sink)
## One row of end faces: the cells in rect at its z, each one cell wide.
static func _end_row(rect: Rect2i, n2: Vector2i, faced: Dictionary, yrange: Vector2, sink: Dictionary) -> void:
	var ni: int = Quad._ni(n2)
	var z: int = rect.position.y
	for x in range(rect.position.x, rect.end.x):
		if faced.has(Vector3i(x, z, ni)):
			continue
		var x0: float = float(x)
		var x1: float = x0 + 1.0
		var z0: float = float(z)
		var z1: float = z0 + 1.0
		Quad._quad(Quad._corners(n2, Vector3(x0, yrange.x, z0), Vector3(x1, yrange.y, z1)), Vector3(0.0, 0.0, float(n2.y)), sink)
		Quad._uv4(sink, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, yrange.y), Vector2(0.0, yrange.y))
## One column of end faces: the cells in rect at its x, each one cell deep.
static func _end_col(rect: Rect2i, n2: Vector2i, faced: Dictionary, yrange: Vector2, sink: Dictionary) -> void:
	var ni: int = Quad._ni(n2)
	var x: int = rect.position.x
	for z in range(rect.position.y, rect.end.y):
		if faced.has(Vector3i(x, z, ni)):
			continue
		var x0: float = float(x)
		var x1: float = x0 + 1.0
		var z0: float = float(z)
		var z1: float = z0 + 1.0
		Quad._quad(Quad._corners(n2, Vector3(x0, yrange.x, z0), Vector3(x1, yrange.y, z1)), Vector3(float(n2.x), 0.0, 0.0), sink)
		Quad._uv4(sink, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, yrange.y), Vector2(0.0, yrange.y))
static func _mark_cells(run: Dictionary, cells: Dictionary) -> void:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	for z in range(origin.y, origin.y + span_cells.y):
		for x in range(origin.x, origin.x + span_cells.x):
			cells[Vector2i(x, z)] = true
static func _mark_faces(run: Dictionary, faced: Dictionary) -> void:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	var n2: Vector2i = run["normal"] as Vector2i
	var ni: int = Quad._ni(n2)
	for z in range(origin.y, origin.y + span_cells.y):
		for x in range(origin.x, origin.x + span_cells.x):
			faced[Vector3i(x, z, ni)] = true

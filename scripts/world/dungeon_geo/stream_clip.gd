extends Object

## Dungeon stream wall runs, outline spans, and span/face clipping to a chunk.

const WallRects := preload("res://scripts/world/wall_rects.gd")
const WallMesh: GDScript = preload("res://scripts/graphics/wall_mesh.gd")

static func _wall_runs(host: Node, clip: Dictionary, wall_cells: Array[Vector2i]) -> Array[Dictionary]:
	var raw: Array = _outline_spans(host)
	var n: int = int(clip["n"])
	var fx0: int = int(clip["ox"]) * n
	var fy0: int = int(clip["oy"]) * n
	var fx1: int = int(clip["x1"]) * n
	var fy1: int = int(clip["y1"]) * n
	if raw.is_empty():
		return _faces_on_chunk(clip, wall_cells)
	var hit: Array = []
	for run: Dictionary in _runs(raw):
		var o: Vector2 = run["origin"] as Vector2
		var d: Vector2 = run["delta"] as Vector2
		if _clip_span(o, d, Rect2(float(fx0) - 2.0, float(fy0) - 2.0, float(fx1 - fx0) + 4.0, float(fy1 - fy0) + 4.0)).is_empty():
			continue
		hit.append(run)
	return _spans_on_chunk(WallMesh.prepare(hit), fx0, fy0, fx1, fy1)

static func _outline_spans(host: Node) -> Array:
	return _outline(host, "outline_spans")

static func _outline_loops(host: Node) -> Array:
	return _outline(host, "outline_loops")

## host.data[key] when it is an Array, else [].
static func _outline(host: Node, key: String) -> Array:
	if host.data == null or not host.data.has(key):
		return []
	var raw: Variant = host.data[key]
	return raw if raw is Array else []

## The span dictionaries of `items` (outline runs carry origin/delta/normal); anything else is skipped.
static func _runs(items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in items:
		if item is Dictionary and (item as Dictionary).has("delta"):
			out.append(item)
	return out

static func _spans_on_chunk(spans: Array, fx0: int, fy0: int, fx1: int, fy1: int) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	var pad := 2.0
	var ix0: float = float(fx0) - pad
	var iy0: float = float(fy0) - pad
	var ix1: float = float(fx1) + pad
	var iy1: float = float(fy1) + pad
	var x0: float = float(fx0) - 1.0
	var y0: float = float(fy0) - 1.0
	var x1: float = float(fx1) + 1.0
	var y1: float = float(fy1) + 1.0
	for run: Dictionary in _runs(spans):
		var o: Vector2 = run["origin"] as Vector2
		var d: Vector2 = run["delta"] as Vector2
		if _clip_span(o, d, Rect2(ix0, iy0, ix1 - ix0, iy1 - iy0)).is_empty():
			continue
		var piece: Dictionary = _clip_span(o, d, Rect2(x0, y0, x1 - x0, y1 - y0))
		if piece.is_empty():
			continue
		var t0: float = float(piece["t0"])
		var t1: float = float(piece["t1"])
		kept.append({
			"origin": piece["origin"],
			"delta": piece["delta"],
			"normal": run["normal"],
			"thick": float(run.get("thick", 1.0)),
			"cap_a": t0 <= 0.001,
			"cap_b": t1 >= 0.999,
		})
	return kept

static func _clip_span(o: Vector2, d: Vector2, r: Rect2) -> Dictionary:
	var ts: Array = [0.0, 1.0]
	if not _clip_axis(o.x, d.x, r.position.x, r.end.x, ts):
		return {}
	if not _clip_axis(o.y, d.y, r.position.y, r.end.y, ts):
		return {}
	var t0: float = float(ts[0])
	var t1: float = float(ts[1])
	if t1 - t0 < 0.0001:
		return {}
	return {
		"origin": o + d * t0,
		"delta": d * (t1 - t0),
		"t0": t0,
		"t1": t1,
	}

static func _clip_axis(p: float, dp: float, min_v: float, max_v: float, ts: Array) -> bool:
	var t0: float = float(ts[0])
	var t1: float = float(ts[1])
	if absf(dp) < 0.0000001:
		if p < min_v or p >= max_v:
			return false
		return true
	var a: float = (min_v - p) / dp
	var b: float = (max_v - p) / dp
	if a > b:
		var swap: float = a
		a = b
		b = swap
	if a > t0:
		t0 = a
	if b < t1:
		t1 = b
	if t0 > t1:
		return false
	ts[0] = t0
	ts[1] = t1
	return true

static func _faces_on_chunk(clip: Dictionary, wall_cells: Array[Vector2i]) -> Array[Dictionary]:
	var grid: PackedByteArray = clip["grid"]
	var gw: int = int(clip["gw"])
	var gh: int = int(clip["gh"])
	var n: int = int(clip["n"])
	var runs: Array[Dictionary] = WallRects.faces(grid, gw, gh, wall_cells)
	var chunk := Rect2i(int(clip["ox"]) * n, int(clip["oy"]) * n, (int(clip["x1"]) - int(clip["ox"])) * n, (int(clip["y1"]) - int(clip["oy"])) * n)
	var kept: Array[Dictionary] = []
	for run: Dictionary in runs:
		if _run_looks_in(run, chunk):
			kept.append(run)
	return kept

static func _run_looks_in(run: Dictionary, chunk: Rect2i) -> bool:
	var origin: Vector2i = run["origin"] as Vector2i
	var span_cells: Vector2i = run["size"] as Vector2i
	var n2: Vector2i = run["normal"] as Vector2i
	var along: Vector2i = Vector2i(1, 0) if span_cells.x >= span_cells.y else Vector2i(0, 1)
	var length: int = maxi(span_cells.x, span_cells.y)
	for k in length:
		var wall: Vector2i = origin + Vector2i(along.x * k, along.y * k)
		if chunk.has_point(wall + n2):
			return true
	return false

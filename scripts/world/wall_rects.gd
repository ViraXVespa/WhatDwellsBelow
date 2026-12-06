extends Object

## Greedy wall-cell merge into tile rects (x, y, w, h) for collision boxes.

const Gen := preload("res://scripts/dungeon/gen.gd")

## Grow the maximal rect from a seed cell: right as far as free, then down while the next row is free.
static func _grow_rect(used: Dictionary, x: int, y: int) -> Rect2i:
	var xa: int = x
	while used.has(Vector2i(xa + 1, y)) and not used[Vector2i(xa + 1, y)]:
		xa += 1
	var ya: int = y
	while _row_free(used, x, xa, ya + 1):
		ya += 1
	return Rect2i(x, y, xa - x + 1, ya - y + 1)

static func _row_free(used: Dictionary, x: int, xa: int, y: int) -> bool:
	for xx in range(x, xa + 1):
		var below := Vector2i(xx, y)
		if not used.has(below) or used[below]:
			return false
	return true

static func merge(walls: Array[Vector2i]) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	if walls.is_empty():
		return rects
	var used: Dictionary = {}
	for c in walls:
		used[c] = false
	for c in walls:
		if used[c]:
			continue
		var r: Rect2i = _grow_rect(used, c.x, c.y)
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				used[Vector2i(xx, yy)] = true
		rects.append(r)
	return rects

## Greedy-merged wall faces toward FLOOR: { "origin", "size", "normal" } in tile cells.
static func faces(grid: PackedByteArray, w: int, h: int, cells: Array[Vector2i]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cells.is_empty():
		return out
	var normals: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var used: Dictionary = _mark_faces(grid, w, h, cells, normals)
	for c in cells:
		for i in range(normals.size()):
			var key := Vector3i(c.x, c.y, i)
			if not used.has(key) or used[key]:
				continue
			_emit_face(used, out, c, i, normals[i])
	return out

static func _mark_faces(grid: PackedByteArray, w: int, h: int, cells: Array[Vector2i], normals: Array[Vector2i]) -> Dictionary:
	var used: Dictionary = {}
	for c in cells:
		for i in range(normals.size()):
			var nx: int = c.x + normals[i].x
			var ny: int = c.y + normals[i].y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			if grid[Gen.idx(nx, ny, w)] == Gen.FLOOR:
				used[Vector3i(c.x, c.y, i)] = false
	return used

static func _emit_face(used: Dictionary, out: Array[Dictionary], c: Vector2i, i: int, n: Vector2i) -> void:
	var t := Vector2i(absi(n.y), absi(n.x))
	var span: int = _face_span(used, c, i, t)
	for k in range(span):
		used[Vector3i(c.x + t.x * k, c.y + t.y * k, i)] = true
	out.append({"origin": c, "size": Vector2i(1 + t.x * (span - 1), 1 + t.y * (span - 1)), "normal": n})

static func _face_span(used: Dictionary, c: Vector2i, i: int, t: Vector2i) -> int:
	var span: int = 1
	while used.has(Vector3i(c.x + t.x * span, c.y + t.y * span, i)) and not used[Vector3i(c.x + t.x * span, c.y + t.y * span, i)]:
		span += 1
	return span

## Chunk clip context, built once per chunk in geo_stream.activate_job and threaded through the clip
## pipeline: {"solid": PackedByteArray, "sw": int, "sh": int, "n": int, "fine": float,
## "grid": PackedByteArray, "gw": int, "gh": int, "ox": int, "oy": int, "x1": int, "y1": int}.
## solid/sw/sh is the fine solid mask; grid/gw/gh the coarse floor grid; ox/oy/x1/y1 the chunk in coarse
## cells; n fine cells per coarse cell.

## Fine-mask floor cells inside one coarse chunk. 1 = walkable.
static func solid_cells(clip: Dictionary) -> Array[Vector2i]:
	var solid: PackedByteArray = clip["solid"]
	var sw: int = int(clip["sw"])
	var sh: int = int(clip["sh"])
	var n: int = int(clip["n"])
	var ox: int = int(clip["ox"])
	var oy: int = int(clip["oy"])
	var x1: int = int(clip["x1"])
	var y1: int = int(clip["y1"])
	var out: Array[Vector2i] = []
	var fx0: int = ox * n
	var fy0: int = oy * n
	var fx1: int = sw if sw < x1 * n else x1 * n
	var fy1: int = sh if sh < y1 * n else y1 * n
	var fx_from: int = 0 if fx0 < 0 else fx0
	var fy_from: int = 0 if fy0 < 0 else fy0
	for fy in range(fy_from, fy1):
		var row: int = fy * sw
		for fx in range(fx_from, fx1):
			if solid[row + fx] != 0:
				out.append(Vector2i(fx, fy))
	return out

## One fine cell of void that touches the clipped solid. No coarse slab.
static func volume_cells(clip: Dictionary) -> Array[Vector2i]:
	var solid: PackedByteArray = clip["solid"]
	var sw: int = int(clip["sw"])
	var sh: int = int(clip["sh"])
	var n: int = int(clip["n"])
	var ox: int = int(clip["ox"])
	var oy: int = int(clip["oy"])
	var x1: int = int(clip["x1"])
	var y1: int = int(clip["y1"])
	var out: Array[Vector2i] = []
	var fx_lo: int = ox * n - n
	var fy_lo: int = oy * n - n
	var fx0: int = 0 if fx_lo < 0 else fx_lo
	var fy0: int = 0 if fy_lo < 0 else fy_lo
	var fx_hi: int = x1 * n + n
	var fy_hi: int = y1 * n + n
	var fx1: int = sw if sw < fx_hi else fx_hi
	var fy1: int = sh if sh < fy_hi else fy_hi
	for fy in range(fy0, fy1):
		var row: int = fy * sw
		var cy: int = int(float(fy) / float(n))
		for fx in range(fx0, fx1):
			if solid[row + fx] != 0:
				continue
			var cx: int = int(float(fx) / float(n))
			if not _blocks(clip, fx, fy):
				continue
			if not _owned(clip, fx, fy, cx, cy):
				continue
			out.append(Vector2i(fx, fy))
	return out

static func _blocks(clip: Dictionary, fx: int, fy: int) -> bool:
	var solid: PackedByteArray = clip["solid"]
	return _touches_solid(solid, int(clip["sw"]), int(clip["sh"]), fx, fy)

static func _touches_solid(solid: PackedByteArray, sw: int, sh: int, fx: int, fy: int) -> bool:
	if fx > 0 and solid[fy * sw + fx - 1] != 0:
		return true
	if fx + 1 < sw and solid[fy * sw + fx + 1] != 0:
		return true
	if fy > 0 and solid[(fy - 1) * sw + fx] != 0:
		return true
	if fy + 1 < sh and solid[(fy + 1) * sw + fx] != 0:
		return true
	return false

static func _coarse_wall(clip: Dictionary, cx: int, cy: int) -> bool:
	var grid: PackedByteArray = clip["grid"]
	var gw: int = int(clip["gw"])
	var gh: int = int(clip["gh"])
	if cx < 0 or cy < 0 or cx >= gw or cy >= gh:
		return false
	if grid[Gen.idx(cx, cy, gw)] == Gen.FLOOR:
		return false
	return _floor_near(clip, cx, cy)

static func _floor_near(clip: Dictionary, cx: int, cy: int) -> bool:
	var grid: PackedByteArray = clip["grid"]
	var gw: int = int(clip["gw"])
	var gh: int = int(clip["gh"])
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = cx + d.x
		var ny: int = cy + d.y
		if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
			continue
		if grid[Gen.idx(nx, ny, gw)] == Gen.FLOOR:
			return true
	return false

static func _owned(clip: Dictionary, fx: int, fy: int, cx: int, cy: int) -> bool:
	if _solid_neighbor_in_chunk(clip, fx, fy):
		return true
	if not _coarse_wall(clip, cx, cy):
		return false
	return _floor_neighbor_in_chunk(clip, cx, cy)

static func _solid_neighbor_in_chunk(clip: Dictionary, fx: int, fy: int) -> bool:
	var solid: PackedByteArray = clip["solid"]
	var sw: int = int(clip["sw"])
	var sh: int = int(clip["sh"])
	var n: int = int(clip["n"])
	var ox: int = int(clip["ox"])
	var oy: int = int(clip["oy"])
	var x1: int = int(clip["x1"])
	var y1: int = int(clip["y1"])
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = fx + d.x
		var ny: int = fy + d.y
		if nx < 0 or ny < 0 or nx >= sw or ny >= sh:
			continue
		if solid[ny * sw + nx] == 0:
			continue
		var ccx: int = int(float(nx) / float(n))
		var ccy: int = int(float(ny) / float(n))
		if ccx >= ox and ccy >= oy and ccx < x1 and ccy < y1:
			return true
	return false

static func _floor_neighbor_in_chunk(clip: Dictionary, cx: int, cy: int) -> bool:
	var grid: PackedByteArray = clip["grid"]
	var gw: int = int(clip["gw"])
	var gh: int = int(clip["gh"])
	var ox: int = int(clip["ox"])
	var oy: int = int(clip["oy"])
	var x1: int = int(clip["x1"])
	var y1: int = int(clip["y1"])
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = cx + d.x
		var ny: int = cy + d.y
		if nx < ox or ny < oy or nx >= x1 or ny >= y1 or nx < 0 or ny < 0 or nx >= gw or ny >= gh:
			continue
		if grid[Gen.idx(nx, ny, gw)] == Gen.FLOOR:
			return true
	return false

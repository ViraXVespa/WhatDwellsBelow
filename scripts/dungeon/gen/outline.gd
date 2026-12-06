extends Object

const Dbg := preload("res://scripts/app/dbg.gd")
const Seal := preload("res://scripts/dungeon/gen/outline_seal.gd")
const FLOOR := 1

## The outline job: the gen grid and its scale, the spans being emitted, the room-rim hashes and the fine solid
## grid. Built once by stamp() and handed to _stamp_rect / _emit_edge / _on_rim / _room_rim_hash.
static func _on_rim(ctx: Dictionary, mid: Vector2, nrm: Vector2) -> bool:
	var grid: PackedByteArray = ctx["grid"]
	var gw: int = ctx["w"]
	var gh: int = ctx["h"]
	var per: int = ctx["per"]
	var inn: Vector2 = mid + nrm * 0.6
	var outp: Vector2 = mid - nrm * 0.6
	var ix: int = int(floor(inn.x / float(per)))
	var iy: int = int(floor(inn.y / float(per)))
	var ox: int = int(floor(outp.x / float(per)))
	var oy: int = int(floor(outp.y / float(per)))
	if ix < 0 or iy < 0 or ix >= gw or iy >= gh:
		return false
	if grid[iy * gw + ix] != FLOOR:
		return false
	if ox < 0 or oy < 0 or ox >= gw or oy >= gh:
		return true
	return grid[oy * gw + ox] != FLOOR

static func _rim_add(bucket: Dictionary, key: int, a0: float, a1: float) -> void:
	var lo: float = minf(a0, a1)
	var hi: float = maxf(a0, a1)
	if not bucket.has(key):
		bucket[key] = []
	var rows: Array = bucket[key]
	rows.append(Vector2(lo, hi))

static func _room_rim_hash(ctx: Dictionary, rect: Rect2) -> void:
	var horiz: Dictionary = ctx["horiz"]
	var vert: Dictionary = ctx["vert"]
	_rim_add(horiz, int(round(rect.position.y)), rect.position.x, rect.end.x)
	_rim_add(horiz, int(round(rect.end.y)), rect.position.x, rect.end.x)
	_rim_add(vert, int(round(rect.position.x)), rect.position.y, rect.end.y)
	_rim_add(vert, int(round(rect.end.x)), rect.position.y, rect.end.y)

static func _on_collinear_room_rim(ctx: Dictionary, mid: Vector2, dir: Vector2) -> bool:
	var horiz: Dictionary = ctx["horiz"]
	var vert: Dictionary = ctx["vert"]
	if absf(dir.x) >= absf(dir.y):
		var y: int = int(round(mid.y))
		if not horiz.has(y):
			return false
		var rows: Array = horiz[y]
		for raw in rows:
			var seg: Vector2 = raw
			if mid.x >= seg.x - 0.2 and mid.x <= seg.y + 0.2:
				return true
		return false
	var x: int = int(round(mid.x))
	if not vert.has(x):
		return false
	var cols: Array = vert[x]
	for raw2 in cols:
		var seg2: Vector2 = raw2
		if mid.y >= seg2.x - 0.2 and mid.y <= seg2.y + 0.2:
			return true
	return false

static func _emit_edge(ctx: Dictionary, a: Vector2, b: Vector2, nrm: Vector2, skip_rims: bool) -> void:
	var d: Vector2 = b - a
	var span_l: float = d.length()
	if span_l < 0.04:
		return
	var dir: Vector2 = d / span_l
	var step: float = float(maxi(1, int(ctx["per"])))
	var spans: Array = ctx["spans"]
	var t: float = 0.0
	var run0: float = -1.0
	while t < span_l - 0.001:
		var t1: float = minf(span_l, t + step)
		var mid: Vector2 = a + dir * ((t + t1) * 0.5)
		var keep: bool = _on_rim(ctx, mid, nrm)
		if keep and skip_rims and _on_collinear_room_rim(ctx, mid, dir):
			keep = false
		if keep:
			if run0 < 0.0:
				run0 = t
		elif run0 >= 0.0:
			Seal._emit_frag_run(spans, a, dir, Vector2(run0, t), nrm)
			run0 = -1.0
		t = t1
	if run0 >= 0.0:
		Seal._emit_frag_run(spans, a, dir, Vector2(run0, span_l), nrm)

static func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	var poly: PackedVector2Array = PackedVector2Array()
	poly.append(Vector2(x0, y0))
	poly.append(Vector2(x1, y0))
	poly.append(Vector2(x1, y1))
	poly.append(Vector2(x0, y1))
	return poly

static func _fill_axis_rect(solid: PackedByteArray, sw: int, sh: int, poly: PackedVector2Array, value: int) -> bool:
	if poly.size() != 4:
		return false
	var minx: float = minf(minf(poly[0].x, poly[1].x), minf(poly[2].x, poly[3].x))
	var maxx: float = maxf(maxf(poly[0].x, poly[1].x), maxf(poly[2].x, poly[3].x))
	var miny: float = minf(minf(poly[0].y, poly[1].y), minf(poly[2].y, poly[3].y))
	var maxy: float = maxf(maxf(poly[0].y, poly[1].y), maxf(poly[2].y, poly[3].y))
	var y0: int = maxi(0, int(ceil(miny - 0.5)))
	var y1: int = mini(sh - 1, int(ceil(maxy - 0.5)) - 1)
	var x0: int = maxi(0, int(ceil(minx - 0.5)))
	var x1: int = mini(sw - 1, int(floor(maxx - 0.5)))
	if y1 < y0 or x1 < x0:
		return true
	var y: int = y0
	while y <= y1:
		var row: int = y * sw
		var x: int = x0
		while x <= x1:
			solid[row + x] = value
			x += 1
		y += 1
	return true

static func _stamp_rect(ctx: Dictionary, rect: Rect2, skip_rims: bool) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var solid: PackedByteArray = ctx["solid"]
	var sw: int = ctx["sw"]
	var sh: int = ctx["sh"]
	_fill_axis_rect(solid, sw, sh, _rect(rect.position.x, rect.position.y, rect.end.x, rect.end.y), 1)
	_emit_edge(ctx, Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.position.y), Vector2(0.0, 1.0), skip_rims)
	_emit_edge(ctx, Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, rect.end.y), Vector2(-1.0, 0.0), skip_rims)
	_emit_edge(ctx, Vector2(rect.end.x, rect.end.y), Vector2(rect.position.x, rect.end.y), Vector2(0.0, -1.0), skip_rims)
	_emit_edge(ctx, Vector2(rect.position.x, rect.end.y), Vector2(rect.position.x, rect.position.y), Vector2(1.0, 0.0), skip_rims)

## Outline resolution is fixed at 1 m (no tunable).
const FINE_M := 1.0

static func _per_m(fine_m: float) -> int:
	return clampi(int(round(1.0 / maxf(fine_m, 0.25))), 1, 4)

static func stamp(data: Dictionary, rng: RandomNumberGenerator, bal: Object) -> void:
	var _rng: RandomNumberGenerator = rng
	var _bal: Object = bal
	var fine_m: float = FINE_M
	var per: int = _per_m(fine_m)
	var grid: PackedByteArray = data["grid"]
	var w: int = int(data["w"])
	var h: int = int(data["h"])
	var rooms: Array = data["rooms"]
	var halls: Array = []
	var raw_halls: Variant = data.get("halls", [])
	if raw_halls is Array:
		halls = raw_halls
	Dbg.lt_dmark("gen_outline_up")
	Dbg.lt_dmark("gen_outline_jag")
	var sw: int = w * per
	var sh: int = h * per
	var solid: PackedByteArray = PackedByteArray()
	solid.resize(sw * sh)
	solid.fill(0)
	var spans: Array = []
	var scale: float = float(per)
	var loops: Array = []
	var horiz: Dictionary = {}
	var vert: Dictionary = {}
	var ctx: Dictionary = {
		"grid": grid, "w": w, "h": h, "per": per, "spans": spans,
		"horiz": horiz, "vert": vert, "solid": solid, "sw": sw, "sh": sh,
	}
	for room_v in rooms:
		var room: Dictionary = room_v
		var x0: float = float(int(room["x"])) * scale
		var y0: float = float(int(room["y"])) * scale
		var x1: float = float(int(room["x"]) + int(room["w"])) * scale
		var y1: float = float(int(room["y"]) + int(room["h"])) * scale
		var rect := Rect2(x0, y0, x1 - x0, y1 - y0)
		_stamp_rect(ctx, rect, false)
		loops.append(_rect(x0, y0, x1, y1))
		_room_rim_hash(ctx, rect)
	for hall_v in halls:
		var hall: Dictionary = hall_v
		if str(hall.get("k", "")) == "band":
			continue
		var hx0: float = float(int(hall["x0"])) * scale
		var hy0: float = float(int(hall["y0"])) * scale
		var hx1: float = float(int(hall["x1"]) + 1) * scale
		var hy1: float = float(int(hall["y1"]) + 1) * scale
		var hrect := Rect2(hx0, hy0, hx1 - hx0, hy1 - hy0)
		_stamp_rect(ctx, hrect, true)
		loops.append(_rect(hx0, hy0, hx1, hy1))
	Seal._seal_gaps(solid, sw, sh, spans)
	Dbg.lt_dnote("outline_loops", str(loops.size()))
	Dbg.lt_dnote("outline_spans_n", str(spans.size()))
	data["outline_fine_m"] = fine_m
	data["solid"] = solid
	data["solid_w"] = sw
	data["solid_h"] = sh
	data["solid_n"] = per
	data["outline_spans"] = spans
	data["outline_loops"] = loops
	Dbg.lt_dmark("gen_outline_spans")

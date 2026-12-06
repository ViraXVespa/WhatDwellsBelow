extends Object

## One torch per unlit room. Halls only at doorways, junctions, and dead ends.
## Brackets sit on outline spans that face floor. No 1 m face mount.

## Dungeon grid cell code (scripts/dungeon/gen.gd FLOOR); kept local so lighting never loads the generator.
const FLOOR := 1

const Spans := preload("res://scripts/graphics/torch_plan/spans.gd")
const Grid := preload("res://scripts/graphics/torch_plan/plan_grid.gd")

const Hall := preload("res://scripts/graphics/torch_plan/hall.gd")
static var _cache_key: String = ""
static var _cache: Array[Dictionary] = []
static var _room_ix: PackedInt32Array = PackedInt32Array()

static func build(host: Node, props: Array, clip: Rect2i = Rect2i()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if host == null or host.data == null:
		return out
	var grid: PackedByteArray = host.data.grid
	var map_w: int = int(host.data.w)
	var map_h: int = int(host.data.h)
	if map_w < 3 or map_h < 3 or grid.is_empty():
		return out
	var spans: Array = _span_list(host)
	if spans.is_empty():
		return out
	var rooms_n: int = (host.data.get("rooms", []) as Array).size()
	var seed_n: int = 0
	var floor_n: int = 0
	if App != null:
		seed_n = int(App.run_seed)
		floor_n = int(App.floor_n)
	var key: String = "%d:%d:%d:%d:%d:%d:%d:%d:%d:%d" % [map_w, map_h, rooms_n, spans.size(), seed_n, floor_n, clip.position.x, clip.position.y, clip.size.x, clip.size.y]
	if key == _cache_key and not _cache.is_empty():
		return _apply_lit(host, props, _cache)
	var per: int = maxi(1, int(host.data.get("solid_n", 1)))
	Spans._prep_spans(spans, per)
	var rooms: Array = host.data.get("rooms", [])
	var bounds: Rect2i = _clip_bounds(clip, map_w, map_h)
	var map_size := Vector2i(map_w, map_h)
	var inside: PackedInt32Array = _room_grid(rooms, map_w, map_h)
	_room_ix = inside
	## Shared placement state: per (span scale), used (taken cells), out (the sites).
	var place: Dictionary = {"per": per, "used": {}, "out": out}
	_room_sites(rooms, bounds, place)
	var scanned: Dictionary = _scan_halls(grid, inside, map_size, bounds)
	var mouth: PackedByteArray = scanned["mouth"]
	var hall: PackedByteArray = scanned["hall"]
	var hall_ix: PackedInt32Array = scanned["hall_ix"]
	var mouths: Array[Vector2i] = scanned["mouths"]
	_mouth_sites(mouths, mouth, map_size, place)
	Grid._thin_arr(hall, mouth, map_w, map_h, hall_ix)
	Hall._hall_rhythm(hall, hall_ix, map_size, place)
	_spur_sites(hall, hall_ix, mouth, map_size, place)
	_cache_key = key
	_cache = out
	return _apply_lit(host, props, out)

static func _clip_bounds(clip: Rect2i, map_w: int, map_h: int) -> Rect2i:
	var cx0: int = 1
	var cy0: int = 1
	var cx1: int = map_w - 1
	var cy1: int = map_h - 1
	if clip.size.x > 0 and clip.size.y > 0:
		cx0 = clampi(clip.position.x, 1, map_w - 1)
		cy0 = clampi(clip.position.y, 1, map_h - 1)
		cx1 = clampi(clip.position.x + clip.size.x, 1, map_w - 1)
		cy1 = clampi(clip.position.y + clip.size.y, 1, map_h - 1)
	return Rect2i(cx0, cy0, cx1 - cx0, cy1 - cy0)

static func _room_grid(rooms: Array, map_w: int, map_h: int) -> PackedInt32Array:
	var inside: PackedInt32Array = PackedInt32Array()
	inside.resize(map_w * map_h)
	inside.fill(-1)
	_stamp_rooms(inside, rooms, map_w, map_h)
	return inside

static func _room_sites(rooms: Array, bounds: Rect2i, place: Dictionary) -> void:
	var per: int = place["per"]
	var used: Dictionary = place["used"]
	var out: Array = place["out"]
	for i2 in rooms.size():
		var room2: Dictionary = rooms[i2]
		var rx2: int = int(room2["x"])
		var ry2: int = int(room2["y"])
		var rw2: int = int(room2["w"])
		var rh2: int = int(room2["h"])
		if _room_outside(rx2, ry2, rw2, rh2, bounds):
			continue
		var site: Dictionary = Spans._span_in_room(room2, per)
		if site.is_empty():
			continue
		used[Vector2i(int(site["fx"]), int(site["fz"]))] = true
		out.append(site)

static func _room_outside(rx: int, ry: int, rw: int, rh: int, bounds: Rect2i) -> bool:
	return rx + rw < bounds.position.x or ry + rh < bounds.position.y or rx > bounds.end.x or ry > bounds.end.y

static func _scan_halls(grid: PackedByteArray, inside: PackedInt32Array, map_size: Vector2i, bounds: Rect2i) -> Dictionary:
	var mouth: PackedByteArray = PackedByteArray()
	var hall: PackedByteArray = PackedByteArray()
	mouth.resize(map_size.x * map_size.y)
	hall.resize(map_size.x * map_size.y)
	mouth.fill(0)
	hall.fill(0)
	var mouths: Array[Vector2i] = []
	var hall_ix: PackedInt32Array = PackedInt32Array()
	var y2: int = bounds.position.y
	while y2 < bounds.end.y:
		var row2: int = y2 * map_size.x
		var x2: int = bounds.position.x
		while x2 < bounds.end.x:
			var i3: int = row2 + x2
			if inside[i3] >= 0:
				x2 += 1
				continue
			if grid[i3] != FLOOR:
				x2 += 1
				continue
			hall[i3] = 1
			hall_ix.append(i3)
			if Grid._touches_room_arr(grid, inside, map_size, Vector2i(x2, y2)):
				mouth[i3] = 1
				mouths.append(Vector2i(x2, y2))
			x2 += 1
		y2 += 1
	return {"mouth": mouth, "hall": hall, "hall_ix": hall_ix, "mouths": mouths}

static func _mouth_sites(mouths: Array[Vector2i], mouth: PackedByteArray, map_size: Vector2i, place: Dictionary) -> void:
	var per: int = place["per"]
	var used: Dictionary = place["used"]
	var out: Array = place["out"]
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(map_size.x * map_size.y)
	seen.fill(0)
	for mi in mouths.size():
		var start: Vector2i = mouths[mi]
		var si: int = start.y * map_size.x + start.x
		if seen[si] != 0:
			continue
		var run: Array[Vector2i] = _mouth_run(mouth, seen, start, map_size.x, map_size.y)
		if run.is_empty():
			continue
		var hall_site: Dictionary = Spans._run_site(run, per)
		if hall_site.is_empty():
			continue
		var at: Vector2i = Vector2i(int(hall_site["fx"]), int(hall_site["fz"]))
		if Hall._taken(used, at):
			continue
		used[at] = true
		out.append(hall_site)

static func _mouth_run(mouth: PackedByteArray, seen: PackedByteArray, start: Vector2i, map_w: int, map_h: int) -> Array[Vector2i]:
	var run: Array[Vector2i] = []
	var q: Array[Vector2i] = [start]
	seen[start.y * map_w + start.x] = 1
	var head: int = 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		run.append(cur)
		for d: Vector2i in Grid.DIRS:
			var nxt: Vector2i = cur + d
			if nxt.x < 1 or nxt.y < 1 or nxt.x > map_w - 2 or nxt.y > map_h - 2:
				continue
			var ni: int = nxt.y * map_w + nxt.x
			if mouth[ni] != 0 and seen[ni] == 0:
				seen[ni] = 1
				q.append(nxt)
	return run

static func _spur_sites(hall: PackedByteArray, hall_ix: PackedInt32Array, mouth: PackedByteArray, map_size: Vector2i, place: Dictionary) -> void:
	var per: int = place["per"]
	var used: Dictionary = place["used"]
	var out: Array = place["out"]
	var hi3: int = 0
	while hi3 < hall_ix.size():
		var i4: int = hall_ix[hi3]
		hi3 += 1
		if hall[i4] == 0:
			continue
		if mouth[i4] != 0:
			continue
		var y3: int = int(float(i4) / float(map_size.x))
		var x3: int = i4 - y3 * map_size.x
		var spot: Vector2i = Vector2i(x3, y3)
		var exits: int = Grid._ring_exits_arr(hall, map_size, spot)
		if exits != 1 and exits < 3:
			continue
		if Hall._taken(used, spot):
			continue
		var spur: Dictionary = Spans._span_at(per, spot)
		if spur.is_empty():
			continue
		var mounted: Vector2i = Vector2i(int(spur["fx"]), int(spur["fz"]))
		if Hall._taken(used, mounted):
			continue
		used[mounted] = true
		out.append(spur)
static func _apply_lit(host: Node, props: Array, layout: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if host == null or host.data == null or layout.is_empty():
		return out
	var map_w: int = int(host.data.w)
	var map_h: int = int(host.data.h)
	var rooms: Array = host.data.get("rooms", [])
	var inside: PackedInt32Array = _room_ix
	if inside.size() != map_w * map_h:
		inside = PackedInt32Array()
		inside.resize(map_w * map_h)
		inside.fill(-1)
		_stamp_rooms(inside, rooms, map_w, map_h)
		_room_ix = inside
	var lit: PackedByteArray = _lit_rooms(props, inside, map_w, map_h, rooms.size())
	return _filter_layout(layout, inside, map_w, map_h, lit)

static func _lit_rooms(props: Array, inside: PackedInt32Array, map_w: int, map_h: int, room_count: int) -> PackedByteArray:
	var lit: PackedByteArray = PackedByteArray()
	lit.resize(room_count)
	lit.fill(0)
	for node in props:
		if not is_instance_valid(node):
			continue
		var cell: Vector2i = _prop_cell(node)
		if cell.x < 0 or cell.y < 0 or cell.x >= map_w or cell.y >= map_h:
			continue
		var ri: int = inside[cell.y * map_w + cell.x]
		if ri >= 0:
			lit[ri] = 1
	return lit

static func _filter_layout(layout: Array[Dictionary], inside: PackedInt32Array, map_w: int, map_h: int, lit: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used: Dictionary = {}
	for item in layout:
		var site: Dictionary = item
		var fx: int = int(site.get("fx", -1))
		var fz: int = int(site.get("fz", -1))
		if fx < 0 or fz < 0 or fx >= map_w or fz >= map_h:
			continue
		var room_i: int = inside[fz * map_w + fx]
		if room_i >= 0 and lit[room_i] != 0:
			continue
		var at: Vector2i = Vector2i(fx, fz)
		if Hall._taken(used, at):
			continue
		used[at] = true
		out.append(site)
	return out

static func _stamp_rooms(inside: PackedInt32Array, rooms: Array, map_w: int, map_h: int) -> void:
	for i in rooms.size():
		_stamp_room(inside, rooms[i], i, map_w, map_h)

## One room's cells into the room-index grid.
static func _stamp_room(inside: PackedInt32Array, room: Dictionary, i: int, map_w: int, map_h: int) -> void:
	var rx: int = int(room["x"])
	var ry: int = int(room["y"])
	var rw: int = int(room["w"])
	var rh: int = int(room["h"])
	var y: int = ry
	while y < ry + rh:
		if y >= 0 and y < map_h:
			var row: int = y * map_w
			var x: int = rx
			while x < rx + rw:
				if x >= 0 and x < map_w:
					inside[row + x] = i
				x += 1
		y += 1

static func _prop_cell(node: Node) -> Vector2i:
	if str(node.get("kind")) == "crystal":
		var raw: Variant = node.get("crystal_cell")
		if raw is Vector2i:
			return raw
	var p: Vector3 = (node as Node3D).global_position
	return Vector2i(int(round(p.x - 0.5)), int(round(p.z - 0.5)))

static func _span_list(host: Node) -> Array:
	var raw: Variant = host.data.get("outline_spans", [])
	if raw is Array:
		return raw
	return []

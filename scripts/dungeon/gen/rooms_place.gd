extends Object

## Hall ambush / dead-end marks. Host module is scripts/dungeon/gen/rooms.gd.

const WALL := 0
const FLOOR := 1
const Carve := preload("res://scripts/dungeon/gen/carve.gd")

static func idx(x: int, y: int, w: int) -> int:
	return y * w + x

static func floor_nbs(grid: PackedByteArray, w: int, h: int, x: int, y: int) -> int:
	var n: int = 0
	var i: int = y * w + x
	if x + 1 < w - 1 and grid[i + 1] == FLOOR:
		n += 1
	if x - 1 >= 1 and grid[i - 1] == FLOOR:
		n += 1
	if y + 1 < h - 1 and grid[i + w] == FLOOR:
		n += 1
	if y - 1 >= 1 and grid[i - w] == FLOOR:
		n += 1
	return n

static func in_room(r: Dictionary, c: Vector2i) -> bool:
	return c.x >= int(r.x) and c.y >= int(r.y) and c.x < int(r.x) + int(r.w) and c.y < int(r.y) + int(r.h)

static func room_exits(grid: PackedByteArray, w: int, h: int, r: Dictionary) -> int:
	var seen := {}
	var nbs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for yy in range(int(r.y), int(r.y) + int(r.h)):
		for xx in range(int(r.x), int(r.x) + int(r.w)):
			for d in nbs:
				var nx: int = xx + d.x
				var ny: int = yy + d.y
				if nx < 1 or ny < 1 or nx >= w - 1 or ny >= h - 1:
					continue
				if grid[idx(nx, ny, w)] != FLOOR:
					continue
				var c := Vector2i(nx, ny)
				if in_room(r, c) or seen.has(c):
					continue
				seen[c] = true
	return seen.size()

static func _ambush_roomish(w: int, h: int, rooms: Array) -> PackedByteArray:
	var roomish: PackedByteArray = PackedByteArray()
	roomish.resize(w * h)
	roomish.fill(0)
	for r in rooms:
		var x0: int = int(r.x) - 1
		var y0: int = int(r.y) - 1
		var x1: int = int(r.x) + int(r.w)
		var y1: int = int(r.y) + int(r.h)
		var yy: int = y0
		while yy <= y1:
			if yy >= 0 and yy < h:
				var row: int = yy * w
				var xx: int = x0
				while xx <= x1:
					if xx >= 0 and xx < w:
						roomish[row + xx] = 1
					xx += 1
			yy += 1
	return roomish

static func _ambush_halls(grid: PackedByteArray, w: int, h: int, roomish: PackedByteArray) -> Array[Vector2i]:
	var halls: Array[Vector2i] = []
	for y in range(1, h - 1):
		var row2: int = y * w
		for x in range(1, w - 1):
			var i: int = row2 + x
			if grid[i] != FLOOR:
				continue
			if roomish[i] != 0:
				continue
			if floor_nbs(grid, w, h, x, y) >= 2:
				halls.append(Vector2i(x, y))
	return halls

## First-come cells kept at least `spacing` apart (manhattan); cap > 0 stops at that many.
static func _spaced_pick(cells: Array, spacing: int, cap: int) -> Array:
	var out: Array = []
	for c in cells:
		if cap > 0 and out.size() >= cap:
			break
		var ok := true
		for p in out:
			var q: Vector2i = p
			if absi(q.x - c.x) + absi(q.y - c.y) < spacing:
				ok = false
				break
		if ok:
			out.append(c)
	return out

static func mark_ambushes(grid: PackedByteArray, w: int, h: int, rooms: Array, bal: Object = null) -> Array:
	var roomish: PackedByteArray = _ambush_roomish(w, h, rooms)
	var halls: Array[Vector2i] = _ambush_halls(grid, w, h, roomish)
	var rng := RandomNumberGenerator.new()
	rng.seed = w * 73856093 + h * 19349663 + halls.size()
	shuffle_i(rng, halls)
	var spacing := 10
	var cap := 40
	if bal:
		spacing = maxi(4, int(bal.get("ambush_spacing")))
		cap = maxi(4, int(bal.get("ambush_cap")))
	return _spaced_pick(halls, spacing, cap)

static func _deadend_inside(w: int, h: int, rooms: Array) -> PackedByteArray:
	var inside: PackedByteArray = PackedByteArray()
	inside.resize(w * h)
	inside.fill(0)
	for r in rooms:
		var ry: int = int(r.y)
		var rx: int = int(r.x)
		var rh: int = int(r.h)
		var rw: int = int(r.w)
		var y0: int = ry
		while y0 < ry + rh:
			if y0 >= 0 and y0 < h:
				var row: int = y0 * w
				var x0: int = rx
				while x0 < rx + rw:
					if x0 >= 0 and x0 < w:
						inside[row + x0] = 1
					x0 += 1
			y0 += 1
	return inside

static func _deadend_room_cells(grid: PackedByteArray, w: int, h: int, rooms: Array) -> Array:
	var out: Array = []
	for r in rooms:
		var kind: String = str(r.get("kind", "normal"))
		if kind != "spawn" and kind != "boss":
			if room_exits(grid, w, h, r) <= 1:
				out.append(Carve.center(r))
	return out

static func _deadend_hall_cells(grid: PackedByteArray, w: int, h: int, inside: PackedByteArray) -> Array:
	var out: Array = []
	for y in range(1, h - 1):
		var row2: int = y * w
		for x in range(1, w - 1):
			var i: int = row2 + x
			if grid[i] != FLOOR:
				continue
			if floor_nbs(grid, w, h, x, y) != 1:
				continue
			if inside[i] != 0:
				continue
			out.append(Vector2i(x, y))
	return out

static func mark_deadends(grid: PackedByteArray, w: int, h: int, rooms: Array) -> Array:
	var inside: PackedByteArray = _deadend_inside(w, h, rooms)
	var out: Array = _deadend_room_cells(grid, w, h, rooms)
	out.append_array(_deadend_hall_cells(grid, w, h, inside))
	return _spaced_pick(out, 8, 0)

## Fisher-Yates on rng (rooms.gd delegates here so this helper never loads its facade).
static func shuffle_i(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in arr.size():
		var j := rng.randi_range(i, arr.size() - 1)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

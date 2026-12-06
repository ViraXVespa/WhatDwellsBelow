extends Object

## Gen carve near-mask and hug checks for winding halls. Owns the near mask.

const Hall := preload("res://scripts/dungeon/gen/carve_hall.gd")

static var _near: PackedByteArray = PackedByteArray()
static var _near_w: int = 0

static func _near_stamp(w: int, h: int, x: int, y: int, r: int) -> void:
	var y0: int = maxi(0, y - r)
	var y1: int = mini(h - 1, y + r)
	var x0: int = maxi(0, x - r)
	var x1: int = mini(w - 1, x + r)
	_near_fill(w, x0, y0, x1, y1)

static func _near_fill(w: int, x0: int, y0: int, x1: int, y1: int) -> void:
	var yy: int = y0
	while yy <= y1:
		var row: int = yy * w
		var xx: int = x0
		while xx <= x1:
			_near[row + xx] = 1
			xx += 1
		yy += 1

static func _near_build(grid: PackedByteArray, w: int, h: int, gap: int, rooms: Array = []) -> void:
	var n: int = w * h
	_near.resize(n)
	_near.fill(0)
	_near_w = w
	var r: int = maxi(1, gap)
	if rooms.size() > 0:
		var ri: int = 0
		while ri < rooms.size():
			var rr: Dictionary = rooms[ri]
			ri += 1
			var x0: int = maxi(0, int(rr["x"]) - r)
			var y0: int = maxi(0, int(rr["y"]) - r)
			var x1: int = mini(w - 1, int(rr["x"]) + int(rr["w"]) - 1 + r)
			var y1: int = mini(h - 1, int(rr["y"]) + int(rr["h"]) - 1 + r)
			_near_fill(w, x0, y0, x1, y1)
		return
	var y: int = 1
	while y < h - 1:
		var row: int = y * w
		var x: int = 1
		while x < w - 1:
			if grid[row + x] == Hall.FLOOR:
				_near_stamp(w, h, x, y, r)
			x += 1
		y += 1
static func _near_paint_axis(w: int, h: int, a: Vector2i, b: Vector2i, gap: int) -> void:
	var r: int = maxi(1, gap)
	var heading: Vector2i = Vector2i(0, 0)
	if b.x != a.x:
		heading = Vector2i(1 if b.x > a.x else -1, 0)
	elif b.y != a.y:
		heading = Vector2i(0, 1 if b.y > a.y else -1)
	else:
		_near_stamp(w, h, a.x, a.y, r)
		return
	var x: int = a.x
	var y: int = a.y
	var guard: int = 0
	var limit: int = absi(a.x - b.x) + absi(a.y - b.y) + 4
	while guard < limit:
		guard += 1
		_near_stamp(w, h, x, y, r)
		if x == b.x and y == b.y:
			return
		x += heading.x
		y += heading.y
static func _hug_gap() -> int:
	var floor_min: int = 3
	var gap: int = 4
	if App.bal:
		floor_min = maxi(1, int(App.bal.get("hall_hug_gap_min")))
		gap = int(App.bal.get("hall_hug_gap"))
	return maxi(floor_min, gap)

static func _cell_hugs(grid: PackedByteArray, w: int, h: int, x: int, y: int, gap: int, a: Dictionary, b: Dictionary) -> bool:
	var r: int = maxi(1, gap)
	var ra := Rect2i(int(a["x"]), int(a["y"]), int(a["w"]), int(a["h"]))
	var rb := Rect2i(int(b["x"]), int(b["y"]), int(b["w"]), int(b["h"]))
	var y0: int = maxi(1, y - r)
	var y1: int = mini(h - 2, y + r)
	var x0: int = maxi(1, x - r)
	var x1: int = mini(w - 2, x + r)
	for yy in range(y0, y1 + 1):
		for xx in range(x0, x1 + 1):
			if xx == x and yy == y:
				continue
			if _floor_outside_rooms(grid, Vector2i(w, h), Vector2i(xx, yy), ra, rb):
				return true
	return false

## A floor cell that lies in neither room (a hall hugging another room's wall, not its own).
static func _floor_outside_rooms(grid: PackedByteArray, size: Vector2i, cell: Vector2i, ra: Rect2i, rb: Rect2i) -> bool:
	if grid[cell.y * size.x + cell.x] != Hall.FLOOR:
		return false
	return not ra.has_point(cell) and not rb.has_point(cell)

static func _axis_heading(a: Vector2i, b: Vector2i) -> Vector2i:
	if b.x != a.x:
		return Vector2i(1 if b.x > a.x else -1, 0)
	if b.y != a.y:
		return Vector2i(0, 1 if b.y > a.y else -1)
	return Vector2i.ZERO

static func _axis_cell_hugs(grid: PackedByteArray, w: int, h: int, x: int, y: int, gap: int, ra: Dictionary, rb: Dictionary, use_near: bool) -> bool:
	var i: int = y * w + x
	if grid[i] != Hall.FLOOR and (not use_near or _near[i] != 0):
		return _cell_hugs(grid, w, h, x, y, gap, ra, rb)
	return false

static func _axis_hugs(grid: PackedByteArray, w: int, h: int, a: Vector2i, b: Vector2i, gap: int, ra: Dictionary, rb: Dictionary) -> bool:
	var heading: Vector2i = _axis_heading(a, b)
	if heading == Vector2i.ZERO:
		return false
	var use_near: bool = _near.size() == w * h
	var x: int = a.x
	var y: int = a.y
	var guard: int = 0
	var limit: int = absi(a.x - b.x) + absi(a.y - b.y) + 4
	while guard < limit:
		guard += 1
		if x < 1 or y < 1 or x > w - 3 or y > h - 3:
			return true
		if _axis_cell_hugs(grid, w, h, x, y, gap, ra, rb, use_near):
			return true
		if x == b.x and y == b.y:
			return false
		x += heading.x
		y += heading.y
	return true
static func _dogleg_mid(grid: PackedByteArray, w: int, h: int, a: Vector2i, b: Vector2i, gap: int, ra: Dictionary, rb: Dictionary) -> Vector2i:
	var mids: Array[Vector2i] = [Vector2i(b.x, a.y), Vector2i(a.x, b.y)]
	for mid in mids:
		if _axis_hugs(grid, w, h, a, mid, gap, ra, rb):
			continue
		if _axis_hugs(grid, w, h, mid, b, gap, ra, rb):
			continue
		return mid
	return Vector2i(-9999, -9999)

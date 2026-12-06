extends Object

## Gen carve hall bookkeeping: width rolls, span dig, axis carve, hall rect notes. Owns the hall list.

const WALL := 0
const FLOOR := 1

static var _halls: Array = []

static func begin_halls() -> void:
	_halls = []

static func take_halls() -> Array:
	var out: Array = _halls
	_halls = []
	return out

static func _note_rect(size: Vector2i, a: Vector2i, b: Vector2i, heading: Vector2i, width: int) -> void:
	var span_n: int = maxi(1, width)
	var xa: int = mini(a.x, b.x)
	var xb: int = maxi(a.x, b.x)
	var ya: int = mini(a.y, b.y)
	var yb: int = maxi(a.y, b.y)
	var rx0: int = xa
	var ry0: int = ya
	var rx1: int = xb
	var ry1: int = yb
	if heading.y == 0:
		ry1 = ya + span_n - 1
	else:
		rx1 = xa + span_n - 1
	if xb < 1 or xa > size.x - 2 or yb < 1 or ya > size.y - 2:
		return
	rx0 = clampi(rx0, 1, size.x - 2)
	ry0 = clampi(ry0, 1, size.y - 2)
	rx1 = clampi(rx1, 1, size.x - 2)
	ry1 = clampi(ry1, 1, size.y - 2)
	if rx1 < rx0 or ry1 < ry0:
		return
	_halls.append({"k": "rect", "x0": rx0, "y0": ry0, "x1": rx1, "y1": ry1})

static func _hall_w_min() -> int:
	if App.bal:
		return clampi(int(App.bal.get("hall_w_min")), 1, 4)
	return 2

static func _hall_w_mode() -> int:
	if App.bal:
		return clampi(int(App.bal.get("hall_w_mode")), 2, 4)
	return 3

static func _hall_w_max() -> int:
	if App.bal:
		return clampi(int(App.bal.get("hall_w_max")), 2, 6)
	return 4

static func _hall_interval() -> int:
	if App.bal:
		return maxi(4, int(App.bal.get("hall_w_interval")))
	return 10

static func roll_hall_width(rng: RandomNumberGenerator) -> int:
	var lo := _hall_w_min()
	var mid := clampi(_hall_w_mode(), lo, _hall_w_max())
	var hi := maxi(mid, _hall_w_max())
	var min_pct := 0.15
	var mode_pct := 0.60
	if App.bal:
		min_pct = clampf(float(App.bal.get("hall_w_min_pct")), 0.0, 1.0)
		mode_pct = clampf(float(App.bal.get("hall_w_mode_pct")), 0.0, 1.0)
	var roll := rng.randf()
	if roll < min_pct:
		return lo
	if roll < min_pct + mode_pct:
		return mid
	return hi

static func dig_span(grid: PackedByteArray, size: Vector2i, cell: Vector2i, heading: Vector2i, width: int) -> void:
	var n: int = maxi(1, width)
	if heading.y == 0:
		if cell.x <= 0 or cell.x >= size.x - 1:
			return
		_dig_line(grid, size, cell, Vector2i(0, 1), n)
	else:
		if cell.y <= 0 or cell.y >= size.y - 1:
			return
		_dig_line(grid, size, cell, Vector2i(1, 0), n)

## Dig n floor cells from `start` along `along` (inside the map border).
static func _dig_line(grid: PackedByteArray, size: Vector2i, start: Vector2i, along: Vector2i, n: int) -> void:
	var i: int = 0
	while i < n:
		var c: Vector2i = start + along * i
		if c.x > 0 and c.x < size.x - 1 and c.y > 0 and c.y < size.y - 1:
			grid[c.y * size.x + c.x] = FLOOR
		i += 1

static func _carve_axis(grid: PackedByteArray, size: Vector2i, a: Vector2i, b: Vector2i, width: int) -> void:
	if a == b:
		dig_span(grid, size, a, Vector2i(1, 0), width)
		_note_rect(size, a, a, Vector2i(1, 0), width)
		return
	var heading: Vector2i = Vector2i(0, 0)
	if b.x != a.x:
		heading = Vector2i(1 if b.x > a.x else -1, 0)
	else:
		heading = Vector2i(0, 1 if b.y > a.y else -1)
	var x: int = a.x
	var y: int = a.y
	var guard: int = 0
	var limit: int = absi(a.x - b.x) + absi(a.y - b.y) + 4
	while (x != b.x or y != b.y) and guard < limit:
		guard += 1
		dig_span(grid, size, Vector2i(x, y), heading, width)
		x = clampi(x + heading.x, 1, size.x - 3)
		y = clampi(y + heading.y, 1, size.y - 3)
	dig_span(grid, size, b, heading, width)
	_note_rect(size, a, b, heading, width)

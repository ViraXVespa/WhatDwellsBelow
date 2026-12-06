extends Object

## Split from light_stamp.gd: _disc, _fov_mark, _mark_ray....

const K := preload("res://scripts/graphics/light_stamp/stamp_k.gd")
const Grid := preload("res://scripts/graphics/light_stamp/stamp_grid.gd")

static var _vis_buf: PackedByteArray = PackedByteArray()
## Debug plant only (dungeon_wall_check): stamp without wall line-of-sight, the leaking path.
static var plant_leak := false

static func _disc(
	ch: Array[PackedFloat32Array],
	extent: Vector2i,
	src: Dictionary,
	origin: Vector2i,
	n: int = 1
) -> void:
	var reach: float = float(src["reach"])
	if reach < 0.25:
		return
	var mx: float = float(src["mx"])
	var mz: float = float(src["mz"])
	var start_i: int = _seed(extent, Vector2(mx, mz), origin)
	if start_i < 0:
		return
	var sy: int = int(float(start_i) / float(extent.x))
	var sx: int = start_i - sy * extent.x
	var rpx: int = int(ceil(reach * float(K.SUB)))
	var bounds: Rect2i = _disc_bounds(extent, Vector2i(sx, sy), rpx)
	var block: bool = bool(src.get("occlude", true)) and not plant_leak
	var mark: bool = n >= 1 and block
	if mark:
		_fov_mark(extent, Vector2i(sx, sy), bounds)
	_disc_paint(ch, extent, bounds, origin, src, mark)

## The falloff over the disc rect: every lit floor texel in line of sight takes the light's colour.
static func _disc_paint(
	ch: Array[PackedFloat32Array],
	extent: Vector2i,
	bounds: Rect2i,
	origin: Vector2i,
	src: Dictionary,
	mark: bool
) -> void:
	var walk: PackedByteArray = Grid._walk_buf
	var rr: PackedFloat32Array = ch[0]
	var gg: PackedFloat32Array = ch[1]
	var bb: PackedFloat32Array = ch[2]
	var reach: float = float(src["reach"])
	var energy: float = float(src["energy"])
	var col: Color = src["col"] as Color
	var mx: float = float(src["mx"])
	var mz: float = float(src["mz"])
	var py: int = bounds.position.y
	while py < bounds.end.y:
		var row: int = py * extent.x
		var px: int = bounds.position.x
		while px < bounds.end.x:
			var i: int = row + px
			if walk[i] == 1 and (not mark or _vis_buf[i] != 0):
				var wx: float = float(origin.x) + (float(px) + 0.5) / float(K.SUB)
				var wz: float = float(origin.y) + (float(py) + 0.5) / float(K.SUB)
				var dist: float = sqrt((wx - mx) * (wx - mx) + (wz - mz) * (wz - mz))
				if dist <= reach:
					var fall: float = energy * (1.0 - dist / reach)
					rr[i] = minf(rr[i] + col.r * fall, 1.0)
					gg[i] = minf(gg[i] + col.g * fall, 1.0)
					bb[i] = minf(bb[i] + col.b * fall, 1.0)
			px += 1
		py += 1

## The pixel rect a disc of rpx texels around at can touch, clamped to the stamp.
static func _disc_bounds(extent: Vector2i, at: Vector2i, rpx: int) -> Rect2i:
	var px0: int = maxi(0, at.x - rpx)
	var py0: int = maxi(0, at.y - rpx)
	var px1: int = mini(extent.x - 1, at.x + rpx)
	var py1: int = mini(extent.y - 1, at.y + rpx)
	return Rect2i(px0, py0, px1 - px0 + 1, py1 - py0 + 1)

static func _fov_mark(extent: Vector2i, at: Vector2i, bounds: Rect2i) -> void:
	var iw: int = extent.x
	var ih: int = extent.y
	var need: int = iw * ih
	if _vis_buf.size() != need:
		_vis_buf.resize(need)
		_vis_buf.fill(0)
	else:
		var zy: int = bounds.position.y
		while zy < bounds.end.y:
			var zrow: int = zy * iw
			var zx: int = bounds.position.x
			while zx < bounds.end.x:
				_vis_buf[zrow + zx] = 0
				zx += 1
			zy += 1
	var px: int = bounds.position.x
	while px < bounds.end.x:
		_mark_ray(extent, at, Vector2i(px, bounds.position.y))
		_mark_ray(extent, at, Vector2i(px, bounds.end.y - 1))
		px += 1
	var py: int = bounds.position.y + 1
	while py < bounds.end.y - 1:
		_mark_ray(extent, at, Vector2i(bounds.position.x, py))
		_mark_ray(extent, at, Vector2i(bounds.end.x - 1, py))
		py += 1

static func _mark_ray(extent: Vector2i, from: Vector2i, to: Vector2i) -> void:
	var walk: PackedByteArray = Grid._walk_buf
	if _outside(extent, from.x, from.y):
		return
	if walk[from.y * extent.x + from.x] != 1:
		return
	_vis_buf[from.y * extent.x + from.x] = 1
	if from == to:
		return
	var dx: int = to.x - from.x
	var dy: int = to.y - from.y
	var nx: int = absi(dx)
	var ny: int = absi(dy)
	var step: Vector2i = _ray_steps(dx, dy)
	var x: int = from.x
	var y: int = from.y
	var ix: int = 0
	var iy: int = 0
	while ix < nx or iy < ny:
		var decision: int = (1 + 2 * ix) * ny - (1 + 2 * iy) * nx
		var moved: Array[int] = _ray_advance(extent, decision, step, [x, y, ix, iy])
		if moved.is_empty():
			return
		x = moved[0]
		y = moved[1]
		ix = moved[2]
		iy = moved[3]
		if _ray_blocked(extent, x, y):
			return
		if walk[y * extent.x + x] == 1:
			_vis_buf[y * extent.x + x] = 1

static func _ray_steps(dx: int, dy: int) -> Vector2i:
	var step_x: int = 0
	var step_y: int = 0
	if dx > 0:
		step_x = 1
	elif dx < 0:
		step_x = -1
	if dy > 0:
		step_y = 1
	elif dy < 0:
		step_y = -1
	return Vector2i(step_x, step_y)

## One Bresenham step of the ray: the next [x, y, ix, iy], or [] when the step leaves the grid or a wall corner blocks it.
static func _ray_advance(extent: Vector2i, decision: int, step: Vector2i, state: Array[int]) -> Array[int]:
	var walk: PackedByteArray = Grid._walk_buf
	var x: int = state[0]
	var y: int = state[1]
	var ix: int = state[2]
	var iy: int = state[3]
	if decision == 0:
		var cx: int = x + step.x
		var cy: int = y + step.y
		if cx < 0 or cy < 0 or cx >= extent.x or cy >= extent.y:
			return []
		if walk[y * extent.x + cx] == 2 or walk[cy * extent.x + x] == 2:
			return []
		return [cx, cy, ix + 1, iy + 1]
	if decision < 0:
		return [x + step.x, y, ix + 1, iy]
	return [x, y + step.y, ix, iy + 1]

static func _ray_blocked(extent: Vector2i, x: int, y: int) -> bool:
	if _outside(extent, x, y):
		return true
	return Grid._walk_buf[y * extent.x + x] == 2

static func _outside(extent: Vector2i, x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= extent.x or y >= extent.y

static func _seed(extent: Vector2i, pos: Vector2, origin: Vector2i) -> int:
	var cx: int = int(floor((pos.x - float(origin.x)) * float(K.SUB)))
	var cy: int = int(floor((pos.y - float(origin.y)) * float(K.SUB)))
	for rad in range(0, 3):
		for oy in range(-rad, rad + 1):
			for ox in range(-rad, rad + 1):
				if rad > 0 and absi(ox) != rad and absi(oy) != rad:
					continue
				var hit: int = _seed_try(extent, cx + ox, cy + oy)
				if hit >= 0:
					return hit
	return -1

## One offset cell of the seed search: its walk index when it is floor, else -1.
static func _seed_try(extent: Vector2i, px: int, py: int) -> int:
	if px < 0 or py < 0 or px >= extent.x or py >= extent.y:
		return -1
	var i: int = py * extent.x + px
	if Grid._walk_buf[i] == 1:
		return i
	return -1

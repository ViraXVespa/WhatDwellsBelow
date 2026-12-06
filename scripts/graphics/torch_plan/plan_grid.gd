extends Object

## Torch plan grid tests: thin cells, ring exits, room touch.

## Dungeon grid cell code (scripts/dungeon/gen.gd FLOOR); kept local so lighting never loads the generator.
const FLOOR := 1

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
const RING: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]

static func _thin_arr(
	mask: PackedByteArray, mouths: PackedByteArray, w: int, h: int, live_src: PackedInt32Array
) -> void:
	var live: PackedInt32Array = PackedInt32Array()
	var s0: int = 0
	while s0 < live_src.size():
		var i0: int = live_src[s0]
		s0 += 1
		if mask[i0] != 0 and mouths[i0] == 0:
			live.append(i0)
	var step: int = 0
	while step < 6:
		step += 1
		var peel: PackedInt32Array = PackedInt32Array()
		var keep: PackedInt32Array = PackedInt32Array()
		var k: int = 0
		while k < live.size():
			var i: int = live[k]
			k += 1
			if mask[i] == 0:
				continue
			var y: int = int(float(i) / float(w))
			var x: int = i - y * w
			if _peelable_arr(mask, mouths, Vector2i(w, h), Vector2i(x, y)):
				peel.append(i)
			else:
				keep.append(i)
		var j: int = 0
		while j < peel.size():
			mask[peel[j]] = 0
			j += 1
		if peel.is_empty():
			break
		live = keep

static func _peelable_arr(mask: PackedByteArray, mouths: PackedByteArray, extent: Vector2i, cell: Vector2i) -> bool:
	var i: int = cell.y * extent.x + cell.x
	if mouths[i] != 0:
		return false
	var orth: int = 0
	var pos_side: bool = false
	for d: Vector2i in DIRS:
		var nx: int = cell.x + d.x
		var ny: int = cell.y + d.y
		var ni: int = ny * extent.x + nx
		if mask[ni] != 0:
			orth += 1
		elif (d.x > 0 or d.y > 0) and mask[i - d.y * extent.x - d.x] != 0:
			pos_side = true
	if orth < 2 or not pos_side:
		return false
	return _ring_exits_arr(mask, extent, cell) == 1

static func _ring_exits_arr(mask: PackedByteArray, extent: Vector2i, cell: Vector2i) -> int:
	var any: bool = false
	var on0: bool = false
	var prev: bool = false
	var exits: int = 0
	var i: int = 0
	while i < 8:
		var hit: bool = _ring_hit(mask, extent, cell, i)
		if i == 0:
			on0 = hit
		else:
			if hit and not prev:
				exits += 1
		if hit:
			any = true
		prev = hit
		i += 1
	if on0 and not prev:
		exits += 1
	if not any:
		return 0
	return exits

## One ring neighbour of cell is a live mask cell.
static func _ring_hit(mask: PackedByteArray, extent: Vector2i, cell: Vector2i, i: int) -> bool:
	var n: Vector2i = cell + RING[i]
	return n.x >= 0 and n.y >= 0 and n.x < extent.x and n.y < extent.y and mask[n.y * extent.x + n.x] != 0

static func _touches_room_arr(
	grid: PackedByteArray,
	inside: PackedInt32Array,
	map_size: Vector2i,
	cell: Vector2i
) -> bool:
	for d: Vector2i in DIRS:
		var nx: int = cell.x + d.x
		var ny: int = cell.y + d.y
		if nx < 0 or ny < 0 or nx >= map_size.x or ny >= map_size.y:
			continue
		var ni: int = ny * map_size.x + nx
		if inside[ni] < 0:
			continue
		if grid[ni] == FLOOR:
			return true
	return false

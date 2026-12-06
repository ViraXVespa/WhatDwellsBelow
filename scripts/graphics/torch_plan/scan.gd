extends Object

## Split from torch_plan.gd: _scan_halls, FLOOR.

const Grid := preload("res://scripts/graphics/torch_plan/plan_grid.gd")

## Dungeon grid cell code (scripts/dungeon/gen.gd FLOOR); kept local so lighting never loads the generator.
const FLOOR := 1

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

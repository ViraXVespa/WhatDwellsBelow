class_name FloorGrid
extends RefCounted

## The baked walkable floor, as the behaviour library sees it
## (design/systems/enemy-ai.md: spawn placement is "BFS over
## generation's baked walkable floor").
##
## Generation (Phase 6) will bake the real grid; this class is
## the contract the primitives and the spawn ecology consume —
## walkability, cell kind, line-of-sight, BFS paths and
## distances, and the spawn placement law — so the retune can
## hand over its baked grid behind the same shape.
##
## Cell kinds: WALL and VOID are not walkable. FLOOR is a room
## floor. HALL is a hallway cell. SAFE is a safe-room floor:
## walkable for movement, but the spawn ecology's hard rule —
## safe rooms are always enemy-free — is enforced against it at
## every spawn door.

enum Kind { WALL, VOID, FLOOR, HALL, SAFE }

const CELL_SIZE := 32.0

var width: int = 0
var height: int = 0
var _kinds: Dictionary = {}  # Vector2i -> Kind


## Builds a grid from text rows (fixtures, tests, and any
## text-shaped bake): '#' wall, '.' room floor, 'H' hallway,
## 'S' safe-room floor, anything else void.
static func from_rows(rows: Array) -> FloorGrid:
	var grid := FloorGrid.new()
	grid.height = rows.size()
	for y in rows.size():
		var row := str(rows[y])
		grid.width = maxi(grid.width, row.length())
		for x in row.length():
			var kind := Kind.VOID
			match row[x]:
				"#":
					kind = Kind.WALL
				".":
					kind = Kind.FLOOR
				"H":
					kind = Kind.HALL
				"S":
					kind = Kind.SAFE
			grid._kinds[Vector2i(x, y)] = kind
	return grid


func kind_at(cell: Vector2i) -> int:
	return int(_kinds.get(cell, Kind.VOID))


func is_walkable(cell: Vector2i) -> bool:
	return kind_at(cell) in [Kind.FLOOR, Kind.HALL, Kind.SAFE]


func is_safe(cell: Vector2i) -> bool:
	return kind_at(cell) == Kind.SAFE


func is_hallway(cell: Vector2i) -> bool:
	return kind_at(cell) == Kind.HALL


func cell_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * CELL_SIZE, (float(cell.y) + 0.5) * CELL_SIZE)


func cell_at(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x / CELL_SIZE), floori(position.y / CELL_SIZE))


## Line-of-sight between two world positions: the straight line
## must stay over walkable cells. (The opaque-texel hit model is
## combat's, Queue D; this is the grid LOS the aggro contract
## gates on.)
func has_los(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, int(ceil(a.distance_to(b) / (CELL_SIZE * 0.25))))
	for i in range(steps + 1):
		var point := a.lerp(b, float(i) / float(steps))
		if not is_walkable(cell_at(point)):
			return false
	return true


## BFS distances over walkable cells from a start cell. Cells
## absent from the result are unreachable — a different
## connected component, cut off by walls.
func bfs_distances(from_cell: Vector2i) -> Dictionary:
	var distances: Dictionary = {}
	if not is_walkable(from_cell):
		return distances
	distances[from_cell] = 0
	var frontier: Array[Vector2i] = [from_cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for cell in frontier:
			for neighbour in _neighbours(cell):
				if not distances.has(neighbour):
					distances[neighbour] = int(distances[cell]) + 1
					next.append(neighbour)
		frontier = next
	return distances


## A shortest walkable path from one cell to another, start and
## goal included; empty when no path exists.
func bfs_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_walkable(from_cell) or not is_walkable(to_cell):
		return path
	if from_cell == to_cell:
		return [from_cell]
	var came_from: Dictionary = {from_cell: from_cell}
	var frontier: Array[Vector2i] = [from_cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for cell in frontier:
			for neighbour in _neighbours(cell):
				if not came_from.has(neighbour):
					came_from[neighbour] = cell
					if neighbour == to_cell:
						var cursor := to_cell
						while cursor != from_cell:
							path.push_front(cursor)
							cursor = came_from[cursor]
						path.push_front(from_cell)
						return path
					next.append(neighbour)
		frontier = next
	return path


## The spawn placement law (enemy-ai.md, the flee event):
## reinforcement, ambush, and pressure spawns appear in the
## connected hallway the player is standing in — never in an
## adjacent hall cut off by a wall, never in closed void, never
## in a safe room. Answers a hallway cell in the player's own
## BFS component within the distance band, or (-1, -1) when the
## law has no cell to give. Choice among candidates is the
## caller's injected RNG, so placement stays deterministic
## under test.
func find_spawn_cell(player_cell: Vector2i, min_distance: int, max_distance: int,
		rng: RandomNumberGenerator) -> Vector2i:
	var distances := bfs_distances(player_cell)
	var candidates: Array[Vector2i] = []
	for cell in distances.keys():
		var typed: Vector2i = cell
		if not is_hallway(typed) or is_safe(typed):
			continue
		var distance := int(distances[cell])
		if distance >= min_distance and distance <= max_distance:
			candidates.append(typed)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x or (a.x == b.x and a.y < b.y))
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## The walkable cells immediately around a cell (spawn anchors
## spread a pack over these), nearest first by BFS distance.
func walkable_near(cell: Vector2i, count: int) -> Array[Vector2i]:
	var distances := bfs_distances(cell)
	var cells: Array[Vector2i] = []
	for candidate in distances.keys():
		cells.append(candidate)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if int(distances[a]) != int(distances[b]):
			return int(distances[a]) < int(distances[b])
		return a.x < b.x or (a.x == b.x and a.y < b.y))
	return cells.slice(0, mini(count, cells.size()))


## The hallway cells around a cell, nearest first: loose spawns
## (reinforcements, pressure) spread along the hallway the
## placement law chose, not into the rooms beside it.
func hallway_near(cell: Vector2i, count: int) -> Array[Vector2i]:
	var distances := bfs_distances(cell)
	var cells: Array[Vector2i] = []
	for candidate in distances.keys():
		if is_hallway(candidate):
			cells.append(candidate)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if int(distances[a]) != int(distances[b]):
			return int(distances[a]) < int(distances[b])
		return a.x < b.x or (a.x == b.x and a.y < b.y))
	return cells.slice(0, mini(count, cells.size()))


func _neighbours(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var neighbour: Vector2i = cell + offset
		if is_walkable(neighbour):
			result.append(neighbour)
	return result

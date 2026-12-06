# Pathfinding utilities for PlaytestPath

const Floor := preload("res://scripts/debug/playtest_path/path_util_floor.gd")
const Seek := preload("res://scripts/debug/playtest_path/path_util_seek.gd")
const Astar := preload("res://scripts/debug/playtest_path/path_util_astar.gd")
static func _manh(a: Vector2i, b: Vector2i) -> int:
	return Floor._manh(a, b)

static func seek_unreached(pt: PlayHost, p: Node, dest: Node) -> bool:
	return Astar.seek_unreached(pt, p, dest)

static func _toward(pt: PlayHost, start: Vector2i, goal: Vector2i) -> Vector2i:
	return Astar._toward(pt, start, goal)

static func revealed(pt: PlayHost, cell: Vector2i) -> bool:
	return Floor.revealed(pt, cell)

static func frontier_goal(pt: PlayHost, start: Vector2i) -> Vector2i:
	return Seek.frontier_goal(pt, start)

static func opens_toward(pt: PlayHost, start: Vector2i, goal: Vector2i) -> bool:
	return Astar.opens_toward(pt, start, goal)

static func astar(pt: PlayHost, p: Node, dest: Node, known_only: bool = false) -> Array[Vector2i]:
	return Astar.astar(pt, p, dest, known_only)

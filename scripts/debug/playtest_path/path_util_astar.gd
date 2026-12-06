extends Object

## Split from path_util.gd: _toward, _toward_better, opens_toward....

const Floor := preload("res://scripts/debug/playtest_path/path_util_floor.gd")

static func _toward(pt: PlayHost, start: Vector2i, goal: Vector2i) -> Vector2i:
	# Reachable floor cell inside the window that is closest to the goal. A straight
	# line into a wall is not a step.
	var best: Vector2i = start
	var best_d: int = Floor._manh(start, goal)
	var q: Array[Vector2i] = [start]
	var seen: Dictionary = {start: true}
	var head: int = 0
	var guard: int = 0
	while head < q.size() and guard < Floor.ASTAR_GUARD:
		guard += 1
		var cur: Vector2i = q[head]
		head += 1
		if cur == goal and Floor._floor_step(pt, cur):
			return goal
		if _toward_better(pt, cur, goal, start, best):
			best = cur
			best_d = Floor._manh(cur, goal)
		if Floor._manh(cur, start) >= Floor.REACH:
			continue
		for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + n
			if seen.has(nxt) or not Floor._floor_step(pt, nxt):
				continue
			seen[nxt] = true
			q.append(nxt)
	return best

static func _toward_better(pt: PlayHost, cur: Vector2i, goal: Vector2i, start: Vector2i, best: Vector2i) -> bool:
	# best_d is always _manh(best, goal): best starts as start and the two update together.
	var md: int = Floor._manh(cur, goal)
	return Floor._floor_step(pt, cur) and (md < Floor._manh(best, goal) or (md == Floor._manh(best, goal) and Floor._manh(cur, start) < Floor._manh(best, start)))

static func opens_toward(pt: PlayHost, start: Vector2i, goal: Vector2i) -> bool:
	var step: Vector2i = _toward(pt, start, goal)
	if step == goal and Floor._floor_step(pt, step):
		return true
	return Floor._manh(step, goal) < Floor._manh(start, goal)

static func seek_unreached(pt: PlayHost, p: Node, dest: Node) -> bool:
	if dest == null or str(dest.name) != "CampaignSeekMark":
		return false
	var here: Vector2i = pt._cell_of_pos((p as Node3D).global_position)
	return here != pt._cell_of_node(dest)

static func astar(pt: PlayHost, p: Node, dest: Node, known_only: bool = false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dim: Dictionary = pt._grid_dims()
	if dim.is_empty() or dest == null:
		return out
	var grid: PackedByteArray = dim.grid
	var w: int = dim.w
	var h: int = dim.h
	var ends: Array[Vector2i] = _astar_endpoints(pt, p, dest)
	var start: Vector2i = ends[0]
	var goal: Vector2i = ends[1]
	if not pt._steer_floor(goal) or pt._prop_cell(goal):
		return out
	if start == goal:
		out.append(goal)
		return out
	return _astar_search(pt, start, goal, grid, w, h, known_only)

static func _astar_endpoints(pt: PlayHost, p: Node, dest: Node) -> Array[Vector2i]:
	var start: Vector2i = pt._cell_of_pos((p as Node3D).global_position)
	var raw_goal: Vector2i = pt._stand_cell(p, dest)
	if not pt._steer_floor(start) or pt._prop_cell(start):
		for n: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if pt._steer_floor(start + n) and not pt._prop_cell(start + n):
				start += n
				break
	var goal: Vector2i = _toward(pt, start, raw_goal)
	return [start, goal]

static func _astar_best(open: Array[Vector2i], fscore: Dictionary) -> int:
	var best_i: int = 0
	var best_f: float = float(fscore.get(open[0], 1e9))
	for i: int in open.size():
		var f: float = float(fscore.get(open[i], 1e9))
		if f < best_f:
			best_f = f
			best_i = i
	return best_i

static func _astar_search(pt: PlayHost, start: Vector2i, goal: Vector2i, grid: PackedByteArray, w: int, h: int, known_only: bool) -> Array[Vector2i]:
	var open: Array[Vector2i] = [start]
	var came: Dictionary = {}
	var gscore: Dictionary = {}
	var fscore: Dictionary = {}
	gscore[start] = 0
	fscore[start] = start.distance_to(goal)
	var closed: Dictionary = {}
	var guard: int = 0
	var min_x: int = start.x - Floor.REACH - 1
	var max_x: int = start.x + Floor.REACH + 1
	var min_y: int = start.y - Floor.REACH - 1
	var max_y: int = start.y + Floor.REACH + 1
	while not open.is_empty() and guard < Floor.ASTAR_GUARD:
		guard += 1
		var best_i: int = _astar_best(open, fscore)
		var cur: Vector2i = open[best_i]
		open.remove_at(best_i)
		if cur == goal:
			return _astar_reconstruct(came, start, cur)
		closed[cur] = true
		_astar_expand(pt, open, came, gscore, fscore, closed, cur, goal, grid, w, h, min_x, max_x, min_y, max_y, known_only)
	return []

static func _astar_expand(pt: PlayHost, open: Array[Vector2i], came: Dictionary, gscore: Dictionary, fscore: Dictionary, closed: Dictionary, cur: Vector2i, goal: Vector2i, grid: PackedByteArray, w: int, h: int, min_x: int, max_x: int, min_y: int, max_y: int, known_only: bool) -> void:
	for n2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nxt: Vector2i = cur + n2
		if nxt.x < min_x or nxt.x > max_x or nxt.y < min_y or nxt.y > max_y:
			continue
		if closed.has(nxt) or not pt._floor_cell(grid, w, h, nxt):
			continue
		if known_only and nxt != goal and not Floor.revealed(pt, nxt):
			continue
		var tg: int = int(gscore.get(cur, 0)) + 1
		if tg < int(gscore.get(nxt, 1 << 30)):
			came[nxt] = cur
			gscore[nxt] = tg
			fscore[nxt] = float(tg) + nxt.distance_to(goal)
			if open.find(nxt) < 0:
				open.append(nxt)

static func _astar_reconstruct(came: Dictionary, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var step: Vector2i = goal
	var rev: Array[Vector2i] = []
	while step != start:
		rev.append(step)
		if not came.has(step):
			break
		step = came[step]
	rev.reverse()
	return rev

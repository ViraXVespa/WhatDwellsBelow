extends Object

const WALL := 0
const FLOOR := 1
const Carve := preload("res://scripts/dungeon/gen/carve.gd")
const Place := preload("res://scripts/dungeon/gen/rooms_place.gd")
const GateSlot := preload("res://scripts/dungeon/gen/gate_slot.gd")

static func idx(x: int, y: int, w: int) -> int:
	return y * w + x

static func min_boss_sep(w: int, h: int) -> int:
	return maxi(16, int(maxf(w, h) * 0.5))

static func find_kind(rooms: Array, kind: String) -> Dictionary:
	for r in rooms:
		if r.kind == kind:
			return r
	return {}

static func kind_centers(rooms: Array, kind: String) -> Array:
	var out: Array = []
	for r in rooms:
		if r.kind == kind:
			out.append(Carve.center(r))
	return out

static func mark_ambushes(grid: PackedByteArray, w: int, h: int, rooms: Array, bal: Object = null) -> Array:
	return Place.mark_ambushes(grid, w, h, rooms, bal)

static func mark_deadends(grid: PackedByteArray, w: int, h: int, rooms: Array) -> Array:
	return Place.mark_deadends(grid, w, h, rooms)

static func _bfs_push(dist: PackedInt32Array, grid: PackedByteArray, q: PackedInt32Array, n: int, nd: int) -> void:
	if grid[n] == FLOOR and dist[n] < 0:
		dist[n] = nd
		q.append(n)

static func _bfs_in_bounds(x: int, y: int, w: int, h: int) -> bool:
	return x >= 1 and x < w - 1 and y >= 1 and y < h - 1

static func bfs(grid: PackedByteArray, w: int, h: int, start: Vector2i) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(w * h)
	dist.fill(-1)
	if start.x < 1 or start.y < 1 or start.x >= w - 1 or start.y >= h - 1:
		return dist
	var s: int = start.y * w + start.x
	if grid[s] != FLOOR:
		return dist
	var q: PackedInt32Array = PackedInt32Array()
	q.append(s)
	dist[s] = 0
	var qi: int = 0
	while qi < q.size():
		var i: int = q[qi]
		qi += 1
		var d: int = dist[i]
		var nd: int = d + 1
		var y: int = int(float(i) / float(w))
		var x: int = i - y * w
		for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + n.x
			var ny: int = y + n.y
			if _bfs_in_bounds(nx, ny, w, h):
				_bfs_push(dist, grid, q, ny * w + nx, nd)
	return dist

static func cell_dist(dist: PackedInt32Array, w: int, c: Vector2i) -> int:
	if c.x < 0 or c.y < 0:
		return -1
	var i := idx(c.x, c.y, w)
	if i < 0 or i >= dist.size():
		return -1
	return dist[i]

static func shuffle_i(rng: RandomNumberGenerator, arr: Array) -> void:
	Place.shuffle_i(rng, arr)

static func _gate_candidates(rooms: Array, grid: PackedByteArray, w: int, h: int) -> Array:
	var cands: Array = []
	for i in rooms.size():
		if str(rooms[i].kind) != "normal":
			continue
		if int(rooms[i].w) < 5 or int(rooms[i].h) < 4 or int(rooms[i].y) < 1:
			continue
		if GateSlot.room_slot(grid, w, h, rooms[i]).x < 0:
			continue
		cands.append(i)
	return cands

## Best unpicked candidate: farthest from spawn (ties broken by separation from picked rooms).
static func _gate_best(cands: Array, picked: Array, rooms: Array, spawn: Vector2i, min_sep: int) -> int:
	var best: int = -1
	var best_s: float = -1.0
	for i in cands:
		if picked.has(i):
			continue
		var c: Vector2i = Carve.center(rooms[i])
		var s: float = float(absi(c.x - spawn.x) + absi(c.y - spawn.y))
		var ok := true
		for j in picked:
			var d: Vector2i = Carve.center(rooms[j])
			var sep: int = absi(c.x - d.x) + absi(c.y - d.y)
			if sep < min_sep:
				ok = false
				break
			s = minf(s, float(sep))
		if ok and s > best_s:
			best_s = s
			best = i
	return best

static func _gate_fallback(rooms: Array, grid: PackedByteArray, w: int, h: int) -> void:
	for r in rooms:
		if str(r.kind) == "normal" and GateSlot.room_slot(grid, w, h, r).x >= 0:
			r.kind = "extract_gate"
			break

## Gate rooms need a top-wall slot (GateSlot): gates never hang on side walls.
static func assign_extract_gates(rooms: Array, rng: RandomNumberGenerator, bal: Object, grid: PackedByteArray, w: int, h: int) -> void:
	var want := maxi(1, int(bal.get("max_clerks")))
	var spawn: Vector2i = Vector2i.ZERO
	var sr: Dictionary = find_kind(rooms, "spawn")
	if not sr.is_empty():
		spawn = Carve.center(sr)
	var cands: Array = _gate_candidates(rooms, grid, w, h)
	shuffle_i(rng, cands)
	var picked: Array = _gate_pick(cands, rooms, spawn, want)
	for i in picked:
		rooms[i].kind = "extract_gate"
	if picked.is_empty():
		_gate_fallback(rooms, grid, w, h)

## Greedy picks, farthest from spawn first, relaxing the separation until `want` are picked or the list runs out.
static func _gate_pick(cands: Array, rooms: Array, spawn: Vector2i, want: int) -> Array:
	var picked: Array = []
	var min_sep := 28
	while min_sep >= 8:
		picked = []
		for _n in want:
			var best: int = _gate_best(cands, picked, rooms, spawn, min_sep)
			if best < 0:
				break
			picked.append(best)
		if picked.size() >= want or picked.size() >= cands.size():
			break
		min_sep -= 4
	if picked.size() < want:
		for i in cands:
			if picked.size() >= want:
				break
			if picked.has(i):
				continue
			picked.append(i)
	return picked
static func _kinds_spawn(rooms: Array) -> int:
	var spawn_i: int = 0
	var best_s: int = 1 << 30
	for i in rooms.size():
		var c: Vector2i = Carve.center(rooms[i])
		var s: int = c.x + c.y
		if s < best_s:
			best_s = s
			spawn_i = i
	return spawn_i

static func _kinds_boss(rng: RandomNumberGenerator, rooms: Array, spawn_i: int, dist: PackedInt32Array, w: int, h: int) -> int:
	var max_d: int = 0
	for i in rooms.size():
		if i == spawn_i:
			continue
		max_d = maxi(max_d, cell_dist(dist, w, Carve.center(rooms[i])))
	var need: int = maxi(min_boss_sep(w, h), int(float(maxi(1, max_d)) * 0.55))
	var candidates: Array[int] = []
	var far_i: int = spawn_i
	var far_d: int = -1
	for i in rooms.size():
		if i == spawn_i:
			continue
		var d: int = cell_dist(dist, w, Carve.center(rooms[i]))
		var md: int = Carve.dist(rooms[i], rooms[spawn_i])
		if d > far_d:
			far_d = d
			far_i = i
		if d >= need and md >= min_boss_sep(w, h):
			candidates.append(i)
	if not candidates.is_empty():
		return candidates[rng.randi() % candidates.size()]
	return far_i

static func _kinds_veins(rng: RandomNumberGenerator, rooms: Array) -> void:
	var vein_n: int = mini(3, maxi(2, int(rooms.size() / 16.0)))
	var vein_types: Array = ["mine", "wood", "break"]
	shuffle_i(rng, vein_types)
	var vein_idxs: Array = []
	for i in rooms.size():
		if str(rooms[i].kind) != "normal":
			continue
		if int(rooms[i].w) * int(rooms[i].h) < 16:
			continue
		vein_idxs.append(i)
	shuffle_i(rng, vein_idxs)
	var veins: int = 0
	for i in vein_idxs:
		if veins >= vein_n:
			break
		rooms[i].kind = "vein"
		rooms[i].vein = str(vein_types[veins % vein_types.size()])
		veins += 1

static func _kinds_shop_puzzle(rng: RandomNumberGenerator, rooms: Array, bal: Object) -> void:
	if find_kind(rooms, "shop").is_empty() and rng.randf() < float(bal.get("ghost_shop_chance")):
		for r in rooms:
			if str(r.kind) == "normal":
				r.kind = "shop"
				break
	if find_kind(rooms, "puzzle").is_empty():
		for r in rooms:
			if str(r.kind) == "normal":
				r.kind = "puzzle"
				break

static func assign_kinds(rng: RandomNumberGenerator, grid: PackedByteArray, w: int, h: int, rooms: Array, bal: Object) -> void:
	var spawn_i: int = _kinds_spawn(rooms)
	rooms[spawn_i].kind = "spawn"
	var dist: PackedInt32Array = bfs(grid, w, h, Carve.center(rooms[spawn_i]))
	var boss_i: int = _kinds_boss(rng, rooms, spawn_i, dist, w, h)
	rooms[boss_i].kind = "boss"
	var base_set := false
	for r in rooms:
		if str(r.kind) != "normal":
			continue
		if not base_set:
			r.kind = "base"
			base_set = true
	_kinds_veins(rng, rooms)
	assign_extract_gates(rooms, rng, bal, grid, w, h)
	_kinds_shop_puzzle(rng, rooms, bal)

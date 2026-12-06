extends Object

const Gen := preload("res://scripts/dungeon/gen.gd")

static func player_cell(host: Node) -> Vector2i:
	if host.player == null:
		return Vector2i(int(host.data.spawn.x), int(host.data.spawn.y))
	return Vector2i(int(host.player.global_position.x), int(host.player.global_position.z))

static func cell_manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func near_spawn(host: Node, c: Vector2i, rad: int = -1) -> bool:
	if rad < 0:
		rad = host.SPAWN_CLEAR
	return cell_manhattan(c, host.data.spawn) < rad

static func center_room(r: Dictionary) -> Vector2i:
	return Vector2i(int(r.x) + int(int(r.w) / 2.0), int(r.y) + int(int(r.h) / 2.0))

static func find_kind_room(host: Node, kind: String) -> Dictionary:
	for r in host.data.get("rooms", []):
		if str(r.get("kind", "")) == kind:
			return r
	return {}

static func away_room(host: Node) -> Dictionary:
	var best := {}
	var best_d := -1
	for r in host.data.get("rooms", []):
		var k := str(r.get("kind", "normal"))
		if k == "spawn" or k == "boss":
			continue
		var d := cell_manhattan(center_room(r), host.data.spawn)
		if d < host.SPAWN_CLEAR:
			continue
		if d > best_d:
			best_d = d
			best = r
	if not best.is_empty():
		return best
	for r in host.data.get("rooms", []):
		if str(r.get("kind", "")) != "spawn":
			return r
	return {}

static func combat_room(host: Node) -> Dictionary:
	for r in host.data.get("rooms", []):
		var kind := str(r.get("kind", "normal"))
		if kind != "normal" and kind != "base":
			continue
		if near_spawn(host, center_room(r)):
			continue
		return r
	return away_room(host)

static func rand_cell(host: Node, r: Dictionary) -> Vector2i:
	var rx := int(r.x)
	var ry := int(r.y)
	var rw := int(r.w)
	var rh := int(r.h)
	for _i in 16:
		var x: int = host.floor_rng.randi_range(rx + 1, rx + maxi(2, rw) - 2)
		var y: int = host.floor_rng.randi_range(ry + 1, ry + maxi(2, rh) - 2)
		var c := Vector2i(x, y)
		if is_floor_cell(host, c):
			return c
	return Vector2i(rx + int(rw / 2.0), ry + int(rh / 2.0))

static func cell_pos(c: Vector2i) -> Vector3:
	return Vector3(float(c.x) + 0.5, 0.0, float(c.y) + 0.5)

static func world_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(round(p.x - 0.5)), int(round(p.z - 0.5)))

static func mark_cell(host: Node, c: Vector2i) -> void:
	if c.x >= 0 and c.y >= 0:
		host.occupied[c] = true

## One fine cell of the solid bake, if the bake exists at all.
static func _solid_cell(bake: PackedByteArray, sw: int, sh: int, fx: int, fy: int) -> bool:
	if fx < 0 or fy < 0 or fx >= sw or fy >= sh:
		return false
	return bake[fy * sw + fx] != 0

## The solid bake (if any) does not block the cell.
static func _solid_clear(host: Node, c: Vector2i) -> bool:
	var raw: Variant = host.data.get("solid", PackedByteArray())
	if not (raw is PackedByteArray):
		return true
	var bake: PackedByteArray = raw
	if bake.is_empty():
		return true
	var n: int = maxi(1, int(host.data.get("solid_n", 1)))
	var sw: int = int(host.data.get("solid_w", 0))
	var sh: int = int(host.data.get("solid_h", 0))
	if sw < 1 or sh < 1:
		return true
	var fx: int = c.x * n + int(n / 2.0)
	var fy: int = c.y * n + int(n / 2.0)
	return _solid_cell(bake, sw, sh, fx, fy)

static func is_floor_cell(host: Node, c: Vector2i) -> bool:
	var w: int = host.data.w
	var h: int = host.data.h
	if c.x < 1 or c.y < 1 or c.x >= w - 1 or c.y >= h - 1:
		return false
	var grid: PackedByteArray = host.data.grid
	if grid[Gen.idx(c.x, c.y, w)] != Gen.FLOOR:
		return false
	return _solid_clear(host, c)

static func is_safe_cell(host: Node, c: Vector2i) -> bool:
	if near_spawn(host, c, 8):
		return true
	for r in host.data.get("rooms", []):
		if not Gen.is_safe_kind(str(r.get("kind", ""))):
			continue
		if c.x >= int(r.x) and c.y >= int(r.y) and c.x < int(r.x) + int(r.w) and c.y < int(r.y) + int(r.h):
			return true
	return false

static func is_safe_world(host: Node, p: Vector3) -> bool:
	return is_safe_cell(host, Vector2i(int(p.x), int(p.z)))

static func cell_clear(host: Node, c: Vector2i, gap: int = -1) -> bool:
	if gap < 0:
		gap = host.PROP_GAP
	if not is_floor_cell(host, c):
		return false
	for p in host.occupied.keys():
		var o: Vector2i = p
		if maxi(absi(o.x - c.x), absi(o.y - c.y)) < gap:
			return false
	return true

## All clear cells inside a room at the given gap.
static func _clear_cells_in(host: Node, r: Dictionary, gap: int) -> Array[Vector2i]:
	var rx := int(r.x)
	var ry := int(r.y)
	var rw := int(r.w)
	var rh := int(r.h)
	var opts: Array[Vector2i] = []
	for y in range(ry + 1, ry + maxi(2, rh) - 1):
		for x in range(rx + 1, rx + maxi(2, rw) - 1):
			var c := Vector2i(x, y)
			if cell_clear(host, c, gap):
				opts.append(c)
	return opts

static func free_cell(host: Node, r: Dictionary, gap: int = -1) -> Vector2i:
	if gap < 0:
		gap = host.PROP_GAP
	if r.is_empty():
		return Vector2i(-1, -1)
	var opts: Array[Vector2i] = _clear_cells_in(host, r, gap)
	if not opts.is_empty():
		return opts[host.floor_rng.randi() % opts.size()]
	opts = _clear_cells_in(host, r, 1)
	if not opts.is_empty():
		return opts[host.floor_rng.randi() % opts.size()]
	return rand_cell(host, r)

## Rooms a prop may spawn in: the preferred room first, then every non-spawn room away from spawn.
static func _spawn_rooms(host: Node, prefer: Dictionary) -> Array:
	var rooms: Array = []
	if not prefer.is_empty() and str(prefer.get("kind", "")) != "spawn" and not near_spawn(host, center_room(prefer)):
		rooms.append(prefer)
	for r in host.data.get("rooms", []):
		if r in rooms:
			continue
		if str(r.get("kind", "")) == "spawn" or near_spawn(host, center_room(r)):
			continue
		rooms.append(r)
	return rooms

static func free_cell_world(host: Node, prefer: Dictionary, gap: int = -1) -> Vector2i:
	if gap < 0:
		gap = host.PROP_GAP
	var rooms: Array = _spawn_rooms(host, prefer)
	for g in [gap, 1]:
		for r in rooms:
			var c := free_cell(host, r, g)
			if c.x >= 0 and cell_clear(host, c, g) and not near_spawn(host, c):
				return c
	var away := away_room(host)
	if not away.is_empty():
		return rand_cell(host, away)
	return Vector2i(int(host.data.spawn.x) + 8, int(host.data.spawn.y) + 8)

## The nearest clear cell in rings around the centre, or the centre itself when none is clear.
static func _clear_ring(host: Node, center: Vector2i, gap: int) -> Vector2i:
	for rad in range(1, 7):
		var opts: Array[Vector2i] = []
		for y in range(center.y - rad, center.y + rad + 1):
			for x in range(center.x - rad, center.x + rad + 1):
				var c := Vector2i(x, y)
				if cell_clear(host, c, gap):
					opts.append(c)
		if not opts.is_empty():
			return opts[host.floor_rng.randi() % opts.size()]
	return center

static func free_near(host: Node, center: Vector2i, gap: int = -1) -> Vector2i:
	if gap < 0:
		gap = host.PROP_GAP
	if cell_clear(host, center, gap):
		return center
	var c := _clear_ring(host, center, gap)
	if c != center:
		return c
	return _clear_ring(host, center, 1)

static func seed_occupied(host: Node) -> void:
	host.occupied.clear()
	mark_cell(host, host.data.spawn)
	mark_cell(host, host.data.crystal)
	mark_cell(host, host.data.stairs)
	mark_cell(host, host.data.boss)
	mark_cell(host, host.data.door)
	for o in host.data.get("openings", []):
		for raw in o.get("cells", []):
			mark_cell(host, Vector2i(raw))
	if host.player:
		mark_cell(host, world_cell(host.player.global_position))
	for n in host.get_tree().get_nodes_in_group("interact"):
		if n is Node3D:
			mark_cell(host, world_cell((n as Node3D).global_position))

## A BFS neighbour is worth collecting: far enough out, and not a safe cell when safe cells are banned.
static func _walkable_collect(host: Node, n: Vector2i, dist: int, allow_safe: bool) -> bool:
	if dist + 1 < 2:
		return false
	if not allow_safe and is_safe_cell(host, n):
		return false
	return true

static func walkable_near(host: Node, center: Vector2i, radius: int, allow_safe: bool) -> Vector2i:
	var rad := maxi(1, radius)
	if not is_floor_cell(host, center):
		return Vector2i(-1, -1)
	var nbs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var seen := {}
	var q: Array[Vector2i] = [center]
	seen[center] = 0
	var qi := 0
	var opts: Array[Vector2i] = []
	while qi < q.size():
		var c: Vector2i = q[qi]
		qi += 1
		var dist: int = int(seen[c])
		if dist >= rad:
			continue
		for d in nbs:
			var n := Vector2i(c.x + d.x, c.y + d.y)
			if seen.has(n):
				continue
			if not is_floor_cell(host, n):
				continue
			seen[n] = dist + 1
			q.append(n)
			if _walkable_collect(host, n, dist, allow_safe):
				opts.append(n)
	if opts.is_empty():
		return Vector2i(-1, -1)
	return opts[host.floor_rng.randi() % opts.size()]

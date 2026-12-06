extends Object

const Dbg := preload("res://scripts/app/dbg.gd")
const WALL := 0
const FLOOR := 1
const Carve := preload("res://scripts/dungeon/gen/carve.gd")
const Rooms := preload("res://scripts/dungeon/gen/rooms.gd")
const Doors := preload("res://scripts/dungeon/gen/doors.gd")
const Outline := preload("res://scripts/dungeon/gen/outline.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func cycle_of(floor_n: int) -> int:
	return int((maxi(1, floor_n) - 1) / 5.0)

static func loop_index(floor_n: int) -> int:
	return ((maxi(1, floor_n) - 1) % 5) + 1

static func is_gate_master(floor_n: int) -> bool:
	return loop_index(floor_n) == 5

static func boss_role(floor_n: int) -> String:
	return "gate_master" if is_gate_master(floor_n) else "guardian"

static func boss_title(floor_n: int) -> String:
	return LocS.translate("boss." + boss_role(floor_n))

static func idx(x: int, y: int, w: int) -> int:
	return Doors.idx(x, y, w)

static func generate(floor_n: int, run_seed: int, bal: Object) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(run_seed) * 10007 + floor_n * 9176
	var w: int = maxi(24, int(bal.get("gen_w")))
	var h: int = maxi(24, int(bal.get("gen_h")))
	for _try: int in 24:
		var data: Dictionary = _try_gen(rng, w, h, bal)
		if data.get("ok", false):
			data["floor"] = floor_n
			data["cycle"] = cycle_of(floor_n)
			data["boss_title"] = boss_title(floor_n)
			data["boss_role"] = boss_role(floor_n)
			data["gate_master"] = is_gate_master(floor_n)
			Dbg.lt_dmark("gen_carve")
			Outline.stamp(data, rng, bal)
			Dbg.lt_dmark("gen_outline")
			return data
	return _fallback(floor_n, w, h, bal)

static func _try_gen(rng: RandomNumberGenerator, w: int, h: int, bal: Object) -> Dictionary:
	var want: int = maxi(6, int(bal.get("gen_rooms")))
	var rmin: int = maxi(4, int(bal.get("gen_room_min")))
	var rmax: int = maxi(rmin + 1, int(bal.get("gen_room_max")))
	var loops: int = maxi(0, int(bal.get("gen_extra_loops")))
	Carve.begin_halls()
	Dbg.lt_dmark("gen_place")
	var grid: PackedByteArray = PackedByteArray()
	grid.resize(w * h)
	grid.fill(WALL)
	var rooms: Array = []
	Carve.place_spread_rooms(rng, grid, w, h, rooms, want, rmin, rmax)
	if rooms.size() < 6:
		return {"ok": false, "rooms": rooms}
	Dbg.lt_dmark("gen_tree")
	Carve.connect_winding_tree(rng, grid, w, h, rooms)
	Dbg.lt_dmark("gen_loops")
	Carve.extra_winding_loops(rng, grid, Vector2i(w, h), rooms, loops)
	var stubs: int = mini(12, maxi(4, int(want / 8.0)))
	if bal:
		stubs = maxi(0, int(bal.get("hall_stub_count")))
	Dbg.lt_dmark("gen_spurs")
	Carve.carve_deadend_spurs(rng, grid, w, h, rooms, stubs)
	Dbg.lt_dmark("gen_kinds")
	Rooms.assign_kinds(rng, grid, w, h, rooms, bal)
	var spawn_r: Dictionary = Rooms.find_kind(rooms, "spawn")
	var boss_r: Dictionary = Rooms.find_kind(rooms, "boss")
	if spawn_r.is_empty() or boss_r.is_empty():
		return {"ok": false, "rooms": rooms}
	if Carve.dist(spawn_r, boss_r) < Rooms.min_boss_sep(w, h):
		return {"ok": false, "rooms": rooms}
	var ambushes: Array = Rooms.mark_ambushes(grid, w, h, rooms, bal)
	var deadends: Array = Rooms.mark_deadends(grid, w, h, rooms)
	var spawn: Vector2i = Carve.center(spawn_r)
	var boss: Dictionary = _boss_door(grid, w, h, boss_r, spawn)
	if boss.is_empty():
		return {"ok": false, "rooms": rooms}
	var data: Dictionary = _result(grid, w, h, rooms, boss)
	data["ambushes"] = ambushes
	data["deadends"] = deadends
	data["bases"] = Rooms.kind_centers(rooms, "base")
	data["safe"] = Rooms.kind_centers(rooms, "extract_gate") + Rooms.kind_centers(rooms, "shop") + Rooms.kind_centers(rooms, "puzzle") + Rooms.kind_centers(rooms, "stash") + Rooms.kind_centers(rooms, "vein")
	data["halls"] = Carve.take_halls()
	return data

## The boss door cell and its openings, with the spawn and boss room for _result; {} when the boss has no usable door.
static func _boss_door(grid: PackedByteArray, w: int, h: int, boss_r: Dictionary, spawn: Vector2i) -> Dictionary:
	var openings: Array = Doors.boss_openings(grid, w, h, boss_r)
	var door: Vector2i = Doors.boss_door_cell(grid, w, h, boss_r, spawn)
	if openings.is_empty() and door != Vector2i(-1, -1):
		openings = [Doors.make_opening(Doors.guess_side(boss_r, door), [door])]
	if openings.is_empty():
		return {}
	if door == Vector2i(-1, -1):
		door = openings[0]["cells"][0]
	return {"spawn": spawn, "door": door, "openings": openings, "boss": boss_r}

## Shared head of a generated floor (ok, grid, size, rooms, spawn, crystal, stairs, door, openings, boss).
## `boss` is the _boss_door result: spawn, door, openings and the boss room.
static func _result(grid: PackedByteArray, w: int, h: int, rooms: Array, boss: Dictionary) -> Dictionary:
	return {
		"ok": true,
		"grid": grid,
		"w": w,
		"h": h,
		"rooms": rooms,
		"spawn": boss["spawn"],
		"crystal": boss["spawn"],
		"stairs": Doors.far_cell(boss["boss"], boss["door"]),
		"door": boss["door"],
		"openings": boss["openings"],
		"boss": Carve.center(boss["boss"]),
	}

static func make_opening(side: String, cells: Array) -> Dictionary:
	return Doors.make_opening(side, cells)

static func boss_openings(grid: PackedByteArray, w: int, h: int, boss: Dictionary) -> Array:
	return Doors.boss_openings(grid, w, h, boss)

static func is_safe_kind(kind: String) -> bool:
	return kind == "extract_gate" or kind == "shop" or kind == "puzzle" or kind == "spawn" or kind == "stash" or kind == "vein"

static func _fallback(floor_n: int, w: int, h: int, bal: Object) -> Dictionary:
	w = maxi(28, w)
	h = maxi(28, h)
	var grid: PackedByteArray = PackedByteArray()
	grid.resize(w * h)
	grid.fill(WALL)
	var rooms: Array = [
		{"x": 3, "y": 3, "w": 8, "h": 8, "kind": "spawn"},
		{"x": mini(w - 12, maxi(12, int(w * 0.35))), "y": 4, "w": 7, "h": 7, "kind": "base"},
		{"x": 4, "y": mini(h - 12, maxi(12, int(h * 0.35))), "w": 7, "h": 7, "kind": "extract_gate"},
		{"x": maxi(12, w - 11), "y": maxi(12, h - 11), "w": 8, "h": 8, "kind": "boss"},
	]
	for r: Variant in rooms:
		Carve.carve_room(grid, w, h, r)
	Carve.begin_halls()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	Carve.carve_winding(rng, grid, Vector2i(w, h), Carve.center(rooms[0]), Carve.center(rooms[1]))
	Carve.carve_winding(rng, grid, Vector2i(w, h), Carve.center(rooms[0]), Carve.center(rooms[2]))
	Carve.carve_winding(rng, grid, Vector2i(w, h), Carve.center(rooms[1]), Carve.center(rooms[3]))
	var boss_r: Dictionary = rooms[3]
	var spawn: Vector2i = Carve.center(rooms[0])
	var door: Vector2i = Doors.boss_door_cell(grid, w, h, boss_r, spawn)
	if door == Vector2i(-1, -1):
		door = Vector2i(boss_r.x, Carve.center(boss_r).y)
		Carve.dig(grid, w, h, door.x - 1, door.y)
	var openings: Array = Doors.boss_openings(grid, w, h, boss_r)
	if openings.is_empty() and door != Vector2i(-1, -1):
		openings = [Doors.make_opening(Doors.guess_side(boss_r, door), [door])]
	var data: Dictionary = _result(grid, w, h, rooms, {"spawn": spawn, "door": door, "openings": openings, "boss": boss_r})
	data["ambushes"] = []
	data["deadends"] = []
	data["bases"] = [Carve.center(rooms[1])]
	data["safe"] = [Carve.center(rooms[2])]
	data["halls"] = Carve.take_halls()
	data["floor"] = floor_n
	data["cycle"] = cycle_of(floor_n)
	data["boss_title"] = boss_title(floor_n)
	data["boss_role"] = boss_role(floor_n)
	data["gate_master"] = is_gate_master(floor_n)
	Outline.stamp(data, rng, bal)
	return data

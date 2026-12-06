extends Object

const Cells := preload("res://scripts/world/dungeon/dungeon_cells.gd")
const Gen := preload("res://scripts/dungeon/gen.gd")
const Util := preload("res://scripts/debug/dungeon_map/map_util.gd")

const DungeonMapRim := preload("res://scripts/debug/dungeon_map/map_rim.gd")
const Edge := preload("res://scripts/dungeon/gen/edge_mark.gd")
const GateWall := preload("res://scripts/debug/dungeon_map/gate_wall.gd")

static func _spec_rooms(lines: Array[String], rooms: Array, want_gates: int) -> Dictionary:
	var spawn_n: int = 0
	var boss_n: int = 0
	var gate_rooms: int = 0
	var shop_rooms: int = 0
	var puzzle_rooms: int = 0
	var boss_r: Dictionary = {}
	var spawn_r: Dictionary = {}
	for r: Variant in rooms:
		var k: String = str(r.get("kind", "normal"))
		if k == "spawn":
			spawn_n += 1
			spawn_r = r
		elif k == "boss":
			boss_n += 1
			boss_r = r
		elif k == "extract_gate":
			gate_rooms += 1
		elif k == "shop":
			shop_rooms += 1
		elif k == "puzzle":
			puzzle_rooms += 1
	var fail: int = 0
	fail += Util._spec(lines, "rooms_min", rooms.size() >= 6, "n=%d want>=6" % rooms.size())
	fail += Util._spec(lines, "spawn_room", spawn_n == 1, "n=%d" % spawn_n)
	fail += Util._spec(lines, "boss_room", boss_n == 1, "n=%d" % boss_n)
	fail += Util._spec(lines, "gate_rooms", gate_rooms == want_gates, "n=%d want=%d" % [gate_rooms, want_gates])
	fail += Util._spec(lines, "shop_cap", shop_rooms <= 1, "n=%d want<=1" % shop_rooms)
	fail += Util._spec(lines, "puzzle_room", puzzle_rooms == 1, "n=%d want=1" % puzzle_rooms)
	return {"fail": fail, "boss_r": boss_r, "spawn_r": spawn_r}

static func _spec_gates(lines: Array[String], host: Node, data: Dictionary, objs: Array, want_gates: int) -> int:
	var fail: int = 0
	var gates: Array[Vector2i] = Util._cells_of(objs, "extract_gate")
	fail += Util._spec(lines, "gates_placed", gates.size() == want_gates, "n=%d want=%d" % [gates.size(), want_gates])
	var gate_sep: int = Util._min_pair_sep(gates)
	fail += Util._spec(lines, "gate_sep", gates.size() < 2 or gate_sep >= 28, "min=%d want>=28" % gate_sep)
	fail += GateWall.emit(lines, host, data)
	return fail

static func _spec_crystals(lines: Array[String], data: Dictionary, rooms: Array, objs: Array, spawn: Vector2i) -> int:
	var fail: int = 0
	var crystals: Array[Vector2i] = Util._cells_of(objs, "crystal")
	var extra_max: int = maxi(1, int(App.bal.get("crystal_extra_max")))
	var crystal_n: Dictionary = Util._crystal_buckets(rooms, spawn, crystals)
	var extra_n: int = int(crystal_n.get("extra", 0))
	var deadend_n: int = int(crystal_n.get("deadend", 0))
	var entrance_n: int = int(crystal_n.get("entrance", 0))
	fail += Util._spec(lines, "crystal_count", crystals.size() >= 1, "n=%d extra=%d deadend=%d extra_max=%d" % [crystals.size(), extra_n, deadend_n, extra_max])
	fail += Util._spec(lines, "crystal_extras", extra_n <= extra_max, "extra=%d extra_max=%d" % [extra_n, extra_max])
	var csep: int = maxi(1, int(App.bal.get("crystal_min_sep")))
	var crystal_sep: int = Util._min_pair_sep(crystals)
	fail += Util._spec(lines, "crystal_sep", crystals.size() < 2 or crystal_sep >= csep, "min=%d want>=%d" % [crystal_sep, csep])
	fail += Util._spec(lines, "crystal_entrance", entrance_n >= 1, "n=%d spawn=%s" % [entrance_n, Util._fmt(spawn)])
	return fail

static func _spec_stairs_boss(lines: Array[String], data: Dictionary, boss_r: Dictionary, spawn_r: Dictionary, spawn: Vector2i) -> int:
	var fail: int = 0
	var stairs: Vector2i = Vector2i(data.get("stairs", Vector2i.ZERO))
	var stairs_ok: bool = not boss_r.is_empty() and Util._in_room(boss_r, stairs)
	fail += Util._spec(lines, "stairs_in_boss", stairs_ok, "stairs=%s" % Util._fmt(stairs))
	var boss: Vector2i = Vector2i(data.get("boss", Vector2i.ZERO))
	var need_sep: int = 16
	if not spawn_r.is_empty() and not boss_r.is_empty():
		var mw: int = maxi(int(data.w), int(data.h))
		need_sep = maxi(16, int(float(mw) * 0.5))
	var boss_sep: int = Cells.cell_manhattan(spawn, boss)
	fail += Util._spec(lines, "boss_sep", boss_sep >= 16, "manhattan=%d min_boss_sep~%d" % [boss_sep, need_sep])
	return fail

static func _spec_safe_jobs(lines: Array[String], jobs: Array, rooms: Array) -> int:
	var safe_hits: int = 0
	for raw: Variant in jobs:
		if not (raw is Dictionary):
			continue
		var job: Dictionary = raw
		var room: Dictionary = job.get("room", {})
		var rk: String = str(room.get("kind", ""))
		if rk != "" and Gen.is_safe_kind(rk):
			safe_hits += 1
			continue
		var cell: Vector2i = Vector2i(job.get("cell", Vector2i.ZERO))
		for r2: Variant in rooms:
			if Gen.is_safe_kind(str(r2.get("kind", ""))) and Util._in_room(r2, cell):
				safe_hits += 1
				break
	return Util._spec(lines, "safe_enemy_free", safe_hits == 0, "jobs_in_safe=%d" % safe_hits)

static func _spec_ambush(lines: Array[String], jobs: Array) -> int:
	var ambush_cap: int = maxi(0, int(App.bal.get("ambush_cap")))
	var ambush_n: int = 0
	for raw2: Variant in jobs:
		if raw2 is Dictionary and str(raw2.get("kind", "")) == "ambush":
			ambush_n += 1
	return Util._spec(lines, "ambush_cap", ambush_n <= ambush_cap, "n=%d cap=%d" % [ambush_n, ambush_cap])

static func _spec_solid(lines: Array[String], spans: Array, solid: PackedByteArray, sw: int, sh: int, n: int, gw: int, gh: int) -> int:
	var fail: int = 0
	fail += Util._spec(lines, "spans_present", spans.size() > 0, "n=%d" % spans.size())
	fail += Util._spec(lines, "solid_size", n >= 1 and sw == gw * n and sh == gh * n and solid.size() == sw * sh, "n=%d sw=%d sh=%d want=%dx%d bytes=%d" % [n, sw, sh, gw * n, gh * n, solid.size()])
	return fail

static func _span_hits_near(qx: int, qy: int, solid: PackedByteArray, sw: int, sh: int) -> bool:
	var ni: int = 0
	while ni < 5:
		var ax: int = qx
		var ay: int = qy
		if ni == 1:
			ax = qx + 1
		elif ni == 2:
			ax = qx - 1
		elif ni == 3:
			ay = qy + 1
		elif ni == 4:
			ay = qy - 1
		if ax >= 0 and ay >= 0 and ax < sw and ay < sh and solid.size() == sw * sh and solid[ay * sw + ax] != 0:
			return true
		ni += 1
	return false

static func _span_hits_solid(p: Vector2, nrm: Vector2, solid: PackedByteArray, sw: int, sh: int) -> bool:
	var step_i: int = 0
	while step_i < 3:
		var q: Vector2 = p + nrm * (0.5 + float(step_i) * 0.5)
		var qx: int = int(floor(q.x))
		var qy: int = int(floor(q.y))
		if _span_hits_near(qx, qy, solid, sw, sh):
			return true
		step_i += 1
	return false

static func _spec_span_on_solid(lines: Array[String], spans: Array, solid: PackedByteArray, sw: int, sh: int) -> int:
	var span_hits: int = 0
	var span_miss: int = 0
	for part: Array in Edge.parts(spans):
		var sp: Dictionary = part[2]
		var o: Vector2 = part[0]
		var d: Vector2 = part[1]
		var slen: float = d.length()
		if slen < 0.5:
			continue
		var steps: int = maxi(1, int(slen))
		for si: int in range(steps + 1):
			var t: float = float(si) / float(steps)
			var p: Vector2 = o + d * t
			var nrm: Vector2 = Vector2(sp.get("normal", Vector2.ZERO))
			if nrm.length_squared() < 0.0001:
				nrm = Vector2(-d.y, d.x)
			if nrm.length_squared() > 0.0001:
				nrm = nrm.normalized()
			if _span_hits_solid(p, nrm, solid, sw, sh):
				span_hits += 1
			else:
				span_miss += 1
	return Util._spec(lines, "span_on_solid", span_hits > 0 and span_miss == 0, "hit=%d miss=%d" % [span_hits, span_miss])

static func _spec_jobs_on_solid(lines: Array[String], jobs: Array, solid: PackedByteArray, sw: int, sh: int, n: int) -> int:
	var job_ok: int = 0
	var job_bad: int = 0
	for rawj: Variant in jobs:
		if not (rawj is Dictionary):
			continue
		var jc: Vector2i = Vector2i(rawj.get("cell", Vector2i.ZERO))
		var fx2: int = jc.x * n + (n >> 1)
		var fy2: int = jc.y * n + (n >> 1)
		if n >= 1 and solid.size() == sw * sh and sw > 0 and fx2 >= 0 and fy2 >= 0 and fx2 < sw and fy2 < sh and solid[fy2 * sw + fx2] != 0:
			job_ok += 1
		else:
			job_bad += 1
	return Util._spec(lines, "jobs_on_solid", job_bad == 0 and job_ok > 0, "ok=%d bad=%d" % [job_ok, job_bad])

static func _spec_rim(lines: Array[String], data: Dictionary) -> int:
	var rim: Dictionary = rim_report(data)
	var hole_n: int = int(rim.get("holes", 0))
	var hole_txt: String = str(rim.get("sample", ""))
	return Util._spec(lines, "rim_closed", hole_n == 0, "holes=%d sample=%s" % [hole_n, hole_txt])

static func _emit_spec(lines: Array[String], host: Node, data: Dictionary, objs: Array) -> int:
	var fail: int = 0
	var rooms: Array = data.get("rooms", []) as Array
	var want_gates: int = maxi(1, int(App.bal.get("max_clerks")))
	var room_out: Dictionary = _spec_rooms(lines, rooms, want_gates)
	fail += int(room_out.get("fail", 0))
	var boss_r: Dictionary = room_out.get("boss_r", {})
	var spawn_r: Dictionary = room_out.get("spawn_r", {})
	fail += _spec_gates(lines, host, data, objs, want_gates)
	var spawn: Vector2i = Vector2i(data.get("spawn", Vector2i.ZERO))
	fail += _spec_crystals(lines, data, rooms, objs, spawn)
	fail += _spec_stairs_boss(lines, data, boss_r, spawn_r, spawn)
	var jobs: Array = host.get("spawn_jobs") as Array
	fail += _spec_safe_jobs(lines, jobs, rooms)
	fail += _spec_ambush(lines, jobs)
	var spans: Array = data.get("outline_spans", []) as Array
	var solid: PackedByteArray = PackedByteArray()
	var raw_solid: Variant = data.get("solid", PackedByteArray())
	if raw_solid is PackedByteArray:
		solid = raw_solid
	var sw: int = int(data.get("solid_w", 0))
	var sh: int = int(data.get("solid_h", 0))
	var n: int = int(data.get("solid_n", 0))
	var gw: int = int(data.get("w", 0))
	var gh: int = int(data.get("h", 0))
	fail += _spec_solid(lines, spans, solid, sw, sh, n, gw, gh)
	fail += _spec_span_on_solid(lines, spans, solid, sw, sh)
	fail += _spec_jobs_on_solid(lines, jobs, solid, sw, sh, n)
	fail += _spec_rim(lines, data)
	return fail

static func mark_holes(overlays: Dictionary, data: Dictionary) -> int:
	return DungeonMapRim.mark_holes(overlays, data)

static func rim_report(data: Dictionary) -> Dictionary:
	return DungeonMapRim.rim_report(data)

extends RefCounted

const Dbg := preload("res://scripts/app/dbg.gd")
const WallRects := preload("res://scripts/world/wall_rects.gd")
const Clip := preload("res://scripts/world/dungeon_geo/stream_clip.gd")
const Emit := preload("res://scripts/world/dungeon_geo/stream_emit.gd")
const LightRt := preload("res://scripts/graphics/light_rt.gd")
const Grid := preload("res://scripts/graphics/chunk_grid.gd")

const RING_IN := Grid.RING_IN
const RING_OUT := Grid.RING_OUT
const CHUNK := Grid.CHUNK
const PER_FRAME := 3

static func setup(host: Node) -> void:
	host.geo_jobs.clear()
	if host.has_meta("wdb_ribbon_n"):
		host.remove_meta("wdb_ribbon_n")
	if host.has_meta("wdb_ribbon"):
		host.remove_meta("wdb_ribbon")
	if host.geo_root != null and is_instance_valid(host.geo_root):
		host.geo_root.queue_free()
	host.geo_root = Node3D.new()
	host.geo_root.name = "GeoStream"
	host.add_child(host.geo_root)
	if host.has_meta("wdb_wall_mi"):
		host.remove_meta("wdb_wall_mi")
	ensure_meshes()
static func ensure_meshes() -> void:
	Emit.ensure_meshes()

static func chunk_origin(c: Vector2i) -> Vector2i:
	return Grid.chunk_origin(c)

static func chunk_center(origin: Vector2i, w: int, h: int) -> Vector2i:
	return Vector2i(origin.x + int(mini(CHUNK, w - origin.x) / 2.0), origin.y + int(mini(CHUNK, h - origin.y) / 2.0))

static func chunk_ring(a: Vector2i, b: Vector2i) -> int:
	return maxi(int(absi(a.x - b.x) / float(CHUNK)), int(absi(a.y - b.y) / float(CHUNK)))

static func job_at(host: Node, origin: Vector2i) -> Dictionary:
	for job in host.geo_jobs:
		if Vector2i(job.origin) == origin:
			return job
	var w: int = host.data.w
	var h: int = host.data.h
	var job := {
		"cell": chunk_center(origin, w, h),
		"origin": origin,
		"state": "pending",
		"node": null,
	}
	host.geo_jobs.append(job)
	return job

static func prime_visible(host: Node) -> void:
	if host.player == null:
		return
	ensure_meshes()
	for o in _ring_cells(host, chunk_origin(host._player_cell()), 0, RING_IN):
		_wake(host, o, true)
static func follow(host: Node, _delta: float) -> void:
	if host.player == null:
		return
	ensure_meshes()
	var pc: Vector2i = host._player_cell()
	var origin := chunk_origin(pc)
	_wake(host, origin, true)
	host.set_meta("wdb_geo_origin", origin)
	var budget: int = PER_FRAME
	if int(host.get("frame_n")) <= 2:
		budget = 1
	var built := 0
	for o in _ring_cells(host, origin, 1, RING_IN):
		if _wake(host, o, built < budget):
			built += 1
	for o in _ring_cells(host, origin, RING_IN + 1, RING_OUT):
		if built >= budget:
			break
		if _wake(host, o, true):
			built += 1
	Dbg.lt_dnote("geo_built", str(built))
	LightRt.maintain(host)
## In-map chunk origins on rings lo..hi (chunk steps, Chebyshev) around `origin`, rows top to bottom.
static func _ring_cells(host: Node, origin: Vector2i, lo: int, hi: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy: int in range(-hi, hi + 1):
		for dx: int in range(-hi, hi + 1):
			var o := Vector2i(origin.x + dx * CHUNK, origin.y + dy * CHUNK)
			if maxi(absi(dx), absi(dy)) >= lo and o.x >= 0 and o.y >= 0 and o.x < host.data.w and o.y < host.data.h:
				out.append(o)
	return out

## Activate the chunk job at `o` when it is pending and `can` (budget left); true when it was activated.
static func _wake(host: Node, o: Vector2i, can: bool) -> bool:
	var job: Dictionary = job_at(host, o)
	if str(job.state) != "pending" or not can:
		return false
	Dbg.hitch("geo_activate", Vector2i(job.origin))
	activate_job(host, job)
	return true

static func tick(host: Node, delta: float) -> void:
	follow(host, delta)
	if host.player == null:
		return
	var origin := chunk_origin(host._player_cell())
	for job in host.geo_jobs:
		if str(job.state) == "live" and chunk_ring(Vector2i(job.origin), origin) > RING_OUT:
			sleep_job(host, job)

## Floors for one chunk: outline lips when the floor has outlines, else merged floor rects.
## Returns the lip pieces for the wall shell. Only runs when floor_cells is non-empty.
static func _build_floors(host: Node, root: Node3D, clip: Dictionary, floor_cells: Array[Vector2i], outlined: bool) -> Array:
	var pieces: Array = []
	if floor_cells.is_empty():
		return pieces
	if outlined:
		pieces = Emit._lip_pieces(Clip._outline_loops(host), int(clip["ox"]) * int(clip["n"]), int(clip["oy"]) * int(clip["n"]), int(clip["x1"]) * int(clip["n"]), int(clip["y1"]) * int(clip["n"]))
	else:
		var fm: MultiMeshInstance3D = Emit._emit_floors(WallRects.merge(floor_cells), float(clip["fine"]), host.floor_mat)
		root.add_child(fm)
		if host.floor_mm == null:
			host.floor_mm = fm
		host.floor_mm = fm
	Dbg.hitch("geo_lip")
	return pieces

## Wall shell for one chunk: nothing when there are no runs and no lip pieces.
static func _build_walls(host: Node, root: Node3D, runs: Array[Dictionary], pieces: Array, fine_m: float) -> void:
	if runs.is_empty() and pieces.is_empty():
		return
	var wall_inst: MeshInstance3D = Emit._emit_shell(host, runs, pieces, fine_m)
	if wall_inst != null:
		root.add_child(wall_inst)
	Dbg.hitch("geo_walls")

static func activate_job(host: Node, job: Dictionary) -> void:
	if str(job.state) != "pending":
		return
	var ox: int = int(job.origin.x)
	var oy: int = int(job.origin.y)
	var w: int = host.data.w
	var h: int = host.data.h
	var x1 := mini(w, ox + CHUNK)
	var y1 := mini(h, oy + CHUNK)
	var mask: Dictionary = Emit._mask(host)
	var clip: Dictionary = {
		"solid": mask["solid"], "sw": int(mask["sw"]), "sh": int(mask["sh"]),
		"n": int(mask["n"]), "fine": float(mask["fine"]),
		"grid": host.data.grid, "gw": w, "gh": h,
		"ox": ox, "oy": oy, "x1": x1, "y1": y1,
	}
	var floor_cells: Array[Vector2i] = WallRects.solid_cells(clip)
	var wall_cells: Array[Vector2i] = WallRects.volume_cells(clip)
	Dbg.hitch("geo_cells")
	if floor_cells.is_empty() and wall_cells.is_empty():
		job.state = "cleared"
		return
	var root := Node3D.new()
	root.name = "Geo_%d_%d" % [ox, oy]
	host.geo_root.add_child(root)
	var outlined: bool = not Clip._outline_spans(host).is_empty()
	var runs: Array[Dictionary] = []
	if outlined or not wall_cells.is_empty():
		runs = Clip._wall_runs(host, clip, wall_cells)
	Dbg.hitch("geo_runs")
	var pieces: Array = _build_floors(host, root, clip, floor_cells, outlined)
	_build_walls(host, root, runs, pieces, float(clip["fine"]))
	job.node = root
	job.state = "live"

static func sleep_job(host: Node, job: Dictionary) -> void:
	if str(job.state) != "live":
		return
	var n: Node = job.get("node", null)
	if n != null and is_instance_valid(n):
		if host.floor_mm != null and n.is_ancestor_of(host.floor_mm):
			host.floor_mm = null
		n.queue_free()
	job.node = null
	job.state = "pending"

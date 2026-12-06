extends RefCounted

const Roster := preload("res://scripts/combat/roster.gd")
const GeoStream := preload("res://scripts/world/dungeon_geo/geo_stream.gd")
const Queue := preload("res://scripts/world/dungeon_stream/queue.gd")
const Act := preload("res://scripts/world/dungeon_stream/stream_act.gd")

const STREAM_IN := 28
const STREAM_OUT := 42
const SPAWN_PER_TICK := 2
const SPAWN_BOOT := 6

## Job spec: kind, cell, ids; room ({} when none), named (false), nname ("") when absent.
static func new_job(host: Node, spec: Dictionary) -> Dictionary:
	return Queue.new_job(host, spec)

static func tick(host: Node, delta: float) -> void:
	host.stream_t += delta
	if host.stream_t < 0.2 and delta < 0.9:
		return
	host.stream_t = 0.0
	if host.player == null:
		return
	if not bool(host.get_meta("ambush_q", false)):
		host.set_meta("ambush_q", true)
		var pool: PackedStringArray = Roster.floor_types(App.floor_n)
		Queue.queue_initial(host, pool)
		Queue.queue_ambushes(host, pool)
		var SpawnS: GDScript = load("res://scripts/world/dungeon_props/spawn.gd") as GDScript
		if host.prop_jobs.is_empty() and not bool(host.get_meta("props_booted", false)) and not bool(host.get_meta("props_scattered", false)):
			SpawnS.spawn_world(host)
	var pc: Vector2i = host._player_cell()
	var budget: int = SPAWN_BOOT if delta >= 0.9 else SPAWN_PER_TICK
	_walk_jobs(host, pc, budget)
	var PropS: GDScript = load("res://scripts/world/dungeon_props/spawn.gd") as GDScript
	PropS.tick(host, pc, budget)
	(load("res://scripts/world/crystal/crystal_place.gd") as GDScript).place_extras(host)
	GeoStream.tick(host, delta)

## Job walk. Skipped while nothing it could act on changed: same player cell, job count and stream_all as a
## walk that activated, slept and deferred nothing (job states only move to "cleared" outside this walk).
static func _walk_jobs(host: Node, pc: Vector2i, budget: int) -> void:
	var key: Array = [pc, host.spawn_jobs.size(), host.stream_all]
	if key == host.get_meta("stream_idle", []):
		return
	var spawned := 0
	var busy := false
	for job in host.spawn_jobs:
		var r: Dictionary = _walk_job(host, job, pc, budget, spawned)
		spawned = int(r["spawned"])
		busy = bool(r["busy"]) or busy
	host.set_meta("stream_idle", [] if busy else key)

## One job's step: returns {"spawned": int, "busy": bool}. Busy means the job was actionable this walk,
## even when the spawn budget or combat kept it from moving.
static func _walk_job(host: Node, job: Variant, pc: Vector2i, budget: int, spawned: int) -> Dictionary:
	var st: String = str(job.state)
	if st == "cleared":
		return {"spawned": spawned, "busy": false}
	var d: int = host._cell_manhattan(pc, Act.job_anchor(job))
	if st == "pending":
		return _walk_pending(host, job, d, budget, spawned)
	if st == "live":
		return _walk_live(host, job, d, spawned)
	return {"spawned": spawned, "busy": false}

static func _walk_pending(host: Node, job: Variant, d: int, budget: int, spawned: int) -> Dictionary:
	if not host.stream_all and d > STREAM_IN:
		return {"spawned": spawned, "busy": false}
	if not host.stream_all and spawned >= budget:
		return {"spawned": spawned, "busy": true}
	Act.activate_job(host, job)
	return {"spawned": spawned + 1, "busy": true}

static func _walk_live(host: Node, job: Variant, d: int, spawned: int) -> Dictionary:
	if host.stream_all or d < STREAM_OUT:
		return {"spawned": spawned, "busy": false}
	if Act.job_in_combat(host, job):
		return {"spawned": spawned, "busy": true}
	Act.sleep_job(host, job)
	return {"spawned": spawned, "busy": true}

static func force_all(host: Node) -> void:
	host.stream_all = true
	if not bool(host.get_meta("ambush_q", false)):
		host.set_meta("ambush_q", true)
		var pool: PackedStringArray = Roster.floor_types(App.floor_n)
		Queue.queue_initial(host, pool)
		Queue.queue_ambushes(host, pool)
	if host.prop_jobs.is_empty() and not bool(host.get_meta("props_booted", false)) and not bool(host.get_meta("props_scattered", false)):
		var SpawnS: GDScript = load("res://scripts/world/dungeon_props/spawn.gd") as GDScript
		SpawnS.spawn_world(host)
	for job in host.spawn_jobs:
		if str(job.state) == "pending":
			Act.activate_job(host, job)
	var PropS: GDScript = load("res://scripts/world/dungeon_props/spawn.gd") as GDScript
	PropS.flush(host)
	(load("res://scripts/world/crystal/crystal_place.gd") as GDScript).place_extras(host)

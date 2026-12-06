extends RefCounted

const CrystalNet := preload("res://scripts/world/crystal/net.gd")

static func job_anchor(job: Dictionary) -> Vector2i:
	return Vector2i(job.cell)

## Where the i-th enemy of a job spawns: a random room cell, or a walkable cell near the anchor.
static func _spawn_cell(host: Node, job: Dictionary, i: int) -> Vector2i:
	var room: Dictionary = job.get("room", {})
	if not room.is_empty():
		return host._rand_cell(room)
	if i == 0:
		return job_anchor(job)
	var near: Vector2i = host._walkable_near(job_anchor(job), 2, false)
	if near != Vector2i(-1, -1):
		return near
	return job_anchor(job)

## Spawn one enemy of a job at a cell; null when the cell is near spawn or crystal-blocked.
static func _spawn_one(host: Node, job: Dictionary, id: String, cell: Vector2i) -> Node:
	if host._near_spawn(cell, 8) or CrystalNet.blocks_spawn(host, cell):
		return null
	var e: Node = host._add_enemy(id, host._cell_pos(cell), int(job.gid), bool(job.named), str(job.nname))
	if e and bool(job.named):
		e.add_to_group("named")
	return e

static func activate_job(host: Node, job: Dictionary) -> void:
	if str(job.state) != "pending":
		return
	if str(job.kind) == "boss":
		_activate_boss(host, job)
		return
	if host._near_spawn(job_anchor(job), 8) or CrystalNet.blocks_spawn(host, job_anchor(job)):
		job.state = "cleared"
		return
	var ids: PackedStringArray = job.ids
	if ids.is_empty():
		job.state = "cleared"
		return
	var live: Array = []
	for i in ids.size():
		var e: Node = _spawn_one(host, job, ids[i], _spawn_cell(host, job, i))
		if e:
			live.append(e)
	job.live = live
	job.state = "live" if not live.is_empty() else "cleared"

## One live enemy put to sleep: freed, and its type kept for re-spawning when it was still alive.
static func _sleep_one(e: Node) -> String:
	var alive := true
	if e.has_method("is_alive"):
		alive = e.is_alive()
	var kept := str(e.get("type_id")) if alive else ""
	e.queue_free()
	return kept

## After sleep: nothing alive means the job is cleared; survivors re-queue as a new pending job.
static func _requeue(host: Node, job: Dictionary, remain: PackedStringArray) -> void:
	if remain.is_empty():
		job.state = "cleared"
		job.ids = PackedStringArray()
		return
	job.ids = remain
	job.gid = host.next_group
	host.next_group += 1
	job.state = "pending"

static func sleep_job(host: Node, job: Dictionary) -> void:
	if str(job.state) != "live":
		return
	if str(job.kind) == "boss" or str(job.kind) == "prop":
		return
	var remain := PackedStringArray()
	var live: Array = job.get("live", [])
	for raw in live:
		if raw == null or not is_instance_valid(raw):
			continue
		var e: Node = raw as Node
		if e == null:
			continue
		var kept := _sleep_one(e)
		if kept != "":
			remain.append(kept)
	job.live = []
	if host.groups.has(int(job.gid)):
		host.groups.erase(int(job.gid))
	_requeue(host, job, remain)

static func job_in_combat(host: Node, job: Dictionary) -> bool:
	if host.player == null:
		return false
	var live: Array = job.get("live", [])
	var kept: Array = []
	var close := false
	for raw in live:
		if raw == null or not is_instance_valid(raw):
			continue
		var e: Node = raw as Node
		if e == null:
			continue
		kept.append(e)
		if e.has_method("is_alive") and not e.is_alive():
			continue
		var d: float = Vector2(e.global_position.x - host.player.global_position.x, e.global_position.z - host.player.global_position.z).length()
		if d < 8.0:
			close = true
	job.live = kept
	return close

static func _activate_boss(host: Node, job: Dictionary) -> void:
	var EnemyS: GDScript = load("res://scripts/combat/enemy.gd") as GDScript
	var boss: CharacterBody3D = EnemyS.new() as CharacterBody3D
	var bp: Vector2i = job_anchor(job)
	boss.position = Vector3(float(bp.x) + 0.5, 0.0, float(bp.y) + 0.5)
	host.add_child(boss)
	boss.setup_boss(str(job.nname), App.floor_n)
	boss.group_id = int(job.gid)
	job.live = [boss]
	job.state = "live"
	if App.boss_dead:
		host._on_boss_dead()

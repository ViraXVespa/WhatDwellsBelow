extends Object

const Combat := preload("res://scripts/combat/combat.gd")
const Atk := preload("res://scripts/combat/enemy/enemy_atk.gd")
const Move := preload("res://scripts/combat/enemy/enemy_move.gd")

static func _is_attacking(host: EnemyHost) -> bool:
	return host.state == host.ST_WIND or host.state == host.ST_STRIKE or host.state == host.ST_REC

static func _tick_flee(host: EnemyHost, delta: float, to_p: Vector2) -> bool:
	if host.state == host.ST_FLEE:
		do_flee(host, delta, to_p)
		return true
	return false

static func _tick_attacking(host: EnemyHost, delta: float) -> bool:
	if _is_attacking(host):
		Atk.do_attack(host, delta)
		return true
	return false

static func _can_reaggro(host: EnemyHost, has_los: bool, dist: float, from_post: float) -> bool:
	return has_los and dist < App.bal.aggro_range and from_post < App.bal.leash_range * 0.75 and host.reaggro_t <= 0.0

static func _tick_leash(host: EnemyHost, delta: float, from_post: float, has_los: bool, dist: float) -> bool:
	if from_post > App.bal.leash_range:
		host.state = host.ST_RETURN
		host.reaggro_t = App.bal.reaggro_cd
		steer_to(host, host.post, delta)
		return true
	if host.state == host.ST_RETURN:
		if from_post < 0.45:
			host.state = host.ST_IDLE
			host.velocity = Vector3.ZERO
			return true
		if _can_reaggro(host, has_los, dist, from_post):
			host.state = host.ST_CHASE
			return true
		steer_to(host, host.post, delta)
		return true
	return false

static func _tick_engage(host: EnemyHost, delta: float, ppos: Vector3, dist: float, has_los: bool) -> bool:
	if has_los and dist <= App.bal.aggro_range:
		if dist <= host.atk_range:
			Atk.begin_windup(host)
			return true
		host.state = host.ST_CHASE
		host.hunt_t = App.bal.hunt_duration
		steer_to(host, ppos, delta)
		return true
	return false

static func _tick_hunt(host: EnemyHost, delta: float) -> bool:
	if host.state == host.ST_CHASE or host.state == host.ST_HUNT:
		host.hunt_t -= delta
		host.state = host.ST_HUNT
		if host.hunt_t <= 0.0:
			host.state = host.ST_RETURN
			steer_to(host, host.post, delta)
			return true
		steer_to(host, host.last_seen, delta)
		var near_last: bool = Vector2(host.last_seen.x - host.global_position.x, host.last_seen.z - host.global_position.z).length() < 0.4
		if near_last:
			host.state = host.ST_RETURN
		return true
	return false

static func tick(host: EnemyHost, delta: float) -> void:
	var player: Node = host._player() as Node
	if player == null:
		idle(host, delta)
		return
	var ppos: Vector3 = player.global_position
	var to_p: Vector2 = Vector2(ppos.x - host.global_position.x, ppos.z - host.global_position.z)
	var dist: float = to_p.length()
	var from_post: float = Vector2(host.global_position.x - host.post.x, host.global_position.z - host.post.z).length()
	var has_los: bool = _los(host, ppos, dist, delta)
	if has_los:
		host.last_seen = ppos
		if to_p.length_squared() > 0.0001:
			host.aim = to_p.normalized()
	if _tick_flee(host, delta, to_p):
		return
	if _tick_attacking(host, delta):
		return
	if _tick_leash(host, delta, from_post, has_los, dist):
		return
	if _tick_engage(host, delta, ppos, dist, has_los):
		return
	if _tick_hunt(host, delta):
		return
	idle(host, delta)

static func _los(host: EnemyHost, ppos: Vector3, dist: float, delta: float) -> bool:
	var period: float = maxf(0.02, float(App.bal.los_period))
	host.los_t -= delta
	var busy: bool = (
		host.state == host.ST_CHASE
		or host.state == host.ST_HUNT
		or host.state == host.ST_WIND
		or host.state == host.ST_STRIKE
		or host.state == host.ST_REC
		or host.state == host.ST_FLEE
		or host.state == host.ST_RETURN
	)
	if dist > App.bal.aggro_range + 1.25 and not busy:
		host.los_ok = false
		return false
	var strike_now: bool = dist <= host.atk_range + 0.15
	if not strike_now and host.los_t > 0.0:
		return host.los_ok
	if not strike_now and busy:
		var slot: int = absi(host.get_instance_id()) % 8
		var frame: int = Engine.get_process_frames()
		if frame % 8 != slot:
			return host.los_ok
	host.los_t = period
	host.los_ok = Combat.los(host.global_position, ppos, host.get_world_3d())
	return host.los_ok

static func begin_windup(host: EnemyHost) -> void:
	Atk.begin_windup(host)

static func strike(host: EnemyHost) -> void:
	Atk.strike(host)

static func start_flee(host: EnemyHost) -> void:
	if host.dead or host.is_boss:
		return
	host.state = host.ST_FLEE
	host.flee_t = App.bal.flee_run_time
	host.spawned_help = false
	host.bang.visible = true
	if host.telegraph:
		host.telegraph.hide_now()
	call_help(host)

static func do_flee(host: EnemyHost, delta: float, to_p: Vector2) -> void:
	host.flee_t -= delta
	var away: Vector2 = - to_p.normalized() if to_p.length_squared() > 0.0001 else Vector2.RIGHT
	host.aim = away
	Move.move_dir(host, away, App.bal.flee_speed_mult, delta)
	if host.flee_t <= 0.0:
		host.bang.visible = false
		call_help(host)
		host.state = host.ST_CHASE

static func steer_to(host: EnemyHost, dest: Vector3, _delta: float) -> void:
	var d: Vector2 = Vector2(dest.x - host.global_position.x, dest.z - host.global_position.z)
	if d.length_squared() < 0.0004:
		host.velocity = Vector3.ZERO
		return
	host.aim = d.normalized()
	Move.move_dir(host, host.aim, 1.0, _delta)

static func idle(host: EnemyHost, delta: float) -> void:
	host.state = host.ST_IDLE
	host.idle_t -= delta
	if host.idle_t <= 0.0:
		host.idle_t = randf_range(0.8, 1.8)
		var a: float = randf() * TAU
		host.wander_dir = Vector2(cos(a), sin(a))
	var dest: Vector3 = host.post + Vector3(host.wander_dir.x, 0.0, host.wander_dir.y) * 0.7
	var d: Vector2 = Vector2(dest.x - host.global_position.x, dest.z - host.global_position.z)
	if d.length() > 0.12:
		steer_to(host, dest, delta)
	else:
		host.velocity = Vector3.ZERO

static func stuck(host: EnemyHost, delta: float) -> void:
	if host.state != host.ST_CHASE and host.state != host.ST_HUNT and host.state != host.ST_RETURN:
		host.stuck_t = 0.0
		host.last_pos = host.global_position
		return
	var step: float = Vector2(host.global_position.x - host.last_pos.x, host.global_position.z - host.last_pos.z).length()
	host.last_pos = host.global_position
	if step < 0.012:
		host.stuck_t += delta
		if host.stuck_t > 0.35:
			var side: Vector2 = Vector2(-host.aim.y, host.aim.x)
			if randf() < 0.5:
				side = - side
			host.velocity += Vector3(side.x, 0.0, side.y) * host.move_spd * 1.2
			host.stuck_t = 0.0
	else:
		host.stuck_t = 0.0

static func call_help(host: EnemyHost) -> void:
	if host.spawned_help:
		return
	host.spawned_help = true
	var parent: Node = host.get_parent()
	if parent and parent.has_method("spawn_reinforcement"):
		var n: int = int(App.bal.flee_help)
		for i: int in n:
			parent.spawn_reinforcement(host.type_id, host.global_position, host.group_id)

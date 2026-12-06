extends Object

const Combat := preload("res://scripts/combat/combat.gd")
const Cover := preload("res://scripts/combat/cover.gd")
const ProjS := preload("res://scripts/combat/projectile.gd")
const Threat := preload("res://scripts/combat/threat.gd")
const Move := preload("res://scripts/combat/enemy/enemy_move.gd")

static func begin_windup(host: EnemyHost) -> void:
	host.state = host.ST_WIND
	host.wind_t = 0.0
	host.locked_aim = host.aim if host.aim.length_squared() > 0.0001 else Vector2.DOWN
	host.aim = host.locked_aim
	if host.role == "mage":
		host.wind_dur = App.bal.windup_mage
		var reach: float = host.atk_range * 0.55
		host.spec_point = host.global_position + Vector3(host.locked_aim.x, 0.0, host.locked_aim.y) * reach
		var player: Node = host._player() as Node
		if player:
			host.spec_point = player.global_position
	elif host.role == "ranged":
		host.wind_dur = App.bal.windup_ranged
	else:
		host.wind_dur = App.bal.windup_melee
	if host.is_boss and host.role == "melee":
		host.wind_dur += 0.12
	draw_tele(host, false)

static func do_attack(host: EnemyHost, delta: float) -> void:
	if host.state == host.ST_WIND:
		host.velocity = Vector3.ZERO
		host.wind_t += delta
		draw_tele(host, false)
		if host.wind_t >= host.wind_dur:
			host.state = host.ST_STRIKE
			host.wind_t = 0.0
			draw_tele(host, true)
			strike(host)
		return
	if host.state == host.ST_STRIKE:
		if host.role == "melee":
			Move.move_dir(host, host.locked_aim, 2.35, delta)
		else:
			host.velocity = Vector3.ZERO
		host.wind_t += delta
		if host.wind_t >= 0.14:
			host.state = host.ST_REC
			host.rec_t = 0.0
			host.velocity = Vector3.ZERO
			if host.telegraph:
				host.telegraph.hide_now()
		return
	if host.state == host.ST_REC:
		host.velocity = Vector3.ZERO
		host.rec_t += delta
		if host.rec_t >= App.bal.enemy_recover:
			host.state = host.ST_CHASE
			if host.telegraph:
				host.telegraph.hide_now()

## Mage (and a boss shaman): a circle at the blast point. True when handled.
static func _tele_mage(host: EnemyHost, active: bool) -> bool:
	if host.role != "mage" and not (host.is_boss and host.type_id == "shaman"):
		return false
	var col: Color = Color(0.55, 0.35, 1.0, 0.5) if active else Color(0.7, 0.55, 1.0, 0.38)
	var at: Vector3 = host.spec_point if host.role == "mage" else host.global_position
	var rad: float = host.atk_range if host.is_boss and host.role == "mage" else 1.65
	host.telegraph.show_circle(at, rad, col)
	return true

static func _tele_ranged(host: EnemyHost, active: bool) -> void:
	var col: Color = Color(0.95, 0.55, 0.2, 0.5) if active else Color(1.0, 0.82, 0.28, 0.4)
	host.telegraph.show_line(host.global_position, host.locked_aim, host.atk_range, 0.16, col)

static func draw_tele(host: EnemyHost, active: bool) -> void:
	if host.telegraph == null:
		return
	var col: Color = Color(1.0, 0.25, 0.18, 0.55) if active else Color(1.0, 0.82, 0.28, 0.42)
	if _tele_mage(host, active):
		return
	if host.role == "ranged":
		_tele_ranged(host, active)
		return
	if host.is_boss and host.role == "melee":
		host.telegraph.show_circle(host.global_position, host.atk_range, col)
		return
	host.telegraph.show_arc(host.global_position, host.locked_aim, host.atk_range, host.arc_deg, col)

static func _strike_ranged(host: EnemyHost) -> void:
	var n: int = 3 if host.is_named else 1
	if host.is_named:
		var base: float = atan2(host.locked_aim.y, host.locked_aim.x)
		for i: int in n:
			var t: float = 0.0 if n <= 1 else (float(i) / float(n - 1)) - 0.5
			var a: float = base + t * 0.28
			spawn_shot(host, Vector2(cos(a), sin(a)))
	else:
		spawn_shot(host, host.locked_aim)

static func _mage_blast(host: EnemyHost, player: Node, rad: float) -> void:
	if player == null:
		return
	var cov: float = Cover.hit_circle(host.spec_point, rad, player)
	if Cover.connected(cov) and Combat.los(host.spec_point, player.global_position, host.get_world_3d()):
		hit_player(host, player, 1.0, cov)

static func _mage_shots(host: EnemyHost) -> void:
	if not (host.is_named or host.is_boss):
		return
	spawn_shot(host, host.locked_aim)
	if host.is_boss:
		var base2: float = atan2(host.locked_aim.y, host.locked_aim.x)
		spawn_shot(host, Vector2(cos(base2 + 0.4), sin(base2 + 0.4)))
		spawn_shot(host, Vector2(cos(base2 - 0.4), sin(base2 - 0.4)))

static func _strike_mage(host: EnemyHost) -> void:
	var player: Node = host._player() as Node
	var rad: float = 1.85 if not host.is_named else 2.35
	if host.is_boss:
		rad = host.atk_range
	_mage_blast(host, player, rad)
	_mage_shots(host)

static func _strike_melee(host: EnemyHost) -> void:
	var player: Node = host._player() as Node
	if player == null:
		return
	if host.is_boss:
		var bc: float = Cover.hit_circle(host.global_position, host.atk_range, player)
		if Cover.connected(bc):
			hit_player(host, player, 1.0, bc)
		return
	var ac: float = Cover.hit_arc(host.global_position, host.locked_aim, host.atk_range, host.arc_deg, player)
	if Cover.connected(ac):
		hit_player(host, player, 1.0, ac)
	if host.is_named:
		var nc: float = Cover.hit_arc(host.global_position, host.locked_aim, host.atk_range * 1.1, host.arc_deg + 20.0, player)
		if Cover.connected(nc):
			hit_player(host, player, 0.45, nc)

static func strike(host: EnemyHost) -> void:
	if host.role == "ranged":
		_strike_ranged(host)
		return
	if host.role == "mage":
		_strike_mage(host)
		return
	_strike_melee(host)

static func hit_player(host: EnemyHost, player: Node, mult: float = 1.0, coverage: float = 1.0) -> void:
	if player == null or not player.has_method("take_hit"):
		return
	var dmg: float = host.damage * mult * Threat.dealt_mult(host.combat_lv) * Cover.dmg_mult(coverage)
	var glance := not Cover.crit_ok(coverage)
	var crit := false
	if not glance:
		crit = Combat.roll_crit(App.bal.crit_chance)
	player.set("last_glance", glance)
	player.take_hit(dmg, host.locked_aim, crit, host.kill_tag(), int(host.combat_lv))

static func spawn_shot(host: EnemyHost, dir: Vector2) -> void:
	var p: Node3D = ProjS.new()
	var parent: Node = host.get_parent()
	if parent:
		parent.add_child(p)
	else:
		host.add_child(p)
	var tex: String = "res://assets/fx/arrow.png"
	if host.role == "mage":
		tex = "res://assets/fx/lightning.png"
	p.setup(host.global_position, dir, App.bal.enemy_proj_speed, host.atk_range + 1.5, host.damage * Threat.dealt_mult(host.combat_lv), true, false, true, tex)
	p.source = host.kill_tag()
	p.hit_lv = int(host.combat_lv)

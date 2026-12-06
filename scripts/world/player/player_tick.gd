extends Object

## Player physics tick.

const Ground := preload("res://scripts/world/player/ground.gd")
const PlayerAnim := preload("res://scripts/world/player/player_anim.gd")
const BowMode := preload("res://scripts/world/bow_mode.gd")

static var _gd_at: Dictionary = {}

static func _gd(path: String) -> GDScript:
	var s: GDScript = _gd_at.get(path) as GDScript
	if s == null:
		s = load(path) as GDScript
		_gd_at[path] = s
	return s

static func physics(host: CharacterBody3D, delta: float) -> void:
	if bool(App.get("_menu_loading")):
		_loco(host, delta)
		return
	var PlayerAct: GDScript = _gd("res://scripts/world/player/player_act.gd")
	var PlayerLock: GDScript = _gd("res://scripts/world/player/player_lock.gd")
	var PlayerCombat: GDScript = _gd("res://scripts/world/player/player_combat.gd")
	var PlayerHit: GDScript = _gd("res://scripts/combat/player_hit.gd")
	if host.exiting:
		PlayerAct.tick_exit(host, delta)
		return
	PlayerAct.cooldowns(host, delta)
	if App.ui_open:
		_tick_ui_open(host, delta, PlayerAct, PlayerLock)
		return
	if host.hp > 0.0:
		App.prog.tick_mana(delta)
	var close_block: bool = _close_latch(host, PlayerLock)
	var move: Vector2 = PlayerLock.ai_or_vec(host, "move") as Vector2
	if _tick_gathering(host, delta, move, PlayerAct):
		return
	Ground.follow(host)
	PlayerLock.lock_and_aim(host, move, delta)
	if not close_block:
		_try_actions(host, move, PlayerCombat)
	var vel: Vector3 = _move_velocity(host, move, delta, PlayerHit)
	Ground.ground(host, vel)
	PlayerCombat.advance_attack(host, delta)
	_tick_hurt_flash(host, delta)
	PlayerAnim.apply_facing(host, delta)
	PlayerCombat.update_aim_line(host)
	PlayerCombat.update_aura(host, delta)
	Ground.follow(host)
	PlayerAct.refresh_prompt(host)
	if not close_block:
		_try_use_items(host, PlayerLock, PlayerAct)

static func _tick_ui_open(host: CharacterBody3D, delta: float, PlayerAct: GDScript, PlayerLock: GDScript) -> void:
	host.ui_latch = true
	PlayerAct.stop_gather(host)
	host.atk_state = host.ATK_NONE
	host.dash_t = 0.0
	host.special_held = PlayerLock.ai_held(host, "special") or App.pad_held("special")
	Ground.ground(host, Vector3.ZERO)
	PlayerAnim.apply_facing(host, delta)
	if host.telegraph:
		host.telegraph.hide_now()
	Ground.follow(host)

static func _close_latch(host: CharacterBody3D, PlayerLock: GDScript) -> bool:
	if not host.ui_latch:
		return false
	host.ui_latch = false
	host.interact_lock = maxf(host.interact_lock, 0.2)
	host.special_held = PlayerLock.ai_held(host, "special") or App.pad_held("special")
	if App.has_method("swallow_close_pad"):
		App.swallow_close_pad()
	return true

static func _tick_gathering(host: CharacterBody3D, delta: float, move: Vector2, PlayerAct: GDScript) -> bool:
	if host.gathering == null:
		return false
	PlayerAct.tick_gather(host, delta, move)
	if host.gathering == null:
		return false
	Ground.settle(host, Vector3.ZERO, delta)
	return true

static func _try_actions(host: CharacterBody3D, move: Vector2, PlayerCombat: GDScript) -> void:
	PlayerCombat.try_special(host)
	PlayerCombat.try_basic(host)
	PlayerCombat.try_dash(host, move)

static func _move_speed(host: CharacterBody3D) -> float:
	var spd: float = App.bal.move_speed * (1.0 + _move_gear())
	if App.adrenaline:
		spd *= App.bal.adrenaline_speed
	if host.atk_state == host.ATK_BASIC or BowMode.aiming():
		spd *= App.bal.attack_move_mult
	if host.atk_state == host.ATK_WIND or host.atk_state == host.ATK_ACT or host.atk_state == host.ATK_REC:
		spd *= 0.2
	return spd

static func _move_velocity(host: CharacterBody3D, move: Vector2, delta: float, PlayerHit: GDScript) -> Vector3:
	var vel: Vector3 = Vector3(move.x, 0.0, move.y) * _move_speed(host)
	if host.dash_t <= 0.0:
		return vel
	var d: Vector2 = _dash_dir(host)
	vel = Vector3(d.x, 0.0, d.y) * App.bal.move_speed * App.bal.dash_speed_mult
	host.velocity = vel
	if host.is_inside_tree():
		PlayerHit.trail(host, delta)
	return vel

static func _dash_dir(host: CharacterBody3D) -> Vector2:
	if host.dash_dir.length_squared() > 0.0001:
		return host.dash_dir
	if host.aim_dir.length_squared() > 0.0001:
		return host.aim_dir
	return Vector2.DOWN

static func _tick_hurt_flash(host: CharacterBody3D, delta: float) -> void:
	if host.hurt_flash <= 0.0:
		return
	host.hurt_flash -= delta
	if host.body:
		host.body.modulate = Color(1.5, 0.7, 0.7) if host.hurt_flash > 0.0 else Color.WHITE

static func _try_use_items(host: CharacterBody3D, PlayerLock: GDScript, PlayerAct: GDScript) -> void:
	if PlayerLock.ai_just(host, "interact") or App.pad_just("interact") or Input.is_action_just_pressed("interact"):
		PlayerAct.try_interact(host)
	if PlayerLock.ai_just(host, "potion") or App.pad_just("potion"):
		App.prog.use_potion()
	if PlayerLock.ai_just(host, "food") or App.pad_just("food"):
		App.prog.use_food()

static func _loco(host: CharacterBody3D, delta: float) -> void:
	var move: Vector2 = Vector2.ZERO
	if App.has_method("pad_move"):
		move = App.pad_move()
	Ground.settle(host, Vector3(move.x, 0.0, move.y) * App.bal.move_speed, delta)

## Gear move speed, recomputed only when the equipped slots or a timed food/potion bonus change (App.gear walks every slot and set).
static var _gear_key: int = 0
static var _gear_prog: Object = null
static var _gear_val: float = 0.0

static func _move_gear() -> float:
	if App.prog == null:
		return App.gear("move_spd")
	var pr: Object = App.prog
	var key: int = [pr.slots, pr.food_t > 0.0, pr.food_bonus_id, pr.potion_bonus_t > 0.0, pr.potion_bonus_id].hash()
	if key != _gear_key or _gear_prog != App.prog:
		_gear_key = key
		_gear_prog = App.prog
		_gear_val = App.gear("move_spd")
	return _gear_val

class_name EnemyBrain
extends RefCounted

## The behaviour engine: one enemy's decisions, composed from
## its behaviour block's primitives over the shared body
## (design/systems/enemy-ai.md, CM-systems-enemy-ai).
##
## What every brain runs, block or no block — the settled core:
##
## - **Aggro / hunt / leash are one contract.** Aggro is
##   line-of-sight-gated; on losing sight the brain hunts the
##   last-seen position briefly, then returns to its post; the
##   leash drops pursuit when the enemy is drawn past its leash
##   range from home — even with line-of-sight retained — so a
##   player can always break off and flee. That flee-guarantee
##   is a fairness pillar, and the check pins it. The re-aggro
##   rule the contract names: an enemy that has dropped aggro
##   finishes its return to post before it can aggro again —
##   otherwise a leashed enemy would yo-yo at its leash edge
##   and the guarantee would be a lie at exactly the range it
##   matters.
## - **The telegraph law.** Every attack resolves through a
##   telegraph state first: no strike event exists before its
##   wind-up has run. What locks when the wind-up starts
##   follows the family — melee and ranged lock a direction,
##   cast locks a target position — and the strike uses the
##   locked values however the target has moved since.
## - **Poise and stagger.** The body's poise break interrupts
##   whatever the brain was doing (a telegraph included) for
##   the block's stagger duration.
## - **Death is a sequence**: the authored death animation is
##   requested by name, plays for the block's duration, and
##   only then do `died` (the drops moment) and `despawned`
##   fire, in that order. Clips are content; the contract is
##   the state, the name, and the timing.
##
## What the block composes: the locomotion primitive (chase,
## kite, hold_and_cast — wander is the idle one) and the attack
## primitive (the first of melee_strike / lunge / volley / cast
## in the block's list), plus the event primitives
## (flee_for_reinforcements, summon).
##
## Combat-facing seam for Queue D: the brain never deals damage
## itself. It emits `strike_released` with the locked attack
## (family, kind, direction, target position, damage) and the
## combat system resolves hits against the opaque-texel model.
## Presentation likewise only ever hears `animation_requested`
## and the telegraph/flee signals; scenes play clips by name.

signal telegraph_started(brain: EnemyBrain, attack: Dictionary)
signal strike_released(brain: EnemyBrain, attack: Dictionary)
signal animation_requested(clip: String)
signal aggro_gained(brain: EnemyBrain)
signal aggro_lost(brain: EnemyBrain)
signal flee_started(brain: EnemyBrain)
signal flee_arrived(brain: EnemyBrain)
signal summon_requested(brain: EnemyBrain, subject_id: String, count: int)
signal phase_shifted(brain: EnemyBrain, phase_index: int)
signal died(brain: EnemyBrain)
signal despawned(brain: EnemyBrain)

enum State {
	INACTIVE, IDLE, CHASE, HUNT, RETURN,
	TELEGRAPH, RECOVER, FLEE, STAGGERED, DYING, DEAD, GONE,
}

var subject_id: String = ""
var block: BehaviourBlock
var body: EnemyBody
var grid: FloorGrid
var home: Vector2 = Vector2.ZERO
var state: int = State.IDLE
var last_seen: Vector2 = Vector2.ZERO

var _rng: RandomNumberGenerator
var _cooldown: float = 0.0
var _telegraph_timer: float = 0.0
var _attack_primitive: String = ""
var _locked_direction: Vector2 = Vector2.RIGHT
var _locked_target: Vector2 = Vector2.ZERO
var _volley_remaining: int = 0
var _volley_timer: float = 0.0
var _lunging: float = 0.0
var _stagger_timer: float = 0.0
var _death_timer: float = 0.0
var _hunt_searching: bool = false
var _hunt_timer: float = 0.0
var _aggro_latched: bool = false
var _summon_timer: float = 0.0
var _flee_anchor: Vector2 = Vector2.ZERO
var _phases_crossed: Dictionary = {}
var _path: Array[Vector2i] = []
var _path_index: int = 0
var _path_goal: Vector2i = Vector2i(-1, -1)
var _wander_target: Vector2 = Vector2.ZERO
var _wander_pause: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO
var _stuck_window: float = 0.0


func setup(p_block: BehaviourBlock, p_body: EnemyBody, p_grid: FloorGrid,
		rng: RandomNumberGenerator, start: Vector2) -> void:
	block = p_block
	body = p_body
	grid = p_grid
	_rng = rng
	home = start
	_wander_target = start
	_stuck_anchor = start
	for primitive in block.primitives:
		if primitive in ["melee_strike", "lunge", "volley", "cast"]:
			_attack_primitive = primitive
			break
	body.poise_broken.connect(_on_poise_broken)
	body.damaged.connect(_on_damaged)
	body.died.connect(_on_body_died)
	_summon_timer = block.tunable("summon_interval")


## Streaming activation (the ecology's capped rate): an inactive
## brain does not perceive, move, or act until activated.
func activate() -> void:
	if state == State.INACTIVE:
		state = State.IDLE


func is_active() -> bool:
	return state not in [State.INACTIVE, State.DEAD, State.GONE]


func tick(dt: float, target_position: Vector2, target_alive: bool,
		neighbours: Array[EnemyBody] = []) -> void:
	var desired := Vector2.ZERO
	match state:
		State.INACTIVE, State.DEAD, State.GONE:
			body.steering_velocity = Vector2.ZERO
			return
		State.DYING:
			_death_timer -= dt
			if _death_timer <= 0.0:
				state = State.DEAD
				died.emit(self)
				despawned.emit(self)
		State.STAGGERED:
			_stagger_timer -= dt
			if _stagger_timer <= 0.0:
				state = State.IDLE
		State.TELEGRAPH:
			_telegraph_timer -= dt
			if _telegraph_timer <= 0.0:
				_release_strike()
		State.FLEE:
			desired = _steer_toward(_flee_anchor,
					block.tunable("move_speed") * block.tunable("flee_speed_boost"))
			if body.position.distance_to(_flee_anchor) <= 8.0:
				state = State.GONE
				body.steering_velocity = Vector2.ZERO
				flee_arrived.emit(self)
				despawned.emit(self)
				return
		State.RECOVER:
			desired = _recover_tick(dt)
		_:
			desired = _engagement_tick(dt, target_position, target_alive)
	_cooldown = maxf(_cooldown - dt, 0.0)
	if _lunging > 0.0:
		_lunging -= dt
		desired = _locked_direction * block.tunable("move_speed") \
				* block.tunable("lunge_speed_factor")
	body.steering_velocity = desired + _separation(neighbours)
	body.integrate(dt)
	_stuck_check(dt, desired)


## The engagement states (idle / chase / hunt / return) and the
## aggro-hunt-leash contract that moves between them.
func _engagement_tick(dt: float, target_position: Vector2, target_alive: bool) -> Vector2:
	var sees := target_alive and not _aggro_latched \
			and body.position.distance_to(target_position) <= block.tunable("aggro_range") \
			and grid.has_los(body.position, target_position)
	if sees:
		last_seen = target_position
		if state in [State.IDLE, State.RETURN, State.HUNT]:
			if state != State.HUNT:
				aggro_gained.emit(self)
			state = State.CHASE
			_hunt_searching = false
	elif state == State.CHASE:
		state = State.HUNT
		_hunt_searching = false
		_hunt_timer = block.tunable("hunt_duration")
	# The leash: pursuit drops past the leash range from home,
	# line-of-sight or not — the flee-guarantee.
	if state in [State.CHASE, State.HUNT] \
			and body.position.distance_to(home) > block.tunable("leash_range"):
		_drop_aggro()
	match state:
		State.IDLE:
			return _wander_tick(dt)
		State.CHASE:
			return _chase_tick(dt, target_position)
		State.HUNT:
			if _hunt_searching:
				_hunt_timer -= dt
				if _hunt_timer <= 0.0:
					_drop_aggro()
				return Vector2.ZERO
			if body.position.distance_to(last_seen) <= 8.0:
				_hunt_searching = true
				return Vector2.ZERO
			return _steer_toward(last_seen, block.tunable("move_speed"))
		State.RETURN:
			if body.position.distance_to(home) <= 6.0:
				state = State.IDLE
				_aggro_latched = false
				return Vector2.ZERO
			return _steer_toward(home, block.tunable("move_speed"))
	return Vector2.ZERO


func _chase_tick(dt: float, target_position: Vector2) -> Vector2:
	_summon_tick(dt)
	var distance := body.position.distance_to(target_position)
	# Positioning first: a kiting enemy regains its band and a
	# caster closes to cast range before either attacks — an
	# attack only starts from the ground its primitive wants.
	if block.has_primitive("kite"):
		var range := block.tunable("kite_range")
		var band := block.tunable("kite_band")
		if distance < range - band:
			return _steer_toward(body.position + (body.position - target_position),
					block.tunable("move_speed"))
		if distance > range + band:
			return _steer_toward(target_position, block.tunable("move_speed"))
	elif block.has_primitive("hold_and_cast"):
		if distance > block.tunable("cast_range"):
			return _steer_toward(target_position, block.tunable("move_speed"))
	if _cooldown <= 0.0 and _attack_in_range(target_position):
		_begin_telegraph(target_position)
		return Vector2.ZERO
	if block.has_primitive("kite") or block.has_primitive("hold_and_cast"):
		return Vector2.ZERO
	return _steer_toward(target_position, block.tunable("move_speed"))


func _recover_tick(dt: float) -> Vector2:
	if _volley_remaining > 0:
		_volley_timer -= dt
		if _volley_timer <= 0.0:
			_volley_remaining -= 1
			_volley_timer = block.tunable("volley_gap_seconds")
			_emit_strike()
	if _cooldown <= 0.0:
		state = State.CHASE if _has_engagement() else State.IDLE
	return Vector2.ZERO


func _has_engagement() -> bool:
	return body.position.distance_to(last_seen) <= block.tunable("aggro_range") \
			and grid.has_los(body.position, last_seen)


func _attack_in_range(target_position: Vector2) -> bool:
	var distance := body.position.distance_to(target_position)
	match _attack_primitive:
		"melee_strike":
			return distance <= block.tunable("attack_range")
		"lunge":
			return distance <= block.tunable("lunge_range")
		"volley":
			return distance <= block.tunable("attack_range") \
					and grid.has_los(body.position, target_position)
		"cast":
			return distance <= block.tunable("cast_range") \
					and grid.has_los(body.position, target_position)
	return false


## The telegraph law: the wind-up starts, the family's lock is
## taken from this moment, and no strike exists before the
## wind-up has fully run.
func _begin_telegraph(target_position: Vector2) -> void:
	_locked_direction = (target_position - body.position).normalized()
	if _locked_direction == Vector2.ZERO:
		_locked_direction = body.facing
	_locked_target = target_position
	_telegraph_timer = block.windup_seconds
	state = State.TELEGRAPH
	animation_requested.emit(block.telegraph_animation)
	telegraph_started.emit(self, _attack_dict())


func _release_strike() -> void:
	_emit_strike()
	if _attack_primitive == "lunge":
		_lunging = 0.25
	if _attack_primitive == "volley":
		_volley_remaining = int(block.tunable("volley_count")) - 1
		_volley_timer = block.tunable("volley_gap_seconds")
	_cooldown = block.tunable("attack_cooldown")
	state = State.RECOVER


func _emit_strike() -> void:
	strike_released.emit(self, _attack_dict())


func _attack_dict() -> Dictionary:
	var kind := "melee"
	match _attack_primitive:
		"lunge":
			kind = "lunge"
		"volley":
			kind = "projectile"
		"cast":
			kind = "area"
	return {
		"family": block.telegraph_family,
		"kind": kind,
		"direction": _locked_direction,
		"target_position": _locked_target,
		"damage": block.tunable("attack_damage"),
	}


func _drop_aggro() -> void:
	if state in [State.CHASE, State.HUNT]:
		aggro_lost.emit(self)
	state = State.RETURN
	_aggro_latched = true
	_path.clear()
	_path_goal = Vector2i(-1, -1)


## The flee event's runner side: the "!" is the only telegraph
## (the signal is the presentation seam), the boost is the
## block's, and arrival hands over to the ecology, which owns
## what the runner brings back.
func begin_flee(anchor: Vector2) -> void:
	if state in [State.DYING, State.DEAD, State.GONE, State.INACTIVE]:
		return
	_flee_anchor = anchor
	state = State.FLEE
	_volley_remaining = 0
	flee_started.emit(self)


func _on_poise_broken() -> void:
	if state in [State.DYING, State.DEAD, State.GONE, State.INACTIVE, State.FLEE]:
		return
	_volley_remaining = 0
	_lunging = 0.0
	state = State.STAGGERED
	_stagger_timer = block.tunable("stagger_seconds")


func _on_damaged(_amount: float, _source: String) -> void:
	for i in block.phase_thresholds.size():
		if not _phases_crossed.has(i) and body.hp_fraction() <= block.phase_thresholds[i]:
			_phases_crossed[i] = true
			phase_shifted.emit(self, i)


func _on_body_died() -> void:
	if state in [State.DYING, State.DEAD]:
		return
	state = State.DYING
	_death_timer = block.death_animation_seconds
	_volley_remaining = 0
	animation_requested.emit(block.death_animation)


func _summon_tick(dt: float) -> void:
	if not block.has_primitive("summon") or block.summon_subject.is_empty():
		return
	_summon_timer -= dt
	if _summon_timer <= 0.0:
		_summon_timer = block.tunable("summon_interval")
		summon_requested.emit(self, block.summon_subject, int(block.tunable("summon_count")))


func _wander_tick(dt: float) -> Vector2:
	if not block.has_primitive("wander"):
		return Vector2.ZERO
	if _wander_pause > 0.0:
		_wander_pause -= dt
		return Vector2.ZERO
	if body.position.distance_to(_wander_target) <= 6.0:
		_wander_pause = block.tunable("wander_pause_seconds")
		var radius := block.tunable("wander_radius")
		var candidate := home + Vector2(
				_rng.randf_range(-radius, radius), _rng.randf_range(-radius, radius))
		if grid.is_walkable(grid.cell_at(candidate)) \
				and not grid.bfs_path(grid.cell_at(home), grid.cell_at(candidate)).is_empty():
			_wander_target = candidate
		return Vector2.ZERO
	return _steer_toward(_wander_target,
			block.tunable("move_speed") * block.tunable("wander_speed_factor"))


## Steering over the baked floor: straight when the line is
## walkable-clear, otherwise along the BFS path (the movement
## floor the demo proved — clean steering, with repaths on
## goal change and on stuck, below).
func _steer_toward(goal: Vector2, speed: float) -> Vector2:
	if speed <= 0.0:
		return Vector2.ZERO
	var to_goal := goal - body.position
	if to_goal.length() <= 4.0:
		return Vector2.ZERO
	if grid.has_los(body.position, goal):
		_path.clear()
		_path_goal = Vector2i(-1, -1)
		return to_goal.normalized() * speed
	var goal_cell := grid.cell_at(goal)
	if goal_cell != _path_goal or _path.is_empty():
		_path = grid.bfs_path(grid.cell_at(body.position), goal_cell)
		_path_goal = goal_cell
		_path_index = 1
	while _path_index < _path.size() \
			and body.position.distance_to(grid.cell_center(_path[_path_index])) < 8.0:
		_path_index += 1
	if _path_index < _path.size():
		var waypoint := grid.cell_center(_path[_path_index])
		return (waypoint - body.position).normalized() * speed
	return to_goal.normalized() * speed


func _separation(neighbours: Array[EnemyBody]) -> Vector2:
	var push := Vector2.ZERO
	var radius := block.tunable("separation_radius")
	if radius <= 0.0:
		return push
	for other in neighbours:
		if other == body or other.is_dead():
			continue
		var offset := body.position - other.position
		var distance := offset.length()
		if distance > 0.0 and distance < radius:
			push += offset.normalized() * (radius - distance) * 4.0
	return push


## Stuck-handling: an enemy steering hard but barely moving is
## stuck on something — drop the path and let the next tick
## repath, rather than grinding against the wall forever.
func _stuck_check(dt: float, desired: Vector2) -> void:
	if desired == Vector2.ZERO or state in [State.TELEGRAPH, State.STAGGERED]:
		_stuck_anchor = body.position
		_stuck_window = 0.0
		return
	_stuck_window += dt
	if _stuck_window >= 0.5:
		if body.position.distance_to(_stuck_anchor) < 2.0:
			_path.clear()
			_path_goal = Vector2i(-1, -1)
		_stuck_anchor = body.position
		_stuck_window = 0.0

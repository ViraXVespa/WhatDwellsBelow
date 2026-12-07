class_name PlayerCombat
extends RefCounted

## The player combat core (design/systems/combat.md,
## CM-systems-combat): one delver's body and fighting state —
## movement and the dash, the primary/special attack machine,
## mana and cooldowns, the one equipped special and its swap
## rule, Adrenaline Rush, and damage intake from enemy strikes.
##
## The core is a state machine ticked by whoever hosts it (the
## hub practice yard today; a dungeon floor when combat reaches
## one), exactly as the enemy library's brains are ticked by
## their host. It owns no scene and reads no input devices: the
## host translates the Pad facade into the tick's input
## dictionary, so the playtester seam (synthetic events through
## the input service) drives combat identically.
##
## The settled pillars live here as mechanics:
## - **Telegraphs**: player specials wind up before they act
##   (the demo's special windup); enemy telegraphs are the
##   enemy library's law, consumed through `take_strike`.
## - **Hit-stop**: a landed hit freezes the WORLD for the
##   tuning's hit-stop seconds — hosts tick everything else
##   with `world_dt`, which answers 0 while the freeze lasts.
## - **Knockback**: hits move what they land on, player
##   included (a decaying impulse channel, as on enemy bodies).
## - **Adrenaline Rush**, as the demo has it: kills inside the
##   window build to the rush; the rush speeds the delver and
##   stacks a kill-XP multiplier per kill, and times out when
##   the kills stop.
## - **The opaque-texel hit model**: a strike samples points
##   across a target's sprite and asks the target's texel test
##   which are opaque. No opaque sample is a whiff; at least
##   half is a PLANTED hit (full damage and knockback); fewer
##   is GLANCING (half) — planted vs glancing follows from the
##   texels, as the doc settles.
## - **Dash i-frames**: the dash is fully invulnerable for its
##   duration; a strike that lands during it deals nothing.
##
## XP: fighting pays through the progression service's grant
## API — weapon use grants the paired tracks, kills grant the
## kill split (progression.md owns the pairings; this core only
## calls). The venue is the host's: the hub yard is hub venue
## (grants land permanently at once); a dungeon floor will
## construct its core at dungeon venue, where grants sit at
## risk until the run resolves. One flagged reading: an
## OFF-HAND special's use is granted through the main-hand
## type's special pairing — the progression pairing table has
## no off-hand rows, and the off-hand special is the combo's
## special for XP purposes until the table says otherwise.
##
## Death: at 0 HP the core dies and says so once (`died`). At
## hub venue — a practice yard, outside any run — the delver
## then respawns at the yard's spawn point with health and
## mana restored: the practice terms. At dungeon venue the
## core stays dead; the run-end leg's death ending is the
## consumer of `died` there, and wiring it belongs to the
## dungeon combat build, not this one.

signal hit_landed(target_kind: String, damage: float, planted: bool)
signal special_fired(special_id: String)
signal special_refused(reason: String)
signal special_equipped(special_id: String)
signal equip_refused(special_id: String, reason: String)
signal hurt(damage: float)
signal died
signal respawned
signal adrenaline_started
signal adrenaline_ended

const RESULT_HIT := "hit"
const RESULT_MISS := "miss"
const RESULT_IMMUNE := "immune"
const RESULT_DEAD := "dead"

var position: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var spawn_position: Vector2 = Vector2.ZERO
var hp: float = 0.0
var mana: float = 0.0

var _tuning: Dictionary = {}
var _loadout: Dictionary = {}
var _venue: String = "hub"
var _progression: ProgressionService

var _knockback_velocity: Vector2 = Vector2.ZERO
var _dashing: bool = false
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_t: float = 0.0
var _dash_cd: float = 0.0
var _hurt_iframe: float = 0.0
var _hitstop: float = 0.0
var _busy: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _targets: Array[Dictionary] = []
var _cooldowns: Dictionary = {}
var _equipped: String = ""
var _pending: String = ""
var _dead: bool = false
var _respawn_t: float = 0.0
var _clock: float = 0.0
var _kill_times: Array[float] = []
var _rushing: bool = false
var _rush_mult: float = 1.0
var _last_kill_clock: float = -1000.0


func setup(loadout: Dictionary, tuning: Dictionary, venue: String,
		start: Vector2) -> void:
	_loadout = loadout
	_tuning = tuning
	_venue = venue
	position = start
	spawn_position = start
	hp = max_hp()
	mana = mana_max()
	var specials: Array = loadout.get("specials", [])
	if not specials.is_empty():
		_equipped = str(specials[0]["id"])


func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


# --- Tuning and state reads -------------------------------------------

func max_hp() -> float:
	return float(_tuning.get("max_hp", 100.0))


func mana_max() -> float:
	return float(_tuning.get("mana_max", 100.0))


func radius() -> float:
	return float(_tuning.get("radius", 14.0))


func is_dead() -> bool:
	return _dead


func is_dashing() -> bool:
	return _dashing


func hitstop_remaining() -> float:
	return _hitstop


## The delta a host should tick the rest of the world with:
## hit-stop freezes the world, never the delver's own timers.
func world_dt(dt: float) -> float:
	return 0.0 if _hitstop > 0.0 else dt


func main_type() -> String:
	return str(_loadout.get("main_type", ""))


func primary_def() -> Dictionary:
	return _loadout.get("primary", {})


func adrenaline_active() -> bool:
	return _rushing


func adrenaline_multiplier() -> float:
	return _rush_mult if _rushing else 1.0


# --- Targets ------------------------------------------------------------

## Registers an enemy body as a strike target. `hit_test` is
## the body's opaque-texel test (its sprite's, supplied by the
## host) and `target_radius` its sprite's half-extent — the
## bounding circle only decides which strikes are worth
## sampling; the texels decide the hit.
func add_enemy(body: EnemyBody, hit_test: Callable, target_radius: float) -> void:
	_targets.append({"kind": "enemy", "body": body, "hit_test": hit_test,
			"radius": target_radius, "credited": false, "key": body,
			"position": func() -> Vector2: return body.position})


## Registers the training dummy as the strike target. The
## dummy's own `hit_test` is the sampling test — combat
## supplies the real texel test through that seam, as the
## dummy's contract settles — and it is read live off the
## dummy, so the test the host installs is the test that runs.
func set_dummy(dummy: TrainingDummy, target_radius: float) -> void:
	_targets.append({"kind": "dummy", "dummy": dummy,
			"hit_test": Callable(), "radius": target_radius, "credited": false,
			"key": dummy, "position": func() -> Vector2: return dummy.position})


## The texel test a target is sampled with: the dummy's own
## seam for the dummy, the host-supplied sprite test for a body.
func _entry_test(entry: Dictionary) -> Callable:
	if str(entry["kind"]) == "dummy":
		return (entry["dummy"] as TrainingDummy).hit_test
	return entry["hit_test"]


func clear_targets() -> void:
	_targets.clear()
	_projectiles.clear()


# --- The one equipped special -------------------------------------------

func equipped_special() -> String:
	return _equipped


func pending_special() -> String:
	return _pending


func cooldown_remaining(special_id: String) -> float:
	return float(_cooldowns.get(special_id, 0.0))


## The special options this loadout offers, with the state the
## Abilities page renders: source type, mana cost, cooldown
## standing, and which one is equipped or pending.
func special_options() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for entry in _loadout.get("specials", []):
		var option: Dictionary = entry
		options.append({
			"id": str(option["id"]),
			"name_key": str(option["name_key"]),
			"source_type": str(option["source_type"]),
			"mana_cost": float(option["mana_cost"]),
			"cooldown_seconds": float(option["cooldown_seconds"]),
			"cooldown_remaining": cooldown_remaining(str(option["id"])),
			"equipped": str(option["id"]) == _equipped,
			"pending": str(option["id"]) == _pending,
		})
	return options


func _option(special_id: String) -> Dictionary:
	for entry in _loadout.get("specials", []):
		if str(entry["id"]) == special_id:
			return entry
	return {}


## The Abilities page's door (combat.md's settled swap rule):
## exactly one special is equipped; while the EQUIPPED special
## is on cooldown it cannot be swapped out; a different choice
## is only PENDING until the pause menu closes — the swap, and
## its fresh cooldown, land in `note_pause_closed`. Answers a
## status dictionary: equipped / pending / on_cooldown /
## unknown.
func request_equip(special_id: String) -> Dictionary:
	if _option(special_id).is_empty():
		return {"status": "unknown"}
	if special_id == _pending:
		return {"status": "pending"}
	if special_id == _equipped:
		_pending = ""
		return {"status": "equipped"}
	if cooldown_remaining(_equipped) > 0.0:
		equip_refused.emit(special_id, "on_cooldown")
		return {"status": "on_cooldown"}
	_pending = special_id
	return {"status": "pending"}


## Pause has closed: a pending swap lands now, and the newly
## equipped special starts a FRESH cooldown — swapping never
## hands the player a ready special (combat.md).
func note_pause_closed() -> void:
	if _pending == "":
		return
	_equipped = _pending
	_pending = ""
	var option := _option(_equipped)
	if not option.is_empty():
		_cooldowns[_equipped] = float(option["cooldown_seconds"])
	special_equipped.emit(_equipped)


# --- The tick -----------------------------------------------------------

## One tick. `input` is the host's translation of the Pad
## facade: {move, aim, attack_held, special_just, dash_just}.
func tick(dt: float, input: Dictionary) -> void:
	if _dead:
		if _venue == "hub":
			_respawn_t -= dt
			if _respawn_t <= 0.0:
				_respawn()
		return
	_clock += dt
	_hitstop = maxf(_hitstop - dt, 0.0)
	_dash_cd = maxf(_dash_cd - dt, 0.0)
	_hurt_iframe = maxf(_hurt_iframe - dt, 0.0)
	for id in _cooldowns.keys():
		_cooldowns[id] = maxf(float(_cooldowns[id]) - dt, 0.0)
	mana = minf(mana + float(_tuning.get("mana_regen", 0.0)) * dt, mana_max())
	_rush_timeout_check()
	var move: Vector2 = input.get("move", Vector2.ZERO)
	var aim: Vector2 = input.get("aim", Vector2.ZERO)
	if aim != Vector2.ZERO:
		facing = aim.normalized()
	elif move != Vector2.ZERO:
		facing = move.normalized()
	if bool(input.get("dash_just", false)):
		_try_dash(move)
	if _busy.is_empty() and not _dashing:
		if bool(input.get("special_just", false)):
			_try_special()
		elif bool(input.get("attack_held", false)):
			_begin_primary()
	_advance_busy(dt)
	_tick_projectiles(dt)
	_move(dt, move)


func _move(dt: float, move: Vector2) -> void:
	var velocity := Vector2.ZERO
	if _dashing:
		_dash_t -= dt
		velocity = _dash_dir * float(_tuning.get("move_speed", 0.0)) \
				* float(_tuning.get("dash_speed_mult", 1.0))
		if _dash_t <= 0.0:
			_dashing = false
	elif not _busy.is_empty():
		velocity = move * float(_tuning.get("move_speed", 0.0)) \
				* float(_tuning.get("attack_move_mult", 1.0))
	else:
		var speed := float(_tuning.get("move_speed", 0.0))
		if _rushing:
			speed *= float((_tuning["adrenaline"] as Dictionary).get("speed_mult", 1.0))
		velocity = move * speed
	position += (velocity + _knockback_velocity) * dt
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 600.0 * dt)


func _try_dash(move: Vector2) -> void:
	if _dashing or _dash_cd > 0.0:
		return
	_dash_dir = move if move != Vector2.ZERO else facing
	_dashing = true
	_dash_t = float(_tuning.get("dash_duration", 0.0))
	_dash_cd = float(_tuning.get("dash_cooldown", 0.0))


# --- Attacks --------------------------------------------------------------

func _begin_primary() -> void:
	_busy = {"def": primary_def(), "special": false, "phase": "act",
			"t": 0.0, "hit_done": false, "aim": facing}


func _try_special() -> void:
	var option := _option(_equipped)
	if option.is_empty():
		special_refused.emit("none_equipped")
		return
	if cooldown_remaining(_equipped) > 0.0:
		special_refused.emit("cooldown")
		return
	if mana < float(option["mana_cost"]):
		special_refused.emit("mana")
		return
	_busy = {"def": option, "special": true, "phase": "windup",
			"t": 0.0, "hit_done": false, "aim": facing}


func _advance_busy(dt: float) -> void:
	if _busy.is_empty():
		return
	_busy["t"] = float(_busy["t"]) + dt
	var def: Dictionary = _busy["def"]
	var t := float(_busy["t"])
	match str(_busy["phase"]):
		"windup":
			if t >= float(def["windup_seconds"]):
				_release_special(def)
		"act":
			var hit_at := float(def["duration_seconds"]) * float(def["hit_at"])
			if not bool(_busy["hit_done"]) and t >= hit_at:
				_busy["hit_done"] = true
				_strike(def)
				_grant_use(false)
			if t >= float(def["duration_seconds"]):
				_busy = {}
		"lunge":
			var speed := float(_tuning.get("move_speed", 0.0)) * 3.0
			var step := minf(speed * dt, float(_busy["lunge_left"]))
			position += (_busy["aim"] as Vector2) * step
			_busy["lunge_left"] = float(_busy["lunge_left"]) - step
			if float(_busy["lunge_left"]) <= 0.0:
				_strike(def)
				_to_recover(def)
		"recover":
			if t >= float(def["recovery_seconds"]):
				_busy = {}


## The special's acting moment: mana is spent here (the demo
## spends at the act, after the windup), the cooldown starts,
## and the strike resolves by the definition's kind.
func _release_special(def: Dictionary) -> void:
	mana = maxf(mana - float(def["mana_cost"]), 0.0)
	_cooldowns[str(def["id"])] = float(def["cooldown_seconds"])
	special_fired.emit(str(def["id"]))
	_grant_use(true)
	if str(def["kind"]) == "lunge":
		_busy["phase"] = "lunge"
		_busy["t"] = 0.0
		_busy["lunge_left"] = float(def["lunge_distance"])
	else:
		_strike(def)
		_to_recover(def)


func _to_recover(def: Dictionary) -> void:
	_busy["phase"] = "recover"
	_busy["t"] = 0.0
	_busy["def"] = def


func _strike(def: Dictionary) -> void:
	match str(def["kind"]):
		"melee_arc", "lunge":
			_resolve_arc(def, position, (_busy["aim"] as Vector2))
		"area":
			var centre := position + (_busy["aim"] as Vector2) \
					* float(def["target_distance"])
			_resolve_area(def, centre)
		"projectile":
			_spawn_projectiles(def, (_busy["aim"] as Vector2))


## The texel model, shared by arcs and areas: sample points
## across the target's sprite; the opaque count decides whiff,
## glancing, or planted.
func _sample_hit(entry: Dictionary, centre: Vector2) -> Dictionary:
	var target_position: Vector2 = entry["position"].call()
	var radius := float(entry["radius"])
	var toward := centre - target_position
	toward = toward.normalized() if toward != Vector2.ZERO else facing
	var perp := toward.orthogonal()
	var offsets: Array[Vector2] = [Vector2.ZERO, perp * radius * 0.6,
			-perp * radius * 0.6, toward * radius * 0.6, -toward * radius * 0.6]
	var test: Callable = _entry_test(entry)
	var opaque := 0
	var first_point := target_position
	for offset in offsets:
		var point := target_position + offset
		if bool(test.call(point)):
			if opaque == 0:
				first_point = point
			opaque += 1
	return {"opaque": opaque, "samples": offsets.size(), "point": first_point,
			"position": target_position}


func _resolve_arc(def: Dictionary, origin: Vector2, direction: Vector2) -> void:
	var range := float(def["range"])
	var arc := deg_to_rad(float(def["arc_degrees"]))
	for entry in _targets:
		if not _target_live(entry):
			continue
		var target_position: Vector2 = entry["position"].call()
		var to_target := target_position - origin
		if to_target.length() > range + float(entry["radius"]):
			continue
		if arc < TAU - 0.01 and to_target != Vector2.ZERO \
				and absf(direction.angle_to(to_target.normalized())) > arc * 0.5:
			continue
		_apply_sampled_hit(def, entry, origin)


func _resolve_area(def: Dictionary, centre: Vector2) -> void:
	for entry in _targets:
		if not _target_live(entry):
			continue
		var target_position: Vector2 = entry["position"].call()
		if target_position.distance_to(centre) > float(def["radius"]) \
				+ float(entry["radius"]):
			continue
		_apply_sampled_hit(def, entry, centre)


func _apply_sampled_hit(def: Dictionary, entry: Dictionary, centre: Vector2) -> void:
	var sampled := _sample_hit(entry, centre)
	if int(sampled["opaque"]) == 0:
		return
	var planted := int(sampled["opaque"]) * 2 >= int(sampled["samples"])
	var factor := 1.0 if planted else 0.5
	var damage := float(def["damage"]) * factor
	var target_position: Vector2 = sampled["position"]
	var away := (target_position - position).normalized()
	if away == Vector2.ZERO:
		away = facing
	_land_hit(entry, damage, planted, sampled["point"],
			away * float(def["knockback"]) * factor,
			float(def["poise_damage"]) * factor)


func _spawn_projectiles(def: Dictionary, direction: Vector2) -> void:
	var count := int(def["projectile_count"])
	var spread := deg_to_rad(float(def["spread_degrees"]))
	for i in count:
		var offset := 0.0
		if count > 1:
			offset = -spread * 0.5 + spread * float(i) / float(count - 1)
		_projectiles.append({
			"position": position + direction.rotated(offset) * 20.0,
			"direction": direction.rotated(offset),
			"speed": float(def["projectile_speed"]),
			"left": float(def["range"]),
			"damage": float(def["damage"]),
			"poise_damage": float(def["poise_damage"]),
			"knockback": float(def["knockback"]),
			"pierce": bool(def["pierce"]),
			"hit_bodies": [],
		})


func _tick_projectiles(dt: float) -> void:
	var survivors: Array[Dictionary] = []
	for projectile in _projectiles:
		var step := float(projectile["speed"]) * dt
		var direction: Vector2 = projectile["direction"]
		var pos: Vector2 = projectile["position"]
		var spent := false
		var samples := maxi(1, int(ceil(step / 8.0)))
		for s in samples:
			if spent:
				break
			pos += direction * (step / samples)
			for entry in _targets:
				if not _target_live(entry):
					continue
				if (projectile["hit_bodies"] as Array).has(entry["key"]):
					continue
				var target_position: Vector2 = entry["position"].call()
				if pos.distance_to(target_position) > float(entry["radius"]) + 2.0:
					continue
				if not bool(_entry_test(entry).call(pos)):
					continue
				_land_hit(entry, float(projectile["damage"]), true, pos,
						direction * float(projectile["knockback"]),
						float(projectile["poise_damage"]))
				(projectile["hit_bodies"] as Array).append(entry["key"])
				if not bool(projectile["pierce"]):
					spent = true
					break
		projectile["position"] = pos
		projectile["left"] = float(projectile["left"]) - step
		if not spent and float(projectile["left"]) > 0.0:
			survivors.append(projectile)
	_projectiles = survivors


## One hit landing on one target: the dummy counts it through
## its own texel seam; an enemy body takes it through the
## damage path (the one-shot guard hook inside). Either way a
## landed hit buys hit-stop, and an enemy death is credited.
func _land_hit(entry: Dictionary, damage: float, planted: bool, point: Vector2,
		knockback: Vector2, poise_damage: float) -> void:
	if str(entry["kind"]) == "dummy":
		var dummy: TrainingDummy = entry["dummy"]
		if dummy.register_hit(damage, point):
			_hitstop = float(_tuning.get("hitstop_seconds", 0.0))
			hit_landed.emit("dummy", damage, planted)
		return
	var body: EnemyBody = entry["body"]
	body.apply_damage(damage, "player", _attacker_level(), poise_damage, knockback)
	_hitstop = float(_tuning.get("hitstop_seconds", 0.0))
	hit_landed.emit("enemy", damage, planted)
	if body.is_dead() and not bool(entry["credited"]):
		entry["credited"] = true
		_on_kill()


func _target_live(entry: Dictionary) -> bool:
	if str(entry["kind"]) == "dummy":
		return true
	return not (entry["body"] as EnemyBody).is_dead()


func _attacker_level() -> int:
	if _progression == null:
		return 1
	return maxi(1, _progression.combat_level_display())


# --- Damage intake ----------------------------------------------------------

## Resolves one enemy strike against the delver (the enemy
## library's `strike_released` contract: the attack's locks were
## taken at its wind-up, and this resolution uses them as they
## stand). `reach` is the attacker's range for its kind and
## `area_radius` the cast family's blast radius — the block's
## numbers, handed in by the host that owns the block.
## Answers hit / miss / immune / dead.
func take_strike(attacker_position: Vector2, attack: Dictionary,
		reach: float, area_radius: float = 0.0) -> String:
	if _dead:
		return RESULT_DEAD
	if _dashing or _hurt_iframe > 0.0:
		return RESULT_IMMUNE
	var direction: Vector2 = attack.get("direction", Vector2.RIGHT)
	match str(attack.get("kind", "melee")):
		"melee", "lunge":
			var to_player := position - attacker_position
			if to_player.length() > reach + radius():
				return RESULT_MISS
			if to_player != Vector2.ZERO and absf(direction.angle_to(
					to_player.normalized())) > deg_to_rad(65.0):
				return RESULT_MISS
		"projectile":
			var rel := position - attacker_position
			var along := rel.dot(direction)
			if along < 0.0 or along > reach:
				return RESULT_MISS
			if absf(rel.cross(direction)) > radius() + 8.0:
				return RESULT_MISS
		"area":
			var target: Vector2 = attack.get("target_position", attacker_position)
			if position.distance_to(target) > area_radius + radius():
				return RESULT_MISS
		_:
			return RESULT_MISS
	var damage := float(attack.get("damage", 0.0))
	hp = maxf(hp - damage, 0.0)
	_hurt_iframe = float(_tuning.get("hurt_iframe_seconds", 0.0))
	var away := (position - attacker_position).normalized()
	if away == Vector2.ZERO:
		away = -direction
	_knockback_velocity += away * 180.0
	hurt.emit(damage)
	if hp <= 0.0:
		_die()
	return RESULT_HIT


func _die() -> void:
	_dead = true
	_busy = {}
	_projectiles.clear()
	_end_rush()
	died.emit()
	if _venue == "hub":
		_respawn_t = float(_tuning.get("respawn_seconds", 1.2))


func _respawn() -> void:
	_dead = false
	hp = max_hp()
	mana = mana_max()
	position = spawn_position
	_knockback_velocity = Vector2.ZERO
	respawned.emit()


# --- XP and Adrenaline Rush -------------------------------------------------

func _grant_use(special: bool) -> void:
	if _progression == null:
		return
	_progression.grant_weapon_use(main_type(),
			ProgressionService.KIND_SPECIAL if special else ProgressionService.KIND_ATTACK,
			float(_tuning.get("xp_use", 0.0)), _venue)


func _on_kill() -> void:
	var mult := _note_kill()
	if _progression != null:
		_progression.grant_kill(main_type(),
				float(_tuning.get("xp_kill", 0.0)) * mult, _venue)


## The demo's kill-fed rush, as a clock: kills are timestamped
## and pruned past the window; the kill that fills the window
## starts the rush, and kills inside the rush stack its XP
## multiplier. Answers the multiplier this kill's XP is paid at.
func _note_kill() -> float:
	_kill_times.append(_clock)
	_last_kill_clock = _clock
	var rush: Dictionary = _tuning.get("adrenaline", {})
	var window := float(rush.get("window_seconds", 0.0))
	while not _kill_times.is_empty() and _clock - _kill_times[0] > window:
		_kill_times.remove_at(0)
	if _rushing:
		_rush_mult = minf(_rush_mult + float(rush.get("xp_stack", 0.0)),
				float(rush.get("xp_max", 1.0)))
	elif _kill_times.size() >= int(rush.get("kills", 1)):
		_rushing = true
		_rush_mult = minf(1.0 + float(rush.get("xp_stack", 0.0)),
				float(rush.get("xp_max", 1.0)))
		adrenaline_started.emit()
	return _rush_mult if _rushing else 1.0


func _rush_timeout_check() -> void:
	if not _rushing:
		return
	var rush: Dictionary = _tuning.get("adrenaline", {})
	if _clock - _last_kill_clock > float(rush.get("timeout_seconds", 0.0)):
		_end_rush()


func _end_rush() -> void:
	if _rushing:
		adrenaline_ended.emit()
	_rushing = false
	_rush_mult = 1.0
	_kill_times.clear()

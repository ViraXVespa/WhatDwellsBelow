class_name PracticeYard
extends Node2D

## The practice yard: the hub's test dummy unit, as a live
## arena (design/world/hub.md — the test dummy is a carried hub
## unit; design/systems/combat.md, CM-systems-combat).
##
## The yard is the hub-side host of the player combat core: it
## translates the Pad facade into the core's tick input, ticks
## the core and — through the core's `world_dt`, so hit-stop
## freezes them — the dummy and two fixture enemies built from
## the behaviour library (a melee chaser and a kiting archer,
## fixture blocks below). Enemy strikes resolve against the
## core through the library's `strike_released` contract.
##
## Everything here is presentation and hosting: positions the
## core and bodies own are drawn as plain blocks (the real
## sprites are DepthDriver content; the fixture texel masks in
## game/combat/texel_hit.gd are the sprites' stand-ins for the
## hit model). The yard owns no combat state of its own beyond
## the fixture enemies' respawn timers — practice terms: what
## dies in the yard comes back, and so does the delver (the
## core's hub-venue respawn).

const CELL := 32.0
const COLS := 30
const ROWS := 14
const PLAYER_SPAWN := Vector2(96, 224)
const DUMMY_POS := Vector2(620, 224)
const RESPAWN_SECONDS := 3.0

var _flow: FlowService
var _input: InputService
var _grid: FloorGrid
var _disc_image: Image
var _dummy: TrainingDummy
var _enemies: Array[Dictionary] = []
var _hosted_core: PlayerCombat
var _rng: RandomNumberGenerator

var _player_rect: ColorRect
var _dummy_rect: ColorRect


func setup(flow: FlowService, loc: LocService, input: InputService) -> void:
	_flow = flow
	_input = input


func _ready() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 20261207
	var rows: Array = []
	for y in ROWS:
		rows.append(".".repeat(COLS))
	_grid = FloorGrid.from_rows(rows)
	var ground := ColorRect.new()
	ground.color = Color(0.13, 0.12, 0.17)
	ground.size = Vector2(COLS * CELL, ROWS * CELL)
	add_child(ground)
	# The dummy: its fixture silhouette is the sprite the texel
	# model reads, installed through the dummy's own seam.
	_dummy = TrainingDummy.new()
	_dummy.setup(DUMMY_POS, 1000.0)
	_dummy.hit_test = TexelHit.make_test(TexelHit.silhouette_image(),
			Rect2(DUMMY_POS - Vector2(24, 32), Vector2(48, 64)))
	_dummy_rect = _block(Color(0.75, 0.68, 0.45), Vector2(40, 56), DUMMY_POS)
	_spawn_enemy(_chaser_block(), Vector2i(24, 3), Color(0.7, 0.35, 0.3))
	_spawn_enemy(_archer_block(), Vector2i(25, 10), Color(0.35, 0.5, 0.75))
	_player_rect = _block(Color(0.85, 0.85, 0.9), Vector2(26, 26), PLAYER_SPAWN)
	_player_rect.visible = false


func _block(colour: Color, size: Vector2, centre: Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = colour
	rect.size = size
	rect.position = centre - size * 0.5
	add_child(rect)
	return rect


func _chaser_block() -> Dictionary:
	return {
		"role": "bruiser",
		"primitives": ["chase", "melee_strike"],
		"telegraph": {"family": "melee", "windup_seconds": 0.5},
		"tunables": {"max_hp": 40.0, "move_speed": 95.0, "attack_range": 42.0,
				"attack_damage": 7.0, "leash_range": 700.0, "aggro_range": 300.0},
		"death_animation": "death-fixture",
		"death_animation_seconds": 0.4,
	}


func _archer_block() -> Dictionary:
	return {
		"role": "ranged",
		"primitives": ["kite", "volley"],
		"telegraph": {"family": "ranged", "windup_seconds": 0.4},
		"tunables": {"max_hp": 30.0, "move_speed": 75.0, "attack_range": 230.0,
				"attack_damage": 5.0, "kite_range": 175.0, "kite_band": 24.0,
				"volley_count": 3.0, "leash_range": 700.0, "aggro_range": 320.0},
		"death_animation": "death-fixture",
		"death_animation_seconds": 0.4,
	}


func _spawn_enemy(block_data: Dictionary, cell: Vector2i, colour: Color) -> void:
	var entry := {"block_data": block_data, "cell": cell, "colour": colour,
			"brain": null, "body": null, "rect": null, "respawn_t": 0.0}
	_enemies.append(entry)
	_build_enemy(entry)


func _build_enemy(entry: Dictionary) -> void:
	var parsed := BehaviourBlock.parse(entry["block_data"])
	if parsed == null:
		return
	var body := EnemyBody.new()
	body.setup(parsed, _grid.cell_center(entry["cell"]))
	var brain := EnemyBrain.new()
	brain.setup(parsed, body, _grid, _rng, _grid.cell_center(entry["cell"]))
	brain.activate()
	brain.strike_released.connect(_on_enemy_strike)
	brain.despawned.connect(func(_brain: EnemyBrain) -> void:
		entry["respawn_t"] = RESPAWN_SECONDS)
	entry["brain"] = brain
	entry["body"] = body
	if entry["rect"] == null:
		entry["rect"] = _block(entry["colour"], Vector2(30, 30), body.position)
	(entry["rect"] as ColorRect).visible = true
	var core := _core()
	if core != null:
		core.add_enemy(body, _enemy_test(body), 24.0)


## A body's texel test follows the body: the fixture disc
## sprite's rectangle is wherever the body stands this tick.
func _enemy_test(body: EnemyBody) -> Callable:
	if _disc_image == null:
		_disc_image = TexelHit.disc_image()
	return func(point: Vector2) -> bool:
		return TexelHit.make_test(_disc_image,
				Rect2(body.position - Vector2(24, 24), Vector2(48, 48))).call(point)


func _core() -> PlayerCombat:
	if _flow == null or _flow.combat() == null:
		return null
	return _flow.combat().player()


func _on_enemy_strike(brain: EnemyBrain, attack: Dictionary) -> void:
	var core := _core()
	if core == null:
		return
	var reach := brain.block.tunable("attack_range")
	if str(attack["kind"]) == "lunge":
		reach = brain.block.tunable("lunge_range")
	elif str(attack["kind"]) == "area":
		reach = brain.block.tunable("cast_range")
	core.take_strike(brain.body.position, attack, reach, 56.0)


func _process(dt: float) -> void:
	var core := _core()
	if core == null:
		_player_rect.visible = false
		return
	if core != _hosted_core:
		_hosted_core = core
		core.spawn_position = PLAYER_SPAWN
		core.position = PLAYER_SPAWN
		core.set_dummy(_dummy, 30.0)
		for entry in _enemies:
			if entry["body"] != null and not (entry["body"] as EnemyBody).is_dead():
				core.add_enemy(entry["body"], _enemy_test(entry["body"]), 24.0)
	_player_rect.visible = true
	var pad := _input.pad()
	core.tick(dt, {
		"move": pad.move(),
		"aim": pad.aim(),
		"attack_held": pad.held("attack"),
		"special_just": pad.just("special"),
		"dash_just": pad.just("dash"),
		# The yard stands in no Use/Talk context, so a tap swaps.
		"swap_just": pad.swap_just(false),
	})
	var world := core.world_dt(dt)
	_dummy.tick(world)
	for entry in _enemies:
		if float(entry["respawn_t"]) > 0.0:
			entry["respawn_t"] = float(entry["respawn_t"]) - dt
			if float(entry["respawn_t"]) <= 0.0:
				_build_enemy(entry)
			continue
		var brain: EnemyBrain = entry["brain"]
		if brain == null:
			continue
		brain.tick(world, core.position, not core.is_dead())
		var rect := entry["rect"] as ColorRect
		rect.position = (entry["body"] as EnemyBody).position - rect.size * 0.5
		rect.visible = brain.state != EnemyBrain.State.GONE
		rect.modulate = Color(1.6, 1.6, 1.6) if brain.state == EnemyBrain.State.TELEGRAPH \
				else Color.WHITE
	_player_rect.position = core.position - _player_rect.size * 0.5
	_player_rect.modulate = Color(1.5, 1.3, 0.6) if core.adrenaline_active() \
			else (Color(0.6, 0.9, 1.4) if core.is_dashing() else Color.WHITE)
	_player_rect.visible = not core.is_dead()

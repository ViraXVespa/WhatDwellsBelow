extends SceneTree

## Behavioural check for the enemy behaviour primitives library
## (design/systems/enemy-ai.md, CM-systems-enemy-ai).
##
## The Python suite (tests/test_enemy_ai.py) guards the code and
## data shapes structurally; this script proves the contracts:
## the block schema's fail-loud validation, LOS-gated aggro,
## hunt-last-seen, the leash flee-guarantee, the telegraph law
## per family (locks taken at wind-up start, no strike before
## the wind-up runs), kite and hold-and-cast positioning,
## lunge, poise/stagger with boss resistance, the flee event
## (fastest runner, placement law, trap damage not counted —
## the doc's open question, conservative reading), the spawn
## ecology (caps, budgets, safe rooms always enemy-free,
## pressure, the boss-fight seal, pending reinforcements as
## floor state), pack templates, the boss ritual, the death
## sequence, the training dummy's fixture contract, and the
## one-shot guard's pass-through seam.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/enemy_ai_check.gd
##
## Prints "WDB ENEMY CHECK OK" and exits 0 on success; prints
## one FAIL line per failure and exits 1 otherwise. Everything
## here is in-memory — no saves are touched.

var _failures: Array[String] = []
var _grid: FloorGrid
var _rng: RandomNumberGenerator

const ROWS := [
	"##############################",
	"#..........#.........#.......#",
	"#..........#.........#.......#",
	"#..........#....SS...#.......#",
	"#..........#....SS...#.......#",
	"#..........#.........#.......#",
	"#..........HHHHHHHHHH#.......#",
	"#..........#.........#.......#",
	"#..........#.........#.......#",
	"##############################",
	"#HHHHHHHHHHHHHHHHHHHHHHHHHHHH#",
	"##############################",
]


func _init() -> void:
	_grid = FloorGrid.from_rows(ROWS)
	_rng = RandomNumberGenerator.new()
	_rng.seed = 20261207
	_block_schema()
	_los_aggro()
	_hunt_last_seen()
	_leash_guarantee()
	_telegraph_melee_lock()
	_telegraph_cast_lock()
	_volley_pattern()
	_kite_positioning()
	_hold_and_cast()
	_lunge_strike()
	_poise_and_stagger()
	_death_sequence()
	_flee_event()
	_ecology_caps_and_budgets()
	_ecology_pressure_and_boss_seal()
	_pack_templates_shipped_tuning()
	_boss_ritual()
	_training_dummy()
	_one_shot_guard_seam()
	if _failures.is_empty():
		print("WDB ENEMY CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _make_enemy(block_data: Dictionary, cell: Vector2i) -> EnemyBrain:
	var parsed := BehaviourBlock.parse(block_data)
	if parsed == null:
		_failures.append("fixture block failed to parse: %s" % str(block_data.get("role", "?")))
		return null
	var body := EnemyBody.new()
	body.setup(parsed, _grid.cell_center(cell))
	var brain := EnemyBrain.new()
	brain.setup(parsed, body, _grid, _rng, _grid.cell_center(cell))
	return brain


func _tick(brain: EnemyBrain, seconds: float, target: Vector2, target_alive: bool = true) -> void:
	var steps := int(seconds / 0.05)
	for i in steps:
		brain.tick(0.05, target, target_alive)


func _bruiser_block() -> Dictionary:
	return {
		"role": "bruiser",
		"primitives": ["chase", "melee_strike"],
		"telegraph": {"family": "melee", "windup_seconds": 0.5},
		"tunables": {"max_hp": 20.0, "move_speed": 90.0, "attack_range": 40.0,
				"attack_damage": 6.0, "leash_range": 200.0, "aggro_range": 400.0},
		"death_animation": "death-fixture",
		"death_animation_seconds": 0.4,
	}


func _block_schema() -> void:
	var parsed := BehaviourBlock.parse(_bruiser_block())
	_check(parsed != null, "a valid fixture block parses")
	if parsed != null:
		_check(parsed.tunable("leash_range") == 200.0, "a stated tunable is carried")
		_check(parsed.tunable("hunt_duration") == 3.0, "an omitted tunable takes the schema default")
		_check(parsed.telegraph_family == "melee", "the telegraph family is carried")
	var unknown_primitive := _bruiser_block()
	unknown_primitive["primitives"] = ["chase", "teleport"]
	_check(not BehaviourBlock.validate(unknown_primitive).is_empty(),
			"an unknown primitive fails validation")
	_check(BehaviourBlock.parse(unknown_primitive) == null, "an unknown primitive refuses the parse")
	var bad_role := _bruiser_block()
	bad_role["role"] = "summoner"
	_check(not BehaviourBlock.validate(bad_role).is_empty(),
			"a role outside the settled six fails validation (Summoner is not a role)")
	var unknown_tunable := _bruiser_block()
	unknown_tunable["tunables"] = {"speeed": 10.0}
	_check(not BehaviourBlock.validate(unknown_tunable).is_empty(),
			"an unknown tunable fails validation")
	var negative := _bruiser_block()
	negative["tunables"] = {"aggro_range": -5.0}
	_check(not BehaviourBlock.validate(negative).is_empty(),
			"an out-of-range tunable fails validation")
	var no_death := _bruiser_block()
	no_death.erase("death_animation")
	_check(not BehaviourBlock.validate(no_death).is_empty(),
			"a block without its death animation fails validation (required content)")
	var bad_phases := _bruiser_block()
	bad_phases["phase_thresholds"] = [0.3, 0.5]
	_check(not BehaviourBlock.validate(bad_phases).is_empty(),
			"non-descending phase thresholds fail validation")
	var unknown_field := _bruiser_block()
	unknown_field["surprise"] = 1
	_check(not BehaviourBlock.validate(unknown_field).is_empty(),
			"an unknown top-level field fails validation")


func _los_aggro() -> void:
	var brain := _make_enemy(_bruiser_block(), Vector2i(2, 2))
	# Target in range but behind the wall column: no sight, no aggro.
	_tick(brain, 1.0, _grid.cell_center(Vector2i(18, 2)))
	_check(brain.state == EnemyBrain.State.IDLE,
			"aggro is line-of-sight-gated: a target behind a wall never aggros")
	# The same target with clear line-of-sight: aggro.
	_tick(brain, 0.2, _grid.cell_center(Vector2i(8, 2)))
	_check(brain.state != EnemyBrain.State.IDLE,
			"a target in line-of-sight aggros")


func _hunt_last_seen() -> void:
	var block := _bruiser_block()
	block["tunables"]["hunt_duration"] = 1.0
	var brain := _make_enemy(block, Vector2i(2, 7))
	var seen_at := _grid.cell_center(Vector2i(8, 7))
	_tick(brain, 0.3, seen_at)
	_check(brain.state == EnemyBrain.State.CHASE, "the hunt fixture starts engaged")
	# The target vanishes to a far room (no line-of-sight from here).
	var hidden := _grid.cell_center(Vector2i(18, 2))
	_tick(brain, 2.0, hidden)
	_check(brain.last_seen == seen_at, "the brain hunts the last-seen position, recorded exactly")
	_check(brain.body.position.distance_to(seen_at) < 48.0,
			"the hunter goes to the last-seen position")
	_check(brain.body.position.distance_to(hidden) > 200.0,
			"the hunter does not track the target's new position")
	_tick(brain, 1.2, hidden)
	_check(brain.state in [EnemyBrain.State.RETURN, EnemyBrain.State.IDLE],
			"after the hunt duration the enemy gives up and returns")


func _leash_guarantee() -> void:
	# The long straight hall (row 10): line-of-sight is retained
	# for the whole pursuit, which is the contract's hard case —
	# the leash must drop the chase anyway.
	var block := _bruiser_block()
	block["tunables"]["aggro_range"] = 400.0
	var brain := _make_enemy(block, Vector2i(2, 10))
	var target := _grid.cell_center(Vector2i(14, 10))
	var saw_return := false
	var closest := 99999.0
	var max_home_after_drop := 0.0
	for i in 300:
		brain.tick(0.05, target, true)
		closest = minf(closest, brain.body.position.distance_to(target))
		if brain.state == EnemyBrain.State.RETURN:
			saw_return = true
		if saw_return:
			max_home_after_drop = maxf(max_home_after_drop,
					brain.body.position.distance_to(brain.home))
	_check(saw_return, "the leash drops pursuit past the leash range, line-of-sight retained")
	_check(closest > 150.0, "a leashed enemy never reaches the fleeing player (the flee-guarantee)")
	_check(max_home_after_drop <= 215.0,
			"after the drop the enemy stays inside its leash while returning (no yo-yo past the line)")


func _telegraph_melee_lock() -> void:
	var brain := _make_enemy(_bruiser_block(), Vector2i(3, 3))
	var strikes: Array = []
	var telegraphs: Array = []
	brain.strike_released.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: strikes.append(attack))
	brain.telegraph_started.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: telegraphs.append(attack))
	var target := _grid.cell_center(Vector2i(4, 3))
	_tick(brain, 0.1, target)
	_check(telegraphs.size() == 1, "the melee wind-up starts in range")
	_check(strikes.is_empty(), "no strike exists before the wind-up runs (the telegraph law)")
	# The target crosses to the other side mid-wind-up.
	var moved := _grid.cell_center(Vector2i(1, 3))
	_tick(brain, 0.3, moved)
	_check(strikes.is_empty(), "the strike still has not landed mid-wind-up")
	_tick(brain, 0.3, moved)
	_check(strikes.size() == 1, "the strike releases when the wind-up completes")
	if strikes.size() == 1:
		_check(Vector2(strikes[0]["direction"]).x > 0.9,
				"melee direction locks at the start of the wind-up, not at release")


func _telegraph_cast_lock() -> void:
	var block := {
		"role": "mage", "primitives": ["hold_and_cast", "cast"],
		"telegraph": {"family": "cast", "windup_seconds": 0.4},
		"tunables": {"max_hp": 16.0, "move_speed": 70.0, "cast_range": 220.0,
				"attack_damage": 8.0, "aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var brain := _make_enemy(block, Vector2i(3, 3))
	var strikes: Array = []
	brain.strike_released.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: strikes.append(attack))
	var target := _grid.cell_center(Vector2i(7, 3))
	_tick(brain, 0.1, target)
	var moved := _grid.cell_center(Vector2i(3, 7))
	_tick(brain, 0.5, moved)
	_check(strikes.size() == 1, "the cast releases after its wind-up")
	if strikes.size() == 1:
		_check(str(strikes[0]["kind"]) == "area", "a cast strike is an area at a position")
		_check(Vector2(strikes[0]["target_position"]) == target,
				"cast target locks at the start of the telegraph, not at release")


func _volley_pattern() -> void:
	var block := {
		"role": "ranged", "primitives": ["kite", "volley"],
		"telegraph": {"family": "ranged", "windup_seconds": 0.4},
		"tunables": {"max_hp": 14.0, "move_speed": 80.0, "attack_range": 260.0,
				"kite_range": 160.0, "kite_band": 24.0, "volley_count": 3.0,
				"volley_gap_seconds": 0.15, "attack_damage": 4.0, "aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var brain := _make_enemy(block, Vector2i(3, 3))
	var strikes: Array = []
	brain.strike_released.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: strikes.append(attack))
	var target := _grid.cell_center(Vector2i(8, 3))
	_tick(brain, 1.2, target)
	_check(strikes.size() == 3, "a volley releases exactly its counted projectiles")
	if not strikes.is_empty():
		_check(str(strikes[0]["kind"]) == "projectile", "a volley strike is a projectile")
		_check(Vector2(strikes[0]["direction"]).x > 0.9,
				"ranged direction locks on draw (the telegraph's start)")


func _kite_positioning() -> void:
	var block := {
		"role": "ranged", "primitives": ["kite", "volley"],
		"telegraph": {"family": "ranged", "windup_seconds": 0.4},
		"tunables": {"max_hp": 14.0, "move_speed": 120.0, "attack_range": 90.0,
				"kite_range": 160.0, "kite_band": 24.0, "attack_damage": 4.0,
				"aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var brain := _make_enemy(block, Vector2i(5, 3))
	var start_x := brain.body.position.x
	# Target far inside the kite band: the enemy backs away.
	_tick(brain, 1.0, _grid.cell_center(Vector2i(6, 3)))
	_check(brain.body.position.x < start_x - 20.0,
			"a kiting enemy backs away from a target inside its band")
	# Target beyond the band: the enemy closes.
	var brain2 := _make_enemy(block, Vector2i(2, 3))
	var start2 := brain2.body.position.x
	_tick(brain2, 1.0, _grid.cell_center(Vector2i(10, 3)))
	_check(brain2.body.position.x > start2 + 20.0,
			"a kiting enemy closes on a target beyond its band")


func _hold_and_cast() -> void:
	var block := {
		"role": "mage", "primitives": ["hold_and_cast", "cast"],
		"telegraph": {"family": "cast", "windup_seconds": 0.4},
		"tunables": {"max_hp": 16.0, "move_speed": 70.0, "cast_range": 220.0,
				"attack_damage": 8.0, "aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var brain := _make_enemy(block, Vector2i(3, 3))
	var start := brain.body.position
	_tick(brain, 1.0, _grid.cell_center(Vector2i(7, 3)))
	_check(brain.body.position.distance_to(start) < 2.0,
			"a hold-and-cast enemy holds its ground inside cast range")


func _lunge_strike() -> void:
	var block := {
		"role": "bruiser", "primitives": ["chase", "lunge"],
		"telegraph": {"family": "melee", "windup_seconds": 0.3},
		"tunables": {"max_hp": 20.0, "move_speed": 60.0, "lunge_range": 96.0,
				"lunge_speed_factor": 3.0, "attack_damage": 6.0, "aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var brain := _make_enemy(block, Vector2i(2, 3))
	var strikes: Array = []
	brain.strike_released.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: strikes.append(attack))
	var start_x := brain.body.position.x
	_tick(brain, 0.8, _grid.cell_center(Vector2i(5, 3)))
	_check(strikes.size() == 1, "the lunge telegraph resolves into its strike")
	if strikes.size() == 1:
		_check(str(strikes[0]["kind"]) == "lunge", "the strike is a lunge")
	_check(brain.body.position.x > start_x + 15.0,
			"the lunge carries the body toward the locked direction")


func _poise_and_stagger() -> void:
	var block := _bruiser_block()
	block["tunables"]["poise_max"] = 20.0
	block["tunables"]["stagger_seconds"] = 0.8
	var brain := _make_enemy(block, Vector2i(3, 3))
	var strikes: Array = []
	brain.strike_released.connect(func(_b: EnemyBrain, attack: Dictionary) -> void: strikes.append(attack))
	_tick(brain, 0.1, _grid.cell_center(Vector2i(4, 3)))
	_check(brain.state == EnemyBrain.State.TELEGRAPH, "the stagger fixture starts mid-telegraph")
	brain.body.apply_damage(1.0, "player", 1, 25.0)
	_check(brain.state == EnemyBrain.State.STAGGERED,
			"crossing the poise threshold staggers, interrupting the telegraph")
	_tick(brain, 0.6, _grid.cell_center(Vector2i(4, 3)))
	_check(strikes.is_empty(), "a staggered enemy's telegraph never releases")
	_tick(brain, 0.4, _grid.cell_center(Vector2i(4, 3)))
	_check(brain.state != EnemyBrain.State.STAGGERED, "the stagger ends on the block's duration")
	# Boss poise resistance: the same poise damage lands halved.
	var boss_block := _bruiser_block()
	boss_block["role"] = "tank"
	boss_block["tunables"]["poise_max"] = 20.0
	boss_block["tunables"]["poise_resist"] = 0.5
	var boss := _make_enemy(boss_block, Vector2i(6, 3))
	boss.body.apply_damage(1.0, "player", 1, 10.0)
	_check(is_equal_approx(boss.body.poise, 5.0),
			"poise resistance (the per-boss tunable) scales poise damage taken")


func _death_sequence() -> void:
	var brain := _make_enemy(_bruiser_block(), Vector2i(3, 3))
	var events: Array[String] = []
	brain.animation_requested.connect(func(clip: String) -> void: events.append("anim:" + clip))
	brain.died.connect(func(_b: EnemyBrain) -> void: events.append("died"))
	brain.despawned.connect(func(_b: EnemyBrain) -> void: events.append("despawned"))
	brain.body.apply_damage(999.0, "player")
	_check(brain.state == EnemyBrain.State.DYING, "a killed enemy enters the death sequence")
	_check(events.size() == 1 and events[0] == "anim:death-fixture",
			"the authored death animation is requested by name before anything else")
	_tick(brain, 0.3, Vector2.ZERO, false)
	_check(events.size() == 1, "drops wait for the death animation to finish")
	_tick(brain, 0.3, Vector2.ZERO, false)
	_check(events.size() == 3 and events[1] == "died" and events[2] == "despawned",
			"the sequence is animation -> died (drops) -> despawn, in that order")


func _flee_event() -> void:
	var ecology := _fixture_ecology()
	var group := EncounterGroup.new()
	var skirmisher_block := {
		"role": "skirmisher",
		"primitives": ["chase", "melee_strike", "flee_for_reinforcements"],
		"telegraph": {"family": "melee", "windup_seconds": 0.3},
		"tunables": {"max_hp": 20.0, "move_speed": 140.0, "attack_range": 40.0,
				"flee_group_damage_fraction": 0.5, "aggro_range": 400.0},
		"death_animation": "death-fixture", "death_animation_seconds": 0.4,
	}
	var runner := _make_enemy(skirmisher_block, Vector2i(3, 7))
	var bruiser := _make_enemy(_bruiser_block(), Vector2i(4, 7))
	group.register(runner)
	group.register(bruiser)
	var fled: Array = []
	group.flee_triggered.connect(func(r: EnemyBrain) -> void: fled.append(r))
	# Trap damage alone never arms the event (the doc's open
	# question; the conservative reading is pinned here).
	bruiser.body.apply_damage(10.0, "trap")
	_check(fled.is_empty(), "trap damage does not count toward the flee threshold (open question, conservative reading)")
	# Player damage past the group's threshold: the fastest
	# flee-capable member runs.
	bruiser.body.apply_damage(20.0, "player")
	_check(fled.size() == 1 and fled[0] == runner,
			"past the threshold the fastest flee-capable enemy is the runner")
	var reinforcements: Array = []
	runner.flee_arrived.connect(func(_b: EnemyBrain) -> void:
		reinforcements.append_array(ecology.spawn_reinforcements(Vector2i(5, 7))))
	runner.begin_flee(_grid.cell_center(Vector2i(18, 6)))
	_check(runner.state == EnemyBrain.State.FLEE, "the runner flees")
	for i in 200:
		runner.tick(0.05, Vector2.ZERO, false)
		if runner.state == EnemyBrain.State.GONE:
			break
	_check(runner.state == EnemyBrain.State.GONE, "the runner leaves the fight")
	_check(reinforcements.size() == 2, "the runner brings back the tuned reinforcement count")
	for brain in reinforcements:
		var cell := _grid.cell_at(brain.body.position)
		_check(_grid.is_hallway(cell), "reinforcements land in a hallway (the placement law)")
		_check(not _grid.is_safe(cell), "reinforcements never land in a safe room")
		_check(cell.y != 10, "reinforcements never land in a hall cut off by a wall")


func _fixture_ecology(tuning: Dictionary = {}) -> SpawnEcology:
	var full := {
		"caps": {"max_active_enemies": 4, "ambushes_per_floor": 1,
				"pressure_waves_per_floor": 1, "flee_events_per_floor": 2,
				"reinforcements_per_flee": 2, "summons_per_encounter": 2},
		"xp_budget": {"room": 30, "ambush": 100, "pressure": 100},
		"pressure": {"idle_seconds": 5.0, "wave_size": 2},
		"placement": {"spawn_min_distance": 2, "spawn_max_distance": 8,
				"traveller_spacing": 2, "activation_rate_per_second": 100.0},
		"pack_templates": [
			{"id": "pair", "slots": ["bruiser", "bruiser"]},
			{"id": "trio", "slots": ["bruiser", "bruiser", "bruiser"]},
		],
	}
	for key in tuning.keys():
		full[key] = tuning[key]
	var ecology := SpawnEcology.new()
	ecology.setup(full, _grid, _rng)
	ecology.set_floor_pool([
		{"subject_id": "fixture-slime", "role": "bruiser", "block": _bruiser_block()},
		{"subject_id": "fixture-archer", "role": "ranged", "block": {
			"role": "ranged", "primitives": ["kite", "volley"],
			"telegraph": {"family": "ranged", "windup_seconds": 0.4},
			"tunables": {"max_hp": 14.0, "xp_value": 10.0},
			"death_animation": "death-fixture", "death_animation_seconds": 0.4}},
	])
	return ecology


func _ecology_caps_and_budgets() -> void:
	var ecology := _fixture_ecology()
	var pair := ecology.spawn_pack("pair", Vector2i(3, 3))
	_check(pair.size() == 2, "a pack template composes its role slots from the pool")
	_check(ecology.xp_spent("room") == 20, "pack XP counts against the room budget")
	var over_budget := ecology.spawn_pack("pair", Vector2i(5, 3))
	_check(over_budget.is_empty(), "a pack that would overrun the XP budget is refused whole")
	_check(ecology.last_refusal.contains("budget"), "the refusal names the budget in plain words")
	var in_safe := ecology.spawn_pack("pair", Vector2i(16, 3))
	_check(in_safe.is_empty(), "a pack anchored in a safe room is refused")
	_check(ecology.last_refusal.contains("safe room"), "the safe-room refusal is plain")
	# The active cap, isolated from the budget: a roomy budget,
	# a trio placed, and the next pack has nowhere to go.
	var capped := _fixture_ecology({"xp_budget": {"room": 1000, "ambush": 100, "pressure": 100}})
	var trio := capped.spawn_pack("trio", Vector2i(3, 3))
	_check(trio.size() == 3, "the trio composes while budget and cap allow")
	var fourth := capped.spawn_pack("pair", Vector2i(5, 3))
	_check(fourth.is_empty(), "the shared active-enemy cap refuses the next pack")
	_check(capped.last_refusal.contains("cap"), "the cap refusal is plain")
	var ambush_ecology := _fixture_ecology()
	var ambush := ambush_ecology.spawn_ambush(Vector2i(15, 6))
	_check(ambush.size() == 2, "an ambush spawns on a hallway cell")
	var second := ambush_ecology.spawn_ambush(Vector2i(17, 6))
	_check(second.is_empty(), "the per-floor ambush cap is hard")
	var room_ambush := ambush_ecology.spawn_ambush(Vector2i(5, 5))
	_check(room_ambush.is_empty(), "an ambush anchored in a room is refused (hallway cells only)")


func _ecology_pressure_and_boss_seal() -> void:
	var ecology := _fixture_ecology()
	var player := Vector2i(5, 7)
	_check(ecology.update_pressure(player, 4.0, false).is_empty(),
			"no pressure wave before the idle duration")
	_check(ecology.update_pressure(player, 5.0, true).is_empty(),
			"no pressure wave while the player is in a safe room")
	var wave := ecology.update_pressure(player, 6.0, false)
	_check(wave.size() == 2, "an idle player outside a safe room draws a pressure wave")
	for brain in wave:
		var cell := _grid.cell_at(brain.body.position)
		_check(_grid.is_hallway(cell) and cell.y != 10,
				"pressure spawns obey the placement law (connected hallway only)")
	_check(ecology.update_pressure(player, 30.0, false).is_empty(),
			"the per-floor pressure-wave cap is hard")
	ecology.set_boss_fight_active(true)
	_check(ecology.spawn_reinforcements(player).is_empty(),
			"reinforcements never arrive during a boss fight")
	ecology.set_boss_fight_active(false)
	# Pending reinforcements are floor state: owed, carried,
	# fulfilled on resume.
	ecology.owe_reinforcements(1)
	var state := ecology.to_floor_state()
	var resumed := _fixture_ecology()
	resumed.restore_floor_state(state)
	_check(resumed.pending_reinforcements() == 1,
			"pending reinforcements survive the floor-state round-trip (the run save carries them)")
	var fulfilled := resumed.fulfil_pending(player)
	_check(fulfilled.size() == 2 and resumed.pending_reinforcements() == 0,
			"a resumed floor pays its owed reinforcements")


func _pack_templates_shipped_tuning() -> void:
	var game_data := GameDataService.new()
	_check(game_data.problems().is_empty(), "the shipped data layer validates clean")
	var tuning: Dictionary = game_data.get_set("enemy_tuning")
	_check(not tuning.is_empty(), "the shipped enemy_tuning set loads through the data door")
	var ecology := SpawnEcology.new()
	ecology.setup(tuning, _grid, _rng)
	ecology.set_floor_pool([
		{"subject_id": "fixture-archer", "role": "ranged", "block": {
			"role": "ranged", "primitives": ["kite", "volley"],
			"telegraph": {"family": "ranged", "windup_seconds": 0.4},
			"tunables": {"max_hp": 14.0, "xp_value": 10.0},
			"death_animation": "death-fixture", "death_animation_seconds": 0.4}},
	])
	var pair := ecology.spawn_pack("crossfire-pair", Vector2i(3, 3), true)
	_check(pair.size() == 2, "the shipped crossfire-pair template composes two ranged")
	if pair.size() == 2:
		_check(pair[0].state == EnemyBrain.State.INACTIVE,
				"a streamed pack arrives inactive")
		ecology.activation_tick(1.0)
		_check(pair[0].state != EnemyBrain.State.INACTIVE,
				"streaming activation admits the pack at the capped rate")


func _boss_ritual() -> void:
	var ecology := _fixture_ecology()
	var encounter := BossEncounter.new()
	encounter.bind_ecology(ecology)
	var events: Array[String] = []
	encounter.doors_sealed.connect(func() -> void: events.append("doors"))
	encounter.stairs_locked.connect(func() -> void: events.append("locked"))
	encounter.stairs_unlocked.connect(func() -> void: events.append("unlocked"))
	encounter.chest_granted.connect(func() -> void: events.append("chest"))
	_check(encounter.prepare(), "the ritual prepares")
	_check(events.size() == 2 and events[0] == "doors" and events[1] == "locked",
			"PREPARE seals the doors and locks the stairs")
	_check(encounter.stairs_are_locked(), "the stairs stay locked through the fight")
	_check(ecology.spawn_reinforcements(Vector2i(5, 7)).is_empty(),
			"the sealed encounter refuses reinforcements")
	var gate_block := _bruiser_block()
	gate_block["role"] = "mage"
	gate_block["phase_thresholds"] = [0.5]
	gate_block["tunables"]["max_hp"] = 40.0
	var boss := _make_enemy(gate_block, Vector2i(15, 3))
	boss.state = EnemyBrain.State.INACTIVE
	var phases: Array = []
	boss.phase_shifted.connect(func(_b: EnemyBrain, i: int) -> void: phases.append(i))
	_check(encounter.begin_fight(boss), "the fight begins after PREPARE")
	_check(boss.state != EnemyBrain.State.INACTIVE, "the boss arrives live at the fight's start")
	boss.body.apply_damage(25.0, "player")
	_check(phases == [0], "a Gate Master's block data buys exactly one phase shift")
	boss.body.apply_damage(5.0, "player")
	_check(phases == [0], "the phase shift fires once, not per hit below the line")
	boss.body.apply_damage(50.0, "player")
	_tick(boss, 0.6, Vector2.ZERO, false)
	_check(encounter.phase == BossEncounter.Phase.DEFEATED, "the ritual completes on the boss's death")
	_check(events.size() == 4 and events[2] == "unlocked" and events[3] == "chest",
			"defeat unlocks the stairs and grants the chest")
	_check(not encounter.stairs_are_locked(), "the stairs are free once the boss falls")
	# A guardian runs the same ritual with no phases — block
	# data, not a code path.
	var guardian_block := _bruiser_block()
	guardian_block["tunables"]["max_hp"] = 40.0
	var guardian := _make_enemy(guardian_block, Vector2i(15, 3))
	var guardian_phases: Array = []
	guardian.phase_shifted.connect(func(_b: EnemyBrain, i: int) -> void: guardian_phases.append(i))
	guardian.body.apply_damage(25.0, "player")
	_check(guardian_phases.is_empty(), "a guardian (no thresholds in its block) has no phases")


func _training_dummy() -> void:
	var dummy := TrainingDummy.new()
	dummy.setup(Vector2(100, 100), 30.0)
	_check(dummy.register_hit(10.0, Vector2(100, 100)), "a hit on an opaque texel registers")
	var report := dummy.report()
	_check(int(report["hits_taken"]) == 1 and float(report["total_damage"]) == 10.0,
			"the dummy reports hits taken in its terms")
	dummy.hit_test = func(point: Vector2) -> bool: return point.x >= 50.0
	_check(not dummy.register_hit(10.0, Vector2(10, 100)),
			"a point the texel test rejects is not a hit")
	_check(int(dummy.report()["hits_taken"]) == 1, "a rejected hit changes nothing")
	dummy.register_hit(25.0, Vector2(100, 100))
	_check(int(dummy.report()["refills"]) == 1, "at 0 HP the dummy refills instead of despawning")
	_check(is_equal_approx(dummy.hp, 30.0), "the refill is to full")
	dummy.tick(1.0)
	dummy.tick(1.0)
	_check(dummy.position == Vector2(100, 100),
			"the dummy never moves — it takes no knockback and never acts")


func _one_shot_guard_seam() -> void:
	var brain := _make_enemy(_bruiser_block(), Vector2i(3, 3))
	var dealt := brain.body.apply_damage(7.0, "player", 5, 0.0)
	_check(is_equal_approx(dealt, 7.0),
			"the one-shot guard hook currently passes damage through (its math is deferred, by design)")
	_check(is_equal_approx(brain.body.hp, 13.0), "the guarded damage is what the body took")

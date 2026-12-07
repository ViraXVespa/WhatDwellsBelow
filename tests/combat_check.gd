extends SceneTree

## Behavioural check for player combat (design/systems/combat.md,
## CM-systems-combat).
##
## The Python suite (tests/test_combat.py) guards the code and
## data shapes structurally; this script proves the contracts:
## the primary costs no mana and the special spends its own;
## the special refuses at insufficient mana and on cooldown;
## the equipped-special swap rule (refused while the equipped
## special is on cooldown; a pending swap lands at pause close
## with a FRESH full cooldown); dash i-frames (a strike landing
## mid-dash deals nothing, the same strike standing lands);
## hit-stop (the world delta reads 0 while the freeze lasts)
## and knockback on a real enemy body; the XP pairings probed
## on a real progression service (greatstaff primary → Strength
## + Greatstaff, special → Magic + Greatstaff, a kill →
## Hitpoints + Defense on top); the opaque-texel model against
## the training dummy (a strike whose samples are all
## transparent registers nothing, a glancing strike registers
## at half, a planted strike at full); and the death path —
## hub venue respawns at the yard's terms, dungeon venue stays
## dead for the run-end leg.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/combat_check.gd
##
## Prints "WDB COMBAT CHECK OK" and exits 0 on success; prints
## one FAIL line per failure and exits 1 otherwise. Saves are
## touched only under the check's own user:// root.

var _failures: Array[String] = []
var _game_data: GameDataService
var _grid: FloorGrid
var _rng: RandomNumberGenerator

const IDLE := {"move": Vector2.ZERO, "aim": Vector2.RIGHT}


func _init() -> void:
	_game_data = GameDataService.new()
	_grid = FloorGrid.from_rows(["..........", "..........", ".........."])
	_rng = RandomNumberGenerator.new()
	_rng.seed = 20261207
	_primary_free_special_costs()
	_special_refusals()
	_swap_rules()
	_dash_iframes()
	_hitstop_and_knockback()
	_xp_pairings()
	_texel_model()
	_death_paths()
	if _failures.is_empty():
		print("WDB COMBAT CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _make_core(configuration_id: String,
		progression: ProgressionService = null) -> PlayerCombat:
	var service := CombatService.new()
	service.bind(_game_data)
	if not service.open_character("check-delver",
			{"starting_configuration": configuration_id}, progression):
		_failures.append("combat would not open for %s" % configuration_id)
		return null
	return service.player()


func _tick(core: PlayerCombat, seconds: float, input: Dictionary = IDLE) -> void:
	var steps := int(round(seconds / 0.05))
	for i in steps:
		core.tick(0.05, input)


func _dummy_at(pos: Vector2, test: Callable) -> TrainingDummy:
	var dummy := TrainingDummy.new()
	dummy.setup(pos, 100000.0)
	dummy.hit_test = test
	return dummy


func _admit_all() -> Callable:
	return func(_point: Vector2) -> bool: return true


func _bruiser_body(pos: Vector2, hp: float) -> EnemyBody:
	var parsed := BehaviourBlock.parse({
		"role": "bruiser",
		"primitives": ["chase", "melee_strike"],
		"telegraph": {"family": "melee", "windup_seconds": 0.5},
		"tunables": {"max_hp": hp, "move_speed": 90.0, "attack_range": 40.0,
				"attack_damage": 6.0, "leash_range": 200.0, "aggro_range": 400.0},
		"death_animation": "death-fixture",
		"death_animation_seconds": 0.4,
	})
	var body := EnemyBody.new()
	body.setup(parsed, pos)
	return body


# --- Cases ---------------------------------------------------------------

## The primary is free; the special spends its mana and starts
## its cooldown.
func _primary_free_special_costs() -> void:
	var core := _make_core("greatstaff")
	var dummy := _dummy_at(Vector2(60, 0), _admit_all())
	core.set_dummy(dummy, 30.0)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(core, 0.45)
	_check(int(dummy.report()["hits_taken"]) == 1,
			"primary: the strike did not land on the dummy")
	_check(absf(core.mana - core.mana_max()) < 0.001,
			"primary: a primary attack cost mana")
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_tick(core, 0.3)
	_check(absf(core.mana - (core.mana_max() - 20.0)) < 0.6,
			"special: the equipped special did not spend its mana")
	_check(core.cooldown_remaining(core.equipped_special()) > 0.0,
			"special: firing did not start the cooldown")


## The special refuses at insufficient mana (nothing spent, no
## cooldown started) and while its cooldown runs.
func _special_refusals() -> void:
	var core := _make_core("sword-and-shield")
	var refused: Array[String] = []
	core.special_refused.connect(func(reason: String) -> void: refused.append(reason))
	core.mana = 10.0
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_tick(core, 0.4)
	_check(refused.has("mana"), "refusal: low mana did not refuse the special")
	_check(absf(core.mana - 10.0) < 1.5,
			"refusal: a refused special spent mana")
	_check(core.cooldown_remaining(core.equipped_special()) == 0.0,
			"refusal: a refused special started a cooldown")
	core.mana = core.mana_max()
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	# Windup, the lunge itself, and recovery all run out; the
	# 1.5 s cooldown is still standing when the re-press comes.
	_tick(core, 0.9)
	refused.clear()
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_check(refused.has("cooldown"),
			"refusal: the special fired again during its cooldown")


## The swap rule: while the equipped special is on cooldown it
## cannot be swapped out; off cooldown the choice is pending
## only, and pause closing lands it with a fresh full cooldown.
func _swap_rules() -> void:
	var core := _make_core("great-axe")
	_check(core.equipped_special() == "slam",
			"swap: the loadout did not open on its first special")
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_tick(core, 0.3)
	var answer := core.request_equip("whirlwind")
	_check(str(answer["status"]) == "on_cooldown",
			"swap: swapping during the equipped cooldown was not refused")
	_tick(core, 1.6)
	answer = core.request_equip("whirlwind")
	_check(str(answer["status"]) == "pending",
			"swap: an off-cooldown choice did not go pending")
	_check(core.equipped_special() == "slam",
			"swap: the pending choice equipped before pause closed")
	core.note_pause_closed()
	_check(core.equipped_special() == "whirlwind",
			"swap: pause closing did not land the pending swap")
	_check(core.cooldown_remaining("whirlwind") > 1.4,
			"swap: the swapped-in special did not start a fresh full cooldown")


## Dash i-frames: the same strike that lands on a standing
## delver deals nothing mid-dash.
func _dash_iframes() -> void:
	var core := _make_core("sword-and-shield")
	var strike := {"family": "melee", "kind": "melee",
			"direction": Vector2.RIGHT, "target_position": Vector2.ZERO,
			"damage": 10.0}
	var attacker := core.position + Vector2(-40, 0)
	_check(core.take_strike(attacker, strike, 42.0) == PlayerCombat.RESULT_HIT,
			"dash: a standing delver was not hit by an in-range strike")
	_check(absf(core.hp - (core.max_hp() - 10.0)) < 0.001,
			"dash: the standing strike dealt the wrong damage")
	_tick(core, 0.5)
	_tick(core, 0.05, {"move": Vector2.RIGHT, "aim": Vector2.RIGHT,
			"dash_just": true})
	_check(core.is_dashing(), "dash: the dash did not start")
	attacker = core.position + Vector2(-40, 0)
	_check(core.take_strike(attacker, strike, 42.0) == PlayerCombat.RESULT_IMMUNE,
			"dash: a strike landing mid-dash was not ignored")
	_check(absf(core.hp - (core.max_hp() - 10.0)) < 0.001,
			"dash: the mid-dash strike dealt damage")


## Hit-stop freezes the world delta; knockback moves a real
## enemy body.
func _hitstop_and_knockback() -> void:
	var core := _make_core("sword-and-shield")
	var body := _bruiser_body(Vector2(50, 0), 500.0)
	core.add_enemy(body, _admit_all(), 24.0)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	# Land exactly on the strike's tick, so the freeze is fresh.
	_tick(core, 0.15)
	_check(core.hitstop_remaining() > 0.0,
			"hit-stop: a landed hit did not start the freeze")
	_check(core.world_dt(0.05) == 0.0,
			"hit-stop: the world delta was not frozen during hit-stop")
	_check(body.knockback_velocity.length() > 0.0,
			"knockback: the struck body took no knockback velocity")
	var before := body.position
	body.integrate(0.1)
	_check(body.position.x > before.x,
			"knockback: the struck body did not move")


## The XP pairings, probed on a real progression service over
## a smoke save: greatstaff primary → Strength + Greatstaff;
## special → Magic + Greatstaff; a kill → the paired split at
## the kill amount plus Hitpoints and Defense. Hub venue lands
## permanently at once.
func _xp_pairings() -> void:
	var root_path := "user://combat_check"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(LocService.new())
	save.register_core_stores()
	save.save_store("character", {"id": "check-delver", "name": "Check",
			"starting_configuration": "greatstaff", "customization": {},
			"created_with_version": ""}, "check-delver")
	var prog := ProgressionService.new()
	prog.bind(save, _game_data)
	_check(prog.open_character("check-delver"), "xp: progression would not open")
	var core := _make_core("greatstaff", prog)
	var dummy := _dummy_at(Vector2(60, 0), _admit_all())
	core.set_dummy(dummy, 30.0)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(core, 0.45)
	_check(absf(prog.permanent_xp("strength") - 2.0) < 0.001,
			"xp: the greatstaff primary did not feed Strength")
	_check(absf(prog.permanent_xp("greatstaff") - 2.0) < 0.001,
			"xp: the greatstaff primary did not feed Greatstaff")
	_check(absf(prog.permanent_xp("magic")) < 0.001,
			"xp: the greatstaff primary fed Magic")
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_tick(core, 0.35)
	_check(absf(prog.permanent_xp("magic") - 2.0) < 0.001,
			"xp: the greatstaff special did not feed Magic")
	_check(absf(prog.permanent_xp("greatstaff") - 4.0) < 0.001,
			"xp: the greatstaff special did not feed Greatstaff")
	# The kill: a fresh core against a 5 HP body, so the deltas
	# around the killing blow are the kill's own.
	var killer := _make_core("greatstaff", prog)
	var body := _bruiser_body(Vector2(50, 0), 5.0)
	killer.add_enemy(body, _admit_all(), 24.0)
	var before := {"greatstaff": prog.permanent_xp("greatstaff"),
			"strength": prog.permanent_xp("strength"),
			"hitpoints": prog.permanent_xp("hitpoints"),
			"defense": prog.permanent_xp("defense")}
	_tick(killer, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(killer, 0.45)
	_check(body.is_dead(), "xp: the fixture enemy did not die")
	_check(absf(prog.permanent_xp("greatstaff") - before["greatstaff"] - 24.0) < 0.001,
			"xp: the kill did not pay Greatstaff (use 2 + kill 22)")
	_check(absf(prog.permanent_xp("strength") - before["strength"] - 24.0) < 0.001,
			"xp: the kill did not pay the attack partner")
	_check(absf(prog.permanent_xp("hitpoints") - before["hitpoints"] - 11.0) < 0.001,
			"xp: the kill did not pay Hitpoints")
	_check(absf(prog.permanent_xp("defense") - before["defense"] - 11.0) < 0.001,
			"xp: the kill did not pay Defense")


## The opaque-texel model against the dummy: samples decide.
## A corner-only sprite is never sampled at its one opaque
## texel — a whiff. A left-half sprite takes a glancing hit at
## half damage. An open sprite takes the planted full hit.
func _texel_model() -> void:
	var core := _make_core("sword-and-shield")
	var corner := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	corner.fill(Color(0, 0, 0, 0))
	corner.set_pixel(0, 0, Color(1, 1, 1, 1))
	var dummy := TrainingDummy.new()
	dummy.setup(Vector2(60, 0), 100000.0)
	dummy.hit_test = TexelHit.make_test(corner,
			Rect2(Vector2(28, -32), Vector2(64, 64)))
	core.set_dummy(dummy, 30.0)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(core, 0.45)
	_check(int(dummy.report()["hits_taken"]) == 0,
			"texel: a strike over transparent texels registered a hit")
	var half := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	half.fill(Color(0, 0, 0, 0))
	for y in 8:
		for x in 4:
			half.set_pixel(x, y, Color(1, 1, 1, 1))
	dummy.hit_test = TexelHit.make_test(half,
			Rect2(Vector2(28, -32), Vector2(64, 64)))
	_tick(core, 0.5)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(core, 0.45)
	_check(int(dummy.report()["hits_taken"]) == 1,
			"texel: a glancing strike did not register")
	_check(absf(float(dummy.report()["total_damage"]) - 5.5) < 0.001,
			"texel: the glancing strike did not land at half damage")
	dummy.hit_test = _admit_all()
	_tick(core, 0.5)
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	_tick(core, 0.45)
	_check(int(dummy.report()["hits_taken"]) == 2,
			"texel: a planted strike did not register")
	_check(absf(float(dummy.report()["total_damage"]) - 16.5) < 0.001,
			"texel: the planted strike did not land at full damage")


## Death: at hub venue the delver respawns whole at the spawn
## point; at dungeon venue the core stays dead — the run-end
## leg's death ending is that path's consumer.
func _death_paths() -> void:
	var core := _make_core("sword-and-shield")
	core.hp = 10.0
	var died_seen: Array[bool] = [false]
	core.died.connect(func() -> void: died_seen[0] = true)
	var strike := {"family": "melee", "kind": "melee",
			"direction": Vector2.RIGHT, "target_position": Vector2.ZERO,
			"damage": 25.0}
	_check(core.take_strike(core.position + Vector2(-40, 0), strike, 42.0)
			== PlayerCombat.RESULT_HIT, "death: the lethal strike did not land")
	_check(core.is_dead() and died_seen[0], "death: the core did not die")
	_tick(core, 1.6)
	_check(not core.is_dead(), "death: hub practice did not respawn the delver")
	_check(absf(core.hp - core.max_hp()) < 0.001
			and absf(core.mana - core.mana_max()) < 0.001,
			"death: the respawn did not restore health and mana")
	_check(core.position == core.spawn_position,
			"death: the respawn did not return to the spawn point")
	# Dungeon venue: no respawn — the core waits for the leg.
	var problems: Array[String] = []
	var configuration: Dictionary = {}
	for entry in _game_data.get_set("starting_configurations").get("configurations", []):
		if str(entry.get("id", "")) == "sword-and-shield":
			configuration = entry
	var loadout := WeaponAttacks.build_loadout(
			_game_data.get_set("combat").get("weapons", {}), configuration, problems)
	var dungeon_core := PlayerCombat.new()
	dungeon_core.setup(loadout, _game_data.get_set("combat").get("player", {}),
			ProgressionService.VENUE_DUNGEON, Vector2.ZERO)
	dungeon_core.hp = 5.0
	dungeon_core.take_strike(dungeon_core.position + Vector2(-40, 0), strike, 42.0)
	_check(dungeon_core.is_dead(), "death: the dungeon core did not die")
	_tick(dungeon_core, 3.0)
	_check(dungeon_core.is_dead(),
			"death: the dungeon core respawned instead of awaiting the run-end leg")


func _wipe(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(root_path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(root_path.path_join(name))
	DirAccess.remove_absolute(root_path)

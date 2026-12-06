extends Object

const CliArgs := preload("res://scripts/app/cli_args.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")
const Dbg := preload("res://scripts/app/dbg.gd")
const AppFlow := preload("res://scripts/app/app_flow.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")

static var _dungeon_packed: PackedScene = null

static func ensure_dungeon_packed(host: Node) -> PackedScene:
	if _dungeon_packed != null:
		return _dungeon_packed
	var packed: Resource = ResourceLoader.load(str(AppFlow.DUNGEON_SCENE))
	if packed is PackedScene:
		_dungeon_packed = packed as PackedScene
	return _dungeon_packed

static func begin_run(host: Node) -> void:
	Dbg.lt_dmark("begin_run")
	host.floor_n = maxi(1, host.prog.start_floor)
	host.run_seed = randi()
	if host.run_seed == 0:
		host.run_seed = 1
	var fixed: int = CliArgs.int_arg("--wdb-seed", 0)
	if fixed > 0:
		host.run_seed = fixed
		seed(fixed)
	host.boss_dead = false
	host.saw_stairs = false
	host.boss_low = false
	host.run_xp = 0.0
	end_adrenaline(host)
	host.kill_times.clear()
	host.last_style = "str"
	host.floors_since_named = 0
	host.shrine_t = 0.0
	host.extracted = false
	host.run_hp = -1.0
	host.clerk_t = -1.0
	host.mine_hits_landed = 0
	host.mine_success = 0
	host.wood_hits_landed = 0
	host.wood_success = 0
	host.shop_buys = 0
	host.shop_spent = 0
	host.ui_open = false
	host.prog.begin_run_loadout()
	if not host.prog.quest_active.is_empty():
		host.prog.quest_delved = true
	host.weapon = str(host.prog.slots.weapon.get("weapon", "great_axe")) if not host.prog.slots.weapon.is_empty() else "great_axe"
	if host.playtest == null or not bool(host.playtest.get("live_running")):
		host.tel.reset("human", false)
	host.go_dungeon()

static func go_dungeon(host: Node) -> void:
	Dbg.lt_dmark("go_dungeon")
	host.in_dungeon = true
	host.interact_prompt = ""
	host.get_tree().paused = false
	if host.playtest == null or not bool(host.playtest.get("live_running")):
		Engine.time_scale = 1.0
	if host.music and host.music.has_method("play_dungeon") and str(host.music.get("kind")) != "dungeon":
		host.music.play_dungeon()
	Dbg.lt_dmark("dungeon_music")
	var packed: PackedScene = ensure_dungeon_packed(host)
	Dbg.lt_dmark("dungeon_packed")
	AppFlow.Leg.change_scene(host, packed, AppFlow.DUNGEON_SCENE)

static func next_floor(host: Node) -> void:
	var p := host.get_tree().get_first_node_in_group("player")
	if p:
		host.run_hp = float(p.get("hp"))
	host.floor_n += 1
	host.prog.deepest = maxi(host.prog.deepest, host.floor_n)
	host.boss_dead = false
	host.interact_prompt = ""
	host.shrine_t = 0.0
	host.ui_open = false
	host.go_dungeon()

static func notify_boss_dead(host: Node) -> void:
	host.boss_dead = true
	var s := Touch.scene_host()
	if s and s.has_method("_on_boss_dead"):
		s._on_boss_dead()

static func end_run(host: Node, cond: String, killer := "") -> void:
	Touch.clear_world()
	if host.recap and bool(host.recap.get("open")):
		return
	if not host.in_dungeon:
		host.toast(LocS.translate("app_run.already_on_the_surface"))
		return
	if host.playtest and bool(host.playtest.get("live_running")):
		host.finish_end(cond, killer)
		return
	var p := host.get_tree().get_first_node_in_group("player")
	if p and p.has_method("play_exit") and not bool(p.get("exiting")):
		p.play_exit(cond, killer)
		return
	host.finish_end(cond, killer)

static func _spool_human(tel: Object) -> void:
	# Through the Dbg shim: null in a release build or with scripts/debug removed.
	if OS.has_feature("web"):
		return
	var db: GDScript = Dbg.script("playtest_db")
	if db:
		db.call("append_finish", tel, "", false)

static func finish_end(host: Node, cond: String, killer := "") -> void:
	Touch.clear_world()
	if host.recap and bool(host.recap.get("open")):
		return
	if cond == "dispel":
		host.sfx("thud")
	elif cond == "death":
		host.sfx("hurk")
	if host.tel:
		host.tel.note_end(cond, killer)
		if not bool(host.tel.playtest):
			_spool_human(host.tel)
	host.get_tree().paused = false
	if host.recap and host.recap.has_method("play"):
		host.recap.play(cond)
	else:
		host.go_camp()

## Drop kills older than the adrenaline window.
static func _prune_kill_times(host: Node) -> void:
	while host.kill_times.size() > 0 and host.clock - host.kill_times[0] > host.bal.adrenaline_window:
		host.kill_times.remove_at(0)

## Weapon skill XP for a kill: the weapon's skill plus its style skill.
static func _kill_weapon_xp(host: Node, half: float) -> void:
	if host.weapon == "staff":
		host.prog.add_run_xp("staff", half)
		host.prog.add_run_xp(host.last_style if host.last_style == "mag" else "str", half)
	elif host.weapon == "longbow":
		host.prog.add_run_xp("bow", half)
		host.prog.add_run_xp("rng", half)
	else:
		host.prog.add_run_xp("axe", half)
		host.prog.add_run_xp("str", half)

static func on_kill(host: Node) -> void:
	host.last_kill = host.clock
	host.kill_times.append(host.clock)
	_prune_kill_times(host)
	if host.adrenaline:
		host.adrenaline_xp = minf(host.adrenaline_xp + host.bal.adrenaline_xp_stack, host.bal.adrenaline_xp_max)
	elif host.kill_times.size() >= int(host.bal.adrenaline_kills):
		start_adrenaline(host)
	var mult: float = host.adrenaline_xp if host.adrenaline else 1.0
	host.run_xp += host.bal.xp_per_kill * mult
	# Skill XP is scaled once, in Progress.add_run_xp.
	if host.prog:
		var half: float = host.bal.xp_per_kill * 0.5
		_kill_weapon_xp(host, half)
		host.prog.add_run_xp("hp", host.bal.xp_kill_hp)
		host.prog.add_run_xp("def", host.bal.xp_kill_def)
	if host.tel:
		host.tel.note_kill()

static func start_adrenaline(host: Node) -> void:
	host.adrenaline = true
	host.adrenaline_xp = minf(1.0 + host.bal.adrenaline_xp_stack, host.bal.adrenaline_xp_max)
	if host.tel:
		host.tel.note_adrenaline()
	host.sfx("warcry")
	if host.sfx_node and host.sfx_node.has_method("set_adrenaline"):
		host.sfx_node.set_adrenaline(true)

static func end_adrenaline(host: Node) -> void:
	host.adrenaline = false
	host.adrenaline_xp = 1.0
	if host.sfx_node and host.sfx_node.has_method("set_adrenaline"):
		host.sfx_node.set_adrenaline(false)

static func spawn_floor_item(host: Node, it: Dictionary, pos := Vector3.INF) -> void:
	if it.is_empty():
		return
	var at := pos
	if not at.is_finite():
		var p := host.get_tree().get_first_node_in_group("player")
		if p is Node3D:
			at = (p as Node3D).global_position + Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
		else:
			at = Vector3.ZERO
	var PickupS := load("res://scripts/world/pickup.gd")
	PickupS.drop_item(it, at)

static func tick(host: Node, delta: float) -> void:
	if host.toast_t > 0.0:
		host.toast_t = maxf(0.0, host.toast_t - delta)
	# App runs while the tree is paused (menus): play timers (shrine, food, adrenaline, telemetry) wait.
	if not host.get_tree().paused:
		tick_play(host, delta)
	debug_sequence(host, delta)

## Fighting right now: mid-attack or locked on, or any enemy flagged as fighting.
static func _tel_fighting(host: Node) -> bool:
	var p := host.get_tree().get_first_node_in_group("player")
	var fighting := false
	if p:
		var atk_state: Variant = p.get("atk_state")
		fighting = (atk_state != null and int(atk_state) != 0) or p.get("lock_target") != null
	# State/death setters and tree exit maintain this aggregate without a group scan.
	return fighting or bool(host.get_meta("enemy_fighting", false))

static func tick_play(host: Node, delta: float) -> void:
	host.clock += delta
	if host.shrine_t > 0.0:
		host.shrine_t = maxf(0.0, host.shrine_t - delta)
	if host.tel and host.in_dungeon:
		host.tel.tick(delta, _tel_fighting(host))
	if host.prog:
		host.prog.tick_food(delta)
	if host.adrenaline and host.clock - host.last_kill > host.bal.adrenaline_timeout:
		end_adrenaline(host)

## The debug-menu shoulder sequence: both triggers down, then both up, twice.
static func _seq_tick(host: Node, delta: float) -> void:
	if host._seq == 2 or host._seq == 3:
		host._seq_timer -= delta
		if host._seq_timer <= 0.0:
			host._seq = 0

static func _seq_open_debug(host: Node) -> void:
	if host.has_method("ensure_debug"):
		host.ensure_debug()
	if host.debug and host.debug.has_method("toggle"):
		host.debug.toggle()

static func _seq_step(host: Node, down: bool, up: bool) -> void:
	if host._seq == 0 and down:
		host._seq = 1
		host._seq_down = true
	elif host._seq == 1 and up:
		host._seq = 2
		host._seq_timer = 1.5
	elif host._seq == 2 and down:
		host._seq = 3
		host._seq_timer = 1.5
	elif host._seq == 3 and up:
		host._seq = 0
		_seq_open_debug(host)

static func debug_sequence(host: Node, delta: float) -> void:
	_seq_tick(host, delta)
	_seq_step(host, shoulders_down(), shoulders_up())

static func shoulders_down() -> bool:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return false
	var d: int = pads[0]
	return (
		Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > 0.55
		and Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.55
		and Input.is_joy_button_pressed(d, JOY_BUTTON_LEFT_SHOULDER)
		and Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_SHOULDER)
	)

static func note_enemy_fighting(enemy: Node, on: bool) -> void:
	var fighters: Dictionary = App.get_meta("enemy_fighters", {})
	var id: int = enemy.get_instance_id()
	if on:
		fighters[id] = true
	else:
		fighters.erase(id)
	App.set_meta("enemy_fighters", fighters)
	App.set_meta("enemy_fighting", not fighters.is_empty())

static func shoulders_up() -> bool:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return true
	var d: int = pads[0]
	return (
		Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) < 0.25
		and Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) < 0.25
		and not Input.is_joy_button_pressed(d, JOY_BUTTON_LEFT_SHOULDER)
		and not Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_SHOULDER)
	)

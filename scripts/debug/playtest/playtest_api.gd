extends Node

## State, public API, and live driver. playtest.gd extends this.

const Store := preload("res://scripts/data/save_store.gd")
const Kit := preload("res://scripts/data/gear_rules/rules_kit.gd")
const PlaytestAI := preload("res://scripts/debug/playtest_ai.gd")
const PlaytestGoals := preload("res://scripts/debug/playtest_goals.gd")
const PlaytestSim := preload("res://scripts/debug/playtest/sim.gd")
const PlaytestLog := preload("res://scripts/debug/playtest_log.gd")
const PtGate := preload("res://scripts/debug/playtest/pt_gate.gd")
const Campaign := preload("res://scripts/debug/playtest/campaign_run.gd")
const LiveSmoke := preload("res://scripts/debug/playtest/live_smoke.gd")
const HitchLog := preload("res://scripts/debug/hitch_log.gd")
const CliArgs := preload("res://scripts/app/cli_args.gd")
const HumanLog := preload("res://scripts/debug/playtest/human_log.gd")
const THINK_DT := 0.12

var history: Array = []
var recs: Dictionary = {"fresh": [], "progressed": []}
var coefs: Dictionary = {}
var last_summary: String = ""
var interrupted: bool = false
var running: bool = false
var live_running: bool = false
var ai_on: bool = false
var queue: Array = []
var job: Dictionary = {}
var slot: String = "fresh"
var campaign_enter: bool = false
var live_backup: Dictionary = {}
var bal_backup: Dictionary = {}
var scale_backup: float = 1.0
var sim_t: float = 0.0
var stuck_t: float = 0.0
var last_pos: Vector3 = Vector3.ZERO
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var spec_cd: float = 0.0
var just: Dictionary = {}
var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.DOWN
var attack: bool = false
var special: bool = false
var interact: bool = false
var dash: bool = false
var potion: bool = false
var smoke_mode: bool = false
var moved: bool = false
var hit_something: bool = false
var recap_taken: bool = false
var path: Array[Vector2i] = []
var path_i: int = 0
var path_goal: Node = null
var log_path: String = ""
var strafe_sign: float = 1.0
var hum: Dictionary = {}  # per-run state of playtest_ai/ai_human.gd (reaction timers, aim wobble, hp watch)
var last_beat_t: float = -1.0
var last_wait_t: float = -9.0
var last_think_t: float = -1.0
var act_t: float = 0.0
var last_progress_t: float = 0.0
var last_deepest: int = 0
var gate_t: float = 0.0
var gate_why: String = ""
var perf: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -80
	PlaytestSim.load_history(self)
	PlaytestSim.load_coefs(self)
	if not recs["fresh"].is_empty() or not history.is_empty():
		PlaytestSim.build_recs(self)
	if CliArgs.has("--wdb-pt-rl"):
		var sync_script: GDScript = load("res://scripts/debug/playtest/rl_sync.gd") as GDScript
		if sync_script != null:
			var sync: Node = sync_script.new() as Node
			if sync != null:
				add_child(sync)

func interrupt() -> void:
	interrupted = true
	if live_running:
		_end_log("interrupted playtest", "interrupted")
		PlaytestSim.finish_job(self, "interrupted playtest", true)

func queue_batch() -> String:
	interrupted = false
	var weapons: PackedStringArray = PackedStringArray(Kit.BUILTIN_WEAPONS)
	var tools: PackedStringArray = PackedStringArray(["pickaxe", "hatchet", "pickaxe"])
	var genders: PackedStringArray = PackedStringArray(["male", "female", "male"])
	for kind: String in ["fresh", "progressed"]:
		for i: int in 3:
			enqueue({
				"save": kind,
				"weapon": weapons[i],
				"tool": tools[i],
				"gender": genders[i],
				"scale": App.bal.playtest_scale,
				"limit": App.bal.playtest_limit,
				"cfg": {},
			})
	return "Queued %d live runs." % queue.size()

func queue_campaign() -> String:
	interrupted = false
	enqueue({
		"save": "campaign",
		"weapon": "",
		"tool": "pickaxe",
		"gender": "male",
		"scale": App.bal.playtest_scale,
		"limit": App.bal.playtest_limit,
		"cfg": {},
	})
	return "Queued campaign."

func enqueue(j: Dictionary) -> void:
	queue.append(j)
	if not live_running:
		PlaytestSim.start_next(self)

func begin_smoke() -> void:
	smoke_mode = true
	interrupted = false
	moved = false
	hit_something = false
	ai_on = false
	live_running = true
	running = true
	sim_t = 0.0
	last_beat_t = -1.0
	last_wait_t = -9.0
	last_think_t = -1.0
	act_t = 0.0
	last_progress_t = 0.0
	last_deepest = int(App.prog.deepest)
	reset_perf()
	path.clear()
	path_i = 0
	path_goal = null
	slot = "fresh"
	job = {"save": "fresh", "weapon": App.weapon, "tool": App.prog.tool_type, "limit": 8.0, "scale": 1.0, "cfg": {}}
	App.tel.reset("fresh", true)
	App.tel.start_weapon = App.weapon
	PlaytestLog.begin(self)

func advance_smoke(sec: float, step: float = 0.05) -> void:
	# Drive live ticks without waiting on a starved headless physics budget.
	var left: float = maxf(0.0, sec)
	var dt: float = maxf(0.01, step)
	while left > 0.0:
		var d: float = minf(dt, left)
		_physics_process(d)
		left -= d

func run_medium() -> String:
	running = true
	interrupted = false
	var snapshot: Dictionary = PlaytestSim.snap_bal()
	var live: Dictionary = Store.collect()
	PlaytestSim.sim_save(self, "fresh", false)
	if interrupted:
		PlaytestSim.restore_bal(snapshot)
		Store.apply(live)
		running = false
		return "Interrupted. Rows kept: %d" % history.size()
	PlaytestSim.sim_save(self, "progressed", true)
	PlaytestSim.compute_coefs(self)
	PlaytestSim.build_recs(self)
	PlaytestSim.save_coefs(self)
	PlaytestSim.save_history(self)
	PlaytestSim.restore_bal(snapshot)
	Store.apply(live)
	running = false
	last_summary = PlaytestSim.format_summary(self)
	return last_summary

func apply_rec(save_kind: String, i: int) -> String:
	var arr: Array = recs.get(save_kind, [])
	if i < 0 or i >= arr.size():
		return "No recommendation."
	var cfg: Dictionary = arr[i].cfg
	for k: Variant in cfg.keys():
		App.bal.setv(str(k), float(cfg[k]))
	return "Applied %s rec %d." % [save_kind, i + 1]

func ideal_for(bal_key: String, save_kind: String) -> float:
	var arr: Array = recs.get(save_kind, [])
	if arr.is_empty():
		return App.bal.getv(bal_key)
	var cfg: Dictionary = arr[0].cfg
	if cfg.has(bal_key):
		return float(cfg[bal_key])
	return App.bal.getv(bal_key)

func reset_progressed_template() -> String:
	var live: Dictionary = Store.collect()
	Store.fresh_delver()
	for id: String in App.prog.SKILLS:
		App.prog.skills_perm[id] = 400.0
	App.prog.deepest = 8
	App.bank_gold = 80
	App.bank_ore = 24
	App.bank_wood = 16
	App.character_chosen = true
	Store.save_slot("progressed")
	Store.apply(live)
	return "Progressed template reset (isolated slot)."

func consume_recap() -> bool:
	if not live_running or recap_taken:
		return false
	recap_taken = true
	App.tel.recap_drain = true
	_end_log(str(App.tel.end_cond), str(App.tel.end_cond))
	PlaytestSim.finish_job(self, str(App.tel.end_cond), false)
	return true

func _end_log(cond: String, fail: String) -> void:
	if PlaytestLog.started:
		PlaytestLog.finish(self, cond, fail)

func stall_abort(why: String) -> void:
	# The gate never opened (no dungeon / no player): end the run as stalled instead of waiting forever.
	_end_log("stalled", "gate_" + why)
	PlaytestSim.finish_job(self, "stalled", true)

func reset_perf() -> void:
	PtGate.reset(self)

func perf_report() -> Dictionary:
	return PtGate.report(self)

func _physics_process(delta: float) -> void:
	if process_mode != Node.PROCESS_MODE_ALWAYS:
		process_mode = Node.PROCESS_MODE_ALWAYS
	if not live_running:
		HumanLog.tick(self, delta)
		return
	var t0: int = Time.get_ticks_usec()
	_tick(delta)
	var us: int = Time.get_ticks_usec() - t0
	PtGate.note(self, "phys", us)
	HitchLog.add_harness_us(us)

func _tick(delta: float) -> void:
	PtGate.release_menu(self)
	if _campaign_gate(delta):
		return
	if not PlaytestLog.started:
		PlaytestLog.begin(self)
		last_beat_t = -1.0
	if perf.is_empty():
		reset_perf()
	_reset_tick_inputs(delta)
	if App.recap and (App.recap.get("open") == true):
		_handle_recap()
		return
	if _dismiss_world_ui():
		return
	if _gate_tick(delta):
		return
	var p: Node = get_tree().get_first_node_in_group("player")
	if p == null or not is_instance_valid(p):
		return
	_tick_player(p, delta)

func _tick_player(p: Node, delta: float) -> void:
	ai_on = true
	act_t += delta
	if _stall_watch():
		return
	PtGate.set_scale(PtGate.acting_scale(self))
	perf["scale"] = float(Engine.time_scale)
	if _run_limits():
		return
	_think_tick(p)
	_beat_tick(p)

func _campaign_gate(delta: float) -> bool:
	if not campaign_enter:
		return false
	if Campaign.hub_ready(self):
		Campaign.hub_enter(self)
		return true
	gate_t += delta
	if gate_t >= PtGate.HARD_MAX:
		stall_abort("no_camp")
	return true

func _reset_tick_inputs(delta: float) -> void:
	just.clear()
	special = false
	interact = false
	dash = false
	potion = false
	spec_cd = maxf(0.0, spec_cd - delta)
	sim_t += delta

func _handle_recap() -> void:
	PtGate.set_scale(1.0)
	if (App.recap.get("draining") == true):
		App.recap.skip_drain()
	elif not recap_taken:
		App.recap._finish()

func _gate_tick(delta: float) -> bool:
	var why: String = PtGate.not_ready(self)
	if why != "":
		return PtGate.hold(self, why, delta)
	gate_why = ""
	gate_t = 0.0
	return false

func _stall_watch() -> bool:
	# Stall watchdog: 45 min in-game (whichever clock hits first) with no death or floor progress
	if LiveSmoke.stall_sec() > 0.0 and LiveSmoke.campaign_active() and LiveSmoke.until_death():
		var progressed: bool = int(App.prog.deepest) > last_deepest or Campaign.floor_cleared(int(App.floor_n), bool(App.boss_dead))
		if progressed:
			last_progress_t = maxf(sim_t, act_t)
			last_deepest = int(App.prog.deepest)
		var stalled: float = maxf(sim_t, act_t) - last_progress_t
		if stalled >= LiveSmoke.stall_sec():
			printerr("PT: stall in_game=%.1f" % stalled)
			LiveSmoke.campaign_stop("stall")
			return true
	return false

func _run_limits() -> bool:
	if smoke_mode and act_t >= 8.0:
		_end_log("interrupted playtest", "smoke_limit")
		PlaytestSim.finish_job(self, "interrupted playtest", true)
		return true
	var limit: float = float(job.get("limit", App.bal.playtest_limit))
	if not Campaign.ignores_limit(slot) and not smoke_mode and act_t >= limit:
		_end_log("interrupted playtest", "time_limit")
		PlaytestSim.finish_job(self, "interrupted playtest", true)
		return true
	if Campaign.ignores_limit(slot) and Campaign.floor_cleared(int(App.floor_n), bool(App.boss_dead)):
		if not has_meta("campaign_left"):
			set_meta("campaign_left", true)
			Campaign.mark(str(App.weapon))
			App.prog.extract_all("gate")
			App.end_run("extraction")
		return true
	return false

func _think_tick(p: Node) -> void:
	var due: bool = last_think_t < 0.0 or sim_t - last_think_t >= THINK_DT
	if due:
		var el: float = THINK_DT if last_think_t < 0.0 else sim_t - last_think_t
		attack = false
		move = Vector2.ZERO
		last_think_t = sim_t
		PtGate.repeat_seed(self)
		var t1: int = Time.get_ticks_usec()
		PlaytestAI.think(self, p, el)
		PlaytestLog.act(self, p)
		PlaytestLog.step(self, p)
		var us: int = Time.get_ticks_usec() - t1
		PtGate.note(self, "think", us)

func _beat_tick(p: Node) -> void:
	if last_beat_t < 0.0 or sim_t - last_beat_t >= 0.5:
		last_beat_t = sim_t
		PlaytestLog.beat(self, p)

func _world_ui() -> Node:
	return PlaytestGoals.world_ui(self)

func _role_has_cargo(role: String) -> bool:
	return PlaytestGoals.role_has_cargo(self, role)

func _dismiss_world_ui() -> bool:
	return PlaytestGoals.dismiss_world_ui(self)

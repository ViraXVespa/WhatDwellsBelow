extends Object

## Split from playtest_api.gd: _tick, _tick_player, _campaign_gate....

const PlaytestLog := preload("res://scripts/debug/playtest_log.gd")
const PtGate := preload("res://scripts/debug/playtest/pt_gate.gd")
const Campaign := preload("res://scripts/debug/playtest/campaign_run.gd")
const LiveSmoke := preload("res://scripts/debug/playtest/live_smoke.gd")
const PlaytestSim := preload("res://scripts/debug/playtest/sim.gd")
const PlaytestAI := preload("res://scripts/debug/playtest_ai.gd")
const PlaytestGoals := preload("res://scripts/debug/playtest_goals.gd")

const THINK_DT := 0.12

static func _tick(host: Node, delta: float) -> void:
	PtGate.release_menu(host)
	if _campaign_gate(host, delta):
		return
	if not PlaytestLog.started:
		PlaytestLog.begin(host)
		host.last_beat_t = -1.0
	if host.perf.is_empty():
		reset_perf(host)
	_reset_tick_inputs(host, delta)
	if App.recap and (App.recap.get("open") == true):
		_handle_recap(host)
		return
	if _dismiss_world_ui(host):
		return
	if _gate_tick(host, delta):
		return
	var p: Node = host.get_tree().get_first_node_in_group("player")
	if p == null or not is_instance_valid(p):
		return
	_tick_player(host, p, delta)

static func _tick_player(host: Node, p: Node, delta: float) -> void:
	host.ai_on = true
	host.act_t += delta
	if _stall_watch(host):
		return
	PtGate.set_scale(PtGate.acting_scale(host))
	host.perf["scale"] = float(Engine.time_scale)
	if _run_limits(host):
		return
	_think_tick(host, p)
	_beat_tick(host, p)

static func _campaign_gate(host: Node, delta: float) -> bool:
	if not host.campaign_enter:
		return false
	if Campaign.hub_ready(host):
		Campaign.hub_enter(host)
		return true
	host.gate_t += delta
	if host.gate_t >= PtGate.HARD_MAX:
		stall_abort(host, "no_camp")
	return true

static func _reset_tick_inputs(host: Node, delta: float) -> void:
	host.just.clear()
	host.special = false
	host.interact = false
	host.dash = false
	host.potion = false
	host.spec_cd = maxf(0.0, host.spec_cd - delta)
	host.sim_t += delta

static func _handle_recap(host: Node) -> void:
	PtGate.set_scale(1.0)
	if (App.recap.get("draining") == true):
		App.recap.skip_drain()
	elif not host.recap_taken:
		App.recap._finish()

static func _gate_tick(host: Node, delta: float) -> bool:
	var why: String = PtGate.not_ready(host)
	if why != "":
		return PtGate.hold(host, why, delta)
	host.gate_why = ""
	host.gate_t = 0.0
	return false

static func _stall_watch(host: Node) -> bool:
	# Stall watchdog: 45 min in-game (whichever clock hits first) with no death or floor progress
	if LiveSmoke.stall_sec() > 0.0 and LiveSmoke.campaign_active() and LiveSmoke.until_death():
		var progressed: bool = int(App.prog.deepest) > host.last_deepest or Campaign.floor_cleared(int(App.floor_n), bool(App.boss_dead))
		if progressed:
			host.last_progress_t = maxf(host.sim_t, host.act_t)
			host.last_deepest = int(App.prog.deepest)
		var stalled: float = maxf(host.sim_t, host.act_t) - host.last_progress_t
		if stalled >= LiveSmoke.stall_sec():
			printerr("PT: stall in_game=%.1f" % stalled)
			LiveSmoke.campaign_stop("stall")
			return true
	return false

static func _run_limits(host: Node) -> bool:
	if host.smoke_mode and host.act_t >= 8.0:
		_end_log(host, "interrupted playtest", "smoke_limit")
		PlaytestSim.finish_job(host, "interrupted playtest", true)
		return true
	var limit: float = float(host.job.get("limit", App.bal.playtest_limit))
	if not Campaign.ignores_limit(host.slot) and not host.smoke_mode and host.act_t >= limit:
		_end_log(host, "interrupted playtest", "time_limit")
		PlaytestSim.finish_job(host, "interrupted playtest", true)
		return true
	if Campaign.ignores_limit(host.slot) and Campaign.floor_cleared(int(App.floor_n), bool(App.boss_dead)):
		if not host.has_meta("campaign_left"):
			host.set_meta("campaign_left", true)
			Campaign.mark(str(App.weapon))
			App.prog.extract_all("gate")
			App.end_run("extraction")
		return true
	return false

static func _think_tick(host: Node, p: Node) -> void:
	var due: bool = host.last_think_t < 0.0 or host.sim_t - host.last_think_t >= THINK_DT
	if due:
		var el: float = THINK_DT if host.last_think_t < 0.0 else host.sim_t - host.last_think_t
		host.attack = false
		host.move = Vector2.ZERO
		host.last_think_t = host.sim_t
		PtGate.repeat_seed(host)
		var t1: int = Time.get_ticks_usec()
		PlaytestAI.think(host, p, el)
		PlaytestLog.act(host, p)
		PlaytestLog.step(host, p)
		var us: int = Time.get_ticks_usec() - t1
		PtGate.note(host, "think", us)

static func _beat_tick(host: Node, p: Node) -> void:
	if host.last_beat_t < 0.0 or host.sim_t - host.last_beat_t >= 0.5:
		host.last_beat_t = host.sim_t
		PlaytestLog.beat(host, p)

static func _end_log(host: Node, cond: String, fail: String) -> void:
	if PlaytestLog.started:
		PlaytestLog.finish(host, cond, fail)

static func _dismiss_world_ui(host: Node) -> bool:
	return PlaytestGoals.dismiss_world_ui(host)

static func _world_ui(host: Node) -> Node:
	return PlaytestGoals.world_ui(host)

static func _role_has_cargo(host: Node, role: String) -> bool:
	return PlaytestGoals.role_has_cargo(host, role)

static func stall_abort(host: Node, why: String) -> void:
	# The gate never opened (no dungeon / no player): end the run as stalled instead of waiting forever.
	_end_log(host, "stalled", "gate_" + why)
	PlaytestSim.finish_job(host, "stalled", true)

static func reset_perf(host: Node) -> void:
	PtGate.reset(host)

static func perf_report(host: Node) -> Dictionary:
	return PtGate.report(host)

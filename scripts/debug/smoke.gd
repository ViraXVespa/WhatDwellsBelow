extends RefCounted

## Phase smoke tests. Live scenes call attach_* / route_boot / active / hold_player.
## CLI: --wdb-phaseN-smoke  (N = 1..9)
## Load timing: --wdb-load-timing-smoke (Title → Placeholdia; not a numbered phase)
## Hub bench: --wdb-hub-bench (one camp walk; not a numbered phase)
## Dungeon bench: --wdb-dungeon-bench (one fresh playtest; not a numbered phase)
## Perf sweep: --wdb-perf-sweep (hub, dungeon, dispel, hub, dungeon; not a numbered phase)
## Dungeon load timing: --wdb-dungeon-load-timing-smoke (Placeholdia → Dungeon; not a numbered phase)
## Dungeon map: --wdb-dungeon-map-smoke (floor dump; not a numbered phase)
## Postcard shot: --wdb-shot (play-camera PNG; not a numbered phase)
## Sole bake: --wdb-bake-soles (writes scripts/data/actor_soles.json; not a numbered phase)

const ArtBake := preload("res://scripts/ui/progress_ui/art_bake.gd")
const SoleBake := preload("res://scripts/graphics/actor_lit/sole_bake.gd")
const CliArgs := preload("res://scripts/app/cli_args.gd")
const Early := preload("res://scripts/debug/smoke_early.gd")
const Late := preload("res://scripts/debug/smoke/smoke_late.gd")
const LoadTiming := preload("res://scripts/debug/load_timing.gd")
const LoadedDump := preload("res://scripts/debug/smoke/loaded_dump.gd")
const PlaytestLive := preload("res://scripts/debug/playtest/live_smoke.gd")
const HubBench := preload("res://scripts/debug/playtest_bench/hub_bench.gd")
const DungeonBench := preload("res://scripts/debug/playtest_bench/dungeon_bench.gd")
const PerfSweep := preload("res://scripts/debug/playtest_bench/perf_sweep.gd")
const DungeonMap := preload("res://scripts/debug/dungeon_map.gd")
const ShotTool := preload("res://scripts/debug/shot_tool.gd")

static func args() -> PackedStringArray:
	# Prefer user args (after --). Fall back to full cmdline so Steam/redirected
	# launches still see --wdb-phaseN-smoke when user-args arrive empty.
	return CliArgs.args()

static func active() -> bool:
	if PlaytestLive.active() or HubBench.active() or DungeonBench.active() or PerfSweep.active():
		return true
	for a: String in args():
		var s: String = str(a)
		if s.begins_with("--wdb-phase") and s.find("smoke") >= 0:
			return true
		if s == LoadTiming.FLAG:
			return true
		if s == LoadTiming.DUNGEON_FLAG:
			return true
		if s == DungeonMap.FLAG:
			return true
		if s == ShotTool.FLAG:
			return true
	return false

static func phase(n: int) -> bool:
	return ("--wdb-phase%d-smoke" % n) in args()

static func hold_player() -> bool:
	return phase(3) or phase(4) or phase(5) or phase(7)

static func route_boot() -> bool:
	LoadedDump.maybe_start(App.get_tree(), args())
	if _route_bake():
		return true
	if _route_bench():
		return true
	if _route_load_timing():
		return true
	if _route_map_shot():
		return true
	return _route_phase()

static func _load_char() -> void:
	App.character_type = "male"
	App.character_chosen = true

static func _route_bake() -> bool:
	if "--wdb-bake-soles" in args():
		SoleBake.run.call_deferred(App.get_tree())
		return true
	if ArtBake.active():
		ArtBake.run_and_quit.call_deferred(App.get_tree())
		return true
	if "--wdb-bake-camp" in args():
		App.call_deferred("_bake_camp")
		return true
	return false

static func _route_bench() -> bool:
	if PlaytestLive.active():
		PlaytestLive.start()
		return true
	if PerfSweep.active():
		PerfSweep.start()
		return true
	if DungeonBench.active():
		DungeonBench.start()
		return true
	if HubBench.active():
		HubBench.start()
		return true
	return false

static func _route_load_timing() -> bool:
	if LoadTiming.hub_active():
		_load_char()
		App.call_deferred("play_from_menu")
		return true
	if LoadTiming.dungeon_active():
		_load_char()
		App.call_deferred("_dungeon_load_timing_async")
		return true
	return false

static func _route_map_shot() -> bool:
	if DungeonMap.active():
		_load_char()
		App.begin_run()
		App.floor_n = DungeonMap.floor_n()
		App.run_seed = DungeonMap.run_seed()
		return true
	if ShotTool.active():
		_load_char()
		ShotTool.hide_window()
		if not ShotTool.screen_path().is_empty():
			App.character_chosen = false
			ShotTool.boot_screen(App.get_tree())
			return true
		if ShotTool.scene_name() == "camp":
			App.go_camp()
		else:
			App.begin_run()
			App.floor_n = ShotTool.floor_n()
			App.run_seed = ShotTool.run_seed()
			seed(App.run_seed)
		return true
	return false

static func _route_phase() -> bool:
	if phase(1) or phase(2):
		App.go_foundation()
		return true
	if phase(3) or phase(4) or phase(5) or phase(7) or phase(9):
		App.begin_run()
		return true
	if phase(6) or phase(8):
		App.go_camp()
		return true
	return false

static func attach_foundation(host: Node) -> void:
	if phase(1) or phase(2):
		Early.p12(host)

static func attach_dungeon(host: Node) -> void:
	if DungeonMap.active():
		DungeonMap.dump_floor(host)
		return
	if ShotTool.active():
		host.call("_stream_force_all")
		ShotTool.attach_dungeon(host)
		return
	if phase(3) or phase(4):
		host.call("_stream_force_all")
	if phase(3):
		Early.p3(host)
	if phase(4):
		Early.p4(host)
	if phase(5):
		Late.p5(host)
	if phase(7):
		Late.p7(host)
	if phase(9):
		Late.p9(host)

static var _p6_ran := false

static func attach_camp(host: Node) -> void:
	if HubBench.active():
		HubBench.attach(host)
	if ShotTool.active():
		ShotTool.attach_dungeon(host)
	if phase(6) and not _p6_ran:
		_p6_ran = true  # the P6 deep sweep enters the dungeon and comes back; the new camp must not restart it
		Late.p6(host)
	if phase(8):
		Late.p8(host)

static func tree(host: Node) -> SceneTree:
	return host.get_tree()

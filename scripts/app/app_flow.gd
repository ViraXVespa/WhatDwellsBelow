extends Object

const Dbg := preload("res://scripts/app/dbg.gd")
const CliArgs := preload("res://scripts/app/cli_args.gd")
const UiWarm := preload("res://scripts/ui/ui_warm.gd")
const AppRunS := preload("res://scripts/app/app_run.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")

const TITLE_SCENE := "res://scenes/title.tscn"
const FOUNDATION_SCENE := "res://scenes/foundation.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const CAMP_SCENE := "res://scenes/camp.tscn"

const Hub := preload("res://scripts/app/flow_hub.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")
const Leg := preload("res://scripts/app/flow_leg.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")
static func _enter_blocked(host: Node) -> bool:
	if host.present and str(host.present.get("_mode")) == "enter":
		return true
	if host.present and bool(host.present.get("_enter_load")):
		return true
	if host.present and str(host.present.get("_mode")) == "enter_hold" and bool(host.in_dungeon):
		return true
	return false

# A live playtest that is already in the dungeon must not replay the cover.
# The perf sweep is still on the hub here, and it has to take the same cover,
# paint wait, and scene change a player gets from the floor board.
# Perf sweep and the campaign series are on the hub here. Both take the crystal
# board's cover, paint wait, and scene change. A playtest already in the dungeon does not.
static func _enter_from_hub(host: Node) -> bool:
	return not host.in_dungeon and (
		CliArgs.has("--wdb-perf-sweep")
		or (host.playtest != null and str(host.playtest.get("slot")) == "campaign")
	)

static func _enter_cover(host: Node, holding: bool) -> void:
	if not holding:
		host.present.cover_enter()
	host.present.set("_enter_load", true)
	host.ui_open = true
	if host.present.has_method("wait_painted"):
		await host.present.wait_painted()
	# Same table as the hub loader. A dungeon-first entry parses it under the enter cover.
	Soles.warm()
	host.sfx("enter")
	_close_hub_ui(host)
	host.save_now()
	AppRunS.ensure_dungeon_packed(host)
	host._after_enter()

static func _enter_play(host: Node) -> void:
	Soles.warm()
	host.save_now()
	host.ui_open = true
	host.get_tree().paused = true
	host.present.play_enter(Callable(host, "_after_enter"))

static func _enter_direct(host: Node) -> void:
	Soles.warm()
	host.save_now()
	host.ui_open = true
	AppRunS.ensure_dungeon_packed(host)
	host._after_enter()

static func enter_dungeon(host: Node) -> void:
	if _enter_blocked(host):
		return
	if host.playtest and bool(host.playtest.get("live_running")) and not _enter_from_hub(host):
		AppRunS.ensure_dungeon_packed(host)
		host._after_enter()
		return
	var holding: bool = host.present != null and str(host.present.get("_mode")) == "enter_hold"
	if host.present and host.present.has_method("cover_enter"):
		await _enter_cover(host, holding)
	elif host.present and host.present.has_method("play_enter"):
		_enter_play(host)
	else:
		_enter_direct(host)

static func _close_hub_ui(host: Node) -> void:
	var scene: Node = Touch.scene_host()
	if scene == null:
		return
	var raw: Variant = scene.get("ui")
	if raw is CanvasLayer:
		var ui: CanvasLayer = raw as CanvasLayer
		if ui.has_method("close_ui") and bool(ui.get("open")):
			ui.close_ui()

static func go_title(host: Node) -> void:
	Touch.clear_world()
	host.in_dungeon = false
	host.ui_open = false
	if host.present and host.present.has_method("hide_overlay"):
		host.present.hide_overlay()
	if host.music and host.music.has_method("stop_music"):
		host.music.stop_music()
	host.get_tree().paused = false
	Engine.time_scale = 1.0
	Leg.change_scene(host, null, TITLE_SCENE)

static func go_foundation(host: Node) -> void:
	Touch.clear_world()
	host.in_dungeon = true
	host.get_tree().paused = false
	Engine.time_scale = 1.0
	host.get_tree().call_deferred("change_scene_to_file", FOUNDATION_SCENE)

static func go_camp(host: Node) -> void:
	Touch.clear_world()
	host.in_dungeon = false
	if host.recap == null or not bool(host.recap.get("open")):
		host.ui_open = false
	host.interact_prompt = ""
	host.get_tree().paused = false
	Engine.time_scale = 1.0
	if host.music and host.music.has_method("play_hub"):
		host.music.play_hub()
	Leg.change_scene(host, ResourceLoader.load(CAMP_SCENE) as PackedScene, CAMP_SCENE)

static func play_from_menu(host: Node) -> void:
	if host._menu_loading:
		return
	if host.playtest and bool(host.playtest.get("live_running")):
		host.go_camp()
		return
	host._menu_loading = true
	host._play_from_menu_async()

static func _play_begin(host: Node) -> void:
	Dbg.hitch("load_play")
	Dbg.lt_mark("play_begin")
	if host.loader:
		host.loader.begin("Placeholdia", LocS.translate("common.gathering_the_square"))
	Hub.LoadW.begin()
	if host.loader:
		host.loader.stage(0.0, Hub.LoadW.after(&"preload"))
	await host.get_tree().process_frame
	Dbg.hitch("load_paint")
	Dbg.lt_mark("loader_paint")
	# Baked sole table. Parsed while the loader is up so the first mark does not scan sticker pixels.
	Soles.warm()
	UiWarm.start()
	Dbg.hitch("load_preload")
	preload_hub(host)
	if host.loader:
		host.loader.set_status(LocS.translate("app_flow.raising_placeholdia"))
	Hub.LoadW.done(&"preload")
	if host.loader:
		host.loader.stage(Hub.LoadW.at(&"camp"), Hub.LoadW.after(&"camp"))
	await host.get_tree().process_frame

static func _play_wait_build(host: Node) -> int:
	var scene_b: Node = Touch.scene_host()
	var built_n: int = 0
	while built_n < 240 and scene_b != null and scene_b.get("build_done") != true:
		built_n += 1
		if host.loader:
			host.loader.stage(Hub.LoadW.at(&"camp"), Hub.LoadW.after(&"camp"))
		await host.get_tree().process_frame
		scene_b = Touch.scene_host()
	return built_n

static func _play_finish(host: Node) -> void:
	var scene: Node = Touch.scene_host()
	if host.loader:
		host.loader.finish()
	Hub.LoadW.save()
	host._menu_loading = false
	if scene and ("player" in scene) and scene.player:
		scene.player.set_physics_process(true)
	Dbg.lt_note("camp_ui", "deferred")
	Dbg.lt_mark("loader_finish")
	Dbg.lt_finish()
	if scene and scene.has_method("ensure_dummy"):
		scene.ensure_dummy()

static func play_from_menu_async(host: Node) -> void:
	await _play_begin(host)
	Dbg.hitch("load_camp")
	Dbg.lt_mark("camp_change")
	host.go_camp()
	host.ui_open = true
	var guard: int = await Leg.wait_scene(host, "camp", "Camp", func():
		if host.loader:
			host.loader.stage(Hub.LoadW.at(&"camp"), Hub.LoadW.after(&"camp")))
	Dbg.hitch("load_camp_scene")
	Dbg.lt_mark("camp_ready")
	var built_n: int = await _play_wait_build(host)
	Hub.LoadW.done(&"camp")
	Dbg.lt_note("camp_wait_frames", str(guard))
	Dbg.lt_note("camp_build_frames", str(built_n))
	Dbg.hitch("load_warmup")
	await Hub._warmup_hub(host)
	Dbg.hitch("load_finish")
	_play_finish(host)

static func dungeon_load_timing_async(host: Node) -> void:
	host.go_camp()
	var hub_guard: int = await Leg.wait_scene(host, "camp", "Camp")
	Dbg.lt_dnote("hub_wait_frames", str(hub_guard))
	Dbg.lt_dmark("hub_ready")
	AppRunS.ensure_dungeon_packed(host)
	Dbg.lt_dmark("dungeon_pack")
	Dbg.lt_dmark("enter_begin")
	host.save_now()
	Dbg.lt_dmark("save")
	host.ui_open = false
	if host.present and host.present.has_method("hide_overlay"):
		host.present.hide_overlay()
	host._after_enter()
	host.floor_n = 1
	host.run_seed = 42
	Dbg.lt_dnote("seed", str(host.run_seed))
	Dbg.lt_dnote("floor", str(host.floor_n))
	var dun_guard: int = await Leg.wait_scene(host, "dungeon", "Dungeon")
	Dbg.lt_dmark("dungeon_scene")
	Dbg.lt_dnote("dungeon_wait_frames", str(dun_guard))
	await pump_fps(host, false)
	if host.present and host.present.has_method("release_enter"):
		host.present.release_enter()
	Dbg.lt_dmark("dungeon_ready")
	Dbg.lt_finish()

static func pump_fps(host: Node, hub: bool) -> void:
	await Hub.pump_fps(host, hub)

static func preload_hub(host: Node, _t0: int = 0) -> void:
	Hub.preload_hub(host, _t0)

static func launch_archive(host: Node, id: String) -> void:
	if host._menu_loading:
		return
	host._menu_loading = true
	host._launch_archive_async(id)

static func launch_archive_async(host: Node, id: String) -> void:
	await load("res://scripts/data/archives/launch.gd").run(host, id)

static func open_crystal(spot: Node) -> void:
	(load("res://scripts/ui/crystal_ui.gd") as GDScript).open(spot)

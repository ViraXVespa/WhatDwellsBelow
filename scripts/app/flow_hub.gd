extends Object

## Split from app_flow.gd: _warmup_hub, _hub_player, hub_preload_paths....

const Dbg := preload("res://scripts/app/dbg.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")
const T := preload("res://scripts/data/tunables.gd")
const UiWarm := preload("res://scripts/ui/ui_warm.gd")
const Cover := preload("res://scripts/combat/cover.gd")
## Loader milestones: each step's share is its expected time on this platform / machine (loader_weights.gd).
const LoadW := preload("res://scripts/ui/loader_weights.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _warmup_loader_begin(host: Node) -> void:
	Dbg.lt_mark("warmup_begin")
	if host.loader:
		host.loader.set_status(LocS.translate("flow_hub.warming_things_up_for_you"))
		if host.loader.has_method("set_solid"):
			host.loader.set_solid(true)
		host.loader.stage(LoadW.at(&"warm_frame"), LoadW.after(&"warm_frame"))
	await host.get_tree().process_frame  # draw the milestone before the blocking warm-up frame

static func _warmup_scene(scene: Node) -> void:
	if scene and scene.has_method("ensure_dummy"):
		scene.ensure_dummy()
	if scene and scene.has_method("warmup"):
		scene.warmup()

static func _warmup_player(p: Node) -> void:
	if p and p.body:
		p.body.visible = true
	if p:
		var pin: Vector3 = p.global_position
		p.warm_physics()
		p.global_position = Vector3(pin.x, 0.0, pin.z)

static func _warmup_play(host: Node, p: Node, scene: Node) -> void:
	if scene and scene.has_method("warmup_restore"):
		scene.warmup_restore()
	var bench: Node = host.get_node_or_null("HubBench")
	if bench != null and bench.has_method("pin_zoom"):
		bench.pin_zoom()
	if p:
		Dbg.hitch("warmup_play_zoom")
		p.warm_frames(func(tex: Variant) -> void:
			if tex is Texture2D:
				Cover.warm_texture(tex)
		)
		RenderingServer.force_draw()
		p.warm_combat()
		(load("res://scripts/world/interact.gd") as GDScript).warm()  # first interact compiles interact_act.gd (~8 ms)
		(load("res://scripts/combat/roster.gd") as GDScript).warm_cover()
		p.set_physics_process(true)

static func _warmup_settle(host: Node) -> void:
	if host.loader:
		host.loader.stage(LoadW.at(&"settle"), LoadW.END)
	await pump_fps(host, true)
	LoadW.done(&"settle")
	if host.loader:
		host.loader.set_progress(LoadW.END)
	Dbg.lt_mark("warmup_end")

static func _warmup_hub(host: Node) -> void:
	await _warmup_loader_begin(host)
	var scene: Node = Touch.scene_host()
	# Everything the first seconds in camp would add (dummy, aim line, telegraph) is built and drawn here, under the loader.
	_warmup_scene(scene)
	Dbg.lt_mark("warmup_frame")
	var p: Node = _hub_player(host, scene)
	_warmup_player(p)
	LoadW.done(&"warm_frame")
	if host.loader:
		host.loader.stage(LoadW.at(&"warm_ui"), LoadW.after(&"warm_ui"))
	Dbg.lt_mark("warmup_gpu")
	await UiWarm.finish(scene)
	Dbg.lt_mark("warmup_ui")
	_warmup_play(host, p, scene)
	LoadW.done(&"warm_ui")
	await _warmup_settle(host)

static func _hub_player(host: Node, scene: Node) -> Node:
	if scene and ("player" in scene) and scene.player:
		return scene.player
	return host.get_tree().get_first_node_in_group("player")

static func hub_preload_paths(_host: Node) -> PackedStringArray:
	var out := _hub_paths()
	if OS.has_feature("web"):  # the browser plays the music on the web (scripts/audio/web_music.gd); not in the pck
		out.remove_at(out.find("res://assets/audio/music_hub.wav"))
	return out

static func _hub_paths() -> PackedStringArray:
	return PackedStringArray([
		"res://assets/sprites/buildings/guild.png",
		"res://assets/sprites/buildings/guild_reception.png",
		"res://assets/sprites/buildings/stall.png",
		"res://assets/sprites/props/welcome_banner.png",
		"res://assets/sprites/props/crystal.png",
		"res://assets/sprites/props/anvil.png",
		"res://assets/sprites/props/notice_board.png",
		"res://assets/sprites/props/dumpster.png",
		"res://assets/sprites/props/sign.png",
		"res://assets/sprites/npcs/vendor.png",
		"res://assets/sprites/npcs/receptionist.png",
		"res://assets/sprites/npcs/shopkeep.png",
		"res://assets/sprites/player/male/idle_down.png",
		"res://assets/sprites/player/male/idle_up.png",
		"res://assets/sprites/player/male/idle_left.png",
		"res://assets/sprites/player/male/idle_right.png",
		"res://assets/fx/dummy.png",
		"res://assets/audio/music_hub.wav",
	])

static func preload_hub(host: Node, _t0: int = 0) -> void:
	Dbg.hitch("preload_music")
	if host.music and host.music.has_method("preload_dungeon"):
		var t_mus: int = Time.get_ticks_msec()
		host.music.preload_dungeon()
		Dbg.lt_note("music_dungeon", "dt=%d" % (Time.get_ticks_msec() - t_mus))
	var paths := hub_preload_paths(host)
	var n: int = paths.size()
	if n <= 0:
		if host.loader:
			host.loader.set_progress(LoadW.after(&"preload"))
		return
	Dbg.lt_mark("preload_begin")
	Dbg.lt_note("files", str(n))
	Dbg.lt_note("batch", "sync")
	Dbg.lt_note("sub_threads", "false")
	Dbg.lt_note("web", str(OS.has_feature("web")))
	var i: int = 0
	while i < n:
		var path: String = paths[i]
		if host.loader:
			host.loader.set_status(hub_status_for(path))
		Dbg.hitch("preload_" + path.get_file().get_basename())
		var t_file: int = Time.get_ticks_msec()
		ResourceLoader.load(path)
		Dbg.lt_note("file", LocS.translate("flow_hub.dt") % [path.get_file(), Time.get_ticks_msec() - t_file])
		if host.loader:
			host.loader.stage_at(0.0, LoadW.after(&"preload"), float(i + 1) / float(n))
		i += 1
	Dbg.lt_mark("preload_end")
	Dbg.lt_note("preload_got", str(n))

static func hub_status_for(path: String) -> String:
	if path.ends_with("camp.tscn") or path.ends_with("camp.gd"):
		return LocS.translate("flow_hub.unfolding_placeholdia")
	if path.find("/player/") >= 0:
		return LocS.translate("flow_hub.waking_a_delver")
	if path.find("music_hub") >= 0:
		return LocS.translate("flow_hub.tuning_the_square")
	if path.find("buildings") >= 0 or path.find("banner") >= 0:
		return LocS.translate("flow_hub.raising_the_guild_row")
	if path.find("tiles") >= 0:
		return LocS.translate("common.gathering_the_square")
	return LocS.translate("flow_hub.crossing_the_veil")

## Last three frame times flat within the plateau tolerance: the frames after it match the steady rate.
static func _pump_plateau(dts: PackedInt32Array) -> bool:
	var l3: PackedInt32Array = dts.slice(-3)
	var lo: int = mini(l3[0], mini(l3[1], l3[2]))
	var hi: int = maxi(l3[0], maxi(l3[1], l3[2]))
	return float(hi) <= float(lo) * (1.0 + T.WARM_HUB_PLATEAU_REL) + 4.0

static func _pump_settled(hub: bool, good: int, flat: bool, steady: int) -> bool:
	if good >= 2 or flat:
		return true
	if not hub and steady >= int(T.WARM_STEADY_N):
		return true
	return false

## run: {"n": int, "last_dt": int, "steady": int, "good": int, "flat": bool} for this pump run.
static func _pump_report(hub: bool, run: Dictionary) -> void:
	var ok_s: String = "1" if int(run["good"]) >= 2 else "0"
	if hub:
		Dbg.lt_note("warm_frames", str(run["n"]))
		Dbg.lt_note("fps_ok", ok_s)
		Dbg.lt_note("warm_last_dt", str(run["last_dt"]))
		Dbg.lt_note("warm_steady", str(run["steady"]))
		Dbg.lt_note("warm_plateau", "1" if bool(run["flat"]) and int(run["good"]) < 2 else "0")
	else:
		Dbg.lt_dnote("warm_frames", str(run["n"]))
		Dbg.lt_dnote("fps_ok", ok_s)
		Dbg.lt_dnote("warm_last_dt", str(run["last_dt"]))
		Dbg.lt_dnote("warm_steady", str(run["steady"]))

## Hub only: advance the loader's settle stage by elapsed time, not frame count
## (frame counts differ by platform: a few short frames on desktop, ~6 slow ones on web).
static func _pump_stage(host: Node, hub: bool, t_settle: int) -> void:
	if hub and host.loader and bool(host.loader.get("open")):
		host.loader.stage_at(LoadW.at(&"settle"), LoadW.END, float(Time.get_ticks_msec() - t_settle) / LoadW.expect(&"settle"))

static func pump_fps(host: Node, hub: bool) -> void:
	var t_settle: int = Time.get_ticks_msec()
	await (load("res://scripts/graphics/dyn_res.gd") as GDScript).warm(host)
	var good: int = 0
	var steady: int = 0
	var n: int = 0
	var last_dt: int = 0
	var prev_dt: int = -1
	var cap: int = int(T.WARM_HUB_FRAMES_MAX) if hub else int(T.WARM_FRAMES_MAX)
	var dts: PackedInt32Array = PackedInt32Array()
	var flat: bool = false
	while n < cap:
		var t0: int = Time.get_ticks_usec()
		RenderingServer.force_draw()
		await host.get_tree().process_frame
		last_dt = int((Time.get_ticks_usec() - t0) / 1000.0)
		n += 1
		_pump_stage(host, hub, t_settle)
		good = good + 1 if last_dt <= 17 else 0
		steady = steady + 1 if prev_dt >= 0 and absi(last_dt - prev_dt) <= int(T.WARM_STEADY_MS) else 0
		prev_dt = last_dt
		dts.append(last_dt)
		# Hub: two frames on the 60 FPS budget, or (w13 web A/B) a flat plateau after the first frames:
		# the frames after it match the steady rate, so more cover only delays play. A spike breaks it.
		if hub and n >= int(T.WARM_HUB_PLATEAU_MIN):
			flat = _pump_plateau(dts)
		if _pump_settled(hub, good, flat, steady):
			break
	_pump_report(hub, {"n": n, "last_dt": last_dt, "steady": steady, "good": good, "flat": flat})

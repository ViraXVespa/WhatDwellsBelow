extends Node

## The GameRight shot-protocol driver (protocol/shot-protocol.md):
## the game-side half of the --gameright-shot-* protocol. The
## composer reaches it only through the Dbg door; it drives the
## REAL game — the composer's own flow, legs, and spaces — over
## a shot-rooted save service, so a shot run can never touch the
## player's saves (the save guard below proves it per run).

const ShotArgs := preload("res://game/debug/shot_args.gd")
const ShotCapture := preload("res://game/debug/shot_capture.gd")
const ShotPose := preload("res://game/debug/shot_pose.gd")
const StepRef := preload("res://game/debug/step_ref.gd")
const StepInput := preload("res://game/debug/step_input.gd")
const StepTexts := preload("res://game/debug/step_texts.gd")
const StepRunner := preload("res://game/debug/step_runner.gd")

const SHOT_ROOT := "user://wdb_shot"
const SHOT_CHARACTER_NAME := "Shot Delver"
const SHOT_CHARACTER_CONFIG := "great-axe"

var host: Node
var character_id := ""
var scene := ""

var _cfg: Dictionary = {}
var _flow: Object
var _guard_signature := ""
var _guard_root := ""


func begin() -> void:
	_cfg = ShotArgs.from_cli()
	scene = str(_cfg["scene"])
	var tree := get_tree()
	_flow = host.get("_flow")
	var input_service: Object = host.get("_input")
	var live_save: Object = host.get("_save")
	# Refused scenes answer in the protocol's own terms and stop:
	# the splash screen and the web fullscreen gate are stages of
	# flow's boot sequence, not scenes on flow's legs, so no route
	# to them exists for the driver to drive
	# (protocol/shot-protocol.md).
	if ShotArgs.scene_refused(scene):
		printerr("SHOT: ok=false err=no_such_scene scene=%s reason=%s" % [
			scene, "%s is a boot-sequence stage, not a routable scene" % scene])
		tree.quit(1)
		return
	if int(_cfg["width"]) > 0 and int(_cfg["height"]) > 0:
		get_window().size = Vector2i(int(_cfg["width"]), int(_cfg["height"]))
	await tree.process_frame
	await tree.process_frame
	printerr("SHOT: mark window=%dx%d display=%s scene=%s seed=%d show=%d" % [
		get_window().size.x, get_window().size.y, DisplayServer.get_name(),
		scene, int(_cfg["seed"]), int(_cfg["show"])])
	if float(_cfg["dpr"]) > 0.0:
		# No DPR text layer exists in this game yet; the value is
		# reported, not silently swallowed (protocol doc).
		printerr("SHOT: mark dpr=%.2f applied=0" % float(_cfg["dpr"]))
	if not bool(_cfg["aim"]):
		printerr("SHOT: mark aim=0 applied=0")
	# Arm the save guard over the player's real save root before
	# anything shot-side runs.
	_guard_root = str(live_save.get("_root")) if live_save != null else ""
	_guard_signature = _signature(_guard_root)
	# Rebind flow to shot-rooted services and re-install the
	# title over them, so everything the run touches — menus
	# included — composes over the shot root.
	var roster := _rebind_to_shot_root()
	character_id = _seed_character(roster)
	printerr("SHOT: mark character id=%s" % character_id)
	_flow.call("show_main_menu")
	await tree.process_frame
	await tree.process_frame
	# Route to the requested scene over the real legs.
	var routed := true
	if scene == "camp" or scene == "dungeon":
		routed = await _flow.call("leg_title_to_hub", character_id)
		if routed and scene == "dungeon":
			routed = await _flow.call("leg_hub_to_dungeon", int(_cfg["floor"]))
	if not routed:
		_fail("route_failed scene=%s space=%s" % [scene,
				str(_flow.call("current_space"))])
		return
	await tree.process_frame
	printerr("SHOT: mark space=%s" % str(_flow.call("current_space")))
	# The shared seams the steps and the capture use.
	var ref := StepRef.new()
	ref.call("bind", _flow, host, self)
	var input := StepInput.new()
	input.call("bind", input_service)
	var pose := ShotPose.new()
	var pose_report: Dictionary = pose.call("apply", _flow, ref.call("host"), _cfg)
	printerr("SHOT: mark pose player=%d zoom=%d hud=%d" % [
		int(pose_report.get("player", 0)), int(pose_report.get("zoom", 0)),
		int(pose_report.get("hud", -1))])
	if str(_cfg["steps"]) != "":
		await _run_steps(ref, input, pose)
	else:
		await _run_capture()


## Rebind every save-facing service flow drives to a copy rooted
## in the shot root — the boot smoke's smoke-root discipline
## applied to the whole roster — and return the shot roster.
## Game data is read-only and shared; settings and input hold no
## campaign state and stay the composer's.
func _rebind_to_shot_root() -> Object:
	var loc := host.get("_loc") as LocService
	var game_data := host.get("_game_data") as GameDataService
	var save := SaveService.new(SHOT_ROOT)
	save.bind_loc(loc)
	save.register_core_stores()
	var prog := ProgressionService.new()
	prog.bind(save, game_data)
	var quests := QuestService.new()
	quests.bind(save, game_data, loc)
	quests.register_store()
	quests.bind_progression(prog)
	var combat := CombatService.new()
	combat.bind(game_data)
	var gear := InventoryService.new()
	gear.bind(save, game_data)
	gear.register_store()
	gear.bind_progression(prog)
	gear.bind_settings(host.get("_settings") as SettingsService)
	var making := MakingService.new()
	making.bind(save, game_data)
	making.register_store()
	making.bind_progression(prog)
	making.bind_inventory(gear)
	var hub := HubService.new()
	hub.bind(save, game_data)
	hub.register_store()
	hub.bind_progression(prog)
	hub.bind_inventory(gear)
	var roster := RosterService.new()
	roster.bind(save, game_data)
	_flow.call("bind_save", save)
	_flow.call("bind_progression", prog)
	_flow.call("bind_quests", quests)
	_flow.call("bind_combat", combat)
	_flow.call("bind_inventory", gear)
	_flow.call("bind_making", making)
	_flow.call("bind_hub", hub)
	_flow.call("bind_roster", roster)
	return roster


## The shot campaign's character: created once in the shot root
## and reused across runs, so the title's Play door has exactly
## one character to enter.
func _seed_character(roster: Object) -> String:
	for summary in roster.call("characters"):
		if str((summary as Dictionary).get("name", "")) == SHOT_CHARACTER_NAME:
			return str((summary as Dictionary).get("id", ""))
	var created: Dictionary = roster.call("create_character",
			SHOT_CHARACTER_NAME, SHOT_CHARACTER_CONFIG)
	return str(created.get("character_id", ""))


## The driver passes paths relative to the game root when its
## own root was relative; DirAccess does not resolve those the
## way FileAccess does, so every path the handler hands to
## DirAccess is made absolute against the project root first.
static func _abs(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	return ProjectSettings.globalize_path("res://" + path)


func _run_capture() -> void:
	var tree := get_tree()
	var settle := int(_cfg["settle_ms"])
	if settle > 0:
		await tree.create_timer(settle / 1000.0).timeout
	else:
		await tree.process_frame
	var out := _abs(str(_cfg["out"]))
	if bool(_cfg["nopix"]):
		var guard_fail := _guard_check()
		if guard_fail != "":
			_fail(guard_fail)
			return
		printerr("SHOT: ok=true path=%s nopix=1" % out)
		tree.quit(0)
		return
	var img := await ShotCapture.grab(tree.root)
	var done := ShotCapture.finish_image(img, int(_cfg["scale"]), out)
	if not bool(done.get("ok", false)):
		_fail("capture_failed err=%s" % str(done.get("err", "?")))
		return
	var guard_fail := _guard_check()
	if guard_fail != "":
		_fail(guard_fail)
		return
	printerr("SHOT: ok=true path=%s w=%d h=%d bytes=%d" % [
		out, int(done["w"]), int(done["h"]), int(done["bytes"])])
	tree.quit(0)


func _run_steps(ref: Object, input: Object, pose: Object) -> void:
	var tree := get_tree()
	var loaded := StepRunner.load_steps(str(_cfg["steps"]))
	if loaded.has("err"):
		_fail(str(loaded["err"]))
		return
	var frames_dir := str(_cfg["frames_dir"])
	if frames_dir == "":
		frames_dir = "user://wdb_shot_frames"
	var st := {
		"tree": tree, "ref": ref, "input": input, "texts": StepTexts.new(),
		"pose": pose, "flow": _flow, "frames_dir": _abs(frames_dir),
		"dump_texts": bool(_cfg["texts"]), "nopix": bool(_cfg["nopix"]),
		"scale": int(_cfg["scale"]), "shot_count": 0, "frames": [],
		"checks": [], "last_shot": "", "out": _abs(str(_cfg["out"])),
		"guard_check": Callable(self, "_guard_check"),
	}
	var runner := StepRunner.new()
	var result: Dictionary = await runner.call("run", st, loaded["steps"])
	var code: int = runner.call("finish", st, result)
	tree.quit(code)


func _fail(why: String) -> void:
	printerr("SHOT: ok=false err=%s" % why)
	get_tree().quit(1)


# --- The save guard ----------------------------------------------------------
#
# The player's saves must come out of a shot run byte-identical.
# The signature is every file under the live root as
# path|size|mtime, sorted; the check runs before any success is
# reported (the runner calls it through the finish hook).

func _guard_check() -> String:
	if _guard_root == "":
		return ""
	if _signature(_guard_root) != _guard_signature:
		return "save_guard: the player's saves changed during the shot run"
	return ""


func _signature(root: String) -> String:
	if root == "":
		return ""
	var abs_root := ProjectSettings.globalize_path(root)
	var lines: Array[String] = []
	_signature_walk(abs_root, abs_root, lines)
	lines.sort()
	return "\n".join(lines)


func _signature_walk(dir_path: String, abs_root: String, lines: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for name in dir.get_files():
		var path := dir_path.path_join(name)
		lines.append("%s|%d|%d" % [path.trim_prefix(abs_root),
				FileAccess.get_file_as_bytes(path).size(),
				int(FileAccess.get_modified_time(path))])
	for name in dir.get_directories():
		_signature_walk(dir_path.path_join(name), abs_root, lines)

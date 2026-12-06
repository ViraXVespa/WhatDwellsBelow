extends Object

const Dbg := preload("res://scripts/app/dbg.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")
const CliArgs := preload("res://scripts/app/cli_args.gd")
const DynRes := preload("res://scripts/graphics/dyn_res.gd")
const Crash := preload("res://scripts/app/bug_report/crash_mark.gd")

## MCP helper path, built from parts: the godot_ai addon is gitignored and
## installed per checkout, so no static check may treat it as a resolvable
## resource path. Guarded by ResourceLoader.exists() at the use site.
const MCP_HELPER_PATH: String = "res://addons/godot_ai/runtime/" + "game_helper.gd"

static func _ready(host: Node) -> void:
	if "--mcp" in OS.get_cmdline_user_args() and ResourceLoader.exists(MCP_HELPER_PATH):
		ProjectSettings.set_setting("autoload/_mcp_game_helper", "*" + MCP_HELPER_PATH)
		ProjectSettings.save()
	LocS.setup(CliArgs.args())
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	host.world_action.connect(func(action: String): world_action(host, action))
	host.bal = App.BalanceS.new()
	host.prog = App.ProgressS.new()
	App.Binds.register()
	App.Pad.mode_changed = Callable(App.Boot, "pad_mode_changed")  # plain Callable (ObjectID); a stored lambda crashed at exit
	host.sfx_node = App.SfxS.new()
	host.add_child(host.sfx_node)
	host.tel = App.TelS.new()
	host.playtest = Dbg.make("playtest")
	if host.playtest:
		host.add_child(host.playtest)
	var hook := Dbg.script("web_hook")
	if hook:
		hook.register()
	host.pause_menu = App.PauseS.new()
	host.add_child(host.pause_menu)
	host.recap = App.RecapS.new()
	host.add_child(host.recap)
	host.present = App.PresentS.new()
	host.add_child(host.present)
	host.music = App.MusicS.new()
	host.add_child(host.music)
	host.archives_ui = App.ArchS.new()
	host.add_child(host.archives_ui)
	host.loader = App.LoaderS.new()
	host.add_child(host.loader)
	host.web_pad = App.WebPadS.new()
	host.add_child(host.web_pad)
	host.touch_hud = App.TouchHudS.new()
	host.add_child(host.touch_hud)
	host.get_tree().node_added.connect(host._on_node_added)
	host.get_tree().root.size_changed.connect(host.refresh_ui_text_scale)
	if not Dbg.smoke_active():
		App.Store.load_slot("live")
	Crash.begin(host)
	host.set_zoom(host.cam_zoom)
	host.set_hud_scale(host.hud_scale)
	host.refresh_ui_text_scale()
	host.set_sprite_filter(host.sprite_filter, true)
	App.Disp.apply_saved()
	if Dbg.smoke_active() or "--wdb-debug" in OS.get_cmdline_user_args():
		ensure_debug(host)
	else:
		host.call_deferred("ensure_debug")
	if "--wdb-debug" in OS.get_cmdline_user_args():
		host.call_deferred("_open_debug")
	Dbg.hitch_begin(host)

## Pad mode flipped: repaint every prompt host when the shown scheme changed (lazy loads, as before).
static func pad_mode_changed() -> void:
	var Prompts = load("res://scripts/input/prompts.gd")
	var PView = load("res://scripts/ui/prompt_view.gd")
	if Prompts.dirty():
		PView.pulse()

static func ensure_debug(host: Node) -> void:
	if host.debug != null:
		return
	host.debug = Dbg.make("debug_menu")
	if host.debug:
		host.add_child(host.debug)

static func ensure_anim_browser(host: Node) -> void:
	if host.anim_browser != null:
		return
	host.anim_browser = Dbg.make("anim_browser")  # made on first open (debug menu), not at boot
	if host.anim_browser:
		host.add_child(host.anim_browser)

static func hitstop(host: Node, sec: float) -> void:
	if host.playtest and bool(host.playtest.get("live_running")):
		return
	if sec <= 0.0:
		return
	if Engine.time_scale < 0.5:
		return
	Engine.time_scale = 0.07
	host.get_tree().create_timer(sec, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

static func _process(host: Node, delta: float) -> void:
	App.Pad.tick()
	Dbg.hitch_tick(host, delta)
	DynRes.tick(host)
	# focus release moved to one-shot on menu close / world enter
	App.AppRun.tick(host, delta)

static func _input(host: Node, event: InputEvent) -> void:
	App.Pad.note_event(event)
	if event is InputEventKey:
		App.Binds.learn_letter(event)  # a letter default on a key another action holds (Colemak F on E) falls back
	if App.Disp.handle_input(event):
		host.get_viewport().set_input_as_handled()
		return
	_press_focused(host, event)

## Outside the world (title, splash, fullscreen gate) accept presses the focused button once, on key / button
## down. Taking the event here keeps the GUI's own ui_accept from pressing it a second time on release.
## A press the focused button should take: outside the world, no UI open, a fresh key / pad press
## of interact or accept.
static func _pressable_focused(host: Node, event: InputEvent) -> bool:
	if host.ui_open or host._in_world():
		return false
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if not event.is_pressed() or event.is_echo():
		return false
	return event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")

static func _press_focused(host: Node, event: InputEvent) -> void:
	if not _pressable_focused(host, event):
		return
	var f := host.get_viewport().gui_get_focus_owner()
	if f is BaseButton and not (f as BaseButton).disabled and not (f as BaseButton).toggle_mode:
		(f as BaseButton).pressed.emit()
		host.get_viewport().set_input_as_handled()

static func release_focus_once(host: Node) -> void:
	var vp := host.get_viewport()
	if vp:
		vp.gui_release_focus()

static func _unhandled_input(host: Node, event: InputEvent) -> void:
	App.Pad.note_event(event)
	if host._menu_loading and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("anim_back")):
		host.archive_cancel = true
		host.get_viewport().set_input_as_handled()
		return
	if host._in_world() and not host.ui_open and event.is_action_pressed("inventory"):
		if host.pause_menu and host.pause_menu.has_method("show_inventory"):
			host.pause_menu.show_inventory()
		host.get_viewport().set_input_as_handled()

## The world is busy with something else: not in the world, loading a menu, UI open,
## or the debug menu / recap open.
static func _world_busy(host: Node) -> bool:
	if not host._in_world() or host._menu_loading or host.ui_open:
		return true
	return (host.debug and host.debug.get("open")) or (host.recap and host.recap.get("open"))

static func world_action(host: Node, action: String) -> void:
	if _world_busy(host):
		return
	var scene: Node = App.Touch.scene_host()
	if action == "pause" and host.pause_menu:
		host.pause_menu.toggle()
	elif action == "map_view" and scene and scene.has_method("toggle_map"):
		scene.toggle_map()

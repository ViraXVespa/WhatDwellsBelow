extends Node

const Dbg := preload("res://scripts/app/dbg.gd")
const T := preload("res://scripts/data/tunables.gd")
const Binds := preload("res://scripts/input/binds.gd")
const WebPadS := preload("res://scripts/input/web_pad.gd")
const AppFlow := preload("res://scripts/app/app_flow.gd")
const AppRun := preload("res://scripts/app/app_run.gd")
const AppSet := preload("res://scripts/app/app_set.gd")
const Boot := preload("res://scripts/app/app_boot.gd")

const Bake := preload("res://scripts/app/app_bake.gd")
const Enter := preload("res://scripts/app/enter.gd")
const Def := preload("res://scripts/data/save_store/store_def.gd")
const DEF: Dictionary = Def.DEF  # pref/bank defaults: one home in store_def.gd
var character_type: String = DEF.character_type
var character_chosen: bool = DEF.character_chosen
var last_seen_game_ver: String = DEF.last_seen_game_ver
var weapon := "great_axe"
var cam_zoom: float = DEF.cam_zoom
var hud_scale: float = DEF.hud_scale
var mini_px: float = DEF.mini_px
var mini_opacity: float = DEF.mini_opacity
var mini_zoom: float = DEF.mini_zoom
var mini_zoom_fit: bool = DEF.mini_zoom_fit
var full_map_opacity: bool = DEF.full_map_opacity
var map_toggle_adapt: bool = DEF.map_toggle_adapt
var map_rest_mini: bool = DEF.map_rest_mini
var ui_text_floor := T.UI_TEXT_FLOOR
var ui_text_scale := 1.0
var vol_master: float = DEF.vol_master
var vol_music: float = DEF.vol_music
var vol_sfx: float = DEF.vol_sfx
var sprite_filter: int = DEF.sprite_filter
var sprite_mip_sharp: bool = DEF.sprite_mip_sharp
var sprite_mip_bias: float = DEF.sprite_mip_bias
var display_mode: String = DEF.display_mode
var display_fs_kind: String = DEF.display_fs_kind
var web_fullscreen: bool = DEF.web_fullscreen
var render_scale: float = DEF.render_scale
var target_lock_pref: bool = DEF.target_lock_pref
var danger_gem: bool = DEF.danger_gem
var red_border_glow: bool = DEF.red_border_glow
var menu_fx: bool = DEF.menu_fx
var salvage_dupes: bool = DEF.salvage_dupes
var salvage_finish: float = DEF.salvage_finish
var salvage_fortune: float = DEF.salvage_fortune
var in_dungeon := false:
	set(v):
		if in_dungeon == v:
			return
		in_dungeon = v
		input_changed.emit()
var floor_n := 1
var run_seed := 1
var boss_dead := false
signal bank_changed
signal prompt_changed
signal world_action(action: String)
signal input_changed
var interact_prompt := "":
	set(v):
		if interact_prompt == v:
			return
		interact_prompt = v
		prompt_changed.emit()
var interact_locked := false
var floors_since_named := 99
var quest_named_type := ""
var quest_named_name := ""
var gold := 0
var ore := 0
var wood := 0
var bank_gold: int = DEF.bank_gold:
	set(v):
		if bank_gold == v:
			return
		bank_gold = v
		bank_changed.emit()
var bank_ore: int = DEF.bank_ore:
	set(v):
		if bank_ore == v:
			return
		bank_ore = v
		bank_changed.emit()
var bank_wood: int = DEF.bank_wood:
	set(v):
		if bank_wood == v:
			return
		bank_wood = v
		bank_changed.emit()
var bank_root: int = DEF.bank_root
var run_artifacts: Array[String] = []
var shrine_t := 0.0
var toast_msg := ""
var toast_t := 0.0
var ui_open := false:
	set(v):
		if ui_open == v:
			return
		ui_open = v
		input_changed.emit()
var extracted := false
var clerk_t := -1.0
var mine_hits_landed := 0
var mine_success := 0
var wood_hits_landed := 0
var wood_success := 0
var shop_buys := 0
var shop_spent := 0
var prog
var bal
var sfx_node: Node
var debug
var pause_menu
var recap
var present
var music
var anim_browser
var archives_ui
var playtest
var loader
var touch_hud
var web_pad
var _menu_loading := false
var archive_cancel := false
var archive_job_pid := -1
var tel
var wake_pending := false
var saw_stairs := false
var boss_low := false
var run_hp := -1.0
var adrenaline := false
var adrenaline_xp := 1.0
var run_xp := 0.0
var clock := 0.0
var last_kill := -999.0
var last_style := "str"
var kill_times: Array[float] = []
var _seq := 0
var _seq_timer := 0.0
var _seq_down := false

const TITLE_SCENE := "res://scenes/title.tscn"
const FOUNDATION_SCENE := "res://scenes/foundation.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const CAMP_SCENE := "res://scenes/camp.tscn"

func _ready() -> void:
	Boot._ready(self)

func _on_node_added(n: Node) -> void:
	Enter._on_node_added(self, n)

func ensure_debug() -> void:
	Boot.ensure_debug(self)

func ensure_anim_browser() -> void:
	Boot.ensure_anim_browser(self)

## World props open their screen through App so world code never loads UI scripts.
func open_crystal(spot: Node) -> void:
	(load("res://scripts/ui/crystal_ui.gd") as GDScript).open(spot)

func _open_debug() -> void:
	Enter._open_debug(self)

func save_now() -> void:
	Boot.save_now(self)

func wipe_save() -> void:
	Boot.wipe_save(self)

func ack_game_ver() -> void:
	Boot.ack_game_ver(self)

func enter_dungeon() -> void:
	await AppFlow.enter_dungeon(self)

func _pump_enter_async() -> void:
	await Enter._pump_enter_async(self)

func _bake_camp() -> void:
	Bake._bake_camp(self)

func _after_enter() -> void:
	Enter._after_enter(self)

func go_title() -> void:
	AppFlow.go_title(self)

func go_foundation() -> void:
	AppFlow.go_foundation(self)

func go_camp() -> void:
	AppFlow.go_camp(self)

func play_from_menu() -> void:
	AppFlow.play_from_menu(self)

func _play_from_menu_async() -> void:
	await Enter._play_from_menu_async(self)

func _dungeon_load_timing_async() -> void:
	await Enter._dungeon_load_timing_async(self)

func begin_run() -> void:
	AppRun.begin_run(self)

func go_dungeon() -> void:
	AppRun.go_dungeon(self)

func next_floor() -> void:
	AppRun.next_floor(self)

func notify_boss_dead() -> void:
	AppRun.notify_boss_dead(self)

func set_character(kind: String) -> void:
	if kind != "male" and kind != "female":
		kind = "male"
	character_type = kind
	character_chosen = true

func gain_gold(n: int) -> void:
	n = maxi(0, n)
	if n <= 0:
		return
	gold += n
	if tel:
		tel.gold_gained += n

func gear(key: String) -> float:
	if prog == null:
		return 0.0
	return prog.gear_stat(key)

func sfx(sfx_id: String) -> void:
	if sfx_node and sfx_node.has_method("play"):
		sfx_node.play(sfx_id)

func hitstop(sec: float) -> void:
	Boot.hitstop(self, sec)

func end_run(cond: String, killer := "") -> void:
	AppRun.end_run(self, cond, killer)

func finish_end(cond: String, killer := "") -> void:
	AppRun.finish_end(self, cond, killer)

func set_volume(which: String, v: float) -> void:
	AppSet.set_volume(self, which, v)

func set_zoom(z: float) -> void:
	AppSet.set_zoom(self, z)

func set_hud_scale(v: float) -> void:
	AppSet.set_hud_scale(self, v)

func set_mini_px(v: float) -> void:
	AppSet.set_mini_px(self, v)

func set_mini_opacity(v: float) -> void:
	AppSet.set_mini_opacity(self, v)

func set_mini_zoom(v: float) -> void:
	AppSet.set_mini_zoom(self, v)

func set_mini_zoom_fit(on: bool) -> void:
	AppSet.set_mini_zoom_fit(self, on)

func set_full_map_opacity(on: bool) -> void:
	AppSet.set_full_map_opacity(self, on)

func set_map_toggle_adapt(on: bool) -> void:
	AppSet.set_map_toggle_adapt(self, on)

func set_map_rest_mini(on: bool) -> void:
	AppSet.set_map_rest_mini(self, on)

func set_ui_text_floor(v: float) -> void:
	AppSet.set_ui_text_floor(self, v)

func ui_text_applied() -> float:
	return AppSet.ui_text_applied(self)

func refresh_ui_text_scale() -> void:
	AppSet.refresh_ui_text_scale(self)

func set_sprite_filter(id: int, allow_linear := false) -> void:
	AppSet.set_sprite_filter(self, id, allow_linear)

func set_sprite_mip_sharp(on: bool) -> void:
	AppSet.set_sprite_mip_sharp(self, on)

func set_sprite_mip_bias(v: float) -> void:
	AppSet.set_sprite_mip_bias(self, v)

func on_kill() -> void:
	AppRun.on_kill(self)

func spawn_floor_item(it: Dictionary, pos := Vector3.INF) -> void:
	AppRun.spawn_floor_item(self, it, pos)

func toast(msg: String) -> void:
	if msg == toast_msg and toast_t > 0.35:
		return
	toast_msg = msg
	toast_t = 2.2

func note_clerk() -> void:
	if clerk_t < 0.0:
		clerk_t = clock
	if tel and tel.clerk_t < 0.0:
		tel.clerk_t = tel.duration

func _in_world() -> bool:
	return Enter._in_world(self)

func _process(delta: float) -> void:
	Boot._process(self, delta)

func _input(event: InputEvent) -> void:
	Boot._input(self, event)

func _unhandled_input(event: InputEvent) -> void:
	Boot._unhandled_input(self, event)

func using_pad() -> bool:
	return Boot.using_pad()

func launch_archive(id: String) -> void:
	AppFlow.launch_archive(self, id)

func _launch_archive_async(id: String) -> void:
	await Enter._launch_archive_async(self, id)

func collect_binds() -> Array:
	return Binds.collect()

func apply_binds(rows: Array) -> void:
	Binds.apply(rows)

func reset_binds() -> void:
	Binds.reset()

func wake_web_pad() -> void:
	Boot.wake_web_pad()

func pad_move() -> Vector2:
	return Boot.pad_move()

func pad_aim() -> Vector2:
	return Boot.pad_aim()

func pad_held(action: String) -> bool:
	return Boot.pad_held(action)

func pad_just(action: String) -> bool:
	return Boot.pad_just(action)

func pause_just() -> bool:
	return Boot.pause_just()

func swallow_close_pad() -> void:
	Boot.swallow_close_pad()

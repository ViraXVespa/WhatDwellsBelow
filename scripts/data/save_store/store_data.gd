extends RefCounted

## Collect / apply / fresh-delver save payload.

const LocS := preload("res://scripts/localization/app_loc.gd")
const Norm := preload("res://scripts/data/gear_rules/rules_norm.gd")
const DynRes := preload("res://scripts/graphics/dyn_res.gd")
const Talk := preload("res://scripts/data/talk_lines.gd")
const Dbg := preload("res://scripts/app/dbg.gd")
const BowMode := preload("res://scripts/world/bow_mode.gd")
const Balance := preload("res://scripts/data/balance.gd")
const T := preload("res://scripts/data/tunables.gd")

## Pref/bank defaults live in store_def.gd (a leaf, so balance can read them without loading save code).
const Def := preload("res://scripts/data/save_store/store_def.gd")
const DEF: Dictionary = Def.DEF

static func apply(host: Node, data: Dictionary) -> bool:
	host.character_type = str(data.get("character_type", DEF.character_type))
	host.character_chosen = bool(data.get("character_chosen", DEF.character_chosen))
	host.cam_zoom = float(data.get("cam_zoom", DEF.cam_zoom))
	host.hud_scale = float(data.get("hud_scale", DEF.hud_scale))
	host.mini_px = clampf(round(float(data.get("mini_px", DEF.mini_px))), T.MINI_PX_MIN, T.MINI_PX_MAX)
	host.mini_opacity = clampf(float(data.get("mini_opacity", DEF.mini_opacity)), 0.0, 1.0)
	host.mini_zoom = T.snap_mini_zoom(float(data.get("mini_zoom", DEF.mini_zoom)))
	host.mini_zoom_fit = bool(data.get("mini_zoom_fit", DEF.mini_zoom_fit))
	host.full_map_opacity = bool(data.get("full_map_opacity", DEF.full_map_opacity))
	host.map_toggle_adapt = bool(data.get("map_toggle_adapt", DEF.map_toggle_adapt))
	host.map_rest_mini = bool(data.get("map_rest_mini", DEF.map_rest_mini))
	host.ui_text_floor = float(data.get("ui_text_floor", T.UI_TEXT_FLOOR))
	host.vol_master = float(data.get("vol_master", DEF.vol_master))
	host.vol_music = float(data.get("vol_music", DEF.vol_music))
	host.vol_sfx = float(data.get("vol_sfx", DEF.vol_sfx))
	host.sprite_filter = int(data.get("sprite_filter", DEF.sprite_filter))
	host.sprite_mip_sharp = bool(data.get("sprite_mip_sharp", DEF.sprite_mip_sharp))
	host.sprite_mip_bias = float(data.get("sprite_mip_bias", DEF.sprite_mip_bias))
	host.display_mode = display_mode(str(data.get("display_mode", DEF.display_mode)))
	host.display_fs_kind = fs_kind(str(data.get("display_fs_kind", DEF.display_fs_kind)))
	host.web_fullscreen = bool(data.get("web_fullscreen", DEF.web_fullscreen))
	host.render_scale = DynRes.snap(float(data.get("render_scale", DEF.render_scale)))
	host.bal.aim_line_on = bool(data.get("aim_line_on", DEF.aim_line_on))
	host.bal.aim_line_opacity = float(data.get("aim_line_opacity", DEF.aim_line_opacity))
	host.target_lock_pref = bool(data.get("target_lock_pref", DEF.target_lock_pref))
	host.danger_gem = bool(data.get("danger_gem", DEF.danger_gem))
	host.red_border_glow = bool(data.get("red_border_glow", DEF.red_border_glow))
	host.menu_fx = bool(data.get("menu_fx", DEF.menu_fx))
	BowMode.enabled = bool(data.get("bow_mode", DEF.bow_mode))
	host.salvage_dupes = bool(data.get("salvage_dupes", DEF.salvage_dupes))
	host.salvage_finish = clampf(float(data.get("salvage_finish", DEF.salvage_finish)), 0.5, 1.0)
	host.salvage_fortune = clampf(float(data.get("salvage_fortune", DEF.salvage_fortune)), 0.75, 1.25)
	host.bank_gold = int(data.get("bank_gold", DEF.bank_gold))
	host.bank_ore = int(data.get("bank_ore", DEF.bank_ore))
	host.bank_wood = int(data.get("bank_wood", DEF.bank_wood))
	host.bank_root = int(data.get("bank_root", DEF.bank_root))
	host.last_seen_game_ver = str(data.get("last_seen_game_ver", DEF.last_seen_game_ver))
	LocS.apply_saved(str(data.get("locale", "")))
	return _apply_rest(host, data)

## The rest of a save: progress, binds, prefs. Returns whether an old save carried balance keys
## (code defaults win now; the migrated rewrite drops them).
static func _apply_rest(host: Node, data: Dictionary) -> bool:
	var migrated: bool = data.has("debug_bal") or data.has("bal_rev")
	_debug_overrides(host)
	_apply_prog(host, data)
	_fix_character_chosen(host)
	_apply_binds(host, data)
	_apply_prefs(host)
	if host.has_method("set_sprite_mip_sharp"):
		host.set_sprite_mip_sharp(host.sprite_mip_sharp)
	if host.has_method("set_sprite_mip_bias"):
		host.set_sprite_mip_bias(host.sprite_mip_bias)
	return migrated

static func _apply_prog(host: Node, data: Dictionary) -> void:
	var p: Variant = data.get("prog", {})
	if p is Dictionary:
		host.prog.from_meta(p)
	Norm.normalize_prog(host.prog)
	Talk.from_save(data.get("talk"))

## A save with banked progress or depth was a chosen delver, even if the flag never landed.
static func _fix_character_chosen(host: Node) -> void:
	if host.character_chosen:
		return
	if host.bank_gold > 0 or host.bank_ore > 0 or host.prog.deepest > 1:
		host.character_chosen = true

static func _apply_binds(host: Node, data: Dictionary) -> void:
	var binds: Variant = data.get("binds", [])
	if binds is Array and (binds as Array).size() > 0:
		host.apply_binds(binds)

static func display_mode(raw: String) -> String:
	if raw == "windowed" or raw == "exclusive":
		return raw
	return "borderless"

static func fs_kind(raw: String) -> String:
	if raw == "exclusive":
		return raw
	return "borderless"

static func fresh_delver(host: Node) -> void:
	host.prog.reset_meta()
	Talk.reset()
	Norm.normalize_prog(host.prog)
	host.bank_gold = DEF.bank_gold
	host.bank_ore = DEF.bank_ore
	host.bank_wood = DEF.bank_wood
	host.bank_root = DEF.bank_root
	host.bal = Balance.new()
	Balance.active = host.bal
	host.prog.bal = host.bal
	_debug_overrides(host)
	host.character_type = DEF.character_type
	host.character_chosen = DEF.character_chosen
	host.last_seen_game_ver = DEF.last_seen_game_ver
	host.cam_zoom = DEF.cam_zoom
	host.hud_scale = DEF.hud_scale
	host.mini_px = DEF.mini_px
	host.mini_opacity = DEF.mini_opacity
	host.mini_zoom = DEF.mini_zoom
	host.mini_zoom_fit = DEF.mini_zoom_fit
	host.full_map_opacity = DEF.full_map_opacity
	host.map_toggle_adapt = DEF.map_toggle_adapt
	host.map_rest_mini = DEF.map_rest_mini
	host.ui_text_floor = T.UI_TEXT_FLOOR
	host.vol_master = DEF.vol_master
	host.vol_music = DEF.vol_music
	host.vol_sfx = DEF.vol_sfx
	host.sprite_filter = DEF.sprite_filter
	host.sprite_mip_sharp = DEF.sprite_mip_sharp
	host.sprite_mip_bias = DEF.sprite_mip_bias
	host.display_mode = DEF.display_mode
	host.display_fs_kind = DEF.display_fs_kind
	host.web_fullscreen = DEF.web_fullscreen
	host.target_lock_pref = DEF.target_lock_pref
	host.danger_gem = DEF.danger_gem
	host.red_border_glow = DEF.red_border_glow
	host.menu_fx = DEF.menu_fx
	BowMode.enabled = DEF.bow_mode
	host.salvage_dupes = DEF.salvage_dupes
	host.salvage_finish = DEF.salvage_finish
	host.salvage_fortune = DEF.salvage_fortune
	host.render_scale = DEF.render_scale
	host.reset_binds()
	_apply_prefs(host)

## Debug builds only: user://debug_tunables.json (scripts/debug/tunable_overrides.gd); release never loads it.
static func _debug_overrides(host: Node) -> void:
	var s: GDScript = Dbg.script("tunable_overrides")
	if s:
		s.apply(host.bal)

static func _apply_prefs(host: Node) -> void:
	host.set_volume("master", host.vol_master)
	host.set_volume("music", host.vol_music)
	host.set_volume("sfx", host.vol_sfx)
	if host.has_method("set_zoom"):
		host.set_zoom(host.cam_zoom)
	if host.has_method("set_hud_scale"):
		host.set_hud_scale(host.hud_scale)
	if host.has_method("set_ui_text_floor"):
		host.set_ui_text_floor(host.ui_text_floor)
	if host.has_method("set_sprite_filter"):
		host.set_sprite_filter(host.sprite_filter, true)

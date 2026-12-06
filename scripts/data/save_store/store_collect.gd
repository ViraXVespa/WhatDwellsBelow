extends RefCounted

## Build the save JSON dictionary.

const LocS := preload("res://scripts/localization/app_loc.gd")
const Talk := preload("res://scripts/data/talk_lines.gd")
const BowMode := preload("res://scripts/world/bow_mode.gd")
static func collect(host: Node) -> Dictionary:
	return {
		"v": 1,
		"character_type": host.character_type,
		"character_chosen": host.character_chosen,
		"cam_zoom": host.cam_zoom,
		"hud_scale": host.hud_scale,
		"mini_px": host.mini_px,
		"mini_opacity": host.mini_opacity,
		"mini_zoom": host.mini_zoom,
		"mini_zoom_fit": host.mini_zoom_fit,
		"full_map_opacity": host.full_map_opacity,
		"map_toggle_adapt": host.map_toggle_adapt,
		"map_rest_mini": host.map_rest_mini,
		"ui_text_floor": host.ui_text_floor,
		"vol_master": host.vol_master,
		"vol_music": host.vol_music,
		"vol_sfx": host.vol_sfx,
		"sprite_filter": host.sprite_filter,
		"sprite_mip_sharp": host.sprite_mip_sharp,
		"sprite_mip_bias": host.sprite_mip_bias,
		"display_mode": host.display_mode,
		"display_fs_kind": host.display_fs_kind,
		"web_fullscreen": host.web_fullscreen,
		"render_scale": host.render_scale,
		"aim_line_on": host.bal.aim_line_on,
		"aim_line_opacity": host.bal.aim_line_opacity,
		"target_lock_pref": bool(host.get("target_lock_pref")),
		"danger_gem": bool(host.get("danger_gem")),
		"red_border_glow": bool(host.get("red_border_glow")),
		"menu_fx": bool(host.get("menu_fx")),
		"bow_mode": BowMode.enabled,
		"salvage_dupes": bool(host.get("salvage_dupes")),
		"salvage_finish": float(host.get("salvage_finish")),
		"salvage_fortune": float(host.get("salvage_fortune")),
		"bank_gold": host.bank_gold,
		"bank_ore": host.bank_ore,
		"bank_wood": host.bank_wood,
		"bank_root": host.bank_root,
		"last_seen_game_ver": host.last_seen_game_ver,
		"locale": LocS.current,
		"binds": host.collect_binds(),
		"prog": host.prog.to_meta(),
		"talk": Talk.to_save(),
	}

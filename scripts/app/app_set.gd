extends Object

## Settings cluster split out of App. Facade path stays scripts/app.gd.

const UiText := preload("res://scripts/ui/ui_text.gd")
const T := preload("res://scripts/data/tunables.gd")
const SpriteFilt := preload("res://scripts/world/sprite_filter.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")

static func set_volume(host: Node, which: String, v: float) -> void:
	# Delegate volume handling to specialized helpers.
	v = clampf(v, 0.0, 1.0)
	match which:
		"master":
			set_master_volume(host, v)
		"music":
			set_music_volume(host, v)
		"sfx":
			set_sfx_volume(host, v)
		_:
			return

static func set_master_volume(host: Node, v: float) -> void:
	# Master volume controls overall engine bus and cascades to other helpers.
	host.vol_master = v
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, v)))
	if host.music and host.music.has_method("_apply_vol"):
		host.music._apply_vol()
	if host.sfx_node and host.sfx_node.has_method("_apply_vol"):
		host.sfx_node._apply_vol()

static func set_music_volume(host: Node, v: float) -> void:
	host.vol_music = v
	if host.music and host.music.has_method("_apply_vol"):
		host.music._apply_vol()

static func set_sfx_volume(host: Node, v: float) -> void:
	host.vol_sfx = v
	if host.sfx_node and host.sfx_node.has_method("_apply_vol"):
		host.sfx_node._apply_vol()
	elif host.sfx_node:
		for c in host.sfx_node.get_children():
			if c is AudioStreamPlayer:
				(c as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, host.vol_sfx * host.vol_master))

static func set_zoom(host: Node, z: float) -> void:
	host.cam_zoom = clampf(z, T.ZOOM_MIN, T.ZOOM_MAX)
	var p: Node = host.get_tree().get_first_node_in_group("player")
	if p:
		var rig: Variant = p.get("rig")
		if rig and rig.has_method("apply_zoom"):
			rig.apply_zoom(host.cam_zoom)

static func set_hud_scale(host: Node, v: float) -> void:
	host.hud_scale = clampf(v, 0.7, 1.4)

static func set_mini_px(host: Node, v: float) -> void:
	host.mini_px = clampf(round(v), T.MINI_PX_MIN, T.MINI_PX_MAX)
	_poke_map(host)

static func set_mini_opacity(host: Node, v: float) -> void:
	host.mini_opacity = clampf(v, 0.0, 1.0)
	_poke_map(host)

static func set_mini_zoom(host: Node, v: float) -> void:
	host.mini_zoom = T.snap_mini_zoom(v)
	_poke_map(host)

static func set_mini_zoom_fit(host: Node, on: bool) -> void:
	host.mini_zoom_fit = on
	_poke_map(host)

static func set_full_map_opacity(host: Node, on: bool) -> void:
	host.full_map_opacity = on
	_poke_map(host)

static func set_map_toggle_adapt(host: Node, on: bool) -> void:
	host.map_toggle_adapt = on

static func set_map_rest_mini(host: Node, on: bool) -> void:
	host.map_rest_mini = on

static func _poke_map(host: Node) -> void:
	if not host.in_dungeon:
		return
	var scene: Node = Touch.scene_host()
	if scene and scene.has_method("sync_map_view"):
		scene.sync_map_view()

static func set_ui_text_floor(host: Node, v: float) -> void:
	host.ui_text_floor = UiText.clamp_floor(v)
	refresh_ui_text_scale(host)

static func ui_text_applied(host: Node) -> float:
	return host.ui_text_scale

static func refresh_ui_text_scale(_host: Node) -> void:
	UiText.refresh()

static func set_sprite_filter(host: Node, id: int, allow_linear: bool = false) -> void:
	host.sprite_filter = SpriteFilt.clamp_id(id, allow_linear)
	SpriteFilt.apply_tree()

static func set_sprite_mip_sharp(host: Node, on: bool) -> void:
	host.sprite_mip_sharp = on
	SpriteFilt.apply_tree()

static func set_sprite_mip_bias(host: Node, v: float) -> void:
	host.sprite_mip_bias = clampf(v, -2.0, 2.0)
	SpriteFilt.apply_tree()

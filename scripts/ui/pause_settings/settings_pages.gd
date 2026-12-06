extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const MenuUtil := preload("res://scripts/ui/pause_menu/menu_util.gd")
const T := preload("res://scripts/data/tunables.gd")
const View := preload("res://scripts/ui/split_menu/split_menu_view.gd")
const SpriteFilt := preload("res://scripts/world/sprite_filter.gd")
const Disp := preload("res://scripts/display_mode.gd")
const DynRes := preload("res://scripts/graphics/dyn_res.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func page_audio(host: Node) -> void:
	_slider(host, LocS.translate("settings_pages.master_volume"), float(App.vol_master), Vector3(0.0, 1.0, 0.01), func(v: float) -> void: App.set_volume("master", v))
	_slider(host, LocS.translate("settings_pages.music_volume"), float(App.vol_music), Vector3(0.0, 1.0, 0.01), func(v: float) -> void: App.set_volume("music", v))
	_slider(host, LocS.translate("settings_pages.sfx_volume"), float(App.vol_sfx), Vector3(0.0, 1.0, 0.01), func(v: float) -> void: App.set_volume("sfx", v))

static func page_graphics(host: Node) -> void:
	var filt: int = SpriteFilt.clamp_id(int(App.sprite_filter), false)
	var mips_on: bool = SpriteFilt.mips_on(filt)
	var aniso_on: bool = SpriteFilt.aniso_on(filt)
	var cap: Label = ThemeS.lab(LocS.translate("settings_pages.sprite_filtering"), 20, ThemeS.INK)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.info_box.add_child(cap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	var mips: CheckBox = _check("Mipmaps", mips_on, func(on: bool) -> void:
		_set_filter(host, on, on and aniso_on)
	)
	var aniso: CheckBox = _check("Anisotropic", aniso_on, func(on: bool) -> void:
		_set_filter(host, true, on)
	)
	aniso.disabled = not mips_on
	row.add_child(mips)
	row.add_child(aniso)
	host.info_box.add_child(row)
	host.info_btns.append(mips)
	host.info_btns.append(aniso)
	_slider(host, LocS.translate("settings_pages.camera_zoom"), float(App.cam_zoom), Vector3(T.ZOOM_MIN, T.ZOOM_MAX, 0.05), func(v: float) -> void:
		if App.has_method("set_zoom"):
			App.set_zoom(v)
		else:
			App.cam_zoom = v
	)
	var gem_on: bool = bool(App.get("danger_gem"))
	var gem_box: CheckBox = _check(LocS.translate("settings_pages.danger_gem"), gem_on, func(on: bool) -> void:
		App.danger_gem = on
		if App.has_method("save_now"):
			App.save_now()
	)
	_add_check_centered(host, gem_box)
	if Disp.uses_desktop_modes():
		View.add_page_btn(host, ThemeS.btn(Disp.desktop_label(), func() -> void:
			Disp.cycle_desktop()
			host.split_build_page("graphics")
			View.apply_col(host)
			View.focus_col(host)
		))
	elif Disp.uses_web_fs_toggle():
		View.add_page_btn(host, ThemeS.btn(Disp.web_label(), func() -> void:
			Disp.toggle_web_fullscreen()
			host.split_build_page("graphics")
			View.apply_col(host)
			View.focus_col(host)
		))
	View.add_page_btn(host, ThemeS.btn(LocS.translate("settings_pages.render_scale") % _scale_label(float(App.render_scale)), func() -> void:
		var opts: Array[float] = T.RENDER_SCALE_OPTS
		var i: int = opts.find(DynRes.snap(float(App.render_scale)))
		App.render_scale = opts[(i + 1) % opts.size()]
		App.save_now()
		host.split_build_page("graphics")
		View.apply_col(host)
		View.focus_col(host)
	))
	var aim_on: bool = bool(App.bal.aim_line_on)
	View.add_page_btn(host, ThemeS.btn(LocS.translate("settings_pages.aim_line") % ("On" if aim_on else LocS.translate("settings_pages.off")), func() -> void:
		App.bal.aim_line_on = not App.bal.aim_line_on
		App.save_now()
		host.split_build_page("graphics")
		View.apply_col(host)
		View.focus_col(host)
	))
	_slider(host, LocS.translate("settings_pages.aim_line_opacity"), float(App.bal.aim_line_opacity), Vector3(0.05, 1.0, 0.05), func(v: float) -> void:
		App.bal.aim_line_opacity = v
	)

static func _span_slider(host: Node, title: String, value: float, lo: float, mid: float, hi: float, text_of: Callable, on_value: Callable) -> void:
	var t0: float = T.t_from_span(value, lo, mid, hi)
	var shell: VBoxContainer = MenuUtil.slider_row(host, title, t0, 0.0, 1.0, 0.001, func(t: float) -> void:
		on_value.call(T.span_from_t(t, lo, mid, hi))
	, true, 640.0, func(t: float) -> String:
		return str(text_of.call(T.span_from_t(t, lo, mid, hi)))
	)
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.info_box.add_child(shell)
	var sl: HSlider = shell.get_child(shell.get_child_count() - 1) as HSlider
	if sl:
		host.info_btns.append(sl)

static func _scale_label(v: float) -> String:
	return LocS.translate("settings_pages.auto") if DynRes.snap(v) <= 0.0 else "%.1f" % v

static func _set_filter(host: Node, mips_on: bool, aniso_on: bool) -> void:
	var id: int = SpriteFilt.from_flags(mips_on, aniso_on)
	App.set_sprite_filter(id, false)
	App.save_now()
	host.split_build_page("graphics")
	View.apply_col(host)
	View.focus_col(host)

static func _focus_named(host: Node, title: String) -> void:
	var btns: Variant = host.get("info_btns")
	if not (btns is Array):
		View.focus_col(host)
		return
	for raw: Variant in btns:
		if raw is BaseButton and str((raw as BaseButton).text) == title:
			var b: BaseButton = raw
			if is_instance_valid(b) and b.is_inside_tree() and b.focus_mode != Control.FOCUS_NONE:
				b.grab_focus()
				return
	View.focus_col(host)

## lo_hi_step is (lo, hi, step).
static func _slider(host: Node, title: String, value: float, lo_hi_step: Vector3, on_change: Callable) -> void:
	var shell: VBoxContainer = MenuUtil.slider_row(host, title, value, lo_hi_step.x, lo_hi_step.y, lo_hi_step.z, on_change, false, 640.0)
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.info_box.add_child(shell)
	var sl: HSlider = shell.get_child(shell.get_child_count() - 1) as HSlider
	if sl:
		host.info_btns.append(sl)

static func _check(title: String, on: bool, on_change: Callable) -> CheckBox:
	var b := CheckBox.new()
	b.text = title
	ThemeS.skin_check(b)
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_ALL
	b.toggled.connect(on_change)
	return b

static func _add_check_centered(host: Node, b: CheckBox) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	host.info_box.add_child(row)
	host.info_btns.append(b)

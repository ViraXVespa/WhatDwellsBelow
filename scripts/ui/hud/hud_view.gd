extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const UiText := preload("res://scripts/ui/ui_text.gd")
const T := preload("res://scripts/data/tunables.gd")
const BIBLE_MALE := preload("res://assets/ui/hud/portrait_male.png")
const BIBLE_FEMALE := preload("res://assets/ui/hud/portrait_female.png")
const Portrait := preload("res://scripts/ui/hud/view_portrait.gd")
const Widgets := preload("res://scripts/ui/hud/view_widgets.gd")
const Build := preload("res://scripts/ui/hud/view_build.gd")
const BAR_INSET := Widgets.BAR_INSET
const STRIP_INK := Widgets.STRIP_INK
static func build(host: CanvasLayer) -> void:
	Build._build_border(host)
	Build._build_strip(host)
	Build._build_bars(host)
	Build._build_prompt_toast(host)
	Build._build_boss_mini(host)
	layout(host)
	load_portrait(host)

static func layout(host: CanvasLayer) -> void:
	var sc: float = App.hud_scale * UiText.play_scale()
	var vp: Vector2 = host.get_viewport().get_visible_rect().size
	var side: float = clampf(float(App.mini_px), T.MINI_PX_MIN, T.MINI_PX_MAX)
	var frame_px: float = T.MINI_BORDER
	host.strip.scale = Vector2(sc, sc)
	host.strip.position = Vector2(host.MARGIN, 16)
	host.mini_map.size = Vector2(side, side)
	host.mini_frame.position = Vector2(-frame_px, -frame_px)
	host.mini_frame.size = Vector2(side + frame_px * 2.0, side + frame_px * 2.0)
	host.mini_wrap.modulate.a = clampf(float(App.mini_opacity), 0.0, 1.0)
	host.mini_wrap.scale = Vector2(sc, sc)
	host.mini_wrap.position = Vector2(vp.x - host.MARGIN - (side + frame_px) * sc, 16)
	host.toast.scale = Vector2(sc, sc)
	host.toast.position = Vector2(host.MARGIN, 16 + (host.STRIP_H + 28.0) * sc + 8)
	host.boss_wrap.scale = Vector2(sc, sc)
	host.boss_wrap.position = Vector2(host.MARGIN, host.toast.position.y + 32 * sc)
	var under: float = host.mini_wrap.position.y + (side + frame_px) * sc + 4.0
	host.fps_lab.scale = Vector2(sc, sc)
	host.fps_lab.position = Vector2(host.mini_wrap.position.x, under)
	host.look_lab.scale = Vector2(sc, sc)
	host.look_lab.position = Vector2(host.mini_wrap.position.x, under + 24.0 * sc)

static func load_portrait(host: CanvasLayer) -> void:
	# Center cell of the live bible lock. _src is gdignored, so the runtime path is the asset copy.
	var kind: String = str(App.character_type)
	var tex: Texture2D = _bible(kind)
	if tex == null:
		push_error("HUD portrait bible missing: %s" % kind)
		host.portrait_path = ""
		host.portrait.texture = null
		return
	if kind == host.portrait_path and host.portrait.texture != null:
		return
	host.portrait_path = kind
	host._wound_key = -1
	var raw: Image = tex.get_image()
	if raw == null or raw.is_empty():
		push_error("HUD portrait bible has no pixels: %s" % kind)
		host.portrait.texture = null
		return
	var img: Image = raw.duplicate()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var face: Image = Portrait._fit_square(Portrait._key_plate(Portrait._center_cell(img)), int(host.PORTRAIT_PX))
	host.portrait.texture = ImageTexture.create_from_image(face)

static func _bible(kind: String) -> Texture2D:
	if kind == "female":
		return BIBLE_FEMALE
	if kind == "male":
		return BIBLE_MALE
	return null

static func fit_prompt_back(host: CanvasLayer) -> void:
	var back: ColorRect = host.prompt_back
	var row: HBoxContainer = host.prompt_row
	if back == null or row == null or row.get_child_count() == 0:
		if back != null:
			back.visible = false
		return
	var used: Vector2 = row.get_combined_minimum_size()
	back.visible = true
	back.position = row.position - Vector2(4, 2)
	back.size = Vector2(minf(used.x + 8.0, row.size.x), maxf(used.y, row.size.y) + 4.0)

static func paint_wounds(host: CanvasLayer, frac: float) -> void:
	if host.wound == null:
		return
	var key: int = 0 if frac > 0.88 else int(round(frac * 40.0))
	if key == host._wound_key and host.wound.texture != null:
		return
	host._wound_key = key
	var side: int = int(host.PORTRAIT_PX)
	var img: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if frac <= 0.88:
		Portrait._draw_wounds(img, frac)
	if host.wound.texture is ImageTexture:
		(host.wound.texture as ImageTexture).set_image(img)
	else:
		host.wound.texture = ImageTexture.create_from_image(img)
	host.wound.visible = frac <= 0.88

static func paint_border(host: CanvasLayer, frac: float) -> void:
	if host.border == null:
		return
	var strength: float = 0.0
	if bool(App.red_border_glow) and frac <= 0.5:
		strength = lerpf(0.22, 1.0, clampf((0.5 - frac) / 0.5, 0.0, 1.0))
	host.border.visible = strength > 0.0
	if strength <= 0.0:
		return
	host.border.modulate = Color(1, 1, 1, strength)
	var vp: Vector2 = host.get_viewport().get_visible_rect().size
	var depth: float = lerpf(56.0, 168.0, strength)
	host.border.position = Vector2.ZERO
	host.border.size = vp
	host.border_top.position = Vector2.ZERO
	host.border_top.size = Vector2(vp.x, depth)
	host.border_bottom.position = Vector2(0, vp.y - depth)
	host.border_bottom.size = Vector2(vp.x, depth)
	host.border_left.position = Vector2.ZERO
	host.border_left.size = Vector2(depth, vp.y)
	host.border_right.position = Vector2(vp.x - depth, 0)
	host.border_right.size = Vector2(depth, vp.y)

static func meter(owner: Control, pos: Vector2, sz: Vector2, col: Color, metal := true) -> ColorRect:
	return Widgets.meter(owner, pos, sz, col, metal)

static func lab(owner: Node, pos: Vector2, sz: Vector2, fs: int, over_world: bool = false) -> Label:
	return Widgets.lab(owner, pos, sz, fs, over_world)

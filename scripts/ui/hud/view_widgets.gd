extends Object

## Split from hud_view.gd: meter, lab, _tex....

const ThemeS := preload("res://scripts/ui/theme.gd")

const BAR_TEX := "res://assets/ui/hud/bar.png"
const BAR_INSET := 3.0
const STRIP_INK := Color(0.93, 0.88, 0.76)

## HUD chrome. Host is the CanvasLayer at scripts/ui/hud.gd.

static func meter(owner: Control, pos: Vector2, sz: Vector2, col: Color, metal := true) -> ColorRect:
	if metal:
		var frame := _patch(BAR_TEX, Rect2(pos, sz), Vector4i(10, 4, 10, 4))
		owner.add_child(frame)
	else:
		var back := ColorRect.new()
		back.color = Color(0.55, 0.42, 0.30, 1)
		back.position = pos
		back.size = sz
		owner.add_child(back)
	var fill := ColorRect.new()
	fill.color = col
	var inset: float = BAR_INSET if metal else 0.0
	fill.position = pos + Vector2(inset, inset)
	fill.size = sz - Vector2(inset * 2.0, inset * 2.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner.add_child(fill)
	return fill

static func lab(owner: Node, pos: Vector2, sz: Vector2, fs: int, over_world: bool = false) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fs)
	var col: Color = Color(0.95, 0.90, 0.78) if over_world else STRIP_INK
	l.add_theme_color_override("font_color", col)
	if not over_world:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.85))
		l.add_theme_constant_override("outline_size", 2)
	if over_world:
		l.add_theme_color_override("font_outline_color", ThemeS.PROMPT_OUTLINE)
		l.add_theme_constant_override("outline_size", ThemeS.PROMPT_OUTLINE_SIZE)
	owner.add_child(l)
	return l

static func _tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		push_error("HUD art missing: %s" % path)
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		push_error("HUD art failed to load: %s" % path)
	return tex

static func _patch(path: String, rect: Rect2, margins: Vector4i, tile: bool = false) -> NinePatchRect:
	var patch := NinePatchRect.new()
	patch.texture = _tex(path)
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	patch.patch_margin_left = margins.x
	patch.patch_margin_top = margins.y
	patch.patch_margin_right = margins.z
	patch.patch_margin_bottom = margins.w
	if tile:
		patch.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
		patch.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	patch.position = rect.position
	patch.size = rect.size
	return patch

static func _icon(parent_ctrl: Control, pos: Vector2, tex: Texture2D) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.position = pos
	icon.size = Vector2(28, 28)
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_ctrl.add_child(icon)
	return icon

static func _sweep(parent_ctrl: Control, icon: TextureRect) -> TextureProgressBar:
	var bar: TextureProgressBar = TextureProgressBar.new()
	bar.position = icon.position
	bar.size = icon.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	bar.radial_initial_angle = 0.0
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = 0.0
	bar.texture_progress = _veil()
	bar.tint_progress = Color(0.02, 0.0, 0.03, 0.78)
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar.visible = false
	parent_ctrl.add_child(bar)
	return bar

static func _veil() -> Texture2D:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)

static func _edge(host: CanvasLayer, edge: String) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = _vignette(edge)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	host.border.add_child(rect)
	return rect

static func _vignette(edge: String) -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.75, 0.0, 0.02, 0.0))
	g.set_color(1, Color(0.9, 0.02, 0.03, 0.95))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	if edge == "top":
		tex.fill_from = Vector2(0, 1)
		tex.fill_to = Vector2(0, 0)
	elif edge == "bottom":
		tex.fill_from = Vector2(0, 0)
		tex.fill_to = Vector2(0, 1)
	elif edge == "left":
		tex.fill_from = Vector2(1, 0)
		tex.fill_to = Vector2(0, 0)
	else:
		tex.fill_from = Vector2(0, 0)
		tex.fill_to = Vector2(1, 0)
	return tex

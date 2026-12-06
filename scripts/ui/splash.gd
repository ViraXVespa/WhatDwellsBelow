extends Control

## Credit splash. Portrait + Grok / xAI marks. Locked line lives in the card.

const PORTRAIT := "res://assets/ui/vira_profile.jpg"
const LOGO_GROK := "res://assets/ui/logo_grok.png"
const LOGO_XAI := "res://assets/ui/logo_xai.png"
const TAG := "res://assets/ui/splash_shamelessly.png"

const ThemeS := preload("res://scripts/ui/theme.gd")
const Prompts := preload("res://scripts/input/prompts.gd")

var _done := false
var fade: ColorRect
var card: Control
var _cont: Label
var _t := 0.0

func _ready() -> void:
	ThemeS.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var void_bg := ColorRect.new()
	ThemeS.fill(void_bg)
	void_bg.color = Color(0.03, 0.01, 0.05, 1)
	add_child(void_bg)

	var portrait := TextureRect.new()
	ThemeS.fill(portrait)
	portrait.anchor_right = 0.46
	portrait.offset_right = 0.0
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(PORTRAIT):
		portrait.texture = load(PORTRAIT)
	add_child(portrait)

	var shade := ColorRect.new()
	ThemeS.fill(shade)
	shade.anchor_left = 0.46
	shade.offset_left = 0.0
	shade.color = Color(0.03, 0.01, 0.05, 0.82)
	add_child(shade)

	var edge := ColorRect.new()
	edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	edge.anchor_left = 0.46
	edge.anchor_right = 0.46
	edge.offset_left = -2.0
	edge.offset_right = 2.0
	edge.color = Color(0.72, 0.18, 0.62, 0.55)
	add_child(edge)

	card = VBoxContainer.new()
	card.anchor_left = 0.50
	card.anchor_right = 0.96
	card.anchor_top = 0.18
	card.anchor_bottom = 0.84
	card.offset_left = 0.0
	card.offset_right = 0.0
	card.offset_top = 0.0
	card.offset_bottom = 0.0
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 14)
	add_child(card)

	card.add_child(_lab(tr("splash.a_viraxvespa_production"), 20, Color(0.78, 0.62, 0.86)))
	card.add_child(_credit())

	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_CENTER
	marks.add_theme_constant_override("separation", 56)
	marks.custom_minimum_size = Vector2(0, 110)
	card.add_child(marks)
	marks.add_child(_mark(LOGO_GROK, "GROK"))
	marks.add_child(_mark(LOGO_XAI, "xAI"))

	_cont = _lab(Prompts.fmt(tr("splash.a_start_to_continue")), 16, Color(0.7, 0.68, 0.74, 0.8))
	card.add_child(_cont)

	fade = ColorRect.new()
	ThemeS.fill(fade)
	fade.color = Color(0, 0, 0, 1)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	card.modulate.a = 0.0

	if App and App.has_method("wake_web_pad"):
		call_deferred("_wake")

	var args := OS.get_cmdline_user_args()
	if "--wdb-phase9-smoke" in args:
		printerr("P9: splash_graffiti=Shamelessly Vibecoded with Grok")

func _wake() -> void:
	App.wake_web_pad()

func _mark(path: String, caption: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(84, 84)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(path):
		icon.texture = load(path)
	box.add_child(icon)
	box.add_child(_lab(caption, 16, Color(0.86, 0.82, 0.9)))
	return box

func _credit() -> Control:
	var shell := Control.new()
	shell.custom_minimum_size = Vector2(0, 216)
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := _lab(tr("splash.proudly_vibecoded_with_grok"), 40, Color(0.98, 0.86, 0.38))
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -58.0
	line.offset_bottom = 0.0
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shell.add_child(line)
	var strike := StrikeBar.new()
	strike.line = line
	strike.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strike.offset_top = -58.0
	strike.offset_bottom = 0.0
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(strike)
	if ResourceLoader.exists(TAG):
		var tag := TextureRect.new()
		tag.texture = load(TAG)
		tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.set_anchors_preset(Control.PRESET_TOP_WIDE)
		tag.anchor_left = 0.0
		tag.anchor_right = 0.58
		tag.offset_left = -93.0
		tag.offset_right = -19.0
		tag.offset_top = 103.0
		tag.offset_bottom = 223.0
		tag.pivot_offset = Vector2(48, 40)
		tag.rotation_degrees = -7.0
		shell.add_child(tag)
	else:
		var tag := _lab(tr("splash.shamelessly"), 52, Color(1.0, 0.32, 0.62))
		tag.rotation_degrees = -8.0
		tag.position = Vector2(-79, 87)
		shell.add_child(tag)
	return shell

class StrikeBar extends Control:
	var line: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_notify_transform(true)
		call_deferred("queue_redraw")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSFORM_CHANGED:
			queue_redraw()

	func _strike_font() -> Font:
		var font: Font = line.get_theme_font("font")
		if font == null:
			font = ThemeDB.fallback_font
		if font == null:
			font = get_theme_default_font()
		return font

	func _draw() -> void:
		if line == null or not is_instance_valid(line):
			return
		var font: Font = _strike_font()
		if font == null:
			return
		var fs: int = line.get_theme_font_size("font_size")
		if fs <= 0:
			fs = 40
		var proud: Vector2 = font.get_string_size("Proudly", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var full: Vector2 = font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		if full.x <= 1.0 or proud.x <= 1.0:
			return
		_draw_strike(font, fs, proud, full)

	func _draw_strike(font: Font, fs: int, proud: Vector2, full: Vector2) -> void:
		var origin := line.global_position - global_position
		var text_top := 0.0
		if line.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
			text_top = (line.size.y - full.y) * 0.5
		elif line.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
			text_top = line.size.y - full.y
		var x0: float = origin.x + (line.size.x - full.x) * 0.5
		var x1: float = x0 + proud.x
		var y: float = origin.y + text_top + font.get_ascent(fs) * 0.62 + 5.0
		var col := Color(0.92, 0.16, 0.46, 0.95)
		draw_line(Vector2(x0 - 4.0, y - 2.0), Vector2(x1 + 4.0, y + 1.0), col, 5.0, true)
		draw_line(Vector2(x0 - 2.0, y + 3.0), Vector2(x1 + 2.0, y + 2.0), Color(0.12, 0.03, 0.08, 0.9), 2.8, true)

func _lab(text: String, font_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", ThemeS.font_px(font_px))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	l.add_theme_constant_override("outline_size", 8 if font_px >= 28 else 5)
	return l

func _process(delta: float) -> void:
	_t += delta
	if _cont:
		_cont.text = Prompts.fmt(tr("splash.a_start_to_continue"))
	if _t < 0.7:
		fade.color.a = 1.0 - _t / 0.7
		card.modulate.a = clampf(_t / 0.45, 0.0, 1.0)
	elif _t < 4.0:
		fade.color.a = 0.0
		card.modulate.a = 1.0
	elif _t < 4.7:
		var u := (_t - 4.0) / 0.7
		fade.color.a = u
		card.modulate.a = 1.0 - u
	else:
		_advance()
	if App != null:
		if App.has_method("pad_just") and (App.pad_just("interact") or App.pad_just("pause")):
			_advance()

func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_advance()
		get_viewport().set_input_as_handled()

func _advance() -> void:
	if _done:
		return
	_done = true
	App.go_title()

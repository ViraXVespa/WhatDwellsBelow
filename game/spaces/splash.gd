class_name SplashScreen
extends Control

## The credit splash (design/content/audio-visual-splash.md,
## CM-ui-splash) — the boot sequence's step before the title:
## boot → (the web fullscreen gate, web builds only) → splash →
## title.
##
## The composition is the design's: the portrait on the left;
## on the right, the production line, the credit — "Proudly"
## struck through and "Shamelessly" tagged over it in graffiti,
## so the phrase reads "Shamelessly Vibecoded with Grok" — and
## the Grok / xAI marks. The timing is the design's baseline,
## carried from the demo's live splash: fade in 0.7 s, hold
## until t = 4.0 s, fade out 0.7 s. Skip on interact / pause /
## accept / click, at any point, straight to the title.
##
## Services arrive through setup(), as flow stages every space;
## the screen holds no state beyond its own clock. skip() is
## the seam the boot smoke drives (the recap screen's pattern).

signal finished

const PORTRAIT := "res://assets/branding/vira_profile.jpg"
const LOGO_GROK := "res://assets/branding/logo_grok.png"
const LOGO_XAI := "res://assets/branding/logo_xai.png"
const TAG := "res://assets/branding/splash_shamelessly.png"

const FADE_IN := 0.7
const HOLD_UNTIL := 4.0
const FADE_OUT := 0.7

var _flow: FlowService
var _loc: LocService
var _input: InputService
var _done := false
var _t := 0.0
var _fade: ColorRect
var _card: VBoxContainer
var _chip_accept: Label
var _chip_pause: Label


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	_input = _flow.input_service()
	mouse_filter = Control.MOUSE_FILTER_STOP

	var void_bg := ColorRect.new()
	_fill(void_bg)
	void_bg.color = Color(0.03, 0.01, 0.05, 1)
	add_child(void_bg)

	var portrait := TextureRect.new()
	_fill(portrait)
	portrait.anchor_right = 0.46
	portrait.offset_right = 0.0
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(PORTRAIT):
		portrait.texture = load(PORTRAIT)
	add_child(portrait)

	var shade := ColorRect.new()
	_fill(shade)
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

	_card = VBoxContainer.new()
	_card.anchor_left = 0.50
	_card.anchor_right = 0.96
	_card.anchor_top = 0.18
	_card.anchor_bottom = 0.84
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_theme_constant_override("separation", 14)
	add_child(_card)

	_card.add_child(_lab(_loc.text("splash.production"), 20,
			Color(0.78, 0.62, 0.86)))
	_card.add_child(_credit())

	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_CENTER
	marks.add_theme_constant_override("separation", 56)
	marks.custom_minimum_size = Vector2(0, 110)
	_card.add_child(marks)
	marks.add_child(_mark(LOGO_GROK, "GROK"))
	marks.add_child(_mark(LOGO_XAI, "xAI"))

	_card.add_child(_hint())

	_fade = ColorRect.new()
	_fill(_fade)
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_card.modulate.a = 0.0


## The smoke seam and the skip input's shared door: finish now,
## whatever the clock says.
func skip() -> void:
	_finish()


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _input != null and _input.prompts().dirty():
		_refresh_hint()
	if _t < FADE_IN:
		_fade.color.a = 1.0 - _t / FADE_IN
		_card.modulate.a = clampf(_t / 0.45, 0.0, 1.0)
	elif _t < HOLD_UNTIL:
		_fade.color.a = 0.0
		_card.modulate.a = 1.0
	elif _t < HOLD_UNTIL + FADE_OUT:
		var u := (_t - HOLD_UNTIL) / FADE_OUT
		_fade.color.a = u
		_card.modulate.a = 1.0 - u
	else:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("ui_accept") \
			or event.is_action_pressed("use") \
			or event.is_action_pressed("pause"):
		_finish()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish()
		get_viewport().set_input_as_handled()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _credit() -> Control:
	var shell := Control.new()
	shell.custom_minimum_size = Vector2(0, 216)
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := _lab(_loc.text("splash.credit_line"), 40,
			Color(0.98, 0.86, 0.38))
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
		var fallback := _lab(_loc.text("splash.shamelessly"), 52,
				Color(1.0, 0.32, 0.62))
		fallback.rotation_degrees = -8.0
		fallback.position = Vector2(-79, 87)
		shell.add_child(fallback)
	return shell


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


## The continue hint, in the footer law's shape (menus-and-hud.md):
## glyph chips from the input system's Prompts facade, the verb
## as plain text — glyphs are never baked into a string.
func _hint() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_chip_accept = _lab("", 16, Color(0.7, 0.68, 0.74, 0.8))
	row.add_child(_chip_accept)
	row.add_child(_lab("/", 16, Color(0.7, 0.68, 0.74, 0.8)))
	_chip_pause = _lab("", 16, Color(0.7, 0.68, 0.74, 0.8))
	row.add_child(_chip_pause)
	row.add_child(_lab(_loc.text("splash.to_continue"), 16,
			Color(0.7, 0.68, 0.74, 0.8)))
	_refresh_hint()
	return row


func _refresh_hint() -> void:
	if _input == null:
		return
	_chip_accept.text = "[%s]" % _input.prompts().chip("ui_accept")
	_chip_pause.text = "[%s]" % _input.prompts().chip("pause")


func _lab(text: String, font_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	l.add_theme_constant_override("outline_size", 8 if font_px >= 28 else 5)
	return l


func _fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The strike through "Proudly": a bar drawn over the credit
## line's first word, measured from the line's own font, so the
## vandalism lands on the word whatever the language or scale.
class StrikeBar:
	extends Control

	var line: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_notify_transform(true)
		call_deferred("queue_redraw")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSFORM_CHANGED:
			queue_redraw()

	func _draw() -> void:
		if line == null or not is_instance_valid(line):
			return
		var font: Font = line.get_theme_font("font")
		if font == null:
			font = ThemeDB.fallback_font
		if font == null:
			return
		var fs: int = line.get_theme_font_size("font_size")
		if fs <= 0:
			fs = 40
		var proud: Vector2 = font.get_string_size("Proudly",
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var full: Vector2 = font.get_string_size(line.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		if full.x <= 1.0 or proud.x <= 1.0:
			return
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
		draw_line(Vector2(x0 - 4.0, y - 2.0), Vector2(x1 + 4.0, y + 1.0),
				col, 5.0, true)
		draw_line(Vector2(x0 - 2.0, y + 3.0), Vector2(x1 + 2.0, y + 2.0),
				Color(0.12, 0.03, 0.08, 0.9), 2.8, true)

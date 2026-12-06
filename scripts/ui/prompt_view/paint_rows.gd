extends Object

## Split from prompt_view.gd: _paint_row, _paint_chip, _swap_glyphs....

const Chip := preload("res://scripts/ui/prompt_chip.gd")
const Prompts := preload("res://scripts/input/prompts.gd")
const ThemeS := preload("res://scripts/ui/theme.gd")

static func _paint_row(host: Control, rec: Dictionary, font_size: int, color: Color) -> void:
	var action: String = _row_action(rec)
	var verb_text := _cap_verb(str(rec.get("verb", "")))
	var text := str(rec.get("text", ""))
	if action != "":
		_paint_chip(host, action, verb_text, font_size, color)
	elif text != "":
		host.add_child(_lab(text, font_size, color, _journal_host(host)))
	if bool(rec.get("gap", false)):
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(16, 1)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(gap)

static func _paint_chip(host: Control, action: String, verb_text: String, font_size: int, color: Color) -> void:
	var chip := Chip.make(host, action)
	if not bool(host.get_meta("prompt_tap", true)):
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(chip)
	var tex: Texture2D = Prompts.texture_for(action)
	if tex:
		chip.add_child(_col(host, _glyph(tex, font_size)))
	else:
		chip.add_child(_col(host, Prompts.word_chip(action, _lab(Prompts.chip_for(action), font_size, color))))
	if verb_text != "":
		chip.add_child(_lab(verb_text, font_size, color, _journal_host(host)))

## Same rows, new input scheme: swap each chip's glyph in place. Keeping the chips alive means the click
## or tap that flipped the scheme still lands on the chip under the pointer.
static func _swap_glyphs(host: Control, font_size: int, color: Color) -> bool:
	for c: Node in host.get_children():
		if not c.has_meta(Chip.META):
			continue
		if c.get_child_count() == 0 or c.get_child(0).is_queued_for_deletion():
			return false
		var action := str(c.get_meta(Chip.META))
		var tex: Texture2D = Prompts.texture_for(action)
		var old: Node = c.get_child(0)
		var glyph: Control
		if tex:
			glyph = _glyph(tex, font_size)
		else:
			glyph = Prompts.word_chip(action, _lab(Prompts.chip_for(action), font_size, color))
		c.remove_child(old)
		old.queue_free()
		c.add_child(_col(host, glyph))
		c.move_child(glyph, 0)
	return true

static func _glyph(tex: Texture2D, font_size: int) -> TextureRect:
	var r := TextureRect.new()
	var h := float(maxi(font_size + 14, 28))
	var sz := tex.get_size()
	var w := h
	if sz.y > 0.0:
		w = h * (sz.x / sz.y)
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.custom_minimum_size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func _lab(text: String, font_size: int, color: Color, ink: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if ink:
		l.add_theme_font_override("font", ThemeS.ink_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", ThemeS.PROMPT_OUTLINE)
	l.add_theme_constant_override("outline_size", 0 if ink else ThemeS.PROMPT_OUTLINE_SIZE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

## Fixed glyph column (host meta `glyph_col` px): lists of single chips keep their verbs aligned when one glyph is wide.
static func _col(host: Control, glyph: Control) -> Control:
	if host.has_meta("glyph_col"):
		glyph.custom_minimum_size.x = maxf(glyph.custom_minimum_size.x, float(host.get_meta("glyph_col")))
		if glyph is Label:
			(glyph as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return glyph

static func _journal_host(host: Control) -> bool:
	var parent: Node = host.get_parent()
	## Hosts whose hint bar sits on a light face (meta prompt_ink: the progress panel) draw dark ink words like the
	## journal: ink font, no outline (a dark halo smudges dark ink; see UiBuild.halo).
	return parent != null and (parent.get_node_or_null("journal_page") != null or parent.has_meta("prompt_ink"))

static func _cap_verb(verb_text: String) -> String:
	if verb_text == "":
		return ""
	return verb_text.substr(0, 1).to_upper() + verb_text.substr(1)

static func _row_action(row: Dictionary) -> String:
	if bool(row.get("page_prev", false)) or str(row.get("kind", "")) == "page_prev":
		return Prompts.page_prev()
	if bool(row.get("page_next", false)) or str(row.get("kind", "")) == "page_next":
		return Prompts.page_next()
	return str(row.get("action", ""))

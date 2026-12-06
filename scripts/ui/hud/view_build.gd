extends Object

## Split from hud_view.gd: _build_border, _build_strip, _build_bars....

const ThemeS := preload("res://scripts/ui/theme.gd")
const Widgets := preload("res://scripts/ui/hud/view_widgets.gd")

const CARD_TEX := "res://assets/ui/hud/card.png"
const GEM_TEX := "res://assets/ui/hud/gem.png"
const Icons := preload("res://scripts/ui/gear_icons.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _build_border(host: CanvasLayer) -> void:
	host.border = Control.new()
	host.border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.border.visible = false
	host.add_child(host.border)
	host.border_top = Widgets._edge(host, "top")
	host.border_bottom = Widgets._edge(host, "bottom")
	host.border_left = Widgets._edge(host, "left")
	host.border_right = Widgets._edge(host, "right")

static func _build_strip(host: CanvasLayer) -> void:
	host.strip = Control.new()
	host.add_child(host.strip)
	var card := Widgets._patch(CARD_TEX, Rect2(Vector2.ZERO, Vector2(host.STRIP_W, host.STRIP_H)), Vector4i(12, 12, 12, 12), true)
	host.strip.add_child(card)
	var face := Vector2(host.PORTRAIT_PX, host.PORTRAIT_PX)
	host.portrait = TextureRect.new()
	host.portrait.position = Vector2(16, 18)
	host.portrait.size = face
	host.portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host.portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.strip.add_child(host.portrait)
	host.wound = TextureRect.new()
	host.wound.position = host.portrait.position
	host.wound.size = face
	host.wound.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.wound.stretch_mode = TextureRect.STRETCH_SCALE
	host.wound.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.wound.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.wound.visible = false
	host.strip.add_child(host.wound)

static func _build_bars(host: CanvasLayer) -> void:
	host.hp_fill = Widgets.meter(host.strip, Vector2(88, 18), Vector2(host.HP_W, 16), Color(0.72, 0.18, 0.16))
	host.hp_lab = Widgets.lab(host.strip, Vector2(88, 16), Vector2(host.HP_W, 20), 16)
	host.mana_fill = Widgets.meter(host.strip, Vector2(88, 38), Vector2(host.MANA_W, 14), Color(0.42, 0.68, 0.95))
	host.mana_lab = Widgets.lab(host.strip, Vector2(88, 36), Vector2(host.MANA_W, 18), 13)
	host.pot_icon = Widgets._icon(host.strip, Vector2(16, 92), Icons.tex_for_slot("potion", {}))
	host.pot_timer = Widgets._sweep(host.strip, host.pot_icon)
	host.pot_lab = Widgets.lab(host.strip, Vector2(46, 96), Vector2(48, 20), 14)
	host.food_icon = Widgets._icon(host.strip, Vector2(100, 92), Icons.tex_for_slot("food", {}))
	host.food_timer = Widgets._sweep(host.strip, host.food_icon)
	host.food_lab = Widgets.lab(host.strip, Vector2(130, 96), Vector2(48, 20), 14)
	host.dash_fill = Widgets.meter(host.strip, Vector2(184, 106), Vector2(host.DASH_W, 14), Color(0.3, 0.7, 0.85))
	host.spec_fill = Widgets.meter(host.strip, Vector2(308, 106), Vector2(host.SPEC_W, 14), Color(0.9, 0.55, 0.2))
	Widgets.lab(host.strip, Vector2(184, 88), Vector2(host.DASH_W, 16), 13).text = LocS.translate("hud_view.dash")
	Widgets.lab(host.strip, Vector2(308, 88), Vector2(host.SPEC_W, 16), 13).text = LocS.translate("hud_view.special")
	host.lvl = Widgets.lab(host.strip, Vector2(88, 56), Vector2(200, 24), 20)
	host.floor_lab = Widgets.lab(host.strip, Vector2(292, 54), Vector2(76, 26), 22)
	host.res = Widgets.lab(host.strip, Vector2(16, 128), Vector2(250, 20), 16)
	host.shrine_icon = TextureRect.new()
	host.shrine_icon.position = Vector2(276, 126)
	host.shrine_icon.size = Vector2(22, 22)
	host.shrine_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.shrine_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host.shrine_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/sprites/props/shrine.png"):
		host.shrine_icon.texture = load("res://assets/sprites/props/shrine.png")
	host.shrine_icon.visible = false
	host.strip.add_child(host.shrine_icon)
	host.shrine_lab = Widgets.lab(host.strip, Vector2(300, 124), Vector2(136, 22), 14)
	host.shrine_lab.add_theme_color_override("font_color", Color(0.95, 0.72, 0.40))
	host.gem = TextureRect.new()
	host.gem.texture = Widgets._tex(GEM_TEX)
	host.gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host.gem.position = Vector2(374, 18)
	host.gem.size = Vector2(64, 64)
	host.gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.strip.add_child(host.gem)

static func _build_prompt_toast(host: CanvasLayer) -> void:
	host.prompt_back = ColorRect.new()
	host.prompt_back.color = Color(0.11, 0.11, 0.12, 0.92)
	host.prompt_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.prompt_back.visible = false
	host.strip.add_child(host.prompt_back)
	host.prompt_row = HBoxContainer.new()
	host.prompt_row.position = Vector2(16, host.STRIP_H + 4)
	host.prompt_row.size = Vector2(host.STRIP_W - 32, 24)
	host.prompt_row.add_theme_constant_override("separation", 8)
	host.prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.strip.add_child(host.prompt_row)
	host.toast = Widgets.lab(host, Vector2(24, 16 + host.STRIP_H + 8), Vector2(420, 28), 20, true)
	host.toast.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))

static func _build_boss_mini(host: CanvasLayer) -> void:
	host.boss_wrap = Control.new()
	host.boss_wrap.size = Vector2(420, 50)
	host.add_child(host.boss_wrap)
	host.boss_fill = Widgets.meter(host.boss_wrap, Vector2(0, 18), Vector2(360, 18), Color(0.75, 0.15, 0.2), false)
	host.boss_lab = Widgets.lab(host.boss_wrap, Vector2(0, 0), Vector2(360, 20), 16, true)
	host.mini_wrap = Control.new()
	host.mini_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host.mini_wrap)
	host.mini_map = TextureRect.new()
	host.mini_map.position = Vector2.ZERO
	host.mini_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.mini_map.stretch_mode = TextureRect.STRETCH_SCALE
	host.mini_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.mini_frame = ColorRect.new()
	host.mini_frame.color = ThemeS.RULE
	host.mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.mini_wrap.add_child(host.mini_frame)
	host.mini_wrap.add_child(host.mini_map)
	host.fps_lab = Widgets.lab(host, Vector2.ZERO, Vector2(140, 28), 16, true)
	host.look_lab = Widgets.lab(host, Vector2.ZERO, Vector2(420, 28), 16, true)
	host.look_lab.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))

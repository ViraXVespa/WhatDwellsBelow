extends Object

const BtnSkin := preload("res://scripts/ui/btn_skin.gd")
const Fmt := preload("res://scripts/title/news_fmt.gd")
const Plate := preload("res://scripts/ui/plate_chrome.gd")
const ThemeS := preload("res://scripts/ui/theme.gd")
const UiBuild := preload("res://scripts/ui/ui_build.gd")
const MenuFade := preload("res://scripts/ui/menu_fade.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func show_news(host: Node, older: bool, new_labs: Dictionary) -> void:
	host._news_open = true
	host._set_title_focus(false)
	host._news_layer = Control.new()
	host._news_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	host._news_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(host._news_layer)
	MenuFade.pop_in(host._news_layer)
	Plate.dim(host._news_layer)
	var box := VBoxContainer.new()
	UiBuild.center(box, 380, -280, 280)
	box.add_theme_constant_override("separation", 12)
	host._news_layer.add_child(box)
	box.add_child(host._lab(LocS.translate("news_show.what_s_new"), 32, ThemeS.INK))
	var text_shell := Control.new()
	text_shell.custom_minimum_size = Vector2(720, 320)
	text_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(text_shell)
	var text_bg := ColorRect.new()
	text_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	text_bg.color = BtnSkin.palette("title")["panel"]
	text_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_shell.add_child(text_bg)
	var text_edge := ColorRect.new()
	text_edge.set_anchors_preset(Control.PRESET_TOP_WIDE)
	text_edge.offset_bottom = float(Plate.EDGE_H)
	text_edge.color = BtnSkin.palette("title")["panel_edge"]
	text_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_shell.add_child(text_edge)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 16
	scroll.offset_top = 16
	scroll.offset_right = -16
	scroll.offset_bottom = -16
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	text_shell.add_child(scroll)
	BtnSkin.watch(scroll, "scroll")
	host._news_scroll = scroll
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(668, 0)
	body.add_theme_font_size_override("normal_font_size", ThemeS.font_px(18))
	body.add_theme_color_override("default_color", BtnSkin.palette("title")["words"][0])
	body.add_theme_constant_override("outline_size", 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.focus_mode = Control.FOCUS_NONE
	body.text = Fmt.news_text(Fmt.all_entries(), new_labs)
	scroll.add_child(body)
	var close_btn: Button = host._btn(LocS.translate("common.close"), host._dismiss_news)
	box.add_child(close_btn)
	var older_btn: Button = null
	if older:
		older_btn = host._btn(LocS.translate("news_show.earlier_weeks"), host._open_older)
		box.add_child(older_btn)
	Fmt.lock_news_focus(close_btn, older_btn)
	close_btn.grab_focus()

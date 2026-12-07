extends PanelFrame

## The pause/title Settings page (design/ui/menus-and-hud.md:
## Settings lives on the title screen as well as in pause; the
## page inventory carries from the demo — Gameplay, Audio,
## Graphics, UI, Controls, Report Bug — minus the web rows, with
## live-apply rules and danger weight for destructive leaves.
## Character identity does NOT live here — the demo's Settings
## body switch is ditched by name.)
##
## Layers: the category list is the page's root layer; each
## category is a layer under it (the back-layer rule — each
## screen owns its layer state). What is wired is what is
## LANDED: the settings the SettingsService owns (language,
## display mode, sprite filter, camera zoom, HUD scale) apply
## live and persist through the service. Two categories are
## honest notes, not invented controls:
## - Audio: the audio service owns buses and the cue door; no
##   volume state exists anywhere yet, so there is nothing true
##   to wire a slider to.
## - Report Bug: kept as a feature, its destination/mechanism a
##   named open design point in the doc — the page says so and
##   builds no form, no relay, no destination.
## Controls lists the landed bind table read-only (labels and
## current binds through the input service's doors); the rebind
## interaction is the capture machine's own future page work.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

const CATEGORIES: Array[String] = [
	"gameplay", "audio", "graphics", "ui", "controls", "report_bug",
]
const DISPLAY_MODES: Array[String] = ["windowed", "fullscreen"]
const SPRITE_FILTERS: Array[String] = ["nearest", "linear"]

var _loc: LocService
var _settings: SettingsService
var _input: InputService
var _rows: VBoxContainer
var _layer := ""


func setup(loc: LocService, settings: SettingsService, input: InputService) -> void:
	_loc = loc
	_settings = settings
	_input = input


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	refresh()


func refresh() -> void:
	if _loc == null or _settings == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.settings")
	for child in _rows.get_children():
		child.queue_free()
	if _layer == "":
		for category in CATEGORIES:
			var row := _row()
			row.setup(_loc.text("settings.category." + category))
			row.pressed.connect(func() -> void:
				_layer = category
				refresh())
			_rows.add_child(row)
		return
	_rows.add_child(_header(_loc.text("settings.category." + _layer)))
	match _layer:
		"gameplay":
			_gameplay_rows()
		"audio":
			_rows.add_child(_note(_loc.text("settings.audio.note")))
		"graphics":
			_graphics_rows()
		"ui":
			_ui_rows()
		"controls":
			_controls_rows()
		"report_bug":
			_rows.add_child(_note(_loc.text("settings.report_bug.note")))


func layer_open() -> bool:
	return _layer != ""


## The shell's back route: leave the category layer if one is up.
func back_layer() -> bool:
	if not layer_open():
		return false
	_layer = ""
	refresh()
	return true


# --- Category rows ----------------------------------------------------

func _gameplay_rows() -> void:
	var locales := _loc.registered_locales()
	var row := _value_row(_loc.text("settings.language"), _loc.locale())
	row.adjust.connect(func(direction: int) -> void:
		var index := locales.find(_loc.locale())
		index = wrapi(index + direction, 0, locales.size())
		_settings.set_setting("language", locales[index])
		_loc.load_locale(locales[index])
		refresh())
	_rows.add_child(row)


func _graphics_rows() -> void:
	var mode_row := _value_row(_loc.text("settings.display_mode"),
			_loc.text("settings.display." + _settings.display_mode()))
	mode_row.adjust.connect(func(direction: int) -> void:
		var index := DISPLAY_MODES.find(_settings.display_mode())
		index = wrapi(index + direction, 0, DISPLAY_MODES.size())
		_settings.set_setting("display_mode", DISPLAY_MODES[index])
		_apply_display_mode(DISPLAY_MODES[index])
		refresh())
	_rows.add_child(mode_row)
	var filter_row := _value_row(_loc.text("settings.sprite_filter"),
			_loc.text("settings.filter." + _settings.sprite_filter()))
	filter_row.adjust.connect(func(direction: int) -> void:
		var index := SPRITE_FILTERS.find(_settings.sprite_filter())
		index = wrapi(index + direction, 0, SPRITE_FILTERS.size())
		_settings.set_setting("sprite_filter", SPRITE_FILTERS[index])
		refresh())
	_rows.add_child(filter_row)


func _ui_rows() -> void:
	var zoom_row := _value_row(_loc.text("settings.camera_zoom"),
			_num(_settings.camera_zoom()))
	zoom_row.adjust.connect(func(direction: int) -> void:
		_settings.set_setting("camera_zoom",
				snappedf(clampf(_settings.camera_zoom() + 0.25 * direction, 0.5, 2.5), 0.25))
		refresh())
	_rows.add_child(zoom_row)
	var hud_row := _value_row(_loc.text("settings.hud_scale"),
			_num(_settings.hud_scale()))
	hud_row.adjust.connect(func(direction: int) -> void:
		_settings.set_setting("hud_scale",
				snappedf(clampf(_settings.hud_scale() + 0.05 * direction, 0.5, 2.0), 0.05))
		refresh())
	_rows.add_child(hud_row)


func _controls_rows() -> void:
	for entry in BindTable.rebindable():
		var action := str(entry["id"])
		var row := _row()
		row.setup(_input.label(action), _input.prompts().chip(action))
		row.set_display_only()
		_rows.add_child(row)


## Display applies without restart (the demo's live-apply rule,
## carried); headless runs record the value and move on, exactly
## as the settings service's boot application does.
func _apply_display_mode(mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# --- Row plumbing -------------------------------------------------------

func _row() -> ListRow:
	return (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow


func _value_row(name_text: String, value_text: String) -> ListRow:
	var row := _row()
	row.setup(name_text, value_text)
	row.set_adjustable(true)
	return row


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _num(value: float) -> String:
	return str(snappedf(value, 0.01))

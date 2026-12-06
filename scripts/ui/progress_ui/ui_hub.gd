extends Object

const ThemeS := preload("res://scripts/ui/theme.gd")
const Board := preload("res://scripts/ui/gear_board.gd")
const PromptView := preload("res://scripts/ui/prompt_view.gd")
const ControlsFrame := preload("res://scripts/ui/progress_ui/controls_frame.gd")
const QuestBoard := preload("res://scripts/ui/progress_ui/quest_board.gd")
const Reception := preload("res://scripts/ui/progress_ui/receptionist.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func rebuild_loadout(ui: CanvasLayer) -> void:
	ui._clear()
	ui.gear_mode = "loadout"
	Board.build(ui, "loadout")

static func rebuild_anvil(ui: CanvasLayer) -> void:
	ui._clear()
	ui.gear_mode = "anvil"
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size = Vector2(0, 12)
	ui.box.add_child(pad)
	Board.build(ui, "anvil")

static func enter(ui) -> void:
	Board.enter(ui)

static func rebuild_quest(ui: CanvasLayer) -> void:
	QuestBoard.rebuild(ui)

## Receptionist body: Talk and Ask? (receptionist.gd owns the page stack).
static func rebuild_receptionist(ui) -> void:
	Reception.rebuild(ui)

static func rebuild_controls(ui) -> void:
	ui._clear()
	ControlsFrame.prepare(ui)
	var acts := [
		["move_left", LocS.translate("controls.move_left")],
		["move_right", LocS.translate("controls.move_right")],
		["move_up", LocS.translate("controls.move_up")],
		["move_down", LocS.translate("controls.move_down")],
		["attack", LocS.translate("controls.attack")],
		["special", LocS.translate("controls.special")],
		["dash", LocS.translate("controls.dash")],
		["interact", LocS.translate("controls.interact")],
		["pause", LocS.translate("controls.pause")],
		["potion", LocS.translate("controls.potion")],
		["food", LocS.translate("controls.food")],
		["map_view", LocS.translate("controls.map_view")],
		["inventory", LocS.translate("controls.inventory")],
		["target_lock", LocS.translate("ui_hub.target_lock")],
	]
	var col: float = PromptView.glyph_col(acts.map(func(p): return p[0]), 18)
	for pair in acts:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.set_meta("prompt_tap", false)
		row.set_meta("glyph_col", col)
		PromptView.fill(row, [{"action": str(pair[0]), "verb": str(pair[1])}], 18, ThemeS.PAPER)
		ui.box.add_child(row)
	ui.focus_btn = ThemeS.btn(LocS.translate("common.leave"), func(): ui.close_ui())
	ControlsFrame.dress(ui.focus_btn)
	ui.box.add_child(ui.focus_btn)

extends Object

## Gear board X-hold and pad event handling.

const Board := preload("res://scripts/ui/gear_board.gd")
const Text := preload("res://scripts/ui/gear_board/board_text.gd")
const Pad := preload("res://scripts/ui/menu_pad.gd")
const InputPad := preload("res://scripts/input/pad.gd")
const ForgeUI := preload("res://scripts/ui/gear_board/anvil_forge.gd")
const Sub := preload("res://scripts/ui/gear_board/board_sub.gd")
const Items := preload("res://scripts/ui/gear_board/act_items.gd")

const HOLD_DESTROY := 0.55

## Eats the Back press that closed a sub-panel so the same press does not also close the board.
## Frame-based: a 350 ms wall-clock window ate the next real Back press too.
static var swallow_until := 0

static func swallow_cancel() -> void:
	swallow_until = Engine.get_process_frames() + 2

static func swallowing() -> bool:
	return Engine.get_process_frames() < swallow_until

static func tick_x(ui: CanvasLayer, delta: float) -> void:
	if str(ui.get("gear_mode")) == "anvil":
		ui.gear_x_hold = 0.0
		ui.gear_x_fired = false
		return
	if not bool(ui.get("open")):
		ui.gear_x_hold = 0.0
		ui.gear_x_fired = false
		return
	var down := Input.is_action_pressed("gear_drop") or InputPad.pad_down("gear_drop")
	if down:
		ui.gear_x_hold = float(ui.gear_x_hold) + delta
		if float(ui.gear_x_hold) >= HOLD_DESTROY and not bool(ui.gear_x_fired):
			ui.gear_x_fired = true
			Items.destroy(ui)
	else:
		if float(ui.gear_x_hold) > 0.05 and float(ui.gear_x_hold) < HOLD_DESTROY and not bool(ui.gear_x_fired):
			Items.drop(ui)
		ui.gear_x_hold = 0.0
		ui.gear_x_fired = false

static func input_tick(ui: CanvasLayer, event: InputEvent) -> bool:
	return handle_event(ui, event)

static func _handle_sub(ui: CanvasLayer, event: InputEvent) -> bool:
	if is_tip(event):
		cycle_tip(ui)
		return true
	if Pad.is_back(event):
		back_sub(ui)
		return true
	if Pad.tab_delta(event) != 0:
		return true
	if Pad.page_delta(event) != 0:
		if str(ui.get("forge_phase")) == "pick":
			cycle_stats(ui, Pad.page_delta(event))
		return true
	return false

static func _handle_board(ui: CanvasLayer, event: InputEvent) -> bool:
	if is_tip(event):
		cycle_tip(ui)
		return true
	var pg := Pad.page_delta(event)
	if pg != 0:
		cycle_stats(ui, pg)
		return true
	if event.is_action_pressed("ui_left") and str(ui.inv_sel) == "stats":
		cycle_stats(ui, -1)
		return true
	if event.is_action_pressed("ui_right") and str(ui.inv_sel) == "stats":
		cycle_stats(ui, 1)
		return true
	return false

static func handle_event(ui: CanvasLayer, event: InputEvent) -> bool:
	if event is InputEventMouse:
		return false
	if swallowing() and Pad.is_back(event):
		return true
	if bool(ui.get("gear_sub")):
		return _handle_sub(ui, event)
	return _handle_board(ui, event)

static func back_sub(ui: CanvasLayer) -> void:
	var phase := str(ui.get("forge_phase"))
	if phase == "work":
		ForgeUI.cancel_job(ui)
		return
	if phase == "pick":
		ForgeUI.keep_old(ui)
		return
	Sub.close_sub(ui)

static func is_tip(event: InputEvent) -> bool:
	if event is InputEventMouse:
		return false
	return event.is_action_pressed("gear_tip") and not event.is_echo()

static func cycle_tip(ui: CanvasLayer) -> void:
	ui.gear_tip_mode = (int(ui.gear_tip_mode) + 1) % 3
	Board.refresh(ui)
	App.sfx("ui")

static func cycle_stats(ui: CanvasLayer, d: int) -> void:
	if bool(ui.get("gear_sub")) and str(ui.get("forge_phase")) != "pick":
		return
	var pages := Text.page_ids(ui)
	ui.gear_stat_page = posmod(int(ui.gear_stat_page) + d, pages.size())
	if str(ui.get("forge_phase")) != "pick":
		ui.inv_sel = "stats"
	Board._flag(ui, "gear_tip_ready", false)
	Board._flag(ui, "gear_hover", false)
	Board.hide_tip(ui)
	Board.refresh(ui)
	App.sfx("ui")

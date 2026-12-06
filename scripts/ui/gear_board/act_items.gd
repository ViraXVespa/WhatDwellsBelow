extends Object

## Gear board bag primary / drop / destroy.

const Text := preload("res://scripts/ui/gear_board/board_text.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func locked_slot(slot: String) -> bool:
	return slot == "weapon" or slot == "tool"

static func st(ui: CanvasLayer, msg: String) -> void:
	if ui.has_method("_st"):
		ui._st(msg)
	elif ui.status:
		ui.status.text = msg
	App.sfx("ui")

static func rebuild(ui: CanvasLayer) -> void:
	var Sub := load("res://scripts/ui/gear_board/board_sub.gd")
	Sub.unlock_bg(ui)
	if str(ui.get("gear_mode")) == "anvil" and ui.has_method("_rebuild_anvil"):
		ui._rebuild_anvil()
		ui._show()
	elif str(ui.get("gear_mode")) == "loadout" and ui.has_method("_rebuild_loadout"):
		ui._rebuild_loadout()
		ui._show()
	elif ui.has_method("_rebuild"):
		ui._rebuild()
	elif ui.has_method("_rebuild_inv"):
		ui._rebuild_inv()
		ui._show()
	ui.call_deferred("_focus")

static func bag_primary(ui: CanvasLayer) -> void:
	var it := Text.selected(ui)
	if it.is_empty():
		return
	var slot := str(it.get("slot", ""))
	var k := str(it.get("kind", ""))
	if k == "food":
		st(ui, App.prog.use_from_bag(int(it.uid)))
		ui.inv_sel = "slot:food"
		rebuild(ui)
		return
	if App.prog.SLOTS.find(slot) >= 0:
		st(ui, App.prog.equip_uid(int(it.uid)))
		ui.inv_sel = "slot:" + slot
		rebuild(ui)

static func drop(ui: CanvasLayer) -> void:
	if str(ui.get("gear_mode")) == "anvil":
		st(ui, LocS.translate("common.use_analyze_to_destroy_a"))
		return
	if not App.in_dungeon:
		st(ui, LocS.translate("common.drop_on_the_dungeon_floor"))
		return
	var it := Text.selected(ui)
	if it.is_empty():
		st(ui, LocS.translate("common.nothing_to_drop"))
		return
	var sel := str(ui.inv_sel)
	var slot := Text.selected_slot(ui)
	if sel.begins_with("slot:") and locked_slot(slot):
		st(ui, LocS.translate("common.weapon_and_tool_stay_equipped"))
		return
	var msg := ""
	if sel.begins_with("bag:"):
		msg = App.prog.drop_uid(int(it.uid))
	elif sel.begins_with("slot:"):
		msg = App.prog.drop_slot(slot)
	else:
		st(ui, LocS.translate("act_items.pick_a_slot_or_bag"))
		return
	ui.inv_sel = "slot:" + (slot if slot != "" else "weapon")
	st(ui, msg)
	rebuild(ui)

static func _destroy_locked(ui: CanvasLayer, sel: String, slot: String) -> bool:
	if sel.begins_with("slot:") and locked_slot(slot):
		st(ui, LocS.translate("common.weapon_and_tool_stay_equipped"))
		return true
	if sel.begins_with("opt:") and locked_slot(slot) and str(sel.split(":")[1] if sel.split(":").size() > 1 else "") == "equipped":
		st(ui, LocS.translate("common.weapon_and_tool_stay_equipped"))
		return true
	return false

static func _destroy_opt(ui: CanvasLayer, sel: String, slot: String, it: Dictionary) -> bool:
	var src: String = sel.split(":")[1] if sel.split(":").size() > 1 else ""
	if src == "bank":
		App.prog.drop_stash(int(it.uid))
	elif src == "hold" and slot != "":
		var h: Array = App.prog.holds[slot]
		for i: int in range(h.size() - 1, -1, -1):
			if int(h[i].uid) == int(it.uid):
				h.remove_at(i)
		App.prog.holds[slot] = h
	elif src == "bag":
		App.prog.remove_uid(int(it.uid))
	elif src == "starter":
		st(ui, LocS.translate("act_items.starters_aren_t_stored"))
		return false
	else:
		st(ui, LocS.translate("common.can_t_destroy_that"))
		return false
	return true

static func _destroy_remove(ui: CanvasLayer, sel: String, slot: String, it: Dictionary) -> bool:
	if sel.begins_with("bag:"):
		App.prog.remove_uid(int(it.uid))
		return true
	if sel.begins_with("slot:"):
		App.prog.take_slot(slot)
		return true
	if sel.begins_with("opt:"):
		return _destroy_opt(ui, sel, slot, it)
	st(ui, LocS.translate("common.can_t_destroy_that"))
	return false

static func destroy(ui: CanvasLayer) -> void:
	if str(ui.get("gear_mode")) == "anvil":
		st(ui, LocS.translate("common.use_analyze_to_destroy_a"))
		return
	var sel := str(ui.inv_sel)
	var it: Dictionary = Text.selected(ui)
	var slot: String = Text.selected_slot(ui)
	if _destroy_locked(ui, sel, slot):
		return
	if it.is_empty() and not sel.begins_with("slot:"):
		st(ui, LocS.translate("act_items.nothing_to_destroy"))
		return
	if not _destroy_remove(ui, sel, slot, it):
		return
	st(ui, LocS.translate("act_items.destroyed"))
	App.save_now()
	ui.inv_sel = "slot:" + (slot if slot != "" else "weapon")
	rebuild(ui)

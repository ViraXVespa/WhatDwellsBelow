extends Object

const Stats := preload("res://scripts/ui/gear_board/stats.gd")
const Fmt := preload("res://scripts/ui/gear_board/text_fmt.gd")
const Opts := preload("res://scripts/ui/gear_board/opts.gd")
const Affix := preload("res://scripts/data/affixes.gd")
const ItemNames := preload("res://scripts/data/item_names.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func item_cell(it: Dictionary) -> String:
	return Fmt.item_cell(it)

static func hint_parts(ui: CanvasLayer) -> Array:
	var parts: Array = []
	if bool(ui.get("gear_sub")):
		parts.append({"action": "ui_accept", "verb": "equip / unequip", "gap": true})
		parts.append({"action": "ui_cancel", "verb": "close list", "gap": true})
	else:
		parts.append({"action": "ui_accept", "verb": "select", "gap": true})
		parts.append({"action": "ui_cancel", "verb": "back", "gap": true})
	parts.append({"action": "gear_drop", "verb": "drop", "gap": true})
	parts.append({"action": "gear_tip", "verb": "tip off/on/forge"})
	return parts

static func selected_slot(ui: CanvasLayer) -> String:
	var sel := str(ui.inv_sel)
	if sel.begins_with("slot:"):
		return sel.substr(5)
	if sel.begins_with("opt:"):
		var parts := sel.split(":")
		if parts.size() >= 3:
			return parts[2]
		return str(ui.get("gear_sub_slot"))
	return ""

static func slot_item(slot: String) -> Dictionary:
	return Opts.slot_item(slot)

static func _selected_bag(uid: int) -> Dictionary:
	for raw: Variant in App.prog.bag:
		if raw is Dictionary and int(raw.uid) == uid:
			return raw
	return {}

static func _selected_opt(ui: CanvasLayer, sel: String) -> Dictionary:
	var parts := sel.split(":")
	if parts.size() >= 4:
		var src := parts[1]
		var slot := parts[2]
		var uid := int(parts[3])
		for row: Dictionary in options_for(slot):
			if str(row.src) == src and int(row.uid) == uid:
				return row.it if row.it is Dictionary else {}
	var Board = load("res://scripts/ui/gear_board.gd")
	var n: Node = Board.find_sel(ui)
	if n != null and n.has_meta("inv_it"):
		var stored: Variant = n.get_meta("inv_it")
		if stored is Dictionary:
			return stored
	return {}

static func selected(ui: CanvasLayer) -> Dictionary:
	var sel := str(ui.inv_sel)
	if sel.begins_with("slot:"):
		return slot_item(sel.substr(5))
	if sel.begins_with("bag:"):
		return _selected_bag(int(sel.substr(4)))
	if sel.begins_with("opt:"):
		return _selected_opt(ui, sel)
	return {}

static func options_for(slot: String) -> Array:
	return Opts.options_for(slot)

static func has_unseen(slot: String) -> bool:
	return Opts.has_unseen(slot)

static func mark_seen(slot: String) -> void:
	Opts.mark_seen(slot)

static func tooltip(ui: CanvasLayer) -> String:
	if str(ui.inv_sel) == "stats":
		return ""
	var mode := int(ui.get("gear_tip_mode"))
	if mode <= 0:
		return ""
	var it := selected(ui)
	var slot := selected_slot(ui)
	var sel := str(ui.inv_sel)
	if it.is_empty():
		if slot != "":
			return LocS.translate("board_text.empty_opens_anything_that_can") % Fmt.slot_name(slot)
		return LocS.translate("board_text.empty_bag_slot")
	var src := ""
	if sel.begins_with("opt:") and sel.split(":").size() >= 2:
		src = sel.split(":")[1]
	var block := current_block(it)
	if mode >= 2:
		block = forged_block(it)
	if slot != "":
		var head := Fmt.slot_name(slot)
		if src != "":
			head += "  ·  " + src
		return "%s\n%s" % [head, block]
	return block

static func current_block(it: Dictionary) -> String:
	var lines := PackedStringArray()
	var head := ItemNames.name_of(it)
	var rare := str(it.get("rarity", "white"))
	if rare != "":
		head += "  ·  " + ItemNames.rarity_name(rare)
	if int(it.get("ilvl", 0)) > 0:
		head += "  ·  " + LocS.translate("board_text.level").format({"n": int(it.get("ilvl", 1))})
	if bool(it.get("hold", false)):
		head += "  ·  " + LocS.translate("board_text.forged_hold")
	if Fmt.is_risk(it):
		head += "  ·  " + LocS.translate("board_text.lost_on_death_unless_mailed")
	lines.append(head)
	var desc := ItemNames.desc_of(it)
	if desc != "":
		lines.append(desc)
	var stats := stat_bits(it)
	if stats != "":
		lines.append(stats)
	var sid := str(it.get("set", ""))
	if sid != "":
		lines.append(App.prog.set_bonus_text(sid))
	return "\n".join(lines)

static func forged_block(it: Dictionary) -> String:
	if it.is_empty():
		return LocS.translate("board_text.nothing_to_preview")
	var slot := str(it.get("slot", ""))
	if slot == "potion" or slot == "food" or str(it.get("kind", "")) == "artifact":
		return current_block(it) + LocS.translate("board_text.no_forge_preview")
	if str(it.get("rarity", "white")) == "white":
		return current_block(it) + LocS.translate("board_text.white_gear_is_starter_only")
	return current_block(it) + LocS.translate("board_text.forge_tab_rolls_a_new_hold")

## Affix lines: listed affixes, then base damage / defense / HP when no affix covers them.
static func _affix_bits(it: Dictionary) -> PackedStringArray:
	var bits := PackedStringArray()
	var listed: Dictionary = {}
	var raw_aff: Variant = it.get("affixes", [])
	if raw_aff is Array:
		for row: Variant in raw_aff:
			if not (row is Dictionary):
				continue
			var id := str(row.get("id", ""))
			if id == "":
				continue
			listed[id] = true
			bits.append(LocS.translate("common.text_2") % [Affix.label_of(id), Affix.format_value(id, float(row.get("value", 0.0)))])
	for id: String in [Affix.ID_DMG, Affix.ID_DEF, Affix.ID_HP]:
		if listed.has(id):
			continue
		var n: float = float(it.get(id, 0))
		if n != 0.0:
			bits.append(LocS.translate("common.text_2") % [Affix.label_of(id), Affix.format_value(id, n)])
	return bits

static func _potion_bits(it: Dictionary) -> PackedStringArray:
	var bits := PackedStringArray()
	if str(it.get("kind", "")) == "potion" or str(it.get("slot", "")) == "potion":
		bits.append(LocS.translate("board_text.charges") % [Fmt._charges(it), Fmt._charge_max(it)])
		var cd := float(it.get("cooldown", 0.0))
		if cd <= 0.0 and App.bal:
			cd = float(App.bal.get("potion_cooldown"))
		if cd > 0.0:
			bits.append(LocS.translate("board_text.cooldown_s") % cd)
	return bits

static func stat_bits(it: Dictionary) -> String:
	var bits := PackedStringArray()
	bits.append_array(_affix_bits(it))
	bits.append_array(_potion_bits(it))
	if str(it.get("tool", "")) != "":
		bits.append(LocS.translate("board_text.tool_name").format({"tool": ItemNames.type_name("tool", str(it.tool))}))
	if str(it.get("weapon", "")) != "":
		bits.append(LocS.translate("board_text.style_weapon").format({"weapon": ItemNames.type_name("weapon", str(it.weapon))}))
	return "   ·   ".join(bits)

static func stats_title(ui: CanvasLayer) -> String:
	return Stats.title(ui)

static func stats_body(ui: CanvasLayer) -> String:
	return Stats.body(ui)

static func page_ids(ui: CanvasLayer) -> PackedStringArray:
	return Stats.page_ids(ui)

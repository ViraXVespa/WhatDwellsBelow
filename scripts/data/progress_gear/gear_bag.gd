extends Object

const Make := preload("res://scripts/data/progress_gear/progress_make.gd")
const Kit := preload("res://scripts/data/gear_rules/rules_kit.gd")
const Req := preload("res://scripts/data/progress_gear/gear_req.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func make_weapon(p: Object, wpn: String, rarity: String, ilvl: int = 0) -> Dictionary:
	return Make.make_weapon(p, wpn, rarity, ilvl)

static func make_tool(p: Object, kind: String, rarity := "white", ilvl: int = 0) -> Dictionary:
	return Make.make_tool(p, kind, rarity, ilvl)

static func make_armor(p: Object, slot: String, rarity: String, ilvl: int = 0) -> Dictionary:
	return Make.make_armor(p, slot, rarity, ilvl)

static func make_potion(p: Object, n: int) -> Dictionary:
	return Make.make_potion(p, n)

static func make_food(p: Object, fid: String, n: int) -> Dictionary:
	return Make.make_food(p, fid, n)

static func make_artifact(p: Object, id: String) -> Dictionary:
	return Make.make_artifact(p, id)

static func item(p: Object, kind: String, name: String, extra: Dictionary) -> Dictionary:
	return Make.item(p, kind, name, extra)

static func starter(p: Object, slot: String) -> Dictionary:
	return Make.starter(p, slot)

static func required_piece(p: Object, slot: String) -> Dictionary:
	return Req.required_piece(p, slot)

static func ensure_required_slots(p: Object) -> void:
	Req.ensure_required_slots(p)

static func bag_stack_index(p: Object, it: Dictionary) -> int:
	var k: String = str(it.get("kind", ""))
	if k != "food":
		return -1
	for i: int in p.bag.size():
		var b: Dictionary = p.bag[i]
		if str(b.get("kind", "")) != k:
			continue
		if str(b.get("food", "")) != str(it.get("food", "")):
			continue
		return i
	return -1

static func bag_can_accept(p: Object, it: Dictionary) -> bool:
	if it.is_empty():
		return false
	if bag_stack_index(p, it) >= 0:
		return true
	return not p.bag_full()

static func _has_white_copy(p: Object, it: Dictionary) -> bool:
	if str(it.get("rarity", "white")) != "white":
		return false
	var key := Kit.tmpl_key(it)
	var eq: Dictionary = p.slots.get(str(it.get("slot", "")), {})
	if not eq.is_empty() and Kit.tmpl_key(eq) == key:
		return true
	for raw: Variant in p.bag:
		if raw is Dictionary and Kit.tmpl_key(raw) == key and str(raw.get("rarity", "white")) == "white":
			return true
	return Kit.is_starter(p, it)

static func _stack_food_slot(p: Object, it: Dictionary) -> bool:
	var slot_it: Dictionary = p.slots.get("food", {})
	if slot_it.is_empty() or str(slot_it.get("food", "")) != str(it.get("food", "")):
		return false
	var nxt: int = int(slot_it.stack) + int(it.stack)
	if not App.in_dungeon:
		nxt = mini(nxt, int(App.bal.food_bring_max))
	slot_it.stack = nxt
	p.slots["food"] = slot_it
	return true

static func _fill_potion_slot(p: Object, it: Dictionary) -> bool:
	var pot: Dictionary = p.slots.get("potion", {})
	if not pot.is_empty():
		return false
	it.stack = 1
	if int(it.get("charge_max", 0)) <= 0:
		it.charge_max = maxi(2, int(it.get("charges", 2)))
	if int(it.get("charges", 0)) <= 0:
		it.charges = int(it.charge_max)
	p.slots["potion"] = it
	return true

static func _grant_white_smith(p: Object, it: Dictionary) -> bool:
	if str(it.get("rarity", "white")) == "white" and _has_white_copy(p, it):
		Kit.grant_smith(p, it)
		return true
	return false

## In-dungeon slot route: food stacks on the food slot, a potion fills the empty potion slot.
## False means the item did not land and goes to the bag instead.
static func _add_to_slot(p: Object, it: Dictionary, kind: String) -> bool:
	if kind == "food":
		return _stack_food_slot(p, it)
	if kind == "potion":
		return _fill_potion_slot(p, it)
	return false

static func add_item(p: Object, it: Dictionary) -> bool:
	if it.is_empty():
		return false
	if _grant_white_smith(p, it):
		return true
	var kind: String = str(it.kind)
	if kind == "food" and not App.in_dungeon:
		return load("res://scripts/data/progress_gear/consumable.gd").add_food_item(p, it)
	if kind == "potion" and not App.in_dungeon:
		return load("res://scripts/data/progress_gear/consumable.gd").hold_potion(p, it)
	if _add_to_slot(p, it, kind):
		return true
	return add_to_bag(p, it)

static func add_to_bag(p: Object, it: Dictionary) -> bool:
	if it.is_empty():
		return false
	var idx: int = bag_stack_index(p, it)
	if idx >= 0:
		var b: Dictionary = p.bag[idx]
		var nxt: int = int(b.get("stack", 1)) + int(it.get("stack", 1))
		if str(it.kind) == "food" and not App.in_dungeon:
			nxt = mini(nxt, int(App.bal.food_bring_max))
		b.stack = nxt
		p.bag[idx] = b
		return true
	if p.bag_full():
		App.toast(LocS.translate("common.bag_full"))
		return false
	p.bag.append(it)
	if str(it.kind) == "artifact":
		p._sync_artifacts()
		p._refresh_player_hp()
	return true

static func remove_uid(p: Object, uid: int) -> Dictionary:
	for i: int in p.bag.size():
		if int(p.bag[i].uid) == uid:
			var it: Dictionary = p.bag[i]
			p.bag.remove_at(i)
			p._sync_artifacts()
			if str(it.kind) == "artifact":
				p._refresh_player_hp()
			return it
	return {}

## Move the currently worn piece to the bag so the slot is free. False when it cannot move:
## the new piece goes back to the bag and the equip fails.
static func _swap_out(p: Object, slot: String, it: Dictionary) -> bool:
	var cur: Dictionary = p.slots.get(slot, {})
	if cur.is_empty():
		return true
	if not bag_can_accept(p, cur):
		add_to_bag(p, it)
		return false
	p.slots[slot] = {}
	if not add_to_bag(p, cur):
		p.slots[slot] = cur
		add_to_bag(p, it)
		return false
	return true

static func _apply_weapon(p: Object, it: Dictionary) -> void:
	App.weapon = str(it.get("weapon", "great_axe"))
	var pl: CharacterBody3D = p._player()
	if pl and pl.has_method("set_weapon"):
		pl.set_weapon(App.weapon)

static func equip_uid(p: Object, uid: int) -> String:
	var it: Dictionary = remove_uid(p, uid)
	if it.is_empty():
		return LocS.translate("common.gone")
	var slot: String = str(it.get("slot", ""))
	if p.SLOTS.find(slot) < 0:
		add_to_bag(p, it)
		return LocS.translate("common.can_t_equip_that")
	if slot == "tool":
		var t: String = str(it.get("tool", ""))
		if t != "" and t != p.tool_type:
			add_to_bag(p, it)
			return LocS.translate("gear_bag.tool_locked_to_this_run") % p.tool_type
	if not _swap_out(p, slot, it):
		return LocS.translate("common.bag_full")
	p.slots[slot] = it
	if slot == "food":
		p._clamp_food_slot()
	if slot == "weapon":
		_apply_weapon(p, it)
	p._sync_artifacts()
	p._refresh_player_hp()
	return LocS.translate("gear_bag.equipped_name").format({"name": str(it.name)})

static func drop_uid(p: Object, uid: int) -> String:
	var it: Dictionary = remove_uid(p, uid)
	if it.is_empty():
		return LocS.translate("common.gone")
	App.spawn_floor_item(it)
	App.toast(LocS.translate("gear_bag.dropped_name").format({"name": str(it.name)}))
	return LocS.translate("common.dropped")

static func unequip_slot(p: Object, slot: String) -> String:
	if p.SLOTS.find(slot) < 0:
		return LocS.translate("common.no_slot")
	if Kit.locked_equip_slot(slot):
		return LocS.translate("common.weapon_and_tool_stay_equipped")
	var it: Dictionary = p.slots.get(slot, {})
	if it.is_empty():
		return LocS.translate("common.empty")
	if slot == "potion" or slot == "food":
		load("res://scripts/data/progress_gear/consumable.gd").sync_slots(p)
		p.slots[slot] = {}
		return LocS.translate("gear_bag.unequipped_name").format({"name": str(it.name)})
	if not bag_can_accept(p, it):
		App.toast(LocS.translate("common.bag_full"))
		return LocS.translate("common.bag_full")
	p.slots[slot] = {}
	if not add_to_bag(p, it):
		p.slots[slot] = it
		return LocS.translate("common.bag_full")
	p._sync_artifacts()
	p._refresh_player_hp()
	return LocS.translate("gear_bag.unequipped_name").format({"name": str(it.name)})

static func fill_slot_after_remove(p: Object, slot: String) -> void:
	if slot == "weapon":
		p.slots["weapon"] = make_weapon(p, p.pick_weapon, "white")
		App.weapon = str(p.slots.weapon.get("weapon", p.pick_weapon))
		var pl: CharacterBody3D = p._player()
		if pl and pl.has_method("set_weapon"):
			pl.set_weapon(App.weapon)
	elif slot == "tool":
		p.slots["tool"] = make_tool(p, p.tool_type)
	else:
		p.slots[slot] = {}

static func drop_slot(p: Object, slot: String) -> String:
	if p.SLOTS.find(slot) < 0:
		return LocS.translate("common.no_slot")
	if Kit.locked_equip_slot(slot):
		return LocS.translate("common.weapon_and_tool_stay_equipped")
	var it: Dictionary = p.slots.get(slot, {})
	if it.is_empty():
		return LocS.translate("common.empty")
	fill_slot_after_remove(p, slot)
	p._refresh_player_hp()
	App.spawn_floor_item(it)
	App.toast(LocS.translate("gear_bag.dropped_name").format({"name": str(it.name)}))
	return LocS.translate("common.dropped")

static func take_slot(p: Object, slot: String) -> Dictionary:
	if p.SLOTS.find(slot) < 0:
		return {}
	if Kit.locked_equip_slot(slot):
		return {}
	var it: Dictionary = p.slots.get(slot, {})
	if it.is_empty():
		return {}
	fill_slot_after_remove(p, slot)
	p._refresh_player_hp()
	return it

static func drop_stash(p: Object, uid: int) -> String:
	for i: int in p.bank_items.size():
		if int(p.bank_items[i].uid) == uid:
			var it: Dictionary = p.bank_items[i]
			p.bank_items.remove_at(i)
			App.toast(LocS.translate("gear_bag.discarded_name").format({"name": str(it.name)}))
			return LocS.translate("gear_bag.discarded")
	return LocS.translate("common.gone")

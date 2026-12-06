extends Object

const Kit := preload("res://scripts/data/gear_rules/rules_kit.gd")
const ForgeP := preload("res://scripts/data/progress_forge.gd")
const Bag := preload("res://scripts/data/progress_gear/gear_bag.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _full_mail(role: String) -> bool:
	return role == "" or role == "patty" or role == "gate"

## Bag goods the gate will take. Artifacts and forged holds stay.
static func _bag_mailable(it: Variant) -> bool:
	if typeof(it) != TYPE_DICTIONARY:
		return false
	return it.get("extract", true) and str(it.get("kind", "")) != "artifact" and not bool(it.get("hold", false))

## Worn pieces worth mailing. A white weapon or tool is the piece the slot refills with, so it stays.
static func _equipped_listed(it: Dictionary, slot: String) -> bool:
	if it.is_empty():
		return false
	if not it.get("extract", true):
		return false
	if str(it.get("kind", "")) == "artifact" or bool(it.get("hold", false)):
		return false
	if (slot == "weapon" or slot == "tool") and str(it.get("rarity", "white")) == "white":
		return false
	return true

## Shot kit: a starter-only delver hides this screen. Worn green weapon, worn blue helm,
## an unsafe body in the bag, an artifact that stays, and resources.
static func stock_extract_shot(p: Object) -> void:
	App.ore = 6
	App.wood = 4
	App.gold = 25
	p.root = 3
	var wpn_id := str(p.pick_weapon) if str(p.pick_weapon) != "" else "great_axe"
	var wpn := Bag.make_weapon(p, wpn_id, "green", 4)
	p.slots["weapon"] = wpn
	App.weapon = str(wpn.get("weapon", wpn_id))
	p.slots["head"] = Bag.make_armor(p, "head", "blue", 4)
	Bag.add_to_bag(p, Bag.make_armor(p, "body", "green", 3))
	Bag.add_to_bag(p, Bag.make_artifact(p, "cinder_ember"))
	var pl: Node = p._player() if p.has_method("_player") else null
	if pl and pl.has_method("set_weapon"):
		pl.set_weapon(App.weapon)
	if p.has_method("_refresh_player_hp"):
		p._refresh_player_hp()

static func _take_equipped(p: Object, slot: String) -> Dictionary:
	var it: Dictionary = p.slots.get(slot, {})
	if not _equipped_listed(it, slot):
		return {}
	var copy: Dictionary = it.duplicate(true)
	copy.erase("from_slot")
	if slot == "weapon" or slot == "tool":
		Bag.fill_slot_after_remove(p, slot)
	else:
		p.slots[slot] = {}
	if p.has_method("_sync_artifacts"):
		p._sync_artifacts()
	if p.has_method("_refresh_player_hp"):
		p._refresh_player_hp()
	return copy

static func _resource_rows(p: Object, gather: bool, misc: bool, out: Array) -> void:
	if gather:
		if App.ore > 0:
			out.append({"kind": "ore", "name": "Ore", "n": App.ore})
		if App.wood > 0:
			out.append({"kind": "wood", "name": "Wood", "n": App.wood})
		if p.root > 0:
			out.append({"kind": "root", "name": "Root", "n": p.root})
	if misc and App.gold > 0:
		out.append({"kind": "gold", "name": "Gold", "n": App.gold})

static func _bag_rows(p: Object, out: Array) -> void:
	for it: Variant in p.bag:
		if _bag_mailable(it):
			out.append(it)

static func _worn_rows(p: Object, out: Array) -> void:
	for slot_name: String in p.SLOTS:
		var worn: Dictionary = p.slots.get(slot_name, {})
		if not _equipped_listed(worn, slot_name):
			continue
		var copy: Dictionary = worn.duplicate(true)
		copy["from_slot"] = slot_name
		out.append(copy)

static func extractable(p: Object, role: String = "") -> Array:
	var out: Array = []
	var gather: bool = _full_mail(role) or role == "gather"
	var misc: bool = _full_mail(role) or role == "misc"
	_resource_rows(p, gather, misc, out)
	if misc:
		_bag_rows(p, out)
		if _full_mail(role):
			_worn_rows(p, out)
	return out

static func _beats_keep(it: Dictionary) -> bool:
	var finish := float(it.get("quality", 0.5))
	var fortune := float(it.get("luck", 0.75))
	var need_f := clampf(float(App.get("salvage_finish")), 0.5, 1.0)
	var need_l := clampf(float(App.get("salvage_fortune")), 0.75, 1.25)
	return finish >= need_f or fortune >= need_l

static func _salvage_spare(p: Object, it: Dictionary) -> bool:
	if not bool(App.get("salvage_dupes")):
		return false
	if not ForgeP.is_duplicate(p, it):
		return false
	return not _beats_keep(it)

static func _mail_item(p: Object, it: Dictionary) -> String:
	var special := Kit.handle_mail(p, it)
	if special != "":
		return special
	if _salvage_spare(p, it):
		return Kit.grant_smith(p, it)
	p.bank_items.append(it)
	App.extracted = true
	p.mailed_names.append(str(it.name))
	return LocS.translate("extract.sent_name").format({"name": str(it.name)})

## Gather mail: ore, wood, root to the bank. Returns [ore, wood, root] mailed.
static func _extract_gather(p: Object, role: String) -> Array:
	if not (_full_mail(role) or role == "gather"):
		return [0, 0, 0]
	var o: int = App.ore
	var w: int = App.wood
	var r: int = p.root
	App.bank_ore += App.ore
	App.bank_wood += App.wood
	App.bank_root += p.root
	p.call("note_extract_ore", App.ore)
	App.ore = 0
	App.wood = 0
	p.root = 0
	p.mailed_ore += o
	p.mailed_wood += w
	p.mailed_root += r
	return [o, w, r]

## Worn pieces the gate takes, mailed one by one. Returns how many were mailed.
static func _extract_worn(p: Object) -> int:
	var items: int = 0
	for slot_name: String in p.SLOTS:
		var worn: Dictionary = p.slots.get(slot_name, {})
		if not _equipped_listed(worn, slot_name):
			continue
		var taken := _take_equipped(p, slot_name)
		if taken.is_empty():
			continue
		_mail_item(p, taken)
		items += 1
	return items

## Misc mail: gold plus the mailable bag, plus worn pieces on a full mail. Returns [gold, items].
static func _extract_misc(p: Object, role: String) -> Array:
	if not (_full_mail(role) or role == "misc"):
		return [0, 0]
	var g: int = App.gold
	App.bank_gold += App.gold
	App.gold = 0
	p.mailed_gold += g
	var items: int = 0
	var keep: Array = []
	for it: Variant in p.bag:
		if _bag_mailable(it):
			_mail_item(p, it)
			items += 1
		else:
			keep.append(it)
	p.bag = keep
	if _full_mail(role):
		items += _extract_worn(p)
	return [g, items]

static func extract_all(p: Object, role: String) -> String:
	var res: Array = _extract_gather(p, role)
	var o: int = res[0]
	var w: int = res[1]
	var r: int = res[2]
	var misc: Array = _extract_misc(p, role)
	var g: int = misc[0]
	var items: int = misc[1]
	App.extracted = g + o + w + r + items > 0
	if App.extracted:
		App.toast(LocS.translate("extract.sent_to_the_surface"))
		if App.tel:
			App.tel.note_extract(g, o, w)
			App.tel.forge_n = p.forge_count
	return LocS.translate("extract.banked_g_ore_wood_root") % [g, o, w, r, items]

static func _gate_takes(role: String, gate: String) -> bool:
	return _full_mail(role) or role == gate

static func _extract_gold(p: Object, role: String) -> String:
	if not _gate_takes(role, "misc"):
		return ""
	App.bank_gold += App.gold
	var ng: int = App.gold
	App.gold = 0
	App.extracted = true
	p.mailed_gold += ng
	return LocS.translate("extract.sent_g") % ng

static func _extract_ore(p: Object, role: String) -> String:
	if not _gate_takes(role, "gather"):
		return ""
	p.call("note_extract_ore", App.ore)
	App.bank_ore += App.ore
	var no: int = App.ore
	App.ore = 0
	App.extracted = true
	p.mailed_ore += no
	return LocS.translate("extract.sent_ore") % no

static func _extract_wood(p: Object, role: String) -> String:
	if not _gate_takes(role, "gather"):
		return ""
	App.bank_wood += App.wood
	var nw: int = App.wood
	App.wood = 0
	App.extracted = true
	p.mailed_wood += nw
	return LocS.translate("extract.sent_wood") % nw

static func _extract_root(p: Object, role: String) -> String:
	if not _gate_takes(role, "gather"):
		return ""
	var nr: int = p.root
	App.bank_root += p.root
	p.root = 0
	App.extracted = true
	p.mailed_root += nr
	return LocS.translate("extract.sent_root") % nr

static func _extract_resource(p: Object, k: String, role: String) -> String:
	if k == "gold":
		return _extract_gold(p, role)
	if k == "ore":
		return _extract_ore(p, role)
	if k == "wood":
		return _extract_wood(p, role)
	if k == "root":
		return _extract_root(p, role)
	return ""

static func _extract_from_slot(p: Object, it: Dictionary, role: String) -> String:
	if not _full_mail(role):
		return LocS.translate("extract.this_gate_takes_ore_wood")
	var taken: Dictionary = _take_equipped(p, str(it.get("from_slot", "")))
	if taken.is_empty():
		return LocS.translate("common.gone")
	return _mail_item(p, taken)

static func _extract_uid(p: Object, it: Dictionary) -> String:
	var got: Dictionary = p.remove_uid(int(it.uid))
	if got.is_empty():
		return LocS.translate("common.gone")
	if str(got.kind) == "artifact" or bool(got.get("hold", false)):
		p.add_to_bag(got)
		if str(got.kind) == "artifact":
			return LocS.translate("extract.artifacts_cannot_be_mailed")
		return LocS.translate("extract.forged_holds_stay_with_you")
	return _mail_item(p, got)

static func extract_one(p: Object, it: Dictionary, role: String) -> String:
	var k: String = str(it.get("kind", ""))
	var res: String = _extract_resource(p, k, role)
	if res != "":
		return res
	if role == "gather":
		return LocS.translate("extract.this_gate_takes_ore_wood")
	if str(it.get("from_slot", "")) != "":
		return _extract_from_slot(p, it, role)
	if it.has("uid"):
		return _extract_uid(p, it)
	return LocS.translate("common.nothing")

static func withdraw_bank_consumables(p: Object) -> void:
	var keep: Array = []
	for it: Variant in p.bank_items:
		var k: String = str(it.get("kind", ""))
		if k == "food":
			if not load("res://scripts/data/progress_gear/consumable.gd").add_food_item(p, it):
				keep.append(it)
		elif k == "potion":
			it.stack = 1
			if int(it.get("charge_max", 0)) <= 0:
				it.charge_max = maxi(2, int(it.get("charges", 2)))
			if int(it.get("charges", 0)) <= 0:
				it.charges = int(it.charge_max)
			if not load("res://scripts/data/progress_gear/consumable.gd").hold_potion(p, it):
				keep.append(it)
		else:
			keep.append(it)
	p.bank_items = keep

extends Object

const Affix := preload("res://scripts/data/affixes.gd")
const ItemNames := preload("res://scripts/data/item_names.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

## One equipped/consumable slot, normalized in place.
static func _norm_slot(p: Object, slot: String) -> void:
	var eq: Variant = p.slots.get(slot, {})
	if eq is Dictionary and not eq.is_empty():
		p.slots[slot] = normalize_item(eq)

## The lists stored under one key of the progress record (holds, starters): each value is a list to normalize.
static func _norm_lists_in(p: Object, key: String) -> void:
	var d: Variant = p.get(key)
	if not (d is Dictionary):
		return
	for k: Variant in (d as Dictionary).keys():
		var v: Variant = (d as Dictionary)[k]
		if v is Array:
			_norm_list(v)

static func normalize_prog(p: Object) -> void:
	if p == null:
		return
	for s: String in Affix.FORGE_SLOTS:
		_norm_slot(p, s)
	_norm_slot(p, "potion")
	_norm_list(p.bag)
	if p.get("bank_items") is Array:
		_norm_list(p.bank_items)
	_norm_lists_in(p, "holds")
	_norm_lists_in(p, "starters")

static func _norm_list(arr: Array) -> void:
	for i: int in arr.size():
		if arr[i] is Dictionary:
			arr[i] = normalize_item(arr[i])

static func _is_consumable(kind: String, slot: String) -> bool:
	return kind == "artifact" or slot == "potion" or slot == "food" or kind == "food"

static func _is_gear_slot(slot: String) -> bool:
	return slot == "weapon" or slot == "tool" or slot == "head" or slot == "body" or slot == "legs"

static func _normalize_affixes(it: Dictionary, cap_flat: float, cap_pct: float) -> Array:
	var rows: Array = []
	var raw: Variant = it.get("affixes", [])
	if raw is Array:
		for row: Variant in raw:
			if not (row is Dictionary):
				continue
			var id: String = _map_id(str(row.get("id", "")))
			if id == "":
				continue
			var val: float = float(row.get("value", it.get(id, 0.0)))
			val = _clamp_stat(id, val, cap_flat, cap_pct)
			rows.append({"id": id, "value": val, "luck": float(it.get("luck", 0.75))})
			it[id] = val
	return rows

static func _affixes_from_fields(it: Dictionary, cap_flat: float, cap_pct: float) -> Array:
	var rows: Array = []
	for id2: String in [
		Affix.ID_DMG, Affix.ID_DEF, Affix.ID_HP,
		Affix.ID_CRIT_CHANCE, Affix.ID_CRIT_DMG, Affix.ID_MOVE,
		Affix.ID_ATK_SPD, Affix.ID_ATK_RANGE, Affix.ID_HP_HIT, Affix.ID_HP_KILL,
		Affix.ID_GATHER_SPD, Affix.ID_GATHER_POW, Affix.ID_YIELD,
	]:
		var n: float = float(it.get(id2, 0.0))
		if absf(n) < 0.001:
			continue
		n = _clamp_stat(id2, n, cap_flat, cap_pct)
		it[id2] = n
		rows.append({"id": id2, "value": n, "luck": float(it.get("luck", 0.75))})
	return rows

static func _normalize_gear(it: Dictionary) -> Dictionary:
	_map_legacy(it)
	it["ilvl"] = maxi(1, int(it.get("ilvl", 1)))
	if not it.has("quality"):
		it["quality"] = 0.5 if str(it.get("rarity", "white")) == "white" else 0.75
	if not it.has("luck"):
		it["luck"] = 0.75
	var lv: int = int(it.ilvl)
	var cap_flat: float = _cap_flat(lv)
	var cap_pct: float = _cap_pct(lv)
	var rows: Array = _normalize_affixes(it, cap_flat, cap_pct)
	if rows.is_empty():
		rows = _affixes_from_fields(it, cap_flat, cap_pct)
	it["affixes"] = rows
	it["dmg"] = int(round(float(it.get(Affix.ID_DMG, 0.0))))
	it["def"] = int(round(float(it.get(Affix.ID_DEF, 0.0))))
	it["hp"] = int(round(float(it.get(Affix.ID_HP, 0.0))))
	return it

static func normalize_item(it: Dictionary) -> Dictionary:
	if it.is_empty():
		return it
	ItemNames.migrate(it)
	var kind: String = str(it.get("kind", ""))
	var slot: String = str(it.get("slot", ""))
	if slot == "potion":
		it["cooldown"] = 0.0  # potions use the live potion_cooldown tunable, not a baked copy
	if _is_consumable(kind, slot):
		return it
	if not _is_gear_slot(slot):
		return it
	return _normalize_gear(it)

static func _map_legacy(it: Dictionary) -> void:
	if it.has("crit") and not it.has(Affix.ID_CRIT_CHANCE):
		it[Affix.ID_CRIT_CHANCE] = float(it.get("crit", 0.0))
	if it.has("spd") and not it.has(Affix.ID_MOVE):
		it[Affix.ID_MOVE] = float(it.get("spd", 0.0))
	if it.has("gather") and not it.has(Affix.ID_GATHER_SPD):
		it[Affix.ID_GATHER_SPD] = float(it.get("gather", 0.0))

static func _map_id(id: String) -> String:
	match id:
		"crit":
			return Affix.ID_CRIT_CHANCE
		"spd":
			return Affix.ID_MOVE
		"gather":
			return Affix.ID_GATHER_SPD
		_:
			return id

static func _clamp_stat(id: String, v: float, cap_flat: float, cap_pct: float) -> float:
	if Affix.kind_of(id) == Affix.KIND_PCT:
		return clampf(v, 0.0, cap_pct)
	return clampf(v, 0.0, cap_flat)

static func _cap_flat(ilvl: int) -> float:
	return (2.0 + 0.65 * float(maxi(1, ilvl))) * 1.25 * 1.25

static func _cap_pct(ilvl: int) -> float:
	return (0.02 + 0.004 * float(maxi(1, ilvl))) * 1.25 * 1.25

static func _drink_heal(p: Object, pl: CharacterBody3D, it: Dictionary) -> void:
	var heal: float = float(it.get("heal", 0.0))
	if heal <= 0.0 and App.bal:
		heal = float(App.bal.get("potion_heal"))
	if heal <= 1.0 and App.bal:
		heal = float(App.bal.player_max_hp) * heal
	var secs: float = float(it.get("heal_secs", 0.0))
	if secs > 0.0:
		p.potion_hot_t = secs
		p.potion_hot_left = heal
	else:
		pl.heal(heal)
	if App.bal:
		p.add_mana(float(App.bal.potion_mana))

static func _drink_bonus(p: Object, it: Dictionary) -> void:
	var bonus_id: String = str(it.get("bonus_id", ""))
	var bonus_secs: float = float(it.get("bonus_secs", 0.0))
	if bonus_id != "" and bonus_secs > 0.0:
		p.potion_bonus_id = bonus_id
		p.potion_bonus_amt = float(it.get("bonus_amt", 0.0))
		p.potion_bonus_t = bonus_secs
		if bonus_id == "hp":
			p._refresh_player_hp()

static func _drink_cooldown(p: Object, it: Dictionary) -> void:
	var cd: float = float(it.get("cooldown", 0.0))
	if cd <= 0.0 and App.bal:
		cd = float(App.bal.get("potion_cooldown"))
	p.potion_cd = cd

static func drink(p: Object, it: Dictionary, from_slot: bool) -> String:
	if p.potion_cd > 0.0:
		App.toast(LocS.translate("rules_norm.potion_cooling_down"))
		return LocS.translate("rules_norm.not_ready")
	var ch: int = int(it.get("charges", it.get("stack", 0)))
	if ch <= 0:
		App.toast(LocS.translate("common.no_charges_left_this_run"))
		return LocS.translate("common.empty")
	var pl: CharacterBody3D = p._player()
	if pl == null or not pl.has_method("heal"):
		return LocS.translate("rules_norm.not_now")
	_drink_heal(p, pl, it)
	_drink_bonus(p, it)
	_drink_cooldown(p, it)
	it.charges = ch - 1
	it.stack = 1
	if from_slot:
		p.slots["potion"] = it
		load("res://scripts/data/progress_gear/consumable.gd").sync_slots(p)
	App.sfx("potion")
	App.toast(LocS.translate("rules_norm.potion_instant"))
	return LocS.translate("rules_norm.potion")

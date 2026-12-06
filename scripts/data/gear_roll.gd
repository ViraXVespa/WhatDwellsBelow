extends Object

const ItemNames := preload("res://scripts/data/item_names.gd")
const Affix := preload("res://scripts/data/affixes.gd")
const Balance := preload("res://scripts/data/balance.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func roll_dungeon(slot: String, type_id: String, rarity: String, ilvl: int) -> Dictionary:
	var lv: int = maxi(1, ilvl)
	return _build(slot, type_id, rarity, lv, randf_range(0.5, 1.0), randf_range(0.75, 1.0), PackedStringArray(), {}, false)

static func roll_forge(
	slot: String,
	type_id: String,
	rarity: String,
	ilvl: int,
	smith_lv: int,
	locked: PackedStringArray,
	unlocks: Dictionary,
) -> Dictionary:
	var lv: int = maxi(1, ilvl)
	var max_luck: float = maxf(0.75, float(unlocks.get("luck", 0.75)))
	var min_luck: float = maxf(0.75, max_luck - 0.25)
	var luck: float = randf_range(min_luck, max_luck)
	var quality: float = randf_range(0.5, 1.0)
	if smith_lv >= lv:
		quality = minf(1.0, quality + 0.08 * float(smith_lv - lv + 1))
	else:
		quality = maxf(0.35, quality - 0.06 * float(lv - smith_lv))
	return _build(slot, type_id, rarity, lv, quality, luck, locked, unlocks, true)

static func stamp(it: Dictionary, rolled: Dictionary) -> Dictionary:
	_wipe_stats(it)
	for k: Variant in rolled.keys():
		it[str(k)] = rolled[k]
	return it

static func _wipe_stats(it: Dictionary) -> void:
	for row: Dictionary in Affix.defs():
		it.erase(str(row.get("id", "")))
	it.erase("crit")
	it.erase("spd")
	it.erase("gather")
	it["affixes"] = []
	it["dmg"] = 0
	it["def"] = 0
	it["hp"] = 0

static func _build(
	slot: String,
	type_id: String,
	rarity: String,
	ilvl: int,
	quality: float,
	luck: float,
	locked: PackedStringArray,
	unlocks: Dictionary,
	from_forge: bool,
) -> Dictionary:
	var it: Dictionary = {
		"slot": slot,
		"rarity": rarity,
		"ilvl": ilvl,
		"quality": quality,
		"luck": luck,
		"hold": from_forge,
		"kit_src": "hold" if from_forge else "",
		"affixes": [],
		"dmg": 0,
		"def": 0,
		"hp": 0,
	}
	if slot == "weapon":
		it["weapon"] = type_id
		it["name"] = _wpn_name(type_id)
	elif slot == "tool":
		it["tool"] = type_id
		it["name"] = type_id
	else:
		it["name"] = slot
	it["nk"] = ItemNames.base_nk(slot, type_id)
	if not (it["nk"] as Array).is_empty():
		it["name"] = ItemNames.name_of(it)
	if from_forge:
		ItemNames.forge(it)
	var ids: PackedStringArray = _pick_ids(slot, rarity, locked, unlocks, from_forge)
	var rows: Array = []
	for id: String in ids:
		var use_luck: float = _peak_luck(id, luck, unlocks)
		var val: float = _roll_value(id, ilvl, quality, use_luck)
		rows.append({"id": id, "value": val, "luck": use_luck})
		it[id] = val
	it["affixes"] = rows
	it["dmg"] = int(round(float(it.get(Affix.ID_DMG, 0.0))))
	it["def"] = int(round(float(it.get(Affix.ID_DEF, 0.0))))
	it["hp"] = int(round(float(it.get(Affix.ID_HP, 0.0))))
	return it

static func _peak_luck(id: String, fallback: float, unlocks: Dictionary) -> float:
	var by: Variant = unlocks.get("luck_by_id", {})
	if by is Dictionary and by.has(id):
		return float(by[id])
	return fallback

static func _known_traits(unlocks: Dictionary) -> PackedStringArray:
	var known := PackedStringArray()
	var raw_ids: Variant = unlocks.get("traits", unlocks.get("ids", []))
	if raw_ids is PackedStringArray:
		known = raw_ids
	elif raw_ids is Array:
		for x: Variant in raw_ids:
			known.append(str(x))
	return known

static func _trim_pool(pool: Array, unlocks: Dictionary) -> Array:
	var known: PackedStringArray = _known_traits(unlocks)
	var trimmed: Array = []
	for id: String in pool:
		var keep: bool = id == Affix.ID_DMG or id == Affix.ID_DEF
		if not keep:
			for k: String in known:
				if k == id:
					keep = true
					break
		if keep:
			trimmed.append(id)
	return trimmed

static func _bonus_pool(slot: String, unlocks: Dictionary, from_forge: bool) -> Array:
	var pool: Array = []
	for id: String in Affix.bonus_pool(slot):
		pool.append(id)
	if from_forge:
		var trimmed: Array = _trim_pool(pool, unlocks)
		if not trimmed.is_empty():
			pool = trimmed
	return pool

static func _fill_locked(out: PackedStringArray, used: Dictionary, locked: PackedStringArray, bonus_n: int) -> void:
	for id: String in locked:
		if used.has(id):
			continue
		if out.size() >= 1 + bonus_n:
			break
		out.append(id)
		used[id] = true

static func _fill_pool(out: PackedStringArray, used: Dictionary, pool: Array, bonus_n: int) -> void:
	pool.shuffle()
	for id3: Variant in pool:
		var id := str(id3)
		if used.has(id):
			continue
		if out.size() >= 1 + bonus_n:
			break
		out.append(id)
		used[id] = true

static func _pick_ids(
	slot: String,
	rarity: String,
	locked: PackedStringArray,
	unlocks: Dictionary,
	from_forge: bool,
) -> PackedStringArray:
	var out := PackedStringArray()
	var used: Dictionary = {}
	var prim: String = Affix.primary_id(slot)
	out.append(prim)
	used[prim] = true
	var bonus_n: int = 0 if rarity == "white" else (1 if rarity == "green" else 2)
	var pool: Array = _bonus_pool(slot, unlocks, from_forge)
	_fill_locked(out, used, locked, bonus_n)
	_fill_pool(out, used, pool, bonus_n)
	return out

static func _roll_value(id: String, ilvl: int, quality: float, luck: float) -> float:
	var q: float = clampf(quality, 0.35, 1.25)
	var lk: float = clampf(luck, 0.5, 1.25)
	if Affix.kind_of(id) == Affix.KIND_PCT:
		return (0.02 + Balance.f("affix_pct_per_lv", 0.004) * float(ilvl)) * q * lk
	return (Balance.f("affix_flat_base", 2.0) + Balance.f("affix_flat_per_lv", 0.35) * float(ilvl)) * q * lk

static func _wpn_name(type_id: String) -> String:
	match type_id:
		"great_axe":
			return LocS.translate("common.great_axe")
		"staff":
			return LocS.translate("gear.staff")
		"longbow":
			return LocS.translate("gear.longbow")
		_:
			return type_id

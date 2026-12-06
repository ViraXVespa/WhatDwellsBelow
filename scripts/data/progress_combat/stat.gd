extends Object

const Affix := preload("res://scripts/data/affixes.gd")
const Xp := preload("res://scripts/data/progress_combat/combat_xp.gd")
const XpCurve := preload("res://scripts/data/progress_combat/xp_curve.gd")

static func gear_stat(p, key: String) -> float:
	var n := 0.0
	for s in p.SLOTS:
		var it: Dictionary = p.slots.get(s, {})
		if not it.is_empty():
			n += item_stat(it, key)
	var sets: Dictionary = set_stats(p)
	n += float(sets.get(key, 0.0))
	if key == Affix.ID_CRIT_CHANCE:
		n += float(sets.get("crit", 0.0))
	if key == Affix.ID_MOVE:
		n += float(sets.get("spd", 0.0))
	if key == Affix.ID_GATHER_SPD or key == Affix.ID_YIELD:
		n += float(sets.get("gather", 0.0))
	return n + Xp.consumable_bonus(p, key)

static func _set_stat(c: Dictionary, set_id: String, tiers: int) -> float:
	var n: int = int(c.get(set_id, 0))
	var total := 0.0
	if n >= 1:
		total += App.bal.getv("set_%s_1" % set_id) * float(n)
	for tier: int in range(2, tiers + 1):
		if n >= tier:
			total += App.bal.getv("set_%s_%d" % [set_id, tier])
	return total

static func set_stats(p) -> Dictionary:
	var c: Dictionary = Xp.set_counts(p)
	return {
		"dmg": _set_stat(c, "cinder", 2),
		"def": _set_stat(c, "ash", 3) + _set_stat(c, "iron", 5),
		"hp": _set_stat(c, "tide", 2) + _set_stat(c, "bone", 3),
		"crit": _set_stat(c, "spark", 2),
		"gather": _set_stat(c, "root", 3),
		"spd": _set_stat(c, "veil", 4),
	}

static func _stat_alias(id: String) -> String:
	if id == "crit":
		return Affix.ID_CRIT_CHANCE
	elif id == "spd":
		return Affix.ID_MOVE
	elif id == "gather":
		return Affix.ID_GATHER_SPD
	return id

static func _sum_affix_rows(raw: Variant, want: String) -> float:
	var n := 0.0
	for row: Variant in raw:
		if not (row is Dictionary):
			continue
		var id: String = _stat_alias(str(row.get("id", "")))
		if id == want:
			n += float(row.get("value", 0.0))
	return n

static func _sum_flat_fields(it: Dictionary, want: String) -> float:
	var n := float(it.get(want, 0.0))
	if want == Affix.ID_CRIT_CHANCE:
		n += float(it.get("crit", 0.0))
	elif want == Affix.ID_MOVE:
		n += float(it.get("spd", 0.0))
	elif want == Affix.ID_GATHER_SPD:
		n += float(it.get("gather", 0.0))
	return n

static func _clamp_item_stat(n: float, want: String, lv: int) -> float:
	if Affix.kind_of(want) == Affix.KIND_PCT:
		return clampf(n, 0.0, (0.02 + 0.004 * float(lv)) * 1.25 * 1.25)
	return clampf(n, 0.0, (2.0 + 0.65 * float(lv)) * 1.25 * 1.25)

static func item_stat(it: Dictionary, key: String) -> float:
	if it.is_empty():
		return 0.0
	var want: String = _stat_alias(key)
	var raw: Variant = it.get("affixes", [])
	var n := 0.0
	if raw is Array and not (raw as Array).is_empty():
		n = _sum_affix_rows(raw, want)
	else:
		n = _sum_flat_fields(it, want)
	var lv: int = maxi(1, int(it.get("ilvl", 1)))
	return _clamp_item_stat(n, want, lv)

static func skill_grant_hit(p, is_special := false) -> void:
	if App.weapon == "staff":
		Xp.add_run_xp(p, "staff", App.bal.xp_hit_weapon)
		Xp.add_run_xp(p, "mag" if is_special else "str", App.bal.xp_hit_style)
		App.last_style = "mag" if is_special else "str"
	elif App.weapon == "longbow":
		Xp.add_run_xp(p, "bow", App.bal.xp_hit_weapon)
		Xp.add_run_xp(p, "rng", App.bal.xp_hit_style)
		App.last_style = "rng"
	else:
		Xp.add_run_xp(p, "axe", App.bal.xp_hit_weapon)
		Xp.add_run_xp(p, "str", App.bal.xp_hit_style)
		App.last_style = "str"

static func skill_dmg_mult(p, is_special := false) -> float:
	var wpn := "axe"
	var sty := "str"
	if App.weapon == "staff":
		wpn = "staff"
		sty = "mag" if is_special else "str"
	elif App.weapon == "longbow":
		wpn = "bow"
		sty = "rng"
	var m := 1.0
	m += float(maxi(0, XpCurve.skill_lv(p, wpn) - 1)) * App.bal.skill_dmg_weapon
	m += float(maxi(0, XpCurve.skill_lv(p, sty) - 1)) * App.bal.skill_dmg_style
	if is_special:
		m += float(maxi(0, XpCurve.skill_lv(p, wpn) - 1)) * App.bal.skill_special_bonus
	return m

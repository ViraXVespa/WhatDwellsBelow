extends Object

const Fmt := preload("res://scripts/ui/gear_board/text_fmt.gd")
const Kit := preload("res://scripts/data/gear_rules/rules_kit.gd")
const ItemNames := preload("res://scripts/data/item_names.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static var seen_uids: Dictionary = {}

static func slot_item(slot: String) -> Dictionary:
	var raw: Variant = App.prog.slots.get(slot, {})
	if raw is Dictionary and not (raw as Dictionary).is_empty():
		return raw
	if slot == "weapon":
		var w: String = str(App.prog.pick_weapon)
		if w == "":
			w = str(App.weapon)
		if w == "":
			w = "great_axe"
		return {
			"slot": "weapon",
			"kind": "weapon",
			"weapon": w,
			"name": _weapon_label(w),
			"rarity": "white",
			"kit_src": "starter",
		}
	if slot == "tool":
		var t: String = str(App.prog.tool_type)
		if t == "":
			t = "pickaxe"
		return {
			"slot": "tool",
			"kind": "tool",
			"tool": t,
			"name": ItemNames.type_name("tool", t),
			"nk": ItemNames.base_nk("tool", t),
			"rarity": "white",
			"kit_src": "starter",
		}
	return {}

static func _weapon_label(w: String) -> String:
	match w:
		"staff":
			return LocS.translate("common.lightning_staff")
		"longbow":
			return LocS.translate("skill.bow")
		_:
			return LocS.translate("common.great_axe")

static func _opt_state(cur: Dictionary) -> Dictionary:
	var out: Array = []
	var seen_uid := {}
	var seen_tmpl := {}
	if not cur.is_empty():
		var c: Dictionary = cur.duplicate(true)
		if str(c.get("kit_src", "")) == "":
			c["kit_src"] = "equipped"
		out.append({"it": c, "src": "equipped", "uid": int(c.get("uid", 0))})
		seen_uid[int(c.get("uid", 0))] = true
		seen_tmpl[Fmt._tmpl(c)] = true
	return {"out": out, "seen_uid": seen_uid, "seen_tmpl": seen_tmpl}

static func _opt_seen(st: Dictionary, uid: int, tmpl: String) -> bool:
	var seen_uid: Dictionary = st["seen_uid"]
	var seen_tmpl: Dictionary = st["seen_tmpl"]
	if uid != 0 and seen_uid.has(uid):
		return true
	return seen_tmpl.has(tmpl)

static func _opt_mark(st: Dictionary, uid: int, tmpl: String) -> void:
	(st["seen_uid"] as Dictionary)[uid] = true
	(st["seen_tmpl"] as Dictionary)[tmpl] = true

static func _opt_bag(st: Dictionary, slot: String) -> void:
	var out: Array = st["out"]
	for raw: Variant in App.prog.bag:
		if raw is Dictionary and str(raw.get("slot", "")) == slot:
			if slot == "tool" and str(raw.get("tool", "")) != "" and str(raw.tool) != App.prog.tool_type:
				continue
			var uid := int(raw.uid)
			if _opt_seen(st, uid, Fmt._tmpl(raw)):
				continue
			_opt_mark(st, uid, Fmt._tmpl(raw))
			out.append({"it": raw, "src": "bag", "uid": uid})

static func _opt_starters(st: Dictionary, slot: String) -> void:
	var out: Array = st["out"]
	var seen_tmpl: Dictionary = st["seen_tmpl"]
	if slot == "weapon":
		for w: String in Kit.BUILTIN_WEAPONS:
			var tmpl: String = "weapon:" + w
			if seen_tmpl.has(tmpl):
				continue
			var stt: Dictionary = App.prog.make_weapon(w, "white")
			stt["kit_src"] = "starter"
			seen_tmpl[tmpl] = true
			out.append({"it": stt, "src": "starter", "uid": int(stt.uid)})
	elif slot == "tool":
		for t: String in ["pickaxe", "hatchet"]:
			var tmpl: String = "tool:" + t
			if seen_tmpl.has(tmpl):
				continue
			var tl: Dictionary = App.prog.make_tool(t)
			tl["kit_src"] = "starter"
			seen_tmpl[tmpl] = true
			out.append({"it": tl, "src": "starter", "uid": int(tl.uid)})

static func _opt_holds(st: Dictionary, slot: String) -> void:
	var out: Array = st["out"]
	var holds: Array = App.prog.holds.get(slot, [])
	for h: Variant in holds:
		if h is Dictionary:
			var uid := int(h.uid)
			if _opt_seen(st, uid, Fmt._tmpl(h)):
				continue
			var hd: Dictionary = (h as Dictionary).duplicate(true)
			hd["kit_src"] = "hold"
			_opt_mark(st, uid, Fmt._tmpl(hd))
			out.append({"it": hd, "src": "hold", "uid": uid})

static func _opt_unlocked(st: Dictionary, slot: String) -> void:
	var out: Array = st["out"]
	var seen_tmpl: Dictionary = st["seen_tmpl"]
	var unlocked: Array = []
	if App.prog.get("starters") is Dictionary:
		unlocked = App.prog.starters.get(slot, [])
	for raw_s: Variant in unlocked:
		if raw_s is Dictionary:
			if seen_tmpl.has(Fmt._tmpl(raw_s)):
				continue
			var us: Dictionary = (raw_s as Dictionary).duplicate(true)
			us["kit_src"] = "starter"
			seen_tmpl[Fmt._tmpl(us)] = true
			out.append({"it": us, "src": "starter", "uid": int(us.get("uid", 0))})

static func _opt_bank(st: Dictionary, slot: String) -> void:
	var out: Array = st["out"]
	for raw2: Variant in App.prog.bank_items:
		if raw2 is Dictionary and str(raw2.get("slot", "")) == slot:
			if str(raw2.get("rarity", "white")) == "white":
				continue
			var uid2 := int(raw2.uid)
			if _opt_seen(st, uid2, Fmt._tmpl(raw2)):
				continue
			var bk: Dictionary = (raw2 as Dictionary).duplicate(true)
			bk["kit_src"] = "bank"
			_opt_mark(st, uid2, Fmt._tmpl(bk))
			out.append({"it": bk, "src": "bank", "uid": uid2})

static func options_for(slot: String) -> Array:
	var st: Dictionary = _opt_state(slot_item(slot))
	if App.in_dungeon:
		_opt_bag(st, slot)
		return st["out"]
	_opt_starters(st, slot)
	_opt_holds(st, slot)
	_opt_unlocked(st, slot)
	_opt_bank(st, slot)
	return st["out"]

static func has_unseen(slot: String) -> bool:
	var seen: Array = seen_uids.get(slot, [])
	for row: Dictionary in options_for(slot):
		if str(row.src) == "equipped" or str(row.src) == "starter":
			continue
		var uid := int(row.uid)
		if uid == 0:
			continue
		if seen.find(uid) < 0:
			return true
	return false

static func mark_seen(slot: String) -> void:
	var ids: Array = []
	for row: Dictionary in options_for(slot):
		ids.append(int(row.uid))
	seen_uids[slot] = ids

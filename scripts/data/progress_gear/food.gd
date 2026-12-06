extends Object

## Split from consumable.gd: _classify_food, _fresh_foods, _new_rows....

const Roll := preload("res://scripts/data/progress_gear/consumable_roll.gd")

const FOOD_IDS: PackedStringArray = ["ration", "trail_bread", "stew"]

static func _classify_food(p: Object) -> Dictionary:
	var owned: Array[String] = []
	var not_full: Array[String] = []
	for raw: Variant in _holds(p, "food"):
		var row: Dictionary = raw as Dictionary
		var fid: String = str(row.get("food", ""))
		if fid == "" or fid == "moldy_bread":
			if fid == "moldy_bread":
				owned.append(fid)
				if int(row.get("stack", 0)) < stack_cap():
					not_full.append(fid)
			continue
		owned.append(fid)
		if int(row.get("stack", 0)) < stack_cap():
			not_full.append(fid)
	return {"owned": owned, "not_full": not_full}

static func _fresh_foods(owned: Array[String]) -> Array[String]:
	var fresh: Array[String] = []
	for id: String in FOOD_IDS:
		if not owned.has(id):
			fresh.append(id)
	return fresh

static func _new_rows(fresh: Array[String], limit: int) -> Array:
	var out: Array = []
	var n: int = mini(limit, fresh.size())
	for i: int in n:
		out.append({"food": fresh[i], "mode": "new"})
	return out

static func _holds(p: Object, slot: String) -> Array:
	var raw: Variant = p.holds.get(slot, [])
	if raw is Array:
		return raw
	return []

static func stack_cap() -> int:
	return maxi(1, int(Roll._f("food_bring_max", 20.0)))

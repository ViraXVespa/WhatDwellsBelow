extends Object

## Split from playtest_db.gd: _band_maxes, _behind_score, _better_behind....

const WEAPONS: PackedStringArray = ["great_axe", "staff", "longbow"]

static func _band_maxes(band: Dictionary, level: int) -> Dictionary:
	var max_death: float = 0.0
	var max_dur: float = 0.0
	var max_dmg: float = 0.0
	for wpn: String in WEAPONS:
		var bucket: Dictionary = _band_bucket(band, wpn, level)
		var runs: int = int(bucket.get("runs", 0))
		if runs <= 0:
			continue
		var death_rate: float = float(bucket.get("deaths", 0)) / float(runs)
		var mean_dur: float = float(bucket.get("duration", 0.0)) / float(runs)
		var mean_dmg: float = float(bucket.get("dmg_taken", 0.0)) / float(runs)
		if death_rate > max_death:
			max_death = death_rate
		if mean_dur > max_dur:
			max_dur = mean_dur
		if mean_dmg > max_dmg:
			max_dmg = mean_dmg
	return {"death": max_death, "dur": max_dur, "dmg": max_dmg}

static func _behind_score(cur: Dictionary, runs: int, maxes: Dictionary) -> float:
	var score: float = 0.0
	var death_rate: float = float(cur.get("deaths", 0)) / float(runs)
	var mean_dur: float = float(cur.get("duration", 0.0)) / float(runs)
	var mean_dmg: float = float(cur.get("dmg_taken", 0.0)) / float(runs)
	if float(maxes["death"]) > 0.0:
		score += death_rate / float(maxes["death"])
	if float(maxes["dur"]) > 0.0:
		score += mean_dur / float(maxes["dur"])
	if float(maxes["dmg"]) > 0.0:
		score += mean_dmg / float(maxes["dmg"])
	return score

## The further-behind candidate wins: a weapon with no runs at this level first, then the highest
## behind-score, then the fewest runs.
static func _better_behind(cand: Dictionary, chosen: Dictionary) -> bool:
	var missing: bool = cand["missing"]
	var chosen_missing: bool = chosen["missing"]
	if missing != chosen_missing:
		return missing
	if missing:
		return int(cand["runs"]) < int(chosen["runs"])
	if float(cand["score"]) > float(chosen["score"]):
		return true
	return is_equal_approx(float(cand["score"]), float(chosen["score"])) and int(cand["runs"]) < int(chosen["runs"])

static func _total_runs(band: Dictionary, wpn: String) -> int:
	var by_v: Variant = band.get(wpn, {})
	if not (by_v is Dictionary):
		return 0
	var n: int = 0
	for key: Variant in (by_v as Dictionary).keys():
		var cur_v: Variant = (by_v as Dictionary).get(key, {})
		if cur_v is Dictionary:
			n += int((cur_v as Dictionary).get("runs", 0))
	return n

static func _band_bucket(band: Dictionary, wpn: String, level: int) -> Dictionary:
	var by_v: Variant = band.get(wpn, {})
	if not (by_v is Dictionary):
		return {}
	var cur_v: Variant = (by_v as Dictionary).get(str(level), {})
	if cur_v is Dictionary:
		return cur_v
	return {}

static func _level_has_rows(band: Dictionary, level: int) -> bool:
	for wpn: String in WEAPONS:
		if int(_band_bucket(band, wpn, level).get("runs", 0)) > 0:
			return true
	return false

static func _seed_weapon(band: Dictionary) -> String:
	var fewest: String = str(WEAPONS[0])
	var fewest_n: int = _total_runs(band, fewest)
	for wpn: String in WEAPONS:
		var n: int = _total_runs(band, wpn)
		if n == 0:
			return wpn
		if n < fewest_n:
			fewest = wpn
			fewest_n = n
	return fewest

static func _furthest_behind(band: Dictionary, level: int) -> String:
	var maxes: Dictionary = _band_maxes(band, level)
	var chosen: Dictionary = {}
	for wpn: String in WEAPONS:
		var cur: Dictionary = _band_bucket(band, wpn, level)
		var runs: int = int(cur.get("runs", 0))
		var missing: bool = runs <= 0
		var score: float = 0.0
		if not missing:
			score = _behind_score(cur, runs, maxes)
		var cand: Dictionary = {"wpn": wpn, "missing": missing, "runs": runs, "score": score}
		if chosen.is_empty() or _better_behind(cand, chosen):
			chosen = cand
	return str(chosen.get("wpn", ""))

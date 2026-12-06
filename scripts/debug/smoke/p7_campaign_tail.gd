extends Object

## Split from p7_campaign.gd: _campaign_tail, _campaign_counts, _campaign_marks....

const Campaign := preload("res://scripts/debug/playtest/campaign_run.gd")
const PlaytestDb := preload("res://scripts/debug/playtest_db.gd")
const LiveSmoke := preload("res://scripts/debug/playtest/live_smoke.gd")

static func _campaign_tail(picked: String) -> bool:
	var counts: Dictionary = _campaign_counts()
	var empty_dir: String = "user://playtest/smoke-band-empty"
	PlaytestDb.clear_dir(empty_dir)
	var seeded: String = PlaytestDb.pick_weapon({"great_axe": 3, "staff": 3, "longbow": 3}, empty_dir)
	var clear_dir: String = "user://playtest/smoke-floor5"
	Campaign.reset(clear_dir)
	var marks: Dictionary = _campaign_marks(clear_dir)
	var start_ok: bool = _campaign_start_ok()
	var gather_ok: bool = _campaign_gather_ok()
	var until_ok: bool = _campaign_until_ok()
	var ok: bool = _campaign_tail_ok(counts, marks, picked, seeded, start_ok) and gather_ok and until_ok
	if not ok:
		printerr("P7: campaign_skill=%s gold=%s gear=%d weapon=%s seed=%s floor=%s limit=%s skip=%s done=%s start=%s gather=%s until=%s" % [str(counts["skill_ok"]), str(counts["gold_ok"]), int(counts["gear_n"]), picked, seeded, str(marks["floor_ok"]), str(marks["limit_ok"]), str(marks["skip_ok"]), str(marks["done_ok"]), str(start_ok), str(gather_ok), str(until_ok)])
	return ok

static func _campaign_counts() -> Dictionary:
	var skill_ok: bool = is_equal_approx(float(App.prog.skills_perm.get("smith", 0.0)), 17.0)
	var gold_ok: bool = App.bank_gold == 41
	var gear_n: int = 0
	for piece: Variant in App.prog.bank_items:
		if piece is Dictionary and str(piece.get("weapon", "")) != "" and int(piece.get("ilvl", 0)) == 3:
			gear_n += 1
	return {"skill_ok": skill_ok, "gold_ok": gold_ok, "gear_n": gear_n}

static func _campaign_marks(clear_dir: String) -> Dictionary:
	var floor_ok: bool = (not Campaign.floor_cleared(4, true)) and Campaign.floor_cleared(5, true) and Campaign.floor_cleared(6, false)
	var limit_ok: bool = Campaign.ignores_limit("campaign") and not Campaign.ignores_limit("fresh")
	Campaign.mark("great_axe", clear_dir)
	var skip_wpn: String = Campaign.next_weapon(clear_dir)
	var skip_ok: bool = skip_wpn != "great_axe" and skip_wpn != ""
	Campaign.mark("staff", clear_dir)
	Campaign.mark("longbow", clear_dir)
	var done_ok: bool = Campaign.next_weapon(clear_dir) == ""
	Campaign.reset(clear_dir)
	return {"floor_ok": floor_ok, "limit_ok": limit_ok, "skip_ok": skip_ok, "done_ok": done_ok}

static func _campaign_start_ok() -> bool:
	var was_deep: int = int(App.prog.deepest)
	App.prog.deepest = 1
	var start_low: bool = Campaign.dive_floor() == 1
	App.prog.deepest = 5
	var start_high: bool = Campaign.dive_floor() == 4
	App.prog.deepest = was_deep
	return start_low and start_high

static func _campaign_gather_ok() -> bool:
	return LiveSmoke.GATHER_FLAG == "--wdb-pt-gather" and LiveSmoke.gather_limit() == 0 and not LiveSmoke.gather_full()

static func _campaign_until_ok() -> bool:
	return LiveSmoke.UNTIL_DEATH_FLAG == "--wdb-pt-until-death" and not LiveSmoke.until_death() and LiveSmoke.UNTIL_LIVE_FLAG == "--wdb-pt-until-live" and not LiveSmoke.until_live()

static func _campaign_tail_ok(counts: Dictionary, marks: Dictionary, picked: String, seeded: String, start_ok: bool) -> bool:
	return bool(counts["skill_ok"]) and bool(counts["gold_ok"]) and int(counts["gear_n"]) == 3 and picked == "longbow" and seeded == "great_axe" and bool(marks["floor_ok"]) and bool(marks["limit_ok"]) and bool(marks["skip_ok"]) and bool(marks["done_ok"]) and start_ok

extends Object

## Split from smoke_p7.gd: campaign_check, _campaign_body, _campaign_snap....

const LiveSmoke := preload("res://scripts/debug/playtest/live_smoke.gd")
const PlaytestDb := preload("res://scripts/debug/playtest_db.gd")
const PlaytestSim := preload("res://scripts/debug/playtest/sim.gd")
const Campaign := preload("res://scripts/debug/playtest/campaign_run.gd")
const Store := preload("res://scripts/data/save_store.gd")
const Policy := preload("res://scripts/debug/playtest_ai/ai_policy.gd")
const Misc := preload("res://scripts/debug/playtest_ai/ai_misc.gd")
const Near := preload("res://scripts/world/player/near_interact.gd")

static func campaign_check() -> void:
	if OS.has_feature("web"):
		printerr("P7: campaign_skip=web")
		return
	var snap: Dictionary = _campaign_snap()
	var clear_snap: Dictionary = _one_file_snap("user://playtest/campaign/floor5.json")
	var prev_slot: String = ""
	if App.debug != null and App.debug.play != null:
		prev_slot = str(App.debug.play.slot)
	var ok: bool = _campaign_body()
	if App.debug != null and App.debug.play != null:
		App.debug.play.slot = prev_slot
	_campaign_restore(snap)
	_one_file_restore(clear_snap)
	if ok:
		printerr("P7: campaign_ok=true")
	else:
		printerr("ERROR: Failed playtest campaign slot")

static func _campaign_body() -> bool:
	if App.debug == null or App.debug.play == null:
		return false
	if not _campaign_gates():
		return false
	var pt: Node = App.debug.play
	_campaign_seed(pt)
	var levels: Dictionary = _campaign_levels()
	if levels.is_empty():
		return false
	var picked: String = _campaign_band(levels, pt)
	return _campaign_tail(picked)

static func _campaign_gates() -> bool:
	if not _campaign_sanity():
		return false
	if not App.debug.play.has_method("queue_campaign"):
		return false
	if not _campaign_flags():
		return false
	if Store.dir_for("campaign") != "user://playtest/campaign":
		return false
	return true

static func _campaign_sanity() -> bool:
	var depth_ok: bool = Policy.yields_for_depth("campaign", true) and not Policy.yields_for_depth("campaign", false) and not Policy.yields_for_depth("fresh", true)
	var reach_ok: bool = is_equal_approx(Misc.press_at(1.7), 1.7) and is_equal_approx(Misc.press_at(0.4), 1.18)
	var aim_ok: bool = _aim_press_ok()
	if not depth_ok or not reach_ok or not aim_ok:
		printerr("P7: campaign_depth=%s reach=%s aim=%s" % [str(depth_ok), str(reach_ok), str(aim_ok)])
		return false
	return true

static func _campaign_flags() -> bool:
	if LiveSmoke.CAMPAIGN_FLAG != "--wdb-pt-campaign":
		return false
	if LiveSmoke.GATHER_FLAG != "--wdb-pt-gather" or LiveSmoke.gather_limit() != 0 or LiveSmoke.gather_full():
		return false
	if LiveSmoke.UNTIL_DEATH_FLAG != "--wdb-pt-until-death" or LiveSmoke.until_death():
		return false
	if LiveSmoke.UNTIL_LIVE_FLAG != "--wdb-pt-until-live" or LiveSmoke.until_live():
		return false
	return true

static func _campaign_seed(pt: Node) -> void:
	Store.wipe_slot("campaign")
	pt.slot = "campaign"
	PlaytestSim.prep_slot(pt)
	App.prog.skills_perm["smith"] = 17.0
	App.bank_gold = 41
	App.prog.bank_items.append(App.prog.make_weapon("great_axe", "blue", 3))
	App.prog.bank_items.append(App.prog.make_weapon("staff", "blue", 3))
	App.prog.bank_items.append(App.prog.make_weapon("longbow", "blue", 3))
	Store.save_slot("campaign")

static func _campaign_levels() -> Dictionary:
	var levels: Dictionary = PlaytestDb.owned_levels()
	if int(levels.get("great_axe", 0)) != 3 or int(levels.get("staff", 0)) != 3 or int(levels.get("longbow", 0)) != 3:
		printerr("P7: campaign_levels=" + str(levels))
		return {}
	return levels

static func _campaign_band(levels: Dictionary, pt: Node) -> String:
	var band_dir: String = "user://playtest/smoke-band"
	PlaytestDb.clear_dir(band_dir)
	PlaytestDb.note_weapon_band({"start_weapon": "great_axe", "duration": 10.0, "dmg_taken": 4.0, "end_cond": "extraction", "gear": [{"slot": "weapon", "ilvl": 3}]}, band_dir)
	PlaytestDb.note_weapon_band({"start_weapon": "staff", "duration": 10.0, "dmg_taken": 4.0, "end_cond": "extraction", "gear": [{"slot": "weapon", "ilvl": 3}]}, band_dir)
	var picked: String = PlaytestDb.pick_weapon(levels, band_dir)
	PlaytestSim.prep_slot(pt)
	return picked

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

static func _aim_press_ok() -> bool:
	var pt: Node = App.playtest as Node
	if pt == null or pt.get_tree() == null:
		return false
	var root: Node = pt.get_tree().root
	var host: Node3D = Node3D.new()
	var door_s: GDScript = load("res://scripts/world/boss_door.gd") as GDScript
	var door: Node3D = door_s.new() as Node3D
	var stair_s: GDScript = load("res://scripts/world/interact.gd") as GDScript
	var stairs: Node3D = stair_s.new() as Node3D
	root.add_child(host)
	root.add_child(door)
	root.add_child(stairs)
	host.global_position = Vector3(800.0, 0.0, 800.0)
	door.global_position = Vector3(801.6, 0.0, 800.0)
	stairs.global_position = Vector3(801.0, 0.0, 800.0)
	var prev_on: bool = bool(pt.get("ai_on"))
	var prev_goal: Variant = pt.get("path_goal")
	pt.set("ai_on", true)
	pt.set("path_goal", door)
	var far_door: Node = Near.aimed(host, 1.25)
	pt.set("path_goal", stairs)
	var stair_hit: Node = Near.aimed(host, 1.25)
	stairs.global_position = Vector3(802.0, 0.0, 800.0)
	var stair_far: Node = Near.aimed(host, 1.25)
	pt.set("ai_on", false)
	var off_hit: Node = Near.aimed(host, 1.25)
	pt.set("ai_on", prev_on)
	pt.set("path_goal", prev_goal)
	host.free()
	door.free()
	stairs.free()
	return far_door == door and stair_hit == stairs and stair_far == null and off_hit == null

static func _one_file_snap(path: String) -> Dictionary:
	var had: bool = FileAccess.file_exists(path)
	var text: String = ""
	if had:
		text = FileAccess.get_file_as_string(path)
	return {"path": path, "had": had, "text": text}

static func _one_file_restore(snap: Dictionary) -> void:
	_restore_save(str(snap.get("path", "")), bool(snap.get("had", false)), str(snap.get("text", "")))

static func _campaign_snap() -> Dictionary:
	return _files_snap("campaign")

static func _campaign_restore(snap: Dictionary) -> void:
	_files_restore(snap)

static func _restore_save(path: String, had: bool, text: String) -> void:
	if path == "":
		return
	if not had:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if handle == null:
		return
	handle.store_string(text)
	handle.close()

static func _files_snap(slot: String) -> Dictionary:
	var pri: String = Store.primary_path(slot)
	var bak: String = Store.backup_path(slot)
	var had_pri: bool = FileAccess.file_exists(pri)
	var had_bak: bool = FileAccess.file_exists(bak)
	var pri_text: String = ""
	var bak_text: String = ""
	if had_pri:
		pri_text = FileAccess.get_file_as_string(pri)
	if had_bak:
		bak_text = FileAccess.get_file_as_string(bak)
	return {
		"had_pri": had_pri,
		"had_bak": had_bak,
		"pri": pri_text,
		"bak": bak_text,
		"pri_path": pri,
		"bak_path": bak,
	}

static func _files_restore(snap: Dictionary) -> void:
	_restore_save(str(snap.get("pri_path", "")), bool(snap.get("had_pri", false)), str(snap.get("pri", "")))
	_restore_save(str(snap.get("bak_path", "")), bool(snap.get("had_bak", false)), str(snap.get("bak", "")))

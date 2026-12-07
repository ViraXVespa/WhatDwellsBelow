extends SceneTree

## Behavioural check for the inventory & gear machinery
## (design/systems/inventory-and-gear.md, CM-systems-inventory-and-gear).
##
## The Python suite (tests/test_inventory_system.py) guards the
## code and data shapes structurally; this script proves the
## behaviour: the domain store's round-trip and the golden save,
## source-band impossibility and roll determinism (through the
## roll engine directly, where sampling is cheap), the affix
## rules (bonus counts, no-duplicate + the Damage/Defense
## exception), Analyze → the forge book (readout, coverage,
## unlock), the forge (luck window, locks, holds cap, queue
## pause/resume and refund-the-unfinished), duplicate detection
## and opt-in salvage with its keep-bars, the white/starter
## path, the stakes loop, bag growth through the upgrade API,
## the potion/food distinction and the recharge cap rule, and
## the reforge/augment seams refusing plainly.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/inventory_service_check.gd
##
## Prints "WDB INVENTORY CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise. All
## saves happen under user://inventory_check/ — player saves
## are never touched.

var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService

const SWORD := {"class_id": "ember-sword", "slot": "weapon", "type": "sword"}
const SHIELD := {"class_id": "oak-shield", "slot": "shield", "type": "shield"}


func _init() -> void:
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_store_round_trip()
	_golden_save()
	_source_bands()
	_roll_determinism()
	_affix_rules()
	_analyze_and_book()
	_forge_flow()
	_forge_queue_pause_and_refund()
	_salvage_discipline()
	_white_starter_path()
	_stakes_loop()
	_bag_and_upgrades()
	_potions_and_food()
	_top_end_seams()
	_set_counts()
	if _failures.is_empty():
		print("WDB INVENTORY CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


## A save service + inventory service pair over a fresh root.
## With `full` the service also gets a settings service and a
## progression service bound (both over the same root), the way
## the composer binds them.
func _services(root: String, full: bool = false) -> Array:
	_wipe(root)
	var save := SaveService.new(root)
	save.bind_loc(_loc)
	save.register_core_stores()
	var gear := InventoryService.new()
	gear.bind(save, _game_data)
	gear.register_store()
	var extras: Dictionary = {}
	if full:
		var settings := SettingsService.new()
		settings.bind(save, _loc)
		settings.load_profile()
		gear.bind_settings(settings)
		extras["settings"] = settings
		var progression := ProgressionService.new()
		progression.bind(save, _game_data)
		gear.bind_progression(progression)
		extras["progression"] = progression
	return [save, gear, extras]


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


## A valid instance record with the given bones; tests dress it.
## Written through the save service directly, the way a loaded
## save would present it — full control of quality and luck,
## which the salvage and book rules read exactly.
func _piece(id: String, slot_id: String, type_id: String, rarity: String,
		il: int, quality: float, luck: float, affix_ids: Array,
		location: String = "bank", kind: String = "gear") -> Dictionary:
	var rows: Array = []
	for affix_id in affix_ids:
		rows.append({"id": affix_id, "value": 10.0})
	return {
		"id": id, "class_id": "fixture-" + type_id, "slot": slot_id,
		"type": type_id, "kind": kind, "item_level": il, "rarity": rarity,
		"quality": quality, "luck": luck, "affixes": rows,
		"location": location, "at_risk": false, "set_id": "",
		"selectable_starter": false, "charges": 0, "charge_cap": 0,
		"heal_amount": 0.0, "heal_speed": 0.0, "count": 1,
	}


func _state(instances: Array) -> Dictionary:
	return {"instances": instances, "forge_book": {}, "forge_queue": [],
		"upgrades": [], "equipped_potion": "", "forge_paused": false,
		"next_seq": 100}


# --- The store ---------------------------------------------------------

func _store_round_trip() -> void:
	var pair := _services("user://inventory_check/round_trip")
	var gear: InventoryService = pair[1]
	_expect(gear.open_character("delver-one"), "round trip: open failed")
	gear.seed_rng(99)
	var drop := gear.roll_drop("guardian", SWORD, 7)
	_expect(not drop.is_empty(), "round trip: guardian drop refused")
	_expect(str(drop["rarity"]) == "blue", "round trip: a guardian drop is blue")
	_expect(str(drop["location"]) == "bag", "round trip: a drop lands in the bag")
	_expect(gear.bag_count() == 1, "round trip: bag count wrong")
	var events := gear.drain_events()
	_expect(events.size() == 1 and str(events[0]["event"]) == "item_picked_up",
			"round trip: the pickup event was not emitted")
	_expect(gear.close_character(), "round trip: close failed")
	_expect(gear.open_character("delver-one"), "round trip: reopen failed")
	var back := gear.instance(str(drop["id"]))
	_expect(not back.is_empty() and str(back["class_id"]) == "ember-sword"
			and int(back["item_level"]) == 7,
			"round trip: the piece did not round-trip exactly")
	_expect(gear.problems().is_empty(),
			"round trip: unexpected problems %s" % str(gear.problems()))


## The golden inventory save (tests/fixtures/saves/golden/
## inventory/v1.json) loads clean through the real discipline —
## envelope, checksum, validator — and presents its state
## exactly: a campaign mid-forge, the book partly learned, a
## potion equipped, a bag upgrade applied.
func _golden_save() -> void:
	var root := "user://inventory_check/golden"
	_wipe(root)
	var target := root.path_join("characters/golden-delver")
	DirAccess.make_dir_recursive_absolute(target)
	var out := FileAccess.open(target.path_join("inventory.json"), FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/inventory/v1.json"))
	out.close()
	var save := SaveService.new(root)
	save.bind_loc(_loc)
	save.register_core_stores()
	var gear := InventoryService.new()
	gear.bind(save, _game_data)
	gear.register_store()
	_expect(gear.open_character("golden-delver"), "golden: the golden save did not open")
	_expect(gear.instances().size() == 7, "golden: expected 7 instances")
	_expect(gear.bag_capacity() == 34, "golden: the bag upgrade did not apply (28 + 6)")
	_expect(gear.equipped_potion().get("charges", 0) == 2,
			"golden: the equipped potion did not present")
	var coverage := gear.book_coverage("weapon", "sword", "blue")
	_expect(int(coverage["analyzed"]) == 4 and int(coverage["pool"]) == 11,
			"golden: book coverage wrong: %s" % str(coverage))
	_expect(gear.forge_queue().size() == 1
			and str(gear.forge_queue()[0]["state"]) == "working",
			"golden: the working forge job did not present")
	gear.seed_rng(7)
	gear.advance_forge(30.0)
	_expect(str(gear.forge_queue()[0]["state"]) == "done",
			"golden: the job did not finish on its remaining interval")
	_expect(gear.forge_results().size() == 2,
			"golden: the anvil should hold the made piece and the new one")
	_expect(gear.problems().is_empty(),
			"golden: unexpected problems %s" % str(gear.problems()))


# --- Bands and determinism (the engine, sampled directly) ---------------

func _engine() -> RollEngine:
	return RollEngine.new(_game_data.get_set("gear_rules"))


func _source_bands() -> void:
	var engine := _engine()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	# The bands themselves are the settled data.
	_expect(engine.source_band("trash_mob") == ["white", "green", "blue"],
			"bands: trash band wrong")
	_expect(engine.source_band("guardian") == ["blue"], "bands: guardian band wrong")
	_expect(engine.source_band("gate_master") == ["purple"],
			"bands: gate master band wrong")
	_expect(engine.source_band("milestone_boss") == ["orange", "red"],
			"bands: milestone band wrong")
	# Sampling can only ever land inside the band: impossibility
	# by construction, proven by volume.
	for source in engine.source_ids():
		var band := engine.source_band(source)
		for i in 300:
			var rolled := engine.roll_drop(SWORD, source, 10, rng)
			_expect(band.has(str(rolled["rarity"])),
					"bands: %s produced %s outside %s" % [source, str(rolled["rarity"]), str(band)])
			if not _failures.is_empty():
				return
	# The doc's named cases, stated flatly.
	for i in 200:
		var rolled := engine.roll_drop(SWORD, "trash_mob", 10, rng)
		_expect(GearRecord.rarity_rank(str(rolled["rarity"])) <= GearRecord.rarity_rank("blue"),
				"bands: a trash mob rolled above blue")


func _roll_determinism() -> void:
	var engine := _engine()
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 777
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 777
	for i in 12:
		var a := engine.roll_drop(SHIELD, "guardian_chest", 9, rng_a)
		var b := engine.roll_drop(SHIELD, "guardian_chest", 9, rng_b)
		_expect(str(a["rarity"]) == str(b["rarity"])
				and _near(float(a["quality"]), float(b["quality"]))
				and _near(float(a["luck"]), float(b["luck"]))
				and str(a["affixes"]) == str(b["affixes"]),
				"determinism: same-seed rolls diverged at %d" % i)
	# The service honours its injected seed the same way.
	var pair_a := _services("user://inventory_check/determinism_a")
	var pair_b := _services("user://inventory_check/determinism_b")
	var gear_a: InventoryService = pair_a[1]
	var gear_b: InventoryService = pair_b[1]
	gear_a.open_character("delver")
	gear_b.open_character("delver")
	gear_a.seed_rng(31)
	gear_b.seed_rng(31)
	var drop_a := gear_a.roll_drop("ordinary_chest", SWORD, 6)
	var drop_b := gear_b.roll_drop("ordinary_chest", SWORD, 6)
	_expect(str(drop_a["affixes"]) == str(drop_b["affixes"])
			and _near(float(drop_a["luck"]), float(drop_b["luck"])),
			"determinism: service rolls diverged under one seed")


func _affix_rules() -> void:
	var engine := _engine()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# Red: primary + 5 bonuses, no duplicates except the
	# Damage/Defense exception (at most two rows of those).
	for i in 200:
		var piece := engine.roll_forged(SWORD, "red", 20, [], 1.2, 0.9, rng)
		var counts: Dictionary = {}
		for row in piece["affixes"]:
			var affix_id := str((row as Dictionary)["id"])
			counts[affix_id] = int(counts.get(affix_id, 0)) + 1
		_expect((piece["affixes"] as Array).size() == 6,
				"affixes: a red weapon must carry primary + 5")
		for affix_id in counts.keys():
			var allowed := 2 if affix_id in ["damage", "defense"] else 1
			_expect(int(counts[affix_id]) <= allowed,
					"affixes: '%s' broke the no-duplicate rule" % affix_id)
		_expect(_near(float(piece["affixes"][0]["value"]),
				engine.affix_value("damage", 20, "red",
						float(piece["quality"]), float(piece["luck"]))),
				"affixes: row value is not base x Quality x Luck")
	# The tool family fills red exactly from its grown pool.
	var tool := engine.roll_forged(
			{"class_id": "pickaxe", "slot": "tool", "type": "pickaxe"},
			"red", 12, [], 1.2, 0.9, rng)
	_expect((tool["affixes"] as Array).size() == 6,
			"affixes: a red tool must carry primary + 5 from its pool of 5 + primary")
	# Whites: primaries only, fixed Quality and Luck.
	var white := engine.make_white(SWORD, 4)
	_expect((white["affixes"] as Array).size() == 1
			and str(white["affixes"][0]["id"]) == "damage"
			and _near(float(white["quality"]), 1.0)
			and _near(float(white["luck"]), 1.0),
			"affixes: a white is its primary at fixed Quality and Luck")
	var white_shield := engine.make_white(SHIELD, 4)
	_expect((white_shield["affixes"] as Array).size() == 2,
			"affixes: a white shield carries both its primaries (Defense, Block)")
	var quiver := engine.make_white(
			{"class_id": "quiver", "slot": "quiver", "type": "quiver"}, 4)
	_expect((quiver["affixes"] as Array).size() == 1
			and str(quiver["affixes"][0]["id"]) == "attack_speed",
			"affixes: a deterministic quiver takes its first primary")


# --- Analyze and the book -------------------------------------------------

func _analyze_and_book() -> void:
	var pair := _services("user://inventory_check/analyze")
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var blue := _piece("piece-a", "weapon", "sword", "blue", 10, 1.0, 1.15,
			["damage", "life_steal", "splash"], "bag")
	var white := _piece("piece-w", "weapon", "sword", "white", 3, 1.0, 1.0,
			["damage"], "bag")
	var potion := _piece("piece-p", "tool", "potion", "", 1, 1.0, 1.0, [], "bag", "potion")
	potion["charge_cap"] = 3
	potion["charges"] = 3
	_expect(save.save_store("inventory", _state([blue, white, potion]), "delver"),
			"analyze: seeding the store was refused")
	_expect(gear.open_character("delver"), "analyze: open failed")
	# The exclusion list: whites and potions are never analyzable.
	_expect(gear.analyze_preview("piece-w").is_empty(),
			"analyze: a white must not be analyzable")
	_expect(gear.analyze_preview("piece-p").is_empty(),
			"analyze: a potion must not be analyzable")
	# The readout: everything is new, the IL gain is the piece's
	# level, and previewing destroys nothing.
	var preview := gear.analyze_preview("piece-a")
	_expect(int(preview["item_level_gain"]) == 10 and bool(preview["would_unlock"]),
			"analyze: readout wrong for a first analysis: %s" % str(preview))
	_expect((preview["new_affixes"] as Array).size() == 3,
			"analyze: readout must name all three new affixes")
	_expect(not gear.instance("piece-a").is_empty(),
			"analyze: the preview destroyed the piece")
	# Analyzing destroys and teaches: max IL, per-affix peaks,
	# the entry's luck peak.
	var readout := gear.analyze("piece-a")
	_expect(not readout.is_empty() and gear.instance("piece-a").is_empty(),
			"analyze: the piece was not destroyed")
	var entry := gear.book_entry("weapon", "sword", "blue")
	_expect(int(entry["max_item_level"]) == 10 and _near(float(entry["luck_peak"]), 1.15),
			"analyze: the book did not keep the max IL and luck peak")
	_expect(_near(float((entry["affixes"] as Dictionary)["life_steal"]), 1.15),
			"analyze: the book did not record the affix's luck peak")
	_expect(gear.forge_unlocked("weapon", "sword", "blue"),
			"analyze: the analyzed rarity did not unlock in the book")
	var coverage := gear.book_coverage("weapon", "sword", "blue")
	_expect(int(coverage["analyzed"]) == 3 and int(coverage["pool"]) == 11
			and _near(float(coverage["fraction"]), 3.0 / 11.0),
			"analyze: coverage wrong: %s" % str(coverage))
	var events := gear.drain_events()
	_expect(events.size() == 1 and str(events[0]["event"]) == "item_analyzed",
			"analyze: the analyzed event was not emitted")


# --- The forge ---------------------------------------------------------------

func _forge_flow() -> void:
	var pair := _services("user://inventory_check/forge", true)
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var progression: ProgressionService = pair[2]["progression"]
	var teacher := _piece("piece-t", "weapon", "sword", "blue", 10, 1.0, 1.2,
			["damage", "life_steal", "splash"], "bag")
	_expect(save.save_store("inventory", _state([teacher]), "delver"),
			"forge: seeding the store was refused")
	_expect(gear.open_character("delver"), "forge: open failed")
	_expect(progression.open_character("delver"), "forge: progression open failed")
	gear.analyze("piece-t")
	gear.drain_events()
	# Refusals: white, an unanalyzed rarity, an item level above
	# the book's max, a lock the book has not analyzed.
	_expect(gear.quote_forge(SWORD, "white", 1, 1).is_empty(),
			"forge: white must not be forgeable")
	_expect(gear.quote_forge(SWORD, "purple", 1, 1).is_empty(),
			"forge: an unanalyzed rarity must not be forgeable")
	_expect(gear.quote_forge(SWORD, "blue", 11, 1).is_empty(),
			"forge: an item level above the book's max must refuse")
	_expect(gear.quote_forge(SWORD, "blue", 5, 1, ["thorns"]).is_empty(),
			"forge: a lock the book has not analyzed must refuse")
	_expect(gear.quote_forge(SWORD, "blue", 5, 1,
			["life_steal", "splash", "damage"]).is_empty(),
			"forge: locks beyond the tier's count must refuse")
	# Quote math: (45 base + 2 x IL 5) x 2 pieces = 110; one
	# lock multiplies by 4 -> 440. Time: (20 + 1 x 5) x 2 = 50.
	var quote := gear.quote_forge(SWORD, "blue", 5, 2)
	_expect(int(quote["gold"]) == 110 and _near(float(quote["seconds"]), 50.0),
			"forge: quote math wrong: %s" % str(quote))
	var locked := gear.quote_forge(SWORD, "blue", 5, 2, ["life_steal"])
	_expect(int(locked["gold"]) == 440,
			"forge: a lock must multiply cost sharply: %s" % str(locked))
	# Forge two with the lock: both pieces carry life_steal,
	# luck inside [0.9 x peak, peak), and the batch pays its
	# Smithing XP through the bound progression service.
	gear.seed_rng(1234)
	var job := gear.start_forge(SWORD, "blue", 5, 2, ["life_steal"])
	_expect(not job.is_empty() and int(job["cost_paid"]) == 440,
			"forge: the job did not record its quote as cost_paid")
	gear.advance_forge(50.0)
	var results := gear.forge_results()
	_expect(results.size() == 2, "forge: the batch did not finish onto the anvil")
	for piece in results:
		var ids: Array[String] = []
		for row in piece["affixes"]:
			ids.append(str((row as Dictionary)["id"]))
		_expect(ids.has("life_steal"), "forge: the locked trait is missing")
		_expect(float(piece["luck"]) >= 0.9 * 1.2 - 0.0001
				and float(piece["luck"]) < 1.2,
				"forge: forged luck escaped the window below the peak")
	_expect(progression.permanent_xp("smithing") > 0.0,
			"forge: finished pieces paid no Smithing XP")
	var events := gear.drain_events()
	var saw_completed := false
	for event in events:
		if str(event["event"]) == "forge_completed":
			saw_completed = true
	_expect(saw_completed, "forge: forge_completed was not emitted")
	# Holds: the cap is 3 per type per slot. Pick both results,
	# forge one more batch of two, pick one (cap reached), and
	# the fourth pick must refuse until a hold is released.
	_expect(gear.pick_hold(str(results[0]["id"])), "forge: first hold pick refused")
	_expect(gear.pick_hold(str(results[1]["id"])), "forge: second hold pick refused")
	gear.start_forge(SWORD, "blue", 5, 2)
	gear.advance_forge(50.0)
	var second := gear.forge_results()
	_expect(second.size() == 2, "forge: the second batch did not finish")
	_expect(gear.pick_hold(str(second[0]["id"])), "forge: third hold pick refused")
	_expect(not gear.pick_hold(str(second[1]["id"])),
			"forge: a fourth hold of one type in one slot must refuse")
	_expect(gear.release_hold(str(results[0]["id"])), "forge: releasing a hold failed")
	_expect(gear.pick_hold(str(second[1]["id"])),
			"forge: a freed hold slot must accept the pick")
	# Keep-old-holds escape: resolving moves the rest to the bank.
	gear.start_forge(SWORD, "blue", 5, 1)
	gear.advance_forge(25.0)
	_expect(gear.resolve_forge_results() == 1,
			"forge: resolving the results did not bank the leftover piece")
	_expect(gear.forge_results().is_empty(), "forge: the anvil should be empty")


func _forge_queue_pause_and_refund() -> void:
	var pair := _services("user://inventory_check/queue")
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var teacher := _piece("piece-t", "weapon", "sword", "blue", 10, 1.0, 1.2,
			["damage", "life_steal", "splash"], "bag")
	_expect(save.save_store("inventory", _state([teacher]), "delver"),
			"queue: seeding the store was refused")
	_expect(gear.open_character("delver"), "queue: open failed")
	gear.analyze("piece-t")
	gear.drain_events()
	gear.seed_rng(8)
	# Four pieces at 25 s each (quote: (20 + 5) x 4 = 100 s,
	# gold (45 + 10) x 4 = 220).
	var job := gear.start_forge(SWORD, "blue", 5, 4)
	_expect(int(job["cost_paid"]) == 220, "queue: cost_paid wrong: %s" % str(job))
	gear.advance_forge(25.0)
	_expect(gear.forge_results().size() == 1, "queue: one piece should be made")
	# Pausing freezes the queue outright; resuming continues it.
	gear.set_forge_paused(true)
	gear.advance_forge(75.0)
	_expect(gear.forge_results().size() == 1,
			"queue: a paused queue must not advance")
	gear.set_forge_paused(false)
	# Cancel: the made piece stays at the anvil; the three
	# unmade pieces refund 3/4 of the recorded cost (165).
	var outcome := gear.cancel_forge_job(str(job["id"]))
	_expect(int(outcome["refund_gold"]) == 165,
			"queue: refund wrong: %s" % str(outcome))
	_expect((outcome["made"] as Array).size() == 1
			and gear.forge_results().size() == 1,
			"queue: the made piece must survive the cancel at the anvil")
	_expect(gear.forge_queue().is_empty(), "queue: the cancelled job must leave")
	_expect(gear.cancel_forge_job(str(job["id"])).is_empty(),
			"queue: cancelling a gone job must refuse")
	# The second-queue upgrade runs two jobs in parallel.
	_expect(gear.apply_upgrade("second-queue"), "queue: second-queue upgrade refused")
	gear.start_forge(SWORD, "blue", 5, 1)
	gear.start_forge(SWORD, "blue", 5, 1)
	gear.advance_forge(25.0)
	_expect(gear.forge_results().size() == 3,
			"queue: two lanes should finish both jobs in one span")


# --- Salvage ---------------------------------------------------------------------

func _salvage_discipline() -> void:
	var pair := _services("user://inventory_check/salvage", true)
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var settings: SettingsService = pair[2]["settings"]
	# The book knows sword/blue to IL 10 with damage at 1.15,
	# life_steal at 1.10, splash at 1.05 (seeded as a unit).
	var state := _state([
		_piece("piece-dupe", "weapon", "sword", "blue", 8, 0.85, 1.05,
				["damage", "life_steal"], "bank"),
		_piece("piece-newtrait", "weapon", "sword", "blue", 8, 0.85, 1.05,
				["damage", "thorns"], "bank"),
		_piece("piece-beater", "weapon", "sword", "blue", 8, 0.85, 1.19,
				["damage", "life_steal"], "bank"),
		_piece("piece-deep", "weapon", "sword", "blue", 12, 0.85, 1.05,
				["damage", "life_steal"], "bank"),
		_piece("piece-mail", "weapon", "sword", "blue", 8, 0.85, 1.05,
				["damage", "life_steal"], "bag"),
	])
	state["forge_book"] = {"weapon:sword:blue": {
		"max_item_level": 10, "luck_peak": 1.15,
		"affixes": {"damage": 1.15, "life_steal": 1.10, "splash": 1.05}}}
	_expect(save.save_store("inventory", state, "delver"),
			"salvage: seeding the store was refused")
	_expect(gear.open_character("delver"), "salvage: open failed")
	# Duplicate detection, clause by clause.
	_expect(gear.is_duplicate(gear.instance("piece-dupe")),
			"salvage: the textbook duplicate was not detected")
	_expect(not gear.is_duplicate(gear.instance("piece-newtrait")),
			"salvage: a new trait must never be a duplicate")
	_expect(not gear.is_duplicate(gear.instance("piece-beater")),
			"salvage: a luck roll beating the book must never be a duplicate")
	_expect(not gear.is_duplicate(gear.instance("piece-deep")),
			"salvage: a higher item level must never be a duplicate")
	# With no bars set, salvage breaks nothing down (the toggle
	# alone never destroys).
	_expect(not gear.salvage_piece("piece-dupe"),
			"salvage: with no keep-bars set, nothing may be broken down")
	# Finish bar at 0.90: the dupe's Quality 0.85 misses it, its
	# Luck 1.05 meets no Fortune bar (unset) -> broken down.
	settings.set_setting("salvage_finish_at_least", 0.90)
	_expect(gear.salvage_piece("piece-dupe"),
			"salvage: a duplicate missing both bars must break down")
	_expect(gear.instance("piece-dupe").is_empty(),
			"salvage: the broken-down piece must be gone")
	var events := gear.drain_events()
	_expect(events.size() == 1 and str(events[0]["event"]) == "item_salvaged"
			and _near(float(events[0]["smithing_xp"]), 8.0),
			"salvage: the breakdown event (blue = 8 XP) was not emitted")
	# A duplicate meeting a bar is kept: the mail piece's Luck
	# (1.05) meets a Fortune bar of 1.0, so it survives even
	# though its Quality misses the Finish bar.
	settings.set_setting("salvage_fortune_at_least", 1.0)
	_expect(not gear.salvage_piece("piece-mail"),
			"salvage: a duplicate meeting the Fortune bar must be kept")
	# Auto-salvage on mail: the Fortune bar unset (protects
	# nothing), the Finish bar still above the piece's Quality,
	# the toggle on — mailing the duplicate breaks it down on
	# landing.
	settings.set_setting("salvage_fortune_at_least", 0.0)
	settings.set_setting("salvage_spare_gear", true)
	_expect(gear.note_mailed("piece-mail"), "salvage: mailing the duplicate failed")
	_expect(gear.instance("piece-mail").is_empty(),
			"salvage: a mailed duplicate was not broken down on landing")
	# With the toggle off, the same landing is safe.
	settings.set_setting("salvage_spare_gear", false)
	_expect(_toggle_off_mail_keeps_duplicate(gear),
			"salvage: with the toggle off, a mailed duplicate must be kept")


## Receive a fresh duplicate into the bag (authored at luck
## 1.0 — at or under the book's peaks, its item level at or
## under the book's max, its affixes known: a duplicate by the
## rule) and mail it; with the salvage toggle off it must land
## in the bank intact. Returns success.
func _toggle_off_mail_keeps_duplicate(gear: InventoryService) -> bool:
	var rolled := gear.receive_authored(SWORD, "gear", "blue", 8,
			[{"id": "damage", "value": 10.0}, {"id": "life_steal", "value": 4.0}],
			"", "bag")
	if rolled.is_empty():
		return false
	if not gear.is_duplicate(rolled):
		return false
	if not gear.note_mailed(str(rolled["id"])):
		return false
	return not gear.instance(str(rolled["id"])).is_empty()


# --- The white/starter path ---------------------------------------------------------

func _white_starter_path() -> void:
	var pair := _services("user://inventory_check/whites")
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var first := _piece("piece-w1", "weapon", "sword", "white", 3, 1.0, 1.0,
			["damage"], "bag")
	var higher := _piece("piece-w2", "weapon", "sword", "white", 7, 1.0, 1.0,
			["damage"], "bag")
	var lower := _piece("piece-w3", "weapon", "sword", "white", 5, 1.0, 1.0,
			["damage"], "bag")
	lower["selectable_starter"] = true
	_expect(save.save_store("inventory", _state([first, higher, lower]), "delver"),
			"whites: seeding the store was refused")
	_expect(gear.open_character("delver"), "whites: open failed")
	# First white sent up becomes the starter.
	_expect(gear.note_extracted("piece-w1"), "whites: extracting the first white failed")
	var starter := gear.starter_for("sword")
	_expect(not starter.is_empty() and int(starter["item_level"]) == 3
			and str(starter["location"]) == "starter",
			"whites: the first white did not become the starter")
	# A higher white raises the starter and is consumed.
	_expect(gear.note_extracted("piece-w2"), "whites: extracting the higher white failed")
	starter = gear.starter_for("sword")
	_expect(int(starter["item_level"]) == 7 and gear.instance("piece-w2").is_empty(),
			"whites: the higher white did not raise the starter")
	_expect(_near(float(starter["affixes"][0]["value"]), 13.2),
			"whites: the raised starter's primary did not re-derive at the new level")
	# A later non-improving white converts to Smithing XP.
	gear.drain_events()
	_expect(gear.note_extracted("piece-w3"), "whites: extracting the third white failed")
	_expect(gear.instance("piece-w3").is_empty()
			and int(gear.starter_for("sword")["item_level"]) == 7,
			"whites: the third white was not converted")
	var events := gear.drain_events()
	_expect(events.size() == 1 and str(events[0]["event"]) == "starter_converted"
			and _near(float(events[0]["smithing_xp"]), 5.0),
			"whites: the conversion event (5 XP) was not emitted")
	# Whites are never banked: nothing white sits in the bank.
	for piece in gear.instances_at("bank"):
		_expect(str(piece["rarity"]) != "white", "whites: a white reached the bank")


# --- The stakes loop ------------------------------------------------------------------

func _stakes_loop() -> void:
	var pair := _services("user://inventory_check/stakes")
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var sword := _piece("piece-s", "weapon", "sword", "blue", 9, 1.0, 1.1,
			["damage", "splash"], "bank")
	var hold := _piece("piece-h", "weapon", "sword", "blue", 9, 1.0, 1.1,
			["damage", "splash"], "hold")
	var artifact := _piece("piece-art", "tool", "charm", "", 1, 1.0, 1.0, [], "bag", "artifact")
	artifact["set_id"] = "ashen-regalia"
	var charm_banked := _piece("piece-ab", "tool", "charm", "", 1, 1.0, 1.0, [], "bank", "artifact")
	charm_banked["set_id"] = "ashen-regalia"
	_expect(save.save_store("inventory", _state([sword, hold, artifact, charm_banked]), "delver"),
			"stakes: seeding the store was refused")
	_expect(gear.open_character("delver"), "stakes: open failed")
	# Taken below: bank -> bag, tagged AT RISK.
	_expect(gear.note_taken_below("piece-s"), "stakes: taking the sword below failed")
	var carried := gear.instance("piece-s")
	_expect(str(carried["location"]) == "bag" and bool(carried["at_risk"]),
			"stakes: the carried sword is not AT RISK")
	# Holds do not travel this way.
	_expect(not gear.note_taken_below("piece-h"),
			"stakes: a hold must not be taken below as cargo")
	# Death takes the at-risk sword and the carried artifact;
	# the hold and the banked artifact survive.
	var lost := gear.apply_run_loss()
	_expect(lost.size() == 2, "stakes: expected 2 losses, got %d" % lost.size())
	_expect(gear.instance("piece-s").is_empty()
			and gear.instance("piece-art").is_empty(),
			"stakes: the lost pieces are still held")
	_expect(not gear.instance("piece-h").is_empty()
			and not gear.instance("piece-ab").is_empty(),
			"stakes: death took something it must never take")
	# Mailing clears the tag (on a fresh sword).
	var sword2 := _piece("piece-s2", "weapon", "sword", "blue", 9, 1.0, 1.1,
			["damage", "splash"], "bag")
	sword2["at_risk"] = true
	var state := _state([sword2])
	var save2 := SaveService.new("user://inventory_check/stakes")
	save2.bind_loc(_loc)
	save2.register_core_stores()
	var gear2 := InventoryService.new()
	gear2.bind(save2, _game_data)
	gear2.register_store()
	_expect(save2.save_store("inventory", state, "delver-two"),
			"stakes: reseeding was refused")
	_expect(gear2.open_character("delver-two"), "stakes: reopen failed")
	_expect(gear2.note_mailed("piece-s2"), "stakes: mailing failed")
	var mailed := gear2.instance("piece-s2")
	_expect(str(mailed["location"]) == "bank" and not bool(mailed["at_risk"]),
			"stakes: a mailed piece is not safe in the bank")


# --- Bag and upgrades ---------------------------------------------------------------------

func _bag_and_upgrades() -> void:
	var pair := _services("user://inventory_check/bag")
	var save: SaveService = pair[0]
	var gear: InventoryService = pair[1]
	var pieces: Array = []
	for i in 28:
		pieces.append(_piece("piece-%02d" % i, "weapon", "sword", "green", 4,
				1.0, 1.0, ["damage", "thorns"], "bag"))
	_expect(save.save_store("inventory", _state(pieces), "delver"),
			"bag: seeding the store was refused")
	_expect(gear.open_character("delver"), "bag: open failed")
	_expect(gear.bag_capacity() == 28 and gear.bag_is_full(),
			"bag: the base capacity is not 28 or the full bag does not read full")
	gear.seed_rng(3)
	_expect(gear.roll_drop("trash_mob", SWORD, 4).is_empty(),
			"bag: a drop into a full bag must stay on the ground")
	# Growth is through the upgrade API only.
	_expect(not gear.apply_upgrade("no-such-upgrade"),
			"bag: an unknown upgrade must refuse")
	_expect(gear.apply_upgrade("canvas-satchel"), "bag: the satchel upgrade refused")
	_expect(gear.bag_capacity() == 34, "bag: the satchel did not add its 6")
	_expect(not gear.apply_upgrade("canvas-satchel"),
			"bag: re-applying an upgrade must refuse")
	_expect(not gear.roll_drop("trash_mob", SWORD, 4).is_empty(),
			"bag: the grown bag must accept the drop")
	_expect(gear.problems().size() == 1,
			"bag: only the unknown-upgrade problem should be recorded")


# --- Potions and food ------------------------------------------------------------------------

func _potions_and_food() -> void:
	var pair := _services("user://inventory_check/potions")
	var gear: InventoryService = pair[1]
	_expect(gear.open_character("delver"), "potions: open failed")
	var draught := {"class_id": "ember-draught", "slot": "tool", "type": "potion",
		"charge_cap": 3, "heal_amount": 40.0, "heal_speed": 8.0}
	var tonic := {"class_id": "pale-tonic", "slot": "tool", "type": "potion",
		"charge_cap": 2, "heal_amount": 25.0, "heal_speed": 5.0}
	var a := gear.receive_consumable(draught, "potion")
	var b := gear.receive_consumable(tonic, "potion")
	_expect(not a.is_empty() and int(a["charges"]) == 3,
			"potions: a received potion must arrive fully charged")
	# Equip A, drink twice, recharge tops up A only, to its cap.
	_expect(gear.equip_potion(str(a["id"])), "potions: equipping failed")
	var sip := gear.use_potion()
	_expect(_near(float(sip["heal_amount"]), 40.0) and int(sip["charges_left"]) == 2,
			"potions: the first drink is wrong: %s" % str(sip))
	gear.use_potion()
	_expect(gear.recharge_pickup() == 2, "potions: recharge must add the missing 2")
	_expect(int(gear.equipped_potion()["charges"]) == 3,
			"potions: recharge must stop at the cap")
	_expect(gear.recharge_pickup() == 0, "potions: a full potion takes no recharge")
	# Benched kinds are not recharged: drain B via its own equip,
	# re-equip A, and a pickup leaves B partial.
	_expect(gear.equip_potion(str(b["id"])), "potions: equipping the tonic failed")
	gear.use_potion()
	_expect(gear.equip_potion(str(a["id"])), "potions: re-equipping failed")
	gear.use_potion()
	_expect(gear.recharge_pickup() == 1, "potions: recharge should top A by 1")
	_expect(int(gear.instance(str(b["id"]))["charges"]) == 1,
			"potions: the benched tonic was recharged — the cap rule is per equipped kind")
	# Run start refills every kind.
	gear.note_run_started()
	_expect(int(gear.instance(str(b["id"]))["charges"]) == 2,
			"potions: run start must refill benched kinds too")
	# An empty potion refuses use.
	gear.use_potion()
	gear.use_potion()
	gear.use_potion()
	_expect(gear.use_potion().is_empty(), "potions: an empty potion must refuse")
	# Food is a stack: receives merge, consumes draw down, the
	# stack leaves at zero.
	var bread := {"class_id": "trail-bread", "slot": "tool", "type": "food",
		"heal_amount": 12.0, "heal_speed": 2.0}
	gear.receive_consumable(bread, "food", 3, "bag")
	gear.receive_consumable(bread, "food", 2, "bag")
	_expect(gear.food_count("trail-bread") == 5, "food: receives must merge into one stack")
	var bite := gear.consume_food("trail-bread")
	_expect(_near(float(bite["heal_amount"]), 12.0) and gear.food_count("trail-bread") == 4,
			"food: a consume must draw the stack down by one")
	for i in 4:
		gear.consume_food("trail-bread")
	_expect(gear.food_count("trail-bread") == 0
			and gear.consume_food("trail-bread").is_empty(),
			"food: an exhausted stack must refuse")


# --- Top-end seams and set surfaces -------------------------------------------------------------

func _top_end_seams() -> void:
	var pair := _services("user://inventory_check/topend")
	var gear: InventoryService = pair[1]
	_expect(gear.open_character("delver"), "top end: open failed")
	var unique := gear.receive_authored(
			{"class_id": "gatemasters-axe", "slot": "weapon", "type": "great-axe"},
			"unique", "orange", 40,
			[{"id": "damage", "value": 220.0}, {"id": "life_steal", "value": 12.0}])
	_expect(not unique.is_empty(), "top end: the unique was refused")
	var refusal := gear.reforge(str(unique["id"]))
	_expect(str(refusal["status"]) == "not_designed"
			and str(refusal["reason"]).contains("later design"),
			"top end: reforge must refuse plainly as undesigned: %s" % str(refusal))
	_expect(str(gear.augment(str(unique["id"]))["status"]) == "not_designed",
			"top end: augment must refuse plainly as undesigned")
	_expect(not gear.instance(str(unique["id"])).is_empty(),
			"top end: a refusal must change nothing")
	# Ordinary gear does not walk the paths at all.
	gear.seed_rng(11)
	var ordinary := gear.roll_drop("guardian", SWORD, 9)
	_expect(str(gear.reforge(str(ordinary["id"]))["status"]) == "refused",
			"top end: ordinary gear must be refused as ineligible")
	_expect(str(gear.reforge("piece-missing")["status"]) == "refused",
			"top end: a missing piece must refuse")


func _set_counts() -> void:
	var pair := _services("user://inventory_check/sets")
	var gear: InventoryService = pair[1]
	_expect(gear.open_character("delver"), "sets: open failed")
	var charm := {"class_id": "ashen-charm", "slot": "tool", "type": "charm"}
	gear.receive_authored(charm, "artifact", "", 1, [], "ashen-regalia")
	gear.receive_authored(charm, "artifact", "", 1, [], "ashen-regalia")
	gear.receive_authored(charm, "artifact", "", 1, [], "sunken-choir")
	var counts := gear.artifact_set_counts()
	_expect(int(counts.get("ashen-regalia", 0)) == 2
			and int(counts.get("sunken-choir", 0)) == 1,
			"sets: carried artifact counts wrong: %s" % str(counts))
	# An artifact cannot be banked at all: a receive addressed
	# to the bank still lands in the bag (run-only), and counts.
	var banked := gear.receive_authored(charm, "artifact", "", 1, [], "ashen-regalia")
	_expect(str(banked["location"]) == "bag",
			"sets: artifacts are run-only — a banked receive must land in the bag")
	_expect(int(gear.artifact_set_counts().get("ashen-regalia", 0)) == 3,
			"sets: the forced-bag artifact must count as carried")
	# Gear sets count across everything owned.
	gear.receive_authored(
			{"class_id": "regalia-blade", "slot": "weapon", "type": "sword"},
			"unique", "orange", 40, [{"id": "damage", "value": 200.0}],
			"ashen-regalia", "bank")
	_expect(int(gear.gear_set_counts().get("ashen-regalia", 0)) == 1,
			"sets: gear set counts must span what is owned")

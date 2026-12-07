extends SceneTree

## Behavioural check for the run-end recap (design/ui/
## menus-and-hud.md, "Settled: the recap sequence";
## design/systems/progression.md, the run-end resolution;
## CM-ui-menus-and-hud, CM-systems-flow).
##
## The Python suite (tests/test_recap_system.py) guards the code
## shape structurally; this script proves the behaviour:
##
## - the run-end leg resolves the run through progression EXACTLY
##   ONCE per run end, for each of the three endings, and at no
##   other leg;
## - resolution lands BEFORE the leg's campaign save: the
##   persisted run state carries no pending XP, and the persisted
##   progression store carries the banked totals;
## - the recap the leg presents renders the resolver's own
##   summary — its earned / kept / lost figures are the summary's,
##   not a second computation;
## - the quest service's run-end door is called at the same seam;
## - a failed save seam fails the leg without resurrecting the
##   resolved XP: the banked fragment stays banked, the restored
##   run carries no pending key, and a retried leg banks nothing
##   twice;
## - the screen itself: Continue is refused while the drain runs,
##   the drain's skip seam locks the totals in, dismissal fires
##   exactly once, and the floor-1 empty-handed variant carries
##   the locked line as its title.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/recap_check.gd
##
## Prints "WDB RECAP CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All saves happen
## under user://recap_check/ — player saves are never touched.


## A progression service that counts its resolutions, so the
## leg's exactly-once discipline is observable.
class ProbeProgression:
	extends ProgressionService

	var resolve_calls := 0
	var summaries: Array = []

	func resolve_run(outcome: String) -> Dictionary:
		resolve_calls += 1
		var summary := super.resolve_run(outcome)
		summaries.append(summary)
		return summary


## A quest service that counts its run-end door.
class ProbeQuests:
	extends QuestService

	var delve_ended_calls := 0

	func note_delve_ended() -> void:
		delve_ended_calls += 1
		super.note_delve_ended()


## A save service that can be told to fail run-store saves, so
## the run-end seam's failure path is observable.
class ProbeSave:
	extends SaveService

	var fail_run_saves := false

	func _init(root_path: String) -> void:
		super(root_path)

	func save_store(id: String, data: Dictionary, character_id: String = "") -> bool:
		if fail_run_saves and id == "run":
			return false
		return super.save_store(id, data, character_id)


var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService


func _init() -> void:
	_run()


func _run() -> void:
	# Let the tree start iterating first: nodes added from _init
	# are not inside the tree until then, and the legs await
	# frames.
	await process_frame
	_loc = LocService.new()
	_game_data = GameDataService.new()
	await _leg_wiring()
	await _seam_failure()
	_screen_behaviour()
	if _failures.is_empty():
		print("WDB RECAP CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _expect_near(actual: float, expected: float, label: String) -> void:
	if absf(actual - expected) > 0.001:
		_failures.append("%s (got %f, expected %f)" % [label, actual, expected])


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _seed_character(save: SaveService, character_id: String) -> void:
	save.save_store("character", {"id": character_id, "name": character_id,
		"starting_configuration": "", "customization": {},
		"created_with_version": ""}, character_id)


func _entry(summary: Dictionary, track: String) -> Dictionary:
	for entry in (summary.get("entries", []) as Array):
		if str((entry as Dictionary).get("track", "")) == track:
			return entry
	return {}


# --- The leg wiring -----------------------------------------------------

func _leg_wiring() -> void:
	var root_path := "user://recap_check/wiring"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed_character(save, "delver-1")
	var prog := ProbeProgression.new()
	prog.bind(save, _game_data)
	var quests := ProbeQuests.new()
	quests.bind(save, _game_data, _loc)
	quests.register_store()
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.bind_progression(prog)
	flow.bind_quests(quests)
	flow.show_main_menu()

	# The recap is captured as it presents: its modal registration,
	# and — after the skip seam locks the drain in — the figures it
	# renders for one track.
	var presented := {"count": 0, "modal": "", "row": {}}
	var on_recap := func(screen: RecapScreen) -> void:
		presented["count"] = int(presented["count"]) + 1
		presented["modal"] = flow.current_modal()
		screen.skip_drain()
		presented["row"] = screen.row_state("mining")
		screen.confirm()
	flow.recap_presented.connect(on_recap)

	# Leg 1 opens progression on the character (the attachment the
	# run's grants and the run-end resolution both stand on).
	_expect(await flow.leg_title_to_hub("delver-1"), "wiring: leg title->hub completes")
	_expect(prog.character_id() == "delver-1",
			"wiring: choosing a character opens progression on it")

	# Run A — extraction. Resolution happens at run end only: not
	# at the descent, not at the next floor.
	_expect(await flow.leg_hub_to_dungeon(1), "wiring: leg hub->dungeon completes")
	prog.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
	prog.grant_weapon_use("great-axe", ProgressionService.KIND_ATTACK,
			60.0, ProgressionService.VENUE_DUNGEON)
	_expect(await flow.leg_next_floor(), "wiring: leg next floor completes")
	_expect(prog.resolve_calls == 0, "wiring: no resolution before run end")
	_expect(await flow.leg_run_end(FlowService.OUTCOME_EXTRACTED),
			"wiring: run end (extraction) completes")
	_expect(prog.resolve_calls == 1, "wiring: extraction resolves exactly once")
	_expect(quests.delve_ended_calls == 1,
			"wiring: the quest run-end door is called at the seam")
	_expect(int(presented["count"]) == 1, "wiring: the recap presented once")
	_expect(str(presented["modal"]) == RecapScreen.MODAL_ID,
			"wiring: the recap presented on the modal stack")
	_expect(not flow.any_modal_open(), "wiring: dismissal popped the recap modal")
	var summary: Dictionary = prog.summaries[0]
	var mining := _entry(summary, "mining")
	_expect(not mining.is_empty(), "wiring: the summary carries the mining entry")
	# The recap renders the resolver's figures, not its own math.
	var row: Dictionary = presented["row"]
	_expect_near(float(row.get("earned", -1.0)), float(mining.get("earned", -2.0)),
			"wiring: the recap's earned figure is the summary's")
	_expect_near(float(row.get("kept", -1.0)), float(mining.get("kept", -2.0)),
			"wiring: the recap's kept figure is the summary's")
	_expect_near(float(row.get("lost", -1.0)), float(mining.get("lost", -2.0)),
			"wiring: the recap's lost figure is the summary's")
	_expect_near(float(row.get("total", -1.0)), prog.permanent_xp("mining"),
			"wiring: the recap's new total is the banked total")
	_expect_near(prog.permanent_xp("mining"), float(mining.get("kept", 0.0)),
			"wiring: extraction banked the summary's kept amount")
	_expect(flow.campaign_session().last_outcome() == FlowService.OUTCOME_EXTRACTED,
			"wiring: the outcome rides the session")

	# The persisted state is the RESOLVED state: no pending XP in
	# the run store, the banked totals in the progression store.
	var disk := SaveService.new(root_path)
	disk.bind_loc(_loc)
	disk.register_core_stores()
	var run := disk.load_store("run", "delver-1")
	_expect(not bool((run["data"] as Dictionary).get("in_run", true)),
			"wiring: the persisted run is closed")
	_expect(not (run["data"] as Dictionary).has(ProgressionService.PENDING_KEY),
			"wiring: the persisted run carries no pending XP")
	var disk_prog := ProgressionService.new()
	disk_prog.bind(disk, _game_data)
	_expect(disk_prog.open_character("delver-1"), "wiring: progression reopens")
	_expect_near(disk_prog.permanent_xp("mining"), prog.permanent_xp("mining"),
			"wiring: the persisted progression store carries the banked total")
	disk_prog.close_character()

	# Run B — death: the fragment banks, and only the fragment.
	var banked_before := prog.permanent_xp("mining")
	_expect(await flow.leg_hub_to_dungeon(1), "wiring: the second descent completes")
	prog.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
	_expect(await flow.leg_run_end(FlowService.OUTCOME_DEATH),
			"wiring: run end (death) completes")
	_expect(prog.resolve_calls == 2, "wiring: death resolves exactly once")
	_expect(quests.delve_ended_calls == 2, "wiring: the quest door is called again")
	summary = prog.summaries[1]
	mining = _entry(summary, "mining")
	_expect_near(prog.permanent_xp("mining"),
			banked_before + float(mining.get("kept", 0.0)),
			"wiring: death banked the summary's fragment, no more")
	_expect(float(mining.get("lost", 0.0)) > 0.0,
			"wiring: the death summary shows what the fragment cost")

	# Run C — Dispel: the endings are equals, the same fragment.
	banked_before = prog.permanent_xp("mining")
	_expect(await flow.leg_hub_to_dungeon(1), "wiring: the third descent completes")
	prog.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
	_expect(await flow.leg_run_end(FlowService.OUTCOME_DISPEL),
			"wiring: run end (Dispel) completes")
	_expect(prog.resolve_calls == 3, "wiring: Dispel resolves exactly once")
	summary = prog.summaries[2]
	mining = _entry(summary, "mining")
	var death_mining := _entry(prog.summaries[1], "mining")
	_expect_near(float(mining.get("kept", -1.0)), float(death_mining.get("kept", -2.0)),
			"wiring: Dispel keeps the same fragment death kept on the same earnings")
	_expect_near(prog.permanent_xp("mining"),
			banked_before + float(mining.get("kept", 0.0)),
			"wiring: Dispel banked the summary's fragment, no more")
	_expect_near(float(summary.get("keep_fraction", 0.0)),
			float((prog.summaries[1] as Dictionary).get("keep_fraction", -1.0)),
			"wiring: death and Dispel keep the same fraction")
	flow.recap_presented.disconnect(on_recap)

	# Return to title closes progression with the session.
	_expect(await flow.leg_to_title(), "wiring: leg any->title completes")
	_expect(prog.character_id() == "", "wiring: progression closes at title")


# --- The seam failure -----------------------------------------------------

func _seam_failure() -> void:
	var root_path := "user://recap_check/failure"
	_wipe(root_path)
	var save := ProbeSave.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed_character(save, "delver-2")
	var prog := ProbeProgression.new()
	prog.bind(save, _game_data)
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.bind_progression(prog)
	flow.show_main_menu()
	flow.recap_presented.connect(func(screen: RecapScreen) -> void:
		screen.skip_drain()
		screen.confirm())
	_expect(await flow.leg_title_to_hub("delver-2"), "failure: leg title->hub completes")
	_expect(await flow.leg_hub_to_dungeon(1), "failure: leg hub->dungeon completes")
	prog.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)

	# The run store refuses the seam's save: the leg fails, the
	# player stays in the dungeon, and the run is still live — but
	# the resolution already happened and is NOT rolled back: the
	# fragment is banked, and the restored run state carries no
	# pending XP for a second resolution to find.
	save.fail_run_saves = true
	_expect(not await flow.leg_run_end(FlowService.OUTCOME_DEATH),
			"failure: a failed save seam fails the run-end leg")
	_expect(flow.current_space() == "dungeon",
			"failure: the failed leg leaves the player in the dungeon")
	_expect(flow.campaign_session().is_run_active(),
			"failure: the run is still live after the failed leg")
	_expect(not flow.campaign_session().run_data().has(ProgressionService.PENDING_KEY),
			"failure: the restored run carries no resolved XP")
	_expect(prog.resolve_calls == 1, "failure: the resolution happened once")
	var banked := prog.permanent_xp("mining")
	_expect(banked > 0.0, "failure: the fragment stayed banked")

	# The retry resolves again — and banks nothing, because there
	# is nothing left pending. Exactly-once is a property of the
	# resolution, not of the leg succeeding first try.
	save.fail_run_saves = false
	_expect(await flow.leg_run_end(FlowService.OUTCOME_DEATH),
			"failure: the retried leg completes")
	_expect(prog.resolve_calls == 2, "failure: the retry resolves (harmlessly)")
	_expect((prog.summaries[1] as Dictionary).get("entries", []).is_empty(),
			"failure: the retry's summary has nothing to bank")
	_expect_near(prog.permanent_xp("mining"), banked,
			"failure: the retry banked nothing twice")
	var disk := SaveService.new(root_path)
	disk.bind_loc(_loc)
	disk.register_core_stores()
	var run := disk.load_store("run", "delver-2")
	_expect(not (run["data"] as Dictionary).has(ProgressionService.PENDING_KEY),
			"failure: the persisted run carries no pending XP")


# --- The screen itself ----------------------------------------------------

func _screen_behaviour() -> void:
	var root_path := "user://recap_check/screen"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed_character(save, "screen-delver")
	var prog := ProgressionService.new()
	prog.bind(save, _game_data)
	_expect(prog.open_character("screen-delver"), "screen: the character opens")
	var session := CampaignSession.open(save, "screen-delver")
	_expect(session != null, "screen: the session opens")
	prog.attach_session(session)
	session.begin_run(3)
	prog.grant("mining", 250.0, ProgressionService.VENUE_DUNGEON)
	var summary := prog.resolve_run(ProgressionService.OUTCOME_DEATH)
	var mining := _entry(summary, "mining")
	_expect(not mining.is_empty(), "screen: the resolution produced its entry")

	var screen := RecapScreen.new()
	root.add_child(screen)
	screen.setup(_loc, prog)
	var finished_count := {"n": 0}
	screen.finished.connect(func() -> void: finished_count["n"] = int(finished_count["n"]) + 1)
	screen.present(summary, {"outcome": "death", "floor": 3, "empty_handed": false})
	_expect(screen.is_draining(), "screen: the drain runs on presentation")
	_expect(not screen.continue_enabled(),
			"screen: Continue is disabled while the drain runs")
	screen.confirm()
	_expect(int(finished_count["n"]) == 0,
			"screen: dismissal is refused while the drain runs")
	screen.skip_drain()
	_expect(not screen.is_draining(), "screen: the skip seam ends the drain")
	_expect(screen.continue_enabled(),
			"screen: Continue opens once the totals lock in")
	var row := screen.row_state("mining")
	_expect_near(float(row.get("earned", -1.0)), float(mining.get("earned", -2.0)),
			"screen: the row's earned figure is the summary's")
	_expect_near(float(row.get("kept", -1.0)), float(mining.get("kept", -2.0)),
			"screen: the row's kept figure is the summary's")
	_expect_near(float(row.get("lost", -1.0)), float(mining.get("lost", -2.0)),
			"screen: the row's lost figure is the summary's")
	_expect_near(float(row.get("total", -1.0)), prog.permanent_xp("mining"),
			"screen: the row's new total is the banked total")
	_expect(int(row.get("level_after", -1)) == int(mining.get("level_after", -2)),
			"screen: the row's new level is the summary's")
	screen.confirm()
	_expect(int(finished_count["n"]) == 1, "screen: dismissal fires once")
	screen.confirm()
	_expect(int(finished_count["n"]) == 1, "screen: dismissal fires exactly once")
	screen.queue_free()

	# The floor-1 empty-handed variant: the locked line is the
	# title (overview.md's locked flavour, where the demo put it).
	var first_floor := RecapScreen.new()
	root.add_child(first_floor)
	first_floor.setup(_loc, prog)
	first_floor.present({}, {"outcome": "dispel", "floor": 1, "empty_handed": true})
	_expect(first_floor.title_text() == _loc.text("recap.locked_floor1_line"),
			"screen: the floor-1 empty-handed title is the locked line")
	_expect(not first_floor.is_draining(),
			"screen: a run that earned nothing has nothing to drain")
	_expect(first_floor.continue_enabled(),
			"screen: an empty recap can be dismissed at once")
	first_floor.queue_free()

	# The extraction variant's title.
	var extracted := RecapScreen.new()
	root.add_child(extracted)
	extracted.setup(_loc, prog)
	extracted.present({}, {"outcome": "extracted", "floor": 2, "empty_handed": false})
	_expect(extracted.title_text() == _loc.text("recap.title_extracted"),
			"screen: the extraction title is its variant's")
	extracted.queue_free()
	prog.close_character()

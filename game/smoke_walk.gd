class_name SmokeWalk
extends Node

## The smoke walk (design/systems/boot-and-flow.md, CM-systems-boot).
##
## The boot scene's harness machinery, composed as its own piece:
## the boot smoke's walk of the whole game (the boot sequence's
## gate and splash driven through their own seams, then the flow
## legs and every service's boot-level vital sign) and the data
## selftest the prove seam drives. The composer constructs this
## piece and hands it the services it walks; the walks are entered
## only through the composer's doors — the boot-smoke and
## data-selftest flags — and they run against smoke-rooted save
## services, so player saves are never touched. The composer keeps
## construction, the boot sequence, and the door dispatch alone.

var _host: Node
var _loc: LocService
var _game_data: GameDataService
var _export_reader: ExportReaderService
var _save: SaveService
var _flow: FlowService
var _progression: ProgressionService
var _quests: QuestService
var _roster: RosterService
var _inventory: InventoryService
var _making: MakingService
var _hub: HubService
var _story: StoryService
var _dialogue: DialogueService
var _combat: CombatService
var _input: InputService
var _settings: SettingsService
var _bug_report: BugReportService
var _pause: PauseMenu
## The boot sequence's spaces, in the order the boot smoke
## walked them (only filled under the boot-smoke flag).
var _smoke_sequence: Array[String] = []


## The composer hands the walk its host (the boot scene, whose
## children are where flow installs the spaces) and the string
## door every walk renders through.
func bind(host: Node, loc: LocService) -> void:
	_host = host
	_loc = loc


func bind_game_data(game_data: GameDataService) -> void:
	_game_data = game_data


func bind_export_reader(export_reader: ExportReaderService) -> void:
	_export_reader = export_reader


func bind_save(save: SaveService) -> void:
	_save = save


func bind_flow(flow: FlowService) -> void:
	_flow = flow


func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


func bind_quests(quests: QuestService) -> void:
	_quests = quests


func bind_roster(roster: RosterService) -> void:
	_roster = roster


func bind_inventory(inventory: InventoryService) -> void:
	_inventory = inventory


func bind_making(making: MakingService) -> void:
	_making = making


func bind_hub(hub: HubService) -> void:
	_hub = hub


func bind_story(story: StoryService) -> void:
	_story = story


func bind_dialogue(dialogue: DialogueService) -> void:
	_dialogue = dialogue


func bind_combat(combat: CombatService) -> void:
	_combat = combat


func bind_input(input: InputService) -> void:
	_input = input


func bind_settings(settings: SettingsService) -> void:
	_settings = settings


func bind_bug_report(bug_report: BugReportService) -> void:
	_bug_report = bug_report


func bind_pause(pause: PauseMenu) -> void:
	_pause = pause


## The boot smoke's walk of the boot sequence: the gate is
## continued and the splash skipped through their own seams,
## deferred so each show lands before its screen is driven.
func boot_smoke_gate(screen: FsGateScreen) -> void:
	_smoke_sequence.append("fs_gate")
	screen.continue_now.call_deferred()


func boot_smoke_splash(screen: SplashScreen) -> void:
	_smoke_sequence.append("splash")
	screen.skip.call_deferred()


## Headless boot verification: after the first frames, report the
## skeleton's vital signs and quit. The dev harness in
## WhatDwellsBelow-tools drives the game from outside; this flag is the
## seam it (and a developer at a shell) can smoke the boot through.
func boot_smoke() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var visited: Array[String] = []
	visited.append_array(_smoke_sequence)
	visited.append(_flow.current_space())
	# Walk the flow the way the game moves: the character creator
	# within the title family, then the full leg set — title → hub,
	# hub → dungeon, next floor, run end, any → title — against a
	# smoke-rooted save service, so player saves are never touched.
	# Every space the legs move between must build without errors.
	_flow.show_character_creator()
	await get_tree().process_frame
	visited.append(_flow.current_space())
	var flow_problems := await _flow_smoke(visited)
	var fixture := ExportReaderService.new(ExportReaderService.FIXTURE_EXPORT_DIR)
	var problems := _game_data.problems()
	problems.append_array(_loc.problems())
	# The loc snapshot the late smokes are measured against:
	# the dialogue, combat, input, and menus smokes below bind
	# and render through the real loc layer, so anything they
	# record lands after this point and is re-read at the end.
	var loc_snapshot := _loc.problems().size()
	problems.append_array(flow_problems)
	problems.append_array(_reader_smoke(fixture))
	problems.append_array(_real_export_problems())
	problems.append_array(_save_smoke())
	problems.append_array(_quest_smoke())
	problems.append_array(_inventory_smoke())
	problems.append_array(_roster_smoke())
	problems.append_array(_progression_smoke())
	problems.append_array(_gathering_smoke())
	problems.append_array(_making_smoke())
	problems.append_array(_hub_smoke())
	problems.append_array(_dialogue_smoke())
	problems.append_array(_combat_smoke())
	problems.append_array(await _input_smoke())
	problems.append_array(await _menus_smoke())
	problems.append_array(_bug_report_smoke())
	# The late smokes' loc tail: problems the loc layer
	# recorded after the snapshot count like any other — a
	# missing key first rendered during the menus walk must
	# move this count, not fall behind the snapshot. The one
	# exclusion is the dialogue smoke's pinned delta (its
	# fixture subject's name and two lines, not yet ingested —
	# roadmap 3.3): that smoke asserts the delta exactly, and
	# its assertion stays the authority for it, so the pinned
	# strings are subtracted here rather than counted twice
	# over. An unexpected miss is not among them and counts.
	var loc_tail: Array[String] = []
	var loc_now := _loc.problems()
	for i in range(loc_snapshot, loc_now.size()):
		loc_tail.append(loc_now[i])
	for pinned in _dialogue_smoke_pinned_loc():
		loc_tail.erase(pinned)
	problems.append_array(loc_tail)
	print("WDB BOOT OK spaces=%s strings=%d subjects=%d sets=%d exports=%d data_problems=%d" % [
		",".join(visited), _loc.key_count(),
		_game_data.subject_ids().size(), _game_data.set_names().size(),
		fixture.subject_ids().size(),
		problems.size()])
	for problem in problems:
		print("WDB DATA PROBLEM: ", problem)
	get_tree().quit()


## Save verification, part of the boot smoke: a save service rooted
## in a smoke-only directory (player saves are never touched)
## round-trips the core roster — a profile write/read, and a
## resumable run state for a smoke character. The full discipline
## (migration chain, fallback, golden saves) is proven by
## tests/save_service_check.gd; this is the boot-level vital sign.
func _save_smoke() -> Array[String]:
	var problems: Array[String] = []
	var smoke := SaveService.new("user://wdb_save_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("profile", {"settings": {"language": "en",
			"last_seen_version": ""}, "shared": {}, "smoke_marker": "boot"}):
		problems.append("save smoke: profile write failed")
	var loaded := smoke.load_store("profile")
	if str(loaded.get("status", "")) != "ok" \
			or str((loaded["data"] as Dictionary).get("smoke_marker", "")) != "boot":
		problems.append("save smoke: profile round-trip failed")
	if not smoke.save_store("run", {"in_run": true,
			"floor": {"floor_number": 3, "generation": {"seed": 1}},
			"player": {}, "run_inventory": {}}, "smoke-delver"):
		problems.append("save smoke: run write failed")
	if not smoke.has_active_run("smoke-delver"):
		problems.append("save smoke: saved run is not resumable")
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB SAVE SMOKE OK stores=%d round_trip=1" % smoke.store_ids().size())
	return problems


## Quest verification, part of the boot smoke: the quest service
## over a smoke-rooted save service (player saves are never
## touched) registers its domain store, opens a smoke character,
## and rolls the board over the shipped tuning. The shipped
## target pools are empty — DepthDriver content does not flow
## yet — so the honest board is an empty one; the unit must
## still round-trip through the store exactly. The full
## discipline (board rules, event-driven progress, the spawn
## lock, the generator's filters) is proven by
## tests/quest_service_check.gd; this is the boot-level vital
## sign, including an offer title built through the string door.
func _quest_smoke() -> Array[String]:
	var problems: Array[String] = []
	var smoke := SaveService.new("user://wdb_quest_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	var quests := QuestService.new()
	quests.bind(smoke, _game_data, _loc)
	if not quests.register_store():
		problems.append("quest smoke: domain store registration failed")
	if not quests.open_character("smoke-delver"):
		problems.append("quest smoke: opening the smoke character failed")
	var context := {"deepest_floor": 100, "outlevelled_biomes": []}
	if not quests.populate_board(context):
		problems.append("quest smoke: the first board population did not roll")
	if not quests.offered().is_empty():
		problems.append("quest smoke: shipped pools are empty, so the board must be")
	var title := quests.offer_title({"title_key": "quest.title.cull",
		"title_args": {"target": "ember-slime", "count": 5}, "floor": 0})
	if title != "Cull 5 ember-slime":
		problems.append("quest smoke: offer title did not build through the string door")
	if not quests.close_character():
		problems.append("quest smoke: closing the character failed")
	if not quests.open_character("smoke-delver"):
		problems.append("quest smoke: reopening the smoke character failed")
	if quests.active_count() != 0 or quests.delved() \
			or quests.locked_named_subject() != "":
		problems.append("quest smoke: the unit did not round-trip exactly")
	problems.append_array(quests.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB QUEST SMOKE OK templates=%d board=0" % quests.generator().template_ids().size())
	return problems


## Inventory verification, part of the boot smoke: the gear
## machinery over a smoke-rooted save service (player saves are
## never touched) registers its domain store, opens a smoke
## character, rolls a fixture drop from the trash band (the
## band's tiers only — never above blue), and the piece
## round-trips through the store exactly. The full discipline
## (bands, the book, the forge, salvage, potions) is proven by
## tests/inventory_service_check.gd; this is the boot-level
## vital sign.
func _inventory_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_inventory_smoke")
	var smoke := SaveService.new("user://wdb_inventory_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	var gear := InventoryService.new()
	gear.bind(smoke, _game_data)
	if not gear.register_store():
		problems.append("inventory smoke: domain store registration failed")
	if not gear.open_character("smoke-delver"):
		problems.append("inventory smoke: opening the smoke character failed")
	gear.seed_rng(4242)
	var drop := gear.roll_drop("trash_mob",
			{"class_id": "smoke-sword", "slot": "weapon", "type": "sword"}, 5)
	if drop.is_empty():
		problems.append("inventory smoke: the fixture drop did not roll")
	elif not gear.source_band("trash_mob").has(str(drop["rarity"])):
		problems.append("inventory smoke: the drop escaped its source band")
	if gear.bag_count() != 1:
		problems.append("inventory smoke: the drop is not in the bag")
	var drop_id := str(drop.get("id", ""))
	if not gear.close_character():
		problems.append("inventory smoke: closing the character failed")
	if not gear.open_character("smoke-delver"):
		problems.append("inventory smoke: reopening the smoke character failed")
	var back := gear.instance(drop_id)
	if back.is_empty() or str(back.get("class_id", "")) != "smoke-sword":
		problems.append("inventory smoke: the piece did not round-trip exactly")
	problems.append_array(gear.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB INVENTORY SMOKE OK pieces=%d capacity=%d" % [
			gear.instances().size(), gear.bag_capacity()])
	return problems


## Roster verification, part of the boot smoke: the character
## roster plumbing (design/ui/character-creation.md) round-trips
## against a smoke-rooted save service — characters are created
## (one by suggested name, one a duplicate name taking a suffixed
## id), an unsettled configuration is refused as invalid, the
## roster lists all three, selection opens a campaign session for
## the chosen character, the live character's deletion is refused
## while it is named active, and deleting another character leaves
## the rest of the roster intact. The full discipline (record
## validation, no aliasing between two campaigns, the below-floor
## refusal) is proven by tests/roster_service_check.gd; this is
## the boot-level vital sign.
func _roster_smoke() -> Array[String]:
	var problems: Array[String] = []
	# The roster smoke creates a variable number of characters, so
	# unlike the fixed-id smokes it must start from an empty root —
	# user:// persists between runs and leftovers would accumulate.
	_wipe_dir("user://wdb_roster_smoke")
	var smoke := SaveService.new("user://wdb_roster_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	var roster := RosterService.new()
	roster.bind(smoke, _game_data)
	var first := roster.create_character("Roster Smoke", "great-axe")
	if str(first.get("status", "")) != "ok":
		problems.append("roster smoke: first create failed: %s" % str(first))
	var second := roster.create_character("", "wand-and-tome")
	if str(second.get("status", "")) != "ok" \
			or str((second.get("record", {}) as Dictionary).get("name", "")).is_empty():
		problems.append("roster smoke: suggested-name create failed: %s" % str(second))
	var third := roster.create_character("Roster Smoke", "longbow")
	if str(third.get("status", "")) != "ok" \
			or str(third.get("character_id", "")) == str(first.get("character_id", "")):
		problems.append("roster smoke: duplicate-name create failed: %s" % str(third))
	var invalid := roster.create_character("Nobody", "banana")
	if str(invalid.get("status", "")) != "invalid":
		problems.append("roster smoke: an unsettled configuration was accepted")
	if roster.characters().size() != 3:
		problems.append("roster smoke: expected 3 characters, got %d"
				% roster.characters().size())
	var first_id := str(first.get("character_id", ""))
	var selected := roster.select_character(first_id)
	if str(selected.get("status", "")) != "ok" \
			or (selected.get("session") as CampaignSession).character_id() != first_id:
		problems.append("roster smoke: selection did not open the chosen campaign")
	var guarded := roster.delete_character(first_id, first_id)
	if str(guarded.get("status", "")) != "active":
		problems.append("roster smoke: deleting the active character was not refused")
	var removed := roster.delete_character(str(third.get("character_id", "")))
	if str(removed.get("status", "")) != "ok" or roster.characters().size() != 2:
		problems.append("roster smoke: delete left the roster wrong: %s" % str(removed))
	problems.append_array(roster.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB ROSTER SMOKE OK characters=%d" % roster.characters().size())
	return problems


## Progression verification, part of the boot smoke: the framework
## opens on a smoke character over a smoke-rooted save service, a
## hub grant lands permanently at once, and a dungeon grant held
## at risk on a campaign session resolves at death to the settled
## 20% fragment. The full behaviour (curve math, pairing, Combat
## Level, extraction, persistence) is proven by
## tests/progression_service_check.gd; this is the boot-level
## vital sign.
func _progression_smoke() -> Array[String]:
	var problems: Array[String] = []
	var smoke := SaveService.new("user://wdb_progression_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("character", {"id": "smoke-delver",
			"name": "Smoke Delver", "starting_configuration": "",
			"customization": {}, "created_with_version": ""}, "smoke-delver"):
		problems.append("progression smoke: seeding the smoke character failed")
	var prog := ProgressionService.new()
	prog.bind(smoke, _game_data)
	if not prog.open_character("smoke-delver"):
		problems.append("progression smoke: opening the character failed")
	# The smoke root persists between runs, so the vital signs are
	# deltas from wherever the smoke character already stands: a
	# hub grant is permanent at once, and a death resolution banks
	# exactly the 20% fragment of what the run held at risk.
	var before := prog.permanent_xp("mining")
	prog.grant("mining", 100.0, ProgressionService.VENUE_HUB)
	if absf(prog.permanent_xp("mining") - (before + 100.0)) > 0.001:
		problems.append("progression smoke: a hub grant did not land permanently")
	var session := CampaignSession.open(smoke, "smoke-delver")
	if session == null:
		problems.append("progression smoke: the campaign session did not open")
	else:
		prog.attach_session(session)
		session.begin_run(1)
		prog.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
		var summary := prog.resolve_run(ProgressionService.OUTCOME_DEATH)
		if summary.is_empty() \
				or absf(prog.permanent_xp("mining") - (before + 120.0)) > 0.001:
			problems.append("progression smoke: death did not keep the 20% fragment")
	problems.append_array(prog.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB PROGRESSION SMOKE OK tracks=%d cl=%d" % [
			prog.track_ids().size(), prog.combat_level_display()])
	return problems


## Gathering verification, part of the boot smoke: the mechanics
## over smoke-rooted services (player saves are never touched) —
## a pickaxe loadout locks with its Prospector Kit, an iron vein
## at floor 1 is worked to depletion in a live run, its XP waits
## at risk on the session at the shared profile's rate, and any
## ore it yielded sits in the bag tagged AT RISK. The full
## discipline (gates, chances, the catch table, the full-bag
## refusal) is proven by tests/gathering_check.gd; this is the
## boot-level vital sign.
func _gathering_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_gathering_smoke")
	var smoke := SaveService.new("user://wdb_gathering_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("character", {"id": "smoke-delver",
			"name": "Smoke Delver", "starting_configuration": "",
			"customization": {}, "created_with_version": ""}, "smoke-delver"):
		problems.append("gathering smoke: seeding the smoke character failed")
	var prog := ProgressionService.new()
	prog.bind(smoke, _game_data)
	if not prog.open_character("smoke-delver"):
		problems.append("gathering smoke: opening progression failed")
	var gear := InventoryService.new()
	gear.bind(smoke, _game_data)
	gear.register_store()
	if not gear.open_character("smoke-delver"):
		problems.append("gathering smoke: opening the bag failed")
	var session := CampaignSession.open(smoke, "smoke-delver")
	if session == null:
		problems.append("gathering smoke: the campaign session did not open")
		return problems
	prog.attach_session(session)
	var gathering := GatheringService.new()
	gathering.bind(_game_data)
	gathering.bind_progression(prog)
	gathering.bind_inventory(gear)
	gathering.attach_session(session)
	gathering.seed_rng(1225)
	# The lock is a pre-run act — it lands before the run begins,
	# and the service refuses one attempted after.
	var locked := gathering.lock_loadout(
			{"class_id": "iron-pickaxe", "skill": "mining",
				"tool_family": "pickaxe", "quality": 1.0, "gate_level": 0},
			"prospector-kit")
	if str(locked.get("status", "")) != "locked":
		problems.append("gathering smoke: the pickaxe loadout did not lock: %s"
				% str(locked))
	session.begin_run(1)
	var node := gathering.spawn_node("iron-vein", 1)
	if node == null:
		problems.append("gathering smoke: the iron vein did not spawn")
	else:
		var guard := 0
		while not node.depleted() and guard < 12:
			gathering.hit_node(node)
			guard += 1
		if not node.depleted() or node.attempts_taken() != 4:
			problems.append("gathering smoke: the vein did not deplete in 4 hits")
		if absf(prog.pending_xp("mining") - 34.0) > 0.001:
			problems.append("gathering smoke: mining XP at risk is %s, not 34"
					% prog.pending_xp("mining"))
		for entry in gear.instances_at(GearRecord.LOC_BAG):
			if str((entry as Dictionary)["kind"]) == GearRecord.KIND_MATERIAL \
					and not bool((entry as Dictionary)["at_risk"]):
				problems.append("gathering smoke: a run yield is not AT RISK")
	problems.append_array(gathering.problems())
	problems.append_array(prog.problems())
	problems.append_array(gear.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB GATHERING SMOKE OK families=%d ore=%d" % [
			gathering.family_ids().size(), gear.material_count("iron-ore")])
	return problems


## Making verification, part of the boot smoke: the making
## systems over smoke-rooted services (player saves are never
## touched) — the recipes store registers and opens, a
## dialogue-taught Cooking recipe is taught through the teach
## door, its ingredients are received as materials, the craft
## consumes them exactly and lands the meal as a food stack,
## and the taught recipe round-trips through the store. The
## full discipline (gates, discovery, brewing and charges,
## the cross-service kit/tool records) is proven by
## tests/making_check.gd; this is the boot-level vital sign.
func _making_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_making_smoke")
	var smoke := SaveService.new("user://wdb_making_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("character", {"id": "smoke-delver",
			"name": "Smoke Delver", "starting_configuration": "",
			"customization": {}, "created_with_version": ""}, "smoke-delver"):
		problems.append("making smoke: seeding the smoke character failed")
	var prog := ProgressionService.new()
	prog.bind(smoke, _game_data)
	if not prog.open_character("smoke-delver"):
		problems.append("making smoke: opening progression failed")
	var gear := InventoryService.new()
	gear.bind(smoke, _game_data)
	gear.register_store()
	if not gear.open_character("smoke-delver"):
		problems.append("making smoke: opening the bag failed")
	var making := MakingService.new()
	making.bind(smoke, _game_data)
	if not making.register_store():
		problems.append("making smoke: recipes store registration failed")
	making.bind_progression(prog)
	making.bind_inventory(gear)
	if not making.open_character("smoke-delver"):
		problems.append("making smoke: opening the recipes failed")
	var taught := making.teach("camp-breakfast", "dialogue")
	if str(taught.get("status", "")) != "taught":
		problems.append("making smoke: the dialogue teach did not land: %s" % str(taught))
	gear.receive_material("dace", 1)
	gear.receive_material("root", 1)
	var crafted := making.craft("camp-breakfast")
	if str(crafted.get("status", "")) != "crafted":
		problems.append("making smoke: the taught recipe did not craft: %s" % str(crafted))
	if gear.food_count("camp-breakfast") != 1 \
			or gear.material_count("dace") != 0 or gear.material_count("root") != 0:
		problems.append("making smoke: the craft did not consume and produce exactly")
	if not making.close_character():
		problems.append("making smoke: closing the recipes failed")
	if not making.open_character("smoke-delver"):
		problems.append("making smoke: reopening the recipes failed")
	if not making.knows("camp-breakfast"):
		problems.append("making smoke: the taught recipe did not round-trip")
	problems.append_array(making.problems())
	problems.append_array(gear.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB MAKING SMOKE OK recipes=%d known=%d" % [
			making.recipe_ids().size(), making.known_recipes().size()])
	return problems


## Hub verification, part of the boot smoke: hub construction
## and the guild track over smoke-rooted services (player
## saves are never touched) — the hub store registers and
## opens, the camp tier's guild hall upgrade builds from
## gathered oak through the inventory's material door and
## its bag step lands (capacity 28 → 48), Soulshards are
## awarded and spent on the delvers-pack upgrade (capacity
## 48 → 60) with nothing else built — the guild track stands
## on its own — and the built state round-trips through the
## store. The full discipline (milestone gates, the tier's
## ordering rule, all-or-nothing costs, the Soulshard
## refusals, per-character isolation) is proven by
## tests/hub_construction_check.gd; this is the boot-level
## vital sign.
func _hub_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_hub_smoke")
	var smoke := SaveService.new("user://wdb_hub_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("character", {"id": "smoke-delver",
			"name": "Smoke Delver", "starting_configuration": "",
			"customization": {}, "created_with_version": ""}, "smoke-delver"):
		problems.append("hub smoke: seeding the smoke character failed")
	var prog := ProgressionService.new()
	prog.bind(smoke, _game_data)
	if not prog.open_character("smoke-delver"):
		problems.append("hub smoke: opening progression failed")
	var gear := InventoryService.new()
	gear.bind(smoke, _game_data)
	gear.register_store()
	if not gear.open_character("smoke-delver"):
		problems.append("hub smoke: opening the bag failed")
	var hub := HubService.new()
	hub.bind(smoke, _game_data)
	if not hub.register_store():
		problems.append("hub smoke: hub store registration failed")
	hub.bind_progression(prog)
	hub.bind_inventory(gear)
	if not hub.open_character("smoke-delver"):
		problems.append("hub smoke: opening the hub state failed")
	gear.receive_material("oak-wood", 8)
	var built := hub.build("guild-hall-1")
	if str(built.get("status", "")) != "built":
		problems.append("hub smoke: the guild hall upgrade did not build: %s" % str(built))
	if gear.bag_capacity() != 48:
		problems.append("hub smoke: the guild chest harness did not land (capacity %d)"
				% gear.bag_capacity())
	var awarded := hub.award_soulshards(30, "smoke")
	if str(awarded.get("status", "")) != "awarded" or hub.soulshard_balance() != 30:
		problems.append("hub smoke: the Soulshard award did not land: %s" % str(awarded))
	var bought := hub.purchase_guild_upgrade("guild-delvers-pack")
	if str(bought.get("status", "")) != "purchased" \
			or hub.soulshard_balance() != 0 or gear.bag_capacity() != 60:
		problems.append("hub smoke: the guild purchase did not land: %s" % str(bought))
	if not hub.close_character():
		problems.append("hub smoke: closing the hub state failed")
	if not hub.open_character("smoke-delver"):
		problems.append("hub smoke: reopening the hub state failed")
	if not hub.is_built("guild-hall-1") or not hub.has_guild_upgrade("guild-delvers-pack") \
			or hub.unit_stage("guild-hall") != 1:
		problems.append("hub smoke: the growth did not round-trip exactly")
	problems.append_array(hub.problems())
	problems.append_array(gear.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB HUB SMOKE OK built=%d guild=%d capacity=%d" % [
			hub.built().size(), hub.owned_guild_upgrades().size(),
			gear.bag_capacity()])
	return problems


## Story + dialogue verification, part of the boot smoke: the
## condition evaluator over the PINNED DepthDriver fixture
## export (a real producer-made tree carrying flags, conditions
## and relations — the story service's catalogs load from it,
## the gate condition walks from false to true as its facts
## land, and back when the negated flag sets), and the dialogue
## runtime over the hand-made dialogue fixture (a first Talk
## speaks the once-line, the next the pool's first rotation
## line). The full behaviour (every leaf shape, the store
## discipline, the whole selection matrix) is proven by
## tests/dialogue_check.gd; this is the boot-level vital sign.
func _dialogue_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_dialogue_smoke")
	var smoke := SaveService.new("user://wdb_dialogue_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	for char_id in ["smoke-delver", "smoke-keeper"]:
		if not smoke.save_store("character", {"id": char_id,
				"name": "Smoke Delver", "starting_configuration": "",
				"customization": {}, "created_with_version": ""}, char_id):
			problems.append("dialogue smoke: seeding a smoke character failed")
	var story := StoryService.new()
	story.bind(smoke)
	if not story.register_store():
		problems.append("dialogue smoke: story store registration failed")
	# The built-in game keys resolve through the composed
	# progression and quest services, as in the real wiring —
	# unopened here, so their reads are the inert defaults
	# and the fixture's gated lines simply stay shut.
	story.bind_progression(_progression)
	story.bind_quests(_quests)
	var pinned := ExportReaderService.new(ExportReaderService.FIXTURE_PINNED_DIR)
	if not pinned.is_ready():
		problems.append("dialogue smoke: the pinned fixture export is not ready")
	story.bind_reader(pinned)
	if not story.open_character("smoke-delver"):
		problems.append("dialogue smoke: opening the story state failed")
	var gate_key := {"value": false}
	if not story.register_game_key("pin-check-game-key",
			func() -> bool: return bool(gate_key["value"])):
		problems.append("dialogue smoke: the game key did not register")
	if story.evaluate_key("pin-check-gate"):
		problems.append("dialogue smoke: the gate holds on a fresh character")
	if not story.advance_stage("pin-check-quest", "advanced"):
		problems.append("dialogue smoke: the stage advance was refused")
	if story.evaluate_key("pin-check-gate"):
		problems.append("dialogue smoke: the gate holds without its interaction")
	if story.record_interaction("wards", "lit",
			"decoration/pin-check-lantern", "item/pin-check-token") != 1:
		problems.append("dialogue smoke: the interaction did not record")
	if not story.evaluate_key("pin-check-gate"):
		problems.append("dialogue smoke: the gate does not hold when its facts stand")
	if not story.set_flag("pin-check-plain"):
		problems.append("dialogue smoke: the plain flag did not set")
	if story.evaluate_key("pin-check-gate"):
		problems.append("dialogue smoke: the gate holds under the negated flag")
	gate_key["value"] = true
	if not story.evaluate_key("pin-check-gate"):
		problems.append("dialogue smoke: the gate does not hold through the game key")
	story.close_character()
	# The dialogue fixture: the same story service rebinds to
	# its catalogs (the keeper's own flags and condition), and
	# the runtime talks over it.
	var fixture := ExportReaderService.new(ExportReaderService.FIXTURE_DIALOGUE_DIR)
	if not fixture.is_ready():
		problems.append("dialogue smoke: the dialogue fixture export is not ready")
	story.bind_reader(fixture)
	if not story.open_character("smoke-keeper"):
		problems.append("dialogue smoke: reopening the story state failed")
	var dialogue := DialogueService.new()
	dialogue.bind(smoke, _loc)
	if not dialogue.register_store():
		problems.append("dialogue smoke: dialogue store registration failed")
	dialogue.bind_story(story)
	dialogue.bind_reader(fixture)
	if not dialogue.open_character("smoke-keeper"):
		problems.append("dialogue smoke: opening the dialogue state failed")
	# The fixture subject's strings are not in the tables —
	# the subject-string ingest is roadmap 3.3, not yet
	# built — so the talks record exactly the loc layer's
	# missing-key problems for the speaker name and the two
	# spoken lines, and the lines render as their keys (the
	# layer's visible-gap discipline, pinned here so the
	# state is proven, not passed over).
	var loc_before := _loc.problems().size()
	var first := dialogue.talk("fixture-keeper")
	if str(first.get("status", "")) != "ok" \
			or str(first.get("line_id", "")) != "first-words" \
			or str(first.get("text", "")) != "subject.fixture-keeper.dialog.first-words":
		problems.append("dialogue smoke: the first Talk did not speak the once-line: %s"
				% str(first))
	dialogue.advance()
	var second := dialogue.talk("fixture-keeper")
	if str(second.get("status", "")) != "ok" \
			or str(second.get("line_id", "")) != "pool-one":
		problems.append("dialogue smoke: the second Talk did not speak the pool's first line: %s"
				% str(second))
	dialogue.advance()
	if dialogue.visit_count("fixture-keeper") != 2:
		problems.append("dialogue smoke: the talks were not counted")
	var loc_delta: Array[String] = []
	for i in range(loc_before, _loc.problems().size()):
		loc_delta.append(_loc.problems()[i])
	loc_delta.sort()
	var loc_expected := _dialogue_smoke_pinned_loc()
	loc_expected.sort()
	if loc_delta != loc_expected:
		problems.append("dialogue smoke: the talks recorded unexpected string problems: %s"
				% str(loc_delta))
	problems.append_array(story.problems())
	problems.append_array(dialogue.problems())
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB DIALOGUE SMOKE OK conditions=%d talks=2"
				% story.condition_ids().size())
	return problems


## Combat verification, part of the boot smoke: the combat
## service opens on a smoke character (a greatstaff delver),
## the core's primary lands on a training dummy through the
## texel seam and costs no mana, and the equipped special
## spends its mana. The full behaviour (swap rules, i-frames,
## hit-stop, XP pairings, death) is proven by
## tests/combat_check.gd; this is the boot-level vital sign.
func _combat_smoke() -> Array[String]:
	var problems: Array[String] = []
	var smoke := SaveService.new("user://wdb_combat_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	if not smoke.save_store("character", {"id": "smoke-delver",
			"name": "Smoke Delver", "starting_configuration": "greatstaff",
			"customization": {}, "created_with_version": ""}, "smoke-delver"):
		problems.append("combat smoke: seeding the smoke character failed")
	var prog := ProgressionService.new()
	prog.bind(smoke, _game_data)
	if not prog.open_character("smoke-delver"):
		problems.append("combat smoke: opening progression failed")
	var combat := CombatService.new()
	combat.bind(_game_data)
	if not combat.open_character("smoke-delver",
			{"starting_configuration": "greatstaff"}, prog):
		problems.append("combat smoke: opening the character failed")
		problems.append_array(combat.problems())
		return problems
	var core := combat.player()
	var dummy := TrainingDummy.new()
	dummy.setup(Vector2(60, 0), 1000.0)
	dummy.hit_test = func(_point: Vector2) -> bool: return true
	core.set_dummy(dummy, 30.0)
	core.tick(0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"attack_held": true})
	core.tick(0.4, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	if int(dummy.report()["hits_taken"]) != 1:
		problems.append("combat smoke: the primary did not land on the dummy")
	if absf(core.mana - core.mana_max()) > 0.001:
		problems.append("combat smoke: the primary cost mana")
	core.tick(0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	core.tick(0.3, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	if absf(core.mana - (core.mana_max() - 20.0)) > 0.5:
		problems.append("combat smoke: the special did not spend its mana")
	problems.append_array(combat.problems())
	if problems.is_empty():
		print("WDB COMBAT SMOKE OK specials=%d dummy_hits=%d" % [
			combat.available_specials().size(), int(dummy.report()["hits_taken"])])
	return problems


## Input verification, part of the boot smoke: the input service
## has filled the InputMap from the bind table (every table action
## present, the settled pad map in place — Use on X, Jump on A),
## Space does not confirm in menus, and a synthetic joypad press
## through the playtester seam flips the prompt scheme to the pad
## exactly as a device press would. The full behaviour (swap /
## refuse law, migration, capture, letter-fit) is proven by
## tests/input_service_check.gd.
func _input_smoke() -> Array[String]:
	var problems: Array[String] = []
	var binds := _input.binds()
	for action in binds.actions():
		if not InputMap.has_action(action):
			problems.append("input smoke: table action missing from InputMap: %s" % action)
	var use_pad: InputEvent = null
	for e in InputMap.action_get_events("use"):
		if e is InputEventJoypadButton:
			use_pad = e
	if use_pad == null \
			or (use_pad as InputEventJoypadButton).button_index != JOY_BUTTON_X:
		problems.append("input smoke: Use is not on pad X")
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventKey:
			var k := e as InputEventKey
			if int(k.physical_keycode) == KEY_SPACE or int(k.keycode) == KEY_SPACE:
				problems.append("input smoke: Space still confirms in menus")
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	_input.inject_event(press)
	await get_tree().process_frame
	await get_tree().process_frame
	if _input.prompts().scheme() != "pad":
		problems.append("input smoke: synthetic pad press did not flip the scheme")
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_A
	release.pressed = false
	_input.inject_event(release)
	if problems.is_empty():
		print("WDB INPUT SMOKE OK actions=%d layout=%d scheme=pad" % [
			binds.actions().size(), binds.layout()])
	return problems


## Flow verification, part of the boot smoke: the closed leg set
## walked end to end against a smoke-rooted save service — a
## character is seeded, chosen (session created), descends, takes
## the next floor, ends the run (the recap presents and is
## dismissed through its own seam), and returns to title (session
## destroyed) — plus a push/pop of the modal stack flow owns. The
## full guarantees (save seam before build, bounded-wait failure,
## session non-aliasing) are proven by tests/flow_service_check.gd;
## this is the boot-level vital sign. Appends each space reached to
## `visited`.
func _flow_smoke(visited: Array[String]) -> Array[String]:
	var problems: Array[String] = []
	var smoke := SaveService.new("user://wdb_flow_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	# The character the legs choose is created through the roster —
	# the title → hub leg's character-choice point consumes a
	# roster id, so the smoke proves that joint, not a hand-written
	# record.
	var roster := RosterService.new()
	roster.bind(smoke, _game_data)
	var created := roster.create_character("Smoke Delver", "great-axe")
	if str(created.get("status", "")) != "ok":
		problems.append("flow smoke: seeding the smoke character failed")
	var smoke_delver := str(created.get("character_id", ""))
	_flow.bind_save(smoke)
	# The legs drive progression through flow's binding, so the
	# smoke binds a smoke-rooted progression too — the run-end
	# resolution must persist into the smoke root, never the
	# player's. The quest unit's lifecycle rides the same legs
	# (open at character choice, delve notes at the descent and
	# run end, close at return to title), so a smoke-rooted
	# quest service is bound the same way, and the roster too —
	# the title the last leg installs renders from it.
	var smoke_prog := ProgressionService.new()
	smoke_prog.bind(smoke, _game_data)
	_flow.bind_progression(smoke_prog)
	var smoke_quests := QuestService.new()
	smoke_quests.bind(smoke, _game_data, _loc)
	smoke_quests.register_store()
	_flow.bind_quests(smoke_quests)
	var smoke_combat := CombatService.new()
	smoke_combat.bind(_game_data)
	_flow.bind_combat(smoke_combat)
	# The domain stores leg 1 opens ride the same binding
	# discipline: smoke-rooted inventory, making, and hub
	# services, so the walk opens and closes them against the
	# smoke root, never the player's saves.
	var smoke_gear := InventoryService.new()
	smoke_gear.bind(smoke, _game_data)
	smoke_gear.register_store()
	smoke_gear.bind_progression(smoke_prog)
	_flow.bind_inventory(smoke_gear)
	var smoke_making := MakingService.new()
	smoke_making.bind(smoke, _game_data)
	smoke_making.register_store()
	smoke_making.bind_progression(smoke_prog)
	smoke_making.bind_inventory(smoke_gear)
	_flow.bind_making(smoke_making)
	var smoke_hub := HubService.new()
	smoke_hub.bind(smoke, _game_data)
	smoke_hub.register_store()
	smoke_hub.bind_progression(smoke_prog)
	smoke_hub.bind_inventory(smoke_gear)
	_flow.bind_hub(smoke_hub)
	# The story and dialogue stores ride the same legs: the
	# story state opens at the choice (the dialogue state
	# after it, over it), and both close at return to title.
	var smoke_story := StoryService.new()
	smoke_story.bind(smoke)
	smoke_story.register_store()
	_flow.bind_story(smoke_story)
	var smoke_dialogue := DialogueService.new()
	smoke_dialogue.bind(smoke, _loc)
	smoke_dialogue.register_store()
	smoke_dialogue.bind_story(smoke_story)
	_flow.bind_dialogue(smoke_dialogue)
	_flow.bind_roster(roster)
	# The run-end leg now presents the recap and waits for its
	# Continue; the smoke drives the screen's own seam — skip the
	# drain, confirm — the moment it is presented.
	var dismiss_recap := func(screen: RecapScreen) -> void:
		screen.skip_drain()
		screen.confirm()
	_flow.recap_presented.connect(dismiss_recap)
	if await _flow.leg_title_to_hub(smoke_delver):
		visited.append(_flow.current_space())
	else:
		problems.append("flow smoke: leg title->hub failed")
	if not smoke_gear.is_open() or not smoke_making.is_open() \
			or not smoke_hub.is_open() or not smoke_story.is_open() \
			or not smoke_dialogue.is_open():
		problems.append("flow smoke: leg title->hub left a domain store closed")
	if await _flow.leg_hub_to_dungeon(1):
		visited.append(_flow.current_space())
	else:
		problems.append("flow smoke: leg hub->dungeon failed")
	if await _flow.leg_next_floor():
		visited.append(_flow.current_space())
	else:
		problems.append("flow smoke: leg next floor failed")
	if not _flow.push_modal("smoke-modal") or _flow.current_modal() != "smoke-modal" \
			or _flow.pop_modal() != "smoke-modal" or _flow.any_modal_open():
		problems.append("flow smoke: modal stack push/pop misbehaved")
	if await _flow.leg_run_end(FlowService.OUTCOME_EXTRACTED):
		visited.append(_flow.current_space())
	else:
		problems.append("flow smoke: leg run end failed")
	if await _flow.leg_to_title():
		visited.append(_flow.current_space())
	else:
		problems.append("flow smoke: leg any->title failed")
	if _flow.has_campaign():
		problems.append("flow smoke: the campaign session survived return to title")
	if smoke_gear.is_open() or smoke_making.is_open() or smoke_hub.is_open() \
			or smoke_story.is_open() or smoke_dialogue.is_open():
		problems.append("flow smoke: return to title left a domain store open")
	_flow.recap_presented.disconnect(dismiss_recap)
	problems.append_array(_flow.problems())
	problems.append_array(smoke.problems())
	_flow.bind_save(_save)
	_flow.bind_progression(_progression)
	_flow.bind_quests(_quests)
	_flow.bind_combat(_combat)
	_flow.bind_inventory(_inventory)
	_flow.bind_making(_making)
	_flow.bind_hub(_hub)
	_flow.bind_story(_story)
	_flow.bind_dialogue(_dialogue)
	_flow.bind_roster(_roster)
	if problems.is_empty():
		print("WDB FLOW SMOKE OK legs=5 modal=1")
	return problems


## Report Bug verification, part of the boot smoke: the
## composed report client's vital signs — the state report
## speaks only the relay's keys, and the category discipline
## accepts the relay's set and refuses what it would refuse.
## The full discipline (install id, payload shape, the
## crash-marker lifecycle, the plain failure wording, the
## form itself) is proven by tests/bug_report_check.gd over
## smoke roots; this is the boot-level vital sign, read-only
## against the player's own user folder (no payload is built
## here — building one would mint the player's install id).
func _bug_report_smoke() -> Array[String]:
	var problems: Array[String] = []
	var state := _bug_report.build_state()
	for key in state:
		if not BugReportService.STATE_KEYS.has(key):
			problems.append("bug report smoke: state carries a non-relay key: %s"
					% key)
	if state.size() != BugReportService.STATE_KEYS.size():
		problems.append("bug report smoke: state does not carry the whole key set")
	if not BugReportService.valid_category("ui.pause") \
			or not BugReportService.valid_category("") \
			or BugReportService.valid_category("ui.no_such_job") \
			or BugReportService.valid_category("no_such_door"):
		problems.append("bug report smoke: category discipline misjudged a case")
	if problems.is_empty():
		print("WDB BUG REPORT SMOKE OK state_keys=%d doors=%d" % [
			state.size(), BugReportService.door_ids().size()])
	return problems


## Menus verification, part of the boot smoke: the pause shell
## over a smoke campaign (a smoke-rooted save service bound into
## flow for the walk, as the flow smoke does) — the closed tab
## order, the modal registration (exactly one layer, and input's
## modal seam sees it), page switching inside the one shell, the
## last-used page memory with its View/Inventory shortcut, and a
## clean close (stack empty, tree unpaused). The full behaviour
## (back layers, the real pages' contents, the chrome) is proven
## by tests/pause_menu_check.gd; this is the boot-level vital
## sign.
func _menus_smoke() -> Array[String]:
	var problems: Array[String] = []
	_wipe_dir("user://wdb_menus_smoke")
	var smoke := SaveService.new("user://wdb_menus_smoke")
	smoke.bind_loc(_loc)
	smoke.register_core_stores()
	var roster := RosterService.new()
	roster.bind(smoke, _game_data)
	var created := roster.create_character("Menus Smoke", "great-axe")
	if str(created.get("status", "")) != "ok":
		problems.append("menus smoke: seeding the smoke character failed")
		return problems
	# The hub the leg builds composes its screens over flow's
	# handover, and the leg opens the quest unit through flow's
	# binding — both are bound smoke-rooted here, like the save
	# service, so the walk never touches player saves.
	var smoke_quests := QuestService.new()
	smoke_quests.bind(smoke, _game_data, _loc)
	smoke_quests.register_store()
	_flow.bind_quests(smoke_quests)
	# The domain stores the leg opens are bound smoke-rooted
	# the same way, so the walk opens them against the smoke
	# root only.
	var smoke_gear := InventoryService.new()
	smoke_gear.bind(smoke, _game_data)
	smoke_gear.register_store()
	_flow.bind_inventory(smoke_gear)
	var smoke_making := MakingService.new()
	smoke_making.bind(smoke, _game_data)
	smoke_making.register_store()
	smoke_making.bind_inventory(smoke_gear)
	_flow.bind_making(smoke_making)
	var smoke_hub := HubService.new()
	smoke_hub.bind(smoke, _game_data)
	smoke_hub.register_store()
	smoke_hub.bind_inventory(smoke_gear)
	_flow.bind_hub(smoke_hub)
	var smoke_story := StoryService.new()
	smoke_story.bind(smoke)
	smoke_story.register_store()
	_flow.bind_story(smoke_story)
	var smoke_dialogue := DialogueService.new()
	smoke_dialogue.bind(smoke, _loc)
	smoke_dialogue.register_store()
	smoke_dialogue.bind_story(smoke_story)
	_flow.bind_dialogue(smoke_dialogue)
	_flow.bind_roster(roster)
	_flow.bind_save(smoke)
	if not await _flow.leg_title_to_hub(str(created.get("character_id", ""))):
		problems.append("menus smoke: leg title->hub failed")
		return problems
	# The hub's own screens ride the same walk: the notice board
	# opens over the quest unit the leg opened (the shipped
	# pools are empty, so the honest board is an empty one) and
	# the roster home opens over the smoke roster.
	var hub := _space_node("res://game/spaces/hub.gd")
	if hub == null:
		problems.append("menus smoke: the hub space was not installed")
	else:
		var board := hub.get_node("BoardScreen") as BoardScreen
		board.open()
		if not board.is_open() or _flow.current_modal() != BoardScreen.MODAL_ID:
			problems.append("menus smoke: the notice board did not open over the hub")
		if not smoke_quests.offered().is_empty():
			problems.append("menus smoke: the board rolled offers from empty pools")
		board.close()
		var hub_roster := hub.get_node("RosterScreen") as RosterScreen
		hub_roster.open()
		if not hub_roster.is_open() or _flow.current_modal() != RosterScreen.MODAL_ID:
			problems.append("menus smoke: the roster home did not open over the hub")
		hub_roster.close()
		if _flow.any_modal_open():
			problems.append("menus smoke: the hub screens left a modal layer up")
		if problems.is_empty():
			print("WDB HUB SMOKE OK board=1 roster=1")
	var remembered := str(_settings.get_setting("pause_last_page"))
	if _pause.page_ids() != ["inventory", "abilities", "skills", "quests", "settings"]:
		problems.append("menus smoke: the tab order is not the settled one")
	_pause.open_inventory()
	if not _pause.is_open() or _pause.current_page() != "inventory":
		problems.append("menus smoke: View did not open pause on Inventory")
	if _flow.modal_depth() != 1 or _flow.current_modal() != "pause" \
			or not _input.modal_open() or not get_tree().paused:
		problems.append("menus smoke: the modal registration is wrong")
	_pause.show_page("skills")
	_pause.show_page("quests")
	if _pause.current_page() != "quests":
		problems.append("menus smoke: page switching lost the page")
	var hosts := 0
	for child in _host.get_children():
		if child is PauseMenu:
			hosts += 1
	if hosts != 1:
		problems.append("menus smoke: page switching duplicated the shell")
	_pause.close()
	if _pause.is_open() or _flow.any_modal_open() or _input.modal_open() \
			or get_tree().paused:
		problems.append("menus smoke: close did not unwind the modal and the pause")
	_settings.set_setting("pause_last_page", "quests")
	_pause.open()
	if _pause.current_page() != "quests":
		problems.append("menus smoke: plain pause did not open on the last-used page")
	_pause.close()
	_settings.set_setting("pause_last_page", remembered)
	if not await _flow.leg_to_title():
		problems.append("menus smoke: leg any->title failed")
	_flow.bind_save(_save)
	_flow.bind_quests(_quests)
	_flow.bind_inventory(_inventory)
	_flow.bind_making(_making)
	_flow.bind_hub(_hub)
	_flow.bind_story(_story)
	_flow.bind_dialogue(_dialogue)
	_flow.bind_roster(_roster)
	problems.append_array(smoke.problems())
	if problems.is_empty():
		print("WDB MENUS SMOKE OK pages=5")
	return problems


## The installed space node for a space script (the boot smoke's
## way of reaching a space's hosted screens: flow owns which
## space is showing, the host's children are where it put it).
func _space_node(script_path: String) -> Node:
	for child in _host.get_children():
		var script := child.get_script() as Script
		if script != null and script.resource_path == script_path:
			return child
	return null


## The dialogue smoke's pinned loc delta: the exact missing-key
## problems its talks record, because the fixture subject's
## strings are not in the tables (the subject-string ingest is
## roadmap 3.3, not yet built). The dialogue smoke asserts this
## delta itself; `boot_smoke`'s late loc re-read subtracts it
## (and only it) from the tail it counts, so the pinned state
## is proven by the smoke's own assertion, not passed over and
## not double-counted.
func _dialogue_smoke_pinned_loc() -> Array[String]:
	return [
		"missing string key 'subject.fixture-keeper.dialog.first-words' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.pool-one' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.name' (absent from source language 'en')",
	]


## The composed reader's problems, for the boot count: the
## reader `_export_reader` loads the real export directory at
## composition, and this is where its problems surface. Until
## the first real export lands (roadmap 1.5), that directory
## does not exist and the reader's one "export index missing"
## problem is the expected state, not a data problem — so the
## absence is not counted. Once the directory exists, an
## export landing has begun, and every problem the reader
## recorded counts — corruption, incompleteness, a schema
## mismatch — so a corrupt or partial first export fails this
## boot loudly instead of leaving the story and dialogue
## systems running silently on empty catalogs.
func _real_export_problems() -> Array[String]:
	if DirAccess.open(ExportReaderService.DEFAULT_EXPORT_DIR) == null:
		return []
	return _export_reader.problems()


## Reader verification, part of the boot smoke: the hand-made fixture
## export (tests/fixtures/export — shaped to the settled export
## contract, roadmap item 1.3) must load ready through the single
## reader and answer lookups; the incomplete fixture (index and data
## document naming different subject sets) must be reported as
## incompleteness — the completeness gate, not corruption — with
## nothing consumed from it; and corrupted copies of the good
## fixture must be rejected in plain words. A reader that accepts a
## corrupt or partial export is exactly the silent failure the
## integration design forbids. The full behaviour (the unknown-type
## skip, the corruption variants) is proven by
## tests/export_reader_check.gd; this is the boot-level vital sign.
## The real export directory's reader is counted separately, by
## `_real_export_problems` above: the composed `_export_reader`
## loads it at composition, and `_boot_smoke` counts its problems
## from the moment the directory exists — the expected absence
## before the first export lands (roadmap 1.5) is the only state
## that does not count.
func _reader_smoke(fixture: ExportReaderService) -> Array[String]:
	var problems: Array[String] = []
	problems.append_array(fixture.problems())
	if not fixture.is_ready():
		problems.append("reader fixture: the well-formed fixture export is not ready")
	if fixture.subject_ids().size() != 2:
		problems.append("reader fixture: expected 2 subjects, got %d" % fixture.subject_ids().size())
	if not fixture.has_subject("item", "spike-check-pebble"):
		problems.append("reader fixture: subject item/spike-check-pebble not exposed")
	if fixture.get_record("spike-check-pebble").is_empty():
		problems.append("reader fixture: data record for spike-check-pebble not exposed")
	var incomplete := ExportReaderService.new(ExportReaderService.FIXTURE_INCOMPLETE_DIR)
	if incomplete.is_ready() or not incomplete.is_valid() \
			or incomplete.completeness_problems().size() != 2 \
			or not incomplete.subject_ids().is_empty() \
			or not incomplete.get_record("camp-candle").is_empty():
		problems.append(
			"reader fixture: the incomplete export was not gated as incompleteness (valid=%s, completeness=%s, consumed=%d)"
			% [incomplete.is_valid(), incomplete.completeness_problems(), incomplete.subject_ids().size()])
	for case_name in ["bad_schema", "mismatched_subject"]:
		var dir: String = "user://export_reader_smoke/" + case_name
		_copy_dir(ExportReaderService.FIXTURE_EXPORT_DIR, dir)
		if case_name == "bad_schema":
			_rewrite_file(dir.path_join("index.json"),
				"dd.export.index/1", "dd.export.index/999")
		else:
			_rewrite_file(dir.path_join("item/spike-check-pebble.json"),
				"\"id\":\"spike-check-pebble\"", "\"id\":\"tampered-pebble\"")
		var corrupt := ExportReaderService.new(dir)
		if corrupt.problems().is_empty():
			problems.append(
				"reader accepted a corrupted export fixture (%s) without a problem" % case_name)
	if problems.is_empty():
		print("WDB READER SMOKE OK subjects=2 incomplete=2")
	return problems


func _wipe_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe_dir(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	if dir == null:
		return
	for name in dir.get_directories():
		_copy_dir(from.path_join(name), to.path_join(name))
	for name in dir.get_files():
		if name.ends_with(".json"):
			var out := FileAccess.open(to.path_join(name), FileAccess.WRITE)
			out.store_string(FileAccess.get_file_as_string(from.path_join(name)))


func _rewrite_file(path: String, needle: String, replacement: String) -> void:
	var text := FileAccess.get_file_as_string(path).replace(needle, replacement)
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(text)


## Headless exercise of the data layer's lookup doors (the prove
## seam tests/test_data_layer.py drives): a hit through the
## fail-loud door, the two loud misses, and a named-set read. The
## misses print EXPECTED-FAIL markers so a test can tell the loud
## failure happened on purpose; the push_error output rides along
## on stderr, which is the loud part.
func data_selftest() -> void:
	await get_tree().process_frame
	var role: Variant = _game_data.get_value("great-axe", "hand_role")
	print("WDB DATA SELFTEST hit great-axe.hand_role=%s" % str(role))
	var absent: Variant = _game_data.get_value("no-such-subject", "hand_role")
	print("WDB DATA SELFTEST miss-subject null=%s EXPECTED-FAIL" % str(absent == null))
	var no_key: Variant = _game_data.get_value("great-axe", "no_such_key")
	print("WDB DATA SELFTEST miss-key null=%s EXPECTED-FAIL" % str(no_key == null))
	var floors: Variant = _game_data.get_set_value("descent_structure", "total_floors")
	print("WDB DATA SELFTEST set descent_structure.total_floors=%s" % str(floors))
	var normal: Dictionary = _game_data.get_subject("no-such-subject")
	print("WDB DATA SELFTEST absent-subject-is-normal empty=%s" % str(normal.is_empty()))
	get_tree().quit()

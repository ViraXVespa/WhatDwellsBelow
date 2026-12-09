extends SceneTree

## Behavioural check for the flow layer (design/systems/
## boot-and-flow.md, CM-systems-flow and neighbours).
##
## The Python suite (tests/test_flow_system.py) guards the code
## shape structurally; this script proves the behaviour: the closed
## leg set walked end to end with its step discipline (the save
## seam lands BEFORE the build on hub → dungeon, in signal order
## and in the save service's call order), a failed seam ends the
## leg with the space unmoved and the session rolled back, a build
## that produces nothing surfaces instead of hanging, the modal
## stack flow owns, the loader's never-backwards bar, the campaign
## session lifecycle (created at character choice, destroyed at
## title, never aliasing), settings/profile over the profile store,
## the audio shell (bus layout; an unknown cue fails loud; an
## empty cue table boots clean), and the domain lifecycles flow
## drives in the live composition's shape: leg 1 opens the
## inventory, making, and hub stores on the chosen character (the
## pause shell's Inventory page then renders the real bag, not
## its no-delver state), leg 5 closes them, and a domain store
## refusing its open refuses the choice with every earlier open
## closed behind it. Gathering's lifecycle rides the same legs
## as a session attachment: attached at leg 1 (its loadout lock
## then reads the run state — a lock is refused once a run has
## started), detached with its loadout cleared at leg 5. And a
## space that frees itself during warm-up fails its leg with
## the current space standing exactly where it was — the leg
## contract's "the current space stays where it was", proven
## against the failure that used to break it (the swap used to
## commit at install, before warm-up ran).
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/flow_service_check.gd
##
## Prints "WDB FLOW CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All saves happen
## under user://flow_check/ — player saves are never touched.


## A save service that records its save calls and can be told to
## fail run-store saves, so the leg seams are observable.
class ProbeSave:
	extends SaveService

	var calls: Array[String] = []
	var fail_run_saves := false

	func _init(root_path: String) -> void:
		super(root_path)

	func save_store(id: String, data: Dictionary, character_id: String = "") -> bool:
		calls.append("save:" + id)
		if fail_run_saves and id == "run":
			return false
		return super.save_store(id, data, character_id)


## A space that frees itself the moment it enters the tree:
## its warm-up can never pass, which is exactly the failure
## the warm-up-failure case below drives through a leg.
class SelfFreeingSpace:
	extends Node

	func _ready() -> void:
		queue_free()


var _failures: Array[String] = []
var _loc: LocService
var _steps: Array[String] = []


func _init() -> void:
	_run()


func _run() -> void:
	# Let the tree start iterating first: nodes added from _init are
	# not inside the tree until then, and the legs await frames.
	await process_frame
	_loc = LocService.new()
	await _leg_walk()
	await _domain_lifecycles()
	await _domain_open_refusal()
	await _warm_up_failure()
	_modal_stack()
	await _loader_bar()
	_session_aliasing()
	_settings_profile()
	_audio_shell()
	if _failures.is_empty():
		print("WDB FLOW CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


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


func _on_leg_step(_leg_id: String, step: String) -> void:
	_steps.append(step)


# --- Cases ----------------------------------------------------------

func _leg_walk() -> void:
	var root_path := "user://flow_check/legs"
	_wipe(root_path)
	var save := ProbeSave.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed_character(save, "delver-1")
	_seed_character(save, "delver-2")
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.show_main_menu()
	_expect(flow.current_space() == "main_menu", "boot lands on the title")

	# Legs that need a session refuse without one, in plain terms.
	_expect(not await flow.leg_hub_to_dungeon(1),
			"hub->dungeon without a session is refused")
	_expect(flow.current_space() == "main_menu", "a refused leg moves nothing")

	# Leg 1: title -> hub creates the session.
	_expect(await flow.leg_title_to_hub("delver-1"), "leg title->hub completes")
	_expect(flow.current_space() == "hub", "leg title->hub lands in the hub")
	_expect(flow.has_campaign(), "choosing a character creates the session")
	_expect(flow.campaign_session().character_id() == "delver-1",
			"the session is the chosen character's")
	_expect(not await flow.leg_title_to_hub("delver-2"),
			"a second session cannot open over the first")

	# Leg 2: hub -> dungeon, with the seam order observed two ways:
	# the leg's step signals, and the save calls landing before the
	# space change is announced.
	flow.leg_step.connect(_on_leg_step)
	flow.space_changed.connect(func(space_id: String) -> void:
		save.calls.append("space:" + space_id))
	save.calls.clear()
	_steps.clear()
	_expect(await flow.leg_hub_to_dungeon(1), "leg hub->dungeon completes")
	_expect(_steps == ["cover", "save", "build", "warm_up", "reveal"],
			"the leg follows the step discipline in order")
	_expect(save.calls == ["save:character", "save:run", "space:dungeon"],
			"the campaign is saved at the seam, before the floor reveals")
	var disk := SaveService.new(root_path)
	disk.bind_loc(_loc)
	disk.register_core_stores()
	var run := disk.load_store("run", "delver-1")
	_expect(bool((run["data"] as Dictionary).get("in_run", false)),
			"the persisted run state is a run in progress")
	_expect(int(((run["data"] as Dictionary)["floor"] as Dictionary)
			.get("floor_number", 0)) == 1, "the persisted run is on floor 1")

	# Leg 3: next floor advances and persists.
	_expect(await flow.leg_next_floor(), "leg next floor completes")
	_expect(flow.campaign_session().current_floor() == 2,
			"the session advanced to floor 2")
	run = disk.load_store("run", "delver-1")
	_expect(int(((run["data"] as Dictionary)["floor"] as Dictionary)
			.get("floor_number", 0)) == 2, "floor 2 is persisted")

	# A failed seam ends the leg: no move, no reveal, and the live
	# session rolls back to what is persisted.
	save.fail_run_saves = true
	_expect(not await flow.leg_next_floor(), "a failed save seam fails the leg")
	_expect(flow.current_space() == "dungeon",
			"a failed leg leaves the current space in place")
	_expect(flow.campaign_session().current_floor() == 2,
			"a failed seam rolls the live session back")
	save.fail_run_saves = false

	# Leg 4: run end closes the run and returns to the hub; the
	# session (and its outcome) survives the leg. The recap
	# presents at the leg's reveal seam — on the modal stack, over
	# the built hub, before the leg finishes — and the leg waits
	# for its dismissal (driven here through the screen's seam).
	var recap_seen := {"modal": "", "space": "", "leg_done": true}
	var leg_done := {"run_end": false}
	flow.leg_finished.connect(func(leg_id: String, _ok: bool) -> void:
		if leg_id == FlowService.LEG_RUN_END:
			leg_done["run_end"] = true)
	var on_recap := func(screen: RecapScreen) -> void:
		recap_seen["modal"] = flow.current_modal()
		recap_seen["space"] = flow.current_space()
		recap_seen["leg_done"] = leg_done["run_end"]
		screen.skip_drain()
		screen.confirm()
	flow.recap_presented.connect(on_recap)
	_expect(await flow.leg_run_end(FlowService.OUTCOME_DEATH),
			"leg run end completes")
	flow.recap_presented.disconnect(on_recap)
	_expect(recap_seen["modal"] == RecapScreen.MODAL_ID,
			"the recap rides the modal stack while it presents")
	_expect(recap_seen["space"] == "hub",
			"the hub builds beneath the recap")
	_expect(not recap_seen["leg_done"],
			"the leg does not finish before the recap is dismissed")
	_expect(not flow.any_modal_open(), "dismissal pops the recap's modal")
	_expect(flow.current_space() == "hub", "run end lands in the hub")
	_expect(flow.has_campaign(), "the session survives run end")
	_expect(flow.campaign_session().last_outcome() == FlowService.OUTCOME_DEATH,
			"the run's outcome rides the session")
	run = disk.load_store("run", "delver-1")
	_expect(not bool((run["data"] as Dictionary).get("in_run", false)),
			"the persisted run is closed")

	# A build that produces nothing surfaces as a failed leg,
	# within the bounded discipline — never a hang, never a move.
	_expect(not await flow._run_leg("test_build_fail", "hub", Callable(),
			func() -> Node: return null),
			"a build producing no space fails the leg")
	_expect(flow.current_space() == "hub", "a failed build moves nothing")
	_expect(not flow.problems().is_empty(), "leg failures are recorded as problems")

	# Leg 5: any -> title destroys the session.
	_expect(await flow.leg_to_title(), "leg any->title completes")
	_expect(flow.current_space() == "main_menu", "leg any->title lands on the title")
	_expect(not flow.has_campaign(), "return to title destroys the session")


## The full domain composition, built the way the composer
## builds it (game/main.gd): every service flow drives is bound,
## the character is created through the roster, and the bag is
## seeded before the leg — leg 1 must open the domain stores on
## the chosen character, and the pause shell's Inventory page
## over the same inventory instance must render that open bag.
func _domain_lifecycles() -> void:
	var root_path := "user://flow_check/domain"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	var game_data := GameDataService.new()
	var roster := RosterService.new()
	roster.bind(save, game_data)
	var created := roster.create_character("Domain Delver", "great-axe")
	_expect(str(created.get("status", "")) == "ok",
			"domain: the character is created through the roster")
	var delver := str(created.get("character_id", ""))
	var progression := ProgressionService.new()
	progression.bind(save, game_data)
	var quests := QuestService.new()
	quests.bind(save, game_data, _loc)
	quests.register_store()
	quests.bind_progression(progression)
	var combat := CombatService.new()
	combat.bind(game_data)
	var inventory := InventoryService.new()
	inventory.bind(save, game_data)
	inventory.register_store()
	inventory.bind_progression(progression)
	var gathering := GatheringService.new()
	gathering.bind(game_data)
	gathering.bind_progression(progression)
	gathering.bind_inventory(inventory)
	gathering.bind_quests(quests)
	var making := MakingService.new()
	making.bind(save, game_data)
	making.register_store()
	making.bind_progression(progression)
	making.bind_inventory(inventory)
	var hub := HubService.new()
	hub.bind(save, game_data)
	hub.register_store()
	hub.bind_progression(progression)
	hub.bind_inventory(inventory)
	# A bag worth rendering, persisted before the leg: the open
	# leg 1 performs must present exactly it. (Gathering rides
	# the composition with no store of its own to open — its
	# lifecycle is the session attachment leg 1 performs and
	# leg 5 undoes, asserted below where the legs run.)
	_expect(inventory.open_character(delver), "domain: the bag seeds open")
	inventory.receive_material("iron-ore", 3)
	_expect(inventory.close_character(), "domain: the bag seeds closed")

	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.bind_progression(progression)
	flow.bind_gathering(gathering)
	flow.bind_quests(quests)
	flow.bind_combat(combat)
	flow.bind_inventory(inventory)
	flow.bind_making(making)
	flow.bind_hub(hub)
	flow.bind_roster(roster)
	flow.show_main_menu()
	_expect(await flow.leg_title_to_hub(delver), "domain: leg title->hub completes")
	_expect(inventory.is_open() and inventory.character_id() == delver,
			"domain: leg 1 opens the inventory on the chosen character")
	_expect(making.is_open() and making.character_id() == delver
			and hub.is_open() and hub.character_id() == delver,
			"domain: leg 1 opens the making and hub stores on the same choice")
	_expect(inventory.material_count("iron-ore") == 3,
			"domain: the opened bag is the seeded one")

	# The pause shell over the same instances, as the composer
	# builds it: the Inventory page renders the open bag.
	var settings := SettingsService.new()
	settings.bind(save, _loc)
	settings.load_profile()
	var input := InputService.new()
	root.add_child(input)
	input.bind(save, _loc)
	flow.bind_settings(settings)
	flow.bind_input(input)
	var pause := (load("res://game/menus/pause_menu.tscn") as PackedScene) \
			.instantiate() as PauseMenu
	pause.setup(flow, _loc, input, settings, progression, quests, inventory,
			combat, BugReportService.new("user://flow_check/bug_report"))
	root.add_child(pause)
	await process_frame
	pause.open_inventory()
	await process_frame
	await process_frame
	var page := pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/InventoryPage")
	_expect((page.get_node("Content/Body/Status") as Label).text
			!= _loc.text("inventory.no_delver"),
			"domain: the Inventory page does not render its no-delver state")
	_expect((page.get_node("Content/Body/Note") as Label).text == _loc.text(
			"menu.inventory.note").format({
				"count": inventory.bag_count(),
				"capacity": inventory.bag_capacity()}),
			"domain: the Inventory page renders the open bag's standing")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var ore_seen := false
	for child in rows.get_children():
		if child is ListRow and (child as ListRow).row_name() == "iron-ore":
			ore_seen = true
	_expect(ore_seen, "domain: the seeded material renders as a bag row")
	pause.close()
	await process_frame

	# Gathering's session attachment, proven through its own
	# doors: at the hub (leg 1 attached it, no run in
	# progress) the loadout locks; once the descent starts a
	# run, the same lock is refused — the venue and the lock
	# read the run state off the session flow attached, where
	# an unattached service would read "hub" forever and lock
	# happily mid-run.
	var tool := {"class_id": "iron-pickaxe", "skill": "mining",
			"tool_family": "pickaxe"}
	_expect(str(gathering.lock_loadout(tool, "prospector-kit")
			.get("status", "")) == "locked",
			"gathering: the loadout locks at the hub, session attached")
	_expect(await flow.leg_hub_to_dungeon(1), "domain: leg hub->dungeon completes")
	var mid_run := gathering.lock_loadout(tool, "prospector-kit")
	_expect(str(mid_run.get("status", "")) == "refused"
			and str(mid_run.get("reason", "")).contains("run has started"),
			"gathering: the lock refuses once the attached session's run has started")

	_expect(await flow.leg_to_title(), "domain: leg any->title completes")
	_expect(not inventory.is_open() and not making.is_open()
			and not hub.is_open(),
			"domain: leg 5 closes the domain stores leg 1 opened")
	# Leg 5 detached gathering and cleared its loadout: the
	# lock is empty, and a fresh lock succeeds even though the
	# destroyed session's run never ended — had the attachment
	# survived, the service would still be reading that run
	# and refusing.
	_expect(gathering.loadout().is_empty(),
			"gathering: leg 5 clears the locked loadout")
	_expect(str(gathering.lock_loadout(tool, "prospector-kit")
			.get("status", "")) == "locked",
			"gathering: leg 5 detaches the session — the dead run no longer governs")
	pause.queue_free()


## A domain store refusing its open refuses the whole choice:
## here the hub store is never registered, so its open fails at
## the end of leg 1's seam — after progression, the quest unit,
## combat, the inventory, and making have all opened — and the
## leg's cleanup must close every one of them behind it.
func _domain_open_refusal() -> void:
	var root_path := "user://flow_check/domain_refusal"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	var game_data := GameDataService.new()
	var roster := RosterService.new()
	roster.bind(save, game_data)
	var created := roster.create_character("Refused Delver", "great-axe")
	var delver := str(created.get("character_id", ""))
	var progression := ProgressionService.new()
	progression.bind(save, game_data)
	var quests := QuestService.new()
	quests.bind(save, game_data, _loc)
	quests.register_store()
	var combat := CombatService.new()
	combat.bind(game_data)
	var inventory := InventoryService.new()
	inventory.bind(save, game_data)
	inventory.register_store()
	var making := MakingService.new()
	making.bind(save, game_data)
	making.register_store()
	making.bind_inventory(inventory)
	var hub := HubService.new()
	hub.bind(save, game_data)
	hub.bind_inventory(inventory)
	# No hub.register_store(): the hub store is unknown to the
	# registry, so its open refuses.
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.bind_progression(progression)
	flow.bind_quests(quests)
	flow.bind_combat(combat)
	flow.bind_inventory(inventory)
	flow.bind_making(making)
	flow.bind_hub(hub)
	flow.bind_roster(roster)
	flow.show_main_menu()
	_expect(not await flow.leg_title_to_hub(delver),
			"refusal: a domain store refusing its open refuses the choice")
	_expect(not flow.has_campaign(),
			"refusal: no session survives a refused choice")
	_expect(flow.current_space() == "main_menu",
			"refusal: the refused leg moves nothing")
	_expect(progression.character_id() == "" and not quests.is_open()
			and not combat.is_open() and not inventory.is_open()
			and not making.is_open() and not hub.is_open(),
			"refusal: the cleanup closes every store the seam opened")


## A warm-up failure ends the leg with the current space
## standing exactly where it was (the leg runner's contract):
## the built space frees itself during warm-up, the leg
## returns false, the problem is recorded, and the space that
## was showing is still the current one — alive, in the tree,
## never freed and never replaced.
func _warm_up_failure() -> void:
	var root_path := "user://flow_check/warmup"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_save(save)
	flow.show_main_menu()
	_expect(flow.current_space() == "main_menu", "warm-up: the title is showing")
	var menu_node: Node = host.get_child(0)
	var problems_before := flow.problems().size()
	_expect(not await flow._run_leg("test_warmup_fail", "hub", Callable(),
			func() -> Node: return SelfFreeingSpace.new()),
			"warm-up: a space freed during warm-up fails its leg")
	_expect(flow.current_space() == "main_menu",
			"warm-up: the failed leg leaves the current space in place")
	_expect(is_instance_valid(menu_node) and menu_node.is_inside_tree(),
			"warm-up: the current space survives the failed leg, in the tree")
	_expect(flow.problems().size() > problems_before
			and str(flow.problems()[flow.problems().size() - 1]).contains("warm-up"),
			"warm-up: the failure is recorded as a problem")


func _modal_stack() -> void:
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(Node.new(), _loc)
	_expect(not flow.any_modal_open(), "no modal is up at boot")
	_expect(flow.current_modal() == "", "no current modal at boot")
	_expect(flow.push_modal("pause"), "the first modal registers")
	_expect(flow.push_modal("confirm"), "a second modal stacks")
	_expect(not flow.push_modal("pause"), "a duplicate modal id is refused")
	_expect(flow.modal_depth() == 2, "the stack depth is two")
	_expect(flow.current_modal() == "confirm", "the top modal is current")
	_expect(flow.modal_ids() == ["pause", "confirm"], "the stack reads bottom to top")
	_expect(flow.close_modal("pause"), "a layer can close out of order")
	_expect(flow.modal_ids() == ["confirm"], "the closed layer is gone")
	_expect(flow.pop_modal() == "confirm", "pop returns the top layer")
	_expect(flow.pop_modal() == "", "popping an empty stack is a no-op")
	_expect(not flow.any_modal_open(), "the stack is empty again")


func _loader_bar() -> void:
	var loader := FlowLoader.new()
	root.add_child(loader)
	loader.begin("test_leg", [
		{"name": "cover", "weight": 1.0},
		{"name": "build", "weight": 1.0},
		{"name": "reveal", "weight": 2.0},
	])
	_expect(loader.is_covering(), "the loader covers during a leg")
	loader.advance("build")
	_expect(is_equal_approx(loader.progress(), 0.5),
			"weighted milestones fill the bar by weight")
	loader.advance("cover")
	_expect(is_equal_approx(loader.progress(), 0.5),
			"the bar never moves backwards")
	loader.advance("no_such_step")
	_expect(is_equal_approx(loader.progress(), 0.5),
			"an unknown milestone changes nothing")
	loader.finish()
	_expect(is_equal_approx(loader.progress(), 1.0), "finish fills the bar")
	_expect(not loader.is_covering(), "finish lifts the cover")
	loader.begin("test_leg_2", [{"name": "cover", "weight": 1.0}])
	loader.cancel()
	_expect(not loader.is_covering(), "cancel lifts the cover")


func _session_aliasing() -> void:
	var root_path := "user://flow_check/aliasing"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed_character(save, "delver-1")
	_seed_character(save, "delver-2")
	var first := CampaignSession.open(save, "delver-1")
	var second := CampaignSession.open(save, "delver-2")
	_expect(first != null and second != null, "both sessions open")
	_expect(first != second, "two characters' sessions are distinct objects")
	first.begin_run(9)
	_expect(first.is_run_active() and first.current_floor() == 9,
			"the first session carries its run")
	_expect(not second.is_run_active(),
			"the second session never sees the first's run state")
	var copy := first.run_data()
	copy["in_run"] = false
	_expect(first.is_run_active(),
			"run_data() hands out copies — the session cannot be edited through one")


func _settings_profile() -> void:
	var root_path := "user://flow_check/settings"
	_wipe(root_path)
	var save := SaveService.new(root_path)
	save.bind_loc(_loc)
	save.register_core_stores()
	save.save_store("profile", {
		"settings": {"language": "en", "camera_zoom": 2.5, "hud_scale": 1.5,
			"sprite_filter": "linear", "display_mode": "fullscreen",
			"future_setting": "kept"},
		"shared": {"future_shared": 1},
	})
	var settings := SettingsService.new()
	settings.bind(save, _loc)
	_expect(settings.load_profile(), "the profile loads")
	_expect(is_equal_approx(settings.camera_zoom(), 2.5),
			"the saved camera zoom is current")
	_expect(is_equal_approx(settings.hud_scale(), 1.5),
			"the saved HUD scale is current")
	_expect(settings.sprite_filter() == "linear", "the saved sprite filter is current")
	_expect(settings.display_mode() == "fullscreen", "the saved display mode is current")
	var applied := settings.apply_boot_settings()
	_expect(is_equal_approx(float(applied.get("camera_zoom", 0.0)), 2.5),
			"boot applies the loaded settings")
	_expect(settings.set_setting("hud_scale", 1.25), "a settings change persists")
	var reloaded := SaveService.new(root_path)
	reloaded.bind_loc(_loc)
	reloaded.register_core_stores()
	var profile := reloaded.load_store("profile")
	var saved_settings: Dictionary = (profile["data"] as Dictionary)["settings"]
	_expect(is_equal_approx(float(saved_settings.get("hud_scale", 0.0)), 1.25),
			"the change is on disk")
	_expect(str(saved_settings.get("future_setting", "")) == "kept",
			"unknown settings keys survive a write-back")
	_expect(int(((profile["data"] as Dictionary)["shared"] as Dictionary)
			.get("future_shared", 0)) == 1, "the shared block survives untouched")
	# A fresh profile is the defaults, filled per key.
	var fresh := SettingsService.new()
	var fresh_save := SaveService.new("user://flow_check/settings_fresh")
	_wipe("user://flow_check/settings_fresh")
	fresh_save.bind_loc(_loc)
	fresh_save.register_core_stores()
	fresh.bind(fresh_save, _loc)
	_expect(fresh.load_profile(), "a fresh profile loads")
	_expect(is_equal_approx(fresh.camera_zoom(), 1.0),
			"a fresh profile takes the default zoom")
	_expect(fresh.problems().is_empty(), "a fresh profile is not a problem")


func _audio_shell() -> void:
	var audio := AudioService.new()
	root.add_child(audio)
	for bus_name in AudioService.BUS_LAYOUT:
		_expect(audio.bus_index(bus_name) >= 0,
				"the %s bus exists" % bus_name)
	_expect(audio.cue_ids().is_empty(), "the cue table starts empty")
	_expect(audio.problems().is_empty(),
			"an empty cue table with no requests is clean")
	_expect(not audio.play_cue("ui_click"),
			"requesting an unlisted cue does not play")
	_expect(audio.problems().size() == 1,
			"an unlisted cue request fails loud, exactly once")

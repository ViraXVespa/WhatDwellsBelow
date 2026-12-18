extends SceneTree

## Gathering mechanics check (design/systems/skills.md and the
## four gathering skill docs — fishing.md, woodcutting.md,
## mining.md, foraging.md; CM-systems-skills-fishing,
## CM-systems-woodcutting, CM-systems-mining,
## CM-systems-skills-foraging). Headless and deterministic:
## run with
##   godot --headless --script tests/gathering_check.gd
## Exit code 0 and "WDB GATHERING CHECK OK" on success.
##
## Proves the mechanics against the fixture families: per-hit
## yields and depletion counts; the secondary rate over seeded
## samples; tool-family refusal; the associated-skill gate's
## refusal below the level and success at it; XP at the right
## track and venue (hub permanent, dungeon pending at risk);
## the fishing catch distribution over seeded casts respecting
## the table's weights and its grade gating; the full-bag
## refusal preserving the yield; AT RISK tagging on run yields
## (and on hub stock taken below); and the quest system's
## resource_extracted advancing on extraction.

const ROOT := "user://wdb_gathering_check"
const CHAR_ID := "gather-delver"

var _failures: Array[String] = []
var _game_data: GameDataService
var _save: SaveService
var _prog: ProgressionService
var _inv: InventoryService
var _quests: QuestService
var _session: CampaignSession
var _gathering: GatheringService


func _init() -> void:
	_wipe(ROOT)
	_game_data = GameDataService.new()
	_expect(_game_data.problems().is_empty(), "game data loads clean")
	var loc := LocService.new()
	_save = SaveService.new(ROOT)
	_save.bind_loc(loc)
	_save.register_core_stores()
	_expect(_save.save_store("character", {
		"id": CHAR_ID, "name": "Gather Delver",
		"starting_configuration": "", "customization": {},
		"created_with_version": "",
	}, CHAR_ID), "character record saves")
	_prog = ProgressionService.new()
	_prog.bind(_save, _game_data)
	_expect(_prog.open_character(CHAR_ID), "progression opens")
	_inv = InventoryService.new()
	_inv.bind(_save, _game_data)
	_inv.bind_progression(_prog)
	_inv.register_store()
	_expect(_inv.open_character(CHAR_ID), "inventory opens")
	_quests = QuestService.new()
	_quests.bind(_save, _game_data, loc)
	_quests.register_store()
	_expect(_quests.open_character(CHAR_ID), "quests open")
	_session = CampaignSession.open(_save, CHAR_ID)
	_expect(_session != null, "campaign session opens")
	_prog.attach_session(_session)
	_gathering = GatheringService.new()
	_gathering.bind(_game_data)
	_gathering.bind_progression(_prog)
	_gathering.bind_inventory(_inv)
	_gathering.bind_quests(_quests)
	_gathering.attach_session(_session)
	_expect(_gathering.problems().is_empty(), "gathering binds clean")

	_fixture_data()
	_loadout_gates()
	_tool_family_refusal()
	_hit_yields_and_depletion()
	_secondary_rate()
	_grade_keying()
	_fishing_distribution()
	_foraging_patch()
	_full_bag_refusal()
	_xp_venues()
	_at_risk_tagging()
	_quest_emission()

	for service_problems in [_gathering.problems(), _prog.problems(),
			_inv.problems(), _quests.problems()]:
		for problem in service_problems:
			if not _is_expected_refusal(str(problem)):
				_failures.append("unexpected problem: %s" % problem)
	_finish()


## The refusals the check provokes on purpose: their texts are
## asserted where they happen; they are not failures.
func _is_expected_refusal(problem: String) -> bool:
	return problem.begins_with("loadout refused:") \
			or problem.begins_with("work refused:")


func _fixture_data() -> void:
	_expect(_gathering.family_ids() == ["herb-patch", "iron-vein",
			"oak-stand", "still-pool"], "four fixture families, one per skill")
	_expect(_gathering.grade_for_floor(1) == 1
			and _gathering.grade_for_floor(25) == 1
			and _gathering.grade_for_floor(26) == 2
			and _gathering.grade_for_floor(51) == 3
			and _gathering.grade_for_floor(76) == 4
			and _gathering.grade_for_floor(100) == 4,
			"grade bands key to depth")
	_expect(_gathering.kit_for_skill("mining") == "prospector-kit"
			and _gathering.kit_for_skill("woodcutting") == "lumber-toolsack"
			and _gathering.kit_for_skill("fishing") == "tackle-box"
			and _gathering.kit_for_skill("foraging") == "",
			"the settled kit pairings (foraging's open)")
	var vein := _gathering.family("iron-vein")
	_expect(int(vein["hits"]) == 4
			and is_equal_approx(float(vein["interval_seconds"]), 2.4)
			and is_equal_approx(float(vein["yield_chance"]), 0.65),
			"mining carries the demo's reference numbers (4 hits, 2.4 s, 65%)")
	var stand := _gathering.family("oak-stand")
	_expect(int(stand["hits"]) == 8
			and is_equal_approx(float(stand["interval_seconds"]), 1.2)
			and is_equal_approx(float(stand["yield_chance"]), 0.32),
			"woodcutting carries the demo's reference numbers (8 hits, 1.2 s, 32%)")


func _loadout_gates() -> void:
	# A kit that is not the tool's pairing refuses.
	var wrong_kit := _gathering.lock_loadout(
			{"class_id": "iron-pickaxe", "skill": "mining",
				"tool_family": "pickaxe"}, "tackle-box")
	_expect(str(wrong_kit.get("status", "")) == "refused"
			and str(wrong_kit.get("reason", "")).contains("prospector-kit"),
			"a mining tool with the tackle box refuses, naming the pairing")
	# The skill gate: a pickaxe gated on Mining 3 refuses at 1.
	_expect(_prog.permanent_level("mining") == 1, "mining starts at level 1")
	var gated := {"class_id": "steel-pickaxe", "skill": "mining",
		"tool_family": "pickaxe", "gate_level": 3}
	var refused := _gathering.lock_loadout(gated, "prospector-kit")
	_expect(str(refused.get("status", "")) == "refused"
			and str(refused.get("reason", "")).contains("Mining 3"),
			"the gated pickaxe refuses below Mining 3")
	# Earn to exactly the gate level; the lock then succeeds.
	var guard := 0
	while _prog.permanent_level("mining") < 3 and guard < 200:
		_prog.grant("mining", 25.0, ProgressionService.VENUE_HUB)
		guard += 1
	_expect(_prog.permanent_level("mining") == 3, "mining earned to level 3")
	var locked := _gathering.lock_loadout(gated, "prospector-kit")
	_expect(str(locked.get("status", "")) == "locked",
			"the gated pickaxe locks at Mining 3")
	_gathering.clear_loadout()
	# The lock is pre-run: with a run in progress it refuses.
	_session.begin_run(1)
	var late := _gathering.lock_loadout(
			{"class_id": "iron-pickaxe", "skill": "mining",
				"tool_family": "pickaxe"}, "prospector-kit")
	_expect(str(late.get("status", "")) == "refused"
			and str(late.get("reason", "")).contains("locked"),
			"locking after the run has started refuses")
	_session.end_run("extracted")


func _tool_family_refusal() -> void:
	var locked := _gathering.lock_loadout(
			{"class_id": "iron-hatchet", "skill": "woodcutting",
				"tool_family": "hatchet"}, "lumber-toolsack")
	_expect(str(locked.get("status", "")) == "locked", "hatchet loadout locks")
	var vein := _gathering.spawn_node("iron-vein", 1)
	var result := _gathering.hit_node(vein)
	_expect(str(result.get("status", "")) == "refused"
			and str(result.get("reason", "")).contains("pickaxe"),
			"a vein refuses a hatchet loadout, naming the pickaxe")
	_expect(vein.attempts_taken() == 0, "a refused hit spends no attempt")
	_gathering.clear_loadout()
	var bare := _gathering.hit_node(vein)
	_expect(str(bare.get("status", "")) == "refused",
			"a vein refuses with no loadout locked at all")
	_expect(vein.attempts_taken() == 0, "still no attempt spent")


## A deterministic mining family: every hit yields, so counts
## are exact. (Caller-record spawn — the DepthDriver seam.)
func _sure_vein(family_id: String, hits: int, secondary_chance: float,
		primary: String = "test-ore") -> GatherNode:
	return _gathering.spawn_node_from_record(family_id, {
		"skill": "mining", "mechanic": "hits", "tool_family": "pickaxe",
		"hits": hits, "interval_seconds": 1.0,
		"yield_chance": 1.0,
		"yields": [{"grade": 1, "primary": primary, "primary_count": 2,
			"secondary": "test-gem", "secondary_chance": secondary_chance}],
	}, 1)


func _lock_pickaxe() -> void:
	var locked := _gathering.lock_loadout(
			{"class_id": "iron-pickaxe", "skill": "mining",
				"tool_family": "pickaxe", "quality": 1.0}, "prospector-kit")
	_expect(str(locked.get("status", "")) == "locked", "pickaxe loadout locks")


func _hit_yields_and_depletion() -> void:
	_lock_pickaxe()
	_gathering.seed_rng(4242)
	var vein := _sure_vein("test-vein", 3, 0.0)
	_expect(vein != null, "caller-record vein spawns")
	var xp_before := _prog.permanent_xp("mining")
	for i in 3:
		var result := _gathering.hit_node(vein)
		_expect(str(result.get("status", "")) == "worked",
				"hit %d works" % (i + 1))
		_expect((result["yields"] as Array).size() == 1
				and int((result["yields"] as Array)[0]["count"]) == 2,
				"hit %d yields the primary x2" % (i + 1))
	_expect(_inv.material_count("test-ore") == 6, "six ore in the bag")
	_expect(vein.depleted() and vein.attempts_left() == 0,
			"the vein is depleted at its hit count")
	var fourth := _gathering.hit_node(vein)
	_expect(str(fourth.get("status", "")) == "refused"
			and str(fourth.get("reason", "")).contains("depleted"),
			"a depleted node refuses further work")
	# XP: 3 hits at the profile's per-hit rate + the depletion
	# bonus, at the hub venue (no run in progress) — permanent.
	_expect(is_equal_approx(_prog.permanent_xp("mining") - xp_before, 28.0),
			"hub XP lands permanent: 3x6 + 10 = 28")
	var events := _gathering.drain_events()
	var gathered := 0
	var depleted_events := 0
	for entry in events:
		if str((entry as Dictionary)["event"]) == GatherNode.EVENT_RESOURCE_GATHERED:
			gathered += 1
		if str((entry as Dictionary)["event"]) == GatherNode.EVENT_NODE_DEPLETED:
			depleted_events += 1
	_expect(gathered == 3 and depleted_events == 1,
			"the outbox carries three gathers and one depletion")


func _secondary_rate() -> void:
	_gathering.seed_rng(777)
	var attempts := 0
	var gems := 0
	for n in 10:
		var vein := _sure_vein("rate-vein", 40, 0.25)
		while not vein.depleted():
			var result := _gathering.hit_node(vein)
			attempts += 1
			for entry in result["yields"]:
				if bool((entry as Dictionary)["secondary"]):
					gems += 1
	_expect(attempts == 400, "400 seeded attempts worked")
	var rate := float(gems) / float(attempts)
	_expect(rate > 0.17 and rate < 0.33,
			"secondary rate %.3f sits around the authored 0.25" % rate)


func _grade_keying() -> void:
	var shallow := _gathering.spawn_node("iron-vein", 1)
	var deep := _gathering.spawn_node("iron-vein", 30)
	_expect(shallow.grade() == 1 and deep.grade() == 2, "depth keys the grade")
	_expect(str(shallow.yield_row()["primary"]) == "iron-ore"
			and str(deep.yield_row()["primary"]) == "deep-iron-ore",
			"the grade keys the yield row (ore grade is depth identity)")


func _fishing_distribution() -> void:
	var locked := _gathering.lock_loadout(
			{"class_id": "oak-rod", "skill": "fishing",
				"tool_family": "fishing-rod"}, "tackle-box")
	_expect(str(locked.get("status", "")) == "locked", "rod loadout locks")
	_gathering.seed_rng(2024)
	var spot := _gathering.spawn_node("still-pool", 1)
	var counts: Dictionary = {}
	var xp_before := _prog.permanent_xp("fishing")
	var casts_worked := true
	for i in 600:
		var result := _gathering.cast_at(spot)
		if str(result.get("status", "")) != "worked":
			casts_worked = false
			break
		var item := str((result["yields"] as Array)[0]["item"])
		counts[item] = int(counts.get(item, 0)) + 1
	_expect(casts_worked, "all 600 seeded casts work")
	_expect(not spot.depleted() and spot.attempts_left() == -1,
			"a fishing spot is not depleted by casting")
	# Grade gating: at grade 1 only the dace and the eel are
	# eligible — the carp (grade 2) and the lurker (grade 3)
	# cannot appear, and the two eligible weights split 60:25.
	_expect(not counts.has("golden-carp") and not counts.has("abyssal-lurker"),
			"grade-2 and grade-3 catches cannot appear at grade 1")
	var dace := float(counts.get("dace", 0)) / 600.0
	var eel := float(counts.get("silver-eel", 0)) / 600.0
	_expect(dace > 0.61 and dace < 0.80, "dace share %.3f ~ 60/85" % dace)
	_expect(eel > 0.20 and eel < 0.39, "eel share %.3f ~ 25/85" % eel)
	# Deeper water (floor 30, grade 2): the carp joins the table.
	var deep_spot := _gathering.spawn_node("still-pool", 30)
	var deep_counts: Dictionary = {}
	for i in 300:
		var result := _gathering.cast_at(deep_spot)
		if str(result.get("status", "")) != "worked":
			break
		var item := str((result["yields"] as Array)[0]["item"])
		deep_counts[item] = int(deep_counts.get(item, 0)) + 1
	_expect(int(deep_counts.get("golden-carp", 0)) > 0,
			"the grade-2 carp is catchable at grade 2")
	_expect(not deep_counts.has("abyssal-lurker"),
			"the grade-3 lurker still cannot appear at grade 2")
	_expect(is_equal_approx(_prog.permanent_xp("fishing") - xp_before, 7200.0),
			"900 casts pay the profile's per-cast XP (900 x 8)")
	_gathering.drain_events()
	_gathering.clear_loadout()


func _foraging_patch() -> void:
	# No loadout at all: Foraging's settled shape needs no tool.
	_gathering.seed_rng(99)
	var patch := _gathering.spawn_node("herb-patch", 1)
	var worked := 0
	while not patch.depleted():
		var result := _gathering.harvest(patch)
		if str(result.get("status", "")) == "worked":
			worked += 1
	_expect(worked == 3 and patch.attempts_taken() == 3,
			"the patch gives its three harvests, tool or none")
	_expect(_inv.material_count("wild-herb") >= 1,
			"seeded harvests yield wild herbs")
	var xp := _prog.permanent_xp("foraging")
	_expect(xp >= 28.0, "foraging XP paid at the shared profile (3x6 + 10)")


func _full_bag_refusal() -> void:
	_lock_pickaxe()
	# Top the bag up to capacity with distinct stacks.
	var filler := 0
	while _inv.bag_count() < _inv.bag_capacity():
		_inv.receive_material("filler-%02d" % filler)
		filler += 1
	_expect(_inv.bag_count() == _inv.bag_capacity(), "the bag is full")
	_gathering.seed_rng(31337)
	# A primary with no stack yet: a merge would always land, so
	# the refusal is proven on a yield that needs a new tile.
	var vein := _sure_vein("full-vein", 2, 0.0, "full-ore")
	var result := _gathering.hit_node(vein)
	_expect(str(result.get("status", "")) == "refused"
			and str(result.get("reason", "")).contains("full"),
			"a full bag refuses the hit, in plain words")
	_expect(vein.attempts_taken() == 0,
			"the refused hit spends nothing — the yield stays in the node")
	_expect(_inv.material_count("full-ore") == 0,
			"nothing landed and nothing vanished")
	# Free one tile (mail a filler stack up to the bank); the
	# same hit now works.
	var moved := false
	for entry in _inv.instances_at(GearRecord.LOC_BAG):
		if str((entry as Dictionary)["class_id"]).begins_with("filler-"):
			moved = _inv.note_mailed(str((entry as Dictionary)["id"]))
			break
	_expect(moved, "a filler stack mails up, freeing a tile")
	var retry := _gathering.hit_node(vein)
	_expect(str(retry.get("status", "")) == "worked"
			and vein.attempts_taken() == 1
			and _inv.material_count("full-ore") == 2,
			"with room, the preserved yield lands")
	# Mail the remaining fillers up for the sections after this.
	for entry in _inv.instances_at(GearRecord.LOC_BAG):
		if str((entry as Dictionary)["class_id"]).begins_with("filler-"):
			_inv.note_mailed(str((entry as Dictionary)["id"]))


func _xp_venues() -> void:
	# Dungeon venue: XP pends at risk on the session, yields too
	# (the at-risk flag itself is asserted in _at_risk_tagging).
	_session.begin_run(1)
	var pending_before := _prog.pending_xp("mining")
	var vein := _sure_vein("venue-vein", 1, 0.0)
	_gathering.hit_node(vein)
	_expect(is_equal_approx(_prog.pending_xp("mining") - pending_before, 16.0),
			"a run hit pends 6 + 10 depletion XP on the session")
	_session.end_run("extracted")


func _at_risk_tagging() -> void:
	_session.begin_run(1)
	var before := _inv.material_count("test-ore")
	var vein := _sure_vein("risk-vein", 1, 0.0)
	_gathering.hit_node(vein)
	_expect(_inv.material_count("test-ore") == before + 2, "run yield landed")
	var stack: Dictionary = {}
	for entry in _inv.instances_at(GearRecord.LOC_BAG):
		if str((entry as Dictionary)["class_id"]) == "test-ore":
			stack = entry
	_expect(not stack.is_empty() and bool(stack["at_risk"]),
			"the run-gathered stack is AT RISK")
	# Death takes at-risk cargo: the stakes loop applies to
	# gathered resources like any other run loot.
	_session.end_run("death")
	_inv.apply_run_loss()
	_expect(_inv.material_count("test-ore") < before + 2,
			"run loss takes the at-risk gathered stack")
	# Hub stock taken below is tagged by the same door.
	_inv.receive_material("carried-herb", 3, false, GearRecord.LOC_BANK)
	var herb_id := ""
	for entry in _inv.instances_at(GearRecord.LOC_BANK):
		if str((entry as Dictionary)["class_id"]) == "carried-herb":
			herb_id = str((entry as Dictionary)["id"])
	_expect(herb_id != "" and _inv.note_taken_below(herb_id),
			"the banked herb stack is taken below")
	var tagged := false
	for entry in _inv.instances_at(GearRecord.LOC_BAG):
		if str((entry as Dictionary)["class_id"]) == "carried-herb":
			tagged = bool((entry as Dictionary)["at_risk"])
	_expect(tagged, "hub materials taken below are tagged AT RISK too")


func _quest_emission() -> void:
	_lock_pickaxe()
	_expect(_quests.accept_story_quest({
		"id": "check-extract-ore", "kind": "extract", "source": "story",
		"event": QuestRecord.EVENT_RESOURCE_EXTRACTED,
		"target_subject": "test-ore", "target_name": "",
		"need": 4, "have": 0, "floor": 0,
		"where": {"biome": "", "floor_min": 0, "floor_max": 0},
		"progress_mode": QuestRecord.MODE_PERSISTENT,
		"title_key": "quest.title.extract", "title_args": {},
		"spawn_lock": false, "reward": {"gold": 5},
	}), "the extract story quest accepts")
	_gathering.seed_rng(555)
	var vein := _sure_vein("quest-vein", 2, 0.0)
	_gathering.hit_node(vein)
	_expect(_quests.active_count() == 1,
			"the first 2 ore advance the quest without completing it")
	_gathering.hit_node(vein)
	_expect(_quests.active_count() == 0,
			"extracting 2x test-ore twice over completes the need-4 quest")
	var events := _gathering.drain_events()
	var noted := 0
	for entry in events:
		if str((entry as Dictionary)["event"]) == GatherNode.EVENT_RESOURCE_GATHERED:
			noted += 1
	_expect(noted >= 1, "the extraction rides the gathering outbox too")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("GATHERING CHECK FAIL: " + label)


func _finish() -> void:
	if _failures.is_empty():
		print("WDB GATHERING CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("WDB GATHERING CHECK FAIL: ", failure)
		quit(1)


func _wipe(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if dir.current_is_dir():
			_wipe(root_path.path_join(name))
		else:
			DirAccess.remove_absolute(root_path.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(root_path)

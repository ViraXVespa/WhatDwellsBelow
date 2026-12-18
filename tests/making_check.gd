extends SceneTree

## Making skills check (design/systems/skills.md and the four
## making skill docs — crafting.md, smithing.md, cooking.md,
## alchemy.md; CM-systems-smithing, CM-systems-skills-crafting,
## CM-systems-skills-cooking, CM-systems-skills-alchemy).
## Headless and deterministic: run with
##   godot --headless --script tests/making_check.gd
## Exit code 0 and "WDB MAKING CHECK OK" on success.
##
## Proves the systems against the fixture recipes: the teach
## doors per arrival source (dialogue and drop through teach(),
## Smithing's Analyze-style learning fed by a real forge
## analysis), level-gate refusal and success at the gate, the
## associated-skill gate on a kit, exact consume/produce, the
## full-bag refusal preserving inputs, a crafted kit and a
## smithed tool feeding the gathering loadout lock (the tool's
## Mining gate read from the smithed record's own data),
## Cooking discovery (a known combination discovered and
## produced, a gated discovery learned but unmade, an unknown
## combination's botched meal), Alchemy brewing (charges on
## the instance) and the refill interplay with the inventory's
## equipped-only pickup rule, hub-venue XP, and the recipes
## store's round-trip, golden save, and per-character
## isolation.

const ROOT := "user://wdb_making_check"
const CHAR_ID := "making-delver"
const CHAR2_ID := "making-delver-2"
const GOLDEN_ID := "recipes-golden-delver"

var _failures: Array[String] = []
var _game_data: GameDataService
var _save: SaveService
var _prog: ProgressionService
var _inv: InventoryService
var _making: MakingService
var _gathering: GatheringService


func _init() -> void:
	_wipe(ROOT)
	_game_data = GameDataService.new()
	_expect(_game_data.problems().is_empty(), "game data loads clean")
	var loc := LocService.new()
	_save = SaveService.new(ROOT)
	_save.bind_loc(loc)
	_save.register_core_stores()
	for char_id in [CHAR_ID, CHAR2_ID]:
		_expect(_save.save_store("character", {
			"id": char_id, "name": "Making Delver",
			"starting_configuration": "", "customization": {},
			"created_with_version": "",
		}, char_id), "character record saves")
	_prog = ProgressionService.new()
	_prog.bind(_save, _game_data)
	_expect(_prog.open_character(CHAR_ID), "progression opens")
	_inv = InventoryService.new()
	_inv.bind(_save, _game_data)
	_inv.bind_progression(_prog)
	_inv.register_store()
	_expect(_inv.open_character(CHAR_ID), "inventory opens")
	_making = MakingService.new()
	_making.bind(_save, _game_data)
	_expect(_making.register_store(), "recipes store registers")
	_making.bind_progression(_prog)
	_making.bind_inventory(_inv)
	_expect(_making.open_character(CHAR_ID), "making opens")
	_gathering = GatheringService.new()
	_gathering.bind(_game_data)
	_gathering.bind_progression(_prog)
	_gathering.bind_inventory(_inv)
	_expect(_making.problems().is_empty(), "making binds clean")

	_fixture_data()
	_teach_doors()
	_smithing_and_level_gates()
	_kit_and_tool_cross_service()
	_cooking()
	_alchemy()
	_full_bag_refusal()
	_store_round_trip()
	_golden_save()
	_second_character()

	for service_problems in [_making.problems(), _prog.problems(),
			_inv.problems(), _gathering.problems()]:
		for problem in service_problems:
			if not _is_expected_refusal(str(problem)):
				_failures.append("unexpected problem: %s" % problem)
	_finish()


## The refusals the check provokes on purpose: their texts are
## asserted where they happen; they are not failures.
func _is_expected_refusal(problem: String) -> bool:
	return problem.begins_with("craft refused:") \
			or problem.begins_with("teaching refused:") \
			or problem.begins_with("experiment refused:") \
			or problem.begins_with("brew refused:") \
			or problem.begins_with("loadout refused:")


func _fixture_data() -> void:
	var ids := _making.recipe_ids()
	_expect(ids.size() == 15, "fifteen fixture recipes ship")
	for skill in RecipeRecord.SKILLS:
		var found := false
		for recipe_id in ids:
			if str(_making.recipe(recipe_id)["skill"]) == skill:
				found = true
		_expect(found, "a fixture recipe for %s" % skill)
	# Level arrival at the floor: level-1 recipes are known at
	# once; the level-2 eel stew is not; taught arrivals are not.
	_expect(_making.knows("iron-pickaxe") and _making.knows("herb-broth")
			and _making.knows("ember-draught") and _making.knows("seasoned-plank"),
			"level-1 level-arrival recipes are known from the start")
	_expect(not _making.knows("eel-stew"), "a level-2 recipe is not known at level 1")
	_expect(not _making.knows("camp-breakfast")
			and not _making.knows("prospector-kit")
			and not _making.knows("oak-reinforcement"),
			"taught arrivals start unknown")
	# The record validator refuses a malformed recipe.
	var bad := _making.recipe("iron-pickaxe")
	bad["skill"] = "farming"
	_expect(not RecipeRecord.validate_recipe(bad).is_empty(),
			"the validator refuses a recipe owned by a non-making skill")
	var bad_gate := _making.recipe("iron-pickaxe")
	(bad_gate["output"] as Dictionary).erase("gate_level")
	_expect(not RecipeRecord.validate_recipe(bad_gate).is_empty(),
			"the validator refuses a tool output carrying no gate")


func _teach_doors() -> void:
	# A source that is not the recipe's arrival refuses.
	var wrong := _making.teach("camp-breakfast", "drop")
	_expect(str(wrong.get("status", "")) == "refused"
			and str(wrong.get("reason", "")).contains("arrives by dialogue"),
			"a drop cannot teach a dialogue recipe")
	var leveled := _making.teach("iron-pickaxe", "level")
	_expect(str(leveled.get("status", "")) == "refused",
			"level arrival is derived, never taught")
	var unknown := _making.teach("no-such-recipe", "drop")
	_expect(str(unknown.get("status", "")) == "refused", "an unknown recipe refuses")
	# Dialogue teaches; teaching twice refuses plainly.
	var taught := _making.teach("camp-breakfast", "dialogue")
	_expect(str(taught.get("status", "")) == "taught"
			and _making.knows("camp-breakfast"), "dialogue teaches the breakfast")
	var again := _making.teach("camp-breakfast", "dialogue")
	_expect(str(again.get("status", "")) == "refused"
			and str(again.get("reason", "")).contains("already known"),
			"teaching a known recipe refuses")
	# A dungeon drop teaches the kit recipe.
	var dropped := _making.teach("prospector-kit", "drop")
	_expect(str(dropped.get("status", "")) == "taught"
			and _making.knows("prospector-kit"), "a drop teaches the kit recipe")
	# Analyze-style: the wrong source refuses, and analyzing an
	# unrelated class teaches nothing.
	var wrong_source := _making.teach("oak-reinforcement", "drop")
	_expect(str(wrong_source.get("status", "")) == "refused",
			"an analyze recipe cannot arrive by drop")
	_expect(_making.teach_from_analysis("ember-sword").is_empty(),
			"analyzing an unrelated class teaches nothing")
	# The real seam: analyze an oak shield at the forge; the
	# inventory's analyze event carries its class id, and the
	# door fed by it teaches the recipe naming that class.
	var shield := _inv.receive_authored(
			{"class_id": "oak-shield", "slot": "shield", "type": "shield"},
			GearRecord.KIND_GEAR, "green", 8,
			[{"id": "defense", "value": 12.6}, {"id": "block", "value": 7.3}])
	_expect(not shield.is_empty(), "the fixture shield is received")
	_inv.drain_events()
	var readout := _inv.analyze(str(shield["id"]))
	_expect(not readout.is_empty(), "the shield analyzes")
	var analyzed_class := ""
	for event in _inv.drain_events():
		if str((event as Dictionary).get("event", "")) == GearRecord.EVENT_ITEM_ANALYZED:
			analyzed_class = str((event as Dictionary)["class_id"])
	_expect(analyzed_class == "oak-shield", "the analyze event carries the class")
	var learned := _making.teach_from_analysis(analyzed_class)
	_expect(learned == ["oak-reinforcement"] and _making.knows("oak-reinforcement"),
			"analyzing the shield teaches its Smithing recipe")


func _smithing_and_level_gates() -> void:
	_inv.receive_material("iron-ore", 10)
	_inv.receive_material("oak-wood", 5)
	# The plain craft: inputs consumed exactly, the tool made,
	# Smithing XP paid permanently at the hub venue.
	var ore_before := _inv.material_count("iron-ore")
	var wood_before := _inv.material_count("oak-wood")
	var xp_before := _prog.permanent_xp("smithing")
	var hatchet := _making.craft("iron-hatchet")
	_expect(str(hatchet.get("status", "")) == "crafted", "the hatchet is smithed")
	_expect(_inv.material_count("iron-ore") == ore_before - 2
			and _inv.material_count("oak-wood") == wood_before - 1,
			"the hatchet consumed exactly its inputs")
	_expect(is_equal_approx(float(hatchet.get("xp_applied", -1.0)), 30.0)
			and is_equal_approx(_prog.permanent_xp("smithing") - xp_before, 30.0)
			and is_equal_approx(_prog.pending_xp("smithing"), 0.0),
			"Smithing XP lands permanently at the hub venue")
	var tool := _making.tool_record("iron-hatchet")
	_expect(str(tool.get("tool_family", "")) == "hatchet"
			and str(tool.get("skill", "")) == "woodcutting"
			and int(tool.get("gate_level", -1)) == 1,
			"the smithed hatchet is a tool record with its gate as data")
	# A duplicate make refuses; a missing-input craft refuses
	# and consumes nothing.
	var duplicate := _making.craft("iron-hatchet")
	_expect(str(duplicate.get("status", "")) == "refused"
			and str(duplicate.get("reason", "")).contains("already made"),
			"making a second hatchet refuses")
	# The level gate: the reinforcement takes Smithing 3.
	var gated := _making.craft("pickaxe-reinforcement")
	_expect(str(gated.get("status", "")) == "refused"
			and str(gated.get("reason", "")).contains("Smithing 3"),
			"the Smithing 3 recipe refuses at Smithing 1")
	_prog.grant("smithing", 1000.0, ProgressionService.VENUE_HUB)
	_expect(_prog.permanent_level("smithing") >= 3, "grants raise Smithing past the gate")
	var ore_at_gate := _inv.material_count("iron-ore")
	var made := _making.craft("pickaxe-reinforcement")
	_expect(str(made.get("status", "")) == "crafted"
			and _inv.material_count("iron-ore") == ore_at_gate - 2
			and not _making.owned_item("pickaxe-reinforcement").is_empty(),
			"at the gate level the reinforcement is smithed")
	# Missing inputs refuse without consuming what IS held.
	var short := _making.craft("oak-reinforcement")
	_expect(str(short.get("status", "")) == "crafted",
			"the analyze-taught fitting smiths (its inputs are held)")
	_expect(_inv.consume_material("iron-ore", _inv.material_count("iron-ore")),
			"the remaining ore is spent down for the shortage test")
	var empty_handed := _making.craft("iron-pickaxe")
	_expect(str(empty_handed.get("status", "")) == "refused"
			and str(empty_handed.get("reason", "")).contains("needs 3 iron-ore"),
			"a craft short of inputs refuses, naming the shortage")


func _kit_and_tool_cross_service() -> void:
	# The pickaxe: smithed here, its record carries Mining 2.
	_inv.receive_material("iron-ore", 3)
	var pick := _making.craft("iron-pickaxe")
	_expect(str(pick.get("status", "")) == "crafted", "the pickaxe is smithed")
	var record := _making.tool_record("iron-pickaxe")
	_expect(GatheringService.validate_tool(record).is_empty(),
			"the smithed tool record passes the gathering validator as-is")
	_expect(int(record.get("gate_level", 0)) == 2,
			"the pickaxe carries its Mining gate as data")
	# At Mining 1 the gathering lock refuses the smithed tool,
	# and the kit's own craft refuses on the same gate.
	_expect(_prog.permanent_level("mining") == 1, "mining still stands at 1")
	var lock_refused := _gathering.lock_loadout(record, "prospector-kit")
	_expect(str(lock_refused.get("status", "")) == "refused"
			and str(lock_refused.get("reason", "")).contains("Mining 2"),
			"the loadout lock refuses the smithed pickaxe below its gate")
	var wood_before := _inv.material_count("oak-wood")
	_inv.receive_material("oak-wood", 2)
	_inv.receive_material("root", 1)
	var kit_refused := _making.craft("prospector-kit")
	_expect(str(kit_refused.get("status", "")) == "refused"
			and str(kit_refused.get("reason", "")).contains("Mining 2")
			and _inv.material_count("oak-wood") == wood_before + 2,
			"the kit craft refuses on its Mining gate, inputs untouched")
	# Earn to the gate; both doors open.
	_prog.grant("mining", 100.0, ProgressionService.VENUE_HUB)
	_expect(_prog.permanent_level("mining") == 2, "mining reaches the gate")
	var kit := _making.craft("prospector-kit")
	_expect(str(kit.get("status", "")) == "crafted"
			and str(_making.owned_item("prospector-kit").get("kind", "")) == "kit",
			"at the gate the kit is crafted")
	var locked := _gathering.lock_loadout(
			record, str(_making.owned_item("prospector-kit")["class_id"]))
	_expect(str(locked.get("status", "")) == "locked",
			"the crafted kit and smithed tool lock the gathering loadout")


func _cooking() -> void:
	_inv.receive_material("dace", 3)
	_inv.receive_material("root", 1)
	# Discovery: the exact combination teaches and produces.
	var xp_before := _prog.permanent_xp("cooking")
	var first := _making.attempt_combination(["dace"])
	_expect(str(first.get("status", "")) == "crafted"
			and bool(first.get("discovered", false))
			and _making.knows("grilled-dace")
			and _inv.food_count("grilled-dace") == 1
			and _inv.material_count("dace") == 2,
			"the first experiment discovers and produces the grilled dace")
	_expect(is_equal_approx(_prog.permanent_xp("cooking") - xp_before, 20.0),
			"discovery pays its Cooking XP at the hub venue")
	# The known combination through the same door is a craft.
	var second := _making.attempt_combination(["dace"])
	_expect(str(second.get("status", "")) == "crafted"
			and not bool(second.get("discovered", true))
			and _inv.food_count("grilled-dace") == 2,
			"a known combination simply cooks")
	# A gated discovery is learned but unmade, inputs intact.
	_inv.receive_material("silver-eel", 1)
	_inv.receive_material("wild-herb", 1)
	var gated := _making.attempt_combination(["silver-eel", "wild-herb"])
	_expect(str(gated.get("status", "")) == "refused"
			and bool(gated.get("discovered", false))
			and _making.knows("eel-stew")
			and str(gated.get("reason", "")).contains("Cooking 2")
			and _inv.material_count("silver-eel") == 1,
			"the eel stew is discovered at Cooking 1 but takes Cooking 2")
	_prog.grant("cooking", 100.0, ProgressionService.VENUE_HUB)
	var stew := _making.craft("eel-stew")
	_expect(str(stew.get("status", "")) == "crafted"
			and _inv.food_count("eel-stew") == 1
			and _inv.material_count("silver-eel") == 0
			and _inv.material_count("wild-herb") == 0,
			"at Cooking 2 the discovered stew cooks through the craft door")
	# The dialogue-taught recipe cooks exactly.
	var breakfast := _making.craft("camp-breakfast")
	_expect(str(breakfast.get("status", "")) == "crafted"
			and _inv.food_count("camp-breakfast") == 1
			and _inv.material_count("dace") == 0
			and _inv.material_count("root") == 0,
			"the taught breakfast consumes and produces exactly")
	# The error half: an unmatched combination consumes its
	# ingredients and produces the botched meal.
	_inv.receive_material("rough-garnet", 1)
	var failed := _making.attempt_combination(["rough-garnet"])
	_expect(str(failed.get("status", "")) == "failed"
			and str(failed.get("produced", "")) == "botched-meal"
			and _inv.material_count("rough-garnet") == 0
			and _inv.food_count("botched-meal") == 1,
			"an unknown combination botches, costing its ingredients")
	# An experiment with unheld ingredients refuses clean.
	var unheld := _making.attempt_combination(["moonpetal-herb"])
	_expect(str(unheld.get("status", "")) == "refused"
			and _inv.food_count("botched-meal") == 1,
			"an experiment without its ingredients refuses, botching nothing")


func _alchemy() -> void:
	# Brewing lands a fully charged potion instance in the bag.
	_inv.receive_material("wild-herb", 6)
	_inv.receive_material("root", 2)
	var brewed := _making.craft("ember-draught")
	_expect(str(brewed.get("status", "")) == "crafted", "the draught brews")
	var draught := _find_potion("ember-draught")
	_expect(not draught.is_empty() and int(draught["charges"]) == 3
			and int(draught["charge_cap"]) == 3
			and str(draught["location"]) == GearRecord.LOC_BAG,
			"the brewed potion arrives fully charged, in the bag")
	# Spend it down; the pickup door tops up the EQUIPPED kind.
	_expect(_inv.equip_potion(str(draught["id"])), "the draught equips")
	_inv.use_potion()
	_inv.use_potion()
	_expect(int(_inv.equipped_potion()["charges"]) == 1, "uses spend charges")
	_expect(_inv.recharge_pickup() == 2
			and int(_inv.equipped_potion()["charges"]) == 3,
			"a recharge pickup tops the equipped potion to its cap")
	_inv.use_potion()
	_inv.use_potion()
	_inv.use_potion()
	_expect(int(_inv.equipped_potion()["charges"]) == 0, "the draught is spent")
	# The refill brew is level-gated, then refills by charges.
	var gated := _making.craft("ember-draught-refill")
	_expect(str(gated.get("status", "")) == "refused"
			and str(gated.get("reason", "")).contains("Alchemy 2"),
			"the refill brew refuses at Alchemy 1")
	_prog.grant("alchemy", 100.0, ProgressionService.VENUE_HUB)
	var refilled := _making.craft("ember-draught-refill")
	_expect(str(refilled.get("status", "")) == "crafted"
			and int((refilled["output"] as Dictionary)["charges_added"]) == 3
			and int(_inv.equipped_potion()["charges"]) == 3,
			"the refill brew restores the spent draught to its cap")
	# The interplay: a pickup never touches a benched kind; a
	# refill brew fills equipped first, then the benched kind.
	_making.craft("ember-draught")
	var benched := _find_potion("ember-draught", str(draught["id"]))
	_expect(not benched.is_empty(), "a second draught brews")
	_expect(_inv.equip_potion(str(benched["id"])), "the second draught equips")
	_inv.use_potion()
	_expect(_inv.equip_potion(str(draught["id"])), "the first draught re-equips")
	_expect(_inv.recharge_pickup() == 0
			and int(_inv.instance(str(benched["id"]))["charges"]) == 2,
			"a pickup adds nothing to a full equipped kind and never touches the benched one")
	var topped := _making.craft("ember-draught-refill")
	_expect(str(topped.get("status", "")) == "crafted"
			and int((topped["output"] as Dictionary)["charges_added"]) == 1
			and int(_inv.instance(str(benched["id"]))["charges"]) == 3,
			"the refill brew reaches the benched kind the pickup cannot")


func _full_bag_refusal() -> void:
	# The plank's inputs are already held (their stack takes
	# its tile); the bag is then filled to capacity with
	# one-off stacks.
	var wood_before := _inv.material_count("oak-wood")
	_expect(wood_before >= 2, "the plank's oak is held before the fill")
	var fill := 0
	while not _inv.bag_is_full():
		fill += 1
		_inv.receive_material("fill-%02d" % fill, 1)
	_expect(_inv.bag_is_full(), "the bag is filled to capacity")
	var refused := _making.craft("seasoned-plank")
	_expect(str(refused.get("status", "")) == "refused"
			and str(refused.get("reason", "")).contains("bag is full")
			and _inv.material_count("oak-wood") == wood_before
			and _inv.material_count("seasoned-plank") == 0,
			"a full bag refuses the craft and every input stays")
	_expect(_inv.consume_material("fill-01", 1), "one filler stack is consumed")
	var crafted := _making.craft("seasoned-plank")
	_expect(str(crafted.get("status", "")) == "crafted"
			and _inv.material_count("seasoned-plank") == 1
			and _inv.material_count("oak-wood") == wood_before - 2,
			"with a tile free the plank crafts exactly")


func _store_round_trip() -> void:
	var taught_before := _making.taught().size()
	var owned_before := _making.owned_items().size()
	_expect(_making.close_character(), "the recipes close")
	_expect(_making.open_character(CHAR_ID), "the recipes reopen")
	_expect(_making.taught().size() == taught_before
			and _making.owned_items().size() == owned_before,
			"taught recipes and made things round-trip exactly")
	_expect(_making.knows("camp-breakfast") and _making.knows("grilled-dace")
			and _making.knows("eel-stew") and _making.knows("prospector-kit")
			and _making.knows("oak-reinforcement"),
			"every arrival's learning survives the round-trip")
	_expect(not _making.tool_record("iron-pickaxe").is_empty()
			and not _making.owned_item("prospector-kit").is_empty(),
			"the made tool and kit survive the round-trip")


func _golden_save() -> void:
	# The golden recipes save: its data, written as the golden
	# character's store, loads under the service's own
	# validator and reads back exactly — the sweep's proof that
	# the committed fixture still validates against the live
	# store shape (the Python suite pins its envelope and
	# checksum; this is the migrate-and-validate path).
	var text := FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/recipes/v1.json")
	var envelope: Dictionary = JSON.parse_string(text)
	_expect(str(envelope.get("store", "")) == "recipes",
			"the golden envelope names the recipes store")
	_expect(_save.save_store("recipes", envelope["data"], GOLDEN_ID),
			"the golden data saves as a store")
	_expect(_making.close_character(), "the first character's recipes close")
	_expect(_making.open_character(GOLDEN_ID), "the golden character's recipes open")
	_expect(_making.taught() == (envelope["data"] as Dictionary)["known"],
			"the golden taught set reads back exactly under the service")
	_expect(_making.knows("camp-breakfast") and _making.knows("grilled-dace")
			and _making.knows("prospector-kit"),
			"the golden character knows the golden taught set")
	var tool := _making.owned_item("iron-pickaxe")
	_expect(str(tool.get("kind", "")) == "tool"
			and str(tool.get("skill", "")) == "mining"
			and str(tool.get("tool_family", "")) == "pickaxe"
			and int(tool.get("gate_level", -1)) == 2,
			"the golden tool record reads back exactly")
	_expect(GatheringService.validate_tool(
			_making.tool_record("iron-pickaxe")).is_empty(),
			"the golden tool record passes the gathering validator")
	_expect(str(_making.owned_item("prospector-kit").get("kind", "")) == "kit",
			"the golden kit record reads back")
	_expect(_making.close_character(), "the golden character's recipes close")
	_expect(_making.open_character(CHAR_ID), "the first character's recipes reopen")


func _second_character() -> void:
	# Per-character isolation: a fresh character knows only
	# what their own levels derive, owns nothing made, and the
	# refill brew refuses plainly with no potion held.
	_prog.close_character()
	_expect(_making.close_character() and _inv.close_character(),
			"the first character closes out")
	_expect(_prog.open_character(CHAR2_ID) and _inv.open_character(CHAR2_ID)
			and _making.open_character(CHAR2_ID), "the second character opens")
	_expect(not _making.knows("camp-breakfast")
			and _making.owned_items().is_empty()
			and _making.taught().is_empty(),
			"the second character starts with none of the first's learning")
	_prog.grant("alchemy", 100.0, ProgressionService.VENUE_HUB)
	_inv.receive_material("wild-herb", 1)
	var refused := _making.craft("ember-draught-refill")
	_expect(str(refused.get("status", "")) == "refused"
			and str(refused.get("reason", "")).contains("no ember-draught is held"),
			"a refill with no potion held refuses plainly")


## A held potion instance of a kind (a copy), optionally
## skipping one instance id; {} when none matches.
func _find_potion(class_id: String, skip_id: String = "") -> Dictionary:
	for piece in _inv.instances():
		var held: Dictionary = piece
		if str(held["kind"]) == GearRecord.KIND_POTION \
				and str(held["class_id"]) == class_id \
				and str(held["id"]) != skip_id:
			return held
	return {}


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("MAKING CHECK FAIL: " + label)


func _finish() -> void:
	if _failures.is_empty():
		print("WDB MAKING CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("WDB MAKING CHECK FAIL: ", failure)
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

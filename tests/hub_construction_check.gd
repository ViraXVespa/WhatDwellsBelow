extends SceneTree

## Hub construction + guild upgrades check (design/world/
## hub.md, CM-world-hub; design/systems/economy.md). Headless and
## deterministic: run with
##   godot --headless --script tests/hub_construction_check.gd
## Exit code 0 and "WDB HUB CHECK OK" on success.
##
## Proves the systems against the fixture tables: the guild
## track standing on its own (Soulshard awards and their
## refusals, the purchase chain, insufficient balance, an
## already-owned refusal — all with nothing built, because
## construction does not gate the guild); the milestone
## gates (deepest floor, and the out-levelling edge — floor
## 5 reached is not floor 5 out-levelled); the prerequisite
## chains; the tier's upgrade-before-new ordering rule,
## including its nuance (an upgrade that cannot be built yet
## does not block new construction); all-or-nothing costs;
## the effects landing through the inventory's upgrade door
## (bag capacity, forge holds and lanes); the unlock flag;
## the golden save loading under the service's own
## validator; the store round-trip; and per-character
## isolation.

const ROOT := "user://wdb_hub_check"
const CHAR_ID := "hub-delver"
const CHAR2_ID := "hub-delver-2"
const GOLDEN_ID := "hub-golden-delver"

var _failures: Array[String] = []
var _game_data: GameDataService
var _save: SaveService
var _prog: ProgressionService
var _inv: InventoryService
var _hub: HubService


func _init() -> void:
	_wipe(ROOT)
	_game_data = GameDataService.new()
	_expect(_game_data.problems().is_empty(), "game data loads clean")
	var loc := LocService.new()
	_save = SaveService.new(ROOT)
	_save.bind_loc(loc)
	_save.register_core_stores()
	for char_id in [CHAR_ID, CHAR2_ID, GOLDEN_ID]:
		_expect(_save.save_store("character", {
			"id": char_id, "name": "Hub Delver",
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
	_hub = HubService.new()
	_hub.bind(_save, _game_data)
	_expect(_hub.register_store(), "hub store registers")
	_hub.bind_progression(_prog)
	_hub.bind_inventory(_inv)
	_expect(_hub.open_character(CHAR_ID), "hub opens")
	_expect(_hub.problems().is_empty(), "hub binds clean")

	_fixture_data()
	_guild_track_stands_alone()
	_construction_gates()
	_construction_builds()
	_round_trip_and_golden()
	_second_character()

	for service_problems in [_hub.problems(), _prog.problems(),
			_inv.problems()]:
		for problem in service_problems:
			if not _is_expected_refusal(str(problem)):
				_failures.append("unexpected problem: %s" % problem)
	_finish()


## The refusals the check provokes on purpose: their texts
## are asserted where they happen; they are not failures.
func _is_expected_refusal(problem: String) -> bool:
	return problem.begins_with("build refused:") \
			or problem.begins_with("purchase refused:") \
			or problem.begins_with("award refused:")


func _fixture_data() -> void:
	_expect(_hub.construction_ids() == ["forge-works-1", "guild-hall-1",
			"forge-works-2", "guild-storehouse-1", "farming-plots-1"],
			"five fixture construction entries ship, in table order")
	_expect(_hub.guild_upgrade_ids() == ["guild-delvers-pack",
			"guild-lock-relief", "guild-master-ledger"],
			"three fixture guild upgrades ship")
	# The record validators refuse malformed entries.
	var bad_kind := _hub.construction_entry("forge-works-1")
	bad_kind["milestone"] = {"kind": "gate_master", "floor": 0,
		"biome": "", "final_floor": 0}
	_expect(not HubRecord.validate_construction(bad_kind).is_empty(),
			"the validator refuses an unknown milestone kind")
	var mixed := _hub.construction_entry("forge-works-1")
	mixed["milestone"] = {"kind": "deepest_floor", "floor": 3,
		"biome": "biome-1", "final_floor": 5}
	_expect(not HubRecord.validate_construction(mixed).is_empty(),
			"the validator refuses a deepest_floor milestone carrying biome fields")
	var both := _hub.construction_entry("farming-plots-1")
	both["effects"] = [{"kind": "unlock", "flag": "farming-area",
		"upgrade": "extra-hold"}]
	_expect(not HubRecord.validate_construction(both).is_empty(),
			"the validator refuses an effect carrying both its fields")
	var selfish := _hub.construction_entry("forge-works-1")
	selfish["requires"] = "forge-works-1"
	_expect(not HubRecord.validate_construction(selfish).is_empty(),
			"the validator refuses an entry requiring itself")
	var free := _hub.guild_upgrade_entry("guild-delvers-pack")
	free["soulshard_cost"] = 0
	_expect(not HubRecord.validate_guild_upgrade(free).is_empty(),
			"the validator refuses a guild upgrade priced at nothing")


func _guild_track_stands_alone() -> void:
	# Nothing is built and the descent stands at floor 1:
	# the guild track runs anyway (its own track, hub.md).
	_expect(_hub.built().is_empty() and _hub.soulshard_balance() == 0,
			"the guild track starts empty, with nothing built")
	var no_award := _hub.award_soulshards(0)
	_expect(str(no_award.get("status", "")) == "refused",
			"a zero Soulshard award refuses")
	var broke := _hub.purchase_guild_upgrade("guild-delvers-pack")
	_expect(str(broke.get("status", "")) == "refused"
			and str(broke.get("reason", "")).contains("holds 0"),
			"a purchase with no Soulshards refuses, naming the balance")
	var awarded := _hub.award_soulshards(100, "check")
	_expect(str(awarded.get("status", "")) == "awarded"
			and _hub.soulshard_balance() == 100,
			"the award lands in the balance")
	var chained := _hub.purchase_guild_upgrade("guild-master-ledger")
	_expect(str(chained.get("status", "")) == "refused"
			and str(chained.get("reason", "")).contains("comes after"),
			"the ledger refuses before its prerequisite is the guild's")
	var pack := _hub.purchase_guild_upgrade("guild-delvers-pack")
	_expect(str(pack.get("status", "")) == "purchased"
			and _hub.soulshard_balance() == 70
			and _inv.bag_capacity() == 40,
			"the delvers pack buys for 30 and its bag step lands (+12)")
	var again := _hub.purchase_guild_upgrade("guild-delvers-pack")
	_expect(str(again.get("status", "")) == "refused"
			and str(again.get("reason", "")).contains("already the guild's"),
			"buying an owned upgrade refuses")
	var relief := _hub.purchase_guild_upgrade("guild-lock-relief")
	_expect(str(relief.get("status", "")) == "purchased"
			and _hub.soulshard_balance() == 25,
			"the lock relief buys for 45")
	var short := _hub.purchase_guild_upgrade("guild-master-ledger")
	_expect(str(short.get("status", "")) == "refused"
			and str(short.get("reason", "")).contains("costs 60"),
			"with its prerequisite owned, the ledger refuses on price alone")
	_hub.award_soulshards(35, "check")
	var ledger := _hub.purchase_guild_upgrade("guild-master-ledger")
	_expect(str(ledger.get("status", "")) == "purchased"
			and _hub.soulshard_balance() == 0
			and _hub.is_unlocked("guild-archives"),
			"the ledger buys at 60 and its unlock flag stands granted")
	var names := _event_names(_hub.drain_events())
	_expect(names.count(HubRecord.EVENT_SOULSHARDS_AWARDED) == 2
			and names.count(HubRecord.EVENT_GUILD_UPGRADE_PURCHASED) == 3,
			"the track's events rode the outbox (2 awards, 3 purchases)")


func _construction_gates() -> void:
	_expect(_hub.buildable() == ["forge-works-1", "guild-hall-1"],
			"at the camp, only the first tier's entries are buildable")
	var gated := _hub.build("forge-works-2")
	_expect(str(gated.get("status", "")) == "refused"
			and str(gated.get("reason", "")).contains("out-levelling"),
			"the second forge tier refuses on its Gate Master milestone")
	var deep := _hub.build("guild-storehouse-1")
	_expect(str(deep.get("status", "")) == "refused"
			and str(deep.get("reason", "")).contains("reaching floor 6"),
			"the storehouse refuses on its floor milestone")
	var unknown := _hub.build("no-such-works")
	_expect(str(unknown.get("status", "")) == "refused",
			"an unknown construction refuses")
	# The out-levelling edge: standing ON a biome's final
	# floor is not standing PAST it — its Gate Master has
	# not fallen until the delver is deeper.
	_prog.note_floor_reached(5)
	var edge := _hub.build("forge-works-2")
	_expect(str(edge.get("status", "")) == "refused"
			and str(edge.get("reason", "")).contains("out-levelling"),
			"floor 5 reached is not biome-1 out-levelled")
	_prog.note_floor_reached(6)
	_expect(_hub.buildable() == ["forge-works-1", "guild-hall-1",
			"farming-plots-1"],
			"past the biome, the plots stand buildable: no tier-2 upgrade can be built yet, so none blocks them")
	var chain := _hub.build_check("forge-works-2")
	_expect(str(chain.get("status", "")) == "refused"
			and str(chain.get("reason", "")).contains("comes after 'forge-works-1'"),
			"the second forge tier refuses on its unbuilt prerequisite")
	# Stage the plots' costs so the check prices them whole.
	_inv.receive_material("oak-wood", 4)
	_inv.receive_material("root", 6)
	var plots := _hub.build_check("farming-plots-1")
	_expect(str(plots.get("status", "")) == "buildable",
			"the plots price as buildable before any tier-2 upgrade can be built")


func _construction_builds() -> void:
	_inv.receive_material("oak-wood", 26)
	_inv.receive_material("iron-ore", 30)
	_inv.receive_material("root", 24)
	# All-or-nothing: drain the iron below the forge's price;
	# the refusal leaves the oak (the first cost row) untouched.
	_expect(_inv.consume_material("iron-ore", 27), "the iron is spent down")
	var holds_before := _inv.holds_cap()
	var short := _hub.build("forge-works-1")
	_expect(str(short.get("status", "")) == "refused"
			and str(short.get("reason", "")).contains("needs 4 iron-ore")
			and _inv.material_count("oak-wood") == 30,
			"a build short of iron refuses and consumes nothing")
	_inv.receive_material("iron-ore", 1)
	var forge1 := _hub.build("forge-works-1")
	_expect(str(forge1.get("status", "")) == "built"
			and _inv.material_count("oak-wood") == 24
			and _inv.material_count("iron-ore") == 0
			and _hub.unit_stage("forge") == 1
			and _inv.holds_cap() == holds_before + 1,
			"the forge upgrade builds exactly, and its extra hold lands")
	var twice := _hub.build("forge-works-1")
	_expect(str(twice.get("status", "")) == "refused"
			and str(twice.get("reason", "")).contains("already built"),
			"building a built entry refuses")
	var hall := _hub.build("guild-hall-1")
	_expect(str(hall.get("status", "")) == "built"
			and _inv.material_count("oak-wood") == 16
			and _inv.bag_capacity() == 60,
			"the guild hall builds, and its chest harness lands (+20)")
	_expect(_hub.buildable() == ["forge-works-2", "guild-storehouse-1"],
			"with the camp tier built, the gated tier's upgrades stand buildable — and the plots wait behind them")
	# The ordering rule: the plots refuse while a buildable
	# upgrade in their tier stands unbuilt, naming it.
	var blocked := _hub.build("farming-plots-1")
	_expect(str(blocked.get("status", "")) == "refused"
			and str(blocked.get("reason", "")).contains("forge-works-2")
			and str(blocked.get("reason", "")).contains("upgraded before new construction"),
			"the plots refuse behind the tier's first buildable upgrade")
	_inv.receive_material("iron-ore", 20)
	var forge2 := _hub.build("forge-works-2")
	_expect(str(forge2.get("status", "")) == "built"
			and _inv.material_count("iron-ore") == 12
			and _inv.material_count("root") == 26
			and _inv.forge_lanes() == 2,
			"the second forge tier builds, and its second queue lands")
	var still_blocked := _hub.build("farming-plots-1")
	_expect(str(still_blocked.get("status", "")) == "refused"
			and str(still_blocked.get("reason", "")).contains("guild-storehouse-1"),
			"the plots refuse behind the tier's remaining upgrade")
	var storehouse := _hub.build("guild-storehouse-1")
	_expect(str(storehouse.get("status", "")) == "built"
			and _inv.bag_capacity() == 66,
			"the storehouse builds, and its satchel lands (+6)")
	var plots := _hub.build("farming-plots-1")
	_expect(str(plots.get("status", "")) == "built"
			and _inv.material_count("oak-wood") == 6
			and _inv.material_count("root") == 20
			and _hub.is_unlocked("farming-area")
			and _hub.unit_stage("farming-area") == 1,
			"with the tier upgraded, the new construction builds and its flag stands granted")
	_expect(_hub.buildable().is_empty(), "the fixture table stands fully built")
	var names := _event_names(_hub.drain_events())
	_expect(names == [HubRecord.EVENT_CONSTRUCTION_BUILT,
			HubRecord.EVENT_CONSTRUCTION_BUILT,
			HubRecord.EVENT_CONSTRUCTION_BUILT,
			HubRecord.EVENT_CONSTRUCTION_BUILT,
			HubRecord.EVENT_CONSTRUCTION_BUILT],
			"five builds rode the outbox in order")


func _round_trip_and_golden() -> void:
	var built_before := _hub.built()
	var owned_before := _hub.owned_guild_upgrades()
	_expect(_hub.close_character(), "the hub state closes")
	_expect(_hub.open_character(CHAR_ID), "the hub state reopens")
	_expect(_hub.built() == built_before
			and _hub.owned_guild_upgrades() == owned_before
			and _hub.soulshard_balance() == 0,
			"built state, guild track, and balance round-trip exactly")
	# The golden save: its data, written as the golden
	# character's store, loads under the service's own
	# validator and reads back exactly.
	var text := FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/hub/v1.json")
	var envelope: Dictionary = JSON.parse_string(text)
	_expect(str(envelope.get("store", "")) == "hub",
			"the golden envelope names the hub store")
	_expect(_save.save_store("hub", envelope["data"], GOLDEN_ID),
			"the golden data saves as a store")
	_expect(_hub.close_character(), "the first character's hub closes")
	_expect(_hub.open_character(GOLDEN_ID), "the golden character's hub opens")
	_expect(_hub.built() == ["forge-works-1", "guild-hall-1"]
			and _hub.owned_guild_upgrades() == ["guild-delvers-pack"]
			and _hub.soulshard_balance() == 35
			and _hub.unit_stage("forge") == 1,
			"the golden save reads back exactly under the service")


func _second_character() -> void:
	# Per-character isolation: a fresh character's Vylenheim
	# is a camp, their guild is unpurchased, their balance is
	# empty — and their bag stands at its base capacity,
	# untouched by the first character's applied upgrades.
	_prog.close_character()
	_expect(_hub.close_character() and _inv.close_character(),
			"the golden character closes out")
	_expect(_prog.open_character(CHAR2_ID) and _inv.open_character(CHAR2_ID)
			and _hub.open_character(CHAR2_ID), "the second character opens")
	_expect(_hub.built().is_empty() and _hub.owned_guild_upgrades().is_empty()
			and _hub.soulshard_balance() == 0
			and _hub.unit_stage("forge") == 0
			and not _hub.is_unlocked("farming-area"),
			"the second character starts with none of the first's growth")
	_expect(_inv.bag_capacity() == 28,
			"the second character's bag stands at base capacity")
	_expect(_hub.buildable() == ["forge-works-1", "guild-hall-1"],
			"the second character's tiers start at the camp")


## The names of the events in a drained outbox, in order.
func _event_names(events: Array) -> Array[String]:
	var names: Array[String] = []
	for event in events:
		names.append(str((event as Dictionary).get("event", "")))
	return names


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("HUB CHECK FAIL: " + label)


func _finish() -> void:
	if _failures.is_empty():
		print("WDB HUB CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("WDB HUB CHECK FAIL: ", failure)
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

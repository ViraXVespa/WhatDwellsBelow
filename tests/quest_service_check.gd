extends SceneTree

## Behavioural check for the quest system (design/systems/
## quests.md, CM-systems-quests).
##
## The Python suite (tests/test_quest_system.py) guards the code
## and data shapes structurally; this script proves the behaviour:
## the domain store's round-trip of the offered/pinned/active
## unit, the board discipline (pinning, abandon-before-delve
## restore, re-roll only after a delve, the active cap as a rule
## over an N-active structure), progress-by-notification with
## completion on the note, the spawn-lock lifecycle including
## restore-on-load, single-delve progress reset, the story
## channel, and the generator over synthetic tuning (registry
## discipline, depth-scaled needs, fetch placement inside reach,
## the boss-target filter, the guardian gate).
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/quest_service_check.gd
##
## Prints "WDB QUEST CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All saves happen
## under user://quest_check/ — player saves are never touched.

var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService


func _init() -> void:
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_store_round_trip()
	_golden_save()
	_board_discipline()
	_progress_by_notification()
	_spawn_lock_lifecycle()
	_single_delve_and_story()
	_generator_over_synthetic_tuning()
	if _failures.is_empty():
		print("WDB QUEST CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


## A save service + quest service pair over a fresh root. The
## quest service binds the REAL game data (the shipped tuning:
## empty pools), so service-level rolls honestly produce an
## empty board; record-level behaviour is driven by writing
## units through the save service directly, the way a loaded
## save would present them.
func _services(root: String) -> Array:
	_wipe(root)
	var save := SaveService.new(root)
	save.bind_loc(_loc)
	save.register_core_stores()
	var quests := QuestService.new()
	quests.bind(save, _game_data, _loc)
	quests.register_store()
	return [save, quests]


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


## A valid quest record with the given bones; tests dress it.
func _record(id: String, kind: String, event: String, target: String,
		need: int = 1) -> Dictionary:
	return {
		"id": id, "kind": kind, "source": "board", "event": event,
		"target_subject": target, "target_name": "", "need": need,
		"have": 0, "floor": 0,
		"where": {"biome": "ashen-reach", "floor_min": 1, "floor_max": 5},
		"progress_mode": "persistent",
		"reward": {"gold": 25},
		"title_key": "quest.title.cull",
		"title_args": {"target": target, "count": need},
		"spawn_lock": false,
	}


func _unit(offers: Array, pinned: Array, active: Array,
		delved: bool = false, lock: String = "") -> Dictionary:
	return {"offered": offers, "pinned": pinned, "active": active,
		"delved": delved, "spawn_lock": lock}


# --- The store -------------------------------------------------------

func _store_round_trip() -> void:
	var pair := _services("user://quest_check/round_trip")
	var save: SaveService = pair[0]
	var quests: QuestService = pair[1]
	_expect(quests.open_character("delver-one"), "round trip: open failed")
	_expect(quests.populate_board({"deepest_floor": 10, "outlevelled_biomes": []}),
			"round trip: first populate did not roll")
	_expect(quests.offered().is_empty(),
			"round trip: shipped pools are empty, so the board must be")
	# A unit written through the save service (as a loaded save
	# would present it) round-trips through the quest service
	# exactly: offered + pinned + active as ONE unit.
	var offers := [_record("q-a", "cull", "enemy_killed", "ember-slime", 5),
			_record("q-b", "fetch", "item_retrieved", "guild-cache")]
	var active := [_record("q-c", "extract", "resource_extracted", "iron-ore", 8)]
	active[0]["have"] = 3
	var unit := _unit(offers, offers.duplicate(true), active)
	_expect(save.save_store("quests", unit, "delver-one"),
			"round trip: writing the unit was refused")
	# A cold reopen: a fresh service pair over the same root, so
	# what comes back is what the file holds, not cached state.
	var save2 := SaveService.new("user://quest_check/round_trip")
	save2.bind_loc(_loc)
	save2.register_core_stores()
	var quests2 := QuestService.new()
	quests2.bind(save2, _game_data, _loc)
	quests2.register_store()
	quests = quests2
	_expect(quests.open_character("delver-one"), "round trip: reopen failed")
	_expect(quests.offered().size() == 2, "round trip: offers changed")
	_expect(quests.pinned().size() == 2, "round trip: pinned set changed")
	_expect(quests.active_count() == 1, "round trip: active list changed")
	_expect(int(quests.active_quests()[0]["have"]) == 3,
			"round trip: progress changed")
	_expect(quests.problems().is_empty(),
			"round trip: unexpected problems %s" % str(quests.problems()))


## The golden quests save (tests/fixtures/saves/golden/quests/
## v1.json) loads clean through the real discipline — envelope,
## checksum, validator — and presents its unit exactly: a board
## mid-commitment, the vanquish active, the lock held.
func _golden_save() -> void:
	var root := "user://quest_check/golden"
	_wipe(root)
	var target := root.path_join("characters/golden-delver")
	DirAccess.make_dir_recursive_absolute(target)
	var out := FileAccess.open(target.path_join("quests.json"), FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/quests/v1.json"))
	out.close()
	var save := SaveService.new(root)
	save.bind_loc(_loc)
	save.register_core_stores()
	var quests := QuestService.new()
	quests.bind(save, _game_data, _loc)
	quests.register_store()
	_expect(quests.open_character("golden-delver"), "golden: the golden save did not open")
	_expect(quests.offered().size() == 2 and quests.pinned().size() == 3,
			"golden: the golden board did not present exactly")
	_expect(quests.active_count() == 1 and quests.delved(),
			"golden: the golden unit's active/delved state is wrong")
	_expect(quests.locked_named_subject() == "gratash-the-named",
			"golden: the golden lock was not restored")
	_expect(quests.problems().is_empty(),
			"golden: unexpected problems %s" % str(quests.problems()))


# --- The board discipline ----------------------------------------------

func _board_discipline() -> void:
	var pair := _services("user://quest_check/board")
	var save: SaveService = pair[0]
	var quests: QuestService = pair[1]
	var offers := [_record("q-a", "cull", "enemy_killed", "ember-slime", 5),
			_record("q-b", "fetch", "item_retrieved", "guild-cache"),
			_record("q-c", "extract", "resource_extracted", "iron-ore", 8)]
	_expect(save.save_store("quests", _unit(offers, [], []), "delver-two"),
			"board: seeding the unit was refused")
	_expect(quests.open_character("delver-two"), "board: open failed")
	# No re-roll on demand: with offers standing and no delve,
	# populate is a refusal, and the posters are untouched.
	_expect(not quests.populate_board({"deepest_floor": 10, "outlevelled_biomes": []}),
			"board: populate re-rolled without a delve")
	_expect(quests.offered().size() == 3, "board: offers moved without a delve")
	# Accept: the set is pinned, the delved clock resets, the
	# poster leaves the board, and the cap (one at ship) refuses
	# a second acceptance — as a rule, over a list that would
	# structurally hold more.
	var accepted := quests.accept_offer(0)
	_expect(str(accepted.get("id", "")) == "q-a", "board: accept took the wrong poster")
	_expect(quests.pinned().size() == 3, "board: acceptance did not pin the set")
	_expect(quests.offered().size() == 2, "board: accepted poster stayed on the board")
	_expect(quests.accept_offer(0).is_empty(),
			"board: a second acceptance beat the active cap")
	# Abandon BEFORE a delve restores the pinned set exactly.
	_expect(quests.abandon_quest("q-a"), "board: abandon failed")
	_expect(quests.offered().size() == 3 and quests.pinned().is_empty(),
			"board: abandon-before-delve did not restore the pinned set")
	_expect(str(quests.offered()[0]["id"]) == "q-a",
			"board: restored set is not the pinned set")
	# Accept again, delve this time, then abandon: no restore —
	# the remaining posters stay, and the next populate re-rolls
	# (over the shipped empty pools, to an empty board) and
	# spends the delve.
	quests.accept_offer(0)
	quests.note_delve_started()
	_expect(quests.delved(), "board: the delve was not noted")
	_expect(quests.abandon_quest("q-a"), "board: post-delve abandon failed")
	_expect(quests.offered().size() == 2,
			"board: post-delve abandon restored the pinned set")
	_expect(quests.populate_board({"deepest_floor": 10, "outlevelled_biomes": []}),
			"board: populate after a delve did not re-roll")
	_expect(quests.offered().is_empty() and not quests.delved(),
			"board: the re-roll did not spend the delve")
	# N by construction: a unit carrying TWO active quests is
	# valid store data — the cap lives in acceptance, not in
	# the shape.
	var two := _unit([], [], [_record("q-x", "cull", "enemy_killed", "ember-slime", 5),
			_record("q-y", "extract", "resource_extracted", "iron-ore", 8)])
	_expect(save.save_store("quests", two, "delver-two"),
			"board: a two-active unit was refused by the store")
	_expect(quests.open_character("delver-two") and quests.active_count() == 2,
			"board: a two-active unit did not load as two actives")


# --- Progress by notification --------------------------------------------

func _progress_by_notification() -> void:
	var pair := _services("user://quest_check/progress")
	var save: SaveService = pair[0]
	var quests: QuestService = pair[1]
	var cull := _record("q-a", "cull", "enemy_killed", "ember-slime", 3)
	_expect(save.save_store("quests", _unit([], [], [cull]), "delver-three"),
			"progress: seeding the unit was refused")
	_expect(quests.open_character("delver-three"), "progress: open failed")
	# A kill of the wrong subject does not move the quest.
	var emitted := quests.note_event("enemy_killed", {"subject": "cave-bat"})
	_expect(emitted.is_empty() and int(quests.active_quests()[0]["have"]) == 0,
			"progress: a non-matching kill advanced the quest")
	# Matching kills advance it, one quest_progressed per note,
	# and the completing note completes it — on the note.
	emitted = quests.note_event("enemy_killed", {"subject": "ember-slime"})
	_expect(emitted.size() == 1 and str(emitted[0]["event"]) == "quest_progressed"
			and int(emitted[0]["have"]) == 1,
			"progress: the first matching kill did not progress the quest")
	emitted = quests.note_event("enemy_killed", {"subject": "ember-slime"})
	emitted = quests.note_event("enemy_killed", {"subject": "ember-slime"})
	_expect(emitted.size() == 1 and str(emitted[0]["event"]) == "quest_completed",
			"progress: the reaching kill did not complete the quest")
	_expect(int(emitted[0]["reward"]["gold"]) == 25,
			"progress: completion did not carry the quest's reward")
	_expect(quests.active_count() == 0, "progress: completed quest stayed active")
	# Counted events advance by their count (resource_extracted).
	var extract := _record("q-b", "extract", "resource_extracted", "iron-ore", 8)
	_expect(save.save_store("quests", _unit([], [], [extract]), "delver-three"),
			"progress: reseeding the unit was refused")
	_expect(quests.open_character("delver-three"), "progress: reopen failed")
	emitted = quests.note_event("resource_extracted", {"subject": "iron-ore", "count": 5})
	_expect(int(quests.active_quests()[0]["have"]) == 5,
			"progress: a counted event did not advance by its count")
	# The emitted events are not intake, and unknown names are
	# refused loudly (recorded as problems), never silently eaten.
	var before := quests.problems().size()
	quests.note_event("quest_completed", {"subject": "iron-ore"})
	quests.note_event("dungeon_smells_bad", {"subject": "iron-ore"})
	_expect(quests.problems().size() > before,
			"progress: non-intake events were not refused as problems")


# --- The spawn lock ---------------------------------------------------------

func _spawn_lock_lifecycle() -> void:
	var pair := _services("user://quest_check/lock")
	var save: SaveService = pair[0]
	var quests: QuestService = pair[1]
	var vanquish := _record("q-v", "vanquish", "enemy_killed", "gratash-the-named")
	vanquish["spawn_lock"] = true
	vanquish["target_name"] = "Gratash"
	var offers := [vanquish, _record("q-b", "fetch", "item_retrieved", "guild-cache")]
	_expect(save.save_store("quests", _unit(offers, [], []), "delver-four"),
			"lock: seeding the unit was refused")
	_expect(quests.open_character("delver-four"), "lock: open failed")
	_expect(quests.locked_named_subject() == "" and quests.named_spawn_allowed("anyone"),
			"lock: a lock is held before acceptance")
	quests.accept_offer(0)
	_expect(quests.locked_named_subject() == "gratash-the-named",
			"lock: acceptance did not take the lock")
	_expect(not quests.named_spawn_allowed("someone-else")
			and quests.named_spawn_allowed("gratash-the-named"),
			"lock: the lock does not fence other named enemies")
	# Restore on load: close and reopen mid-lock; the lock is
	# part of the persisted unit and comes back exactly.
	_expect(quests.close_character(), "lock: close failed")
	_expect(quests.open_character("delver-four"), "lock: reopen failed")
	_expect(quests.locked_named_subject() == "gratash-the-named",
			"lock: the lock was not restored on load")
	# The base type's death is not the foe: only the NAMED kill
	# completes a vanquish.
	var emitted := quests.note_event("enemy_killed", {"subject": "gratash-the-named"})
	_expect(emitted.is_empty() and quests.active_count() == 1,
			"lock: an unnamed kill of the base type completed the vanquish")
	emitted = quests.note_event("enemy_killed",
			{"subject": "gratash-base", "named_subject": "gratash-the-named"})
	_expect(emitted.size() == 1 and str(emitted[0]["event"]) == "quest_completed",
			"lock: the named kill did not complete the vanquish")
	_expect(quests.locked_named_subject() == "",
			"lock: completion did not release the lock")


# --- Single-delve progress + the story channel ------------------------------

func _single_delve_and_story() -> void:
	var pair := _services("user://quest_check/modes")
	var save: SaveService = pair[0]
	var quests: QuestService = pair[1]
	var base := _record("q-b", "clear_base", "base_cleared", "slime-base", 2)
	base["progress_mode"] = "single_delve"
	base["have"] = 1
	var cull := _record("q-c", "cull", "enemy_killed", "ember-slime", 5)
	cull["have"] = 2
	_expect(save.save_store("quests", _unit([], [], [base, cull]), "delver-five"),
			"modes: seeding the unit was refused")
	_expect(quests.open_character("delver-five"), "modes: open failed")
	quests.note_delve_ended()
	var by_id: Dictionary = {}
	for quest in quests.active_quests():
		by_id[str(quest["id"])] = int(quest["have"])
	_expect(int(by_id.get("q-b", -1)) == 0,
			"modes: single-delve progress survived the delve's end")
	_expect(int(by_id.get("q-c", -1)) == 2,
			"modes: persistent progress was reset at the delve's end")
	# The story channel, on a fresh character: a hand-authored
	# instance in the same record format, accepted without
	# touching the board — and a board-sourced record refused.
	_expect(save.save_store("quests", _unit([], [], []), "delver-six"),
			"modes: seeding the story unit was refused")
	_expect(quests.open_character("delver-six"), "modes: story open failed")
	var rolled := _record("q-r", "cull", "enemy_killed", "ember-slime", 5)
	_expect(not quests.accept_story_quest(rolled),
			"modes: a board-sourced record entered through the story channel")
	var story := _record("q-s", "story-errand", "item_retrieved", "old-letter")
	story["source"] = "story"
	_expect(quests.accept_story_quest(story), "modes: a story quest was refused")
	_expect(quests.active_count() == 1 and quests.offered().is_empty()
			and quests.pinned().is_empty(),
			"modes: the story channel disturbed the board state")
	var second := _record("q-s2", "story-errand", "item_retrieved", "old-letter")
	second["source"] = "story"
	_expect(not quests.accept_story_quest(second),
			"modes: a second story quest beat the active cap")


# --- The generator over synthetic tuning --------------------------------------

func _synthetic_tuning() -> Dictionary:
	return {
		"schema_version": 1, "offer_count": 3, "active_cap": 1,
		"template_weights": {"cull": 10, "fetch": 10, "vanquish": 10,
			"guardian_cull": 10, "extract": 10},
		"depth_bands": [
			{"id": "b1", "floor_min": 1, "floor_max": 25, "need_scale": 1.0,
				"xp": 40, "gold": 25, "gear_rarity": "green"},
			{"id": "b2", "floor_min": 26, "floor_max": 50, "need_scale": 2.0,
				"xp": 90, "gold": 60, "gear_rarity": "blue"},
		],
		"pools": {
			"cull_targets": [
				{"subject": "ember-slime", "biome": "ashen-reach",
					"floor_min": 1, "floor_max": 5, "boss_class": "none"},
				{"subject": "frost-wolf", "biome": "frost-reach",
					"floor_min": 30, "floor_max": 40, "boss_class": "none"},
				{"subject": "gate-warden", "biome": "ashen-reach",
					"floor_min": 1, "floor_max": 5, "boss_class": "gate_master"},
				{"subject": "deep-tyrant", "biome": "the-deep",
					"floor_min": 76, "floor_max": 80, "boss_class": "milestone"},
			],
			"extract_resources": [
				{"subject": "iron-ore", "biome": "ashen-reach",
					"floor_min": 1, "floor_max": 9, "boss_class": "none"},
			],
			"fetch_items": [
				{"subject": "guild-cache", "biome": "ashen-reach",
					"floor_min": 3, "floor_max": 20, "boss_class": "none"},
			],
			"named_targets": [
				{"subject": "gratash-the-named", "name": "Gratash",
					"biome": "ashen-reach", "floor_min": 2, "floor_max": 6,
					"boss_class": "none"},
			],
			"gather_resources": [], "catch_resources": [], "base_targets": [],
			"delivery_items": [],
			"guardian_targets": [
				{"subject": "ashen-guardian", "biome": "ashen-reach",
					"floor_min": 5, "floor_max": 5, "boss_class": "guardian"},
				{"subject": "gate-warden", "biome": "ashen-reach",
					"floor_min": 5, "floor_max": 5, "boss_class": "gate_master"},
			],
			"recipe_rewards": [],
		},
	}


func _generator_over_synthetic_tuning() -> void:
	var generator := QuestGenerator.new(_synthetic_tuning())
	generator.register_starter_templates()
	_expect(generator.problems().is_empty(),
			"generator: starter registration reported %s" % str(generator.problems()))
	_expect(generator.template_ids().size() == 9,
			"generator: the starter registry does not hold nine templates")
	# Registry discipline: duplicates and malformed shapes are
	# refused, never silently rewritten.
	_expect(not generator.register_template({"id": "cull"}),
			"generator: a duplicate/malformed template was accepted")
	var bad := {"id": "bad", "event": "not_an_event", "pool": "cull_targets",
		"base_need": 1, "progress_mode": "persistent", "title_key": "quest.title.cull",
		"pays_gold": true}
	_expect(not generator.register_template(bad),
			"generator: a template with a non-canonical event was accepted")
	var rng := RandomNumberGenerator.new()
	# Many rolls at shallow depth: every record valid, no
	# forbidden target ever, reachability respected, fetch
	# placement inside the reachable band, needs at band scale.
	var saw: Dictionary = {}
	for roll_index in 60:
		rng.seed = 1000 + roll_index
		var context := {"deepest_floor": 10, "outlevelled_biomes": []}
		for offer in generator.roll_offers(context, rng):
			_expect(QuestRecord.validate_record(offer).is_empty(),
					"generator: a rolled record failed validation: %s"
					% str(QuestRecord.validate_record(offer)))
			var target := str(offer["target_subject"])
			saw[target] = true
			_expect(target != "gate-warden" and target != "deep-tyrant",
					"generator: a progression-gate boss was offered as a target")
			_expect(str(offer["kind"]) != "guardian_cull",
					"generator: a guardian was offered without the out-level gate")
			if str(offer["kind"]) == "cull":
				_expect(int(offer["need"]) == 5,
						"generator: a shallow cull need was not at band scale")
			if str(offer["kind"]) == "fetch":
				_expect(int(offer["floor"]) >= 3 and int(offer["floor"]) <= 10,
						"generator: fetch placement escaped the reachable band")
	_expect(bool(saw.get("ember-slime", false)) and bool(saw.get("guild-cache", false))
			and bool(saw.get("gratash-the-named", false)),
			"generator: expected targets never appeared across 60 rolls")
	_expect(not saw.has("frost-wolf"),
			"generator: an unreachable target (floor 30+) was offered at depth 10")
	# Depth scaling: the deep cull target pays band-2 needs.
	var deep_saw := false
	for roll_index in 60:
		rng.seed = 5000 + roll_index
		var context := {"deepest_floor": 40, "outlevelled_biomes": []}
		for offer in generator.roll_offers(context, rng):
			if str(offer["target_subject"]) == "frost-wolf":
				deep_saw = true
				_expect(int(offer["need"]) == 10,
						"generator: a deep cull need did not scale with its band")
	_expect(deep_saw, "generator: the deep target never appeared at depth 40")
	# The guardian gate: with the biome out-levelled, guardian
	# culls appear — and only ever the guardian, never the Gate
	# Master sharing the pool.
	var guardian_saw := false
	for roll_index in 60:
		rng.seed = 9000 + roll_index
		var context := {"deepest_floor": 10, "outlevelled_biomes": ["ashen-reach"]}
		for offer in generator.roll_offers(context, rng):
			if str(offer["kind"]) == "guardian_cull":
				guardian_saw = true
				_expect(str(offer["target_subject"]) == "ashen-guardian",
						"generator: a guardian cull targeted a non-guardian")
	_expect(guardian_saw,
			"generator: no guardian cull appeared once the biome was out-levelled")
	# Determinism: a seeded roll repeats exactly.
	rng.seed = 4242
	var first := generator.roll_offers({"deepest_floor": 10, "outlevelled_biomes": []}, rng)
	rng.seed = 4242
	var second := generator.roll_offers({"deepest_floor": 10, "outlevelled_biomes": []}, rng)
	_expect(str(first) == str(second), "generator: a seeded roll did not repeat")

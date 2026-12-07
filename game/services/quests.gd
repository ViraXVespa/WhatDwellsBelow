class_name QuestService
extends RefCounted

## The quest service (design/systems/quests.md, CM-systems-quests).
##
## Owns the quest domain store and everything that moves it: the
## board's offer discipline, progress-by-notification, and the
## named-enemy spawn lock. Other systems reach quest state only
## through this seam (data-model.md: a store is owned by its
## domain's service) — there is no global quest state, and the
## demo's habit of reading quest state through the App hub is not
## carried (quests.md, "no App-pattern coupling").
##
## The store (id "quests", per-character, schema version 1) holds
## ONE unit, persisted as one value (quests.md):
##   offered    the board's current posters (quest records)
##   pinned     the offer set as it stood when the player
##              committed to a quest — the anti-fishing snapshot
##   active     the active quests, A LIST: the record and store
##              are built for N actives from day one; the shipped
##              cap of one is a rule enforced at acceptance from
##              the tuning data, never a structural slot
##   delved     whether the player has entered the dungeon since
##              the current offers were rolled / a quest was
##              accepted — the flag the refresh discipline reads
##   spawn_lock the named-enemy subject the active vanquish
##              errand has locked, "" when no lock is held; part
##              of the unit, so the lock is restored on load
##
## Board discipline (quests.md, carried from the demo):
## - Offers are a commitment, not a slot machine. A fresh set is
##   rolled only after a delve (populate_board), never on demand.
## - Accepting pins the set. Abandoning or completing BEFORE a
##   delve restores the pinned set exactly; after a delve, the
##   board is re-rolled when it is next populated.
## - Returning with a quest still active leaves the remaining
##   posters in place.
## - Abandon is free and there is no expiry — no failure states.
##
## Progress is by notification only: systems call note_event with
## the canonical vocabulary (QuestRecord); the store matches
## events against the active quests' conditions and completes
## them on the note. Nothing polls the world.

const STORE_ID := "quests"
const STORE_VERSION := 1

var _save: SaveService
var _game_data: GameDataService
var _loc: LocService
var _progression: ProgressionService
var _generator: QuestGenerator
var _rng := RandomNumberGenerator.new()
var _character_id := ""
var _state: Dictionary = {}
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init() -> void:
	_rng.randomize()


## The composer hands the service what it works through: the save
## service (persistence), the game-data lookup (the generator's
## tuning set), and localization (offer titles are built through
## the one string door). The generator is built here, from the
## tuning set, with the starter templates registered.
func bind(save: SaveService, game_data: GameDataService,
		loc: LocService = null) -> void:
	_save = save
	_game_data = game_data
	_loc = loc
	var tuning: Dictionary = {}
	if game_data != null:
		tuning = game_data.get_set("quest_tuning")
	if tuning.is_empty():
		_add_problem("quest tuning set is not loaded; "
				+ "the generator falls back to the shipped offer parameters")
	_generator = QuestGenerator.new(tuning)
	_generator.register_starter_templates()


## The composer hands the service the progression service: the
## roll context's deepest floor and out-levelled biomes are
## progression's facts (its deepest-floor record and its
## out-levelling determination), computed at roll time when the
## caller does not state them. Without the binding, a roll
## context the caller leaves unstated falls back to the
## generator's own defaults (the entrance floor, nothing
## out-levelled).
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## Register the quest domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("quest service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_store"))


static func default_state() -> Dictionary:
	return {"offered": [], "pinned": [], "active": [],
		"delved": false, "spawn_lock": ""}


## The generator this service rolls with (the registry is the
## extension point: systems register their templates on it).
func generator() -> QuestGenerator:
	return _generator


## Deterministic rolls for tests and fixtures; the live game
## leaves the generator's RNG randomized.
func seed_rng(seed_value: int) -> void:
	_rng.seed = seed_value


# --- Character lifecycle --------------------------------------------

## Open a character's quest unit: load the store through the save
## service's normal discipline and make it current. A refused
## (below-floor) save refuses here too — never half-opened.
func open_character(character_id: String) -> bool:
	if _save == null or _generator == null:
		_add_problem("quest service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("quest store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("quest save for %s refused: %s"
				% [character_id, str(result.get("problems", []))])
		return false
	_character_id = character_id
	_state = (result["data"] as Dictionary).duplicate(true)
	_reconcile_lock()
	return true


## Persist the unit and close it out (return to title, character
## switch — the campaign session's lifecycle, mirrored here).
func close_character() -> bool:
	if _character_id == "":
		return true
	var ok := _persist()
	_character_id = ""
	_state = {}
	return ok


func is_open() -> bool:
	return _character_id != ""


func character_id() -> String:
	return _character_id


## The whole unit (a copy — mutating it does not touch the store;
## write through the operations below).
func board_state() -> Dictionary:
	return _state.duplicate(true)


func offered() -> Array:
	return (_state.get("offered", []) as Array).duplicate(true)


func pinned() -> Array:
	return (_state.get("pinned", []) as Array).duplicate(true)


func active_quests() -> Array:
	return (_state.get("active", []) as Array).duplicate(true)


func active_count() -> int:
	return (_state.get("active", []) as Array).size()


func delved() -> bool:
	return bool(_state.get("delved", false))


# --- The board --------------------------------------------------------

## The effective roll context for a roll: the caller's statement
## of the player's position wins key by key, and any key the
## caller does not state is computed from progression — the
## deepest floor from its record, the out-levelled biomes from
## its determination over the guardian pool's biome spans. The
## generator consumes the result unchanged; nothing about the
## roll itself moves.
func roll_context(context: Dictionary = {}) -> Dictionary:
	var effective := context.duplicate(true)
	if not effective.has("deepest_floor"):
		effective["deepest_floor"] = _progression.deepest_floor() \
				if _progression != null else 1
	if not effective.has("outlevelled_biomes"):
		var outlevelled: Array = []
		if _progression != null and _generator != null:
			outlevelled = _progression.outlevelled_biomes(
					_generator.guardian_biome_final_floors())
		effective["outlevelled_biomes"] = outlevelled
	return effective


## Populate the board when it is due a roll: no quest active, and
## either the board has never been rolled or a delve has happened
## since the last roll. This is the ONLY door that rolls offers,
## and it refuses while a quest is active (the remaining posters
## stay in place) and before a delve (offers are a commitment).
## The context is the caller's statement of the player's
## position; keys it omits are computed (see roll_context).
## Returns whether it rolled.
func populate_board(context: Dictionary = {}) -> bool:
	if not is_open() or _generator == null:
		return false
	if active_count() > 0:
		return false
	if not offered().is_empty() and not delved():
		return false
	_state["offered"] = _generator.roll_offers(roll_context(context), _rng)
	_state["delved"] = false
	_persist()
	return true


## Take the offered quest at `index`. Enforces the active cap
## from the tuning data (one at ship) as a rule over the list —
## the store itself would hold N. The first acceptance of a
## board pins the set as it stands and resets the delved flag:
## the anti-fishing clock starts at commitment. Returns the
## accepted record, or an empty Dictionary when refused.
func accept_offer(index: int) -> Dictionary:
	if not is_open() or _generator == null:
		return {}
	var offers: Array = _state["offered"]
	if index < 0 or index >= offers.size():
		return {}
	if active_count() >= _generator.active_cap():
		return {}
	var record: Dictionary = offers[index]
	if bool(record.get("spawn_lock", false)) \
			and str(_state.get("spawn_lock", "")) != "" \
			and str(_state["spawn_lock"]) != str(record["target_subject"]):
		return {}
	if active_count() == 0:
		_state["pinned"] = offers.duplicate(true)
		_state["delved"] = false
	(_state["active"] as Array).append(record.duplicate(true))
	offers.remove_at(index)
	if bool(record.get("spawn_lock", false)):
		_state["spawn_lock"] = str(record["target_subject"])
	_persist()
	return record.duplicate(true)


## Abandon an active quest — free, always (quests.md: no failure
## states beyond abandon, no expiry). The board resolution is the
## shared finish rule below.
func abandon_quest(quest_id: String) -> bool:
	if not is_open():
		return false
	for quest in _state["active"]:
		if str((quest as Dictionary).get("id", "")) == quest_id:
			_finish_active(quest)
			_persist()
			return true
	return false


## Accept a hand-authored STORY quest (quests.md: story quests
## are instances in the same record format, offered through a
## separate channel — an NPC or the guild, never the rolled
## board). The board, the pinned set, and the delved flag are
## untouched; the cap and the spawn lock rule apply as usual.
func accept_story_quest(record: Dictionary) -> bool:
	if not is_open() or _generator == null:
		return false
	var problems := QuestRecord.validate_record(record)
	if not problems.is_empty():
		for problem in problems:
			_add_problem("story quest refused: %s" % problem)
		return false
	if str(record.get("source", "")) != QuestRecord.SOURCE_STORY:
		_add_problem("story quest refused: source is not 'story'")
		return false
	if active_count() >= _generator.active_cap():
		return false
	if bool(record.get("spawn_lock", false)) \
			and str(_state.get("spawn_lock", "")) != "" \
			and str(_state["spawn_lock"]) != str(record["target_subject"]):
		return false
	for quest in _state["active"]:
		if str((quest as Dictionary).get("id", "")) == str(record["id"]):
			_add_problem("story quest refused: id '%s' is already active" % str(record["id"]))
			return false
	(_state["active"] as Array).append(record.duplicate(true))
	if bool(record.get("spawn_lock", false)):
		_state["spawn_lock"] = str(record["target_subject"])
	_persist()
	return true


## The shared finish rule for completion and abandon: the quest
## leaves the active list, its spawn lock (if any) is released,
## and the board resolves — before a delve, the pinned set is
## restored exactly; after a delve, the remaining posters stay
## and the next populate_board re-rolls. Mutates only; callers
## persist.
func _finish_active(record: Dictionary) -> void:
	var actives: Array = _state["active"]
	for i in actives.size():
		if str((actives[i] as Dictionary).get("id", "")) == str(record.get("id", "")):
			actives.remove_at(i)
			break
	if bool(record.get("spawn_lock", false)) \
			and str(_state.get("spawn_lock", "")) == str(record.get("target_subject", "")):
		_state["spawn_lock"] = ""
	if not delved() and not (_state["pinned"] as Array).is_empty():
		_state["offered"] = (_state["pinned"] as Array).duplicate(true)
	_state["pinned"] = []


# --- Delve bookkeeping ------------------------------------------------

## Note that a delve has begun (the run-start seam calls this,
## as the demo did): the refresh discipline's clock. Set whether
## or not a quest is active — an unaccepted board also refreshes
## only after a delve.
func note_delve_started() -> void:
	if not is_open():
		return
	if not delved():
		_state["delved"] = true
		_persist()


## Note that a delve has ended. Single-delve quests count their
## progress within one delve only (the roll's condition set), so
## an unfinished single-delve quest's progress resets here;
## persistent quests keep theirs. The delved flag is NOT cleared
## — it is spent by the board, at the next roll or restore.
func note_delve_ended() -> void:
	if not is_open():
		return
	var changed := false
	for quest in _state["active"]:
		if str((quest as Dictionary).get("progress_mode", "")) \
				== QuestRecord.MODE_SINGLE_DELVE \
				and int((quest as Dictionary).get("have", 0)) > 0:
			(quest as Dictionary)["have"] = 0
			changed = true
	if changed:
		_persist()


# --- Progress by notification ------------------------------------------

## Note a world event into the store. `payload` carries the
## event's facts (the canonical vocabulary names the keys:
## subject, named_subject, count, floor). Matching active quests
## advance; a quest whose progress reaches its need completes ON
## THE NOTE. Returns the events the quest system itself emits in
## response — quest_progressed / quest_completed dictionaries,
## the same names the state-packet stream carries.
func note_event(event_name: String, payload: Dictionary) -> Array:
	var emitted: Array = []
	if not is_open():
		_add_problem("quest event noted with no character open: %s" % event_name)
		return emitted
	if QuestRecord.EMITTED_EVENTS.has(event_name):
		_add_problem("event '%s' is emitted by the quest system, not noted into it"
				% event_name)
		return emitted
	if not QuestRecord.INTAKE_EVENTS.has(event_name):
		_add_problem("event '%s' is not in the canonical quest vocabulary" % event_name)
		return emitted
	var finished: Array = []
	var changed := false
	for quest in _state["active"]:
		var advance := _match_advance(quest, event_name, payload)
		if advance <= 0:
			continue
		changed = true
		(quest as Dictionary)["have"] = mini(
			int(quest["have"]) + advance, int(quest["need"]))
		if QuestRecord.is_complete(quest):
			finished.append(quest)
		else:
			emitted.append({"event": QuestRecord.EVENT_QUEST_PROGRESSED,
				"quest_id": str(quest["id"]),
				"have": int(quest["have"]), "need": int(quest["need"])})
	for quest in finished:
		_finish_active(quest)
		emitted.append({"event": QuestRecord.EVENT_QUEST_COMPLETED,
			"quest_id": str(quest["id"]),
			"reward": (quest["reward"] as Dictionary).duplicate(true)})
	if changed:
		_persist()
	return emitted


## How far one event moves one quest: 0 when the event is not
## the quest's event or its facts do not match the quest's
## target. A spawn-locked (vanquish) quest matches only the
## NAMED kill — the base type's ordinary deaths are not the foe.
func _match_advance(quest: Dictionary, event_name: String, payload: Dictionary) -> int:
	if str(quest.get("event", "")) != event_name:
		return 0
	var target := str(quest.get("target_subject", ""))
	match event_name:
		QuestRecord.EVENT_ENEMY_KILLED:
			if bool(quest.get("spawn_lock", false)):
				return 1 if str(payload.get("named_subject", "")) == target else 0
			return 1 if str(payload.get("subject", "")) == target else 0
		QuestRecord.EVENT_RESOURCE_EXTRACTED, QuestRecord.EVENT_ITEM_RETRIEVED:
			if str(payload.get("subject", "")) != target:
				return 0
			return maxi(1, int(payload.get("count", 1)))
		QuestRecord.EVENT_BASE_CLEARED, QuestRecord.EVENT_GUARDIAN_KILLED:
			return 1 if str(payload.get("subject", "")) == target else 0
	return 0


# --- The spawn lock -----------------------------------------------------

## The named-enemy subject currently locked by an active
## vanquish errand, or "" when no lock is held. The lock is part
## of the persisted unit, so this answer survives save/load
## exactly (quests.md: reserve at acceptance, release at
## completion/abandon, restore on load).
func locked_named_subject() -> String:
	return str(_state.get("spawn_lock", ""))


## The spawning side of the lock contract: while a lock is held,
## the locked named enemy is the ONLY named enemy that may
## appear; with no lock, any named enemy may.
func named_spawn_allowed(subject_id: String) -> bool:
	var locked := locked_named_subject()
	return locked == "" or locked == subject_id


## The active records are the lock's source of truth; the unit's
## spawn_lock field is its persisted statement. On load, if the
## two ever disagree, the records win.
func _reconcile_lock() -> void:
	var derived := ""
	for quest in _state.get("active", []):
		if bool((quest as Dictionary).get("spawn_lock", false)):
			derived = str((quest as Dictionary).get("target_subject", ""))
	if str(_state.get("spawn_lock", "")) != derived:
		_state["spawn_lock"] = derived


# --- Titles ---------------------------------------------------------------

## Build an offer's display title through the string door: the
## record's title_key, formatted with its title_args (named
## placeholders). Subject ids stand in for display names until
## DepthDriver content flows — names are the export/string
## junction's to resolve, and the id is the honest placeholder.
##
## This is the one formatter every title goes through, so the
## numeric normalization lives here, not at call sites: a record
## that has ridden the store comes back from JSON with every
## number a float, and the string door renders 5.0 as "5.0" —
## a whole-number argument must read "5" whether the record was
## built in memory or loaded. Whole floats become ints here;
## genuinely fractional values are left exactly as they are.
func offer_title(record: Dictionary) -> String:
	if _loc == null:
		return str(record.get("title_key", ""))
	var args: Dictionary = (record.get("title_args", {}) as Dictionary).duplicate(true)
	if str(args.get("name", "")) == "":
		args["name"] = str(args.get("target", ""))
	args["floor"] = int(record.get("floor", 0))
	for key in args.keys():
		var value: Variant = args[key]
		if typeof(value) == TYPE_FLOAT and float(value) == floor(float(value)) \
				and absf(float(value)) < 9007199254740992.0:
			args[key] = int(float(value))
	return _loc.text(str(record.get("title_key", ""))).format(args)


# --- Persistence + validation ----------------------------------------------

func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	if not _save.save_store(STORE_ID, _state, _character_id):
		_add_problem("quest unit for %s failed to persist" % _character_id)
		return false
	return true


## The store validator (the runtime mirror of the record shape):
## the unit's three lists of valid records, the delved flag, and
## the spawn-lock invariant — at most one active quest holds the
## lock, and the unit's spawn_lock names exactly its target.
func _validate_store(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for field in ["offered", "pinned", "active"]:
		if typeof(data.get(field)) != TYPE_ARRAY:
			problems.append("quests.%s must be a list of quest records" % field)
	for field in ["offered", "pinned", "active"]:
		if typeof(data.get(field)) != TYPE_ARRAY:
			continue
		for record in data[field]:
			if typeof(record) != TYPE_DICTIONARY:
				problems.append("quests.%s holds a non-record" % field)
				continue
			for problem in QuestRecord.validate_record(record):
				problems.append("quests.%s: %s" % [field, problem])
	if typeof(data.get("delved", false)) != TYPE_BOOL:
		problems.append("quests.delved must be a boolean")
	if typeof(data.get("spawn_lock", "")) != TYPE_STRING:
		problems.append("quests.spawn_lock must be a string")
	if typeof(data.get("active")) == TYPE_ARRAY:
		var lock_holders: Array[String] = []
		# Ids are unique within the board and within the active
		# list. The pinned set is a SNAPSHOT of the board, so its
		# ids legitimately repeat the offered/active records they
		# were copied from — uniqueness is per list, not per unit.
		for field in ["offered", "active"]:
			if typeof(data.get(field)) != TYPE_ARRAY:
				continue
			var ids: Dictionary = {}
			for record in data[field]:
				if typeof(record) != TYPE_DICTIONARY:
					continue
				var id := str((record as Dictionary).get("id", ""))
				if ids.has(id):
					problems.append("quest id '%s' appears twice in quests.%s" % [id, field])
				ids[id] = true
				if field == "active" and bool((record as Dictionary).get("spawn_lock", false)):
					lock_holders.append(str((record as Dictionary).get("target_subject", "")))
		if lock_holders.size() > 1:
			problems.append("more than one active quest holds the spawn lock")
		var derived := lock_holders[0] if lock_holders.size() == 1 else ""
		if str(data.get("spawn_lock", "")) != derived:
			problems.append("quests.spawn_lock does not name the active lock holder")
	return problems


func problems() -> Array[String]:
	var all := _problems.duplicate()
	if _generator != null:
		for problem in _generator.problems():
			if not all.has(problem):
				all.append(problem)
	return all


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("QuestService: " + problem)

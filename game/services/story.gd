class_name StoryService
extends RefCounted

## Story state and condition evaluation (design/world/
## story-and-dialogue.md, CM-world-story-and-dialogue; the
## DepthDriver side is the interaction-history design — DD
## PR #297 — in the pinned DepthDriver's
## docs/design/interaction-history.md).
##
## THE BOUNDARY, as DepthDriver's design settles it and this
## service keeps it: DepthDriver authors the vocabulary and the
## requirements — the interaction kinds declared on relations,
## the progression-flag catalog (plain flags and ordered stage
## flags), and the named compound conditions — and exports the
## definitions on `dd.data-export/1`. THE GAME owns the facts
## and the evaluation: which interactions have happened, which
## flags stand set and at what stage, and whether a condition
## holds right now. Those facts are this service's `story`
## domain store; the walking of the trees is this service's
## evaluator. DepthDriver holds no playthrough state and grows
## no evaluator; this service authors no definitions — the
## catalogs arrive through the export reader, the one door, and
## every door below refuses a name the catalogs do not carry.
##
## THE STORE (id "story", per-character, schema version 1):
##   flags         {flag id: true} — the plain flags that stand
##                 set; an absent id is an unset flag.
##   stages        {flag id: stage id} — each stage flag's
##                 FURTHEST stage reached (the catalog's order
##                 is the author's; a save never regresses).
##   interactions  the interaction log: one entry per
##                 (relation, interaction, from, to) the game
##                 has recorded, with its tally —
##                 {rel, interaction, from, to, tally}. The
##                 design's log entries name the relation, the
##                 two subjects (as `type/id` references, the
##                 stored link's ends), the kind, and what the
##                 game counts; the tally is that count, kept
##                 on the entry it counts.
## Nothing else writes this state: systems move it only through
## the doors below (set_flag / clear_flag / advance_stage /
## record_interaction), each validated against the catalogs.
##
## CONTENT NAMES CONDITIONS KEYS. A dialog line's `when`, a
## story scene's trigger, is a key, resolved by one rule (the
## design's whole composition story): a key matching a defined
## condition id means that condition; any other key is the
## game's own, resolved through the game-key registry below.
## Inside a tree, a {key:} leaf is the same door — and by the
## design's refusal it may not name a defined condition (the
## exported tree is self-contained); a tree that does so is
## invalid data, flagged when the catalogs load.
##
## THE GAME-KEY REGISTRY. Game systems register named checks
## the evaluator resolves {key:} leaves and bare content keys
## through: exact names (register_game_key) for one-off facts,
## and prefix families (register_game_key_family) for the
## parameterized vocabulary the reverted runtime prototyped as
## structured conditions — rehomed here as flat keys, which is
## the design's intent. The built-in families, registered when
## their services bind:
##   skill:<track><op><level>        the character's PERMANENT
##                                   level in a progression
##                                   track (the gathering gate
##                                   discipline: at-risk XP
##                                   opens nothing)
##   deepest-floor<op><n>            the progression record's
##                                   deepest floor
##   quest:<quest id>:<state>        state in active / offered
##                                   / inactive, read from the
##                                   quest unit
##   quest-progress:<quest id><op><n>  the active quest's
##                                   progress count (0 when the
##                                   quest is not active)
## The dialogue service registers its own families (chose:,
## visits:) for recorded choices and conversation counts, and
## the picked-facts door (register_picked_facts) through which
## the evaluator's {picked:} leaves — what the player took at
## an authored dialogue decision (the dialogue decisions
## design, DD PR #315) — are answered from its store.
## <op> is one of ==, !=, <, <=, >, >=. A key no condition
## defines and no registration resolves is UNKNOWN: evaluation
## records the problem and answers false — a data problem in
## plain words, never a silent true or false. Malformed trees
## are the same: validated when the catalogs load (every
## problem recorded then), and any malformed node met at
## evaluation answers false with the problem recorded.
##
## EVALUATION READS ONLY THE OPEN CHARACTER: the facts are the
## open character's store, and the built-in families read the
## bound services for the character they are open on — another
## character's standing never opens this one's branches.

const STORE_ID := "story"
const STORE_VERSION := 1

## The events the service emits on its outbox (drain_events).
const EVENT_FLAG_SET := "story_flag_set"
const EVENT_FLAG_CLEARED := "story_flag_cleared"
const EVENT_STAGE_ADVANCED := "story_stage_advanced"
const EVENT_INTERACTION_RECORDED := "story_interaction_recorded"

## The condition tree's node shapes are the condition
## vocabulary's one list (game/services/condition_vocabulary.gd,
## shared with the export reader): a node is exactly one shape,
## and `stage` / `at` are companions of the flag shape, never
## shapes of their own.

## The numeric comparison operators a game key may carry.
const NUMERIC_OPS: Array[String] = ["<=", ">=", "==", "!=", "<", ">"]

## The quest states a quest: key may name.
const QUEST_STATES: Array[String] = ["active", "offered", "inactive"]

var _save: SaveService
var _progression: ProgressionService = null
var _quests: QuestService = null

# The catalogs (definitions, from the export reader).
var _flags: Dictionary = {}
var _flag_order: Array[String] = []
var _conditions: Dictionary = {}
var _condition_order: Array[String] = []
var _relations: Dictionary = {}
var _relation_order: Array[String] = []

# The game-key registry: exact names, then prefix families in
# registration order.
var _game_keys: Dictionary = {}
var _key_families: Array = []

# The bound export reader, kept beyond the catalog load: a
# `picked` leaf's declarations (the decision and option it
# names) are export content, checked through this one door.
var _reader: ExportReaderService = null

# The picked-facts door the dialogue service registers: what
# was picked lives in its store, not this service's.
var _picked_facts: Callable

# The open character's facts (the story store).
var _character_id := ""
var _state: Dictionary = {}

var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the save service (its domain
## store). Catalogs and key families arrive through the bind
## doors below.
func bind(save: SaveService) -> void:
	_save = save


## Register the story domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("story service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_story"))


static func default_state() -> Dictionary:
	return {"flags": {}, "stages": {}, "interactions": []}


## The store's structural mirror: flags a dictionary of true
## marks, stages a dictionary of stage names, interactions a
## list of log entries with their tallies. Unknown keys are
## preserved data (save.md), not errors.
func _validate_story(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if data.has("flags"):
		if typeof(data["flags"]) != TYPE_DICTIONARY:
			problems.append("key flags: expected a dictionary")
		else:
			for flag_id in (data["flags"] as Dictionary).keys():
				if typeof((data["flags"] as Dictionary)[flag_id]) != TYPE_BOOL:
					problems.append("key flags.%s: expected a set mark (true)" % str(flag_id))
	if data.has("stages"):
		if typeof(data["stages"]) != TYPE_DICTIONARY:
			problems.append("key stages: expected a dictionary")
		else:
			for flag_id in (data["stages"] as Dictionary).keys():
				if typeof((data["stages"] as Dictionary)[flag_id]) != TYPE_STRING:
					problems.append("key stages.%s: expected a stage name" % str(flag_id))
	if data.has("interactions"):
		if typeof(data["interactions"]) != TYPE_ARRAY:
			problems.append("key interactions: expected an array")
		else:
			for entry in (data["interactions"] as Array):
				if typeof(entry) != TYPE_DICTIONARY:
					problems.append("key interactions: an entry is not a record")
					continue
				var row: Dictionary = entry
				for field in ["rel", "interaction", "from", "to"]:
					if typeof(row.get(field)) != TYPE_STRING:
						problems.append("key interactions: an entry's '%s' is not text" % field)
				var tally: Variant = row.get("tally")
				if (typeof(tally) != TYPE_INT and typeof(tally) != TYPE_FLOAT) \
						or int(tally) < 1:
					problems.append("key interactions: an entry's tally is not a count of 1 or more")
	return problems


func problems() -> Array[String]:
	return _problems.duplicate()


## Drain the event outbox: the events operations have emitted
## since the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


# --- Catalogs ---------------------------------------------------------

## The composer hands the service the export reader: the flag,
## condition and relation catalogs load from the data document
## through the one door. Rebinding replaces the catalogs (the
## checks bind fixture readers the same way). A reader whose
## export is not ready yields empty catalogs — every door then
## refuses the names it cannot find, in plain words. The reader
## itself is kept: a `picked` leaf names a decision and an
## option declared in a subject's dialog, and those declarations
## are export content this service checks through the same door.
func bind_reader(reader: ExportReaderService) -> void:
	_reader = reader
	load_catalogs(reader.flags(), reader.conditions(), reader.relations())


## Load the catalogs from the data document's three keys and
## validate every condition tree against them (DepthDriver
## validates at authoring with `dd check`; the game validates
## again at load, because an export that slipped past the check
## must fail here, in plain words, not in a player's save at
## runtime). Invalid trees stay loaded — evaluation answers
## false for their malformed nodes, with the problems recorded
## here — because one bad condition must not silence the rest
## of the catalog.
func load_catalogs(flags: Array, conditions: Array, relations: Array) -> void:
	_flags.clear()
	_flag_order.clear()
	_conditions.clear()
	_condition_order.clear()
	_relations.clear()
	_relation_order.clear()
	for entry in relations:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry
		var id := str(row.get("id", ""))
		if id == "" or _relations.has(id):
			continue
		var interactions: Array[String] = []
		for kind in row.get("interactions", []):
			interactions.append(str(kind))
		_relations[id] = {"id": id, "interactions": interactions}
		_relation_order.append(id)
	for entry in flags:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry
		var id := str(row.get("id", ""))
		if id == "" or _flags.has(id):
			continue
		var stages: Array[String] = []
		for stage in row.get("stages", []):
			stages.append(str(stage))
		_flags[id] = {"id": id, "stages": stages}
		_flag_order.append(id)
	for entry in conditions:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry
		var id := str(row.get("id", ""))
		if id == "" or _conditions.has(id):
			continue
		var tree := {}
		for key in row.keys():
			if str(key) != "id":
				tree[key] = row[key]
		_conditions[id] = tree.duplicate(true)
		_condition_order.append(id)
	for id in _condition_order:
		for problem in _validate_node(_conditions[id], "condition '%s'" % id):
			_add_problem(problem)


## The catalog ids, in authored order.
func flag_ids() -> Array[String]:
	return _flag_order.duplicate()


func condition_ids() -> Array[String]:
	return _condition_order.duplicate()


func relation_ids() -> Array[String]:
	return _relation_order.duplicate()


## Whether the catalogs carry a flag / relation of this id, and
## (for relations) an interaction kind declared on it.
func is_known_flag(flag_id: String) -> bool:
	return _flags.has(flag_id)


func is_stage_flag(flag_id: String) -> bool:
	return _flags.has(flag_id) and not (_flags[flag_id]["stages"] as Array).is_empty()


func is_known_interaction(relation_id: String, interaction: String) -> bool:
	if not _relations.has(relation_id):
		return false
	return (_relations[relation_id]["interactions"] as Array).has(interaction)


# --- Character lifecycle ----------------------------------------------

## Open a character's story state: load the domain store
## through the save discipline. A refused (below-floor) store
## returns false and records the problem — story state is never
## half-opened over a save it could not read.
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("story service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("story store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("story save for %s refused: %s"
				% [character_id, str(result.get("problems", []))])
		return false
	_character_id = character_id
	_state = (result["data"] as Dictionary).duplicate(true)
	return true


## Persist the store and close it out.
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


func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	return _save.save_store(STORE_ID, _state, _character_id)


# --- The flag doors -----------------------------------------------------

## Set a plain flag. Refused (false, problem recorded) when the
## id is not in the catalog, when the flag is a stage flag (its
## door is advance_stage), or when no character is open.
## Setting a flag that already stands is a quiet success.
func set_flag(flag_id: String) -> bool:
	if not _door_ready("set_flag"):
		return false
	if not _flags.has(flag_id):
		_add_problem("set_flag refused: '%s' is not a flag in the export's progression catalog" % flag_id)
		return false
	if is_stage_flag(flag_id):
		_add_problem("set_flag refused: '%s' is a stage flag — advance it with advance_stage" % flag_id)
		return false
	var flags: Dictionary = _state["flags"]
	if bool(flags.get(flag_id, false)):
		return true
	flags[flag_id] = true
	_persist()
	_events.append({"event": EVENT_FLAG_SET, "flag": flag_id})
	return true


## Clear a plain flag. The same refusals as set_flag; clearing
## an unset flag is a quiet success.
func clear_flag(flag_id: String) -> bool:
	if not _door_ready("clear_flag"):
		return false
	if not _flags.has(flag_id):
		_add_problem("clear_flag refused: '%s' is not a flag in the export's progression catalog" % flag_id)
		return false
	if is_stage_flag(flag_id):
		_add_problem("clear_flag refused: '%s' is a stage flag — a reached stage is never unreached" % flag_id)
		return false
	var flags: Dictionary = _state["flags"]
	if not flags.has(flag_id):
		return true
	flags.erase(flag_id)
	_persist()
	_events.append({"event": EVENT_FLAG_CLEARED, "flag": flag_id})
	return true


## Whether a flag stands: a plain flag is set; a stage flag
## stands once any stage is reached. An id the catalog does not
## carry is broken data — recorded, and answered false.
func is_flag_set(flag_id: String) -> bool:
	if not _flags.has(flag_id):
		_add_problem("flag read refused: '%s' is not a flag in the export's progression catalog" % flag_id)
		return false
	if is_stage_flag(flag_id):
		return (_state.get("stages", {}) as Dictionary).has(flag_id)
	return bool((_state.get("flags", {}) as Dictionary).get(flag_id, false))


## Advance a stage flag to a stage — the furthest-stage rule:
## the recorded stage only ever moves forward in the catalog's
## order. Advancing to the current stage is a quiet success;
## a regression, an unknown stage, a plain flag, or an unknown
## id refuses (false, problem recorded).
func advance_stage(flag_id: String, stage: String) -> bool:
	if not _door_ready("advance_stage"):
		return false
	if not _flags.has(flag_id):
		_add_problem("advance_stage refused: '%s' is not a flag in the export's progression catalog" % flag_id)
		return false
	if not is_stage_flag(flag_id):
		_add_problem("advance_stage refused: '%s' is a plain flag — set it with set_flag" % flag_id)
		return false
	var stages: Array = _flags[flag_id]["stages"]
	var target := stages.find(stage)
	if target < 0:
		_add_problem("advance_stage refused: flag '%s' has no stage '%s'" % [flag_id, stage])
		return false
	var current := flag_stage(flag_id)
	var current_index := stages.find(current) if current != "" else -1
	if target == current_index:
		return true
	if target < current_index:
		_add_problem("advance_stage refused: flag '%s' already stands at '%s', past '%s' — a stage flag never regresses"
				% [flag_id, current, stage])
		return false
	(_state["stages"] as Dictionary)[flag_id] = stage
	_persist()
	_events.append({"event": EVENT_STAGE_ADVANCED, "flag": flag_id, "stage": stage})
	return true


## A stage flag's current stage ("" when none is reached, or
## the flag is plain or unknown).
func flag_stage(flag_id: String) -> String:
	return str((_state.get("stages", {}) as Dictionary).get(flag_id, ""))


# --- The interaction log --------------------------------------------------

## Record an interaction on a link: the relation, the kind,
## and the link's two ends as `type/id` references (the stored
## link's orientation — the `from` record holds the link to
## the `to` subject). Returns the entry's new tally, or 0 on
## refusal (unknown relation, a kind the relation does not
## declare, no character open) with the problem recorded.
func record_interaction(relation_id: String, interaction: String,
		from_ref: String, to_ref: String) -> int:
	if not _door_ready("record_interaction"):
		return 0
	if not _relations.has(relation_id):
		_add_problem("record_interaction refused: '%s' is not a relation in the export's catalog" % relation_id)
		return 0
	if not is_known_interaction(relation_id, interaction):
		_add_problem("record_interaction refused: relation '%s' declares no interaction '%s'"
				% [relation_id, interaction])
		return 0
	var log: Array = _state["interactions"]
	for entry in log:
		var row: Dictionary = entry
		if str(row.get("rel", "")) == relation_id \
				and str(row.get("interaction", "")) == interaction \
				and str(row.get("from", "")) == from_ref \
				and str(row.get("to", "")) == to_ref:
			row["tally"] = int(row.get("tally", 0)) + 1
			_persist()
			_events.append({"event": EVENT_INTERACTION_RECORDED,
				"rel": relation_id, "interaction": interaction,
				"from": from_ref, "to": to_ref, "tally": int(row["tally"])})
			return int(row["tally"])
	log.append({"rel": relation_id, "interaction": interaction,
		"from": from_ref, "to": to_ref, "tally": 1})
	_persist()
	_events.append({"event": EVENT_INTERACTION_RECORDED,
		"rel": relation_id, "interaction": interaction,
		"from": from_ref, "to": to_ref, "tally": 1})
	return 1


## How many times an interaction stands recorded on a link
## (0 when it never happened).
func interaction_tally(relation_id: String, interaction: String,
		from_ref: String, to_ref: String) -> int:
	for entry in (_state.get("interactions", []) as Array):
		var row: Dictionary = entry
		if str(row.get("rel", "")) == relation_id \
				and str(row.get("interaction", "")) == interaction \
				and str(row.get("from", "")) == from_ref \
				and str(row.get("to", "")) == to_ref:
			return int(row.get("tally", 0))
	return 0


# --- The game-key registry --------------------------------------------------

## The composer hands the service the progression service: the
## skill: and deepest-floor key families resolve through its
## records (permanent levels, the deepest floor) for the
## character it is open on.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression
	register_game_key_family("skill:", Callable(self, "_key_skill"))
	register_game_key_family("deepest-floor", Callable(self, "_key_deepest_floor"))


## The composer hands the service the quest service: the
## quest: and quest-progress: key families resolve through the
## quest unit it keeps open.
func bind_quests(quests: QuestService) -> void:
	_quests = quests
	register_game_key_family("quest-progress:", Callable(self, "_key_quest_progress"))
	register_game_key_family("quest:", Callable(self, "_key_quest_state"))


## Register an exact game key: a name a game system resolves
## to a fact. The resolver is a Callable() -> bool. Refused
## when the name is empty, already registered, or names a
## defined condition (a key matching a condition id means
## that condition — the design's rule — so a game key under
## the same name could never be reached by content and would
## only confuse).
func register_game_key(name: String, resolver: Callable) -> bool:
	if name == "":
		_add_problem("game key registration refused: the name is empty")
		return false
	if _conditions.has(name):
		_add_problem("game key registration refused: '%s' names a defined condition" % name)
		return false
	if _game_keys.has(name):
		_add_problem("game key registration refused: '%s' is already registered" % name)
		return false
	_game_keys[name] = resolver
	return true


## Register the picked-facts door: a Callable(subject ref,
## decision, option) -> bool answering whether the open
## character picked that option at that decision of that
## subject's dialog. The dialogue service registers it (its
## store holds the facts — the game owns what was picked, this
## service owns only the evaluation, per the dialogue
## decisions design). Registering again replaces the door,
## the way rebinding a reader replaces the catalogs. A
## `picked` leaf evaluated with no door registered is a data
## problem, answered false — never a guess.
func register_picked_facts(resolver: Callable) -> bool:
	if not resolver.is_valid():
		_add_problem("picked facts registration refused: the resolver is not callable")
		return false
	_picked_facts = resolver
	return true


## Register a prefix family of game keys: the resolver is a
## Callable(String) -> Variant answering true/false for a key
## it resolves, or null for a key that is not a well-formed
## member of the family (the key then falls through to the
## remaining families and, failing all, to unknown — loud).
func register_game_key_family(prefix: String, resolver: Callable) -> bool:
	if prefix == "":
		_add_problem("game key family registration refused: the prefix is empty")
		return false
	for family in _key_families:
		if str(family["prefix"]) == prefix:
			_add_problem("game key family registration refused: '%s' is already registered" % prefix)
			return false
	_key_families.append({"prefix": prefix, "resolver": resolver})
	return true


## Resolve a game key (never a condition id — evaluate_key
## applies the precedence). An unresolvable key is a data
## problem: recorded, and answered false.
func resolve_game_key(key: String) -> bool:
	if _game_keys.has(key):
		return bool((_game_keys[key] as Callable).call())
	for family in _key_families:
		if key.begins_with(str(family["prefix"])):
			var resolved: Variant = (family["resolver"] as Callable).call(key)
			if resolved != null:
				return bool(resolved)
	_add_problem("unknown key '%s': no condition defines it and no game system resolves it" % key)
	return false


## skill:<track><op><level> — the character's permanent level
## in a progression track. An unknown track or a malformed
## tail is not this family's key (null).
func _key_skill(key: String) -> Variant:
	if _progression == null:
		return null
	var parsed := _parse_numeric_tail(key.substr("skill:".length()))
	if parsed.is_empty():
		return null
	var track := str(parsed["name"])
	if not _progression.is_track(track):
		return null
	return _compare(_progression.permanent_level(track),
			str(parsed["op"]), int(parsed["value"]))


## deepest-floor<op><n> — the progression record's deepest
## floor (its own read: never below 1, the entrance).
func _key_deepest_floor(key: String) -> Variant:
	if _progression == null:
		return null
	var parsed := _parse_numeric_tail(key.substr("deepest-floor".length()))
	if parsed.is_empty() or str(parsed["name"]) != "":
		return null
	return _compare(_progression.deepest_floor(),
			str(parsed["op"]), int(parsed["value"]))


## quest:<quest id>:<state> — the quest's state in the unit:
## active (accepted and running), offered (on the board), or
## inactive (neither). A malformed tail is not this family's
## key (null).
func _key_quest_state(key: String) -> Variant:
	if _quests == null:
		return null
	var rest := key.substr("quest:".length())
	var split := rest.rfind(":")
	if split <= 0:
		return null
	var quest_id := rest.left(split)
	var state := rest.substr(split + 1)
	if not QUEST_STATES.has(state):
		return null
	var active := _quest_in(_quests.active_quests(), quest_id)
	var offered := _quest_in(_quests.offered(), quest_id)
	match state:
		"active":
			return active
		"offered":
			return offered
		_:
			return not active and not offered


## quest-progress:<quest id><op><n> — the active quest's
## progress count; a quest that is not active stands at 0.
func _key_quest_progress(key: String) -> Variant:
	if _quests == null:
		return null
	var parsed := _parse_numeric_tail(key.substr("quest-progress:".length()))
	if parsed.is_empty():
		return null
	var have := 0
	for record in _quests.active_quests():
		if str((record as Dictionary).get("id", "")) == str(parsed["name"]):
			have = int((record as Dictionary).get("have", 0))
	return _compare(have, str(parsed["op"]), int(parsed["value"]))


func _quest_in(records: Array, quest_id: String) -> bool:
	for record in records:
		if typeof(record) == TYPE_DICTIONARY \
				and str((record as Dictionary).get("id", "")) == quest_id:
			return true
	return false


## Parse a "<name><op><int>" tail (the name may be empty, for
## the deepest-floor family). Returns {name, op, value}, or an
## empty Dictionary when the tail is not of that shape.
static func _parse_numeric_tail(tail: String) -> Dictionary:
	for op in NUMERIC_OPS:
		var at := tail.find(op)
		if at >= 0:
			var value_text := tail.substr(at + op.length())
			if value_text.is_valid_int():
				return {"name": tail.left(at), "op": op,
					"value": int(value_text)}
	return {}


static func _compare(actual: int, op: String, target: int) -> bool:
	match op:
		"==":
			return actual == target
		"!=":
			return actual != target
		"<":
			return actual < target
		"<=":
			return actual <= target
		">":
			return actual > target
		">=":
			return actual >= target
	return false


# --- The evaluator ------------------------------------------------------------

## Resolve a content key: a defined condition id means that
## condition (its tree, walked against the open character's
## facts); any other key is the game's own, resolved through
## the registry. This one door serves dialog `when`s, scene
## triggers, and every other keyhole the design names.
func evaluate_key(key: String) -> bool:
	if _conditions.has(key):
		return _eval_node(_conditions[key], "condition '%s'" % key)
	return resolve_game_key(key)


## Walk a condition tree directly (the checks' door, and any
## system holding an authored tree of its own).
func evaluate_tree(node: Variant) -> bool:
	return _eval_node(node, "the tree given")


func _eval_node(node: Variant, where: String) -> bool:
	if typeof(node) != TYPE_DICTIONARY or (node as Dictionary).is_empty():
		_add_problem("condition evaluation: %s holds a node that is not a condition" % where)
		return false
	var dict: Dictionary = node
	var shapes: Array[String] = []
	for key in dict.keys():
		if ConditionVocabulary.SHAPE_KEYS.has(str(key)):
			shapes.append(str(key))
	if shapes.size() != 1:
		_add_problem("condition evaluation: a node in %s carries %d shapes — a node is one shape only"
				% [where, shapes.size()])
		return false
	for key in dict.keys():
		if not ConditionVocabulary.SHAPE_KEYS.has(str(key)) \
				and not ConditionVocabulary.FLAG_COMPANIONS.has(str(key)):
			_add_problem("condition evaluation: a node in %s carries the unknown key '%s'"
					% [where, str(key)])
			return false
	match shapes[0]:
		"all":
			var children: Variant = dict["all"]
			if typeof(children) != TYPE_ARRAY or (children as Array).is_empty():
				_add_problem("condition evaluation: an 'all' node in %s is empty or not a list" % where)
				return false
			for child in children:
				if not _eval_node(child, where):
					return false
			return true
		"any":
			var children: Variant = dict["any"]
			if typeof(children) != TYPE_ARRAY or (children as Array).is_empty():
				_add_problem("condition evaluation: an 'any' node in %s is empty or not a list" % where)
				return false
			for child in children:
				if _eval_node(child, where):
					return true
			return false
		"not":
			return not _eval_node(dict["not"], where)
		"flag":
			return _eval_flag(dict, where)
		"history":
			return _eval_history(dict["history"], where)
		"key":
			if typeof(dict["key"]) != TYPE_STRING:
				_add_problem("condition evaluation: a 'key' leaf in %s does not name a key" % where)
				return false
			return resolve_game_key(str(dict["key"]))
		"picked":
			return _eval_picked(dict["picked"], where)
	return false


func _eval_flag(dict: Dictionary, where: String) -> bool:
	if typeof(dict["flag"]) != TYPE_STRING:
		_add_problem("condition evaluation: a 'flag' leaf in %s does not name a flag" % where)
		return false
	var flag_id := str(dict["flag"])
	var has_stage := dict.has("stage")
	var has_at := dict.has("at")
	if has_stage and has_at:
		_add_problem("condition evaluation: a flag leaf in %s carries both 'stage' and 'at' — one shape only" % where)
		return false
	if not _flags.has(flag_id):
		_add_problem("condition evaluation: a flag leaf in %s names '%s', which the flag catalog does not carry"
				% [where, flag_id])
		return false
	if not has_stage and not has_at:
		return is_flag_set(flag_id)
	if not is_stage_flag(flag_id):
		_add_problem("condition evaluation: a flag leaf in %s reads a stage of '%s', a plain flag" % [where, flag_id])
		return false
	var stages: Array = _flags[flag_id]["stages"]
	var wanted := str(dict["stage"]) if has_stage else str(dict["at"])
	var wanted_index := stages.find(wanted)
	if wanted_index < 0:
		_add_problem("condition evaluation: a flag leaf in %s names stage '%s', which flag '%s' does not have"
				% [where, wanted, flag_id])
		return false
	var current := flag_stage(flag_id)
	var current_index := stages.find(current) if current != "" else -1
	if has_at:
		return current_index == wanted_index
	return current_index >= wanted_index


func _eval_history(leaf: Variant, where: String) -> bool:
	if typeof(leaf) != TYPE_DICTIONARY:
		_add_problem("condition evaluation: a 'history' leaf in %s is not a record" % where)
		return false
	var row: Dictionary = leaf
	for field in ["rel", "interaction", "from", "to"]:
		if typeof(row.get(field)) != TYPE_STRING:
			_add_problem("condition evaluation: a 'history' leaf in %s is missing its '%s'" % [where, field])
			return false
	var times := 1
	if row.has("times"):
		var raw: Variant = row["times"]
		if (typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT) or int(raw) < 1:
			_add_problem("condition evaluation: a 'history' leaf in %s carries a 'times' that is not a count of 1 or more" % where)
			return false
		times = int(raw)
	var relation_id := str(row["rel"])
	if not _relations.has(relation_id):
		_add_problem("condition evaluation: a 'history' leaf in %s names relation '%s', which the relation catalog does not carry"
				% [where, relation_id])
		return false
	var declared: Array = (_relations[relation_id] as Dictionary).get(
			"interactions", [])
	if not declared.has(str(row["interaction"])):
		_add_problem("condition evaluation: a 'history' leaf in %s names interaction '%s', which relation '%s' does not declare"
				% [where, str(row["interaction"]), relation_id])
		return false
	return interaction_tally(relation_id, str(row["interaction"]),
			str(row["from"]), str(row["to"])) >= times


## A `picked` leaf (the dialogue decisions design, DD PRs
## #315/#326): {picked: {subject, decision, option}} holds
## when the open character picked that option at that decision
## of that subject's dialog. The leaf's references are checked
## against the authored dialog (through the bound reader, the
## one door — the same references `dd check` validates at
## authoring time); the FACT is the dialogue service's, asked
## through the door it registered. An undeclared decision or
## option is a catalog problem in plain words, answered false
## — never a silent miss.
func _eval_picked(leaf: Variant, where: String) -> bool:
	if typeof(leaf) != TYPE_DICTIONARY:
		_add_problem("condition evaluation: a 'picked' leaf in %s is not a record" % where)
		return false
	var row: Dictionary = leaf
	for field in ["subject", "decision", "option"]:
		if typeof(row.get(field)) != TYPE_STRING or str(row.get(field, "")).is_empty():
			_add_problem("condition evaluation: a 'picked' leaf in %s is missing its '%s'" % [where, field])
			return false
	var declared := _picked_declaration_problems(row, where, "condition evaluation: ")
	if not declared.is_empty():
		for problem in declared:
			_add_problem(problem)
		return false
	if not _picked_facts.is_valid():
		_add_problem("condition evaluation: a 'picked' leaf in %s cannot be answered — no dialogue source is registered to say what was picked" % where)
		return false
	return bool(_picked_facts.call(str(row["subject"]),
			str(row["decision"]), str(row["option"])))


## The declaration half of a picked leaf's checks, shared by
## the load-time walk and evaluation: the leaf's subject must
## be a type/id reference the export carries, its dialog must
## declare the named decision, and the decision must offer the
## named option. With no reader bound there is nothing to
## check against and this half passes unchecked — the catalogs
## then came from somewhere other than the one door, and
## DepthDriver's `dd check` remains the authoring-side half of
## the bargain. `prefix` phrases the problems for the caller
## (the load walk and evaluation word theirs alike but apart).
func _picked_declaration_problems(row: Dictionary, where: String,
		prefix: String) -> Array[String]:
	var problems: Array[String] = []
	if _reader == null:
		return problems
	var subject_ref := str(row.get("subject", ""))
	var parts := subject_ref.split("/")
	if parts.size() != 2 or parts[0].is_empty() or parts[1].is_empty():
		problems.append("%sa 'picked' leaf in %s names subject '%s', which is not a type/id reference"
				% [prefix, where, subject_ref])
		return problems
	var doc := _reader.get_subject(parts[0], parts[1])
	if doc.is_empty():
		problems.append("%sa 'picked' leaf in %s names subject '%s', which the export does not carry"
				% [prefix, where, subject_ref])
		return problems
	var declared := _dialog_decisions(doc)
	var decision := str(row.get("decision", ""))
	if not declared.has(decision):
		problems.append("%sa 'picked' leaf in %s names decision '%s', which the dialog of '%s' does not declare"
				% [prefix, where, decision, subject_ref])
		return problems
	if not (declared[decision] as Array).has(str(row.get("option", ""))):
		problems.append("%sa 'picked' leaf in %s names option '%s', which decision '%s' of '%s' does not offer"
				% [prefix, where, str(row.get("option", "")), decision, subject_ref])
	return problems


## A subject document's authored dialog decisions, read from
## its dialog section (the decisions/options tables ride the
## section; the lifted `dialog` key stays the lines list):
## {decision id: [option ids, in authored order]}. An empty
## Dictionary when the subject declares no decisions.
func _dialog_decisions(doc: Dictionary) -> Dictionary:
	var declared: Dictionary = {}
	var sections: Dictionary = doc.get("sections", {})
	var dialog: Dictionary = sections.get("dialog", {})
	var data: Dictionary = dialog.get("data", {})
	for entry in (data.get("decisions", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			var id := str((entry as Dictionary).get("id", ""))
			if not id.is_empty() and not declared.has(id):
				declared[id] = []
	for entry in (data.get("options", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			var row: Dictionary = entry
			var decision := str(row.get("decision", ""))
			var id := str(row.get("id", ""))
			if declared.has(decision) and not id.is_empty():
				(declared[decision] as Array).append(id)
	return declared


## The load-time mirror of the evaluator: the same shape rules
## plus the catalog checks the design assigns to validation —
## every flag and stage a tree names exists, every relation
## and interaction exists, every decision and option a
## {picked:} leaf names is declared in its subject's dialog,
## and no {key:} leaf names a defined condition (conditions
## do not build on other conditions).
## (The subject-end checks on history leaves — the named
## subjects exist and sit at the relation's declared ends —
## are DepthDriver's `dd check` half of the bargain: the
## exported catalogs carry the relation's ends, but the
## subjects a leaf names are content the check there already
## validated; this walk covers the shapes and the catalog
## names.)
func _validate_node(node: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if typeof(node) != TYPE_DICTIONARY or (node as Dictionary).is_empty():
		problems.append("%s holds a node that is not a condition" % where)
		return problems
	var dict: Dictionary = node
	var shapes: Array[String] = []
	for key in dict.keys():
		if ConditionVocabulary.SHAPE_KEYS.has(str(key)):
			shapes.append(str(key))
		elif not ConditionVocabulary.FLAG_COMPANIONS.has(str(key)):
			problems.append("%s carries the unknown key '%s' — a node is one shape only" % [where, str(key)])
	if shapes.size() != 1:
		problems.append("%s carries %d shapes — a node is one shape only" % [where, shapes.size()])
		return problems
	match shapes[0]:
		"all", "any":
			var children: Variant = dict[shapes[0]]
			if typeof(children) != TYPE_ARRAY or (children as Array).is_empty():
				problems.append("an '%s' node in %s is empty or not a list" % [shapes[0], where])
			else:
				for child in children:
					problems.append_array(_validate_node(child, where))
		"not":
			problems.append_array(_validate_node(dict["not"], where))
		"flag":
			if typeof(dict["flag"]) != TYPE_STRING:
				problems.append("a 'flag' leaf in %s does not name a flag" % where)
			else:
				var flag_id := str(dict["flag"])
				if dict.has("stage") and dict.has("at"):
					problems.append("a flag leaf in %s carries both 'stage' and 'at' — one shape only" % where)
				if not _flags.has(flag_id):
					problems.append("a flag leaf in %s names '%s', which the flag catalog does not carry" % [where, flag_id])
				elif dict.has("stage") or dict.has("at"):
					if not is_stage_flag(flag_id):
						problems.append("a flag leaf in %s reads a stage of '%s', a plain flag" % [where, flag_id])
					else:
						var wanted := str(dict["stage"]) if dict.has("stage") else str(dict["at"])
						if not (_flags[flag_id]["stages"] as Array).has(wanted):
							problems.append("a flag leaf in %s names stage '%s', which flag '%s' does not have"
									% [where, wanted, flag_id])
		"history":
			var leaf: Variant = dict["history"]
			if typeof(leaf) != TYPE_DICTIONARY:
				problems.append("a 'history' leaf in %s is not a record" % where)
			else:
				var row: Dictionary = leaf
				for field in ["rel", "interaction", "from", "to"]:
					if typeof(row.get(field)) != TYPE_STRING:
						problems.append("a 'history' leaf in %s is missing its '%s'" % [where, field])
				if typeof(row.get("rel")) == TYPE_STRING and typeof(row.get("interaction")) == TYPE_STRING:
					if not _relations.has(str(row["rel"])):
						problems.append("a 'history' leaf in %s names relation '%s', which the catalog does not carry"
								% [where, str(row["rel"])])
					elif not is_known_interaction(str(row["rel"]), str(row["interaction"])):
						problems.append("a 'history' leaf in %s names interaction '%s', which relation '%s' does not declare"
								% [where, str(row["interaction"]), str(row["rel"])])
				if row.has("times"):
					var raw: Variant = row["times"]
					if (typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT) or int(raw) < 1:
						problems.append("a 'history' leaf in %s carries a 'times' that is not a count of 1 or more" % where)
		"key":
			if typeof(dict["key"]) != TYPE_STRING:
				problems.append("a 'key' leaf in %s does not name a key" % where)
			elif _conditions.has(str(dict["key"])):
				problems.append("a 'key' leaf in %s names the defined condition '%s' — conditions do not build on other conditions"
						% [where, str(dict["key"])])
		"picked":
			var leaf: Variant = dict["picked"]
			if typeof(leaf) != TYPE_DICTIONARY:
				problems.append("a 'picked' leaf in %s is not a record" % where)
			else:
				var row: Dictionary = leaf
				var whole := true
				for field in ["subject", "decision", "option"]:
					if typeof(row.get(field)) != TYPE_STRING \
							or str(row.get(field, "")).is_empty():
						problems.append("a 'picked' leaf in %s is missing its '%s'" % [where, field])
						whole = false
				if whole:
					problems.append_array(
							_picked_declaration_problems(row, where, ""))
	return problems


func _door_ready(door: String) -> bool:
	if _save == null:
		_add_problem("%s refused: the story service is not bound" % door)
		return false
	if _character_id == "":
		_add_problem("%s refused: story state is not open on a character" % door)
		return false
	return true


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("StoryService: " + problem)

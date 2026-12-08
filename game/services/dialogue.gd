class_name DialogueService
extends RefCounted

## The dialogue service (design/world/story-and-dialogue.md,
## CM-world-story-and-dialogue).
##
## Owns the dialogue RUNTIME: the tree walk, condition
## evaluation over game state, the talk pools' ambient layer,
## and the dialogue state — flags, recorded choices, node
## visits, pool rotation — in the `dialogue` domain store.
## Presentation is NOT here: the service yields lines and
## choices (speaker + resolved text), and a presentation
## surface (game/menus/dialogue_box.gd) renders them over
## flow's modal stack. The runtime never touches a node tree
## of Controls, and the presentation never walks a tree.
##
## THE TREE FORMAT IS THE GAME-SIDE RUNTIME CONTRACT
## (game/dialogue/dialogue_record.gd). Dialogue trees are
## DepthDriver story content; the DD-side representation is
## DepthDriver's own design, and the export/ingest step maps
## it onto this contract when content flows (Phase 5). Trees
## arrive here as records through register_tree() — from the
## export reader then, from fixture files in the checks now.
## This service settles nothing about the DD-side format.
##
## WHERE THE STATE LIVES, and why: flags, prior choices, and
## visits are PER-CHARACTER CAMPAIGN facts — "Ikael remembers
## how you greeted her" is a fact about THIS delver's
## campaign, not about the profile (save.md: everything is
## per-character; story-and-dialogue.md's open question —
## "how branch state persists in the save (the save doc's
## store discipline applies)" — is answered by that
## discipline). So the state is a domain store like every
## other system's: registered with the save service, loaded
## on character open, persisted on every change. It does NOT
## live in the campaign session: the session holds the LIVE
## RUN state, and dialogue state must survive the run's end —
## a flag set in the hub before a delve and read after it is
## exactly the re-visit case. The store is the dialogue
## system's own (one store per domain, owned by its domain's
## service), not a corner of the quest or character stores.
##
## CONDITIONS are data over a closed vocabulary
## (DialogueRecord): flags and choices from this store, quest
## state and progress from the quest service's own reads,
## skill levels (PERMANENT levels only — the gathering gate
## discipline) and deepest floor from the progression record,
## visit counts from this store. Evaluation reads only
## through the bound services' doors, and only for the
## character they are open on — another character's standing
## never opens this one's branches (the hub service's
## milestone discipline). A condition the vocabulary cannot
## express fails at tree VALIDATION, never silently at
## runtime; a condition whose service is unbound reads the
## entrance state (no quests, base levels, floor 1), so a
## tree walked in a check or a partial composition degrades
## honestly rather than inventing standing.
##
## VALIDATION at registration: a tree whose shape fails
## (DialogueRecord.validate_tree) is REFUSED — not registered,
## its problems recorded. Line keys missing from the string
## tables are a DATA PROBLEM, counted in problems() like every
## other missing key (the loc layer's own discipline: the key
## renders visibly, the gap is counted, nothing is silent) —
## the tree still registers, because a missing translation is
## the pipeline's normal state and must not block a walk.
## UNREACHABLE nodes are REPORTED (registration result +
## tree_report()), never refused: authored trees may carry
## dormant branches whose triggers live outside this tree.
##
## THE WALK: one conversation at a time (the modal
## discipline — a second start while one is active refuses).
## Arriving at a node: its conditions are evaluated; unmet,
## the walk follows the node's `else` (chains of conditional
## nodes resolve until a presentable node or the end). A
## presented node counts a visit, applies its set_flags,
## notes its quest events, and yields its line. Choices are
## offered only when their conditions hold. Taking a choice
## applies its set_flags, records its `record` id, and walks
## on. A node with no exit ends the conversation after its
## line is advanced past.
##
## THE TALK POOLS are the doc's ambient layer, carried with
## no redesign: a once-line on the first Talk ever, then
## rotation through lines not yet seen this cycle; when the
## cycle completes it restarts WITHOUT repeating the last
## line first. Rotation is sequential in the pool's listed
## order — the doc settles the seen/cycle discipline, not an
## order within the cycle, and sequential is the reading that
## keeps the state a simple seen-set (stated here, as the
## doc leaves it open). Pool state persists in the store,
## per the doc ("persistence of the pool state in the save").

const STORE_ID := "dialogue"
const STORE_VERSION := 1

var _save: SaveService
var _loc: LocService
var _quests: QuestService = null
var _progression: ProgressionService = null

var _trees: Dictionary = {}
var _tree_order: Array[String] = []
var _pools: Dictionary = {}
var _pool_order: Array[String] = []
var _unreachable: Dictionary = {}

var _character_id := ""
var _state: Dictionary = {}
var _active_tree := ""
var _active_node := ""
var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the save service (its
## domain store) and the localization leaf (every line and
## choice resolves through the one string door).
func bind(save: SaveService, loc: LocService) -> void:
	_save = save
	_loc = loc


## The quest service: quest_state / quest_progress conditions
## read its unit, and a node's note_events are noted into it.
## Without the binding, quest conditions read "inactive" / 0
## and noted events are recorded as problems, never dropped
## silently.
func bind_quests(quests: QuestService) -> void:
	_quests = quests


## The progression service: skill_level (permanent) and
## deepest_floor conditions read its record, for the
## character it is open on only.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## Register the dialogue domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("dialogue service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(),
			Callable(DialogueRecord, "validate_store"))


static func default_state() -> Dictionary:
	return {"flags": {}, "choices": {}, "visits": {}, "pools": {}}


func problems() -> Array[String]:
	return _problems.duplicate()


## Drain the event outbox: the events operations have emitted
## since the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


# --- Character lifecycle ----------------------------------------------

## Open a character's dialogue state: load the domain store
## through the save service's normal discipline and make it
## current. A refused (below-floor) save refuses here too.
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("dialogue service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("dialogue store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("dialogue save for %s refused: %s"
				% [character_id, str(result.get("problems", []))])
		return false
	_character_id = character_id
	_state = (result["data"] as Dictionary).duplicate(true)
	_active_tree = ""
	_active_node = ""
	return true


## Persist the store and close it out. An active conversation
## does not survive the close — conversations are live state,
## the flags and choices they set are already persisted.
func close_character() -> bool:
	if _character_id == "":
		return true
	var ok := _persist()
	_character_id = ""
	_state = {}
	_active_tree = ""
	_active_node = ""
	return ok


func is_open() -> bool:
	return _character_id != ""


func character_id() -> String:
	return _character_id


func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	if not _save.save_store(STORE_ID, _state, _character_id):
		_add_problem("dialogue state for %s failed to persist" % _character_id)
		return false
	return true


# --- Registration -------------------------------------------------------

## Register one tree record. Returns {"status": "registered",
## "tree": id, "unreachable": [...]} or {"status": "refused",
## "problems": [...]} — a malformed tree is never registered.
## Missing line keys are recorded as data problems (see the
## header) without refusing the tree.
func register_tree(tree: Dictionary) -> Dictionary:
	var problems := DialogueRecord.validate_tree(tree)
	if not problems.is_empty():
		for problem in problems:
			_add_problem("tree refused: %s" % problem)
		return {"status": "refused", "problems": problems}
	var tree_id := str(tree["id"])
	if _trees.has(tree_id):
		_add_problem("tree refused: id '%s' is already registered" % tree_id)
		return {"status": "refused",
			"problems": ["tree id '%s' is already registered" % tree_id]}
	_trees[tree_id] = tree.duplicate(true)
	_tree_order.append(tree_id)
	_unreachable[tree_id] = DialogueRecord.unreachable_nodes(tree)
	_check_line_keys(DialogueRecord.line_keys_of(tree), "tree '%s'" % tree_id)
	return {"status": "registered", "tree": tree_id,
		"unreachable": (_unreachable[tree_id] as Array).duplicate()}


## Register one talk pool record, the same discipline as
## register_tree.
func register_pool(pool: Dictionary) -> Dictionary:
	var problems := DialogueRecord.validate_pool(pool)
	if not problems.is_empty():
		for problem in problems:
			_add_problem("pool refused: %s" % problem)
		return {"status": "refused", "problems": problems}
	var pool_id := str(pool["id"])
	if _pools.has(pool_id):
		_add_problem("pool refused: id '%s' is already registered" % pool_id)
		return {"status": "refused",
			"problems": ["pool id '%s' is already registered" % pool_id]}
	_pools[pool_id] = pool.duplicate(true)
	_pool_order.append(pool_id)
	_check_line_keys(DialogueRecord.pool_line_keys(pool), "pool '%s'" % pool_id)
	return {"status": "registered", "pool": pool_id}


func _check_line_keys(keys: Array[String], where: String) -> void:
	if _loc == null:
		return
	for key in keys:
		if not _loc.has(key):
			_add_problem("%s: line key '%s' is missing from the string tables"
					% [where, key])


func tree_ids() -> Array[String]:
	return _tree_order.duplicate()


func pool_ids() -> Array[String]:
	return _pool_order.duplicate()


func has_tree(tree_id: String) -> bool:
	return _trees.has(tree_id)


## The registration report for one tree: its unreachable
## nodes (reported, never refused — see the header).
func tree_report(tree_id: String) -> Dictionary:
	if not _trees.has(tree_id):
		return {}
	return {"tree": tree_id,
		"unreachable": (_unreachable.get(tree_id, []) as Array).duplicate()}


# --- State reads ---------------------------------------------------------

## One dialogue flag's value, or `fallback` when unset.
func flag(name: String, fallback: Variant = null) -> Variant:
	return (_state.get("flags", {}) as Dictionary).get(name, fallback)


func flags() -> Dictionary:
	return (_state.get("flags", {}) as Dictionary).duplicate(true)


## Whether a choice id has been recorded (taken at least once).
func choice_made(name: String) -> bool:
	return int((_state.get("choices", {}) as Dictionary).get(name, 0)) > 0


## How many times a node has been presented, across every
## conversation of this character's campaign.
func visit_count(tree_id: String, node_id: String) -> int:
	return int((_state.get("visits", {}) as Dictionary).get(
			"%s/%s" % [tree_id, node_id], 0))


# --- Condition evaluation ---------------------------------------------------

## Evaluate one (already validated) condition against the
## bound services and this store. Public so checks and tools
## can probe the vocabulary directly; the walk uses it too.
func evaluate(condition: Dictionary) -> bool:
	match str(condition.get("field", "")):
		DialogueRecord.FIELD_FLAG:
			return _eval_flag(condition)
		DialogueRecord.FIELD_CHOICE:
			match str(condition.get("op", "")):
				"made":
					return choice_made(str(condition.get("name", "")))
				"not_made":
					return not choice_made(str(condition.get("name", "")))
		DialogueRecord.FIELD_QUEST_STATE:
			return _quest_state(str(condition.get("quest", ""))) \
					== str(condition.get("value", ""))
		DialogueRecord.FIELD_QUEST_PROGRESS:
			return _compare(_quest_progress(str(condition.get("quest", ""))),
					str(condition.get("op", "")), int(condition.get("value", 0)))
		DialogueRecord.FIELD_SKILL_LEVEL:
			return _compare(_skill_level(str(condition.get("track", ""))),
					str(condition.get("op", "")), int(condition.get("value", 0)))
		DialogueRecord.FIELD_DEEPEST_FLOOR:
			return _compare(_deepest_floor(),
					str(condition.get("op", "")), int(condition.get("value", 0)))
		DialogueRecord.FIELD_VISIT_COUNT:
			return _compare(visit_count(str(condition.get("tree", "")),
					str(condition.get("node", ""))),
					str(condition.get("op", "")), int(condition.get("value", 0)))
	return false


## All conditions in a list must hold (an absent list holds).
func evaluate_all(conditions: Variant) -> bool:
	if typeof(conditions) != TYPE_ARRAY:
		return true
	for condition in conditions:
		if not evaluate(condition):
			return false
	return true


func _eval_flag(condition: Dictionary) -> bool:
	var name := str(condition.get("name", ""))
	var flags_dict: Dictionary = _state.get("flags", {})
	match str(condition.get("op", "")):
		"is_true":
			return flags_dict.has(name) and _truthy(flags_dict[name])
		"is_false":
			return not flags_dict.has(name) or not _truthy(flags_dict[name])
		"equals":
			return flags_dict.has(name) and _scalar_equals(flags_dict[name],
					condition.get("value"))
	return false


## A flag value's truth: booleans as themselves, numbers as
## non-zero, strings as non-empty. An unset flag is falsy
## (the callers check has() first where it matters).
func _truthy(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return bool(value)
		TYPE_INT, TYPE_FLOAT:
			return float(value) != 0.0
		TYPE_STRING:
			return str(value) != ""
	return value != null


## Scalar equality across the JSON boundary: a stored 1 and a
## condition's 1.0 are the same number; true is not 1.
func _scalar_equals(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_BOOL or typeof(b) == TYPE_BOOL:
		return typeof(a) == typeof(b) and a == b
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		return float(a) == float(b)
	return a == b


func _compare(actual: int, op: String, value: int) -> bool:
	match op:
		"==":
			return actual == value
		"!=":
			return actual != value
		"<":
			return actual < value
		"<=":
			return actual <= value
		">":
			return actual > value
		">=":
			return actual >= value
	return false


## The quest's state, read from the quest service's unit for
## the character it is open on (this service's character —
## another character's unit is never read).
func _quest_state(quest_id: String) -> String:
	if _quests == null or not _quests.is_open() \
			or _quests.character_id() != _character_id:
		return DialogueRecord.QUEST_STATE_INACTIVE
	for quest in _quests.active_quests():
		if str((quest as Dictionary).get("id", "")) == quest_id:
			return DialogueRecord.QUEST_STATE_ACTIVE
	for quest in _quests.offered():
		if str((quest as Dictionary).get("id", "")) == quest_id:
			return DialogueRecord.QUEST_STATE_OFFERED
	return DialogueRecord.QUEST_STATE_INACTIVE


func _quest_progress(quest_id: String) -> int:
	if _quests == null or not _quests.is_open() \
			or _quests.character_id() != _character_id:
		return 0
	for quest in _quests.active_quests():
		if str((quest as Dictionary).get("id", "")) == quest_id:
			return int((quest as Dictionary).get("have", 0))
	return 0


## The character's PERMANENT level in a track, read only when
## progression is open on this character; otherwise the base
## level, 1 (progression's own never-below-1 rule).
func _skill_level(track: String) -> int:
	if _progression == null or _character_id == "" \
			or _progression.character_id() != _character_id:
		return 1
	return _progression.permanent_level(track)


## The character's deepest floor, same discipline (floor 1 at
## the entrance state).
func _deepest_floor() -> int:
	if _progression == null or _character_id == "" \
			or _progression.character_id() != _character_id:
		return 1
	return _progression.deepest_floor()


# --- The walk ---------------------------------------------------------------

func is_active() -> bool:
	return _active_tree != ""


func active_tree() -> String:
	return _active_tree


## Start a conversation on a tree. Refuses (a plain-words
## record) when a conversation is already active, the state
## is not open, or the tree is unknown. On success the walk
## arrives at the first presentable node and current()
## yields its line.
func start(tree_id: String) -> Dictionary:
	if not is_open():
		return _refuse("start refused: the dialogue state is not open on a character")
	if is_active():
		return _refuse("start refused: a conversation on '%s' is already active"
				% _active_tree)
	if not _trees.has(tree_id):
		return _refuse("start refused: unknown dialogue tree '%s'" % tree_id)
	_active_tree = tree_id
	_active_node = ""
	_emit({"event": DialogueRecord.EVENT_CONVERSATION_STARTED, "tree": tree_id})
	var landed := _arrive(str((_trees[tree_id] as Dictionary)["start"]))
	if not landed:
		_end_conversation("no_presentable_node")
		return {"status": "ended", "tree": tree_id,
			"reason": "no presentable node"}
	return {"status": "started", "tree": tree_id, "node": _active_node}


## The current presentation: {active, tree, node, speaker,
## line_key, text, choices: [{index, line_key, text}], end:
## whether advancing from here ends the conversation}. With
## no conversation active, {active: false}.
func current() -> Dictionary:
	if not is_active():
		return {"active": false}
	var node := _node(_active_node)
	var choices: Array = []
	var offered := _offered_choices(node)
	for i in offered.size():
		var choice: Dictionary = offered[i]
		choices.append({"index": i,
			"line_key": str(choice.get("line", "")),
			"text": _loc.text(str(choice.get("line", ""))) if _loc != null else str(choice.get("line", ""))})
	return {"active": true, "tree": _active_tree, "node": _active_node,
		"speaker": str(node.get("speaker", "")),
		"line_key": str(node.get("line", "")),
		"text": _loc.text(str(node.get("line", ""))) if _loc != null else str(node.get("line", "")),
		"choices": choices,
		"end": offered.is_empty() and str(node.get("next", "")) == ""}


## Advance past the current line (a node with a `next` and no
## choices). Refuses on a choice node — the player must
## choose — and with no conversation active.
func advance() -> Dictionary:
	if not is_active():
		return _refuse("advance refused: no conversation is active")
	var node := _node(_active_node)
	if not _offered_choices(node).is_empty():
		return _refuse("advance refused: '%s' waits on a choice" % _active_node)
	var next := str(node.get("next", ""))
	if next == "":
		_end_conversation("completed")
		return {"status": "ended", "tree": _active_tree}
	if not _arrive(next):
		_end_conversation("no_presentable_node")
		return {"status": "ended", "tree": _active_tree,
			"reason": "no presentable node"}
	return {"status": "advanced", "tree": _active_tree, "node": _active_node}


## Take the choice at `index` in current()'s offered list:
## its set_flags apply, its `record` id is recorded, and the
## walk arrives at its target.
func choose(index: int) -> Dictionary:
	if not is_active():
		return _refuse("choice refused: no conversation is active")
	var node := _node(_active_node)
	var offered := _offered_choices(node)
	if index < 0 or index >= offered.size():
		return _refuse("choice refused: no choice at index %d on '%s'"
				% [index, _active_node])
	var choice: Dictionary = offered[index]
	_apply_set_flags(choice.get("set_flags"), "choice on '%s'" % _active_node)
	var record := str(choice.get("record", ""))
	if record != "":
		var counts: Dictionary = _state["choices"]
		counts[record] = int(counts.get(record, 0)) + 1
		_emit({"event": DialogueRecord.EVENT_CHOICE_MADE, "tree": _active_tree,
			"node": _active_node, "choice": record})
	_persist()
	if not _arrive(str(choice["to"])):
		_end_conversation("no_presentable_node")
		return {"status": "ended", "tree": _active_tree,
			"reason": "no presentable node"}
	return {"status": "chose", "tree": _active_tree, "node": _active_node,
		"choice": record}


## End the active conversation from outside (the player
## walks away; the presentation's close door). State the
## conversation already set stays set — flags are facts the
## moment they land, not a transaction the walk rolls back.
func end_conversation() -> Dictionary:
	if not is_active():
		return _refuse("end refused: no conversation is active")
	_end_conversation("walked_away")
	return {"status": "ended", "tree": _active_tree}


func _end_conversation(reason: String) -> void:
	var tree := _active_tree
	_active_tree = ""
	_active_node = ""
	_emit({"event": DialogueRecord.EVENT_CONVERSATION_ENDED,
		"tree": tree, "reason": reason})


func _node(node_id: String) -> Dictionary:
	var tree: Dictionary = _trees.get(_active_tree, {})
	return ((tree.get("nodes", {}) as Dictionary).get(node_id, {}) as Dictionary).duplicate(true)


## The node's choices whose conditions hold, in listed order.
func _offered_choices(node: Dictionary) -> Array:
	var offered: Array = []
	for choice in node.get("choices", []):
		if evaluate_all((choice as Dictionary).get("conditions")):
			offered.append(choice)
	return offered


## Arrive at a node: resolve conditional nodes through their
## `else` chain until a presentable node is found, then
## present it (visit counted, set_flags applied, quest
## events noted, state persisted). Returns false when the
## chain runs out (an `else` chain that ends the
## conversation — an else naming an end-shaped node is the
## author's tool for it; a chain that loops is refused by
## the step bound and recorded).
func _arrive(node_id: String) -> bool:
	var table: Dictionary = (_trees[_active_tree] as Dictionary)["nodes"]
	var guard := 0
	var at := node_id
	while at != "" and table.has(at):
		guard += 1
		if guard > 64:
			_add_problem("tree '%s': conditional chain from '%s' does not settle"
					% [_active_tree, node_id])
			return false
		var node: Dictionary = table[at]
		if evaluate_all(node.get("conditions")):
			_active_node = at
			_present(node)
			return true
		at = str(node.get("else", ""))
	return false


## Present a node: the visit counts, its flags land, its
## quest events are noted — in that order, so the node's own
## conditions were the only reads of the state it changes.
func _present(node: Dictionary) -> void:
	var visits: Dictionary = _state["visits"]
	var key := "%s/%s" % [_active_tree, _active_node]
	visits[key] = int(visits.get(key, 0)) + 1
	_apply_set_flags(node.get("set_flags"), "node '%s'" % _active_node)
	for entry in node.get("note_events", []):
		var note: Dictionary = entry
		if _quests != null and _quests.is_open() \
				and _quests.character_id() == _character_id:
			_quests.note_event(str(note.get("event", "")),
					(note.get("payload", {}) as Dictionary).duplicate(true))
		else:
			_add_problem("node '%s': note_event '%s' had no open quest unit to note into"
					% [_active_node, str(note.get("event", ""))])
	_persist()


func _apply_set_flags(set_flags: Variant, where: String) -> void:
	if typeof(set_flags) != TYPE_DICTIONARY:
		return
	var flags_dict: Dictionary = _state["flags"]
	for flag in set_flags:
		flags_dict[str(flag)] = set_flags[flag]
		_emit({"event": DialogueRecord.EVENT_FLAG_SET, "tree": _active_tree,
			"flag": str(flag), "value": set_flags[flag], "where": where})


# --- Talk pools ---------------------------------------------------------------

## Talk to a pool: the ambient layer. Returns {status:
## "line", pool, speaker, line_key, text, kind} — kind "once"
## for the first-Talk-ever line, "pool" for a rotation line —
## or a refusal record. Rotation state persists in the store.
func talk(pool_id: String) -> Dictionary:
	if not is_open():
		return _refuse("talk refused: the dialogue state is not open on a character")
	if not _pools.has(pool_id):
		return _refuse("talk refused: unknown talk pool '%s'" % pool_id)
	var pool: Dictionary = _pools[pool_id]
	var pools_state: Dictionary = _state["pools"]
	var state: Dictionary = (pools_state.get(pool_id,
			{"seen": [], "last": -1, "once_done": false}) as Dictionary).duplicate(true)
	var once := str(pool.get("once", ""))
	if once != "" and not bool(state.get("once_done", false)):
		state["once_done"] = true
		pools_state[pool_id] = state
		_persist()
		return _talk_line(pool, once, "once")
	var lines: Array = pool["lines"]
	# The seen indices ride the store as JSON numbers, so a
	# reloaded state holds them as floats; normalize to ints
	# before any has() test (a float 1.0 is not the int 1 to
	# Array.has, and the rotation must not see a seen line as
	# unseen just because the state was reloaded).
	var seen: Array = []
	for entry in state.get("seen", []):
		seen.append(int(entry))
	var fresh_cycle := false
	if seen.size() >= lines.size():
		# The cycle restarts: every line is unseen again,
		# except the last line of the finished cycle may not
		# come first (the doc's restart rule).
		seen = []
		fresh_cycle = true
	var pick := -1
	for i in lines.size():
		if seen.has(i):
			continue
		if fresh_cycle and lines.size() > 1 \
				and i == int(state.get("last", -1)):
			continue
		pick = i
		break
	if pick == -1:
		# The restart exclusion took the only candidate (a
		# pool whose unseen lines are just the last one): the
		# first unseen line stands.
		for i in lines.size():
			if not seen.has(i):
				pick = i
				break
	seen.append(pick)
	state["seen"] = seen
	state["last"] = pick
	pools_state[pool_id] = state
	_persist()
	return _talk_line(pool, str(lines[pick]), "pool")


func _talk_line(pool: Dictionary, line_key: String, kind: String) -> Dictionary:
	_emit({"event": DialogueRecord.EVENT_TALK_LINE, "pool": str(pool["id"]),
		"line_key": line_key, "kind": kind})
	return {"status": "line", "pool": str(pool["id"]),
		"speaker": str(pool.get("speaker", "")),
		"line_key": line_key,
		"text": _loc.text(line_key) if _loc != null else line_key,
		"kind": kind}


func _emit(event: Dictionary) -> void:
	_events.append(event)


func _refuse(reason: String) -> Dictionary:
	_add_problem(reason)
	return {"status": "refused", "reason": reason}


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("DialogueService: " + problem)

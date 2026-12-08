class_name DialogueRecord
extends RefCounted

## The dialogue record shapes (design/world/story-and-dialogue.md,
## CM-world-story-and-dialogue).
##
## This module is the GAME-SIDE RUNTIME CONTRACT for dialogue
## content: the shape the dialogue service walks. It is not the
## DepthDriver-side representation. Dialogue trees are DepthDriver
## story content (story-and-dialogue.md: trees, their branching
## structure, and their text are content, and content comes from
## DepthDriver's export only); how DD represents a tree in its own
## records is DD-side design, and the export/ingest step maps that
## representation onto THIS shape when content flows. Nothing here
## settles anything about the DD-side format — this shape exists so
## the runtime can be built and proven against fixture trees now.
##
## A TREE: {id, start, nodes}. `nodes` maps node ids to nodes; the
## walk begins at `start`. Every NODE carries:
## - speaker: who speaks the line (a cast id — "ikael", "error").
## - line: the line's STRING KEY. Trees hold keys and structure;
##   the words live in the string tables (story-and-dialogue.md:
##   every dialogue line is a string in the localization layer,
##   referenced by its stable key). Raw text in a tree is invalid.
## - conditions (optional): a list of CONDITIONS (below), all of
##   which must hold for the walk to present this node. A node
##   with conditions MUST also carry `else`: the node the walk
##   goes to instead when they do not hold. Arrival never
##   dead-ends silently — the branch is data.
## - set_flags (optional): {flag: value} applied to the dialogue
##   state when the node is presented. Values are scalars
##   (bool / int / string).
## - note_events (optional): quest-vocabulary events noted into
##   the quest service when the node is presented, each
##   {event, payload} — dialogue is a world actor like any other
##   system, and quest progress is by notification only.
## - Exactly one exit:
##   - choices: a non-empty list of CHOICEs (the walk waits), or
##   - next: the node the walk advances to, or
##   - neither: the conversation ends after this line.
##
## A CHOICE: {line (a string key — choices are dialogue lines too),
## to (the node it leads to), conditions (optional — an unmet
## choice is not offered), set_flags (optional, applied when the
## choice is taken), record (optional — a choice id recorded in
## the dialogue state when taken, so later conditions can read
## that this choice was made, in this or any later conversation)}.
##
## A CONDITION is data — {field, op, ...} over a CLOSED
## vocabulary, never a code string. The fields are the facts the
## landed services can answer today:
## - flag {name, op}: a dialogue flag. Ops: is_true, is_false,
##   equals (with `value`, a scalar).
## - choice {name, op}: a recorded choice id. Ops: made, not_made.
## - quest_state {quest, op: is, value}: the quest's state in the
##   quest unit — "active", "offered", or "inactive" (neither).
##   Completion is not a state here: a completed quest leaves the
##   active list, so it reads "inactive"; a tree that must react
##   to a completion reacts to the quest_completed note or sets
##   its own flag when it hears of it. (Reading stated plainly
##   because the quest store keeps no completion history.)
## - quest_progress {quest, op, value}: the active quest's
##   progress count (`have`); an inactive quest reads 0.
## - skill_level {track, op, value}: the character's PERMANENT
##   level in a progression track — permanent, never the at-risk
##   total, the gathering tools' gate discipline: XP still at
##   risk in a run must not open dialogue the delver has not
##   banked the standing for.
## - deepest_floor {op, value}: the character's deepest floor
##   reached, from the progression record.
## - visit_count {tree, node, op, value}: how many times a node
##   has been presented (this tree's own visits, across
##   conversations — the re-visit is a first-class fact).
## Numeric ops: ==, !=, <, <=, >, >=. A condition naming a field
## outside this vocabulary, an op its field does not allow, or a
## malformed operand FAILS VALIDATION — loudly, at load — never
## silently false at runtime.
##
## A talk POOL (story-and-dialogue.md: the talk-pool machinery
## carries as the ambient layer, with no redesign): {id, speaker,
## once (optional — the line key that plays on the first Talk
## ever and never again), lines (the pool's line keys)}. Rotation
## and seen-tracking are the service's; the pool record is keys
## and structure, like a tree. The doc's pool description carries
## no per-line conditions, so pools have none — a pool line is
## ambient texture, and state-dependence is the trees' job.

## The condition fields (the closed vocabulary).
const FIELD_FLAG := "flag"
const FIELD_CHOICE := "choice"
const FIELD_QUEST_STATE := "quest_state"
const FIELD_QUEST_PROGRESS := "quest_progress"
const FIELD_SKILL_LEVEL := "skill_level"
const FIELD_DEEPEST_FLOOR := "deepest_floor"
const FIELD_VISIT_COUNT := "visit_count"
const CONDITION_FIELDS: Array[String] = [
	FIELD_FLAG, FIELD_CHOICE, FIELD_QUEST_STATE, FIELD_QUEST_PROGRESS,
	FIELD_SKILL_LEVEL, FIELD_DEEPEST_FLOOR, FIELD_VISIT_COUNT,
]

const NUMERIC_OPS: Array[String] = ["==", "!=", "<", "<=", ">", ">="]
const FLAG_OPS: Array[String] = ["is_true", "is_false", "equals"]
const CHOICE_OPS: Array[String] = ["made", "not_made"]

## The quest states a quest_state condition can name.
const QUEST_STATE_ACTIVE := "active"
const QUEST_STATE_OFFERED := "offered"
const QUEST_STATE_INACTIVE := "inactive"
const QUEST_STATES: Array[String] = [
	QUEST_STATE_ACTIVE, QUEST_STATE_OFFERED, QUEST_STATE_INACTIVE,
]

## Events the dialogue service itself emits on its outbox (the
## sibling services' dictionary style; the state-packet stream
## carries the same names where they overlap).
const EVENT_CONVERSATION_STARTED := "conversation_started"
const EVENT_CONVERSATION_ENDED := "conversation_ended"
const EVENT_CHOICE_MADE := "dialogue_choice_made"
const EVENT_FLAG_SET := "dialogue_flag_set"
const EVENT_TALK_LINE := "talk_line"


static func is_id(id: String) -> bool:
	return GearRecord.is_id(id)


static func _is_int_value(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return float(value) == floor(float(value))
	return false


static func _is_scalar(value: Variant) -> bool:
	return typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]


# --- Conditions ---------------------------------------------------------

## Validate one condition whole. `where` names the owning node /
## choice for the problem strings.
static func validate_condition(condition: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if typeof(condition) != TYPE_DICTIONARY:
		return ["%s: a condition is not a record" % where]
	var row: Dictionary = condition
	var field := str(row.get("field", ""))
	if not CONDITION_FIELDS.has(field):
		problems.append("%s: condition field '%s' is not in the vocabulary (%s)"
				% [where, field, ", ".join(CONDITION_FIELDS)])
		return problems
	var op := str(row.get("op", ""))
	match field:
		FIELD_FLAG:
			if not FLAG_OPS.has(op):
				problems.append("%s: flag condition op '%s' is not one of %s"
						% [where, op, ", ".join(FLAG_OPS)])
			if not is_id(str(row.get("name", ""))):
				problems.append("%s: flag condition names no flag" % where)
			if op == "equals" and not _is_scalar(row.get("value")):
				problems.append("%s: flag 'equals' needs a scalar value" % where)
		FIELD_CHOICE:
			if not CHOICE_OPS.has(op):
				problems.append("%s: choice condition op '%s' is not one of %s"
						% [where, op, ", ".join(CHOICE_OPS)])
			if not is_id(str(row.get("name", ""))):
				problems.append("%s: choice condition names no choice id" % where)
		FIELD_QUEST_STATE:
			if op != "is":
				problems.append("%s: quest_state condition op must be 'is'" % where)
			if not is_id(str(row.get("quest", ""))):
				problems.append("%s: quest_state condition names no quest" % where)
			if not QUEST_STATES.has(str(row.get("value", ""))):
				problems.append("%s: quest_state value '%s' is not one of %s"
						% [where, str(row.get("value", "")), ", ".join(QUEST_STATES)])
		FIELD_QUEST_PROGRESS:
			problems.append_array(_validate_numeric(row, where, "quest_progress"))
			if not is_id(str(row.get("quest", ""))):
				problems.append("%s: quest_progress condition names no quest" % where)
		FIELD_SKILL_LEVEL:
			problems.append_array(_validate_numeric(row, where, "skill_level"))
			if not is_id(str(row.get("track", ""))):
				problems.append("%s: skill_level condition names no track" % where)
		FIELD_DEEPEST_FLOOR:
			problems.append_array(_validate_numeric(row, where, "deepest_floor"))
		FIELD_VISIT_COUNT:
			problems.append_array(_validate_numeric(row, where, "visit_count"))
			if not is_id(str(row.get("tree", ""))):
				problems.append("%s: visit_count condition names no tree" % where)
			if not is_id(str(row.get("node", ""))):
				problems.append("%s: visit_count condition names no node" % where)
	return problems


static func _validate_numeric(row: Dictionary, where: String,
		field: String) -> Array[String]:
	var problems: Array[String] = []
	if not NUMERIC_OPS.has(str(row.get("op", ""))):
		problems.append("%s: %s condition op '%s' is not one of %s"
				% [where, field, str(row.get("op", "")), ", ".join(NUMERIC_OPS)])
	if not _is_int_value(row.get("value")) or int(row.get("value", -1)) < 0:
		problems.append("%s: %s condition value must be a non-negative integer"
				% [where, field])
	return problems


static func validate_conditions(conditions: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if conditions == null:
		return problems
	if typeof(conditions) != TYPE_ARRAY:
		return ["%s: conditions must be a list" % where]
	for condition in conditions:
		problems.append_array(validate_condition(condition, where))
	return problems


# --- Tree pieces ----------------------------------------------------------

static func _validate_set_flags(set_flags: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if set_flags == null:
		return problems
	if typeof(set_flags) != TYPE_DICTIONARY:
		return ["%s: set_flags must be an object of flag -> value" % where]
	for flag in set_flags:
		if not is_id(str(flag)):
			problems.append("%s: set_flags names '%s', which is not a flag id"
					% [where, str(flag)])
		elif not _is_scalar(set_flags[flag]):
			problems.append("%s: flag '%s' is set to a non-scalar value"
					% [where, str(flag)])
	return problems


static func _validate_note_events(note_events: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if note_events == null:
		return problems
	if typeof(note_events) != TYPE_ARRAY:
		return ["%s: note_events must be a list" % where]
	for entry in note_events:
		if typeof(entry) != TYPE_DICTIONARY:
			problems.append("%s: a note_event is not a record" % where)
			continue
		var event_name := str((entry as Dictionary).get("event", ""))
		if not QuestRecord.INTAKE_EVENTS.has(event_name):
			problems.append("%s: note_event '%s' is not in the canonical quest vocabulary"
					% [where, event_name])
		if typeof((entry as Dictionary).get("payload", {})) != TYPE_DICTIONARY:
			problems.append("%s: note_event '%s' payload must be an object"
					% [where, event_name])
	return problems


## Validate one choice. Target existence is the tree validator's
## (it needs the whole node table); this is the choice's own shape.
static func validate_choice(choice: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if typeof(choice) != TYPE_DICTIONARY:
		return ["%s: a choice is not a record" % where]
	var row: Dictionary = choice
	if str(row.get("line", "")).is_empty():
		problems.append("%s: a choice without a line key" % where)
	if not is_id(str(row.get("to", ""))):
		problems.append("%s: a choice leads nowhere (no 'to' node)" % where)
	var record := str(row.get("record", ""))
	if not record.is_empty() and not is_id(record):
		problems.append("%s: choice record '%s' is not an id" % [where, record])
	problems.append_array(validate_conditions(row.get("conditions"), where))
	problems.append_array(_validate_set_flags(row.get("set_flags"), where))
	return problems


## Validate one node whole, including its exit shape. Target
## existence is the tree validator's.
static func validate_node(node: Variant, where: String) -> Array[String]:
	var problems: Array[String] = []
	if typeof(node) != TYPE_DICTIONARY:
		return ["%s: a node is not a record" % where]
	var row: Dictionary = node
	if str(row.get("speaker", "")).is_empty():
		problems.append("%s: a node without a speaker" % where)
	if str(row.get("line", "")).is_empty():
		problems.append("%s: a node without a line key (trees hold keys, never raw text)"
				% where)
	var conditions: Variant = row.get("conditions")
	problems.append_array(validate_conditions(conditions, where))
	if typeof(conditions) == TYPE_ARRAY and not (conditions as Array).is_empty():
		if not is_id(str(row.get("else", ""))):
			problems.append("%s: a conditional node names no 'else' node" % where)
	problems.append_array(_validate_set_flags(row.get("set_flags"), where))
	problems.append_array(_validate_note_events(row.get("note_events"), where))
	var choices: Variant = row.get("choices")
	var next := str(row.get("next", ""))
	if typeof(choices) == TYPE_ARRAY and not (choices as Array).is_empty():
		if next != "":
			problems.append("%s: a node carries both choices and a next node" % where)
		for choice in choices:
			problems.append_array(validate_choice(choice, where))
	elif choices != null and typeof(choices) != TYPE_ARRAY:
		problems.append("%s: choices must be a list" % where)
	return problems


## Validate one tree whole: its own shape plus every cross-node
## rule (the start exists, every exit target exists). Returns the
## problems; empty = the tree may be registered.
static func validate_tree(tree: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(tree) != TYPE_DICTIONARY:
		return ["a dialogue tree is not a record"]
	var row: Dictionary = tree
	var tree_id := str(row.get("id", ""))
	if not is_id(tree_id):
		problems.append("dialogue tree id '%s' is not an id" % tree_id)
	var nodes: Variant = row.get("nodes")
	if typeof(nodes) != TYPE_DICTIONARY or (nodes as Dictionary).is_empty():
		problems.append("tree '%s': nodes must be a non-empty object" % tree_id)
		return problems
	var table: Dictionary = nodes
	var start := str(row.get("start", ""))
	if not table.has(start):
		problems.append("tree '%s': start node '%s' does not exist" % [tree_id, start])
	for node_id in table.keys():
		if not is_id(str(node_id)):
			problems.append("tree '%s': node id '%s' is not an id" % [tree_id, str(node_id)])
		var where := "tree '%s' node '%s'" % [tree_id, str(node_id)]
		var node: Dictionary = table[node_id]
		problems.append_array(validate_node(node, where))
		# Exit targets must exist — a dangling target is broken
		# data, refused here, never a runtime surprise.
		var next := str(node.get("next", ""))
		if next != "" and not table.has(next):
			problems.append("%s: next node '%s' does not exist" % [where, next])
		var else_id := str(node.get("else", ""))
		if else_id != "" and not table.has(else_id):
			problems.append("%s: else node '%s' does not exist" % [where, else_id])
		for choice in node.get("choices", []):
			if typeof(choice) == TYPE_DICTIONARY:
				var to := str((choice as Dictionary).get("to", ""))
				if to != "" and not table.has(to):
					problems.append("%s: a choice leads to '%s', which does not exist"
							% [where, to])
	return problems


## The nodes of a VALID tree that no exit reaches from the start.
## Reported, never refused (see the service's header): authored
## trees may carry dormant branches — a branch whose conditions
## live in another tree's flags, a scene variant awaiting its
## trigger — and reachability is a property of the whole content
## set, not of one tree's shape.
static func unreachable_nodes(tree: Dictionary) -> Array[String]:
	var table: Dictionary = tree.get("nodes", {})
	var seen: Dictionary = {}
	var queue: Array[String] = [str(tree.get("start", ""))]
	while not queue.is_empty():
		var node_id: String = queue.pop_front()
		if node_id == "" or seen.has(node_id) or not table.has(node_id):
			continue
		seen[node_id] = true
		var node: Dictionary = table[node_id]
		if str(node.get("next", "")) != "":
			queue.append(str(node["next"]))
		if str(node.get("else", "")) != "":
			queue.append(str(node["else"]))
		for choice in node.get("choices", []):
			if typeof(choice) == TYPE_DICTIONARY:
				queue.append(str((choice as Dictionary).get("to", "")))
	var out: Array[String] = []
	for node_id in table.keys():
		if not seen.has(str(node_id)):
			out.append(str(node_id))
	out.sort()
	return out


## Every line key a tree or pool names (node lines and choice
## lines), sorted — the set the string-layer check runs over.
static func line_keys_of(tree: Dictionary) -> Array[String]:
	var keys: Dictionary = {}
	var table: Dictionary = tree.get("nodes", {})
	for node_id in table.keys():
		var node: Dictionary = table[node_id]
		if str(node.get("line", "")) != "":
			keys[str(node["line"])] = true
		for choice in node.get("choices", []):
			if typeof(choice) == TYPE_DICTIONARY \
					and str((choice as Dictionary).get("line", "")) != "":
				keys[str((choice as Dictionary)["line"])] = true
	var out: Array[String] = []
	for key in keys.keys():
		out.append(str(key))
	out.sort()
	return out


# --- Pools ------------------------------------------------------------------

## Validate one talk pool whole.
static func validate_pool(pool: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(pool) != TYPE_DICTIONARY:
		return ["a talk pool is not a record"]
	var row: Dictionary = pool
	if not is_id(str(row.get("id", ""))):
		problems.append("talk pool id '%s' is not an id" % str(row.get("id", "")))
	if str(row.get("speaker", "")).is_empty():
		problems.append("pool '%s': a pool without a speaker" % str(row.get("id", "")))
	var once := str(row.get("once", ""))
	if typeof(row.get("once", "")) != TYPE_STRING:
		problems.append("pool '%s': once must be a line key" % str(row.get("id", "")))
	var lines: Variant = row.get("lines")
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		problems.append("pool '%s': lines must be a non-empty list of line keys"
				% str(row.get("id", "")))
	else:
		for line in lines:
			if typeof(line) != TYPE_STRING or str(line).is_empty():
				problems.append("pool '%s': a pool line is not a line key"
						% str(row.get("id", "")))
	return problems


static func pool_line_keys(pool: Dictionary) -> Array[String]:
	var keys: Dictionary = {}
	if str(pool.get("once", "")) != "":
		keys[str(pool["once"])] = true
	for line in pool.get("lines", []):
		keys[str(line)] = true
	var out: Array[String] = []
	for key in keys.keys():
		out.append(str(key))
	out.sort()
	return out


# --- The dialogue store -------------------------------------------------

## The store validator (the runtime mirror of the state shape):
## flags are scalar-valued by id, choices and visits are
## non-negative counts by id, and pool state is the rotation's
## own shape. Unknown KEYS are preserved data (save.md), never
## problems; unknown pool/tree ids inside the state are likewise
## preserved — content may retire a tree a save still remembers.
static func validate_store(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var flags: Variant = data.get("flags")
	if typeof(flags) != TYPE_DICTIONARY:
		problems.append("dialogue.flags must be an object of flag -> value")
	else:
		for flag in flags:
			if not is_id(str(flag)):
				problems.append("dialogue.flags names '%s', which is not a flag id"
						% str(flag))
			elif not _is_scalar(flags[flag]):
				problems.append("dialogue flag '%s' holds a non-scalar value" % str(flag))
	for key in ["choices", "visits"]:
		var counts: Variant = data.get(key)
		if typeof(counts) != TYPE_DICTIONARY:
			problems.append("dialogue.%s must be an object of id -> count" % key)
			continue
		for entry in counts:
			if not _is_int_value(counts[entry]) or int(counts[entry]) < 0:
				problems.append("dialogue.%s '%s' is not a non-negative count"
						% [key, str(entry)])
	var pools: Variant = data.get("pools")
	if typeof(pools) != TYPE_DICTIONARY:
		problems.append("dialogue.pools must be an object of pool id -> rotation state")
	else:
		for pool_id in pools:
			var state: Variant = pools[pool_id]
			if typeof(state) != TYPE_DICTIONARY:
				problems.append("dialogue.pools '%s' is not a rotation state" % str(pool_id))
				continue
			var row: Dictionary = state
			if typeof(row.get("seen", [])) != TYPE_ARRAY:
				problems.append("dialogue.pools '%s': seen must be a list" % str(pool_id))
			if not _is_int_value(row.get("last", -1)) or int(row.get("last", -1)) < -1:
				problems.append("dialogue.pools '%s': last must be an index or -1"
						% str(pool_id))
			if typeof(row.get("once_done", false)) != TYPE_BOOL:
				problems.append("dialogue.pools '%s': once_done must be a boolean"
						% str(pool_id))
	return problems

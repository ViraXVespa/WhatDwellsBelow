class_name DialogueService
extends RefCounted

## The dialogue runtime (design/world/story-and-dialogue.md,
## CM-world-story-and-dialogue).
##
## Owns the runtime half of the dialogue system: which line a
## subject says when talked to, the talk pools' ambient layer,
## and the conversation state — recorded choices, conversation
## counts, pool rotation — in the `dialogue` domain store.
## Presentation is NOT here: the service yields the current
## line (speaker + resolved text), and a presentation surface
## (game/menus/dialogue_box.gd) renders it over flow's modal
## stack. The runtime never touches a node tree of Controls,
## and the presentation never selects a line.
##
## CONTENT IS DepthDriver's, read through the export reader
## only: a subject's dialog lines ride its subject document's
## lifted `dialog` key — the dialog section's `lines` list, as
## authored (the npc type's dialog step: a table of line rows).
## A line row is an object with:
##   key   the line's id within the subject's dialog. The
##         string key DERIVES from it through the text-key
##         junction (roadmap 2.3): `subject.<subject-id>.dialog.
##         <line-id>` — keys are derived, never authored, and
##         the export never carries key strings. (The row's
##         column is labelled "Line id" in the type — DD PR #315
##         renamed it from "Text key", the record field itself
##         unchanged; the junction's derivation is the game's
##         settled reading of what the column holds — recorded
##         as DepthDriver feedback with this build.)
##   text  the source-language wording, authored with the
##         subject. The runtime NEVER displays it: what is
##         displayed is the string table's, in the player's
##         language, through the one lookup door — the
##         junction's authority rule. Until the ingest
##         (roadmap 3.3) lands a subject's strings in the
##         tables, a line resolves to its key, rendered
##         visibly and counted as a data problem by the loc
##         layer — its settled terminal behaviour, not a
##         fallback to the export's wording.
##   once  the line plays on the first Talk ever and never
##         again (the talk pool's once-line).
##   when  an optional condition key: the line is
##         state-dependent, spoken only while the key holds
##         (the story service resolves it — a defined
##         condition, or a game key).
## A bare string entry is the older shape the contract also
## carries: the string IS the line's text key, looked up
## directly (the demo's dialog data was string keys; the
## migration sketch in DepthDriver's game-data design carries
## them into the dialog facet as authored). String lines are
## ambient pool lines — they carry no `once` and no `when`.
##
## SELECTION, on a Talk: state-dependent lines first, in
## authored order — the first whose `when` holds is spoken (a
## subject with something state-relevant to say says it).
## Otherwise the ambient talk pool (the story doc: pools are
## what a subject says when no story beat is speaking): the
## once-line on the first Talk ever; then rotation through
## the pool's lines not yet seen this cycle, in authored
## order; when the cycle completes it restarts WITHOUT
## repeating the last line first (a one-line pool necessarily
## repeats itself — the rule cannot apply to it, and says so
## here rather than pretending). A subject with no lines at
## all is silent (the ghost shopkeep's shipped state): the
## Talk answers "silent" and no conversation starts.
##
## AUTHORED DECISIONS — landed on the DepthDriver side, not
## yet consumed here. When this runtime was built, the dialog
## step carried lines only, and the gap was recorded as
## DepthDriver feedback; DepthDriver has since closed it:
## the dialog step carries decisions/options tables beside
## the lines (DD PR #320 — a decision is offered after a
## line, its options are the authored alternatives, each
## optionally gated and carrying extras), and conditions can
## test what was picked through the {picked: …} leaf
## (DD PR #326). This runtime still reads the lines list
## only and presents no reply options; consuming the
## decisions — the section reads, DialogueBox presentation,
## the pick-fact reshape to (subject, decision, option),
## and the evaluator's picked leaf — is roadmap item 1.7,
## at the game's pace. Until then, branching here is
## state-dependent selection — lines gated by condition keys
## over flags, history and game keys — and the pick FACTS
## the vocabulary needs live behind the record_choice()
## door as flat choice ids: systems that present choices by
## other means (a story scene's beats, a scripted moment)
## record them here, and the interim chose: game keys read
## them — the vocabulary PR #71 prototyped, rehomed, kept
## deliberately until 1.7 reshapes the recorded fact.
##
## THE STORE (id "dialogue", per-character, schema version 1):
##   choices  the recorded choice ids, in the order taken.
##   visits   {subject id: count} — conversations held with
##            each subject (the visits: game keys read it).
##   pools    {subject id: {seen, once_played, last}} — the
##            talk pools' rotation state (the story doc: pool
##            state persists in the save).
## The state is per-character campaign fact, like the story
## store's: "Ikael remembers how you greeted her" is about
## THIS delver's campaign.

const STORE_ID := "dialogue"
const STORE_VERSION := 1

## The events the service emits on its outbox (drain_events).
const EVENT_CONVERSATION_STARTED := "conversation_started"
const EVENT_LINE_PRESENTED := "line_presented"
const EVENT_CONVERSATION_ENDED := "conversation_ended"
const EVENT_CHOICE_MADE := "dialogue_choice_made"

var _save: SaveService
var _loc: LocService
var _story: StoryService = null
var _reader: ExportReaderService = null

var _character_id := ""
var _state: Dictionary = {}

var _active_subject := ""
var _current: Dictionary = {}

var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the save service (its
## domain store) and the localization leaf (every line and
## speaker name resolves through the one string door).
func bind(save: SaveService, loc: LocService) -> void:
	_save = save
	_loc = loc


## Register the dialogue domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("dialogue service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_dialogue"))


static func default_state() -> Dictionary:
	return {"choices": [], "visits": {}, "pools": {}}


## The store's structural mirror: choices a list of ids,
## visits a dictionary of counts, pools a dictionary of
## rotation records. Unknown keys are preserved data
## (save.md), not errors.
func _validate_dialogue(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if data.has("choices"):
		if typeof(data["choices"]) != TYPE_ARRAY:
			problems.append("key choices: expected an array")
		else:
			for entry in (data["choices"] as Array):
				if typeof(entry) != TYPE_STRING:
					problems.append("key choices: entries must be choice ids")
	if data.has("visits"):
		if typeof(data["visits"]) != TYPE_DICTIONARY:
			problems.append("key visits: expected a dictionary")
		else:
			for subject in (data["visits"] as Dictionary).keys():
				var count: Variant = (data["visits"] as Dictionary)[subject]
				if (typeof(count) != TYPE_INT and typeof(count) != TYPE_FLOAT) \
						or int(count) < 0:
					problems.append("key visits.%s: expected a non-negative count" % str(subject))
	if data.has("pools"):
		if typeof(data["pools"]) != TYPE_DICTIONARY:
			problems.append("key pools: expected a dictionary")
		else:
			for subject in (data["pools"] as Dictionary).keys():
				var pool: Variant = (data["pools"] as Dictionary)[subject]
				if typeof(pool) != TYPE_DICTIONARY:
					problems.append("key pools.%s: expected a rotation record" % str(subject))
					continue
				var row: Dictionary = pool
				if row.has("seen"):
					if typeof(row["seen"]) != TYPE_ARRAY:
						problems.append("key pools.%s.seen: expected an array" % str(subject))
					else:
						for line_id in (row["seen"] as Array):
							if typeof(line_id) != TYPE_STRING:
								problems.append("key pools.%s.seen: entries must be line ids" % str(subject))
				if row.has("once_played") and typeof(row["once_played"]) != TYPE_BOOL:
					problems.append("key pools.%s.once_played: expected a bool" % str(subject))
				if row.has("last") and typeof(row["last"]) != TYPE_STRING:
					problems.append("key pools.%s.last: expected a line id" % str(subject))
	return problems


## The composer hands the service the story service: `when`
## keys evaluate through it, and this service registers its
## chose: and visits: game-key families on it — the facts
## this store holds, exposed to conditions the same way
## every system's facts are.
func bind_story(story: StoryService) -> void:
	_story = story
	_story.register_game_key_family("chose:", Callable(self, "_key_chose"))
	_story.register_game_key_family("visits:", Callable(self, "_key_visits"))


## The composer hands the service the export reader: dialog
## content arrives through the one door, never from files.
func bind_reader(reader: ExportReaderService) -> void:
	_reader = reader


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
## through the save discipline. A refused (below-floor) store
## returns false and records the problem.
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
	_active_subject = ""
	_current = {}
	return true


## Persist the store and close it out. A conversation in
## progress ends with the character — its line was presented
## and counted already; nothing is left half-held.
func close_character() -> bool:
	if _character_id == "":
		return true
	var ok := _persist()
	_character_id = ""
	_state = {}
	_active_subject = ""
	_current = {}
	return ok


func is_open() -> bool:
	return _character_id != ""


func character_id() -> String:
	return _character_id


func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	return _save.save_store(STORE_ID, _state, _character_id)


# --- Content ------------------------------------------------------------

## The subject's dialog lines, normalized from the export's
## lifted `dialog` list: {id, when, once, derived} records in
## authored order. `derived` marks the object rows whose
## string key derives through the junction; a bare string row
## is its own key. A row of any other shape, or an object row
## with no line id, is broken content — recorded, and skipped
## (a line with no id has no derivable key; there is nothing
## honest to present).
func lines_for(subject_id: String) -> Array:
	var lines: Array = []
	if _reader == null:
		_add_problem("dialogue content refused: no export reader is bound")
		return lines
	var doc := _reader.get_subject("npc", subject_id)
	if doc.is_empty():
		return lines
	for entry in (doc.get("dialog", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			var row: Dictionary = entry
			var line_id := str(row.get("key", ""))
			if line_id == "":
				_add_problem("dialogue content: a line of subject '%s' carries no line id (its 'key') — skipped"
						% subject_id)
				continue
			lines.append({"id": line_id,
				"when": str(row.get("when", "")),
				"once": bool(row.get("once", false)),
				"derived": true})
		elif typeof(entry) == TYPE_STRING:
			lines.append({"id": str(entry), "when": "", "once": false,
				"derived": false})
		else:
			_add_problem("dialogue content: a line of subject '%s' is neither a line row nor a key — skipped"
					% subject_id)
	return lines


## A line's string key: derived through the junction for
## object rows (`subject.<subject-id>.dialog.<line-id>`), the
## row itself for bare string rows.
func text_key_for(subject_id: String, line: Dictionary) -> String:
	if bool(line.get("derived", false)):
		return "subject.%s.dialog.%s" % [subject_id, str(line.get("id", ""))]
	return str(line.get("id", ""))


## The speaker's display name, through the string door (the
## junction's name field: `subject.<subject-id>.name`).
func speaker_name(subject_id: String) -> String:
	if _loc == null:
		return subject_id
	return _loc.text("subject.%s.name" % subject_id)


# --- The conversation -----------------------------------------------------

## Talk to a subject: select its line for this moment and
## open the conversation on it. The result is a Dictionary:
##   status: "ok" | "silent" | "refused"
##   on "ok": subject, line_id, text_key, text, speaker_name
##     (the same shape current() yields while the
##     conversation stands)
##   on "silent": the subject has nothing to say — no lines,
##     or nothing its state offers right now
##   on "refused": a conversation is already active (the
##     modal discipline: one at a time), or the state is not
##     open on a character
## A presented line counts the conversation in visits and
## advances the pool state it came from, persisted at once.
func talk(subject_id: String) -> Dictionary:
	if _character_id == "":
		_add_problem("talk refused: dialogue state is not open on a character")
		return {"status": "refused", "reason": "not_open"}
	if _active_subject != "":
		return {"status": "refused", "reason": "conversation_active",
			"subject": _active_subject}
	if _story == null:
		_add_problem("talk refused: no story service is bound — conditions cannot be evaluated")
		return {"status": "refused", "reason": "no_story_service"}
	var lines := lines_for(subject_id)
	var chosen: Dictionary = {}
	# State-dependent lines first, in authored order.
	for line in lines:
		var row: Dictionary = line
		if str(row["when"]) != "" and _story.evaluate_key(str(row["when"])):
			chosen = row
			break
	if chosen.is_empty():
		chosen = _pool_line(subject_id, lines)
	if chosen.is_empty():
		return {"status": "silent", "subject": subject_id}
	var visits: Dictionary = _state["visits"]
	visits[subject_id] = int(visits.get(subject_id, 0)) + 1
	_persist()
	_active_subject = subject_id
	var text_key := text_key_for(subject_id, chosen)
	_current = {
		"subject": subject_id,
		"speaker_name": speaker_name(subject_id),
		"line_id": str(chosen["id"]),
		"text_key": text_key,
		"text": _loc.text(text_key) if _loc != null else text_key,
	}
	_events.append({"event": EVENT_CONVERSATION_STARTED, "subject": subject_id})
	_events.append({"event": EVENT_LINE_PRESENTED, "subject": subject_id,
		"line_id": str(chosen["id"]), "text_key": text_key})
	var result := _current.duplicate(true)
	result["status"] = "ok"
	return result


## The ambient pool's line for this Talk, advancing the
## pool's rotation state (persisted by talk()). The
## once-line on the first Talk ever; then rotation through
## unseen lines; a completed cycle restarts without
## repeating the last line first. An empty Dictionary when
## the pool offers nothing.
func _pool_line(subject_id: String, lines: Array) -> Dictionary:
	var ambient: Array = []
	for line in lines:
		var row: Dictionary = line
		if str(row["when"]) == "":
			ambient.append(row)
	if ambient.is_empty():
		return {}
	var pools: Dictionary = _state["pools"]
	var pool: Dictionary = (pools.get(subject_id, {}) as Dictionary).duplicate(true)
	if not pool.has("seen"):
		pool["seen"] = []
	if not pool.has("once_played"):
		pool["once_played"] = false
	if not pool.has("last"):
		pool["last"] = ""
	if not bool(pool["once_played"]):
		for line in ambient:
			var row: Dictionary = line
			if bool(row["once"]):
				pool["once_played"] = true
				pools[subject_id] = pool
				return row
	var rotation: Array = []
	for line in ambient:
		var row: Dictionary = line
		if not bool(row["once"]):
			rotation.append(row)
	if rotation.is_empty():
		pools[subject_id] = pool
		return {}
	var seen: Array = pool["seen"]
	var candidates: Array = []
	for line in rotation:
		var row: Dictionary = line
		if not seen.has(str(row["id"])):
			candidates.append(row)
	if candidates.is_empty():
		seen.clear()
		if rotation.size() > 1:
			for line in rotation:
				var row: Dictionary = line
				if str(row["id"]) != str(pool["last"]):
					candidates.append(row)
		else:
			candidates = rotation.duplicate()
	var chosen: Dictionary = candidates[0]
	seen.append(str(chosen["id"]))
	pool["seen"] = seen
	pool["last"] = str(chosen["id"])
	pools[subject_id] = pool
	return chosen


## The line the active conversation stands on (an empty
## Dictionary when none is active).
func current() -> Dictionary:
	return _current.duplicate(true)


func is_active() -> bool:
	return _active_subject != ""


func active_subject() -> String:
	return _active_subject


## Advance past the presented line: in the landed dialog
## model a conversation is the one selected line, so
## advancing ends the conversation. Returns false when no
## conversation is active.
func advance() -> bool:
	if _active_subject == "":
		return false
	_end_conversation()
	return true


## End the active conversation without advancing (the
## player walks away; the presentation's close door).
## Returns false when no conversation is active.
func end_conversation() -> bool:
	if _active_subject == "":
		return false
	_end_conversation()
	return true


func _end_conversation() -> void:
	_events.append({"event": EVENT_CONVERSATION_ENDED, "subject": _active_subject})
	_active_subject = ""
	_current = {}


# --- Choices and visits (the game-key facts) ------------------------------

## Record a choice the character has made — the door for
## systems that present choices by means outside the dialog
## lines (see the header). A choice records once: recording
## it again answers false. The chose: game keys read these.
func record_choice(choice_id: String) -> bool:
	if _character_id == "":
		_add_problem("choice refused: dialogue state is not open on a character")
		return false
	if choice_id == "":
		_add_problem("choice refused: the choice id is empty")
		return false
	var choices: Array = _state["choices"]
	if choices.has(choice_id):
		return false
	choices.append(choice_id)
	_persist()
	_events.append({"event": EVENT_CHOICE_MADE, "choice": choice_id})
	return true


## Whether a choice stands recorded for this character.
func chose(choice_id: String) -> bool:
	return (_state.get("choices", []) as Array).has(choice_id)


## The recorded choice ids, in the order taken.
func recorded_choices() -> Array[String]:
	var out: Array[String] = []
	for entry in (_state.get("choices", []) as Array):
		out.append(str(entry))
	return out


## How many conversations this character has held with a
## subject (the visits: game keys read it).
func visit_count(subject_id: String) -> int:
	return int((_state.get("visits", {}) as Dictionary).get(subject_id, 0))


## chose:<choice id> — the recorded-choice family.
func _key_chose(key: String) -> Variant:
	var choice_id := key.substr("chose:".length())
	if choice_id == "":
		return null
	return chose(choice_id)


## visits:<subject id><op><n> — the conversation-count
## family, over the same numeric grammar as the story
## service's built-ins.
func _key_visits(key: String) -> Variant:
	var parsed := StoryService._parse_numeric_tail(key.substr("visits:".length()))
	if parsed.is_empty() or str(parsed["name"]) == "":
		return null
	return StoryService._compare(visit_count(str(parsed["name"])),
			str(parsed["op"]), int(parsed["value"]))


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("DialogueService: " + problem)

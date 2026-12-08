extends SceneTree

## Dialogue runtime check (design/world/story-and-dialogue.md).
## Headless and deterministic: run with
##   godot --headless --script tests/dialogue_check.gd
## Exit code 0 and "WDB DIALOGUE CHECK OK" on success.
##
## Proves the runtime against the fixture trees
## (tests/fixtures/dialogue/fixtures.json — runtime fixtures,
## not content): registration and its refusals (dangling
## targets, a condition field outside the vocabulary, a
## conditional node with no else, a node with no line key);
## unreachable nodes reported, not refused; a missing line
## key counted as a data problem while the walk renders the
## key (the loc layer's terminal behaviour); the ERROR
## minimal tree walking to its one line; the Ikael fixture's
## state-dependence — the same desk greeting differing by a
## flag, by quest state, and by a choice that sets a flag
## (changing a later line in the same conversation AND the
## greeting on re-visit); every condition field probed
## against the live services; a node's note_events advancing
## a quest by notification; the talk pool's once-line,
## rotation, and restart rule; the store round-trip and the
## golden save; per-character isolation; and the DialogueBox
## presentation binding over flow's modal stack.

const ROOT := "user://wdb_dialogue_check"
const CHAR_ID := "dialogue-delver"
const CHAR2_ID := "dialogue-delver-2"
const GOLDEN_ID := "dialogue-golden-delver"
const FIXTURES := "res://tests/fixtures/dialogue/fixtures.json"
const GOLDEN := "res://tests/fixtures/saves/golden/dialogue/v1.json"

var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService
var _save: SaveService
var _prog: ProgressionService
var _quests: QuestService
var _dialogue: DialogueService


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe(ROOT)
	_game_data = GameDataService.new()
	_expect(_game_data.problems().is_empty(), "game data loads clean")
	_loc = LocService.new()
	_save = SaveService.new(ROOT)
	_save.bind_loc(_loc)
	_save.register_core_stores()
	for char_id in [CHAR_ID, CHAR2_ID]:
		_expect(_save.save_store("character", {
			"id": char_id, "name": "Dialogue Delver",
			"starting_configuration": "", "customization": {},
			"created_with_version": "",
		}, char_id), "character record saves")
	_place_golden()
	_prog = ProgressionService.new()
	_prog.bind(_save, _game_data)
	_expect(_prog.open_character(CHAR_ID), "progression opens")
	_quests = QuestService.new()
	_quests.bind(_save, _game_data, _loc)
	_expect(_quests.register_store(), "quest store registers")
	_expect(_quests.open_character(CHAR_ID), "quests open")
	_dialogue = DialogueService.new()
	_dialogue.bind(_save, _loc)
	_expect(_dialogue.register_store(), "dialogue store registers")
	_dialogue.bind_quests(_quests)
	_dialogue.bind_progression(_prog)
	_expect(_dialogue.open_character(CHAR_ID), "dialogue opens")
	_expect(_dialogue.problems().is_empty(), "dialogue binds clean")

	_registration()
	_error_walk()
	_choice_gate_before()
	_ikael_first_visit()
	_choice_gate_after()
	_quest_state_and_notes()
	_condition_probes()
	_talk_pool()
	_round_trip()
	_golden()
	_second_character()
	await _presentation_box()

	for service_problems in [_dialogue.problems(), _quests.problems(),
			_prog.problems()]:
		for problem in service_problems:
			if not _is_expected(str(problem)):
				_failures.append("unexpected problem: %s" % problem)
	_finish()


## The refusals and data problems the check provokes on
## purpose: their texts are asserted where they happen; they
## are not failures.
func _is_expected(problem: String) -> bool:
	return problem.begins_with("tree refused:") \
			or problem.begins_with("pool refused:") \
			or problem.begins_with("start refused:") \
			or problem.begins_with("advance refused:") \
			or problem.begins_with("choice refused:") \
			or problem.begins_with("talk refused:") \
			or problem.contains("line key 'dialogue.no.such.key' is missing")


func _place_golden() -> void:
	var dir := ROOT.path_join("characters").path_join(GOLDEN_ID)
	DirAccess.make_dir_recursive_absolute(dir)
	var out := FileAccess.open(dir.path_join("dialogue.json"), FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(GOLDEN))
	out.close()


func _fixtures() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


# --- Registration ---------------------------------------------------------

func _registration() -> void:
	var fixtures := _fixtures()
	for tree in fixtures.get("trees", []):
		var result := _dialogue.register_tree(tree)
		_expect(str(result.get("status", "")) == "registered",
				"fixture tree registers: %s" % str(result))
	for pool in fixtures.get("pools", []):
		var result := _dialogue.register_pool(pool)
		_expect(str(result.get("status", "")) == "registered",
				"fixture pool registers: %s" % str(result))
	_expect(_dialogue.tree_ids() == ["ikael-desk", "error-room"],
			"the two fixture trees ship")
	_expect((_dialogue.tree_report("ikael-desk")["unreachable"] as Array).is_empty(),
			"the Ikael fixture has no unreachable nodes")
	# A dangling exit target refuses the tree.
	var dangling := {"id": "bad-dangling", "start": "a", "nodes": {
		"a": {"speaker": "x", "line": "dialogue.error.line", "next": "nowhere"}}}
	_expect(str(_dialogue.register_tree(dangling).get("status", "")) == "refused",
			"a dangling target refuses registration")
	_expect(not _dialogue.has_tree("bad-dangling"), "a refused tree is not registered")
	# A condition field outside the vocabulary fails loud at
	# validation, never silently false at runtime.
	var moody := {"id": "bad-mood", "start": "a", "nodes": {
		"a": {"speaker": "x", "line": "dialogue.error.line",
			"conditions": [{"field": "mood", "op": "is", "value": "calm"}],
			"else": "a"}}}
	_expect(str(_dialogue.register_tree(moody).get("status", "")) == "refused",
			"an unknown condition field refuses registration")
	# A conditional node with no else refuses.
	var no_else := {"id": "bad-else", "start": "a", "nodes": {
		"a": {"speaker": "x", "line": "dialogue.error.line",
			"conditions": [{"field": "flag", "name": "met-ikael", "op": "is_true"}]}}}
	_expect(str(_dialogue.register_tree(no_else).get("status", "")) == "refused",
			"a conditional node without else refuses registration")
	# A node with no line key refuses (trees hold keys).
	var no_line := {"id": "bad-line", "start": "a", "nodes": {
		"a": {"speaker": "x"}}}
	_expect(str(_dialogue.register_tree(no_line).get("status", "")) == "refused",
			"a node without a line key refuses registration")
	# Unreachable nodes are reported, not refused.
	var dormant := {"id": "dormant-tree", "start": "a", "nodes": {
		"a": {"speaker": "x", "line": "dialogue.error.line"},
		"dormant": {"speaker": "x", "line": "dialogue.error.line"}}}
	var dormant_result := _dialogue.register_tree(dormant)
	_expect(str(dormant_result.get("status", "")) == "registered",
			"a tree with a dormant node still registers")
	_expect(dormant_result.get("unreachable", []) == ["dormant"],
			"the dormant node is reported unreachable")
	# A missing line key is a data problem, counted — and the
	# tree still registers and walks (the loc discipline).
	var ghost := {"id": "ghost-line", "start": "a", "nodes": {
		"a": {"speaker": "ghost", "line": "dialogue.no.such.key"}}}
	_expect(str(_dialogue.register_tree(ghost).get("status", "")) == "registered",
			"a missing line key does not refuse the tree")
	_expect(_has_problem("line key 'dialogue.no.such.key' is missing"),
			"the missing line key is counted as a data problem")
	_dialogue.start("ghost-line")
	_expect(str(_dialogue.current().get("text", "")) == "dialogue.no.such.key",
			"a missing key renders as the key itself (the loc terminal behaviour)")
	_dialogue.end_conversation()
	# A malformed pool refuses.
	_expect(str(_dialogue.register_pool(
			{"id": "bad-pool", "speaker": "x", "lines": []}).get("status", "")) == "refused",
			"an empty pool refuses registration")
	# The ghost walk above emitted its events; the ERROR
	# walk's own event assertions drain a clean outbox.
	_dialogue.drain_events()


func _has_problem(fragment: String) -> bool:
	for problem in _dialogue.problems():
		if problem.contains(fragment):
			return true
	return false


# --- The ERROR minimal tree -------------------------------------------------

func _error_walk() -> void:
	var started := _dialogue.start("error-room")
	_expect(str(started.get("status", "")) == "started", "the ERROR walk starts")
	_expect(str(_dialogue.start("ikael-desk").get("status", "")) == "refused",
			"a second conversation refuses while one is active")
	var view := _dialogue.current()
	_expect(bool(view.get("active", false)), "the ERROR walk is active")
	_expect(str(view.get("speaker", "")) == "error", "ERROR speaks")
	_expect(str(view.get("text", "")) == "I AM ERROR.",
			"the ERROR line resolves through the string door")
	_expect((view.get("choices", []) as Array).is_empty(), "ERROR offers no choices")
	_expect(bool(view.get("end", false)), "the ERROR node is an end")
	_expect(str(_dialogue.advance().get("status", "")) == "ended",
			"advancing past the one line ends the walk")
	_expect(not _dialogue.is_active(), "no conversation survives the end")
	_expect(_dialogue.visit_count("error-room", "only") == 1,
			"the ERROR visit counted once")
	var names: Array[String] = []
	for event in _dialogue.drain_events():
		names.append(str((event as Dictionary).get("event", "")))
	_expect(names == [DialogueRecord.EVENT_CONVERSATION_STARTED,
			DialogueRecord.EVENT_CONVERSATION_ENDED],
			"the walk emitted started then ended")


# --- Choice gating (before the greeting that unlocks it) ----------------------

func _choice_gate_tree() -> Dictionary:
	return {"id": "choice-gate", "start": "gate", "nodes": {
		"gate": {"speaker": "ikael", "line": "dialogue.ikael.greet_return",
			"choices": [
				{"line": "dialogue.ikael.choice_polite", "to": "after"},
				{"line": "dialogue.ikael.choice_rude", "to": "after",
					"conditions": [{"field": "choice",
						"name": "ikael-greeted-rudely", "op": "made"}]}]},
		"after": {"speaker": "ikael", "line": "dialogue.ikael.farewell"}}}


func _choice_gate_before() -> void:
	_expect(str(_dialogue.register_tree(_choice_gate_tree()).get("status", "")) == "registered",
			"the choice-gate tree registers")
	_dialogue.start("choice-gate")
	var view := _dialogue.current()
	_expect((view.get("choices", []) as Array).size() == 1,
			"a choice whose condition is unmet is not offered")
	_expect(str(_dialogue.advance().get("status", "")) == "refused",
			"advancing on a choice node refuses — the player must choose")
	_dialogue.choose(0)
	_expect(str(_dialogue.current().get("node", "")) == "after",
			"the offered choice leads where it says")
	_dialogue.advance()


func _choice_gate_after() -> void:
	_dialogue.start("choice-gate")
	var view := _dialogue.current()
	_expect((view.get("choices", []) as Array).size() == 2,
			"the recorded choice unlocks the gated choice on a later walk")
	_dialogue.end_conversation()


# --- The Ikael fixture: state-dependence --------------------------------------

func _ikael_first_visit() -> void:
	var started := _dialogue.start("ikael-desk")
	_expect(str(started.get("status", "")) == "started", "the desk walk starts")
	var view := _dialogue.current()
	_expect(str(view.get("node", "")) == "greet-first",
			"a first visit routes through else to the first greeting")
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.greet_first"),
			"the first greeting is the first-visit line")
	_expect(bool(_dialogue.flag("met-ikael", false)),
			"presenting the greeting set the met flag")
	_expect((view.get("choices", []) as Array).size() == 2,
			"the greeting offers its two choices")
	# The rude greeting: records the choice, sets the annoyed
	# flag — and the flag changes the farewell in THIS
	# conversation (below) and the greeting on re-visit.
	var chose := _dialogue.choose(1)
	_expect(str(chose.get("status", "")) == "chose", "the rude choice is taken")
	_expect(_dialogue.choice_made("ikael-greeted-rudely"),
			"the rude choice is recorded")
	_expect(not _dialogue.choice_made("ikael-greeted-politely"),
			"the polite choice was not recorded")
	_expect(bool(_dialogue.flag("ikael-annoyed", false)),
			"the rude choice set the annoyed flag")
	view = _dialogue.current()
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.rude_reply"),
			"the rude reply lands (and laughs: Kek.)")
	_dialogue.advance()
	view = _dialogue.current()
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.no_errand"),
			"with no errand active, the desk routes to the no-errand line")
	_dialogue.advance()
	view = _dialogue.current()
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.farewell_annoyed"),
			"the annoyed flag changes the farewell in the same conversation")
	_expect(str(_dialogue.advance().get("status", "")) == "ended",
			"the desk conversation ends")
	_dialogue.drain_events()


func _ikael_revisit() -> void:
	_dialogue.start("ikael-desk")
	var view := _dialogue.current()
	_expect(str(view.get("node", "")) == "start",
			"a re-visit presents the return greeting, not the first")
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.greet_return"),
			"the recorded flag changes the greeting on re-visit")
	_dialogue.end_conversation()


# --- Quest state, progress, and noted events -----------------------------------

func _story_errand() -> Dictionary:
	return {"id": "fixture-errand", "kind": "cull", "source": "story",
		"event": "enemy_killed", "target_subject": "ember-slime",
		"target_name": "", "need": 3, "have": 0, "floor": 1,
		"where": {"biome": "", "floor_min": 0, "floor_max": 0},
		"progress_mode": "persistent", "title_key": "quest.title.cull",
		"title_args": {}, "spawn_lock": false,
		"reward": {"xp": [{"skill": "strength", "amount": 25}]}}


func _quest_state_and_notes() -> void:
	_ikael_revisit()
	_expect(_dialogue.evaluate({"field": "quest_state", "quest": "fixture-errand",
			"op": "is", "value": "inactive"}), "the errand starts inactive")
	_expect(_quests.accept_story_quest(_story_errand()),
			"the story errand is accepted through its channel")
	_expect(_dialogue.evaluate({"field": "quest_state", "quest": "fixture-errand",
			"op": "is", "value": "active"}), "the accepted errand reads active")
	# The desk's line differs while the errand stands.
	_dialogue.start("ikael-desk")
	_dialogue.advance()
	var view := _dialogue.current()
	_expect(str(view.get("text", "")) == _loc.text("dialogue.ikael.errand_active"),
			"quest state changes the desk's line")
	_dialogue.end_conversation()
	# A node's note_events note into the quest unit on
	# presentation — progress by notification, from dialogue.
	var herald := {"id": "herald", "start": "cry", "nodes": {
		"cry": {"speaker": "ikael", "line": "dialogue.ikael.pool_1",
			"note_events": [{"event": "enemy_killed",
				"payload": {"subject": "ember-slime"}}]}}}
	_expect(str(_dialogue.register_tree(herald).get("status", "")) == "registered",
			"the herald tree registers")
	_dialogue.start("herald")
	_expect(_dialogue.evaluate({"field": "quest_progress", "quest": "fixture-errand",
			"op": ">=", "value": 1}), "the noted event advanced the errand")
	_expect(not _dialogue.evaluate({"field": "quest_progress", "quest": "fixture-errand",
			"op": ">=", "value": 2}), "exactly one kill was noted")
	_dialogue.advance()
	_quests.note_event("enemy_killed", {"subject": "ember-slime"})
	_expect(_dialogue.evaluate({"field": "quest_progress", "quest": "fixture-errand",
			"op": "==", "value": 2}), "a second noted kill reads as progress 2")
	_expect(_quests.abandon_quest("fixture-errand"), "the errand is abandoned")
	_expect(_dialogue.evaluate({"field": "quest_state", "quest": "fixture-errand",
			"op": "is", "value": "inactive"}),
			"an abandoned errand reads inactive (no completion history is kept)")


# --- The condition vocabulary against the live services --------------------------

func _condition_probes() -> void:
	# flag: equals / is_false over the state the walks set.
	_expect(_dialogue.evaluate({"field": "flag", "name": "met-ikael",
			"op": "equals", "value": true}), "flag equals reads the set flag")
	_expect(not _dialogue.evaluate({"field": "flag", "name": "met-ikael",
			"op": "equals", "value": false}), "flag equals refuses the wrong value")
	_expect(_dialogue.evaluate({"field": "flag", "name": "never-set",
			"op": "is_false"}), "an unset flag is false")
	# choice: not_made.
	_expect(_dialogue.evaluate({"field": "choice", "name": "ikael-greeted-politely",
			"op": "not_made"}), "an untaken choice reads not_made")
	# skill_level: PERMANENT level — a hub grant banks at
	# once; 100 XP is exactly level 2 on the shipped curve.
	_prog.grant("mining", 100.0, ProgressionService.VENUE_HUB)
	_expect(_dialogue.evaluate({"field": "skill_level", "track": "mining",
			"op": ">=", "value": 2}), "the banked mining level reads 2")
	_expect(not _dialogue.evaluate({"field": "skill_level", "track": "mining",
			"op": ">=", "value": 3}), "level 3 is not read from 100 XP")
	# deepest_floor from the progression record.
	_prog.note_floor_reached(5)
	_expect(_dialogue.evaluate({"field": "deepest_floor",
			"op": ">=", "value": 5}), "the deepest floor reads 5")
	_expect(_dialogue.evaluate({"field": "deepest_floor",
			"op": "<", "value": 6}), "floor 6 is not read as reached")
	# visit_count across conversations.
	_expect(_dialogue.evaluate({"field": "visit_count", "tree": "error-room",
			"node": "only", "op": "==", "value": 1}),
			"the ERROR visit reads back as a condition")
	_expect(_dialogue.evaluate({"field": "visit_count", "tree": "ikael-desk",
			"node": "greet-first", "op": "==", "value": 1}),
			"the first greeting was presented exactly once")


# --- Talk pools -------------------------------------------------------------------

func _talk_pool() -> void:
	var first := _dialogue.talk("ikael-ambient")
	_expect(str(first.get("kind", "")) == "once",
			"the first Talk ever plays the once-line")
	_expect(str(first.get("line_key", "")) == "dialogue.ikael.pool_once",
			"the once-line is the pool's")
	var sequence: Array[String] = []
	for i in 5:
		sequence.append(str(_dialogue.talk("ikael-ambient").get("line_key", "")))
	_expect(sequence == ["dialogue.ikael.pool_1", "dialogue.ikael.pool_2",
			"dialogue.ikael.pool_3", "dialogue.ikael.pool_1",
			"dialogue.ikael.pool_2"],
			"rotation runs the cycle, restarts without repeating the last line first: %s"
			% str(sequence))
	_expect(str(_dialogue.talk("no-such-pool").get("status", "")) == "refused",
			"an unknown pool refuses")


# --- Persistence --------------------------------------------------------------------

func _round_trip() -> void:
	_expect(_dialogue.close_character(), "dialogue closes")
	_expect(_dialogue.open_character(CHAR_ID), "dialogue reopens")
	_expect(bool(_dialogue.flag("met-ikael", false))
			and bool(_dialogue.flag("ikael-annoyed", false)),
			"flags round-trip through the store")
	_expect(_dialogue.choice_made("ikael-greeted-rudely"),
			"recorded choices round-trip")
	_expect(_dialogue.visit_count("ikael-desk", "greet-first") == 1,
			"visit counts round-trip")
	# The pool rotation resumes where it left off (two lines
	# seen in the fresh cycle): the third line is next.
	_expect(str(_dialogue.talk("ikael-ambient").get("line_key", "")) == "dialogue.ikael.pool_3",
			"pool rotation state round-trips")


func _golden() -> void:
	_expect(_dialogue.open_character(GOLDEN_ID), "the golden character opens")
	_expect(bool(_dialogue.flag("met-ikael", false)), "the golden flag loads")
	_expect(_dialogue.choice_made("ikael-greeted-politely"),
			"the golden choice loads")
	_expect(_dialogue.visit_count("error-room", "only") == 1,
			"the golden visits load")
	_expect(_dialogue.visit_count("ikael-desk", "start") == 2,
			"the golden return visits load")
	_expect(str(_dialogue.talk("ikael-ambient").get("line_key", "")) == "dialogue.ikael.pool_3",
			"the golden pool state resumes at the third line")
	_expect(_dialogue.close_character(), "the golden character closes")


func _second_character() -> void:
	_expect(_dialogue.open_character(CHAR2_ID), "the second character opens")
	_expect(not bool(_dialogue.flag("met-ikael", false)),
			"the second character has not met Ikael")
	_expect(not _dialogue.choice_made("ikael-greeted-rudely"),
			"the second character made none of the first's choices")
	_dialogue.start("ikael-desk")
	_expect(str(_dialogue.current().get("node", "")) == "greet-first",
			"the second character gets the first greeting")
	_dialogue.end_conversation()
	_expect(_dialogue.close_character(), "the second character closes")


# --- The presentation binding -------------------------------------------------------

func _presentation_box() -> void:
	_expect(_dialogue.open_character(CHAR_ID), "dialogue reopens for the box")
	var flow := FlowService.new()
	root.add_child(flow)
	var box := DialogueBox.new()
	root.add_child(box)
	box.setup(flow, _loc, _dialogue)
	_expect(box.present("error-room"), "the box presents the ERROR walk")
	_expect(box.is_open() and flow.current_modal() == DialogueBox.MODAL_ID,
			"the box registers on flow's modal stack")
	box.confirm()
	_expect(not box.is_open() and not flow.any_modal_open(),
			"confirming past the last line closes the box and pops the modal")
	_expect(not _dialogue.is_active(), "the walk ended with the box")
	_expect(box.present("ikael-desk"), "the box presents the desk walk")
	box.close()
	_expect(not box.is_open() and not _dialogue.is_active(),
			"closing the box ends the conversation (walked away)")
	box.queue_free()
	flow.queue_free()


# --- Helpers ---------------------------------------------------------------------------

func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("DIALOGUE CHECK FAIL: " + label)


func _finish() -> void:
	if _failures.is_empty():
		print("WDB DIALOGUE CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("WDB DIALOGUE CHECK FAIL: ", failure)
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

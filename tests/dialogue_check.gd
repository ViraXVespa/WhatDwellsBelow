extends SceneTree

## Story state + dialogue runtime check
## (design/world/story-and-dialogue.md,
## CM-world-story-and-dialogue; DepthDriver's
## docs/design/interaction-history.md). Headless and
## deterministic: run with
##   godot --headless --script tests/dialogue_check.gd
## Exit code 0 and "WDB DIALOGUE CHECK OK" on success.
##
## Proves, in three sections:
##
## A. THE STORY STORE + EVALUATOR over the PINNED fixture
## export (tests/fixtures/export-pinned — a real DepthDriver
## export carrying the flags / conditions / relations
## catalogs): the catalogs load; the flag and interaction
## doors refuse unknown names loudly; the evaluator's truth
## table over the pinned condition pin-check-gate walks every
## leaf shape (stage at-or-past, history with a tally, a
## {key:} leaf through the game's registry, a not over a
## plain flag) from false to true as its facts land; ad-hoc
## trees cover exactly-at and times>=; unknown keys and
## malformed trees answer false AND record problems, never
## silently; malformed catalogs are refused at load; the
## golden story save loads under the service's own validator
## and its facts satisfy the gate's leaves; state round-trips
## and stays per-character.
##
## B. THE DIALOGUE RUNTIME over the hand-made dialogue
## fixture (tests/fixtures/export-dialogue): line selection
## end-to-end — the once-line on the first Talk ever, the
## pool rotation and its cycle restart, a line gated by a
## DEFINED condition, a line gated by a GAME KEY, the pool
## resuming when the gate closes; the built-in game keys
## (skill levels, deepest floor, quest state and progress,
## choices, visits) resolving against the live services; a
## silent subject starting no conversation; the golden
## dialogue save's pool state continuing exactly; state
## round-trips.
##
## C. THE DIALOGUE BOX: presentation over the runtime
## through flow's modal stack — it registers while up,
## refuses a second conversation, and both its doors
## (confirm, close) end the conversation and unwind the
## stack.
##
## D. AUTHORED DECISIONS over the PINNED fixture (roadmap
## item 1.7): the keeper's dialog section carries a decision
## with three options (one carrying the extras, one gated by
## a `when`); the runtime presents it after its line with
## only the eligible options; picking records the
## (subject, decision, option) triple; the catalog's
## `pin-check-picked` condition — a bare {picked:} leaf —
## answers false before the pick and true after; an
## undeclared decision/option is a plain-words problem at
## load and at evaluation; the interim chose: keys stay
## blind to authored picks; and the box renders the options
## and takes a pick through its own door. The golden
## dialogue save's part of this story — the v1 envelope
## migrating to v2 on load, its flat choice becoming an
## interim pick record — is proven in section B, where the
## golden lives.
##
## The hand-made fixture's strings are not in the tables (that
## fixture is not an ingest landing), and neither are the
## pinned keeper's option strings — an option carries no
## export wording anywhere (DD PR #315: an option row is id
## and eligibility only), so there is nothing for the ingest
## to carry. Those talks resolve through the loc layer's
## terminal behaviour — the key renders, the miss is counted
## — and the check pins the exact set of those counted misses
## at the end: proven, not passed over. The pinned keeper's
## export-carried strings (its name and its pitch line) ARE
## in the tables since the string ingest landed (roadmap
## 3.3), and section D proves they resolve.

const ROOT_A := "user://wdb_dialogue_check_story"
const ROOT_B := "user://wdb_dialogue_check_talk"
const ROOT_C := "user://wdb_dialogue_check_box"
const ROOT_D := "user://wdb_dialogue_check_decisions"
const CHAR_ID := "dialogue-delver"
const CHAR2_ID := "dialogue-delver-2"
const GOLDEN_ID := "dialogue-golden-delver"

const LANTERN := "decoration/pin-check-lantern"
const TOKEN := "item/pin-check-token"

var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService


func _init() -> void:
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_expect(_game_data.problems().is_empty(), "game data loads clean")
	_story_section()
	_talk_section()
	_box_section()
	_decisions_section()
	_loc_misses()
	_finish()


func _seed(save: SaveService, ids: Array) -> void:
	for char_id in ids:
		_expect(save.save_store("character", {
			"id": char_id, "name": "Dialogue Delver",
			"starting_configuration": "", "customization": {},
			"created_with_version": "",
		}, char_id), "character record saves")


# --- A. The story store and the evaluator -----------------------------

func _story_section() -> void:
	_wipe(ROOT_A)
	var save := SaveService.new(ROOT_A)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed(save, [CHAR_ID, CHAR2_ID, GOLDEN_ID])
	var pinned := ExportReaderService.new(
			ExportReaderService.FIXTURE_PINNED_DIR)
	_expect(pinned.is_ready(), "story: the pinned fixture export is ready")
	var story := StoryService.new()
	story.bind(save)
	_expect(story.register_store(), "story: the store registers")
	story.bind_reader(pinned)
	_expect(story.flag_ids() == ["pin-check-plain", "pin-check-quest"],
			"story: the pinned flag catalog loads")
	_expect(story.condition_ids() == ["pin-check-gate", "pin-check-warded",
			"pin-check-picked"],
			"story: the pinned condition catalog loads")
	_expect(story.relation_ids() == ["wards"],
			"story: the pinned relation catalog loads")
	_expect(story.open_character(CHAR_ID), "story: the character opens")

	var gate_key := {"value": false}
	_expect(story.register_game_key("pin-check-game-key",
			func() -> bool: return bool(gate_key["value"])),
			"story: the game key registers")
	_expect(not story.register_game_key("pin-check-game-key",
			func() -> bool: return true),
			"story: a duplicate game key is refused")
	_expect(not story.register_game_key("pin-check-gate",
			func() -> bool: return true),
			"story: a game key naming a defined condition is refused")

	# The doors refuse unknown names, loudly.
	var before := story.problems().size()
	_expect(not story.set_flag("ghost-flag"),
			"story: setting an unknown flag is refused")
	_expect(not story.set_flag("pin-check-quest"),
			"story: setting a stage flag as plain is refused")
	_expect(not story.clear_flag("pin-check-quest"),
			"story: clearing a stage flag is refused")
	_expect(not story.advance_stage("pin-check-plain", "started"),
			"story: advancing a plain flag is refused")
	_expect(not story.advance_stage("pin-check-quest", "ghost-stage"),
			"story: advancing to an unknown stage is refused")
	_expect(story.record_interaction("ghost-rel", "lit",
			LANTERN, TOKEN) == 0,
			"story: recording under an unknown relation is refused")
	_expect(story.record_interaction("wards", "ghost-kind",
			LANTERN, TOKEN) == 0,
			"story: recording an undeclared interaction is refused")
	_expect(story.problems().size() > before,
			"story: the refusals are recorded as problems")

	# The truth table over the pinned condition: all[ stage
	# at-or-past advanced, history lit lantern->token,
	# any[ {key: pin-check-game-key}, not plain ] ].
	_expect(not story.evaluate_key("pin-check-gate"),
			"gate: closed on a fresh character")
	_expect(story.advance_stage("pin-check-quest", "started"),
			"gate: the quest starts")
	_expect(not story.evaluate_key("pin-check-gate"),
			"gate: closed at started (below the stage leaf)")
	_expect(story.advance_stage("pin-check-quest", "advanced"),
			"gate: the quest advances")
	_expect(not story.evaluate_key("pin-check-gate"),
			"gate: closed without the interaction (history leaf)")
	_expect(story.record_interaction("wards", "lit",
			LANTERN, TOKEN) == 1,
			"gate: the lighting records, tally 1")
	_expect(story.evaluate_key("pin-check-gate"),
			"gate: open when stage, history and the not-leaf stand")
	# The history leaf's times: threshold.
	var times_tree := {"history": {"rel": "wards", "interaction": "lit",
		"from": LANTERN, "to": TOKEN, "times": 3}}
	_expect(not story.evaluate_tree(times_tree),
			"gate: times 3 unmet at tally 1")
	_expect(story.record_interaction("wards", "lit",
			LANTERN, TOKEN) == 2, "gate: the second lighting records")
	_expect(story.record_interaction("wards", "lit",
			LANTERN, TOKEN) == 3, "gate: the third lighting records")
	_expect(story.evaluate_tree(times_tree),
			"gate: times 3 met at tally 3")
	_expect(story.interaction_tally("wards", "lit",
			LANTERN, TOKEN) == 3, "gate: the tally reads back")
	# The not-leaf and the key leaf, independently.
	_expect(story.set_flag("pin-check-plain"), "gate: the plain flag sets")
	_expect(not story.evaluate_key("pin-check-gate"),
			"gate: closed under the set plain flag (not-leaf false, key false)")
	gate_key["value"] = true
	_expect(story.evaluate_key("pin-check-gate"),
			"gate: open through the key leaf despite the set flag")
	gate_key["value"] = false
	_expect(story.clear_flag("pin-check-plain"), "gate: the plain flag clears")
	_expect(story.evaluate_key("pin-check-gate"),
			"gate: open again once the flag clears")
	# Exactly-at and bare-flag leaves, ad hoc.
	_expect(story.evaluate_tree({"flag": "pin-check-quest", "at": "advanced"}),
			"leaves: exactly-at holds at advanced")
	_expect(not story.evaluate_tree({"flag": "pin-check-quest", "at": "done"}),
			"leaves: exactly-at fails below done")
	_expect(story.evaluate_tree({"flag": "pin-check-quest"}),
			"leaves: a bare flag leaf holds once any stage is reached")
	_expect(not story.advance_stage("pin-check-quest", "started"),
			"gate: a stage regression is refused")
	_expect(story.advance_stage("pin-check-quest", "done"),
			"gate: the quest completes")
	_expect(story.evaluate_tree({"flag": "pin-check-quest", "stage": "advanced"}),
			"leaves: at-or-past still holds at done")
	_expect(not story.evaluate_tree({"flag": "pin-check-quest", "at": "advanced"}),
			"leaves: exactly-at advanced fails at done")

	# Loud failure: unknown keys and malformed trees answer
	# false and record problems — never a silent answer.
	before = story.problems().size()
	_expect(not story.evaluate_key("no-such-key"),
			"loud: an unknown key answers false")
	_expect(not story.evaluate_tree({}),
			"loud: an empty node answers false")
	_expect(not story.evaluate_tree({"all": []}),
			"loud: an empty all answers false")
	_expect(not story.evaluate_tree({"flag": "pin-check-plain",
			"stage": "advanced"}),
			"loud: a stage leaf on a plain flag answers false")
	_expect(not story.evaluate_tree({"key": "pin-check-gate"}),
			"loud: a key leaf naming a defined condition answers false")
	_expect(not story.evaluate_tree({"flag": "pin-check-quest",
			"all": [{"flag": "pin-check-plain"}]}),
			"loud: a two-shape node answers false")
	_expect(not story.evaluate_tree({"history": {"rel": "ghost-rel",
			"interaction": "lit", "from": LANTERN, "to": TOKEN}}),
			"loud: a history leaf under an unknown relation answers false")
	_expect(story.problems().size() >= before + 7,
			"loud: every malformed ask recorded a problem")

	# Malformed catalogs are refused at load; the pinned
	# catalogs restore by rebinding the reader.
	before = story.problems().size()
	story.load_catalogs(
			[{"id": "pin-check-plain"}],
			[{"id": "broken", "all": [{"flag": "ghost-flag"}]}],
			[])
	_expect(story.problems().size() > before,
			"loud: a condition naming an unknown flag is refused at load")
	story.bind_reader(pinned)
	_expect(story.condition_ids() == ["pin-check-gate", "pin-check-warded",
			"pin-check-picked"],
			"story: rebinding the reader restores the pinned catalogs")

	# Round-trip: stage done, plain clear, tally 3 survive.
	_expect(story.close_character(), "story: the character closes")
	_expect(story.open_character(CHAR_ID), "story: the character reopens")
	_expect(story.flag_stage("pin-check-quest") == "done"
			and not story.is_flag_set("pin-check-plain")
			and story.interaction_tally("wards", "lit",
					LANTERN, TOKEN) == 3,
			"story: flags, stage and tally round-trip exactly")

	# The golden save: its facts, loaded under the service's
	# own validator, satisfy the gate's stage and history
	# leaves (the any-branch still turns on the plain flag).
	var text := FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/story/v1.json")
	var envelope: Dictionary = JSON.parse_string(text)
	_expect(str(envelope.get("store", "")) == "story",
			"golden: the envelope names the story store")
	_expect(save.save_store("story", envelope["data"], GOLDEN_ID),
			"golden: the data saves as a store")
	_expect(story.close_character(), "golden: the first character closes")
	_expect(story.open_character(GOLDEN_ID), "golden: the character opens")
	_expect(story.flag_stage("pin-check-quest") == "advanced"
			and story.is_flag_set("pin-check-plain")
			and story.interaction_tally("wards", "lit",
					LANTERN, TOKEN) == 2,
			"golden: the golden facts read back exactly")
	_expect(not story.evaluate_key("pin-check-gate"),
			"golden: the gate is closed by the golden plain flag")
	gate_key["value"] = true
	_expect(story.evaluate_key("pin-check-gate"),
			"golden: the gate opens through the key leaf on golden facts")

	# Per-character isolation, and the event outbox.
	_expect(story.close_character(), "isolation: the golden character closes")
	_expect(story.open_character(CHAR2_ID), "isolation: the second opens")
	_expect(story.flag_stage("pin-check-quest") == ""
			and not story.evaluate_key("pin-check-gate"),
			"isolation: the second character starts with none of it")
	story.drain_events()
	_expect(story.set_flag("pin-check-plain"), "events: the flag sets")
	var events := story.drain_events()
	_expect(events.size() == 1
			and str((events[0] as Dictionary).get("event", "")) == "story_flag_set",
			"events: the set lands in the outbox")
	_expect(story.close_character(), "story: the section closes")


# --- B. The dialogue runtime ------------------------------------------

func _talk_section() -> void:
	_wipe(ROOT_B)
	var save := SaveService.new(ROOT_B)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed(save, [CHAR_ID, GOLDEN_ID])
	var fixture := ExportReaderService.new(
			ExportReaderService.FIXTURE_DIALOGUE_DIR)
	_expect(fixture.is_ready(), "talk: the dialogue fixture export is ready")
	var prog := ProgressionService.new()
	prog.bind(save, _game_data)
	_expect(prog.open_character(CHAR_ID), "talk: progression opens")
	var quests := QuestService.new()
	quests.bind(save, _game_data, _loc)
	_expect(quests.register_store(), "talk: quests register")
	_expect(quests.open_character(CHAR_ID), "talk: quests open")
	var story := StoryService.new()
	story.bind(save)
	_expect(story.register_store(), "talk: the story store registers")
	story.bind_reader(fixture)
	story.bind_progression(prog)
	story.bind_quests(quests)
	_expect(story.open_character(CHAR_ID), "talk: the story state opens")
	var dialogue := DialogueService.new()
	dialogue.bind(save, _loc)
	_expect(dialogue.register_store(), "talk: the dialogue store registers")
	dialogue.bind_story(story)
	dialogue.bind_reader(fixture)
	_expect(dialogue.open_character(CHAR_ID), "talk: the dialogue state opens")

	_expect(dialogue.lines_for("fixture-keeper").size() == 6,
			"talk: the keeper carries six lines")
	_expect(dialogue.lines_for("fixture-silent").is_empty(),
			"talk: the silent subject carries none")

	# The golden dialogue save first, while every gate stands
	# closed: the committed v1 envelope, written to disk
	# exactly as it stands and loaded through the save
	# discipline — so its migration to v2 is proven on the
	# real chain, not assumed. Its pool state (once played,
	# pool-one seen) then continues exactly: the next line
	# is pool-two.
	var text := FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/dialogue/v1.json")
	var envelope: Dictionary = JSON.parse_string(text)
	_expect(str(envelope.get("store", "")) == "dialogue",
			"golden: the envelope names the dialogue store")
	_expect(int(envelope.get("schema_version", 0)) == 1,
			"golden: the golden envelope is version 1")
	var golden_path := ROOT_B.path_join("characters") \
			.path_join(GOLDEN_ID).path_join("dialogue.json")
	DirAccess.make_dir_recursive_absolute(golden_path.get_base_dir())
	var golden_out := FileAccess.open(golden_path, FileAccess.WRITE)
	golden_out.store_string(text)
	golden_out = null  # close the file before the load reads it
	_expect(dialogue.close_character(), "golden: the first character closes")
	_expect(dialogue.open_character(GOLDEN_ID), "golden: the character opens")
	_expect(dialogue.chose("fixture-choice")
			and dialogue.visit_count("fixture-keeper") == 3,
			"golden: the golden choices and visits read back")
	_expect(dialogue.recorded_picks() == [
			{"subject": "", "decision": "", "option": "fixture-choice"}],
			"golden: the v1 choice migrated to an interim pick record")
	_expect(not dialogue.has_picked("fixture-keeper", "any-decision",
			"fixture-choice"),
			"golden: a migrated fact answers no authored pick")
	var committed: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(golden_path))
	_expect(int(committed.get("schema_version", 0)) == 2,
			"golden: the migrated envelope was committed back at v2")
	var golden_v2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/dialogue/v2.json"))
	_expect((committed.get("data", {}) as Dictionary) == golden_v2["data"],
			"golden: the migrated data is the committed v2 golden's data")
	var golden_talk := dialogue.talk("fixture-keeper")
	_expect(str(golden_talk.get("line_id", "")) == "pool-two",
			"golden: the golden pool continues at pool-two")
	dialogue.advance()
	_expect(dialogue.close_character(), "golden: the character closes")
	_expect(dialogue.open_character(CHAR_ID), "talk: the delver reopens")

	# The selection sequence: once-line, rotation, cycle.
	var first := dialogue.talk("fixture-keeper")
	_expect(str(first.get("status", "")) == "ok"
			and str(first.get("line_id", "")) == "first-words",
			"talk: the first Talk speaks the once-line")
	_expect(str(first.get("text", "")) == "subject.fixture-keeper.dialog.first-words"
			and str(first.get("speaker_name", "")) == "subject.fixture-keeper.name",
			"talk: text and speaker arrive through the string door (keys — the hand-made fixture is not an ingest landing)")
	_expect(dialogue.is_active(), "talk: a conversation is active")
	var busy := dialogue.talk("fixture-keeper")
	_expect(str(busy.get("status", "")) == "refused"
			and str(busy.get("reason", "")) == "conversation_active",
			"talk: a second Talk during a conversation is refused")
	dialogue.advance()
	_expect(not dialogue.is_active(), "talk: advance ends it")
	_expect(_talk_line(dialogue) == "pool-one",
			"talk: the rotation opens at pool-one")
	_expect(_talk_line(dialogue) == "pool-two",
			"talk: the rotation continues at pool-two")
	_expect(_talk_line(dialogue) == "fixture-keeper.loose-line",
			"talk: the bare string line speaks under its own key")
	_expect(_talk_line(dialogue) == "pool-one",
			"talk: the new cycle restarts without repeating the last line")
	_expect(_talk_line(dialogue) == "pool-two",
			"talk: the new cycle continues in authored order")
	_expect(_talk_line(dialogue) == "fixture-keeper.loose-line",
			"talk: the cycle's last unseen line closes the cycle")

	# A line gated by a DEFINED condition beats the pool
	# while its facts stand, and yields when they fall.
	_expect(story.advance_stage("keeper-quest", "advanced"),
			"talk: the keeper's quest advances")
	_expect(_talk_line(dialogue) == "gate-line",
			"talk: the defined-condition line speaks while its gate holds")
	_expect(story.set_flag("keeper-plain"), "talk: the plain flag sets")
	_expect(_talk_line(dialogue) == "pool-one",
			"talk: the pool resumes when the gate closes")

	# A line gated by a GAME KEY: two permanent levels of
	# mining (100 XP at the hub venue) open the craft line —
	# the plain flag still holds the defined gate shut, so
	# the craft line is the one that speaks.
	prog.grant("mining", 100.0, ProgressionService.VENUE_HUB)
	_expect(prog.permanent_level("mining") == 2,
			"talk: the grant lands at permanent level 2")
	_expect(_talk_line(dialogue) == "craft-line",
			"talk: the game-key line speaks at skill:mining>=2")
	_expect(story.clear_flag("keeper-plain"), "talk: the plain flag clears")

	# The game keys against the live services.
	_expect(story.evaluate_key("skill:mining>=2")
			and story.evaluate_key("skill:mining==2")
			and not story.evaluate_key("skill:mining>2"),
			"keys: the skill family's comparisons resolve")
	var before := story.problems().size()
	_expect(not story.evaluate_key("skill:mining"),
			"keys: a comparison-less skill key answers false")
	_expect(not story.evaluate_key("skill:mining>=x"),
			"keys: a non-numeric skill key answers false")
	_expect(story.problems().size() > before,
			"keys: malformed game keys record problems")
	_expect(not story.evaluate_key("deepest-floor>=2"),
			"keys: the deepest floor starts at 1")
	prog.note_floor_reached(2)
	_expect(story.evaluate_key("deepest-floor>=2")
			and story.evaluate_key("deepest-floor==2"),
			"keys: the deepest floor key follows the service")
	_expect(story.evaluate_key("quest:check-quest:inactive"),
			"keys: an untouched quest reads inactive")
	_expect(quests.accept_story_quest(_quest_record()),
			"keys: the story quest accepts")
	_expect(story.evaluate_key("quest:check-quest:active")
			and not story.evaluate_key("quest:check-quest:inactive"),
			"keys: the accepted quest reads active")
	_expect(not story.evaluate_key("quest-progress:check-quest>=1"),
			"keys: the quest starts without progress")
	quests.note_event(QuestRecord.EVENT_ENEMY_KILLED,
			{"subject": "check-rat"})
	_expect(story.evaluate_key("quest-progress:check-quest>=1"),
			"keys: the progress key follows the event")

	# Choices and visits: the runtime's own game keys.
	_expect(dialogue.record_choice("fixture-choice"),
			"talk: the choice records")
	_expect(not dialogue.record_choice("fixture-choice"),
			"talk: the same choice twice is refused")
	_expect(story.evaluate_key("chose:fixture-choice")
			and not story.evaluate_key("chose:other-choice"),
			"keys: the choice key reads the runtime's facts")
	_expect(dialogue.visit_count("fixture-keeper") == 10,
			"talk: ten presented lines counted as ten visits")
	_expect(story.evaluate_key("visits:fixture-keeper>=10")
			and not story.evaluate_key("visits:fixture-keeper>10"),
			"keys: the visits key resolves")

	# A silent subject starts no conversation.
	var silent := dialogue.talk("fixture-silent")
	_expect(str(silent.get("status", "")) == "silent"
			and not dialogue.is_active(),
			"talk: the silent subject starts no conversation")

	# Round-trip: visits, choices and the story stage survive.
	_expect(dialogue.close_character() and story.close_character(),
			"talk: the states close")
	_expect(story.open_character(CHAR_ID) and dialogue.open_character(CHAR_ID),
			"talk: the states reopen")
	_expect(dialogue.visit_count("fixture-keeper") == 10
			and dialogue.chose("fixture-choice")
			and story.flag_stage("keeper-quest") == "advanced",
			"talk: the runtime's facts round-trip exactly")
	_expect(dialogue.problems().is_empty(),
			"talk: the runtime recorded no problems")
	_expect(story.problems().size() == before + 2,
			"talk: the story service recorded exactly the two provoked problems")


## One full talk: present a line, advance past it, return the
## line id spoken.
func _talk_line(dialogue: DialogueService) -> String:
	var result := dialogue.talk("fixture-keeper")
	var line_id := str(result.get("line_id", ""))
	dialogue.advance()
	return line_id


## A story quest record in the quest service's shape (the
## quest check's bones, story-sourced).
func _quest_record() -> Dictionary:
	return {
		"id": "check-quest", "kind": "cull",
		"source": QuestRecord.SOURCE_STORY,
		"event": QuestRecord.EVENT_ENEMY_KILLED,
		"target_subject": "check-rat", "target_name": "", "need": 3,
		"have": 0, "floor": 0,
		"where": {"biome": "ashen-reach", "floor_min": 1, "floor_max": 5},
		"progress_mode": "persistent",
		"reward": {"gold": 25},
		"title_key": "quest.title.cull",
		"title_args": {"target": "check-rat", "count": 3},
		"spawn_lock": false,
	}


# --- C. The dialogue box ------------------------------------------------

func _box_section() -> void:
	_wipe(ROOT_C)
	var save := SaveService.new(ROOT_C)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed(save, [CHAR_ID])
	var fixture := ExportReaderService.new(
			ExportReaderService.FIXTURE_DIALOGUE_DIR)
	var story := StoryService.new()
	story.bind(save)
	story.register_store()
	story.bind_reader(fixture)
	_expect(story.open_character(CHAR_ID), "box: the story state opens")
	var dialogue := DialogueService.new()
	dialogue.bind(save, _loc)
	dialogue.register_store()
	dialogue.bind_story(story)
	dialogue.bind_reader(fixture)
	_expect(dialogue.open_character(CHAR_ID), "box: the dialogue state opens")
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_story(story)
	flow.bind_dialogue(dialogue)
	_expect(flow.story() == story and flow.dialogue() == dialogue,
			"box: flow hands over the bound services")
	var box := DialogueBox.new()
	root.add_child(box)
	box.setup(flow, _loc, dialogue)
	var finished := {"n": 0}
	box.finished.connect(func() -> void: finished["n"] = int(finished["n"]) + 1)
	_expect(box.present("fixture-keeper"), "box: the conversation presents")
	_expect(box.is_open() and flow.current_modal() == DialogueBox.MODAL_ID,
			"box: the box registers on the modal stack")
	_expect(not box.present("fixture-keeper"),
			"box: a second presentation is refused while up")
	box.confirm()
	_expect(not box.is_open() and flow.current_modal() == ""
			and not dialogue.is_active()
			and int(finished["n"]) == 1,
			"box: confirm ends the conversation and unwinds the stack")
	_expect(not box.present("fixture-silent"),
			"box: a silent subject presents nothing")
	_expect(box.present("fixture-keeper"), "box: the box presents again")
	box.close()
	_expect(not box.is_open() and flow.current_modal() == ""
			and int(finished["n"]) == 2,
			"box: close ends the conversation and unwinds the stack")


# --- D. Authored decisions over the pinned fixture ----------------------

func _decisions_section() -> void:
	_wipe(ROOT_D)
	var save := SaveService.new(ROOT_D)
	save.bind_loc(_loc)
	save.register_core_stores()
	_seed(save, [CHAR_ID, CHAR2_ID])
	var pinned := ExportReaderService.new(
			ExportReaderService.FIXTURE_PINNED_DIR)
	_expect(pinned.is_ready(), "decisions: the pinned fixture export is ready")
	var story := StoryService.new()
	story.bind(save)
	_expect(story.register_store(), "decisions: the story store registers")
	story.bind_reader(pinned)
	_expect(story.open_character(CHAR_ID), "decisions: the story state opens")
	var dialogue := DialogueService.new()
	dialogue.bind(save, _loc)
	_expect(dialogue.register_store(), "decisions: the dialogue store registers")
	dialogue.bind_story(story)
	dialogue.bind_reader(pinned)
	_expect(dialogue.open_character(CHAR_ID), "decisions: the dialogue state opens")

	# The authored tables, read whole from the dialog section.
	var decisions := dialogue.decisions_for("pin-check-keeper")
	_expect(decisions.size() == 1
			and str((decisions[0] as Dictionary).get("id", "")) == "tend-the-lantern"
			and str((decisions[0] as Dictionary).get("after", "")) == "pitch",
			"decisions: the keeper's decision reads from the dialog section")
	_expect(((decisions[0] as Dictionary)["options"] as Array).size() == 3,
			"decisions: the decision carries its three authored options")

	# Before any pick, the picked condition is false.
	_expect(not story.evaluate_key("pin-check-picked"),
			"decisions: the picked condition is false before the pick")

	# The talk presents the line and its decision; only the
	# eligible options are offered (douse-it's `when` — the
	# warded condition — does not hold yet).
	var talk := dialogue.talk("pin-check-keeper")
	_expect(str(talk.get("status", "")) == "ok"
			and str(talk.get("line_id", "")) == "pitch",
			"decisions: the keeper speaks its line")
	var presented: Dictionary = talk.get("decision", {})
	_expect(str(presented.get("id", "")) == "tend-the-lantern",
			"decisions: the decision is presented after its line")
	var offered: Array = presented.get("options", [])
	var offered_ids: Array = []
	for option in offered:
		offered_ids.append(str((option as Dictionary).get("id", "")))
	_expect(offered_ids == ["light-it", "leave-it"],
			"decisions: only the eligible options are offered: %s" % str(offered_ids))
	var light_it: Dictionary = offered[0]
	_expect(str(light_it.get("text_key", ""))
			== "subject.pin-check-keeper.dialog.tend-the-lantern.light-it",
			"decisions: the option's text key derives through the junction")
	_expect(str((light_it.get("check", {}) as Dictionary).get("what", "")) == "mining"
			and int((light_it.get("check", {}) as Dictionary).get("threshold", 0)) == 2
			and str(light_it.get("consequence", "")) == "oath",
			"decisions: the extras ride the presentation data")
	_expect((offered[1] as Dictionary).get("check", {}) == {}
			and str((offered[1] as Dictionary).get("consequence", "")) == "",
			"decisions: the plain option carries empty extras")

	# A gated-off option cannot be taken; the conversation stands.
	_expect(not dialogue.pick("douse-it"),
			"decisions: an ineligible option cannot be picked")
	_expect(dialogue.is_active(),
			"decisions: the refused pick leaves the conversation standing")
	_expect(not story.evaluate_key("pin-check-picked"),
			"decisions: the picked condition is still false")

	# The pick: recorded as the triple, the conversation
	# ends, and the picked condition turns.
	_expect(dialogue.pick("light-it"), "decisions: the pick is taken")
	_expect(not dialogue.is_active(),
			"decisions: the pick ends the conversation")
	_expect(dialogue.has_picked("pin-check-keeper", "tend-the-lantern",
			"light-it"),
			"decisions: the pick stands as the triple")
	_expect(story.evaluate_key("pin-check-picked"),
			"decisions: the picked condition is true after the pick")
	# The interim keys stay blind to authored picks, and
	# interim facts stay short of authored ones.
	_expect(not dialogue.chose("light-it")
			and not story.evaluate_key("chose:light-it"),
			"decisions: chose: does not read authored picks")
	_expect(dialogue.record_choice("keeper-greeting"),
			"decisions: an interim choice still records")
	_expect(story.evaluate_key("chose:keeper-greeting")
			and not dialogue.has_picked("pin-check-keeper",
					"tend-the-lantern", "keeper-greeting"),
			"decisions: interim facts and authored picks stay apart")

	# The gated option joins once its `when` holds (the
	# warded history fact lands), and can then be taken.
	_expect(story.record_interaction("wards", "watched",
			LANTERN, TOKEN) == 1,
			"decisions: the watched interaction records")
	var talk2 := dialogue.talk("pin-check-keeper")
	var offered2: Array = []
	for option in ((talk2.get("decision", {}) as Dictionary)
			.get("options", []) as Array):
		offered2.append(str((option as Dictionary).get("id", "")))
	_expect(offered2 == ["light-it", "leave-it", "douse-it"],
			"decisions: the gated option is offered once its when holds: %s"
			% str(offered2))
	_expect(dialogue.pick("douse-it"), "decisions: the gated pick is taken")
	_expect(dialogue.has_picked("pin-check-keeper", "tend-the-lantern",
			"douse-it"),
			"decisions: the gated pick stands as its own triple")

	# Undeclared names are plain-words problems, at
	# evaluation and at catalog load alike.
	var before := story.problems().size()
	_expect(not story.evaluate_tree({"picked": {"subject": "npc/pin-check-keeper",
			"decision": "ghost-decision", "option": "light-it"}}),
			"decisions: a picked leaf naming an undeclared decision answers false")
	_expect(not story.evaluate_tree({"picked": {"subject": "npc/pin-check-keeper",
			"decision": "tend-the-lantern", "option": "ghost-option"}}),
			"decisions: a picked leaf naming an undeclared option answers false")
	_expect(story.problems().size() >= before + 2,
			"decisions: the undeclared names recorded problems")
	before = story.problems().size()
	story.load_catalogs(pinned.flags(), [
		{"id": "broken-picked", "picked": {"subject": "npc/pin-check-keeper",
			"decision": "tend-the-lantern", "option": "ghost-option"}}],
		pinned.relations())
	_expect(story.problems().size() > before,
			"decisions: an undeclared option is refused at catalog load")
	story.bind_reader(pinned)

	# The box over the pinned fixture, on a fresh character:
	# it renders the decision's options and takes a pick
	# through its own door.
	_expect(dialogue.close_character() and story.close_character(),
			"decisions: the first character closes")
	_expect(story.open_character(CHAR2_ID)
			and dialogue.open_character(CHAR2_ID),
			"decisions: the second character opens")
	var host := Node.new()
	root.add_child(host)
	var flow := FlowService.new()
	root.add_child(flow)
	flow.bind(host, _loc)
	flow.bind_story(story)
	flow.bind_dialogue(dialogue)
	var box := DialogueBox.new()
	root.add_child(box)
	box.setup(flow, _loc, dialogue)
	_expect(box.present("pin-check-keeper"),
			"decisions: the box presents the keeper")
	_expect(dialogue.current().has("decision"),
			"decisions: the box's conversation carries the decision")
	box.choose("leave-it")
	_expect(not box.is_open() and not dialogue.is_active()
			and dialogue.has_picked("pin-check-keeper",
					"tend-the-lantern", "leave-it"),
			"decisions: the box's pick records and dismisses")
	_expect(dialogue.close_character() and story.close_character(),
			"decisions: the section closes")


# --- The loc layer's counted misses -------------------------------------

## What is not in the tables resolves through the loc layer's
## terminal behaviour, and the misses it counted across the
## whole check are exactly the keys with no table entry: the
## hand-made fixture-keeper's strings (that fixture is not an
## ingest landing) and the pinned keeper's three option keys.
## The keeper's name and pitch line are NOT here — the string
## ingest (roadmap 3.3) carried them from the pinned export
## into the tables, and section D proves they resolve. The
## option keys remain because an option carries no wording in
## the export at all (DD PR #315: an option is id and
## eligibility only), so there is nothing for the ingest to
## carry and subject.* keys are never hand-authored — proven
## here, so the state is pinned rather than passed over.
func _loc_misses() -> void:
	var got := _loc.problems().duplicate()
	got.sort()
	var expected: Array[String] = [
		"missing string key 'fixture-keeper.loose-line' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.craft-line' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.first-words' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.gate-line' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.pool-one' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.dialog.pool-two' (absent from source language 'en')",
		"missing string key 'subject.fixture-keeper.name' (absent from source language 'en')",
		"missing string key 'subject.pin-check-keeper.dialog.tend-the-lantern.douse-it' (absent from source language 'en')",
		"missing string key 'subject.pin-check-keeper.dialog.tend-the-lantern.leave-it' (absent from source language 'en')",
		"missing string key 'subject.pin-check-keeper.dialog.tend-the-lantern.light-it' (absent from source language 'en')",
	]
	_expect(got == expected,
			"loc: the talks counted exactly the fixture's missing keys: %s" % str(got))


# --- Harness --------------------------------------------------------------

func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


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
		if name != "." and name != "..":
			if dir.current_is_dir():
				_wipe(root_path.path_join(name))
			else:
				DirAccess.remove_absolute(root_path.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(root_path)

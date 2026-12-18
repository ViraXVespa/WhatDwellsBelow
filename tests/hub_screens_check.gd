extends SceneTree

## Behavioural check for the hub screens (design/ui/menus-and-hud.md,
## the closed menu inventory; design/systems/quests.md;
## design/ui/character-creation.md; design/world/hub.md;
## CM-ui-menus-and-hud, CM-ui-spaces):
## the notice board over the quest store, the character roster
## home over RosterService, and the title screen's completed
## inventory.
##
## The Python suite (tests/test_hub_screens.py) guards the code
## shape structurally; this script proves the behaviour against
## the real services over smoke saves: the title's five entries
## and the Play/Continue door's roster-driven shape; the roster
## home listing the service's summaries (and a rebuilt screen
## listing the same — the state is the store's, not the
## screen's); selection entering through flow's legs; the
## below-floor refusal surfaced on the screen; deletion behind
## the confirm slip's danger weight, with the live character
## refused; the board rendering the store's offers, accept and
## abandon round-tripping through the service (the pinned set
## restored), with no re-roll on reopen; the Updates layer's
## honest empty state and its seen-version recording against a
## fixture release; and the title-side Settings layer unwinding
## through the back-layer rule.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/hub_screens_check.gd
##
## Prints "WDB HUB SCREENS CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise. All
## saves happen under user://hub_screens_check/ — player saves
## are never touched.

const ROSTER_SCENE := "res://game/menus/roster_screen.tscn"

var _failures: Array[String] = []
var _loc: LocService
var _save: SaveService
var _roster: RosterService
var _quests: QuestService
var _settings: SettingsService
var _input: InputService
var _flow: FlowService
var _id1 := ""
var _id2 := ""
var _id3 := ""


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	_loc = LocService.new()
	await _build_world()
	_title_entries()
	await _roster_home_from_title()
	await _refusal_surfaced()
	await _updates_and_settings()
	await _select_enters_via_leg()
	await _board_cycle()
	await _hub_roster_switch_and_delete()
	await _empty_title()
	if _failures.is_empty():
		print("WDB HUB SCREENS CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _record(id: String, kind: String, need: int) -> Dictionary:
	return {
		"id": id, "kind": kind, "source": "board",
		"event": "enemy_killed", "target_subject": "ember-slime",
		"target_name": "", "need": need, "have": 0, "floor": 2,
		"where": {"biome": "ashen-reach", "floor_min": 1, "floor_max": 5},
		"progress_mode": "persistent", "reward": {"gold": 25},
		"title_key": "quest.title." + kind,
		"title_args": {"target": "ember-slime", "count": need},
		"spawn_lock": false,
	}


func _build_world() -> void:
	var root_path := "user://hub_screens_check/main"
	_wipe(root_path)
	_save = SaveService.new(root_path)
	_save.bind_loc(_loc)
	_save.register_core_stores()
	var game_data := GameDataService.new()
	_roster = RosterService.new()
	_roster.bind(_save, game_data)
	_id1 = str(_roster.create_character("Board Delver", "great-axe")["character_id"])
	_id2 = str(_roster.create_character("Second Delver", "longbow")["character_id"])
	_id3 = str(_roster.create_character("Third Delver", "wand-and-tome")["character_id"])
	# The second delver has a run in progress (the title's
	# Continue shape), seeded through the session's own doors.
	var session := CampaignSession.open(_save, _id2)
	session.begin_run(1)
	_expect(session.save_campaign(_save), "world: the second delver's run seeds")
	# A below-floor character, written the way a pre-floor save
	# would sit on disk (the roster check's fabrication).
	var floored := {"id": "floored", "name": "Floored",
		"starting_configuration": "longbow", "customization": {},
		"created_with_version": ""}
	var envelope := SaveService.make_envelope("character", 0, floored)
	var floored_path := root_path.path_join("characters").path_join("floored") \
			.path_join("character.json")
	DirAccess.make_dir_recursive_absolute(floored_path.get_base_dir())
	var out := FileAccess.open(floored_path, FileAccess.WRITE)
	out.store_string(JSON.stringify(envelope, "\t"))
	out.close()
	# The board's starting state for the first delver: three
	# offers in the store, nothing pinned, nothing active.
	_quests = QuestService.new()
	_quests.bind(_save, game_data, _loc)
	_quests.register_store()
	_save.save_store("quests", {
		"offered": [_record("q-a", "cull", 5), _record("q-b", "extract", 3),
				_record("q-c", "fetch", 1)],
		"pinned": [], "active": [], "delved": false, "spawn_lock": ""}, _id1)
	var progression := ProgressionService.new()
	progression.bind(_save, game_data)
	_quests.bind_progression(progression)
	_input = InputService.new()
	root.add_child(_input)
	_input.bind(_save, _loc)
	_settings = SettingsService.new()
	_settings.bind(_save, _loc)
	_settings.load_profile()
	var host := Node.new()
	root.add_child(host)
	_flow = FlowService.new()
	root.add_child(_flow)
	_flow.bind(host, _loc)
	_flow.bind_save(_save)
	_flow.bind_progression(progression)
	_flow.bind_quests(_quests)
	_flow.bind_roster(_roster)
	_flow.bind_settings(_settings)
	_flow.bind_input(_input)
	_flow.modal_stack_changed.connect(
			func(depth: int) -> void: _input.set_modal_open(depth > 0))
	_flow.show_main_menu()
	await process_frame


# --- Cases ------------------------------------------------------------

func _title() -> Node:
	return _space("res://game/spaces/main_menu.gd")


func _hub() -> Node:
	return _space("res://game/spaces/hub.gd")


func _space(script_path: String) -> Node:
	for child in root.get_children():
		for node in child.get_children():
			var script := node.get_script() as Script
			if script != null and script.resource_path == script_path:
				return node
	return null


func _title_entries() -> void:
	var title := _title()
	_expect(title != null, "title: the title space is installed")
	_expect((title.get_node("VBox/PlayButton") as Button).text
			== _loc.text("menu.continue"),
			"title: a run in progress makes the door Continue")
	_expect((title.get_node("VBox/CharactersButton") as Button).text
			== _loc.text("menu.characters"), "title: the Characters entry")
	_expect((title.get_node("VBox/UpdatesButton") as Button).text
			== _loc.text("menu.updates"), "title: the Updates entry")
	_expect((title.get_node("VBox/SettingsButton") as Button).text
			== _loc.text("menu.page.settings"), "title: the Settings entry")
	_expect((title.get_node("VBox/QuitButton") as Button).text
			== _loc.text("menu.quit"), "title: the Quit entry")


func _roster_home_from_title() -> void:
	var title := _title()
	(title.get_node("VBox/CharactersButton") as Button).pressed.emit()
	await process_frame
	var screen := title.get_node("RosterScreen") as RosterScreen
	_expect(screen.is_open(), "roster: Characters opens the roster home")
	_expect(_flow.current_modal() == RosterScreen.MODAL_ID
			and _flow.modal_depth() == 1,
			"roster: exactly one modal layer is registered")
	_expect(_entry_count(screen) == 4,
			"roster: the list is the service's four summaries")
	var board_row := _find_row(screen, "Board Delver")
	_expect(board_row != null and _row_value(board_row)
			== _loc.text("roster.config.great_axe"),
			"roster: a row renders its starting configuration")
	var second_row := _find_row(screen, "Second Delver")
	_expect(second_row != null and _row_value(second_row).contains(
			_loc.text("roster.run_in_progress")),
			"roster: a run in progress shows on its row")
	screen.close()
	_expect(not _flow.any_modal_open(), "roster: close pops the layer")
	# Rebuilt, the screen lists the same: the state is the
	# store's, not the screen's.
	var fresh := (load(ROSTER_SCENE) as PackedScene).instantiate() as RosterScreen
	fresh.setup(_flow, _loc, _input, _roster)
	root.add_child(fresh)
	await process_frame
	fresh.open()
	_expect(_entry_count(fresh) == 4,
			"roster: a rebuilt screen lists the same roster")
	fresh.close()
	fresh.queue_free()


func _refusal_surfaced() -> void:
	var title := _title()
	(title.get_node("VBox/CharactersButton") as Button).pressed.emit()
	await process_frame
	var screen := title.get_node("RosterScreen") as RosterScreen
	# A refused save is never half-exposed, so the roster can
	# only name this character by its id — the row falls back
	# to it, and that fallback is what choosing means here.
	var row := _find_row(screen, "floored")
	_expect(row != null, "refusal: the below-floor character is still listed")
	row.pressed.emit()
	await process_frame
	_expect(screen.is_open(), "refusal: choosing it does not leave the screen")
	_expect(not _flow.has_campaign(), "refusal: no campaign opened")
	var note := (screen.get_node(
			"Root/Center/Panel/Content/Body/Footer") as FooterStrip) \
			.get_node("Note") as Label
	_expect(note.text == _loc.text(SaveService.REFUSAL_KEY),
			"refusal: the service's plain-words refusal is surfaced")
	screen.close()


func _updates_and_settings() -> void:
	var title := _title()
	(title.get_node("VBox/UpdatesButton") as Button).pressed.emit()
	await process_frame
	var updates := title.get_node("UpdatesScreen") as UpdatesScreen
	_expect(updates.is_open(), "updates: the layer opens")
	_expect((updates.get_node("Root/Center/Panel/Content/Body/Title") as Label).text
			== _loc.text("updates.title"), "updates: the empty state's title")
	_expect((updates.get_node(
			"Root/Center/Panel/Content/Body/Scroll/Text") as Label).text
			== _loc.text("updates.empty"),
			"updates: no release assembled — the honest empty state")
	_expect(not updates.has_unseen(), "updates: nothing shipped, nothing unseen")
	updates.close()
	_expect(str(_settings.get_setting("last_seen_version")) == "",
			"updates: dismissing the empty state records no version")
	# Against a fixture release, the notes render and dismissal
	# records the seen version.
	var fake_dir := "user://hub_screens_check/fake_changelog"
	DirAccess.make_dir_recursive_absolute(fake_dir)
	var out := FileAccess.open(fake_dir.path_join("0.1.0.md"), FileAccess.WRITE)
	out.store_string("# 0.1.0\n\nFirst release: changes merged since "
			+ "the start of the repo.\n\n## Entries\n\n### hub-screens\n\n"
			+ "- Bump: patch\n- Ship: yes\n\nAdds the hub screens.\n")
	out.close()
	updates.changelog_dir = fake_dir
	_expect(updates.has_unseen(), "updates: the fixture release is unseen")
	updates.open()
	_expect((updates.get_node("Root/Center/Panel/Content/Body/Title") as Label).text
			== _loc.text("updates.version").format({"version": "0.1.0"}),
			"updates: the release's version heads the layer")
	var body := (updates.get_node(
			"Root/Center/Panel/Content/Body/Scroll/Text") as Label).text
	_expect(body.contains("Adds the hub screens.")
			and not body.contains("###"),
			"updates: the assembled notes render as plain words")
	updates.close()
	_expect(str(_settings.get_setting("last_seen_version")) == "0.1.0",
			"updates: dismissing records the seen version")
	_expect(not updates.has_unseen(), "updates: the gate is spent for this release")
	updates.changelog_dir = UpdatesScreen.DEFAULT_CHANGELOG_DIR
	# The title-side Settings layer: the pause page, hosted.
	(title.get_node("VBox/SettingsButton") as Button).pressed.emit()
	await process_frame
	_expect(_flow.current_modal() == "title_settings",
			"settings: the title layer registers on the modal stack")
	var page := title.get_node("SettingsLayer/Center/SettingsPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_expect(_find_row(rows, _loc.text("settings.category.gameplay")) != null,
			"settings: the hosted page lists its categories")
	await _press("ui_cancel")
	_expect(not _flow.any_modal_open(),
			"settings: Back at the page root closes the title layer")


func _select_enters_via_leg() -> void:
	var title := _title()
	(title.get_node("VBox/CharactersButton") as Button).pressed.emit()
	await process_frame
	var screen := title.get_node("RosterScreen") as RosterScreen
	_find_row(screen, "Board Delver").pressed.emit()
	await _wait_for(func() -> bool: return _switched_to(_id1),
			"select: choosing a character runs the title → hub leg")
	_expect(_flow.has_campaign()
			and _flow.campaign_session().character_id() == _id1,
			"select: the campaign session is the chosen character's")
	_expect(_quests.is_open() and _quests.character_id() == _id1,
			"select: the quest unit opened on the chosen character")
	_expect(not _flow.any_modal_open(), "select: no modal layer is stranded")


func _board_cycle() -> void:
	var hub := _hub()
	_expect(hub != null, "board: the hub space is installed")
	var board := hub.get_node("BoardScreen") as BoardScreen
	board.open()
	await process_frame
	_expect(board.is_open() and _flow.current_modal() == BoardScreen.MODAL_ID,
			"board: the board opens over the hub on the modal stack")
	_expect(_buttons_with(board, _loc.text("board.take")).size() == 3,
			"board: the store's three offers render as posters")
	_expect(_labels_with(board, _loc.text("quest.kind.cull")).size() == 1,
			"board: a poster carries its kind's seal")
	_expect(_labels_with(board, _quests.offer_title(_quests.offered()[0])).size() == 1,
			"board: a poster's title is the service's own build")
	var ids_before: Array = []
	for record in _quests.offered():
		ids_before.append(str(record["id"]))
	# Take the first poster: the service accepts, pins, persists.
	_buttons_with(board, _loc.text("board.take"))[0].pressed.emit()
	await process_frame
	_expect(_quests.active_count() == 1, "board: taking a poster activates it")
	_expect(_quests.offered().size() == 2 and _quests.pinned().size() == 3,
			"board: acceptance pins the set as it stood")
	# Reopen: the board re-renders from the store, un-rolled.
	board.close()
	board.open()
	await process_frame
	_expect(_buttons_with(board, _loc.text("board.take")).size() == 2,
			"board: a reopened board shows the remaining posters")
	_expect(_buttons_with(board, _loc.text("board.abandon")).size() == 1,
			"board: the active errand shows with its abandon verb")
	# Abandon before a delve: the pinned set is restored exactly.
	_buttons_with(board, _loc.text("board.abandon"))[0].pressed.emit()
	await process_frame
	_expect(_quests.active_count() == 0, "board: abandon clears the active errand")
	var ids_after: Array = []
	for record in _quests.offered():
		ids_after.append(str(record["id"]))
	_expect(ids_after == ids_before,
			"board: abandon before a delve restores the pinned set exactly")
	board.close()
	_expect(not _flow.any_modal_open(), "board: close pops the layer")


func _hub_roster_switch_and_delete() -> void:
	var hub := _hub()
	var screen := hub.get_node("RosterScreen") as RosterScreen
	screen.open()
	await process_frame
	_expect(_entry_count(screen) == 4, "hub roster: the hub home lists the roster")
	# The live character's deletion is refused, and surfaced.
	_press_delete(screen, "Board Delver")
	await process_frame
	await process_frame
	var slip := screen.get_node("Root/ConfirmSlip") as ConfirmSlip
	_expect(slip.is_up(), "delete: the confirm slip fronts the deletion")
	_expect(root.gui_get_focus_owner()
			== slip.get_node("Content/Body/Row/CancelButton"),
			"delete: focus rests on Cancel (danger weight)")
	(slip.get_node("Content/Body/Row/ConfirmButton") as Button).pressed.emit()
	await process_frame
	var note := (screen.get_node(
			"Root/Center/Panel/Content/Body/Footer") as FooterStrip) \
			.get_node("Note") as Label
	_expect(note.text == _loc.text("roster.delete_active"),
			"delete: the live character's refusal is surfaced")
	_expect(_roster.has_character(_id1), "delete: the live character survives")
	# The slip's back cancels a deletion.
	_press_delete(screen, "Third Delver")
	await process_frame
	_expect(slip.is_up(), "delete: the slip fronts the second deletion")
	_expect(slip.back(), "delete: the slip takes the back while up")
	_expect(_roster.has_character(_id3), "delete: a cancelled deletion deletes nothing")
	# A confirmed deletion lands, and the list re-renders from
	# the service.
	_press_delete(screen, "Third Delver")
	await process_frame
	(slip.get_node("Content/Body/Row/ConfirmButton") as Button).pressed.emit()
	await process_frame
	_expect(not _roster.has_character(_id3), "delete: a confirmed deletion lands")
	_expect(_entry_count(screen) == 3,
			"delete: the list re-renders from the service")
	# Choosing the live character just closes the screen.
	_find_row(screen, "Board Delver").pressed.emit()
	await process_frame
	_expect(not screen.is_open() and _flow.current_space() == "hub"
			and _flow.campaign_session().character_id() == _id1,
			"hub roster: choosing the live character stays home")
	# Choosing another character switches — through title, by legs.
	screen.open()
	await process_frame
	_find_row(screen, "Second Delver").pressed.emit()
	await _wait_for(func() -> bool: return _switched_to(_id2),
			"hub roster: choosing another character switches by legs")
	_expect(not _flow.any_modal_open(), "hub roster: no modal layer is stranded")


func _empty_title() -> void:
	_expect(await _flow.leg_to_title(), "empty title: return to title")
	_roster.delete_character(_id1)
	_roster.delete_character(_id2)
	_roster.delete_character("floored")
	var title := _title()
	(title.get_node("VBox/CharactersButton") as Button).pressed.emit()
	await process_frame
	var screen := title.get_node("RosterScreen") as RosterScreen
	_expect(_labels_with(screen, _loc.text("roster.empty")).size() == 1,
			"empty title: the roster home states its empty state")
	screen.close()
	await process_frame
	_expect((title.get_node("VBox/PlayButton") as Button).text
			== _loc.text("menu.new_game"),
			"empty title: with no characters, the create path is what is offered")
	(title.get_node("VBox/PlayButton") as Button).pressed.emit()
	await process_frame
	_expect(_flow.current_space() == "character_creator",
			"empty title: the door leads to the creator")


# --- Helpers ------------------------------------------------------------

func _switched_to(character_id: String) -> bool:
	# The leg must have fully finished, not merely installed
	# the space: legs cannot overlap, and the cases that follow
	# start legs of their own.
	return _flow.current_space() == "hub" and _flow.has_campaign() \
			and _flow.campaign_session().character_id() == character_id \
			and str(_flow.get("_leg_in_progress")) == ""


func _wait_for(condition: Callable, label: String, frames := 90) -> void:
	var used := 0
	while not bool(condition.call()) and used < frames:
		await process_frame
		used += 1
	_expect(bool(condition.call()), label)


func _press(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	_input.inject_event(press)
	await process_frame
	await process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	_input.inject_event(release)
	await process_frame


func _entry_count(screen: RosterScreen) -> int:
	var rows := screen.get_node(
			"Root/Center/Panel/Content/Body/Scroll/Rows") as VBoxContainer
	var count := 0
	for child in rows.get_children():
		if child is HBoxContainer:
			count += 1
	return count


func _find_row(container: Node, row_name: String) -> ListRow:
	var rows: Array[ListRow] = []
	_collect_rows(container, rows)
	for row in rows:
		if row.row_name() == row_name:
			return row
	return null


func _collect_rows(node: Node, into: Array[ListRow]) -> void:
	for child in node.get_children():
		if child is ListRow:
			into.append(child as ListRow)
		_collect_rows(child, into)


func _row_value(row: ListRow) -> String:
	return (row.get_node("Body/Value") as Label).text


func _press_delete(screen: RosterScreen, character_name: String) -> void:
	var rows := screen.get_node(
			"Root/Center/Panel/Content/Body/Scroll/Rows") as VBoxContainer
	for child in rows.get_children():
		if not (child is HBoxContainer):
			continue
		var box := child as HBoxContainer
		if box.get_child_count() < 2:
			continue
		var row := box.get_child(0) as ListRow
		if row != null and row.row_name() == character_name:
			(box.get_child(1) as Button).pressed.emit()
			return
	_failures.append("delete: no entry found for " + character_name)


func _buttons_with(node: Node, text: String) -> Array[Button]:
	var found: Array[Button] = []
	_collect_buttons(node, found, text)
	return found


func _collect_buttons(node: Node, into: Array[Button], text: String) -> void:
	for child in node.get_children():
		if child is Button and (child as Button).text == text:
			into.append(child as Button)
		_collect_buttons(child, into, text)


func _labels_with(node: Node, text: String) -> Array[Label]:
	var found: Array[Label] = []
	_collect_labels(node, found, text)
	return found


func _collect_labels(node: Node, into: Array[Label], text: String) -> void:
	for child in node.get_children():
		if child is Label and (child as Label).text == text:
			into.append(child as Label)
		_collect_labels(child, into, text)

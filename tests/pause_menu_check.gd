extends SceneTree

## Behavioural check for the menu chrome and the pause shell
## (design/ui/menus-and-hud.md, CM-ui-menus-and-hud).
##
## The Python suite (tests/test_menus.py) guards the code shape
## structurally; this script proves the behaviour against the
## real services over smoke saves: the closed tab order, plain
## pause opening on the last-used page with the Inventory
## fallback, View opening on Inventory, exactly one modal layer
## on flow's stack while open (and input's modal seam seeing
## it), the world paused beneath, page switching inside the one
## shell, tab cycling through the settled input actions, the
## back-layer rule (a page's layer takes Back before the menu
## closes), the real pages rendering landed data (Skills from
## progression, Quests from the quest store, Inventory from the
## gear machinery — the bag's categories, the stats card, the
## full-bag-only indicator, and its actions routed through the
## service's doors), the Settings page wiring the landed
## settings through the settings service, and the confirm slip's
## danger weight.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/pause_menu_check.gd
##
## Prints "WDB MENUS CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All saves happen
## under user://menus_check/ — player saves are never touched.

const PAUSE_SCENE := "res://game/menus/pause_menu.tscn"
const SLIP_SCENE := "res://game/menus/chrome/confirm_slip.tscn"

var _failures: Array[String] = []
var _loc: LocService
var _save: SaveService
var _flow: FlowService
var _input: InputService
var _settings: SettingsService
var _progression: ProgressionService
var _quests: QuestService
var _inventory: InventoryService
var _combat: CombatService
var _pause: PauseMenu


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	_loc = LocService.new()
	await _build_world()
	_tab_order()
	await _open_close()
	await _memory_and_view()
	await _tab_cycle_events()
	await _skills_page()
	await _quests_page()
	await _back_layers()
	_settings_wiring()
	await _inventory_page()
	await _confirm_slip()
	await _memory_survives_instances()
	if _failures.is_empty():
		print("WDB MENUS CHECK OK")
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


func _record(id: String, need: int, have: int) -> Dictionary:
	return {
		"id": id, "kind": "cull", "source": "board",
		"event": "enemy_killed", "target_subject": "ember-slime",
		"target_name": "", "need": need, "have": have, "floor": 0,
		"where": {"biome": "ashen-reach", "floor_min": 1, "floor_max": 5},
		"progress_mode": "persistent", "reward": {"gold": 25},
		"title_key": "quest.title.cull",
		"title_args": {"target": "ember-slime", "count": need},
		"spawn_lock": false,
	}


func _build_world() -> void:
	var root_path := "user://menus_check/main"
	_wipe(root_path)
	_save = SaveService.new(root_path)
	_save.bind_loc(_loc)
	_save.register_core_stores()
	var game_data := GameDataService.new()
	_save.save_store("character", {"id": "delver-1", "name": "delver-1",
			"starting_configuration": "", "customization": {},
			"created_with_version": ""}, "delver-1")
	_input = InputService.new()
	root.add_child(_input)
	_input.bind(_save, _loc)
	_settings = SettingsService.new()
	_settings.bind(_save, _loc)
	_settings.load_profile()
	_progression = ProgressionService.new()
	_progression.bind(_save, game_data)
	_expect(_progression.open_character("delver-1"), "world: progression opens")
	_progression.grant("mining", 250.0, ProgressionService.VENUE_HUB)
	_quests = QuestService.new()
	_quests.bind(_save, game_data, _loc)
	_quests.register_store()
	_save.save_store("quests", {
			"offered": [_record("q-a", 5, 0), _record("q-b", 3, 0)],
			"pinned": [], "active": [_record("q-c", 5, 2)],
			"delved": false, "spawn_lock": ""}, "delver-1")
	_expect(_quests.open_character("delver-1"), "world: quests open")
	_inventory = InventoryService.new()
	_inventory.bind(_save, game_data)
	_inventory.register_store()
	var host := Node.new()
	root.add_child(host)
	_flow = FlowService.new()
	root.add_child(_flow)
	_flow.bind(host, _loc)
	_flow.bind_save(_save)
	_flow.modal_stack_changed.connect(
			func(depth: int) -> void: _input.set_modal_open(depth > 0))
	_flow.show_main_menu()
	_expect(await _flow.leg_title_to_hub("delver-1"), "world: the campaign opens")
	_combat = CombatService.new()
	_combat.bind(game_data)
	_pause = (load(PAUSE_SCENE) as PackedScene).instantiate() as PauseMenu
	_pause.setup(_flow, _loc, _input, _settings, _progression, _quests, _inventory,
			_combat, BugReportService.new("user://menus_check/bug_report"))
	root.add_child(_pause)
	await process_frame


# --- Cases ------------------------------------------------------------

func _tab_order() -> void:
	_expect(_pause.page_ids() == ["inventory", "abilities", "skills", "quests", "settings"],
			"the tab order is the settled play-first order")
	var strip := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
	_expect(strip.count() == 5, "the strip carries five tabs")
	var titles: Array[String] = []
	for i in strip.count():
		strip.select(i)
		titles.append(strip.selected_button().text)
	_expect(titles == ["Inventory", "Abilities", "Skills", "Quests", "Settings"],
			"the tab titles resolve through the string door, in order")


func _open_close() -> void:
	_pause.open()
	await process_frame
	await process_frame
	_expect(_pause.is_open(), "plain pause opens")
	_expect(_pause.current_page() == "inventory",
			"a fresh profile falls back to Inventory")
	_expect(paused, "the world pauses beneath the menu")
	_expect(_flow.modal_depth() == 1 and _flow.current_modal() == "pause",
			"exactly one modal layer is registered")
	_expect(_input.modal_open(), "input's modal seam sees the layer")
	var strip := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
	_expect(root.gui_get_focus_owner() == strip.selected_button(),
			"focus lands on the current page's tab (focus-on-open)")
	_pause.close()
	await process_frame
	_expect(not _pause.is_open(), "close closes")
	_expect(not paused, "close resumes the world")
	_expect(not _flow.any_modal_open(), "close pops the modal layer")
	_expect(not _input.modal_open(), "input's modal seam clears")


func _memory_and_view() -> void:
	_pause.open()
	_pause.show_page("skills")
	_pause.close()
	_pause.open()
	_expect(_pause.current_page() == "skills",
			"plain pause reopens on the last-used page")
	_pause.open_inventory()
	_expect(_pause.current_page() == "skills",
			"open_inventory while open does not yank the page")
	_pause.close()
	_pause.open_inventory()
	_expect(_pause.current_page() == "inventory",
			"View opens on Inventory regardless of memory")
	_pause.close()


func _tab_cycle_events() -> void:
	_pause.open()
	await _press("tab_right")
	_expect(_pause.current_page() == "abilities", "tab_right cycles forward")
	await _press("tab_right")
	_expect(_pause.current_page() == "skills", "tab_right cycles again")
	await _press("tab_left")
	_expect(_pause.current_page() == "abilities", "tab_left cycles back")
	var hosts := 0
	for child in root.get_children():
		if child is PauseMenu:
			hosts += 1
	_expect(hosts == 1, "page switching never duplicates the shell")
	var host_node := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost") as Control
	_expect(host_node.get_child_count() == 5, "the shell hosts exactly five pages")
	_pause.close()


func _skills_page() -> void:
	_pause.open()
	_pause.show_page("skills")
	# A frame passes before rows are counted: refresh() retires
	# the previous build with queue_free, as it would between
	# the frames a player sees.
	await process_frame
	var page := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/SkillsPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_expect(rows.get_child_count() == 15,
			"the Skills page lists nine skills, a header, and five combat skills")
	var mining := _find_row(rows, "Mining")
	_expect(mining != null, "the Mining row exists")
	var detail := _progression.progress_detail("mining")
	_expect(mining != null and _row_value(mining) == _loc.text("skills.level_xp").format(
			{"level": int(detail["level"]), "xp": int(detail["total_xp"])}),
			"the Mining row renders the progression service's standing")
	# Drill in: the row's press opens the layer with the same
	# standing and an engine-drawn bar at the curve's ratio.
	mining.pressed.emit()
	_expect(bool(page.call("layer_open")), "the drill-in layer opens")
	_expect((page.get_node("Drill/Content/Body/Title") as Label).text == "Mining",
			"the drill names the skill")
	var bar := page.get_node("Drill/Content/Body/Bar") as ProgressBar
	_expect(absf(bar.value - float(detail["ratio"])) < 0.001,
			"the drill's bar sits at the curve's ratio")
	_pause.close()


func _quests_page() -> void:
	_pause.open()
	_pause.show_page("quests")
	await process_frame
	var page := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/QuestsPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	# The expected title is the service's own build for the
	# record as loaded (the page's claim is faithful rendering
	# of the service, not the service's formatting).
	var expected_title := _quests.offer_title(_quests.active_quests()[0])
	var active_row := _find_row(rows, expected_title)
	_expect(active_row != null, "the active quest lifts into the pause tab")
	_expect(active_row != null and _row_value(active_row) == "2/5",
			"the active quest shows its have/need progress")
	var board_note := ""
	for child in rows.get_children():
		if child is Label and (child as Label).text.contains("offers waiting"):
			board_note = (child as Label).text
	_expect(board_note == "2 offers waiting at the board",
			"the board's standing renders from the quest store")
	_pause.close()


func _back_layers() -> void:
	# Settings category layer: Back leaves the layer, not the menu.
	_pause.open()
	_pause.show_page("settings")
	var page := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/SettingsPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var category := _find_row(rows, "Gameplay")
	_expect(category != null, "the Settings root lists its categories")
	category.pressed.emit()
	_expect(bool(page.call("layer_open")), "a category opens as a layer")
	await _press("ui_cancel")
	_expect(_pause.is_open(), "Back inside a layer does not close the menu")
	_expect(not bool(page.call("layer_open")), "Back closed the category layer")
	# Skills drill layer: same rule.
	_pause.show_page("skills")
	var skills := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/SkillsPage")
	var srows := skills.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row(srows, "Fishing").pressed.emit()
	_expect(bool(skills.call("layer_open")), "the drill layer opens")
	await _press("ui_cancel")
	_expect(_pause.is_open() and not bool(skills.call("layer_open")),
			"Back closes the drill layer only")
	# At a page's root, Back closes the menu (and Menu re-toggles).
	await _press("ui_cancel")
	_expect(not _pause.is_open(), "Back at a page root closes the menu")
	_pause.open()
	await _press("pause")
	_expect(not _pause.is_open(), "Menu while open closes the menu")


func _settings_wiring() -> void:
	_pause.open()
	_pause.show_page("settings")
	var page := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/SettingsPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row(rows, "Graphics").pressed.emit()
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var display := _find_row(rows, "Display mode")
	_expect(display != null and _row_value(display) == "Windowed",
			"the display row shows the landed setting")
	display.adjust.emit(1)
	_expect(_settings.display_mode() == "fullscreen",
			"adjusting the row changes the setting live")
	var disk := SaveService.new("user://menus_check/main")
	disk.bind_loc(_loc)
	disk.register_core_stores()
	var profile := disk.load_store("profile")
	_expect(str(((profile["data"] as Dictionary)["settings"] as Dictionary)
			.get("display_mode", "")) == "fullscreen",
			"the change persisted through the settings service")
	# Language: the gameplay layer's row cycles the locale and
	# the settings record follows.
	_pause.back()
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row(rows, "Gameplay").pressed.emit()
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var language := _find_row(rows, "Language")
	_expect(language != null, "the language row exists")
	language.adjust.emit(1)
	_expect(_loc.locale() != "en", "adjusting the language row switches the locale")
	_expect(str(_settings.get_setting("language")) == _loc.locale(),
			"the language setting follows the locale")
	_settings.set_setting("language", "en")
	_loc.load_locale("en")
	_pause.close()


## A full instance record with the given bones (the store
## validator's whole field list); the fixture store below is
## written through the save service directly, the way a loaded
## save would present it.
func _inv_piece(id: String, class_id: String, slot_id: String, type_id: String,
		kind: String, rarity: String, il: int, affixes: Array,
		location: String = "bag") -> Dictionary:
	return {
		"id": id, "class_id": class_id, "slot": slot_id, "type": type_id,
		"kind": kind, "item_level": il, "rarity": rarity, "quality": 1.0,
		"luck": 1.0, "affixes": affixes, "location": location,
		"at_risk": false, "set_id": "", "selectable_starter": false,
		"charges": 0, "charge_cap": 0, "heal_amount": 0.0,
		"heal_speed": 0.0, "count": 1,
	}


func _inventory_page() -> void:
	# Seed a fixture bag through the save service: an AT RISK
	# blue sword (the stats card's subject), a second blue sword
	# the book already knows whole (the salvageable duplicate),
	# a green shield, an at-risk ore stack, the equipped potion,
	# and a food stack. The book knows the sword type at blue —
	# max item level 12, both the good sword's affixes at peaks
	# at or above its luck — so both swords read as duplicates,
	# and the salvage bars decide between them: the good sword's
	# Quality meets the Finish bar (kept), the spare's meets
	# neither (salvageable).
	var sword_a := _inv_piece("piece-sword-a", "ember-sword", "weapon", "sword",
			"gear", "blue", 12, [{"id": "damage", "value": 24.5},
			{"id": "life_steal", "value": 3.0}])
	sword_a["quality"] = 1.05
	sword_a["luck"] = 0.9
	sword_a["at_risk"] = true
	var sword_b := _inv_piece("piece-sword-b", "ember-sword", "weapon", "sword",
			"gear", "blue", 10, [{"id": "damage", "value": 18.0}])
	sword_b["quality"] = 0.4
	sword_b["luck"] = 0.4
	var shield := _inv_piece("piece-shield", "oak-shield", "shield", "shield",
			"gear", "green", 6, [{"id": "defense", "value": 9.0},
			{"id": "block", "value": 4.0}])
	var ore := _inv_piece("piece-ore", "iron-ore", "tool", "material",
			"material", "", 1, [])
	ore["count"] = 7
	ore["at_risk"] = true
	var draught := _inv_piece("piece-potion", "ember-draught", "tool", "potion",
			"potion", "", 1, [])
	draught["charges"] = 2
	draught["charge_cap"] = 3
	draught["heal_amount"] = 40.0
	draught["heal_speed"] = 8.0
	var bread := _inv_piece("piece-food", "trail-bread", "tool", "food",
			"food", "", 1, [])
	bread["count"] = 4
	bread["heal_amount"] = 12.0
	bread["heal_speed"] = 2.0
	_save.save_store("inventory", {
			"instances": [sword_a, sword_b, shield, ore, draught, bread],
			"forge_book": {"weapon:sword:blue": {
				"max_item_level": 12, "luck_peak": 0.95,
				"affixes": {"damage": 0.95, "life_steal": 0.9}}},
			"forge_queue": [], "upgrades": [],
			"equipped_potion": "piece-potion", "forge_paused": false,
			"next_seq": 100}, "delver-1")
	_settings.set_setting("salvage_spare_gear", true)
	_settings.set_setting("salvage_finish_at_least", 0.5)
	_settings.set_setting("salvage_fortune_at_least", 0.5)
	_inventory.bind_settings(_settings)
	_expect(_inventory.open_character("delver-1"), "inventory page: the service opens")

	_pause.open()
	_pause.show_page("inventory")
	await process_frame
	var page := _pause.get_node(
			"Root/Center/Panel/Content/ShellBody/PageHost/InventoryPage")
	var rows := page.get_node("Content/Body/Scroll/Rows") as VBoxContainer

	# Rendering: the capacity note as data, no fullness line
	# while the bag has room, the settled headers, and the rows'
	# values built from the service's state.
	_expect((page.get_node("Content/Body/Note") as Label).text == _loc.text(
			"menu.inventory.note").format({"count": 6, "capacity": 28}),
			"inventory page: the note shows the bag's count against its capacity")
	_expect(not (page.get_node("Content/Body/BagFull") as Label).visible,
			"inventory page: no fullness indicator while the bag has room")
	for header in ["inventory.equipped_header", "inventory.gear_header",
			"inventory.materials_header", "inventory.consumables_header"]:
		_expect(_find_label(rows, _loc.text(header)) != null,
				"inventory page: the %s header renders" % header)
	var sword_row := _find_row_by_value(rows, "ember-sword", _loc.text(
			"inventory.row.gear").format({"rarity": _loc.text("inventory.rarity.blue"),
			"level": 12}) + " · " + _loc.text("inventory.at_risk"))
	_expect(sword_row != null, "inventory page: the AT RISK sword row renders")
	_expect(sword_row != null and (sword_row.get_node("Body/Name") as Label)
			.get_theme_color("font_color") == Color(0.45, 0.65, 1.0),
			"inventory page: the sword's name carries its rarity colour (blue)")
	var ore_row := _find_row(rows, "iron-ore")
	_expect(ore_row != null and _row_value(ore_row) == _loc.text(
			"inventory.count").format({"count": 7}) + " · "
			+ _loc.text("inventory.at_risk"),
			"inventory page: the material stack shows its count and AT RISK tag")
	var draught_rows := 0
	for child in rows.get_children():
		if child is ListRow and (child as ListRow).row_name() == "ember-draught":
			draught_rows += 1
	_expect(draught_rows == 2,
			"inventory page: the equipped potion shows in its slot and in the bag")

	# The stats card: the sword's detail layer carries the
	# doc's facts, built from the service (the coverage line is
	# the service's own numbers, as the Skills page compares).
	sword_row.pressed.emit()
	_expect(bool(page.call("layer_open")), "inventory page: the detail layer opens")
	var lines := _detail_lines(page)
	_expect(lines.has(_loc.text("inventory.card.rarity").format(
			{"rarity": _loc.text("inventory.rarity.blue")})),
			"inventory page: the card names the rarity tier")
	_expect(lines.has(_loc.text("inventory.card.item_level").format({"level": 12})),
			"inventory page: the card shows the item level")
	_expect(lines.has(_loc.text("inventory.card.quality").format({"quality": "1.05"})),
			"inventory page: the card shows Quality")
	_expect(lines.has(_loc.text("inventory.card.affix").format(
			{"affix": _loc.text("affix.damage"), "value": "24.5"})),
			"inventory page: the card lists the rolled affix rows")
	var coverage := _inventory.book_coverage("weapon", "sword", "blue")
	_expect(lines.has(_loc.text("inventory.card.coverage").format({
			"analyzed": int(coverage["analyzed"]), "pool": int(coverage["pool"])})),
			"inventory page: the card surfaces the forge book's coverage")
	_expect(lines.has(_loc.text("inventory.card.at_risk")),
			"inventory page: the card carries the AT RISK mark")
	await _press("ui_cancel")
	_expect(_pause.is_open() and not bool(page.call("layer_open")),
			"inventory page: Back closes the detail layer only")

	# Use the equipped potion: the charge spends through the
	# service's door and the status reports it.
	_find_row(rows, "ember-draught").pressed.emit()
	var use_button := _action_button(page, _loc.text("inventory.use"))
	_expect(use_button != null, "inventory page: the equipped potion offers Use")
	use_button.pressed.emit()
	_expect(int(_inventory.equipped_potion().get("charges", 0)) == 1,
			"inventory page: using the potion spent a charge through the door")
	await process_frame
	await process_frame
	_expect((page.get_node("Content/Body/Status") as Label).text == _loc.text(
			"inventory.used_potion").format({"name": "ember-draught", "charges": 1}),
			"inventory page: the use is reported in the status line")
	_expect(not bool(page.call("layer_open")),
			"inventory page: the detail layer closes after an action")

	# Eat from the food stack.
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row(rows, "trail-bread").pressed.emit()
	_action_button(page, _loc.text("inventory.use")).pressed.emit()
	_expect(_inventory.food_count("trail-bread") == 3,
			"inventory page: eating drew one from the stack through the door")
	await process_frame
	await process_frame

	# Equip a second potion kind: the slot names it afterwards.
	var tonic := _inventory.receive_consumable(
			{"class_id": "pale-tonic", "slot": "tool", "type": "potion",
			"charge_cap": 2, "heal_amount": 25.0, "heal_speed": 5.0},
			GearRecord.KIND_POTION, 1, GearRecord.LOC_BAG)
	_expect(not tonic.is_empty(), "inventory page: the second potion lands")
	page.call("refresh")
	await process_frame
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row(rows, "pale-tonic").pressed.emit()
	var equip_button := _action_button(page, _loc.text("inventory.equip"))
	_expect(equip_button != null, "inventory page: a benched potion offers Equip")
	equip_button.pressed.emit()
	_expect(str(_inventory.equipped_potion().get("class_id", "")) == "pale-tonic",
			"inventory page: equipping moved the slot through the door")
	await process_frame
	await process_frame

	# Salvage, kept: the good sword is a duplicate, but its
	# Quality meets the Finish bar — the slip fronts the act
	# with its danger weight, and the door keeps the piece.
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row_by_value(rows, "ember-sword", _loc.text("inventory.row.gear").format(
			{"rarity": _loc.text("inventory.rarity.blue"), "level": 12})
			+ " · " + _loc.text("inventory.at_risk")).pressed.emit()
	var salvage_button := _action_button(page, _loc.text("inventory.salvage"))
	_expect(salvage_button != null,
			"inventory page: a duplicate offers Salvage while the opt-in is on")
	salvage_button.pressed.emit()
	var slip := page.get_node("ConfirmSlip") as ConfirmSlip
	_expect(slip.is_up(), "inventory page: the confirm slip fronts the salvage")
	await process_frame
	await process_frame
	_expect(root.gui_get_focus_owner() == slip.get_node(
			"Content/Body/Row/CancelButton"),
			"inventory page: the salvage slip rests focus on Cancel (danger weight)")
	(slip.get_node("Content/Body/Row/CancelButton") as Button).pressed.emit()
	_expect(not _inventory.instance("piece-sword-a").is_empty(),
			"inventory page: cancelling the slip changes nothing")
	_find_row_by_value(rows, "ember-sword", _loc.text("inventory.row.gear").format(
			{"rarity": _loc.text("inventory.rarity.blue"), "level": 12})
			+ " · " + _loc.text("inventory.at_risk")).pressed.emit()
	_action_button(page, _loc.text("inventory.salvage")).pressed.emit()
	(slip.get_node("Content/Body/Row/ConfirmButton") as Button).pressed.emit()
	_expect(not _inventory.instance("piece-sword-a").is_empty(),
			"inventory page: the keep-bars keep the good sword at the door")
	await process_frame
	_expect((page.get_node("Content/Body/Status") as Label).text
			== _loc.text("inventory.salvage_kept"),
			"inventory page: the kept salvage says why in the status line")

	# Salvage, done: the spare sword meets neither bar.
	await process_frame
	await process_frame
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_find_row_by_value(rows, "ember-sword", _loc.text("inventory.row.gear").format(
			{"rarity": _loc.text("inventory.rarity.blue"), "level": 10})).pressed.emit()
	_action_button(page, _loc.text("inventory.salvage")).pressed.emit()
	(slip.get_node("Content/Body/Row/ConfirmButton") as Button).pressed.emit()
	_expect(_inventory.instance("piece-sword-b").is_empty(),
			"inventory page: the confirmed salvage broke the spare down")
	await process_frame
	_expect((page.get_node("Content/Body/Status") as Label).text == _loc.text(
			"inventory.salvaged").format({"name": "ember-sword"}),
			"inventory page: the salvage is reported in the status line")

	# The full bag: fill the remaining tiles through the
	# material door; the fullness line appears only now.
	var fill := 0
	while not _inventory.bag_is_full() and fill < 40:
		fill += 1
		_inventory.receive_material("fill-ore-%02d" % fill, 1, false,
				GearRecord.LOC_BAG)
	_expect(_inventory.bag_is_full(), "inventory page: the fixture bag fills")
	page.call("refresh")
	await process_frame
	_expect((page.get_node("Content/Body/BagFull") as Label).visible,
			"inventory page: the fullness line appears when the bag is full")
	_expect((page.get_node("Content/Body/Note") as Label).text == _loc.text(
			"menu.inventory.note").format({"count": 28, "capacity": 28}),
			"inventory page: the note shows the full bag against its capacity")
	_pause.close()

	# The empty state: a character with nothing renders the
	# settled empty lines and no rows.
	_save.save_store("inventory", InventoryService.default_state(), "delver-2")
	_inventory.close_character()
	_expect(_inventory.open_character("delver-2"), "inventory page: the empty bag opens")
	page.call("refresh")
	await process_frame
	rows = page.get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_expect(_find_label(rows, _loc.text("inventory.empty")) != null,
			"inventory page: an empty bag says so")
	_expect(_find_label(rows, _loc.text("inventory.no_potion")) != null,
			"inventory page: an empty slot says so")
	var any_row := false
	for child in rows.get_children():
		if child is ListRow and not child.is_queued_for_deletion():
			any_row = true
	_expect(not any_row, "inventory page: an empty bag lists no pieces")
	_inventory.close_character()
	_inventory.open_character("delver-1")


func _find_label(container: Container, text: String) -> Label:
	for child in container.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Label and (child as Label).text == text:
			return child as Label
	return null


func _find_row_by_value(container: Container, row_name: String,
		value: String) -> ListRow:
	for child in container.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is ListRow and (child as ListRow).row_name() == row_name \
				and _row_value(child as ListRow) == value:
			return child as ListRow
	return null


## The detail layer's current lines and buttons: children the
## last rebuild retired with queue_free are skipped — a player
## meets the layer a frame later, when they are gone.
func _detail_lines(page: Node) -> Array:
	var lines: Array = []
	for child in (page.get_node("Detail/Content/Body/Lines") as VBoxContainer) \
			.get_children():
		if child is Label and not child.is_queued_for_deletion():
			lines.append((child as Label).text)
	return lines


func _action_button(page: Node, text: String) -> Button:
	for child in (page.get_node("Detail/Content/Body/Actions") as HBoxContainer) \
			.get_children():
		if child is Button and not child.is_queued_for_deletion() \
				and (child as Button).text == text:
			return child as Button
	return null


func _confirm_slip() -> void:
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var slip := (load(SLIP_SCENE) as PackedScene).instantiate() as ConfirmSlip
	host.add_child(slip)
	await process_frame
	var answers: Array[String] = []
	slip.confirmed.connect(func() -> void: answers.append("confirmed"))
	slip.cancelled.connect(func() -> void: answers.append("cancelled"))
	slip.show_slip("Delete this character?", "Delete", "Cancel", true)
	await process_frame
	await process_frame
	_expect(slip.is_up(), "the slip shows")
	_expect(root.gui_get_focus_owner()
			== slip.get_node("Content/Body/Row/CancelButton"),
			"a dangerous confirm rests focus on Cancel (danger weight)")
	_expect(slip.back(), "the slip takes the back while up")
	_expect(answers == ["cancelled"], "the slip's back answers cancelled")
	slip.show_slip("Leave the hub?", "Leave", "Stay")
	await process_frame
	await process_frame
	_expect(root.gui_get_focus_owner()
			== slip.get_node("Content/Body/Row/ConfirmButton"),
			"an ordinary confirm rests focus on its primary button")
	(slip.get_node("Content/Body/Row/ConfirmButton") as Button).pressed.emit()
	_expect(answers == ["cancelled", "confirmed"], "the confirm button answers confirmed")
	host.queue_free()


func _memory_survives_instances() -> void:
	# The last-used page lives in the profile settings: a fresh
	# settings service and a fresh shell over the same save root
	# remember it; a remembered page outside the closed set
	# falls back to Inventory.
	_pause.open()
	_pause.show_page("quests")
	_pause.close()
	var settings := SettingsService.new()
	settings.bind(_save, _loc)
	settings.load_profile()
	var shell := (load(PAUSE_SCENE) as PackedScene).instantiate() as PauseMenu
	shell.setup(_flow, _loc, _input, settings, _progression, _quests, _inventory,
			_combat, BugReportService.new("user://menus_check/bug_report"))
	root.add_child(shell)
	await process_frame
	shell.open()
	_expect(shell.current_page() == "quests",
			"a fresh shell remembers the last-used page from the profile")
	shell.close()
	settings.set_setting("pause_last_page", "no-such-page")
	shell.open()
	_expect(shell.current_page() == "inventory",
			"an unknown remembered page falls back to Inventory")
	shell.close()
	shell.queue_free()


# --- Helpers ------------------------------------------------------------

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


func _find_row(container: Container, row_name: String) -> ListRow:
	for child in container.get_children():
		if child is ListRow and (child as ListRow).row_name() == row_name:
			return child as ListRow
	return null


func _row_value(row: ListRow) -> String:
	return (row.get_node("Body/Value") as Label).text

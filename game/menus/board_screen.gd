class_name BoardScreen
extends CanvasLayer

## The guild notice board (design/ui/menus-and-hud.md, the
## closed menu inventory: Notice board — quest offers, three
## posters; design/systems/quests.md, the board and the offer
## discipline; design/world/hub.md, the board is one of
## Vylenheim's carried units).
##
## PRESENTATION over QuestService — the board discipline is the
## service's, and this screen keeps none of it: offers, the
## pinned anti-fishing set, and the active quests all live in
## the quest domain store, and every render re-reads them, so
## leaving and returning (or rebuilding the screen) shows
## exactly what the store holds.
##
## Opening the board ASKS the service to populate — the
## populate door is the only roll there is, and the service
## decides whether a roll is due (never while a quest is
## active, never before a delve). The screen never rolls on its
## own initiative. Taking a poster calls the service's accept
## door (which pins the set and enforces the cap); abandoning
## the active errand calls its abandon door (which restores the
## pinned set before a delve, per the discipline). A refused
## take is surfaced as a note, in plain words.

const MODAL_ID := "notice_board"
const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"
const PANEL_FRAME_SCENE := "res://game/menus/chrome/panel_frame.tscn"

var _flow: FlowService
var _loc: LocService
var _input: InputService
var _quests: QuestService
var _fade := MenuFade.new()
var _open := false
var _collected := false
var _rows: VBoxContainer
var _footer: FooterStrip


## The hub hands the screen the coordinator that installed it
## and the services it composes over: the string door, the
## input service (its Prompts feed the footer), and the quest
## service whose board this is.
func setup(flow: FlowService, loc: LocService, input: InputService,
		quests: QuestService) -> void:
	_collect()
	_flow = flow
	_loc = loc
	_input = input
	_quests = quests


func _ready() -> void:
	_collect()
	(get_node("Root") as Control).visible = false


func _collect() -> void:
	if _collected:
		return
	_collected = true
	_rows = get_node("Root/Center/Panel/Content/Body/Scroll/Rows") as VBoxContainer
	_footer = get_node("Root/Center/Panel/Content/Body/Footer") as FooterStrip


func is_open() -> bool:
	return _open


# --- Open / close -----------------------------------------------------

## Open the board: ask the service to populate (it decides
## whether a roll is due), then render what the store holds.
func open() -> void:
	if _open or _flow == null or _quests == null:
		return
	if not _flow.push_modal(MODAL_ID, self):
		return
	_open = true
	_quests.populate_board()
	_footer.set_note("")
	_refresh_chrome()
	refresh()
	(get_node("Root") as Control).visible = true
	_fade.fade_in(get_node("Root/Center/Panel") as Control)
	_grab_first_focus.call_deferred()


func close() -> void:
	if not _open:
		return
	_open = false
	if _flow.current_modal() == MODAL_ID:
		_flow.pop_modal()
	else:
		_flow.close_modal(MODAL_ID)
	_fade.fade_out(get_node("Root/Center/Panel") as Control,
			func() -> void: (get_node("Root") as Control).visible = false)


## A space change frees the hub this screen is a child of; if
## that ever happens while the board is up, its modal layer
## must not be stranded on flow's stack.
func _exit_tree() -> void:
	if _open and _flow != null:
		_flow.close_modal(MODAL_ID)
		_open = false


# --- Rendering ----------------------------------------------------------

## Rebuild the board from the quest store: the active errands
## first (with their abandon verb — accepting and abandoning
## live at the board, per quests.md), then the posted offers as
## posters. Nothing is cached between refreshes.
func refresh() -> void:
	if _loc == null or _quests == null:
		return
	(get_node("Root/Center/Panel/Content/Body/Title") as Label).text = \
			_loc.text("board.title")
	for child in _rows.get_children():
		child.queue_free()
	var active := _quests.active_quests()
	if not active.is_empty():
		_rows.add_child(_header(_loc.text("quests.active_header")))
		for record in active:
			_rows.add_child(_active_entry(record))
	_rows.add_child(_header(_loc.text("board.offers_header")))
	var offers := _quests.offered()
	if offers.is_empty():
		_rows.add_child(_note(_loc.text("quests.empty_board")))
	for i in offers.size():
		_rows.add_child(_poster(offers[i], i))


## One active errand: its lifted poster line (title + progress,
## the pause tab's rendering) and the abandon verb.
func _active_entry(record: Dictionary) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var row := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.setup(_quests.offer_title(record), _loc.text("quests.progress").format({
		"have": int(record.get("have", 0)),
		"need": int(record.get("need", 0))}))
	row.set_display_only()
	box.add_child(row)
	var abandon := Button.new()
	abandon.text = _loc.text("board.abandon")
	var quest_id := str(record.get("id", ""))
	abandon.pressed.connect(func() -> void: _abandon(quest_id))
	box.add_child(abandon)
	return box


## One posted offer, as a poster: its per-kind seal, its title
## built by the service through the string door, where it takes
## place, and the take verb.
func _poster(record: Dictionary, index: int) -> PanelFrame:
	var poster := (load(PANEL_FRAME_SCENE) as PackedScene).instantiate() as PanelFrame
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	var seal := Label.new()
	seal.text = _loc.text("quest.kind." + str(record.get("kind", "")))
	seal.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	body.add_child(seal)
	var title := Label.new()
	title.text = _quests.offer_title(record)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)
	var where: Dictionary = record.get("where", {})
	var detail := Label.new()
	detail.text = _loc.text("board.detail").format({
		"floor": int(record.get("floor", 0)),
		"biome": str(where.get("biome", ""))})
	body.add_child(detail)
	var take := Button.new()
	take.text = _loc.text("board.take")
	take.pressed.connect(func() -> void: _take(index))
	body.add_child(take)
	poster.content().add_child(body)
	return poster


# --- The service's doors ---------------------------------------------------

## Take the offered errand at `index`: the service pins the set
## and enforces the cap; a refusal (the cap, a held spawn lock)
## is surfaced as a note and the board re-renders as it stands.
func _take(index: int) -> void:
	var record := _quests.accept_offer(index)
	if record.is_empty():
		_footer.set_note(_loc.text("board.take_refused"))
	refresh()


## Abandon the active errand — free, always; the service
## resolves the board (the pinned set restored before a delve).
func _abandon(quest_id: String) -> void:
	_quests.abandon_quest(quest_id)
	refresh()


# --- Input ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# --- Plumbing ---------------------------------------------------------------

func _refresh_chrome() -> void:
	if _loc == null or _input == null:
		return
	_footer.setup(_input.prompts(), [
		["ui_accept", _loc.text("menu.select")],
		["ui_cancel", _loc.text("menu.back")],
	])


## Focus-on-open: the first take verb on the board, or the
## first abandon verb when only an active errand shows.
func _grab_first_focus() -> void:
	if not _open:
		return
	var buttons: Array[Button] = []
	_collect_buttons(_rows, buttons)
	for button in buttons:
		# Display-only rows ride in the same list and decline
		# focus by design; the first verb that takes it wins.
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled:
			button.grab_focus()
			return


func _collect_buttons(node: Node, into: Array[Button]) -> void:
	for child in node.get_children():
		if child is Button:
			into.append(child as Button)
		_collect_buttons(child, into)


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

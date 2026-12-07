class_name RosterScreen
extends CanvasLayer

## The character roster home (design/ui/menus-and-hud.md, the
## closed menu inventory: Character roster — the characters
## home, create / select / delete; design/ui/character-creation.md,
## "one flow family — title → characters → creator";
## design/world/hub.md, the hub's roster/creation home).
##
## One screen, two homes: the title reaches it through its
## Characters entry, the hub through its roster surface — both
## open this same family, per the creation doc. It is
## PRESENTATION over RosterService: the list is the service's
## summaries, re-read on every refresh — the screen keeps no
## roster of its own, so rebuilding or reopening it shows
## exactly what the stores hold.
##
## Selection moves by legs, never by teleport (the roster
## service's own rule for surfaces): choosing a character hands
## its id to flow's character choice, which runs the title → hub
## leg — or, with another character's campaign live, the switch
## through return-to-title first. Choosing the live character
## just closes the screen. A below-floor character is refused
## plainly BEFORE any leg runs: the service's refusal is shown
## on the screen, never swallowed. Deletion is fronted by the
## confirm slip with its danger weight (focus rests on Cancel);
## the live character's deletion is refused by the service and
## surfaced the same way. Deletion semantics themselves are the
## save doc's and the service's — this screen owns only the
## confirm chrome that fronts them (menus-and-hud.md).
##
## The create door leads where the placeholder creator is — the
## title family's creator scene, which the Phase 9 flow
## replaces. This screen builds the roster HOME, not creation.

signal closed

const MODAL_ID := "roster"
const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

var _flow: FlowService
var _loc: LocService
var _input: InputService
var _roster: RosterService
var _fade := MenuFade.new()
var _open := false
var _collected := false
var _rows: VBoxContainer
var _footer: FooterStrip
var _slip: ConfirmSlip
var _pending_delete: Dictionary = {}


## The composer (a space: the title or the hub) hands the screen
## the coordinator that installed it and the services it
## composes over: the string door, the input service (its
## Prompts feed the footer), and the roster service.
func setup(flow: FlowService, loc: LocService, input: InputService,
		roster: RosterService) -> void:
	_collect()
	_flow = flow
	_loc = loc
	_input = input
	_roster = roster


func _ready() -> void:
	_collect()
	(get_node("Root") as Control).visible = false


func _collect() -> void:
	if _collected:
		return
	_collected = true
	_rows = get_node("Root/Center/Panel/Content/Body/Scroll/Rows") as VBoxContainer
	_footer = get_node("Root/Center/Panel/Content/Body/Footer") as FooterStrip
	_slip = get_node("Root/ConfirmSlip") as ConfirmSlip
	_slip.confirmed.connect(_delete_confirmed)
	(get_node("Root/Center/Panel/Content/Body/CreateButton") as Button).pressed.connect(
			_create)


func is_open() -> bool:
	return _open


# --- Open / close -----------------------------------------------------

func open() -> void:
	if _open or _flow == null or _roster == null:
		return
	if not _flow.push_modal(MODAL_ID, self):
		return
	_open = true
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
	closed.emit()


## A space change frees the space this screen is a child of; if
## that ever happens while the screen is up, its modal layer
## must not be stranded on flow's stack.
func _exit_tree() -> void:
	if _open and _flow != null:
		_flow.close_modal(MODAL_ID)
		_open = false


# --- The list -----------------------------------------------------------

## Rebuild the list from the service's summaries. Nothing is
## cached between refreshes: what the stores hold is what shows.
func refresh() -> void:
	if _loc == null or _roster == null:
		return
	(get_node("Root/Center/Panel/Content/Body/Title") as Label).text = \
			_loc.text("roster.title")
	for child in _rows.get_children():
		child.queue_free()
	var summaries := _roster.characters()
	if summaries.is_empty():
		_rows.add_child(_note(_loc.text("roster.empty")))
	for summary in summaries:
		_rows.add_child(_entry(summary))


func _entry(summary: Dictionary) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var row := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var display_name := str(summary.get("name", ""))
	if display_name.is_empty():
		display_name = str(summary.get("id", ""))
	row.setup(display_name, _summary_value(summary))
	row.pressed.connect(func() -> void: _choose(summary))
	box.add_child(row)
	var delete := Button.new()
	delete.text = _loc.text("roster.delete")
	delete.pressed.connect(func() -> void: _ask_delete(summary))
	box.add_child(delete)
	return box


## The row's value: the character's starting configuration by
## its display name, with the run standing appended when a run
## is in progress. The configuration id maps to its key the way
## the recap maps track ids (hyphens are not key characters).
func _summary_value(summary: Dictionary) -> String:
	var value := ""
	var configuration := str(summary.get("starting_configuration", ""))
	if not configuration.is_empty():
		value = _loc.text("roster.config." + configuration.replace("-", "_"))
	if bool(summary.get("has_active_run", false)):
		var run_note := _loc.text("roster.run_in_progress")
		value = run_note if value.is_empty() else value + " · " + run_note
	return value


# --- Choosing -----------------------------------------------------------

## Choose a character: the refusal first (shown, not swallowed),
## then the screen closes and flow's character choice runs the
## legs. The choice is fire-and-forget from here — the legs
## replace the space this screen lives in, so the screen cannot
## await its own replacement; a leg failure past the refusal
## probe is a system fault, recorded in flow's problems.
func _choose(summary: Dictionary) -> void:
	var character_id := str(summary.get("id", ""))
	if _flow.has_campaign() \
			and _flow.campaign_session().character_id() == character_id:
		close()
		return
	var refusal := _roster.refusal_for(character_id)
	if not refusal.is_empty():
		_footer.set_note(refusal)
		return
	close()
	_flow.enter_character(character_id)


## The create door: the title family's creator, as the main
## menu's own New Game door reaches it.
func _create() -> void:
	close()
	_flow.show_character_creator()


# --- Deletion -----------------------------------------------------------

func _ask_delete(summary: Dictionary) -> void:
	_pending_delete = summary.duplicate(true)
	var display_name := str(summary.get("name", ""))
	if display_name.is_empty():
		display_name = str(summary.get("id", ""))
	_slip.show_slip(
			_loc.text("roster.delete_confirm").format({"name": display_name}),
			_loc.text("roster.delete"), _loc.text("menu.cancel"), true)


func _delete_confirmed() -> void:
	if _pending_delete.is_empty():
		return
	var character_id := str(_pending_delete.get("id", ""))
	_pending_delete = {}
	var active_id := ""
	if _flow.has_campaign():
		active_id = _flow.campaign_session().character_id()
	var result := _roster.delete_character(character_id, active_id)
	match str(result.get("status", "")):
		"ok", "missing":
			refresh()
		"active":
			_footer.set_note(_loc.text("roster.delete_active"))
		_:
			_footer.set_note(_loc.text("roster.delete_failed"))


# --- Input ----------------------------------------------------------------

## Back is one layer: the confirm slip takes it while it is up;
## at the screen's root, Back closes the screen.
func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		if _slip.is_up():
			_slip.back()
		else:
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
	(get_node("Root/Center/Panel/Content/Body/CreateButton") as Button).text = \
		_loc.text("roster.create")


## Focus-on-open: the first character row, or the create button
## on an empty roster — the screen's primary control.
func _grab_first_focus() -> void:
	if not _open:
		return
	for child in _rows.get_children():
		if child is HBoxContainer and (child as HBoxContainer).get_child_count() > 0:
			var row := (child as HBoxContainer).get_child(0) as Control
			if row != null:
				row.grab_focus()
				return
	(get_node("Root/Center/Panel/Content/Body/CreateButton") as Button).grab_focus()


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

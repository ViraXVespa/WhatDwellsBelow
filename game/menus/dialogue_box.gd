class_name DialogueBox
extends CanvasLayer

## The conversation box (design/world/story-and-dialogue.md;
## design/ui/menus-and-hud.md's modal discipline).
##
## PRESENTATION over DialogueService — the box walks nothing
## and evaluates nothing: it renders what the service's
## current() yields (speaker, resolved line, offered choices)
## and calls the service's doors (advance / choose / end) as
## the player acts. Leaving and returning shows exactly what
## the walk holds, because the walk is the service's.
##
## It is a modal surface in the established discipline: built
## in code (the recap's precedent — its content is per-
## conversation data, not a fixed layout), registered on
## flow's modal stack under MODAL_ID while up, and dismissed
## through its own close door, which ends the conversation
## at the service. One box, one conversation: present()
## refuses while a conversation is already up (the service
## enforces the same rule one layer down).
##
## The speaker's display name resolves through the string
## door as dialogue.speaker.<speaker id> — speakers are cast
## ids in the trees, and their names are strings like every
## other line (a speaker with no name key renders the key,
## the loc layer's visible-gap discipline). Every other
## string here goes through the door too.

signal finished

## The modal-stack id flow registers this surface under.
const MODAL_ID := "dialogue"

var _flow: FlowService
var _loc: LocService
var _dialogue: DialogueService
var _open := false

var _root: PanelContainer
var _speaker_label: Label
var _line_label: Label
var _choices_box: VBoxContainer
var _continue_button: Button


## The host hands the box the coordinator it lives under and
## the services it composes over: the string door and the
## dialogue service whose walk this is.
func setup(flow: FlowService, loc: LocService, dialogue: DialogueService) -> void:
	_flow = flow
	_loc = loc
	_dialogue = dialogue
	_build()


func _build() -> void:
	if _root != null:
		return
	_root = PanelContainer.new()
	_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_root.custom_minimum_size = Vector2(640, 0)
	_root.position = Vector2(-320, -190)
	_root.visible = false
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_root.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	_speaker_label = Label.new()
	column.add_child(_speaker_label)
	_line_label = Label.new()
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_line_label)
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 4)
	column.add_child(_choices_box)
	_continue_button = Button.new()
	_continue_button.text = _loc.text("dialogue.chrome.continue") \
			if _loc != null else "dialogue.chrome.continue"
	_continue_button.pressed.connect(confirm)
	column.add_child(_continue_button)
	add_child(_root)


func is_open() -> bool:
	return _open


## Present a conversation: start the walk at the service,
## register on flow's modal stack, and render the first
## line. Returns false — and shows nothing — when the start
## is refused (a conversation already active, an unknown
## tree, state not open).
func present(tree_id: String) -> bool:
	if _open or _flow == null or _dialogue == null:
		return false
	var started := _dialogue.start(tree_id)
	if str(started.get("status", "")) != "started":
		return false
	if not _flow.push_modal(MODAL_ID, self):
		_dialogue.end_conversation()
		return false
	_open = true
	_root.visible = true
	_refresh()
	return true


## Render the service's current presentation exactly: the
## speaker's name, the resolved line, one button per offered
## choice, and Continue only when no choice is offered.
func _refresh() -> void:
	var view := _dialogue.current()
	if not bool(view.get("active", false)):
		_close()
		return
	_speaker_label.text = _loc.text("dialogue.speaker.%s"
			% str(view.get("speaker", ""))) if _loc != null \
			else str(view.get("speaker", ""))
	_line_label.text = str(view.get("text", ""))
	for child in _choices_box.get_children():
		child.queue_free()
	var choices: Array = view.get("choices", [])
	var first_button: Button = null
	for entry in choices:
		var choice: Dictionary = entry
		var button := Button.new()
		button.text = str(choice.get("text", ""))
		var index := int(choice.get("index", 0))
		button.pressed.connect(func() -> void: choose(index))
		_choices_box.add_child(button)
		if first_button == null:
			first_button = button
	_continue_button.visible = choices.is_empty()
	if first_button != null:
		first_button.grab_focus.call_deferred()
	else:
		_continue_button.grab_focus.call_deferred()


## The advance seam (the Continue button; checks and smokes
## drive it the same way): advance the walk, render the new
## line, and close when the conversation has ended.
func confirm() -> void:
	if not _open:
		return
	var result := _dialogue.advance()
	if str(result.get("status", "")) == "ended":
		_close()
		return
	_refresh()


## The choice seam (a choice button): take the choice at the
## service and render where the walk lands.
func choose(index: int) -> void:
	if not _open:
		return
	var result := _dialogue.choose(index)
	if str(result.get("status", "")) == "ended":
		_close()
		return
	_refresh()


## Close the box: end the conversation at the service (the
## player walked away — state already set stays set), leave
## the modal stack, and hide.
func close() -> void:
	if not _open:
		return
	_dialogue.end_conversation()
	_close()


func _close() -> void:
	_open = false
	if _root != null:
		_root.visible = false
	if _flow != null:
		_flow.close_modal(MODAL_ID)
	finished.emit()

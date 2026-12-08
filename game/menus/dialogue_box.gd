class_name DialogueBox
extends CanvasLayer

## The conversation box (design/world/story-and-dialogue.md;
## design/ui/menus-and-hud.md's modal discipline).
##
## PRESENTATION over DialogueService — the box selects nothing
## and evaluates nothing: it renders what the service's
## current() yields (speaker name, resolved line) and calls
## the service's doors (advance / end) as the player acts.
## Leaving and returning shows exactly what the conversation
## holds, because the conversation is the service's.
##
## When the current line carries an authored decision, the
## box renders its offered options as buttons (in the
## service's order — authored order) in place of Continue:
## picking one calls the service's pick() door, and walking
## away is close(), as ever. An option's consequence tag is
## shown as itself, in brackets after its words — the tag's
## presence, rendered minimally; what treatment a tag maps
## to is a UI design question this box does not invent an
## answer to. The check marker and the icon reference ride
## the service's presentation data and are not rendered
## here: no skill-check resolution and no icon machinery
## exists in this surface yet, and neither is faked.
##
## It is a modal surface in the established discipline: built
## in code (the recap's precedent — its content is
## per-conversation data, not a fixed layout), registered on
## flow's modal stack under MODAL_ID while up, and dismissed
## through its own doors. One box, one conversation: present()
## refuses while a conversation is already up (the service
## enforces the same rule one layer down).
##
## Every string goes through the localization service — the
## speaker's name arrives resolved from the service (the
## junction's name field, through the one door), and the
## chrome's one word is a string key like every other.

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
var _options_box: VBoxContainer
var _continue_button: Button


## The host hands the box the coordinator it lives under and
## the services it composes over: the string door and the
## dialogue service whose conversation this is.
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
	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 4)
	column.add_child(_options_box)
	_continue_button = Button.new()
	_continue_button.text = _loc.text("dialogue.chrome.continue") \
			if _loc != null else "dialogue.chrome.continue"
	_continue_button.pressed.connect(confirm)
	column.add_child(_continue_button)
	add_child(_root)


func is_open() -> bool:
	return _open


## Present a conversation with a subject: start it at the
## service, register on flow's modal stack, and render the
## selected line. Returns false — and shows nothing — when
## the start is refused (a conversation already up, the
## subject silent, the state not open).
func present(subject_id: String) -> bool:
	if _open or _flow == null or _dialogue == null:
		return false
	var result := _dialogue.talk(subject_id)
	if str(result.get("status", "")) != "ok":
		return false
	if not _flow.push_modal(MODAL_ID, self):
		_dialogue.end_conversation()
		return false
	_open = true
	_render()
	_root.visible = true
	return true


## Render the service's current line: speaker and text, both
## already resolved through the string door by the service.
## A decision standing on the line replaces Continue with
## its option buttons (see the header for the tag rendering).
func _render() -> void:
	var current := _dialogue.current()
	_speaker_label.text = str(current.get("speaker_name", ""))
	_line_label.text = str(current.get("text", ""))
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.free()
	var decision: Dictionary = current.get("decision", {})
	_continue_button.visible = decision.is_empty()
	if decision.is_empty():
		return
	for option in (decision["options"] as Array):
		var orow: Dictionary = option
		var button := Button.new()
		var label := str(orow.get("text", ""))
		var tag := str(orow.get("consequence", ""))
		if tag != "":
			label += " [" + tag + "]"
		button.text = label
		var option_id := str(orow.get("id", ""))
		button.pressed.connect(func() -> void: choose(option_id))
		_options_box.add_child(button)


## The player's pick of a presented option: the service
## records it and ends the conversation, so the box
## dismisses through the same door as confirm / close. A
## refused pick (the option is no longer offered) leaves
## the box standing, re-rendered on what the conversation
## now holds.
func choose(option_id: String) -> void:
	if not _open:
		return
	if _dialogue.pick(option_id):
		_dismiss()
	else:
		_render()


## The player's Continue: advance past the presented line —
## in the landed dialog model that ends the conversation, so
## the box dismisses itself through the same door as close().
func confirm() -> void:
	if not _open:
		return
	_dialogue.advance()
	_dismiss()


## Close the box, ending the conversation at the service
## (the player walks away mid-line).
func close() -> void:
	if not _open:
		return
	_dialogue.end_conversation()
	_dismiss()


func _dismiss() -> void:
	_open = false
	_root.visible = false
	_flow.close_modal(MODAL_ID)
	finished.emit()

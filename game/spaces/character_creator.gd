extends Control

## Character creator — AUTHORED scene (architecture §12). Placeholder
## skeleton content. The real flow is designed in
## design/ui/character-creation.md and doubles as the testbed for
## DepthDriver's paperdoll/customization system (architecture §5) —
## including the settled starting-weapon pick (combat decisions,
## 2026-12-07), which lands when that flow is built.

var _flow: FlowService
var _loc: LocService

@onready var _title: Label = $VBox/Title
@onready var _note: Label = $VBox/Note
@onready var _back_button: Button = $VBox/BackButton


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	_title.text = _loc.text("character.title")
	_note.text = _loc.text("character.placeholder_note")
	_back_button.text = _loc.text("menu.back")
	_back_button.pressed.connect(func() -> void: _flow.show_main_menu())
	_back_button.grab_focus()

extends Control

## Main menu — AUTHORED scene (architecture §12: structured spaces are
## authored). Placeholder skeleton content: a title and the three
## routes the flow offers. Real menu design lands with the UI design
## docs (design/ui/menus-and-hud.md).

var _flow: FlowService
var _loc: LocService

@onready var _title: Label = $VBox/Title
@onready var _new_game_button: Button = $VBox/NewGameButton
@onready var _hub_button: Button = $VBox/HubButton
@onready var _dungeon_button: Button = $VBox/DungeonButton


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	# Services arrive via setup(), which the flow calls before _ready.
	_title.text = _loc.text("game.title")
	_new_game_button.text = _loc.text("menu.new_game")
	_hub_button.text = _loc.text("menu.enter_hub")
	_dungeon_button.text = _loc.text("menu.enter_dungeon")
	_new_game_button.pressed.connect(func() -> void: _flow.show_character_creator())
	_hub_button.pressed.connect(func() -> void: _flow.show_hub())
	_dungeon_button.pressed.connect(func() -> void: _flow.show_dungeon())
	_new_game_button.grab_focus()

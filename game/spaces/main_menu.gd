extends Control

## Main menu — AUTHORED scene (architecture §12: structured spaces are
## authored). Placeholder skeleton content: a title and the one route
## the title family owns outright — New Game into the character
## creator (design/ui/character-creation.md: title → characters →
## creator is one flow family). The hub and the dungeon are reached
## by flow's legs once a character is chosen (boot-and-flow.md's
## closed leg set); the real title inventory (Continue, Characters,
## Settings, Quit — design/ui/menus-and-hud.md) lands with the
## character roster and the menus.

var _flow: FlowService
var _loc: LocService

@onready var _title: Label = $VBox/Title
@onready var _new_game_button: Button = $VBox/NewGameButton


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	# Services arrive via setup(), which the flow calls before _ready.
	_title.text = _loc.text("game.title")
	_new_game_button.text = _loc.text("menu.new_game")
	_new_game_button.pressed.connect(func() -> void: _flow.show_character_creator())
	_new_game_button.grab_focus()

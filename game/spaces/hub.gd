extends Node2D

## The hub — AUTHORED scene (architecture §12). Vylenheim, the
## guild foothold (design/world/hub.md): the place itself is
## still the skeleton's placeholder yard — its growth, layout
## spec, and units arrive with their systems — but two of its
## settled surfaces are live here, reached from the hub as the
## docs place them:
##
## - The NOTICE BOARD (design/systems/quests.md): the guild
##   board unit, opening the board screen over the quest
##   service's store (game/menus/board_screen).
## - The character ROSTER HOME (design/world/hub.md: creating
##   and selecting among a campaign's characters lives in the
##   hub): the same roster screen the title's Characters entry
##   opens (game/menus/roster_screen).
## - The PRACTICE YARD (design/world/hub.md: the TEST DUMMY is
##   a carried hub unit): the yard at the dummy hosts the
##   player combat core (game/spaces/practice_yard).
##
## All are presentation over their services; the hub space
## hosts them and owns neither board, roster, nor combat state.

var _flow: FlowService
var _loc: LocService
var _campaign: CampaignSession

@onready var _title: Label = $Title
@onready var _board_button: Button = $UI/Doors/BoardButton
@onready var _characters_button: Button = $UI/Doors/CharactersButton
@onready var _board: BoardScreen = $BoardScreen
@onready var _roster_screen: RosterScreen = $RosterScreen
@onready var _yard: PracticeYard = $PracticeYard
@onready var _dummy_label: Label = $DummyLabel


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


## The campaign session, handed over by flow when the hub is built
## by the title → hub leg (boot-and-flow.md: the session is handed
## to spaces through the same injection as every other service).
func setup_campaign(session: CampaignSession) -> void:
	_campaign = session


func _ready() -> void:
	_title.text = _loc.text("hub.title")
	_board_button.text = _loc.text("hub.notice_board")
	_characters_button.text = _loc.text("menu.characters")
	var quests := _flow.quests()
	var roster := _flow.roster()
	var input := _flow.input_service()
	_board.setup(_flow, _loc, input, quests)
	_roster_screen.setup(_flow, _loc, input, roster)
	_dummy_label.text = _loc.text("hub.dummy")
	_yard.setup(_flow, _loc, input)
	_board_button.disabled = quests == null
	_characters_button.disabled = roster == null
	_board_button.pressed.connect(func() -> void: _board.open())
	_characters_button.pressed.connect(func() -> void: _roster_screen.open())

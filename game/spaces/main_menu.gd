extends Control

## Main menu — AUTHORED scene (architecture §12: structured
## spaces are authored). The title screen of the closed menu
## inventory (design/ui/menus-and-hud.md): Play/Continue,
## Characters, Updates, Settings, Quit — owner flow, entry
## boot → title.
##
## What each entry does:
## - Play/Continue is one door whose shape follows the roster:
##   no characters → the create path is what is offered (the
##   button IS New Game, into the creator — the first-run flow
##   of character-creation.md); a character with a run in
##   progress → Continue, entering that character; otherwise
##   Play — entering the one character, or opening the roster
##   home to choose when there are several. Entering moves by
##   flow's legs, never by teleport, and a below-floor
##   character's fast door defers to the roster home, where the
##   refusal is surfaced properly.
## - Characters opens the roster home (game/menus/roster_screen)
##   — the same screen the hub's roster surface opens.
## - Updates opens the what's-new layer
##   (game/menus/updates_screen), fed by the changelog
##   mechanics; the version gate also opens it on arrival when
##   a release exists the player has not seen.
## - Settings hosts the pause shell's Settings PAGE (the same
##   authored page, not a second build) in a title-side layer
##   on flow's modal stack — Settings lives on the title as
##   well as in pause (menus-and-hud.md), because a first-run
##   player must be able to set things before starting.
## - Quit leaves the game.
##
## The hub and the dungeon are reached by flow's legs once a
## character is chosen (boot-and-flow.md's closed leg set).
##
## The tagline under the title is the 0.1.0 mystery-planting
## set's headline beat (design/world/story-and-dialogue.md):
## the game's name is the headline question, and the line
## under it states the not-knowing — it asks, it never
## answers.

var _flow: FlowService
var _loc: LocService
var _roster: RosterService
var _settings: SettingsService
var _input: InputService
var _mode := "create"
var _mode_character := ""
var _settings_open := false
var _fade := MenuFade.new()

@onready var _title: Label = $VBox/Title
@onready var _tagline: Label = $VBox/Tagline
@onready var _play_button: Button = $VBox/PlayButton
@onready var _characters_button: Button = $VBox/CharactersButton
@onready var _updates_button: Button = $VBox/UpdatesButton
@onready var _settings_button: Button = $VBox/SettingsButton
@onready var _quit_button: Button = $VBox/QuitButton
@onready var _roster_screen: RosterScreen = $RosterScreen
@onready var _updates_screen: UpdatesScreen = $UpdatesScreen
@onready var _settings_layer: CanvasLayer = $SettingsLayer
# The Settings page's own script (a PanelFrame page); untyped
# here because the page class is reached by its scene, not a
# class name — its setup/refresh/back_layer are called directly.
@onready var _settings_page = $SettingsLayer/Center/SettingsPage


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	# Services arrive via setup(), which the flow calls before
	# _ready; the domain services come through flow's handover.
	_roster = _flow.roster()
	_settings = _flow.settings_service()
	_input = _flow.input_service()
	_title.text = _loc.text("game.title")
	_tagline.text = _loc.text("game.tagline")
	if _roster != null:
		_roster_screen.setup(_flow, _loc, _input, _roster)
		_roster_screen.closed.connect(_refresh_title)
	if _settings != null:
		_updates_screen.setup(_flow, _loc, _input, _settings)
		_settings_page.setup(_loc, _settings, _input,
				_flow.bug_report_service())
	_play_button.pressed.connect(_on_play)
	_characters_button.pressed.connect(func() -> void: _roster_screen.open())
	_updates_button.pressed.connect(func() -> void: _updates_screen.open())
	_settings_button.pressed.connect(_open_settings)
	_quit_button.pressed.connect(func() -> void: get_tree().quit())
	_refresh_title()
	_play_button.grab_focus()
	# The what's-new gate (menus-and-hud.md): a release the
	# player has not seen presents itself on arrival. Deferred —
	# the title is still being installed this frame.
	if _settings != null and _updates_screen.has_unseen():
		_updates_screen.open.call_deferred()


## The title's standing, re-derived from the roster: which
## shape the Play/Continue door takes, and which entries are
## live. Runs on arrival and whenever the roster home closes
## (characters may have been created or deleted behind it).
func _refresh_title() -> void:
	var characters: Array = []
	if _roster != null:
		characters = _roster.characters()
	_mode = "create"
	_mode_character = ""
	for summary in characters:
		if bool((summary as Dictionary).get("has_active_run", false)):
			_mode = "continue"
			_mode_character = str((summary as Dictionary).get("id", ""))
			break
	if _mode == "create" and not characters.is_empty():
		_mode = "play"
	match _mode:
		"continue":
			_play_button.text = _loc.text("menu.continue")
		"play":
			_play_button.text = _loc.text("menu.play")
		_:
			_play_button.text = _loc.text("menu.new_game")
	_characters_button.text = _loc.text("menu.characters")
	_updates_button.text = _loc.text("menu.updates")
	_settings_button.text = _loc.text("menu.page.settings")
	_quit_button.text = _loc.text("menu.quit")
	_characters_button.disabled = _roster == null
	_updates_button.disabled = _settings == null
	_settings_button.disabled = _settings == null


func _on_play() -> void:
	match _mode:
		"create":
			_flow.show_character_creator()
		"continue":
			_enter(_mode_character)
		"play":
			var characters := _roster.characters()
			if characters.size() == 1:
				_enter(str((characters[0] as Dictionary).get("id", "")))
			else:
				_roster_screen.open()


## Enter a character through flow's legs. A below-floor
## character defers to the roster home instead: choosing there
## surfaces the service's refusal in plain words.
func _enter(character_id: String) -> void:
	if _roster != null and not _roster.refusal_for(character_id).is_empty():
		_roster_screen.open()
		return
	_flow.enter_character(character_id)


# --- The title-side Settings layer -------------------------------------

func _open_settings() -> void:
	if _settings_open or _settings == null:
		return
	if not _flow.push_modal("title_settings", _settings_layer):
		return
	_settings_open = true
	_settings_page.refresh()
	_settings_layer.visible = true
	_fade.fade_in(_settings_page)
	var buttons: Array[Button] = []
	_collect_buttons(_settings_page, buttons)
	if not buttons.is_empty():
		buttons[0].grab_focus.call_deferred()


func _close_settings() -> void:
	if not _settings_open:
		return
	_settings_open = false
	if _flow.current_modal() == "title_settings":
		_flow.pop_modal()
	else:
		_flow.close_modal("title_settings")
	_fade.fade_out(_settings_page,
			func() -> void: _settings_layer.visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if not _settings_open:
		return
	if event.is_action_pressed("ui_cancel"):
		# Back is one layer: the page's category layer first.
		if bool(_settings_page.call("back_layer")):
			get_viewport().set_input_as_handled()
			return
		_close_settings()
		get_viewport().set_input_as_handled()


func _collect_buttons(node: Node, into: Array[Button]) -> void:
	for child in node.get_children():
		if child is Button:
			into.append(child as Button)
		_collect_buttons(child, into)

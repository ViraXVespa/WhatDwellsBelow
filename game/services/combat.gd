class_name CombatService
extends RefCounted

## The combat service (design/systems/combat.md,
## CM-systems-combat; roster: design/systems/boot-and-flow.md).
##
## Owns the current character's combat core: when flow's
## title → hub leg chooses a character, the service builds the
## delver's PlayerCombat from the character record's starting
## configuration (the settled creation pick) over the combat
## set's attack definitions, and binds the progression service
## flow hands it, so the core's grants land on the same
## character the legs opened progression for. At return to
## title the core is closed with the campaign.
##
## The service is the Abilities page's and the practice yard's
## one door onto the core: the page reads the special options
## and asks for swaps through here, the yard ticks the core
## through here. Neither reaches past it.
##
## Two state notes, stated plainly:
## - The equipped special is SESSION state: it opens on the
##   loadout's first option each time a character is chosen.
##   No doc settles a saved home for it yet (the character
##   record is the roster's; a combat store is unbuilt), so
##   none is invented here.
## - The core the service builds is at HUB venue: the practice
##   yard is the only space hosting combat today, and hub
##   practice pays hub grants. A dungeon floor's combat will
##   re-venue when that build lands.

var _game_data: GameDataService
var _player: PlayerCombat
var _character_id: String = ""
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func bind(game_data: GameDataService) -> void:
	_game_data = game_data


func problems() -> Array[String]:
	return _problems.duplicate()


func is_open() -> bool:
	return _player != null


func character_id() -> String:
	return _character_id


func player() -> PlayerCombat:
	return _player


## Opens combat on the chosen character: the record's starting
## configuration assembles the loadout from the combat set.
## Refuses (false, problem recorded) on an unsettled or unknown
## configuration — a delver whose weapons have no definitions
## does not take the field.
func open_character(id: String, record: Dictionary,
		progression: ProgressionService) -> bool:
	close_character()
	if _game_data == null:
		_add_problem("combat used before bind()")
		return false
	var configuration_id := str(record.get("starting_configuration", ""))
	var configuration: Dictionary = {}
	for entry in _game_data.get_set("starting_configurations").get("configurations", []):
		if str(entry.get("id", "")) == configuration_id:
			configuration = entry
			break
	if configuration.is_empty():
		_add_problem("combat: character '%s' has unsettled starting configuration '%s'"
				% [id, configuration_id])
		return false
	var set_data := _game_data.get_set("combat")
	var loadout_problems: Array[String] = []
	var loadout := WeaponAttacks.build_loadout(
			set_data.get("weapons", {}), configuration, loadout_problems)
	for problem in loadout_problems:
		_add_problem(problem)
	if loadout.is_empty():
		return false
	_player = PlayerCombat.new()
	_player.setup(loadout, set_data.get("player", {}), ProgressionService.VENUE_HUB,
			Vector2.ZERO)
	_player.bind_progression(progression)
	_character_id = id
	return true


func close_character() -> void:
	_player = null
	_character_id = ""


# --- The Abilities page's doors -----------------------------------------

func available_specials() -> Array[Dictionary]:
	if _player == null:
		return []
	return _player.special_options()


func equipped_special() -> String:
	return "" if _player == null else _player.equipped_special()


func pending_special() -> String:
	return "" if _player == null else _player.pending_special()


func request_equip(special_id: String) -> Dictionary:
	if _player == null:
		return {"status": "unknown"}
	return _player.request_equip(special_id)


## The pause menu has closed (the shell calls this on close):
## a pending special swap lands, with its fresh cooldown.
func note_pause_closed() -> void:
	if _player != null:
		_player.note_pause_closed()


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("CombatService: " + problem)

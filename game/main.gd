extends Node

## Boot (design/systems/boot-and-flow.md, CM-systems-boot).
##
## The boot scene is a composer, not a hub: it constructs the domain
## services, hands each one only what it owns, and starts the flow at
## the main menu. Services are passed down through setup() calls —
## there is no App autoload and no global state bag (architecture §1).

var _loc: LocService
var _game_data: GameDataService
var _flow: FlowService


func _ready() -> void:
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_flow = FlowService.new()
	add_child(_flow)
	_flow.bind(self, _loc)
	_flow.show_main_menu()
	if "--wdb-boot-smoke" in OS.get_cmdline_user_args():
		_boot_smoke()


## Headless boot verification: after the first frames, report the
## skeleton's vital signs and quit. The dev harness in
## WhatDwellsBelow-tools drives the game from outside; this flag is the
## seam it (and a developer at a shell) can smoke the boot through.
func _boot_smoke() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var visited: Array[String] = [_flow.current_space()]
	# Walk every route the flow offers: all three authored spaces and
	# the code-built dungeon floor must instantiate without errors.
	_flow.show_hub()
	await get_tree().process_frame
	visited.append(_flow.current_space())
	_flow.show_character_creator()
	await get_tree().process_frame
	visited.append(_flow.current_space())
	_flow.show_dungeon()
	await get_tree().process_frame
	visited.append(_flow.current_space())
	_flow.show_main_menu()
	await get_tree().process_frame
	var problems := _game_data.problems()
	problems.append_array(_loc.problems())
	print("WDB BOOT OK spaces=%s strings=%d subjects=%d data_problems=%d" % [
		",".join(visited), _loc.key_count(),
		_game_data.subject_ids().size(), problems.size()])
	for problem in problems:
		print("WDB DATA PROBLEM: ", problem)
	get_tree().quit()

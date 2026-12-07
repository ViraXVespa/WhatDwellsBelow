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
	if "--wdb-data-selftest" in OS.get_cmdline_user_args():
		_data_selftest()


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
	print("WDB BOOT OK spaces=%s strings=%d subjects=%d sets=%d data_problems=%d" % [
		",".join(visited), _loc.key_count(),
		_game_data.subject_ids().size(), _game_data.set_names().size(),
		problems.size()])
	for problem in problems:
		print("WDB DATA PROBLEM: ", problem)
	get_tree().quit()


## Headless exercise of the data layer's lookup doors (the prove
## seam tests/test_data_layer.py drives): a hit through the
## fail-loud door, the two loud misses, and a named-set read. The
## misses print EXPECTED-FAIL markers so a test can tell the loud
## failure happened on purpose; the push_error output rides along
## on stderr, which is the loud part.
func _data_selftest() -> void:
	await get_tree().process_frame
	var role: Variant = _game_data.get_value("great-axe", "hand_role")
	print("WDB DATA SELFTEST hit great-axe.hand_role=%s" % str(role))
	var absent: Variant = _game_data.get_value("no-such-subject", "hand_role")
	print("WDB DATA SELFTEST miss-subject null=%s EXPECTED-FAIL" % str(absent == null))
	var no_key: Variant = _game_data.get_value("great-axe", "no_such_key")
	print("WDB DATA SELFTEST miss-key null=%s EXPECTED-FAIL" % str(no_key == null))
	var floors: Variant = _game_data.get_set_value("descent_structure", "total_floors")
	print("WDB DATA SELFTEST set descent_structure.total_floors=%s" % str(floors))
	var normal: Dictionary = _game_data.get_subject("no-such-subject")
	print("WDB DATA SELFTEST absent-subject-is-normal empty=%s" % str(normal.is_empty()))
	get_tree().quit()

class_name FlowService
extends Node

## Flow coordination (design/architecture.md §1, CM-systems-flow).
##
## Owns exactly one thing: which space the game is currently showing,
## and the transitions between spaces. It is a designed seam, not a
## hub — it holds no settings, no run state, and no other system's
## data. Spaces receive the narrow services they need through their
## `setup()` call when the flow shows them.
##
## Spaces are the hybrid split of architecture §12: structured spaces
## are authored scenes (main menu, hub, character creator); generated
## content (the dungeon floor) is built in code by the dungeon builder.

signal space_changed(space_id: String)

const MENU_SCENE := "res://game/spaces/main_menu.tscn"
const HUB_SCENE := "res://game/spaces/hub.tscn"
const CHARACTER_SCENE := "res://game/spaces/character_creator.tscn"

var _host: Node
var _loc: LocService
var _current: Node = null
var _current_id: String = ""


## The boot scene calls this once. `host` is the node spaces are
## parented to; services are passed in, never fetched from a global.
func bind(host: Node, loc: LocService) -> void:
	_host = host
	_loc = loc


func current_space() -> String:
	return _current_id


func show_main_menu() -> void:
	_show_scene("main_menu", MENU_SCENE)


func show_hub() -> void:
	_show_scene("hub", HUB_SCENE)


func show_character_creator() -> void:
	_show_scene("character_creator", CHARACTER_SCENE)


## Generated content takes the code-built path: no scene file exists
## for a dungeon floor; the builder constructs it at runtime.
func show_dungeon() -> void:
	var floor_node := DungeonBuilder.build_floor(_loc)
	_adopt("dungeon", floor_node)


func _show_scene(space_id: String, scene_path: String) -> void:
	var packed := load(scene_path) as PackedScene
	var instance := packed.instantiate()
	_adopt(space_id, instance)


func _adopt(space_id: String, node: Node) -> void:
	if _current != null:
		_current.queue_free()
	_current = node
	_current_id = space_id
	if node.has_method("setup"):
		node.call("setup", self, _loc)
	_host.add_child(node)
	space_changed.emit(space_id)

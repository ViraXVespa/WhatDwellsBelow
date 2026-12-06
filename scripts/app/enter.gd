extends Object

## Split from app.gd: _pump_enter_async, _open_debug, _on_node_added....

const AppFlow := preload("res://scripts/app/app_flow.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")
const Boot := preload("res://scripts/app/app_boot.gd")
const SpriteFilt := preload("res://scripts/world/sprite_filter.gd")

static func _pump_enter_async(host: Node) -> void:
	if host.get("_enter_pumped") == true:
		return
	host.set("_enter_pumped", true)
	await AppFlow.pump_fps(host, false)
	var scene: Node = Touch.scene_host()
	if scene != null and scene.get("data") != null:
		(load("res://scripts/graphics/light_rt.gd") as GDScript).finish_plan(scene)
		await host.get_tree().process_frame
		await host.get_tree().process_frame
	if host.present and host.present.has_method("release_enter"):
		host.present.release_enter()

static func _open_debug(host: Node) -> void:
	Boot.ensure_debug(host)
	if host.debug and host.debug.has_method("show_menu"):
		host.debug.show_menu()

static func _on_node_added(_host: Node, n: Node) -> void:
	if n is Sprite3D:
		SpriteFilt.apply_sprite(n as Sprite3D)

static func _after_enter(host: Node) -> void:
	host.ui_open = false
	Touch.clear_world()
	host.begin_run()

static func _in_world(host: Node) -> bool:
	return host.get_tree().get_first_node_in_group("player") != null

static func _play_from_menu_async(host: Node) -> void:
	await AppFlow.play_from_menu_async(host)

static func _launch_archive_async(host: Node, id: String) -> void:
	await AppFlow.launch_archive_async(host, id)

static func _dungeon_load_timing_async(host: Node) -> void:
	await AppFlow.dungeon_load_timing_async(host)

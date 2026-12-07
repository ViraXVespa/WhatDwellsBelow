class_name MenuFade
extends RefCounted

## The one transition helper (design/ui/menus-and-hud.md,
## transition law: every menu layer fades through ONE helper;
## input never waits for a fade; a closing layer becomes a
## non-processing ghost; tab/page changes inside a menu stay
## instant — they never call this).
##
## Fades are fire-and-forget tweens on the layer's modulate: the
## caller never awaits one. Fading out first makes the layer a
## ghost (no input, no processing), then fades; fading in restores
## processing and input as the fade starts. A layer outside the
## tree (headless checks, unit probes) is set to its end state at
## once — the law is about feel, not about blocking on a tree.

const FADE_SECONDS := 0.15

var _tweens: Dictionary = {}


func fade_in(layer: CanvasItem) -> void:
	_kill(layer)
	layer.visible = true
	if layer is Control:
		(layer as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	if layer is Node:
		(layer as Node).set_process(true)
	if not _can_tween(layer):
		layer.modulate.a = 1.0
		return
	layer.modulate.a = 0.0
	var tween := (layer as Node).create_tween()
	_tweens[layer.get_instance_id()] = tween
	tween.tween_property(layer, "modulate:a", 1.0, FADE_SECONDS)


func fade_out(layer: CanvasItem, on_done: Callable = Callable()) -> void:
	_kill(layer)
	if layer is Control:
		(layer as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if layer is Node:
		(layer as Node).set_process(false)
	if not _can_tween(layer):
		layer.modulate.a = 0.0
		layer.visible = false
		if on_done.is_valid():
			on_done.call()
		return
	var tween := (layer as Node).create_tween()
	_tweens[layer.get_instance_id()] = tween
	tween.tween_property(layer, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(func() -> void:
		layer.visible = false
		if on_done.is_valid():
			on_done.call())


func _can_tween(layer: CanvasItem) -> bool:
	return layer is Node and (layer as Node).is_inside_tree()


func _kill(layer: CanvasItem) -> void:
	var id := layer.get_instance_id()
	if _tweens.has(id):
		var tween: Tween = _tweens[id]
		if tween != null and tween.is_valid():
			tween.kill()
		_tweens.erase(id)

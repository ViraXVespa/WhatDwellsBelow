class_name ChromeFrame
extends Control

## The engine-drawn panel frame (design/content/ui-art.md bucket
## (b): frames and panels are geometry the engine draws, not
## generated pictures; design/ui/menus-and-hud.md: shared chrome
## is authored, reusable components).
##
## One draw routine behind every menu panel: a filled plate, an
## outer border, a hairline inset, and corner ticks. Generated
## art (bucket (a)) arrives through the DepthDriver export later
## and slots into the pages this frame hosts; the frame itself
## never carries art or text.

const PLATE := Color(0.09, 0.09, 0.13, 0.97)
const EDGE := Color(0.55, 0.52, 0.48)
const EDGE_INNER := Color(0.30, 0.29, 0.30)
const ACCENT := Color(0.85, 0.65, 0.30)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, PLATE)
	draw_rect(rect, EDGE, false, 2.0)
	draw_rect(rect.grow(-5.0), EDGE_INNER, false, 1.0)
	# Corner ticks: a short accent run along each corner, the
	# frame's only ornament.
	var tick := 14.0
	var corners: Array[Vector2] = [
		Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]
	var dirs: Array[Vector2] = [
		Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in corners.size():
		var c := corners[i]
		var d := dirs[i]
		draw_line(c + Vector2(d.x * 2.0, 0), c + Vector2(d.x * (tick + 2.0), 0),
				ACCENT, 2.0)
		draw_line(c + Vector2(0, d.y * 2.0), c + Vector2(0, d.y * (tick + 2.0)),
				ACCENT, 2.0)

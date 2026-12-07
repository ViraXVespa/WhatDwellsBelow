class_name PanelFrame
extends PanelContainer

## The journal/panel frame (design/ui/menus-and-hud.md: shared
## chrome is authored, reusable components — the journal/panel
## frame, the tab strip, the footer strip, the confirm slip —
## composed by pages, not rebuilt per screen).
##
## An authored PanelContainer whose plate and border are drawn by
## the shared ChromeFrame (engine-drawn, ui-art bucket (b)); the
## panel's own theme plate is emptied so only the drawn frame
## shows. Pages compose this scene as their root and build into
## content(); menus that need a bare frame instance it the same
## way. Nothing here carries text or art paths.

const CONTENT_MARGIN := 18.0


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var margins := get_node_or_null("Content") as MarginContainer
	if margins != null:
		margins.add_theme_constant_override("margin_left", int(CONTENT_MARGIN))
		margins.add_theme_constant_override("margin_right", int(CONTENT_MARGIN))
		margins.add_theme_constant_override("margin_top", int(CONTENT_MARGIN))
		margins.add_theme_constant_override("margin_bottom", int(CONTENT_MARGIN))


## The container pages build their content into.
func content() -> Container:
	return get_node("Content") as Container

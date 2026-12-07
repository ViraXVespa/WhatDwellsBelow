class_name FooterStrip
extends HBoxContainer

## The footer strip (design/ui/menus-and-hud.md: shared chrome;
## footer law — the prompt footer shows Select + Back with the
## current scheme's glyphs, and button captions are verbs only:
## glyphs are never baked into text).
##
## Each hint renders as two labels: the glyph chip (the current
## scheme's bind text, from the input system's Prompts facade —
## glyph ART is DepthDriver content and arrives through the
## export; until then the chip text is the facade's own fallback)
## and the verb caption, resolved by the composing menu through
## the string door and handed in as text. Call refresh() when the
## scheme may have changed (the composing menu does so on open).

var _prompts: Prompts
var _hints: Array = []


## hints: an Array of [action_id, verb_text] pairs, in display
## order. The standard footer is [["ui_accept", Select],
## ["ui_cancel", Back]] — the law's Select + Back.
func setup(prompts: Prompts, hints: Array) -> void:
	_prompts = prompts
	_hints = hints.duplicate()
	refresh()


func refresh() -> void:
	var box := get_node("Hints") as HBoxContainer
	for child in box.get_children():
		child.queue_free()
	if _prompts == null:
		return
	for hint in _hints:
		var pair: Array = hint
		var chip := Label.new()
		chip.text = "[%s]" % _prompts.chip(str(pair[0]))
		chip.add_theme_color_override("font_color", ChromeFrame.ACCENT)
		box.add_child(chip)
		var verb := Label.new()
		verb.text = str(pair[1])
		box.add_child(verb)


## A right-aligned note (a page's standing line, when it has one).
func set_note(text: String) -> void:
	(get_node("Note") as Label).text = text

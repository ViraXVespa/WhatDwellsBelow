extends SceneTree

## Behavioural check for the set-swap input (design/systems/
## input.md, CM-systems-input — Vira's 2026-12-14 set-swap
## ruling, card 3).
## Split out of input_service_check.gd, which sits at its caps
## baseline (the shot_artifact_check precedent).
##
## The ruling at the Pad facade: Y's tap is Use/Talk in a
## Use/Talk context and the swap out of one; a hold swaps in
## any context — the swap is always a hold away. Pad owns the
## tap/hold discrimination (a release under the hold threshold
## is the tap; crossing it while down is the hold, once) and
## the resolution (swap_just); the caller owns knowing whether
## a context stands. A menu up voids the press entirely.
## Prompts owns the verb the Y prompt speaks for: `use` in a
## context, `swap_sets` out of one — the button's glyph is
## swap_sets' in both cases.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/swap_input_check.gd
##
## Prints "WDB SWAP INPUT CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise.

var _failures: Array[String] = []


func _init() -> void:
	Binds.new().register()
	_table_row()
	_tap_resolution()
	_hold_resolution()
	_menu_voids()
	_prompts_verb()
	if _failures.is_empty():
		print("WDB SWAP INPUT CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _press(pad: Pad, ticks: int, delta: float = 0.05) -> void:
	Input.action_press("swap_sets")
	for i in ticks:
		pad.tick(delta)


func _release(pad: Pad) -> void:
	Input.action_release("swap_sets")
	pad.tick(0.05)


# --- Cases ---------------------------------------------------------------

## The bind-table entry: Y on the pad, Y on the keyboard, in
## the landed map's pool discipline (rebindable both ways).
func _table_row() -> void:
	var row := BindTable.row("swap_sets")
	_expect(not row.is_empty(), "table: no swap_sets row")
	var pad_events: Array = BindTable.stock(row, "pad")
	_expect(pad_events.size() == 1
			and (pad_events[0] as InputEventJoypadButton).button_index
				== JOY_BUTTON_Y,
			"table: swap_sets' pad default is not Y")
	var kb_events: Array = BindTable.stock(row, "kb")
	_expect(kb_events.size() == 1
			and (kb_events[0] as InputEventKey).physical_keycode == KEY_Y,
			"table: swap_sets' keyboard default is not Y")
	_expect(BindTable.label_key("swap_sets") == "input.swap_sets",
			"table: swap_sets does not name its label key")


## A tap: the edge completes on release, and the resolution
## follows the context — the swap out of a Use/Talk context,
## never in one.
func _tap_resolution() -> void:
	var pad := Pad.new()
	_press(pad, 2)  # 0.10s down: under the hold threshold
	_expect(not pad.swap_tap_just() and not pad.swap_hold_just(),
			"tap: an edge fired while Y was still down")
	_release(pad)
	_expect(pad.swap_tap_just(), "tap: the release did not complete a tap")
	_expect(pad.swap_just(false), "tap: a tap out of context did not swap")
	_expect(not pad.swap_just(true),
			"tap: a tap in a Use/Talk context reached the swap")
	pad.tick(0.05)
	_expect(not pad.swap_tap_just(), "tap: the tap edge lasted past its frame")


## A hold: the edge fires once at the threshold crossing, the
## swap resolves in ANY context, and the release after a hold
## is not a tap.
func _hold_resolution() -> void:
	var pad := Pad.new()
	_press(pad, 3, 0.1)  # 0.30s: still under the threshold
	_expect(not pad.swap_hold_just(), "hold: the edge fired before the threshold")
	_press(pad, 1, 0.1)  # 0.40s: crossed
	_expect(pad.swap_hold_just(), "hold: crossing the threshold did not fire")
	_expect(pad.swap_just(true), "hold: a hold in a Use/Talk context did not swap")
	_expect(pad.swap_just(false), "hold: a hold out of context did not swap")
	_press(pad, 1, 0.1)
	_expect(not pad.swap_hold_just(), "hold: the edge fired twice for one press")
	_release(pad)
	_expect(not pad.swap_tap_just(), "hold: the release after a hold read as a tap")


## A menu up voids the press: no tap, no hold, no residue
## after the menu closes.
func _menu_voids() -> void:
	var pad := Pad.new()
	pad.set_menu_open(true)
	_press(pad, 2)
	_release(pad)
	_expect(not pad.swap_tap_just() and not pad.swap_hold_just(),
			"menu: a press under a menu produced an edge")
	pad.set_menu_open(false)
	pad.tick(0.05)
	_expect(not pad.swap_just(false), "menu: the voided press swapped late")


## The prompt verb: the action Y speaks for follows the
## context; the button's glyph is swap_sets' either way.
func _prompts_verb() -> void:
	var pad := Pad.new()
	var prompts := Prompts.new()
	prompts.bind(pad)
	_expect(prompts.y_action(true) == "use",
			"prompts: in context, Y does not speak for Use/Talk")
	_expect(prompts.y_action(false) == "swap_sets",
			"prompts: out of context, Y does not speak for the swap")
	_expect(prompts.glyph_id("swap_sets") == "y",
			"prompts: the keyboard glyph for the swap is not Y")
	pad.note_event(_joy_event())
	_expect(prompts.glyph_id("swap_sets") == "y",
			"prompts: the pad glyph for the swap is not Y")


func _joy_event() -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	return event

class_name RecapScreen
extends CanvasLayer

## The run-end recap (design/ui/menus-and-hud.md, "Settled: the
## recap sequence", CM-ui-menus-and-hud).
##
## The recap is a menu screen owned by flow's run-end leg — not a
## space, and not a child of any hub node (boot-and-flow.md ditched
## the child-node warehouse by name: pause, recap, music, and
## loader as children of one hub). Flow builds it over the loader's
## cover at the leg's reveal seam and registers it on the modal
## stack; the leg completes only when the player dismisses it, so
## the hub underneath is never interactive first. Its chrome is
## built in code, as the flow-owned loader's is — the screen's
## content is per-run data, not a fixed layout.
##
## The sequence is the doc's, step-for-step:
##   1. Run stats — the facts the campaign session carries
##      (outcome, floor reached). Duration and kills join this
##      step when a system counts them; none does yet.
##   2. The per-track XP drain: run XP resolving into permanent
##      totals. The resolution itself — the fragment rule applied,
##      the kept XP banked — already happened in progression's
##      resolve_run(), inside the leg's save seam, BEFORE this
##      screen exists; the screen animates the summary that
##      resolution returned (earned draining away, the kept share
##      banking), it does not do the arithmetic of record.
##   3. New totals and levels — shown as the drain locks in, from
##      the summary's levels and the progression service's banked
##      totals.
##   4. Extracted gold and items — rendered only from extracted
##      facts the run state carries. No system records them yet
##      (there is no inventory system), so the step is present in
##      the sequence and silent until the facts exist.
##   5. Title/subtitle variants, including the verge states. The
##      verge branch needs run facts nothing records yet (a boss
##      left low, the stairs seen), so it cannot be picked here;
##      the branches the carried facts decide are implemented.
##   6. The locked floor-1 empty-bag line (design/overview.md,
##      Locked flavour) — the title of the floor-1 empty-handed
##      variant, where the demo placed it.
##   7. The wake-up sequence — dismissal IS its door: Continue
##      ends the leg, whose reveal is the hub the character wakes
##      in. A dedicated wake-up presentation lands with the hub
##      build; the sequence position is held here.
##   8. Continue, in the footer — disabled until the drain
##      completes, exactly as the demo gated it. The player cannot
##      skip the drain (the demo bound skipping to its smokes and
##      playtest only); skip_drain() below is that same seam, for
##      this repo's smokes and checks, not a player input.
##
## Every string goes through the localization service — no literal
## strings here (menus-and-hud.md's mechanical rule).

signal finished

## The modal-stack id flow registers this screen under.
const MODAL_ID := "recap"

## The drain's pace: each track's run XP empties over this many
## seconds, all tracks together (the demo drained by a transfer
## speed; one shared duration keeps a multi-track recap legible).
const DRAIN_SECONDS := 1.6

var _loc: LocService
var _progression: ProgressionService

var _summary: Dictionary = {}
var _facts: Dictionary = {}
var _entries: Array = []
var _shown: Dictionary = {}
var _draining := false
var _locked_in := false
var _finished := false

var _title_label: Label
var _subtitle_label: Label
var _stats_label: Label
var _note_label: Label
var _flavor_label: Label
var _extracted_label: Label
var _rows_box: VBoxContainer
var _row_details: Dictionary = {}
var _continue_button: Button


## Flow hands the screen its two doors: strings, and the
## progression service whose banked totals step 3 reads (already
## resolved — the screen never resolves anything itself). Either
## may be null in a bare-flow context; the screen then presents
## the summary it was given, without totals.
func setup(loc: LocService, progression: ProgressionService) -> void:
	_loc = loc
	_progression = progression


## Present the recap for one resolved run. `summary` is
## progression resolve_run()'s return (outcome, keep_fraction,
## per-track entries); `facts` is the run's carried facts
## (outcome, floor, empty_handed, and — when a system records
## them — extracted_gold / extracted_items). The drain starts at
## once; with nothing earned there is nothing to drain and the
## screen locks in immediately.
func present(summary: Dictionary, facts: Dictionary) -> void:
	_ensure_ui()
	_summary = summary.duplicate(true)
	_facts = facts.duplicate(true)
	_entries = (_summary.get("entries", []) as Array).duplicate(true)
	_shown.clear()
	for entry in _entries:
		_shown[str((entry as Dictionary)["track"])] = float((entry as Dictionary)["earned"])
	_locked_in = false
	_finished = false
	_build_content()
	_draining = not _entries.is_empty()
	if _draining:
		set_process(true)
	else:
		_lock_in()


func is_draining() -> bool:
	return _draining


func is_finished() -> bool:
	return _finished


## The title the variant rules picked (the locked line, on the
## floor-1 empty-handed variant).
func title_text() -> String:
	return _title_label.text if _title_label != null else ""


func subtitle_text() -> String:
	return _subtitle_label.text if _subtitle_label != null else ""


## One track's presented state, for checks: the summary entry's
## numbers, the banked total step 3 shows, and how much run XP the
## drain still has on screen.
func row_state(track: String) -> Dictionary:
	for entry in _entries:
		if str((entry as Dictionary)["track"]) == track:
			var state := (entry as Dictionary).duplicate(true)
			state["shown"] = float(_shown.get(track, 0.0))
			state["total"] = _progression.permanent_xp(track) \
					if _progression != null else -1.0
			return state
	return {}


func continue_enabled() -> bool:
	return _continue_button != null and not _continue_button.disabled


## The smoke/playtest seam (the demo's smokes used the same door):
## end the drain now, locking the totals in. Not bound to any
## player input — the player waits the drain out, as the demo
## had it.
func skip_drain() -> void:
	if not _draining:
		return
	for entry in _entries:
		_shown[str((entry as Dictionary)["track"])] = 0.0
	_lock_in()


## Dismiss the recap — the Continue door. Refused while the drain
## runs (Continue is disabled then, and this guard is the same
## rule for programmatic callers); after dismissal it is a no-op,
## so `finished` fires exactly once.
func confirm() -> void:
	if _draining or _finished:
		return
	_finished = true
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _finished or not visible:
		return
	if event.is_action_pressed("ui_accept") and not _draining:
		confirm()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _draining:
		return
	var left := false
	for entry in _entries:
		var earned := float((entry as Dictionary)["earned"])
		if earned <= 0.0:
			continue
		var track := str((entry as Dictionary)["track"])
		var next := move_toward(float(_shown.get(track, earned)), 0.0,
				earned / DRAIN_SECONDS * delta)
		_shown[track] = next
		if next > 0.0:
			left = true
	_refresh_rows()
	if not left:
		_lock_in()


# --- Content ---------------------------------------------------------

func _build_content() -> void:
	var outcome := str(_facts.get("outcome", ""))
	var floor_number := int(_facts.get("floor", 0))
	var title := _pick_title(outcome, floor_number)
	_title_label.text = str(title["title"])
	_subtitle_label.text = str(title["subtitle"])
	_stats_label.text = _loc.text("recap.end_line").format({
		"outcome": _loc.text("recap.end_" + outcome),
		"floor": floor_number,
	})
	# The stakes, stated before the drain moves: what this ending
	# does to the run's XP (progression.md: the stakes of a run
	# must be legible, not a silent arithmetic change).
	if outcome == ProgressionService.OUTCOME_EXTRACTED:
		_note_label.text = _loc.text("recap.extracted_note")
	else:
		_note_label.text = _loc.text("recap.fragment_note").format({
			"outcome": _loc.text("recap.end_" + outcome),
			"percent": int(round(float(_summary.get("keep_fraction", 0.0)) * 100.0)),
		})
	_flavor_label.text = _loc.text("recap.draining")
	_extracted_label.text = ""
	_extracted_label.visible = false
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	_row_details.clear()
	for entry in _entries:
		var track := str((entry as Dictionary)["track"])
		var name_label := Label.new()
		# Track ids carry hyphens (great-axe); string keys may not
		# (the key discipline is [a-z0-9_] segments), so the key
		# segment is the id with hyphens as underscores.
		name_label.text = _loc.text("track." + track.replace("-", "_"))
		name_label.add_theme_font_size_override("font_size", 20)
		_rows_box.add_child(name_label)
		var detail := Label.new()
		detail.add_theme_font_size_override("font_size", 16)
		_rows_box.add_child(detail)
		_row_details[track] = detail
	_refresh_rows()


## The demo's variant rules, over the facts the session carries.
## (The verge branch — a boss left low or the stairs seen — is one
## of the demo's variants; no run fact records either yet, so the
## branch waits for the systems that would carry them.)
func _pick_title(outcome: String, floor_number: int) -> Dictionary:
	if floor_number <= 1 and bool(_facts.get("empty_handed", false)) \
			and outcome != ProgressionService.OUTCOME_EXTRACTED:
		return {"title": _loc.text("recap.locked_floor1_line"),
				"subtitle": _loc.text("recap.sub_floor1_empty")}
	if outcome == ProgressionService.OUTCOME_DISPEL:
		return {"title": _loc.text("recap.title_dispel"),
				"subtitle": _loc.text("recap.sub_dispel")}
	if outcome == ProgressionService.OUTCOME_EXTRACTED:
		return {"title": _loc.text("recap.title_extracted"),
				"subtitle": _loc.text("recap.sub_extracted")}
	if floor_number >= 5:
		return {"title": _loc.text("recap.title_deep"),
				"subtitle": _loc.text("recap.sub_deep")}
	return {"title": _loc.text("recap.title_default"),
			"subtitle": _loc.text("recap.sub_default")}


func _refresh_rows() -> void:
	for entry in _entries:
		var track := str((entry as Dictionary)["track"])
		var detail := _row_details.get(track) as Label
		if detail == null:
			continue
		var earned := float(entry["earned"])
		var kept := float(entry["kept"])
		var shown := float(_shown.get(track, 0.0))
		if not _locked_in:
			var gain := kept * (1.0 - shown / earned) if earned > 0.0 else kept
			detail.text = _loc.text("recap.row_draining").format({
				"shown": _num(shown), "gain": _num(gain)})
			continue
		var text := ""
		if float(entry["lost"]) > 0.0:
			text = _loc.text("recap.earned_kept_lost").format({
				"earned": _num(earned), "kept": _num(kept),
				"lost": _num(float(entry["lost"]))})
		else:
			text = _loc.text("recap.earned_kept").format({
				"earned": _num(earned), "kept": _num(kept)})
		if _progression != null:
			text += " · " + _loc.text("recap.new_total").format({
				"total": _num(_progression.permanent_xp(track)),
				"level": int(entry["level_after"])})
			if int(entry["level_after"]) > int(entry["level_before"]):
				text += _loc.text("recap.level_up_suffix").format({
					"before": int(entry["level_before"])})
		detail.text = text


## The drain has run out: the totals on screen are the permanent
## ones, the extracted step shows what reached the surface, and
## Continue opens (focus-on-open law: the primary button takes
## focus as it becomes available).
func _lock_in() -> void:
	if _locked_in:
		return
	_locked_in = true
	_draining = false
	set_process(false)
	_flavor_label.text = _loc.text("recap.locked_in")
	_refresh_rows()
	var bits: Array[String] = []
	var gold := int(_facts.get("extracted_gold", 0))
	if gold > 0:
		bits.append(_loc.text("recap.gold_bit").format({"amount": gold}))
	for item in (_facts.get("extracted_items", []) as Array):
		bits.append(str(item))
	if not bits.is_empty():
		_extracted_label.text = _loc.text("recap.extracted_line").format({
			"bits": ", ".join(bits)})
		_extracted_label.visible = true
	_continue_button.disabled = false
	_continue_button.grab_focus()


## Whole XP amounts read whole; the fragment of an odd amount
## keeps one decimal rather than rounding a kept point away.
func _num(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%.1f" % value


# --- Chrome ------------------------------------------------------------

func _ensure_ui() -> void:
	if _title_label != null:
		return
	# Above the flow loader's cover (layer 100): the recap is
	# presented while the leg's cover is still up, and dismissed
	# into the leg's reveal.
	layer = 110
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.08, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 32)
	box.add_child(_title_label)
	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_subtitle_label)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 18)
	box.add_child(_stats_label)
	_note_label = Label.new()
	_note_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_note_label)
	_flavor_label = Label.new()
	_flavor_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_flavor_label)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 4)
	box.add_child(_rows_box)
	_extracted_label = Label.new()
	_extracted_label.add_theme_font_size_override("font_size", 18)
	_extracted_label.visible = false
	box.add_child(_extracted_label)
	_continue_button = Button.new()
	_continue_button.text = _loc.text("menu.continue") if _loc != null else ""
	_continue_button.disabled = true
	_continue_button.pressed.connect(confirm)
	box.add_child(_continue_button)
	visible = true

class_name FlowLoader
extends CanvasLayer

## The loader/transition overlay (design/systems/boot-and-flow.md,
## "The loader is flow's", CM-systems-flow).
##
## The one thing that persists across legs, so flow owns it — no
## other service or space keeps a loader. Behaviour is the UX law
## carried from the demo: milestones are WEIGHTED (a leg declares
## its steps with weights; the bar fills by weight, not by step
## count) and the bar is NEVER-BACKWARDS (advancing to a milestone
## already passed changes nothing; progress only ever moves
## forward within a leg). Per-step easing and the rest of the
## presentation detail live in design/ui/menus-and-hud.md and land
## with the menus; the mechanism here is what legs drive.

var _bar: ProgressBar
var _label: Label
var _cumulative: Dictionary = {}
var _total_weight := 0.0
var _progress := 0.0
var _covering := false


func _ready() -> void:
	_ensure_ui()


func _ensure_ui() -> void:
	if _bar != null:
		return
	layer = 100
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.08, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bar.offset_left = -260.0
	_bar.offset_right = 260.0
	_bar.offset_top = -14.0
	_bar.offset_bottom = 14.0
	add_child(_bar)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.offset_left = -260.0
	_label.offset_right = 260.0
	_label.offset_top = 24.0
	_label.offset_bottom = 52.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	visible = false


## Begin covering for a leg. `milestones` is an ordered array of
## {"name": String, "weight": float}; the bar's fill for a
## milestone is its cumulative share of the total weight.
func begin(leg_id: String, milestones: Array) -> void:
	_ensure_ui()
	_cumulative.clear()
	_total_weight = 0.0
	for milestone in milestones:
		_total_weight += float((milestone as Dictionary).get("weight", 1.0))
	if _total_weight <= 0.0:
		_total_weight = 1.0
	var running := 0.0
	for milestone in milestones:
		running += float((milestone as Dictionary).get("weight", 1.0))
		_cumulative[str((milestone as Dictionary).get("name", ""))] = running / _total_weight
	_progress = 0.0
	_bar.value = 0.0
	_label.text = leg_id
	_covering = true
	visible = true


## Advance to a milestone. Never backwards: a milestone at or
## behind the current fill is a no-op.
func advance(milestone: String) -> void:
	if not _covering or not _cumulative.has(milestone):
		return
	var target := float(_cumulative[milestone])
	if target > _progress:
		_progress = target
		_bar.value = _progress


## The leg completed: the bar fills and the cover lifts.
func finish() -> void:
	if not _covering:
		return
	_progress = 1.0
	_bar.value = 1.0
	_covering = false
	visible = false


## The leg failed: the cover lifts without a completed bar — the
## failure itself is surfaced by flow, not dressed up here.
func cancel() -> void:
	_covering = false
	visible = false


func progress() -> float:
	return _progress


func is_covering() -> bool:
	return _covering

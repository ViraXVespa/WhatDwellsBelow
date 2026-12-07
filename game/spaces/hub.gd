extends Node2D

## The hub — AUTHORED scene (architecture §12). Placeholder skeleton
## content only: the real hub is designed in design/world/hub.md and
## built when the systems that fill it exist.

var _flow: FlowService
var _loc: LocService

@onready var _title: Label = $Title


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


func _ready() -> void:
	_title.text = _loc.text("hub.title")

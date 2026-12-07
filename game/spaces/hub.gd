extends Node2D

## The hub — AUTHORED scene (architecture §12). Placeholder skeleton
## content only: the real hub is designed in design/world/hub.md and
## built when the systems that fill it exist.

var _flow: FlowService
var _loc: LocService
var _campaign: CampaignSession

@onready var _title: Label = $Title


func setup(flow: FlowService, loc: LocService) -> void:
	_flow = flow
	_loc = loc


## The campaign session, handed over by flow when the hub is built
## by the title → hub leg (boot-and-flow.md: the session is handed
## to spaces through the same injection as every other service).
func setup_campaign(session: CampaignSession) -> void:
	_campaign = session


func _ready() -> void:
	_title.text = _loc.text("hub.title")

extends PanelFrame

## The pause Inventory page (design/ui/menus-and-hud.md: the
## pause chrome around the gear board; the board itself is owned
## by design/systems/inventory-and-gear.md).
##
## STUB, deliberately: the gear board — the paper-doll inventory
## presentation — is Queue C's gear machinery, which does not
## exist yet. This page carries its settled title and place in
## the tab order and says so in words; when the machinery lands,
## the board composes into this page's content without the shell
## or the chrome changing.

var _loc: LocService


func setup(loc: LocService) -> void:
	_loc = loc


func _ready() -> void:
	super()
	refresh()


func refresh() -> void:
	if _loc == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.inventory")
	(get_node("Content/Body/Note") as Label).text = _loc.text("menu.inventory.note")

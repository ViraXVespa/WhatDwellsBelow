extends PanelFrame

## The pause Inventory page (design/ui/menus-and-hud.md: the
## pause chrome around the gear board; the board itself is owned
## by design/systems/inventory-and-gear.md).
##
## The gear machinery has landed (the inventory service), and
## this page is wired to it: setup() receives the service, and
## the board — when it is built — reads instances, holds, and
## the forge book through it without the shell or the chrome
## changing. The board's presentation itself is later work;
## this page still carries its settled title and place in the
## tab order and says so in words.

var _loc: LocService
var _inventory: InventoryService


func setup(loc: LocService, inventory: InventoryService = null) -> void:
	_loc = loc
	_inventory = inventory


## The gear machinery this page renders from (the seam the
## board build will consume).
func inventory_service() -> InventoryService:
	return _inventory


func _ready() -> void:
	super()
	refresh()


func refresh() -> void:
	if _loc == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.inventory")
	(get_node("Content/Body/Note") as Label).text = _loc.text("menu.inventory.note")

extends PanelFrame

## The pause Abilities page (design/ui/menus-and-hud.md: this
## page presents the player's available abilities and sets the
## ONE equipped special; the equip rule and its cooldown binding
## are combat's, design/systems/combat.md — this doc owns only
## presentation and placement).
##
## STUB, deliberately: abilities arrive with the combat system,
## which does not exist yet, so there is nothing to present and
## no special to equip. The page carries its settled title and
## place in the tab order and says so in words. Whether the page
## may be opened mid-run is an OPEN question in the doc — this
## page assumes no answer; the shell opens it wherever pause
## opens.

var _loc: LocService


func setup(loc: LocService) -> void:
	_loc = loc


func _ready() -> void:
	super()
	refresh()


func refresh() -> void:
	if _loc == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.abilities")
	(get_node("Content/Body/Note") as Label).text = _loc.text("menu.abilities.note")

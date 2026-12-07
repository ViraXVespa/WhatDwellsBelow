extends PanelFrame

## The pause Abilities page (design/ui/menus-and-hud.md: this
## page presents the player's available abilities and sets the
## ONE equipped special; the equip rule and its cooldown binding
## are combat's, design/systems/combat.md — this doc owns only
## presentation and placement).
##
## REAL page: it renders from the combat service — the primary
## attack (display-only; primaries are never equipped or
## swapped) and one row per special option the character's
## starting configuration offers, with the option's state:
## equipped, pending, on cooldown, or its mana cost. Choosing a
## row asks combat for the swap; combat owns the rule (no swap
## while the equipped special is on cooldown; a swap lands when
## the pause menu closes, with a fresh cooldown) — this page
## only shows the answer. Whether the page may be opened mid-run
## is an OPEN question in the doc — this page assumes no answer;
## the shell opens it wherever pause opens.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

var _loc: LocService
var _combat: CombatService
var _rows: VBoxContainer


func setup(loc: LocService, combat: CombatService) -> void:
	_loc = loc
	_combat = combat


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	refresh()


func refresh(status_text: String = "") -> void:
	if _loc == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.abilities")
	(get_node("Content/Body/Note") as Label).text = _loc.text("menu.abilities.note")
	(get_node("Content/Body/Status") as Label).text = status_text
	if _rows == null:
		return
	for child in _rows.get_children():
		child.queue_free()
	if _combat == null or not _combat.is_open():
		(get_node("Content/Body/Status") as Label).text = _loc.text(
				"menu.abilities.no_delver")
		return
	var core := _combat.player()
	var primary := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	primary.setup(_loc.text("track." + core.main_type().replace("-", "_")),
			_loc.text("menu.abilities.primary_tag"))
	primary.set_display_only()
	_rows.add_child(primary)
	for option in _combat.available_specials():
		_rows.add_child(_special_row(option))


func _special_row(option: Dictionary) -> ListRow:
	var row := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	var value := ""
	if bool(option["equipped"]):
		value = _loc.text("menu.abilities.equipped")
	elif bool(option["pending"]):
		value = _loc.text("menu.abilities.pending")
	elif float(option["cooldown_remaining"]) > 0.0:
		value = _loc.text("menu.abilities.on_cooldown").format({
			"seconds": int(ceil(float(option["cooldown_remaining"])))})
	else:
		value = _loc.text("menu.abilities.mana_cost").format({
			"cost": int(option["mana_cost"])})
	row.setup(_loc.text(str(option["name_key"])), value)
	var special_id := str(option["id"])
	row.pressed.connect(func() -> void: _choose(special_id))
	return row


## A row was chosen: combat answers for the swap, and the page
## re-renders from the new state — a refusal says why, in the
## status line.
func _choose(special_id: String) -> void:
	var answer := _combat.request_equip(special_id)
	if str(answer.get("status", "")) == "on_cooldown":
		refresh(_loc.text("menu.abilities.swap_refused"))
	else:
		refresh()

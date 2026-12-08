extends PanelFrame

## The pause Inventory page (design/ui/menus-and-hud.md: the
## pause chrome around the gear board; the board's content rules
## are design/systems/inventory-and-gear.md's — the shared
## inventory / loadout / anvil board, its bag with resources and
## capacity, and the stats card).
##
## REAL page: it renders from the landed inventory service and
## holds no inventory state of its own — every refresh re-reads
## the service, and every action routes through the service's
## doors. The page's list is THE BAG (what the run carries),
## grouped in the service's own categories: the equipped potion
## slot first, then gear, materials, and consumables. The bank,
## the holds, the starters, and the anvil are other surfaces'
## boards (the Floor Crystal's loadout surface, the Forge, the
## Extraction Gate — the closed menu inventory), not this page's.
##
## Selecting a piece opens its DETAIL LAYER (the back-layer
## rule: the layer is the page's own, Back leaves it before the
## menu closes): the piece's stats card — rarity tier, item
## level, Quality, Luck, its rolled affix rows, the AT RISK tag
## on run loot, set membership, and for gear the forge book's
## coverage of its type + rarity (inventory-and-gear.md: book
## coverage joins the stats-card surface). The card's lines are
## display-only and take no focus; the layer's action buttons
## are the layer's controls, not the card's.
##
## The actions are exactly the doors the service owns:
## - the potion slot: equip a held potion kind (equip_potion),
##   and use the EQUIPPED potion (use_potion — the slot model
##   has no benched use, so Use is offered on the equipped
##   kind's card only);
## - food: use one from the stack (consume_food);
## - salvage: offered only where the service's opt-in allows —
##   salvage is on in the profile settings AND the piece is a
##   duplicate by the book's rule (is_duplicate) — and fronted
##   by the confirm slip with its danger weight, because salvage
##   destroys the piece. The service's keep-bars still rule at
##   the door: a confirmed salvage the bars keep is refused by
##   salvage_piece and the page says so.
## There is NO gear-equip action: the landed machinery has no
## such door — the carried loadout is the starting
## configuration's (combat assembles it; the Abilities page
## presents its attacks), and bank <-> bag movement belongs to
## the loadout and gate surfaces above. This page invents none.
##
## Presentation notes, flagged plainly:
## - A piece's NAME is its class id. Item classes are
##   DepthDriver subjects; their display names arrive with the
##   subject records through the export, and no string-table
##   keys exist for them yet. The class id is content data, not
##   UI copy — every UI word around it goes through the string
##   door, affix and rarity names included.
## - Rarity COLOURS are this page's constants (RARITY_COLORS):
##   the tiers themselves are the service's ladder, but no
##   colour table exists in the rules set or the chrome yet.
## - Bag fullness follows the amended law (menus-and-hud.md):
##   no persistent indicator — the Bag full line exists only
##   while the bag is full. Capacity itself is data, shown in
##   the note line either way.
## - No sort or filter is offered: no doc or sibling page
##   establishes one. Rows follow the store's order within
##   their category.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

## The ladder's presentation colours, white -> red (see the
## header: page constants until a colour table lands).
const RARITY_COLORS: Dictionary = {
	"white": Color(0.92, 0.92, 0.92),
	"green": Color(0.45, 0.85, 0.45),
	"blue": Color(0.45, 0.65, 1.0),
	"purple": Color(0.75, 0.5, 1.0),
	"orange": Color(1.0, 0.6, 0.25),
	"red": Color(1.0, 0.35, 0.3),
}

var _loc: LocService
var _inventory: InventoryService
var _rows: VBoxContainer
var _slip: ConfirmSlip
var _detail_id := ""
var _pending_salvage := ""


func setup(loc: LocService, inventory: InventoryService = null) -> void:
	_loc = loc
	_inventory = inventory


## The gear machinery this page renders from.
func inventory_service() -> InventoryService:
	return _inventory


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	_slip = get_node("ConfirmSlip") as ConfirmSlip
	_slip.confirmed.connect(_salvage_confirmed)
	refresh()


func refresh(status_text: String = "") -> void:
	if _loc == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.inventory")
	_close_detail()
	if _rows == null:
		return
	for child in _rows.get_children():
		child.queue_free()
	if _inventory == null or not _inventory.is_open():
		(get_node("Content/Body/Note") as Label).text = ""
		(get_node("Content/Body/BagFull") as Label).visible = false
		var closed_status := status_text
		if closed_status == "":
			closed_status = _loc.text("inventory.no_delver")
		(get_node("Content/Body/Status") as Label).text = closed_status
		return
	(get_node("Content/Body/Note") as Label).text = _loc.text(
			"menu.inventory.note").format({
				"count": _inventory.bag_count(),
				"capacity": _inventory.bag_capacity()})
	var bag_full := get_node("Content/Body/BagFull") as Label
	bag_full.text = _loc.text("inventory.bag_full")
	bag_full.visible = _inventory.bag_is_full()
	(get_node("Content/Body/Status") as Label).text = status_text
	_rows.add_child(_header(_loc.text("inventory.equipped_header")))
	var equipped := _inventory.equipped_potion()
	if equipped.is_empty():
		_rows.add_child(_note(_loc.text("inventory.no_potion")))
	else:
		_rows.add_child(_potion_row(equipped))
	var bag := _inventory.instances_at(GearRecord.LOC_BAG)
	if bag.is_empty():
		_rows.add_child(_note(_loc.text("inventory.empty")))
		return
	var gear: Array = []
	var materials: Array = []
	var consumables: Array = []
	for piece in bag:
		match str((piece as Dictionary).get("kind", "")):
			GearRecord.KIND_GEAR, GearRecord.KIND_UNIQUE, GearRecord.KIND_ARTIFACT:
				gear.append(piece)
			GearRecord.KIND_MATERIAL:
				materials.append(piece)
			GearRecord.KIND_POTION, GearRecord.KIND_FOOD:
				consumables.append(piece)
	if not gear.is_empty():
		_rows.add_child(_header(_loc.text("inventory.gear_header")))
		for piece in gear:
			_rows.add_child(_gear_row(piece))
	if not materials.is_empty():
		_rows.add_child(_header(_loc.text("inventory.materials_header")))
		for piece in materials:
			_rows.add_child(_material_row(piece))
	if not consumables.is_empty():
		_rows.add_child(_header(_loc.text("inventory.consumables_header")))
		for piece in consumables:
			if str((piece as Dictionary).get("kind", "")) == GearRecord.KIND_POTION:
				_rows.add_child(_potion_row(piece))
			else:
				_rows.add_child(_food_row(piece))


# --- Rows ---------------------------------------------------------------

func _gear_row(piece: Dictionary) -> ListRow:
	var row := _row()
	var value := ""
	if str(piece.get("kind", "")) == GearRecord.KIND_ARTIFACT:
		value = _loc.text("inventory.kind.artifact")
		if str(piece.get("set_id", "")) != "":
			value += " · " + str(piece["set_id"])
	else:
		value = _loc.text("inventory.row.gear").format({
			"rarity": _loc.text("inventory.rarity." + str(piece.get("rarity", ""))),
			"level": int(piece.get("item_level", 1))})
		if bool(piece.get("at_risk", false)):
			value += " · " + _loc.text("inventory.at_risk")
	row.setup(str(piece.get("class_id", "")), value)
	_colour_name(row, str(piece.get("rarity", "")))
	var id := str(piece.get("id", ""))
	row.pressed.connect(func() -> void: _open_detail(id))
	return row


func _material_row(piece: Dictionary) -> ListRow:
	var row := _row()
	var value := _loc.text("inventory.count").format({
		"count": int(piece.get("count", 1))})
	if bool(piece.get("at_risk", false)):
		value += " · " + _loc.text("inventory.at_risk")
	row.setup(str(piece.get("class_id", "")), value)
	var id := str(piece.get("id", ""))
	row.pressed.connect(func() -> void: _open_detail(id))
	return row


func _potion_row(piece: Dictionary) -> ListRow:
	var row := _row()
	row.setup(str(piece.get("class_id", "")), _loc.text("inventory.charges").format({
		"charges": int(piece.get("charges", 0)),
		"cap": int(piece.get("charge_cap", 0))}))
	var id := str(piece.get("id", ""))
	row.pressed.connect(func() -> void: _open_detail(id))
	return row


func _food_row(piece: Dictionary) -> ListRow:
	var row := _row()
	row.setup(str(piece.get("class_id", "")), _loc.text("inventory.count").format({
		"count": int(piece.get("count", 1))}))
	var id := str(piece.get("id", ""))
	row.pressed.connect(func() -> void: _open_detail(id))
	return row


func _colour_name(row: ListRow, rarity: String) -> void:
	if RARITY_COLORS.has(rarity):
		(row.get_node("Body/Name") as Label).add_theme_color_override(
				"font_color", RARITY_COLORS[rarity])


# --- The detail layer (the stats card) ------------------------------------

func layer_open() -> bool:
	return _detail_id != ""


## The shell's back route: the confirm slip takes the back
## while it is up; then the detail layer; at the page's root
## the back is the shell's own.
func back_layer() -> bool:
	if _slip != null and _slip.is_up():
		return _slip.back()
	if layer_open():
		_close_detail()
		return true
	return false


func _open_detail(instance_id: String) -> void:
	if _inventory == null:
		return
	var piece := _inventory.instance(instance_id)
	if piece.is_empty():
		refresh()
		return
	_detail_id = instance_id
	var title := get_node("Detail/Content/Body/Title") as Label
	title.text = str(piece.get("class_id", ""))
	if RARITY_COLORS.has(str(piece.get("rarity", ""))):
		title.add_theme_color_override("font_color",
				RARITY_COLORS[str(piece["rarity"])])
	else:
		title.remove_theme_color_override("font_color")
	var lines := get_node("Detail/Content/Body/Lines") as VBoxContainer
	for child in lines.get_children():
		child.queue_free()
	for line in _card_lines(piece):
		lines.add_child(_note(line))
	var actions := get_node("Detail/Content/Body/Actions") as HBoxContainer
	for child in actions.get_children():
		child.queue_free()
	for action in _card_actions(piece):
		actions.add_child(action)
	(get_node("Detail") as Control).visible = true


func _close_detail() -> void:
	_detail_id = ""
	_pending_salvage = ""
	var detail := get_node_or_null("Detail") as Control
	if detail != null:
		detail.visible = false


## The stats card's lines for one piece, in the doc's order of
## facts: tier and level, Quality and Luck, the rolled affixes,
## the stakes tag, set membership, and — for gear — the forge
## book's coverage of the piece's type + rarity. Consumables
## carry their own facts (charges, the heal profile, the held
## count) in place of the rolled ones.
func _card_lines(piece: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var kind := str(piece.get("kind", ""))
	if kind in [GearRecord.KIND_GEAR, GearRecord.KIND_UNIQUE]:
		lines.append(_loc.text("inventory.card.rarity").format({
			"rarity": _loc.text("inventory.rarity." + str(piece.get("rarity", "")))}))
		lines.append(_loc.text("inventory.card.item_level").format({
			"level": int(piece.get("item_level", 1))}))
		lines.append(_loc.text("inventory.card.quality").format({
			"quality": _num(float(piece.get("quality", 0.0)))}))
		lines.append(_loc.text("inventory.card.luck").format({
			"luck": _num(float(piece.get("luck", 0.0)))}))
		for row in piece.get("affixes", []):
			lines.append(_loc.text("inventory.card.affix").format({
				"affix": _loc.text("affix." + str((row as Dictionary).get("id", ""))),
				"value": _num(float((row as Dictionary).get("value", 0.0)))}))
		var coverage := _inventory.book_coverage(str(piece.get("slot", "")),
				str(piece.get("type", "")), str(piece.get("rarity", "")))
		if int(coverage.get("pool", 0)) > 0:
			lines.append(_loc.text("inventory.card.coverage").format({
				"analyzed": int(coverage.get("analyzed", 0)),
				"pool": int(coverage.get("pool", 0))}))
	elif kind == GearRecord.KIND_ARTIFACT:
		lines.append(_loc.text("inventory.kind.artifact"))
		lines.append(_loc.text("inventory.card.artifact_note"))
	elif kind == GearRecord.KIND_POTION:
		lines.append(_loc.text("inventory.card.charges").format({
			"charges": int(piece.get("charges", 0)),
			"cap": int(piece.get("charge_cap", 0))}))
		lines.append(_heal_line(piece))
	elif kind == GearRecord.KIND_FOOD:
		lines.append(_loc.text("inventory.card.count").format({
			"count": int(piece.get("count", 1))}))
		lines.append(_heal_line(piece))
	elif kind == GearRecord.KIND_MATERIAL:
		lines.append(_loc.text("inventory.card.count").format({
			"count": int(piece.get("count", 1))}))
	if bool(piece.get("at_risk", false)):
		lines.append(_loc.text("inventory.card.at_risk"))
	if str(piece.get("set_id", "")) != "":
		lines.append(_loc.text("inventory.card.set").format({
			"set": str(piece["set_id"])}))
	return lines


func _heal_line(piece: Dictionary) -> String:
	return _loc.text("inventory.card.heal").format({
		"amount": _num(float(piece.get("heal_amount", 0.0))),
		"speed": _num(float(piece.get("heal_speed", 0.0)))})


## The layer's action buttons for one piece — the service's
## doors, and only where they apply (see the header).
func _card_actions(piece: Dictionary) -> Array:
	var actions: Array = []
	var kind := str(piece.get("kind", ""))
	var id := str(piece.get("id", ""))
	if kind == GearRecord.KIND_POTION:
		var equipped := _inventory.equipped_potion()
		if str(equipped.get("id", "")) == id:
			actions.append(_action_button(_loc.text("inventory.use"),
					func() -> void: _use_potion(piece)))
		else:
			actions.append(_action_button(_loc.text("inventory.equip"),
					func() -> void: _equip_potion(piece)))
	elif kind == GearRecord.KIND_FOOD:
		actions.append(_action_button(_loc.text("inventory.use"),
				func() -> void: _use_food(piece)))
	elif kind in [GearRecord.KIND_GEAR, GearRecord.KIND_UNIQUE]:
		if _inventory.salvage_enabled() and _inventory.is_duplicate(piece):
			actions.append(_action_button(_loc.text("inventory.salvage"),
					func() -> void: _ask_salvage(piece)))
	return actions


func _action_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	return button


# --- Actions (through the service's doors only) ---------------------------

## Use the equipped potion: the door spends a charge and
## returns the heal profile for the healing side to apply; the
## page reports the outcome and re-reads the state.
func _use_potion(piece: Dictionary) -> void:
	var result := _inventory.use_potion()
	if result.is_empty():
		refresh(_loc.text("inventory.action_refused"))
		return
	refresh(_loc.text("inventory.used_potion").format({
		"name": str(piece.get("class_id", "")),
		"charges": int(result.get("charges_left", 0))}))


func _equip_potion(piece: Dictionary) -> void:
	if not _inventory.equip_potion(str(piece.get("id", ""))):
		refresh(_loc.text("inventory.action_refused"))
		return
	refresh(_loc.text("inventory.equipped_potion").format({
		"name": str(piece.get("class_id", ""))}))


## Use one from a food stack: the door returns the kind's heal
## profile; an empty answer means the stack was already gone.
func _use_food(piece: Dictionary) -> void:
	var result := _inventory.consume_food(str(piece.get("class_id", "")))
	if result.is_empty():
		refresh(_loc.text("inventory.action_refused"))
		return
	refresh(_loc.text("inventory.used_food").format({
		"name": str(piece.get("class_id", ""))}))


## Salvage is destructive: the slip fronts it with its danger
## weight (focus rests on Cancel), naming the piece.
func _ask_salvage(piece: Dictionary) -> void:
	_pending_salvage = str(piece.get("id", ""))
	_slip.show_slip(
			_loc.text("inventory.salvage_confirm").format({
				"name": str(piece.get("class_id", ""))}),
			_loc.text("inventory.salvage"), _loc.text("menu.cancel"), true)


func _salvage_confirmed() -> void:
	if _pending_salvage == "" or _inventory == null:
		return
	var piece := _inventory.instance(_pending_salvage)
	_pending_salvage = ""
	if piece.is_empty():
		refresh()
		return
	if _inventory.salvage_piece(str(piece.get("id", ""))):
		refresh(_loc.text("inventory.salvaged").format({
			"name": str(piece.get("class_id", ""))}))
	else:
		# The page offered the action only for a duplicate with
		# salvage on; the door's remaining refusal is the
		# keep-bars — the player's own protection keeping it.
		refresh(_loc.text("inventory.salvage_kept"))


# --- Row plumbing -----------------------------------------------------------

func _row() -> ListRow:
	return (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _num(value: float) -> String:
	return str(snappedf(value, 0.01))

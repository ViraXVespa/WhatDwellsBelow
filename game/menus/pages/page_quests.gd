extends PanelFrame

## The pause Quests page (design/ui/menus-and-hud.md, pause
## inventory; design/systems/quests.md: the board's posters lift
## off the board into the pause menu's Quest tab).
##
## REAL page: it renders from the landed quest service — the
## active quests (title built through the string door by the
## service, progress as the record's have/need) and the notice
## board's standing (how many offers wait). Rows are display
## lines: accepting and abandoning live at the board and in the
## systems that note progress, not in this page — the doc gives
## the pause tab the poster's lift, not the board's verbs.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

var _loc: LocService
var _quests: QuestService
var _rows: VBoxContainer


func setup(loc: LocService, quests: QuestService) -> void:
	_loc = loc
	_quests = quests


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	refresh()


func refresh() -> void:
	if _loc == null or _quests == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.quests")
	for child in _rows.get_children():
		child.queue_free()
	_rows.add_child(_header(_loc.text("quests.active_header")))
	var active := _quests.active_quests()
	if active.is_empty():
		_rows.add_child(_note(_loc.text("quests.empty_active")))
	for record in active:
		var row := _row()
		row.setup(_quests.offer_title(record),
				_loc.text("quests.progress").format({
					"have": int(record.get("have", 0)),
					"need": int(record.get("need", 0))}))
		_rows.add_child(row)
	_rows.add_child(_header(_loc.text("quests.board_header")))
	var offered := _quests.offered()
	if offered.is_empty():
		_rows.add_child(_note(_loc.text("quests.empty_board")))
	else:
		_rows.add_child(_note(_loc.text("quests.board_offers").format(
				{"count": offered.size()})))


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


func _row() -> ListRow:
	var row := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	row.set_display_only()
	return row

extends PanelFrame

## The pause Skills page (design/ui/menus-and-hud.md: the Skills
## page lists the standalone skills — NO umbrella. Each of the
## nine skills is its own entry with its level and progress;
## any drill-in is a LAYER under the page, per the back-layer
## rule. design/systems/skills.md owns the landscape.)
##
## REAL page: it renders from the landed progression service —
## the nine standalone skills first, then the five combat skills
## under their own header (a separate layer of the framework,
## never folded into the nine). A skill's row drills into its
## layer: level, XP into the level, an engine-drawn progress
## bar, and the standing note that recipes and detail arrive
## with the skill's own system — the drill's settled content
## (recipes, detail) belongs to systems that do not exist yet,
## and this page invents none of it.

const LIST_ROW_SCENE := "res://game/menus/chrome/list_row.tscn"

var _loc: LocService
var _progression: ProgressionService
var _rows: VBoxContainer
var _drill_track := ""


func setup(loc: LocService, progression: ProgressionService) -> void:
	_loc = loc
	_progression = progression


func _ready() -> void:
	super()
	_rows = get_node("Content/Body/Scroll/Rows") as VBoxContainer
	var bar := get_node("Drill/Content/Body/Bar") as ProgressBar
	bar.step = 0.0001
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.15, 0.18)
	bg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ChromeFrame.ACCENT
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	refresh()


func refresh() -> void:
	if _loc == null or _progression == null:
		return
	(get_node("Content/Body/Title") as Label).text = _loc.text("menu.page.skills")
	for child in _rows.get_children():
		child.queue_free()
	for skill in ProgressionService.SKILLS:
		_rows.add_child(_skill_row(skill))
	var header := Label.new()
	header.text = _loc.text("skills.combat_header")
	header.add_theme_color_override("font_color", ChromeFrame.ACCENT)
	_rows.add_child(header)
	for skill in ProgressionService.COMBAT_SKILLS:
		_rows.add_child(_skill_row(skill, "combat_skill."))
	close_layer()


## One skill's row: its name, its level and XP standing. The
## nine drill into their layer; combat skills carry no drill —
## no doc gives them one — so their rows are display-only.
func _skill_row(track: String, prefix: String = "skill.") -> ListRow:
	var row := (load(LIST_ROW_SCENE) as PackedScene).instantiate() as ListRow
	var detail := _progression.progress_detail(track)
	row.setup(_loc.text(prefix + track),
			_loc.text("skills.level_xp").format({
				"level": int(detail["level"]),
				"xp": int(detail["total_xp"])}))
	if prefix == "skill.":
		row.pressed.connect(func() -> void: _open_drill(track))
	else:
		row.set_display_only()
	return row


## The drill-in layer for one of the nine skills.
func _open_drill(track: String) -> void:
	_drill_track = track
	var detail := _progression.progress_detail(track)
	(get_node("Drill/Content/Body/Title") as Label).text = _loc.text("skill." + track)
	(get_node("Drill/Content/Body/Level") as Label).text = _loc.text(
			"skills.level_xp").format({
				"level": int(detail["level"]),
				"xp": int(detail["total_xp"])})
	var bar := get_node("Drill/Content/Body/Bar") as ProgressBar
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = float(detail["ratio"])
	(get_node("Drill/Content/Body/Note") as Label).text = _loc.text("skills.drill.note")
	(get_node("Drill") as Control).visible = true
	# The drill carries no controls of its own — it is read-only
	# detail and Back is its exit — so focus stays on the row
	# that opened it, under the layer.


func layer_open() -> bool:
	return _drill_track != ""


## The shell's back route: close the drill layer if it is up.
func back_layer() -> bool:
	if not layer_open():
		return false
	close_layer()
	return true


func close_layer() -> void:
	_drill_track = ""
	var drill := get_node_or_null("Drill") as Control
	if drill != null:
		drill.visible = false

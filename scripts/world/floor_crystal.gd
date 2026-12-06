extends "res://scripts/world/interact.gd"

const CrystalNet := preload("res://scripts/world/crystal/net.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")

var crystal_cl := 1
var crystal_cell := Vector2i.ZERO
var crystal_on := false
var crystal_gate := false

func setup_crystal(pos: Vector3, cell: Vector2i, cl: int, gate: bool) -> void:
	crystal_cell = cell
	crystal_cl = maxi(1, cl)
	crystal_gate = gate
	crystal_on = gate or CrystalNet.is_on(cell)
	setup("crystal", pos, false)
	add_to_group("floor_crystals")
	CrystalNet.attach_volume(self)
	if crystal_on:
		CrystalNet.mark_on(cell)
		CrystalNet.relocate_inside(self, Touch.scene_host())
	refresh()
func _crystal_prompt(clear: bool) -> String:
	if not clear:
		return tr("floor_crystal.clear_the_area_to_activate")
	if not crystal_on:
		return tr("floor_crystal.clear_the_area_to_activate") if prompt_locked else tr("floor_crystal.activate_crystal")
	return tr("floor_crystal.transport_network")

func _crystal_tint() -> Color:
	return Color(0.45, 0.95, 1.0) if crystal_on else Color(0.28, 0.55, 0.7)

func refresh() -> void:
	if kind != "crystal":
		super.refresh()
		return
	locked = false
	var clear := CrystalNet.volume_clear(self)
	prompt_locked = not clear
	prompt = _crystal_prompt(clear)
	if label:
		label.text = _title()
		label.visible = not hidden
		label.modulate = Color(0.45, 0.95, 1.0) if crystal_on else Color(0.72, 0.82, 0.88)
	var tint: Color = _crystal_tint()
	if spr:
		spr.modulate = tint
	if mesh and mesh.material_override is StandardMaterial3D:
		var mat: StandardMaterial3D = mesh.material_override
		mat.albedo_color = tint
func _title() -> String:
	if kind != "crystal":
		return super._title()
	if crystal_gate:
		return tr("floor_crystal.entrance_crystal_cl") % crystal_cl
	return tr("floor_crystal.floor_crystal_cl") % crystal_cl

func interact(who: Node) -> String:
	if kind != "crystal":
		return super.interact(who)
	if App.ui_open:
		return ""
	refresh()
	if not CrystalNet.volume_clear(self):
		return prompt
	if not crystal_on:
		CrystalNet.activate(self)
		refresh()
		App.toast(tr("floor_crystal.crystal_bound_to_this_floor"))
	if App.playtest != null and bool(App.playtest.get("live_running")):
		return tr("floor_crystal.the_crystal_hums")
	App.open_crystal(self)
	return tr("floor_crystal.the_crystal_hums")

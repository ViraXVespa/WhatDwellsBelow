extends RefCounted

## Shadow-mark matrix (hub_shadow_check.matrix, camp-prop-shadows flow): every player kind and enemy type, every
## idle/walk/attack frame on disk (all facings present), laid through the live player ActorLit. The mark's near
## edge sits on the pins for any light direction, so one pass covers sun, lantern and torch marks. Per foot (Soles: lowest opaque pixel of each foot): grounded (lift < RAISED
## cells) must attach within TOL cells of its mark pin on screen; raised must show a gap of at least max(MIN_GAP, LIFT_K x lift)
## and at most REACH_K x lift + TOL cells (raised = sole over K.RAISED_M; an all-glow body is skipped). Mark mask at cell scale: one main piece
## (no detached chunk >= mark_mask.CHUNK cells), no enclosed hole >= mark_mask.HOLE cells. Full-shade double: hub_mark_light.shade (camp-prop-shadows, player placed in shade).
## run(plant): "" offset (pin shifted 3 cells), "glue" (raised foot pinned at its own row), "chunk" (stray blob),
## "glow" (imp with its flame mask off: the hand fire must show as a detached chunk). Masks go through lit_emis.

const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")
const T := preload("res://scripts/data/tunables.gd")
const Soles := preload("res://scripts/graphics/actor_lit/soles.gd")
const Geo := preload("res://scripts/graphics/actor_lit/lit_geo.gd")
const Facing := preload("res://scripts/world/facing.gd")
const TOL := Foot.TOL
const RAISED := Foot.RAISED
const MIN_GAP := Foot.MIN_GAP
const LIFT_K := Foot.LIFT_K
const REACH_K := Foot.REACH_K
const Mask := preload("res://scripts/debug/hub_shadow_check/mark_mask.gd")
const Foot := preload("res://scripts/debug/hub_shadow_check/mark_matrix_foot.gd")
const OUT := "res://_logs/mark-matrix/"
const TILE := Vector2i(40, 56)

static var rows: PackedStringArray = PackedStringArray()
static var cases: int = 0
## Enclosed holes at the cell scale (legit gaps between limbs mostly): reported, not failed.
static var info: PackedStringArray = PackedStringArray()

static func frames() -> Array:
	var out: Array = []
	for root in ["res://assets/sprites/player/", "res://assets/sprites/enemies/"]:
		for kind in DirAccess.get_directories_at(root):
			for f: String in DirAccess.get_files_at(root + kind):
				var stem: String = f.get_basename()
				if f.ends_with(".png") and stem.get_slice("_", 0) in ["idle", "walk", "atk"] and not stem.contains("_to_"):
					out.append([kind, stem, root + kind + "/" + f])
	return out

static func _run_pick_list(plant: String) -> Array:
	var list: Array = frames()
	if plant != "":
		var pick: String = "imp" if plant == "glow" else ""
		list = list.filter(func(r): return r[0] == pick if pick != "" else str(r[1]).begins_with("walk_")).slice(0, 40)
	return list

## One frame's foot + mask faults; true when the frame loaded. Appends to rows/info, tiles the sheet.
## `scene` is the live setup: lit (ActorLit), spr (its sprite), cam (the play camera).
static func _run_frame(scene: Dictionary, sheet: Image, n: int, fr: Array, plant: String) -> bool:
	var lit: Node = scene["lit"]
	var spr: Sprite3D = scene["spr"]
	var cam: Camera3D = scene["cam"]
	var tex: Texture2D = load(fr[2])
	if tex == null:
		return false
	spr.texture = tex
	spr.pixel_size = T.PLAYER_H / float(maxi(1, tex.get_height()))
	var why: PackedStringArray = foot_faults(lit, spr, cam, tex, plant)
	var rule: String = "" if plant == "glow" else str(K.GLOW.get(fr[0], ""))
	var mask: PackedStringArray = PackedStringArray() if rule == "glow" else mask_faults(tex, spr.pixel_size, plant == "chunk", rule, str(K.GLOW.get(fr[0], "")))
	if plant == "chunk" or (not mask.is_empty() and mask[0].get_slice("=", 0) in ["chunk", "glow"]):
		why.append_array(mask)
	elif not mask.is_empty():
		info.append("%s/%s %s" % [fr[0], fr[1], " ".join(mask)])
	cases += 1
	if not why.is_empty():
		rows.append("%s/%s %s" % [fr[0], fr[1], " ".join(why)])
	if n < 32 * 48:
		_tile(sheet, n, tex, why.is_empty())
	return true

static func _run_save_sheet(sheet: Image, plant: String) -> void:
	if plant != "":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	sheet.save_png(ProjectSettings.globalize_path(OUT + "sheet.png"))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "rows.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(rows) + "\n# holes (info)\n" + "\n".join(info) + "\n")

## "" when every case passes, else the first rows; plant names a planted fault the run must report.
static func run(plant: String = "") -> String:
	rows.clear()
	info.clear()
	cases = 0
	var p: Node3D = (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Node3D
	var lit: Node = null if p == null else p.get_node_or_null("ActorLit")
	if lit == null:
		return "no player ActorLit"
	var spr: Sprite3D = lit.get("spr")
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	var scene: Dictionary = {"lit": lit, "spr": spr, "cam": cam}
	var keep: Array = [spr.texture, spr.pixel_size, spr.flip_h]
	var sheet: Image = Image.create(TILE.x * 32, TILE.y * 48, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.3, 0.3, 0.3))
	var n: int = 0
	var list: Array = _run_pick_list(plant)
	for fr: Array in list:
		if _run_frame(scene, sheet, n, fr, plant):
			n += 1
	spr.texture = keep[0]
	spr.pixel_size = keep[1]
	spr.flip_h = keep[2]
	_run_save_sheet(sheet, plant)
	return "" if rows.is_empty() else "%d bad of %d: %s" % [rows.size(), n, "; ".join(rows.slice(0, 6))]

## Per foot, measured on the LIVE mark mesh (lit._process just ran): the foot's sole texel mapped through the
## quad's triangles (as the GPU interpolates UV) to the ground, projected, vs the foot's own screen pixel (flip_h
## honoured). Grounded: within TOL cells. Raised: gap matching its lift. Plants move the drawn mesh itself.
static func foot_faults(lit: Node, spr: Sprite3D, cam: Camera3D, tex: Texture2D, plant: String) -> PackedStringArray:
	return Foot.foot_faults(lit, spr, cam, tex, plant)

static func mask_faults(tex: Texture2D, px: float, plant: bool, rule: String = "", kind_rule: String = "") -> PackedStringArray:
	return Mask.faults(tex, px, plant, rule, kind_rule)

static func _tile(sheet: Image, n: int, tex: Texture2D, ok: bool) -> void:
	Mask.tile(sheet, n, tex, ok, TILE)

extends RefCounted

## Staged stamp: walk rows, floor clear, one disc per light, lift, walls and blit in small units.
## step(budget_us) runs units until the budget is spent (negative: all). The pixels do not depend on how many frames it takes.
## The float buffers stay static (their wall texels carry over between stamps, as before).

const Dbg := preload("res://scripts/app/dbg.gd")
const K := preload("res://scripts/graphics/light_stamp/stamp_k.gd")
const Fov := preload("res://scripts/graphics/light_stamp/fov.gd")
const Grid := preload("res://scripts/graphics/light_stamp/stamp_grid.gd")
const ROWS := 16
const RANGE := 4096
const DONE := 7

static var _rr: PackedFloat32Array = PackedFloat32Array()
static var _gg: PackedFloat32Array = PackedFloat32Array()
static var _bb: PackedFloat32Array = PackedFloat32Array()

var tw: int
var th: int
var x0: int
var z0: int
var n: int
var lights: Array
var ambient: Color
var solid: PackedByteArray
var sw: int
var sh: int
var loops: Array
var iw: int
var ih: int
var phase: int = 0
var cur: int = 0
var rows: int = 0

func setup(p: Dictionary) -> RefCounted:
	tw = int(p["tw"])
	th = int(p["th"])
	x0 = int(p["x0"])
	z0 = int(p["z0"])
	n = int(p["n"])
	lights = p["lights"]
	ambient = p["ambient"]
	solid = p["solid"]
	sw = int(p["sw"])
	sh = int(p["sh"])
	loops = p["loops"]
	iw = tw * K.SUB
	ih = th * K.SUB
	return self

func step(budget_us: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	while phase < DONE:
		_unit()
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	return phase >= DONE

func image() -> Image:
	return Image.create_from_data(iw, ih, false, Image.FORMAT_RGBA8, Grid._rgba)

func _go(next: int, mark: String) -> void:
	Dbg.hitch(mark)
	phase = next
	cur = 0

func _unit() -> void:
	var fn: int = Grid._floor_n
	match phase:
		0:
			_phase_walk_begin()
		1:
			_phase_walk_rows(fn)
		2:
			_phase_clear(fn)
		3:
			_phase_disc()
		4:
			_phase_lift(fn)
		5:
			_phase_walls(fn)
		6:
			_phase_blit(fn)

func _phase_walk_begin() -> void:
	rows = ih if Grid._walk_begin(solid, Vector3i(sw, sh, n), Vector2i(iw, ih)) else 0
	phase = 1

func _phase_walk_rows(_fn: int) -> void:
	if cur < rows:
		var to: int = mini(cur + ROWS, rows)
		Grid._walk_rows(solid, Vector3i(sw, sh, n), Vector2i(x0, z0), iw, Vector2i(cur, to))
		cur = to
	if cur >= rows:
		var pxn: int = iw * ih
		if _rr.size() != pxn:
			_rr.resize(pxn)
			_gg.resize(pxn)
			_bb.resize(pxn)
		_go(2, "light_walk")

func _phase_clear(fn: int) -> void:
	var to2: int = mini(cur + RANGE, fn)
	while cur < to2:
		var fi: int = Grid._floor_ix[cur]
		_rr[fi] = 0.0
		_gg[fi] = 0.0
		_bb[fi] = 0.0
		cur += 1
	if cur >= fn:
		_go(3, "light_clear")

func _phase_disc() -> void:
	if cur < lights.size():
		Fov._disc([_rr, _gg, _bb], Vector2i(iw, ih), lights[cur], Vector2i(x0, z0), n)
		cur += 1
	if cur >= lights.size():
		_go(4, "light_disc")

func _phase_lift(fn: int) -> void:
	var to4: int = mini(cur + RANGE, fn)
	Grid._lift_floor([_rr, _gg, _bb], ambient, n, Vector2i(cur, to4))
	cur = to4
	if cur >= fn:
		_go(5, "light_lift")

func _phase_walls(fn: int) -> void:
	var to5: int = mini(cur + RANGE, fn)
	Grid._walls([_rr, _gg, _bb], Grid._walk_buf, Vector2i(iw, ih), n, Vector2i(cur, to5))
	cur = to5
	if cur >= fn:
		_go(6, "light_walls")

func _phase_blit(fn: int) -> void:
	if cur == 0 and not Grid._blit_begin(_rr, _gg, _bb, iw, ih):
		_go(DONE, "light_blit")
		return
	var to6: int = mini(cur + RANGE, fn)
	Grid._blit_range([_rr, _gg, _bb], Grid._walk_buf, Vector2i(iw, ih), Vector2i(cur, to6))
	cur = to6
	if cur >= fn:
		_go(DONE, "light_blit")

extends Object

## Split from path_util.gd: _floor_step, _manh, _fog_now....

static var _fog_frame: int = -1
static var _fog_w: int = 0
static var _fog_h: int = 0
static var _fog_v: PackedByteArray = PackedByteArray()
static var _fog_seen: Dictionary = {}

const REACH := 36
const ASTAR_GUARD := 720

static func _floor_step(pt: PlayHost, cell: Vector2i) -> bool:
	return pt._steer_floor(cell) and not pt._prop_cell(cell)

static func _manh(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func _fog_now(pt: PlayHost) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _fog_frame:
		return
	_fog_frame = frame
	var wh: Vector2i = _map_wh(pt)
	_fog_w = wh.x
	_fog_h = wh.y
	_fog_v = PackedByteArray()
	var dung: Node = pt._dungeon()
	if dung != null:
		var vis_v: Variant = dung.get("visited")
		if vis_v is PackedByteArray:
			_fog_v = vis_v as PackedByteArray
	_fog_seen = {}
	if pt.has_meta("seen_map"):
		var seen_v: Variant = pt.get_meta("seen_map")
		if seen_v is Dictionary:
			_fog_seen = seen_v as Dictionary

static func revealed(pt: PlayHost, cell: Vector2i) -> bool:
	_fog_now(pt)
	if _fog_w > 0 and _fog_h > 0 and cell.x >= 0 and cell.y >= 0 and cell.x < _fog_w and cell.y < _fog_h:
		var i: int = cell.y * _fog_w + cell.x
		if i >= 0 and i < _fog_v.size() and _fog_v[i] != 0:
			return true
	return _fog_seen.has(cell)

static func _map_wh(pt: PlayHost) -> Vector2i:
	var dim: Dictionary = pt._grid_dims()
	if dim.is_empty():
		return Vector2i(-1, -1)
	return Vector2i(int(dim.w), int(dim.h))

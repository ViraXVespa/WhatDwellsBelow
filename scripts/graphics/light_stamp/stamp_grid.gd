extends Object

## Split from light_stamp.gd: _blit_*, _walk_*, _lift_floor, _walls (ranges, so stamp_job.gd can stage them).

const K := preload("res://scripts/graphics/light_stamp/stamp_k.gd")

static var _rgba: PackedByteArray = PackedByteArray()
static var _walk_buf: PackedByteArray = PackedByteArray()
static var _floor_ix: PackedInt32Array = PackedInt32Array()
static var _floor_n: int = 0

static func _blit_begin(
	rr: PackedFloat32Array,
	gg: PackedFloat32Array,
	bb: PackedFloat32Array,
	iw: int,
	ih: int
) -> bool:
	var pxn: int = iw * ih
	if _rgba.size() != pxn * 4:
		_rgba.resize(pxn * 4)
	if _floor_n < 1:
		var i: int = 0
		while i < pxn:
			var o: int = i * 4
			_rgba[o] = int(minf(rr[i], 1.0) * 255.0 + 0.5)
			_rgba[o + 1] = int(minf(gg[i], 1.0) * 255.0 + 0.5)
			_rgba[o + 2] = int(minf(bb[i], 1.0) * 255.0 + 0.5)
			_rgba[o + 3] = 255
			i += 1
		return false
	_rgba.fill(0)
	return true

## One channel-triple blit: floor cell i (and, in _blit_range, its wall neighbours) into _rgba.
static func _blit_one(ch: Array[PackedFloat32Array], i: int) -> void:
	var rr: PackedFloat32Array = ch[0]
	var gg: PackedFloat32Array = ch[1]
	var bb: PackedFloat32Array = ch[2]
	var o: int = i * 4
	_rgba[o] = int(minf(rr[i], 1.0) * 255.0 + 0.5)
	_rgba[o + 1] = int(minf(gg[i], 1.0) * 255.0 + 0.5)
	_rgba[o + 2] = int(minf(bb[i], 1.0) * 255.0 + 0.5)
	_rgba[o + 3] = 255

static func _blit_range(
	ch: Array[PackedFloat32Array],
	walk: PackedByteArray,
	extent: Vector2i,
	k_span: Vector2i
) -> void:
	var k: int = k_span.x
	while k < k_span.y:
		var i2: int = _floor_ix[k]
		_blit_one(ch, i2)
		var py: int = int(float(i2) / float(extent.x))
		var px: int = i2 - py * extent.x
		for d: Vector2i in K.DIRS:
			var npx: int = px + d.x
			var npy: int = py + d.y
			if npx < 0 or npy < 0 or npx >= extent.x or npy >= extent.y:
				continue
			var ni: int = npy * extent.x + npx
			if walk[ni] != 2:
				continue
			_blit_one(ch, ni)
		k += 1

## The solid grid is (solid, dims): dims.x = sw, dims.y = sh, dims.z = n (texels per tile).
## True when rows must be scanned (_walk_rows), else walk is already final.
static func _walk_begin(solid: PackedByteArray, dims: Vector3i, extent: Vector2i) -> bool:
	var need: int = extent.x * extent.y
	if _walk_buf.size() != need:
		_walk_buf.resize(need)
	if _floor_ix.size() != need:
		_floor_ix.resize(need)
	_walk_buf.fill(0)
	_floor_n = 0
	if dims.z < 1:
		_walk_buf.fill(1)
		return false
	return not (solid.is_empty() or dims.x < 1 or dims.y < 1)

static func _walk_rows(
	solid: PackedByteArray,
	dims: Vector3i,
	origin: Vector2i,
	iw: int,
	k_span: Vector2i
) -> void:
	var py: int = k_span.x
	while py < k_span.y:
		var row: int = py * iw
		var fy: int = origin.y * dims.z + int((py * dims.z) / float(K.SUB))
		var px: int = 0
		while px < iw:
			var fx: int = origin.x * dims.z + int((px * dims.z) / float(K.SUB))
			var i: int = row + px
			if _open_cell(solid, dims, fx, fy):
				_walk_buf[i] = 1
				_floor_ix[_floor_n] = i
				_floor_n += 1
			elif _band(solid, dims, fx, fy):
				_walk_buf[i] = 2
			px += 1
		py += 1

static func _open_cell(solid: PackedByteArray, dims: Vector3i, fx: int, fy: int) -> bool:
	if fx < 0 or fy < 0 or fx >= dims.x or fy >= dims.y:
		return false
	return solid[fy * dims.x + fx] != 0

static func _band(solid: PackedByteArray, dims: Vector3i, fx: int, fy: int) -> bool:
	if _open_cell(solid, dims, fx - 1, fy):
		return true
	if _open_cell(solid, dims, fx + 1, fy):
		return true
	if _open_cell(solid, dims, fx, fy - 1):
		return true
	return _open_cell(solid, dims, fx, fy + 1)

static func _lift_floor(
	ch: Array[PackedFloat32Array],
	ambient: Color,
	n: int,
	k_span: Vector2i = Vector2i(0, -1)
) -> void:
	if n < 1:
		return
	if ambient.r <= 0.0 and ambient.g <= 0.0 and ambient.b <= 0.0:
		return
	var rr: PackedFloat32Array = ch[0]
	var gg: PackedFloat32Array = ch[1]
	var bb: PackedFloat32Array = ch[2]
	var k: int = k_span.x
	var ke: int = _floor_n if k_span.y < 0 else k_span.y
	while k < ke:
		var i: int = _floor_ix[k]
		rr[i] = minf(rr[i] + ambient.r, 1.0)
		gg[i] = minf(gg[i] + ambient.g, 1.0)
		bb[i] = minf(bb[i] + ambient.b, 1.0)
		k += 1

static func _walls(
	ch: Array[PackedFloat32Array],
	walk: PackedByteArray,
	extent: Vector2i,
	n: int,
	k_span: Vector2i = Vector2i(0, -1)
) -> void:
	if n < 1 or _floor_n < 1:
		return
	var k: int = k_span.x
	var ke: int = _floor_n if k_span.y < 0 else k_span.y
	while k < ke:
		_wall_cell(ch, walk, extent, _floor_ix[k])
		k += 1

## One floor cell's wall neighbours take at least the floor cell's light.
static func _wall_cell(ch: Array[PackedFloat32Array], walk: PackedByteArray, extent: Vector2i, i: int) -> void:
	var rr: PackedFloat32Array = ch[0]
	var gg: PackedFloat32Array = ch[1]
	var bb: PackedFloat32Array = ch[2]
	var py: int = int(float(i) / float(extent.x))
	var px: int = i - py * extent.x
	for d: Vector2i in K.DIRS:
		var npx: int = px + d.x
		var npy: int = py + d.y
		if npx < 0 or npy < 0 or npx >= extent.x or npy >= extent.y:
			continue
		var ni: int = npy * extent.x + npx
		if walk[ni] != 2:
			continue
		rr[ni] = maxf(rr[ni], rr[i])
		gg[ni] = maxf(gg[ni], gg[i])
		bb[ni] = maxf(bb[ni], bb[i])

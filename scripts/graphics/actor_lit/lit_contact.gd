extends Object

## Per-column contact lift for the mark shader (lit_k contact_tex): for each texel column of a grounded boot (lowest
## opaque texel within RAISED_M of that foot's lowest pixel, on its side of the feet split), the v distance from its
## own lowest texel to the contact row. The shader reads that column that much higher, so every grounded sole (toe and
## heel) starts the cast; legs and raised feet read 0. Cached per texture.

const K := preload("res://scripts/graphics/actor_lit/lit_k.gd")
static var _cache: Dictionary = {}
## Lowest opaque row per column, keyed by texture rid. The row texture above still depends on px.
static var _cols: Dictionary = {}
static var _col_h: Dictionary = {}

## flat: the debug plant (actor_lit.plant_flat), a higher standing foot read as raised.
static func tex(t: Texture2D, soles: Vector4, px: float, flat := false) -> Texture2D:
	var rid: int = t.get_rid().get_id()
	var key: String = "%d:%.5f:%s" % [rid, px, flat]
	if _cache.has(key):
		return _cache[key]
	var lows: PackedInt32Array = _columns(t, rid)
	var w: int = lows.size()
	var rows: int = int(_col_h.get(rid, maxi(1, t.get_height())))
	if w < 1 or rows < 1:
		var blank: Image = Image.create(1, 1, false, Image.FORMAT_RF)
		var empty: ImageTexture = ImageTexture.create_from_image(blank)
		_cache[key] = empty
		return empty
	var up: float = K.RAISED_M / maxf(px, 1e-5)
	var sole_y: float = maxf(soles.y, soles.w)
	var split: float = (soles.x + soles.z) * 0.5
	var ctx: Dictionary = {
		"soles": soles, "sole_y": sole_y, "split": split, "up": up, "flat": flat, "rows": rows,
	}
	var out: Image = Image.create(w, 1, false, Image.FORMAT_RF)
	for x in w:
		out.set_pixel(x, 0, Color(_col_dv(lows, x, ctx), 0.0, 0.0))
	var made: ImageTexture = ImageTexture.create_from_image(out)
	if _cache.size() > 512:
		_cache.clear()
	_cache[key] = made
	return made


## This column's contact lift: 0 unless its side's foot is grounded and its lowest texel is near it.
static func _col_dv(lows: PackedInt32Array, x: int, ctx: Dictionary) -> float:
	var soles: Vector4 = ctx["soles"]
	var sole_y: float = ctx["sole_y"]
	var split: float = ctx["split"]
	var up: float = ctx["up"]
	var left: bool = (float(x) < split) == (soles.x <= soles.z)
	var fy: float = soles.y if left else soles.w
	if sole_y - fy >= up or (bool(ctx["flat"]) and fy < sole_y):
		return 0.0
	var low: int = int(lows[x])
	if low < 0 or fy - float(low) >= up:
		return 0.0
	return (sole_y - float(low)) / float(int(ctx["rows"]))


## One pass over the sticker bytes. A repeat of the same texture does not call get_pixel.
static func _columns(t: Texture2D, rid: int) -> PackedInt32Array:
	if _cols.has(rid):
		return _cols[rid]
	var img: Image = t.get_image()
	var w: int = 1 if img == null else img.get_width()
	var rows: int = 1 if img == null else img.get_height()
	var lows: PackedInt32Array = PackedInt32Array()
	lows.resize(maxi(w, 0))
	lows.fill(-1)
	if img != null and not img.is_empty():
		img = _normalise_image(img)
		w = img.get_width()
		rows = img.get_height()
		if lows.size() != w:
			lows.resize(w)
			lows.fill(-1)
		_scan_columns(img, lows, w, rows)
	if _cols.size() > 512:
		_cols.clear()
		_col_h.clear()
	_cols[rid] = lows
	_col_h[rid] = rows
	return lows

static func _normalise_image(img: Image) -> Image:
	if img.is_compressed() or img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	return img

static func _scan_columns(img: Image, lows: PackedInt32Array, w: int, rows: int) -> void:
	var bytes: PackedByteArray = img.get_data()
	if bytes.size() < w * rows * 4:
		return
	var pending: int = w
	for y in range(rows - 1, -1, -1):
		if pending <= 0:
			break
		pending = _scan_row(bytes, lows, w, y, pending)

static func _scan_row(bytes: PackedByteArray, lows: PackedInt32Array, w: int, y: int, pending: int) -> int:
	var row: int = y * w * 4
	for x in w:
		if lows[x] >= 0:
			continue
		if bytes[row + x * 4 + 3] >= 128:
			lows[x] = y
			pending -= 1
	return pending

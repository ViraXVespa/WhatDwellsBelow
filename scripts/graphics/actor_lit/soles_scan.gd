extends Object

## Split from soles.gd: _scan, _none, _bottom_span.

## Pixel scan used by tools/bake.py soles. Not called from play.
static func _scan(tex: Texture2D) -> Dictionary:
	var tw: int = maxi(1, tex.get_width())
	var th: int = maxi(1, tex.get_height())
	var img: Image = _scan_image(tex)
	if img == null:
		return _none(tw, th)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var bytes: PackedByteArray = img.get_data()
	if w < 1 or h < 1 or bytes.size() < w * h * 4:
		return _none(tw, th)
	var bounds: Array[int] = _opaque_bounds(bytes, w, h)
	var min_x: int = bounds[0]
	var min_y: int = bounds[1]
	var max_x: int = bounds[2]
	var max_y: int = bounds[3]
	if max_x < 0:
		return _none(w, h)
	var mid: int = int(float(min_x + max_x) * 0.5)
	var foot_bounds := Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	var feet: Dictionary = _foot_means(bytes, w, foot_bounds, mid)
	var sole: Vector4 = _bottom_span(bytes, w, max_y, min_x, max_x)
	sole = _foot_sole(sole, feet)
	return {
		"sole": sole,
		"min_x": min_x, "min_y": min_y, "max_x1": max_x + 1, "max_y1": max_y + 1,
		"w": w, "h": h,
	}

static func _scan_image(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		var copy: Image = img.duplicate()
		copy.convert(Image.FORMAT_RGBA8)
		img = copy
	return img

static func _opaque_bounds(bytes: PackedByteArray, w: int, h: int) -> Array[int]:
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in h:
		var row: int = y * w * 4
		for x in w:
			if bytes[row + x * 4 + 3] < 51:
				continue
			if x < min_x:
				min_x = x
			if y < min_y:
				min_y = y
			if x > max_x:
				max_x = x
			if y > max_y:
				max_y = y
	return [min_x, min_y, max_x, max_y]

static func _foot_means(bytes: PackedByteArray, w: int, bounds: Rect2i, mid: int) -> Dictionary:
	var ly: int = -1
	var ry: int = -1
	var ls: float = 0.0
	var ln: int = 0
	var rs: float = 0.0
	var rn: int = 0
	for y2 in range(bounds.position.y, bounds.end.y):
		var row2: int = y2 * w * 4
		var sums: Array = _row_foot_sums(bytes, row2, bounds, mid)
		if int(sums[1]) > 0:
			ly = y2
			ls = float(sums[0])
			ln = int(sums[1])
		if int(sums[3]) > 0:
			ry = y2
			rs = float(sums[2])
			rn = int(sums[3])
	return {"ly": ly, "ry": ry, "ls": ls, "ln": ln, "rs": rs, "rn": rn}

static func _row_foot_sums(bytes: PackedByteArray, row: int, bounds: Rect2i, mid: int) -> Array:
	var lsum: float = 0.0
	var lnum: int = 0
	var rsum: float = 0.0
	var rnum: int = 0
	for x2 in range(bounds.position.x, bounds.end.x):
		if bytes[row + x2 * 4 + 3] < 51:
			continue
		if x2 <= mid:
			lsum += float(x2) + 0.5
			lnum += 1
		else:
			rsum += float(x2) + 0.5
			rnum += 1
	return [lsum, lnum, rsum, rnum]

static func _foot_sole(sole: Vector4, feet: Dictionary) -> Vector4:
	var ly: int = int(feet["ly"])
	var ry: int = int(feet["ry"])
	if ly < 0 or ry < 0:
		return sole
	var lx: float = float(feet["ls"]) / float(int(feet["ln"]))
	var rx: float = float(feet["rs"]) / float(int(feet["rn"]))
	if absf(rx - lx) < 0.5:
		var mid_foot: float = (lx + rx) * 0.5
		lx = mid_foot
		rx = mid_foot
	return Vector4(lx, float(ly + 1), rx, float(ry + 1))

static func _none(w: int, h: int) -> Dictionary:
	return {
		"sole": Vector4(0.0, float(h), float(w), float(h)),
		"min_x": -1, "min_y": -1, "max_x1": -1, "max_y1": -1,
		"w": w, "h": h,
	}

static func _bottom_span(bytes: PackedByteArray, w: int, y: int, x0: int, x1: int) -> Vector4:
	var row: int = y * w * 4
	var left: int = x1
	var right: int = x0
	for x in range(x0, x1 + 1):
		if bytes[row + x * 4 + 3] < 51:
			continue
		if x < left:
			left = x
		if x > right:
			right = x
	if right <= left:
		right = mini(w - 1, left + 1)
	return Vector4(float(left) + 0.5, float(y + 1), float(right) + 0.5, float(y + 1))

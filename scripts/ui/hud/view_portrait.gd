extends Object

## Split from hud_view.gd: _center_cell, _key_plate, _opaque_bounds....

static func _center_cell(img: Image) -> Image:
	var side: int = mini(img.get_width(), img.get_height())
	var cell: int = int(float(side) / 3.0)
	var ox: int = int(float(img.get_width() - cell * 3) / 2.0) + cell
	var oy: int = int(float(img.get_height() - cell * 3) / 2.0) + cell
	return img.get_region(Rect2i(ox, oy, cell, cell))

## Pink / magenta keying colour: strong red+blue over green, or a fainter wash of the same hue.
static func _is_key_color(col: Color) -> bool:
	var mag: float = minf(col.r, col.b) - col.g
	var pink: bool = col.r > 0.4 and col.b > 0.4 and col.g < 0.35
	if (mag > 0.2 and col.g < 0.5) or pink:
		return true
	return mag > 0.08 and col.g < 0.5 and col.r > 0.25 and col.b > 0.25

static func _key_plate(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in h:
		for x in w:
			if _is_key_color(img.get_pixel(x, y)):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img

static func _opaque_bounds(img: Image) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a <= 0.08:
				continue
			if x < min_x:
				min_x = x
			if y < min_y:
				min_y = y
			if x > max_x:
				max_x = x
			if y > max_y:
				max_y = y
	if max_x < min_x:
		return Rect2i(0, 0, w, h)
	var pad: int = 2
	min_x = maxi(0, min_x - pad)
	min_y = maxi(0, min_y - pad)
	max_x = mini(w - 1, max_x + pad)
	max_y = mini(h - 1, max_y + pad)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

static func _fit_square(src: Image, side: int) -> Image:
	var bounds: Rect2i = _opaque_bounds(src)
	var crop: Image = src.get_region(bounds)
	var long_side: int = maxi(bounds.size.x, bounds.size.y)
	var square: Image = Image.create(long_side, long_side, false, Image.FORMAT_RGBA8)
	square.fill(Color(0, 0, 0, 0))
	var ox: int = int(float(long_side - bounds.size.x) / 2.0)
	var oy: int = int(float(long_side - bounds.size.y) / 2.0)
	square.blit_rect(crop, Rect2i(0, 0, bounds.size.x, bounds.size.y), Vector2i(ox, oy))
	square.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return square

static func _draw_wounds(img: Image, frac: float) -> void:
	var dmg: float = clampf(1.0 - frac, 0.0, 1.0)
	var bruise: float = clampf((dmg - 0.12) / 0.35, 0.0, 1.0)
	if bruise > 0.0:
		_blob(img, 24, 30, 9, Color(0.42, 0.22, 0.55, 0.45 * bruise))
		_blob(img, 42, 38, 7, Color(0.32, 0.18, 0.48, 0.4 * bruise))
	var cuts: float = clampf((dmg - 0.28) / 0.3, 0.0, 1.0)
	if cuts > 0.0:
		var cut_col: Color = Color(0.55, 0.05, 0.08, 0.15 + 0.75 * cuts)
		_line(img, Vector2i(16, 26), Vector2i(34, 36), cut_col)
		if cuts > 0.35:
			_line(img, Vector2i(34, 18), Vector2i(50, 30), cut_col)
	var blood: float = clampf((dmg - 0.5) / 0.5, 0.0, 1.0)
	if blood > 0.0:
		var blood_col: Color = Color(0.62, 0.02, 0.05, 0.35 + 0.6 * blood)
		_drip(img, 28, 34, int(6.0 + 16.0 * blood), blood_col)
		_blob(img, 30, 52, int(3.0 + 7.0 * blood), blood_col)
		if blood > 0.45:
			_drip(img, 44, 28, int(8.0 + 12.0 * blood), blood_col)
			_blob(img, 18, 48, int(4.0 + 5.0 * blood), blood_col)

static func _plot(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var under: Color = img.get_pixel(x, y)
	var a: float = col.a + under.a * (1.0 - col.a)
	if a <= 0.001:
		img.set_pixel(x, y, Color(0, 0, 0, 0))
		return
	var rgb: Color = (col * col.a + under * under.a * (1.0 - col.a)) / a
	rgb.a = a
	img.set_pixel(x, y, rgb)

static func _blob(img: Image, cx: int, cy: int, rad: int, col: Color) -> void:
	for y in range(cy - rad, cy + rad + 1):
		for x in range(cx - rad, cx + rad + 1):
			var dx: int = x - cx
			var dy: int = y - cy
			var dist2: int = dx * dx + dy * dy
			if dist2 > rad * rad:
				continue
			var ink: Color = col
			ink.a = col.a * (1.0 - float(dist2) / float(rad * rad + 1))
			_plot(img, x, y, ink)

static func _line(img: Image, from_pt: Vector2i, to_pt: Vector2i, col: Color) -> void:
	var x0: int = from_pt.x
	var y0: int = from_pt.y
	var x1: int = to_pt.x
	var y1: int = to_pt.y
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	while true:
		_plot(img, x0, y0, col)
		_plot(img, x0 + 1, y0, col)
		if x0 == x1 and y0 == y1:
			return
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy

static func _drip(img: Image, x: int, y0: int, length: int, col: Color) -> void:
	for i in length:
		var ink: Color = col
		ink.a = col.a * (1.0 - float(i) / float(length + 1))
		_plot(img, x, y0 + i, ink)
		if i > 2:
			_plot(img, x + 1, y0 + i, ink)

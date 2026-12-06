extends Object

## Split from hub_bake.gd: _baked_image, _stamp_of, _fatal.

## The PNG on disk when it exists (dev runs); otherwise the imported copy inside an export (web, packed desktop).
static func _baked_image(path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var src: Image = null
	if FileAccess.file_exists(abs_path):
		src = Image.new()
		if src.load(abs_path) != OK:
			return null
	elif ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		src = tex.get_image() if tex != null else null
	if src == null:
		return null
	if src.is_compressed():
		src.decompress()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	return src

static func _stamp_of(img: Image) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode().substr(0, 16)

static func _fatal(msg: String) -> void:
	var full: String = "FATAL hub light: %s Rebake with tools/bake.py camp, review, then set HUB_BAKE_STAMP (design/hub-bake.md)." % msg
	push_error(full)
	OS.crash(full)

extends RefCounted

## Frame capture (protocol/shot-protocol.md): grab the root
## viewport's texture on frame_post_draw, apply the run's scale,
## write the PNG. The image half (finish_image) is separate from
## the grab so the scale/write pipeline is testable headlessly.


## Grab the current frame of `viewport`. Awaits one post-draw
## signal; in a headless no-pixels run the caller never asks.
static func grab(viewport: Viewport) -> Image:
	await RenderingServer.frame_post_draw
	var tex := viewport.get_texture()
	return tex.get_image() if tex != null else null


## Scale (percent, 1–100) and write `img` to `out_path` in a
## thread-safe copy. Returns {ok, w, h, bytes} or {ok=false, err}.
static func finish_image(img: Image, scale_pct: int, out_path: String) -> Dictionary:
	if img == null or img.is_empty():
		return {"ok": false, "err": "empty_frame"}
	var work := img.duplicate() as Image
	if scale_pct < 100:
		var nw := maxi(1, int(round(work.get_width() * scale_pct / 100.0)))
		var nh := maxi(1, int(round(work.get_height() * scale_pct / 100.0)))
		work.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	var dir := ProjectSettings.globalize_path(out_path).get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var err := work.save_png(out_path)
	if err != OK:
		return {"ok": false, "err": "save_png_%d" % err}
	var bytes := 0
	if FileAccess.file_exists(out_path):
		bytes = FileAccess.get_file_as_bytes(out_path).size()
	return {"ok": true, "w": work.get_width(), "h": work.get_height(),
			"bytes": bytes}

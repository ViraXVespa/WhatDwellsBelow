extends RefCounted

## The texts dump (protocol/shot-protocol.md): every visible
## text-bearing Control in the current space, with its effective
## pixel size, for the driver's text-size mode. Ported from the
## demo's step_texts; the demo's Label3D walk does not apply —
## this game is 2D and has no Label3D. World-space labels are
## ordinary Controls under the space and are walked the same way.
##
## px is the font's em size in window pixels — font size × the
## canvas stretch scale, the same accounting the demo used. This
## game has no DPR text layer, so nothing further scales it; the
## driver's text-size mode applies its own configured dpr when it
## converts to CSS px.

var _scale := 1.0


func collect(root: Node) -> Array:
	_scale = 1.0
	if root != null and root.get_viewport() != null:
		_scale = _stretch_scale(root.get_viewport())
	var rows: Array = []
	_walk(root, rows)
	return rows


func _stretch_scale(vp: Viewport) -> float:
	# The final transform maps design units to window pixels; its
	# scale is exactly the factor text grows by.
	var s := vp.get_final_transform().get_scale()
	return maxf(absf(s.x), 0.0001)


func _walk(node: Node, rows: Array) -> void:
	if node == null:
		return
	if node is Control:
		var c := node as Control
		if c.is_visible_in_tree():
			var row: Variant = _control_row(c)
			if row != null:
				rows.append(row)
	for child in node.get_children():
		_walk(child, rows)


func _control_row(c: Control) -> Variant:
	var text := ""
	var font_size := 0
	if c is Label:
		var l := c as Label
		text = l.text
		font_size = l.get_theme_font_size("font_size")
	elif c is Button:
		var b := c as Button
		text = b.text
		font_size = b.get_theme_font_size("font_size")
	elif c is RichTextLabel:
		var r := c as RichTextLabel
		text = r.get_parsed_text()
		font_size = r.get_theme_font_size("normal_font_size")
	elif c is LineEdit:
		var e := c as LineEdit
		text = e.text
		font_size = e.get_theme_font_size("font_size")
	else:
		return null
	if text.strip_edges() == "":
		return null
	var rect := c.get_global_rect()
	return {"text": text, "font_size": font_size,
			"px": snappedf(font_size * _scale, 0.1),
			"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"path": str(c.get_path())}


## The cover dump: visible drawing leaves (the rects ink lands
## on) for the text-size mode's overlap accounting. Full-screen
## fills are skipped — they would pair with everything.
func cover(root: Node) -> Dictionary:
	var rects: Array = []
	var vp_size := Vector2.ZERO
	if root != null and root.get_viewport() != null:
		vp_size = root.get_viewport().get_visible_rect().size
	_cover_walk(root, rects, vp_size)
	return {"vp": [vp_size.x, vp_size.y], "rects": rects}


func _cover_walk(node: Node, rects: Array, vp_size: Vector2) -> void:
	if node == null:
		return
	if node is Control:
		var c := node as Control
		if c.is_visible_in_tree() and c.get_child_count() == 0 and _draws(c):
			var r := c.get_global_rect()
			var full := vp_size != Vector2.ZERO and r.size.x >= vp_size.x - 1.0 \
					and r.size.y >= vp_size.y - 1.0
			if not full and r.size.x > 0.0 and r.size.y > 0.0:
				rects.append([r.position.x, r.position.y, r.size.x, r.size.y,
						str(c.get_path())])
	for child in node.get_children():
		_cover_walk(child, rects, vp_size)


func _draws(c: Control) -> bool:
	if c is Label or c is Button or c is RichTextLabel or c is LineEdit \
			or c is TextureRect or c is ColorRect or c is NinePatchRect:
		return true
	return c.get_class() == "Panel" or c.get_class() == "PanelContainer"

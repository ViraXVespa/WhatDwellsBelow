extends Object

## Crystal UI local transport page.

const ThemeS := preload("res://scripts/ui/theme.gd")
const CrystalNet := preload("res://scripts/world/crystal/net.gd")
const Util := preload("res://scripts/ui/crystal_ui/ui_util.gd")
const Net := preload("res://scripts/ui/crystal_ui/pages_net.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func _mount_map(host, face: Rect2, map_w: float) -> void:
	host.map_clip = Control.new()
	host.map_clip.position = face.position
	host.map_clip.size = Vector2(map_w, face.size.y)
	host.map_clip.clip_contents = true
	host.add_child(host.map_clip)
	host.map_rect = TextureRect.new()
	host.map_rect.position = Vector2.ZERO
	host.map_rect.size = Vector2(map_w, face.size.y)
	host.map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host.map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.map_clip.add_child(host.map_rect)
	host.map_mark = ColorRect.new()
	host.map_mark.color = Color(1.0, 0.92, 0.35, 0.95)
	host.map_mark.size = Vector2(10, 10)
	host.map_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.map_clip.add_child(host.map_mark)

## One button per bound crystal on this floor; returns the first non-here one (aimed at once), else null.
static func _crystal_buttons(host, box: VBoxContainer) -> Button:
	var first: Button = null
	for n: Node in CrystalNet.activated_on_floor(host.host):
		var cell: Vector2i = Vector2i(n.get("crystal_cell"))
		var here: bool = host.spot != null and Vector2i(host.spot.get("crystal_cell")) == cell
		var title := LocS.translate("pages_local.entrance_cl") % int(n.get("crystal_cl"))
		if not bool(n.get("crystal_gate")):
			title = LocS.translate("pages_local.cl_crystal") % int(n.get("crystal_cl"))
		if here:
			title += "  " + LocS.translate("common.here")
		var b := ThemeS.btn(title, func(): host._pick_local(cell), not here)
		b.focus_entered.connect(func(): host._aim(cell))
		box.add_child(b)
		if first == null and not here:
			first = b
			host._aim(cell)
	return first

static func page_local(host) -> void:
	if host.host and host.host.has_method("_redraw_map"):
		host.host._redraw_map()
		CrystalNet.paint(host.host)
	var face: Rect2 = Util.crystal_panel(host)
	var map_w: float = face.size.y
	_mount_map(host, face, map_w)
	var box: VBoxContainer = Util.column(host, Rect2(face.position.x + map_w + 24.0, face.position.y, face.size.x - map_w - 24.0, face.size.y), 8)
	Net.net_tabs(host, box)
	box.add_child(ThemeS.lab(LocS.translate("common.local_transport_network"), 28, ThemeS.INK))
	box.add_child(ThemeS.lab(LocS.translate("pages_local.bound_crystals_on_this_floor"), 18, ThemeS.INK_SOFT))
	host.status = ThemeS.lab(Util.zoom_tip(host), 18, ThemeS.INK_FAINT)
	box.add_child(host.status)
	var first: Button = _crystal_buttons(host, box)
	var back := ThemeS.btn(LocS.translate("common.back"), func(): host._back())
	box.add_child(back)
	host.focus_btn = first if first else back
	if first == null:
		host._aim(Vector2i(host.spot.get("crystal_cell")) if host.spot else host.host.data.spawn)

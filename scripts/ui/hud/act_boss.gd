extends Object

## Split from hud_act.gd: boss, _boss_dist, _boss_title....

const Threat := preload("res://scripts/combat/threat.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func boss(host: CanvasLayer, dungeon: Node, player: Node) -> void:
	var b: Node = _boss_node(host, dungeon)
	if b == null or not is_instance_valid(b) or (b.has_method("is_alive") and not b.is_alive()):
		host.boss_wrap.visible = false
		return
	if _boss_dist(b, player) > 14.0:
		host.boss_wrap.visible = false
		return
	host.boss_wrap.visible = true
	var bh := float(b.get("hp"))
	var bm := maxf(1.0, float(b.get("max_hp")))
	fill(host.boss_fill, 360.0, bh / bm)
	var title := _boss_title(b)
	if changed(host, "boss", [title, int(bh), int(bm), TranslationServer.get_locale()]):
		host.boss_lab.text = LocS.translate("hud_act.text_2") % [title, int(bh), int(bm)]

static func _boss_dist(b: Node, player: Node) -> float:
	if player and b is Node3D:
		return Vector2((b as Node3D).global_position.x - player.global_position.x, (b as Node3D).global_position.z - player.global_position.z).length()
	return 99.0

static func _boss_title(b: Node) -> String:
	if b.get("tag") != null and str(b.tag.text) != "":
		return str(b.tag.text)
	return LocS.translate("hud_act.guardian")

## First "boss" group node, re-fetched only when the group size changes or the cached node is gone.
static func _boss_node(host: CanvasLayer, dungeon: Node) -> Node:
	if dungeon == null:
		return null
	var n: int = dungeon.get_tree().get_node_count_in_group("boss")
	var b: Variant = host._boss
	if n != host._boss_n or (b != null and not is_instance_valid(b)):
		host._boss_n = n
		var arr := dungeon.get_tree().get_nodes_in_group("boss")
		host._boss = arr[0] if arr.size() > 0 else null
	return host._boss

static func paint_gem(host: CanvasLayer, dungeon: Node) -> void:
	if host.gem == null:
		return
	var show_gem: bool = bool(App.get("danger_gem"))
	host.gem.visible = show_gem
	if not show_gem:
		if host.gem.has_meta("pulse_tween"):
			var tw: Tween = host.gem.get_meta("pulse_tween")
			if tw:
				tw.kill()
			host.gem.set_meta("pulse_tween", null)
		return
	var col: Color = gem_color(dungeon)
	var alpha: float = host.gem.modulate.a
	if host.gem.modulate.r != col.r or host.gem.modulate.g != col.g or host.gem.modulate.b != col.b:
		host.gem.modulate = Color(col.r, col.g, col.b, alpha)
	if not host.gem.has_meta("pulse_tween") or host.gem.get_meta("pulse_tween") == null:
		var tw: Tween = host.gem.create_tween().set_loops()
		tw.tween_property(host.gem, "modulate:a", 0.44, 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(host.gem, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
		host.gem.set_meta("pulse_tween", tw)
static func gem_color(dungeon: Node) -> Color:
	var green := Color(0.28, 0.86, 0.38)
	var yellow := Color(0.95, 0.82, 0.22)
	var red := Color(0.92, 0.22, 0.18)
	var clv: int = App.prog.combat_lv()
	var threat: int = clv
	if dungeon != null and dungeon.get("data") != null and dungeon.get("travel_dist") != null:
		var cell: Vector2i = dungeon.call("player_cell")
		var dist: PackedInt32Array = dungeon.travel_dist
		var grid_w: int = int(dungeon.data.w)
		var cap: int = int(dungeon.travel_cap)
		threat = Threat.walk_level(App.floor_n, cell, dist, grid_w, cap)
	var diff: int = threat - clv
	if diff <= 0:
		return green
	if diff >= 7:
		return red
	if diff < 3:
		return green.lerp(yellow, float(diff) / 3.0)
	return yellow.lerp(red, float(diff - 3) / 4.0)

static func fill(r: ColorRect, w: float, t: float) -> void:
	var width: float = w * clampf(t, 0.0, 1.0)
	if r.size.x != width:
		r.size.x = width

## Snapshots reconcile direct resource/dictionary writes as well as setters. No scene walk.
static func changed(host: CanvasLayer, key: String, value: Variant) -> bool:
	if host._state.get(key) == value:
		return false
	host._state[key] = value
	return true

extends Node3D
const BillSpr := preload("res://scripts/world/billboard_spr.gd")

const Depth := preload("res://scripts/world/depth.gd")
const SpriteFilt := preload("res://scripts/world/sprite_filter.gd")
const GatherRules := preload("res://scripts/world/gather/rules.gd")

var kind := "mine"
var hits := 4
var interval := 2.4
var prompt := tr("gather_node.gather")
var spr: Sprite3D
var label: Label3D
var busy := false

func setup(k: String, pos: Vector3) -> void:
	kind = k
	position = pos
	add_to_group("interact")
	add_to_group("gather")
	if kind == "wood":
		hits = clampi(int(App.bal.wood_hits), 6, 10)
		interval = App.bal.wood_time
	else:
		kind = "mine"
		hits = clampi(int(App.bal.mine_hits), 3, 5)
		interval = App.bal.mine_time
	_sync_interval()
	_visual()
	_label()
	refresh()

func refresh() -> void:
	prompt = tr("gather_node.gather")
	if label:
		label.text = tr("gather_node.ore") if kind == "mine" else "WOOD"
		label.modulate = Color(0.75, 0.9, 1.0) if kind == "mine" else Color(0.7, 0.9, 0.55)

func interact(who: Node) -> String:
	if hits <= 0:
		return ""
	if kind == "mine" and App.prog.tool_type != "pickaxe":
		App.toast(tr("gather_node.need_a_pickaxe_this_run"))
		return tr("gather_node.tool_locked_to_hatchet")
	if kind == "wood" and App.prog.tool_type != "hatchet":
		App.toast(tr("gather_node.need_a_hatchet_this_run"))
		return tr("gather_node.tool_locked_to_pickaxe")
	_sync_interval()
	if who and who.has_method("start_gather"):
		who.start_gather(self)
		return tr("gather_node.gathering_move_to_stop")
	return tr("gather_node.gather")

func strike() -> Dictionary:
	if hits <= 0:
		return {"ok": false, "done": true}
	hits -= 1
	var chance: float = _roll_chance()
	var ok := randf() < clampf(chance, 0.05, 0.95)
	var yields: Dictionary = {"ore": 0, "wood": 0, "gold": 0}
	if ok:
		yields = _grant_yield()
	App.sfx("wood" if kind == "wood" else "mine")
	var msg: String = _strike_message(ok, int(yields["gold"]))
	App.toast(msg)
	_flash()
	var done := hits <= 0
	if done:
		_break()
	else:
		refresh()
		if label:
			label.text = (tr("gather_node.text") % [label.text, hits])
	return {"ok": ok, "done": done, "ore": int(yields["ore"]), "wood": int(yields["wood"]), "gold": int(yields["gold"])}

func _roll_chance() -> float:
	var chance: float = App.bal.wood_chance if kind == "wood" else App.bal.mine_chance
	var tap: float = App.prog.tool_quality() * App.bal.tool_gather + float(App.prog.set_stats().gather) + App.prog.gear_stat("yield_chance")
	if kind == "wood":
		chance += float(App.prog.skill_lv("wood")) * App.bal.skill_gather + tap
		App.wood_hits_landed += 1
		if App.tel:
			App.tel.wood_hits += 1
	else:
		chance += float(App.prog.skill_lv("mine")) * App.bal.skill_gather + tap
		App.mine_hits_landed += 1
		if App.tel:
			App.tel.mine_hits += 1
	return chance

func _grant_yield() -> Dictionary:
	var ore := 0
	var wood := 0
	var gold := 0
	if kind == "wood":
		wood = 1
		App.wood += wood
		App.wood_success += 1
		App.prog.add_run_xp("wood", App.bal.xp_gather)
		if App.tel:
			App.tel.wood_ok += 1
		if randf() < 0.18:
			App.prog.root += 1
	else:
		ore = 1
		App.ore += ore
		App.mine_success += 1
		App.prog.add_run_xp("mine", App.bal.xp_gather)
		if App.tel:
			App.tel.mine_ok += 1
	if randf() < 0.25:
		gold = 1 + randi() % 3
		App.gain_gold(gold)
	return {"ore": ore, "wood": wood, "gold": gold}

func _strike_message(ok: bool, gold: int) -> String:
	var msg := tr("gather_node.clink")
	if not ok:
		return msg
	if kind == "wood":
		msg = tr("gather_node.1_wood")
	else:
		msg = tr("gather_node.1_ore")
	if gold > 0:
		msg += "  +%dg" % gold
	return msg

func _sync_interval() -> void:
	interval = GatherRules.interval_for(kind)

func _flash() -> void:
	if spr == null:
		return
	spr.modulate = Color(1.4, 1.4, 1.4)
	var tw := create_tween()
	tw.tween_property(spr, "modulate", Color.WHITE, 0.12)

func _break() -> void:
	remove_from_group("interact")
	remove_from_group("gather")
	var tw := create_tween()
	if spr:
		tw.tween_property(spr, "modulate:a", 0.0, 0.18)
	tw.finished.connect(queue_free)

func _visual() -> void:
	var path := "res://assets/sprites/props/tree.png" if kind == "wood" else "res://assets/sprites/props/ore.png"
	var wh: float = 1.55 if kind == "wood" else 1.05
	var yy: float = 0.72 if kind == "wood" else 0.42
	spr = BillSpr.make(path, wh, yy)
	add_child(spr)
	Depth.apply(spr, position)
	load("res://scripts/graphics/actor_lit/prop_mark.gd").apply(self, spr)  # hub prop mark path

func _label() -> void:
	label = Label3D.new()
	label.position = Vector3(0.0, 1.35 if kind == "wood" else 1.05, 0.0)
	label.font_size = 34
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.011
	add_child(label)

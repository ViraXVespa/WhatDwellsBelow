extends Object

const GatherRules := preload("res://scripts/world/gather/rules.gd")

static func tree(host: Node) -> SceneTree:
	return host.get_tree()

static func quit_in(host: Node, sec: float) -> void:
	tree(host).create_timer(sec).timeout.connect(func(): tree(host).quit())

static func p5(host: Node) -> void:
	var player: Variant = host.get("player")
	var ui: Variant = host.call("world_ui") if host.has_method("world_ui") else host.get("ui")
	var counts: Dictionary = host.get("counts")
	_p5_dump(host, counts)
	var nodes: Dictionary = _p5_nodes(host)
	_p5_strikes(host, nodes)
	var smash_n: Node = _p5_smash(host)
	var props: Dictionary = _p5_props(host)
	_p5_shrine_fire(host, player, props)
	_p5_extract(host, player, ui, props)
	_p5_shop(host, player, ui, props)
	_p5_lever(host, player, props)
	_p5_crack_chest(host, player, props)
	_p5_present(counts)
	_p5_orbs(host, player)

static func _p5_dump(host: Node, counts: Dictionary) -> void:
	printerr("P5: res=" + ProjectSettings.globalize_path("res://"))
	printerr("P5: mine_time=" + str(App.bal.mine_time) + " wood_time=" + str(App.bal.wood_time))
	printerr("P5: mine_hits=" + str(App.bal.mine_hits) + " wood_hits=" + str(App.bal.wood_hits))
	printerr("P5: mine_chance=" + str(App.bal.mine_chance) + " wood_chance=" + str(App.bal.wood_chance))
	printerr("P5: counts=" + str(counts))
	var kinds: PackedStringArray = PackedStringArray()
	for n: Node in tree(host).get_nodes_in_group("interact"):
		var k: String = str(n.get("kind"))
		if kinds.find(k) < 0:
			kinds.append(k)
	printerr("P5: interact_kinds=" + ", ".join(kinds))
	printerr("P5: gather=" + str(tree(host).get_nodes_in_group("gather").size()))
	var a_baked: int = 0
	for n4: Node in tree(host).get_nodes_in_group("interact"):
		if n4.has_method("refresh"):
			n4.call("refresh")
		var pr: String = str(n4.get("prompt"))
		if pr.begins_with("A:") or pr.begins_with("A :"):
			a_baked += 1
	printerr("P5: prompt_a_prefix=" + str(a_baked) + " prompt_no_a=" + str(a_baked == 0))
	printerr("P5: breakables=" + str(tree(host).get_nodes_in_group("breakables").size()))
	printerr("P5: gates=" + str(tree(host).get_nodes_in_group("gates").size()))
	printerr("P5: plates=" + str(tree(host).get_nodes_in_group("plates").size()))

static func _p5_nodes(host: Node) -> Dictionary:
	App.bal.mine_chance = 1.0
	App.bal.wood_chance = 1.0
	var mine_n: Node = null
	var wood_n: Node = null
	for n2: Node in tree(host).get_nodes_in_group("gather"):
		if str(n2.get("kind")) == "mine" and mine_n == null:
			mine_n = n2
		if str(n2.get("kind")) == "wood" and wood_n == null:
			wood_n = n2
	return {"mine": mine_n, "wood": wood_n}

static func _p5_strikes(host: Node, nodes: Dictionary) -> void:
	var mine_n: Node = nodes["mine"] as Node
	var wood_n: Node = nodes["wood"] as Node
	var ore0: int = App.ore
	var wood0: int = App.wood
	var mine_hits: int = 0
	var wood_hits: int = 0
	seed(5)  # strike odds clamp at 0.95: a fixed seed keeps the 1-in-20 miss from flaking P5
	if mine_n and mine_n.has_method("strike"):
		var r1: Dictionary = mine_n.strike()
		mine_hits = 1
		printerr("P5: mine_strike ok=" + str(r1.get("ok", false)) + " interval=" + str(mine_n.get("interval")))
	if wood_n and wood_n.has_method("strike"):
		var r2: Dictionary = wood_n.strike()
		wood_hits = 1
		printerr("P5: wood_strike ok=" + str(r2.get("ok", false)) + " interval=" + str(wood_n.get("interval")))
	printerr("P5: ore_delta=" + str(App.ore - ore0) + " wood_delta=" + str(App.wood - wood0))
	var want_mine: float = GatherRules.interval_for("mine")
	var want_wood: float = GatherRules.interval_for("wood")
	printerr("P5: nodes_ok=" + str(mine_hits == 1 and wood_hits == 1 and mine_n != null and wood_n != null and is_equal_approx(float(mine_n.get("interval")), want_mine) and is_equal_approx(float(wood_n.get("interval")), want_wood)))

static func _p5_smash(host: Node) -> Node:
	var smashed: int = 0
	var smash_n: Node = null
	for b: Node in tree(host).get_nodes_in_group("breakables"):
		if str(b.get("kind")) == "crack":
			continue
		if b.has_method("take_hit"):
			b.take_hit(99.0, Vector2.DOWN, false)
			smashed += 1
			smash_n = b
			break
	printerr("P5: smash=" + str(smashed) + " gold=" + str(App.gold) + " smash_ok=" + str(_gone(smash_n)))
	return smash_n

static func _p5_props(host: Node) -> Dictionary:
	var props: Dictionary = {"shrine": null, "fire": null, "clerk": null, "shop": null, "lever": null, "chest": null, "crack": null}
	for n3: Node in tree(host).get_nodes_in_group("interact"):
		_p5_prop_pick(n3, props)
	for b2: Node in tree(host).get_nodes_in_group("breakables"):
		if str(b2.get("kind")) == "crack":
			props["crack"] = b2
			break
	return props

static func _p5_prop_slot(k3: String) -> String:
	if k3 == "shrine":
		return "shrine"
	if k3 == "campfire":
		return "fire"
	if k3 == "shop":
		return "shop"
	if k3 == "lever":
		return "lever"
	return ""

static func _p5_prop_pick(n3: Node, props: Dictionary) -> void:
	var k3: String = str(n3.get("kind"))
	var slot: String = _p5_prop_slot(k3)
	if slot != "" and props[slot] == null:
		props[slot] = n3
	if (k3 == "extract_gate" or k3.begins_with("clerk")) and props["clerk"] == null:
		props["clerk"] = n3
	if k3.ends_with("chest") and props["chest"] == null:
		props["chest"] = n3

static func _p5_shrine_fire(host: Node, player: Variant, props: Dictionary) -> void:
	var shrine: Node = props["shrine"] as Node
	var fire: Node = props["fire"] as Node
	if shrine:
		shrine.interact(player)
	printerr("P5: shrine_t=" + str(App.shrine_t) + " shrine_ok=" + str(App.shrine_t > 0.0))
	var hp0: float = float(player.get("hp")) if player else 0.0
	if player:
		player.set("hp", hp0 * 0.4)
	if fire:
		fire.interact(player)
	var hp1: float = float(player.get("hp")) if player else 0.0
	printerr("P5: campfire hp " + str(hp0) + "->" + str(hp1) + " ok=" + str(hp1 > hp0 * 0.4))

static func _p5_extract(host: Node, player: Variant, ui: Variant, props: Dictionary) -> void:
	App.ore = 4
	App.wood = 3
	App.gold = 30
	var clerk: Node = props["clerk"] as Node
	if clerk:
		clerk.interact(player)
	if ui:
		ui._extract_all()
		ui.close_ui()
	printerr("P5: extract bank_g=" + str(App.bank_gold) + " bank_o=" + str(App.bank_ore) + " bank_w=" + str(App.bank_wood) + " extracted=" + str(App.extracted))

static func _p5_shop(host: Node, player: Variant, ui: Variant, props: Dictionary) -> void:
	App.gold = 80
	var arts0: int = App.run_artifacts.size()
	var shop: Node = props["shop"] as Node
	if shop:
		shop.interact(player)
	if ui:
		ui._buy_snack()
		if shop and shop.stock.size() > 0:
			var a: Dictionary = shop.stock[0]
			ui._buy_art(str(a.id), str(load("res://scripts/data/catalog.gd").by_id(str(a.id)).name))
		ui.close_ui()
	var shop_ok: bool = shop != null and App.run_artifacts.size() > arts0 and App.gold < 80
	printerr("P5: shop artifacts=" + str(App.run_artifacts.size()) + " snack_buys=" + str(App.shop_buys) + " shop_ok=" + str(shop_ok))

static func _p5_lever(host: Node, player: Variant, props: Dictionary) -> void:
	# lever, else a pressure plate: the paired gate must flip
	var lever: Node = props["lever"] as Node
	var trig: Node = lever if lever else (tree(host).get_nodes_in_group("plates").front() if tree(host).get_nodes_in_group("plates").size() > 0 else null)
	var gate: Node = _p5_gate_for(host, trig)
	var gate_open0: bool = gate != null and bool(gate.get("open"))
	_p5_trigger(trig, lever, player)
	var gate_open1: bool = gate != null and bool(gate.get("open"))
	printerr("P5: lever_gate " + str(gate_open0) + "->" + str(gate_open1) + " gate_ok=" + str(gate != null and gate_open0 != gate_open1))

static func _p5_gate_for(host: Node, trig: Node) -> Node:
	var gate: Node = null
	for g: Node in tree(host).get_nodes_in_group("gates"):
		if trig and g != trig and g.get("pair") == trig.get("pair"):
			gate = g
	return gate

static func _p5_trigger(trig: Node, lever: Node, player: Variant) -> void:
	if lever:
		lever.interact(player)
	elif trig:
		trig.call("plate_held", true)

static func _p5_crack_chest(host: Node, player: Variant, props: Dictionary) -> void:
	var crack: Node = props["crack"] as Node
	var chest: Node = props["chest"] as Node
	if crack and crack.has_method("take_hit"):
		for i: int in 10:
			if is_instance_valid(crack):
				crack.take_hit(40.0, Vector2.DOWN, false)
	printerr("P5: crack_dead=" + str(crack != null and _gone(crack)) + " crack_ok=" + str(crack != null and _gone(crack)))
	var arts1: int = App.run_artifacts.size()
	if chest:
		chest.interact(player)
	printerr("P5: chest_arts=" + str(App.run_artifacts.size()) + " chest_ok=" + str(chest != null and App.run_artifacts.size() > arts1))

static func _p5_present(counts: Dictionary) -> void:
	var present: bool = true
	for k: String in ["mine", "wood", "break", "extract_gate", "shrine", "campfire", "gate", "crack", "shop"]:
		if int(counts.get(k, 0)) <= 0:
			present = false
	present = present and int(counts.get("lever", 0)) + int(counts.get("plate", 0)) > 0
	printerr("P5: present_ok=" + str(present))
	printerr("P5: extract_ok=" + str(App.extracted and App.bank_ore >= 4))

static func _p5_orbs(host: Node, player: Variant) -> void:
	var PickupS: Variant = load("res://scripts/world/pickup.gd")
	var hp_keep: float = float(player.get("hp"))
	var full_hp: float = float(player.get("max_hp"))
	player.set("hp", full_hp)
	var orb: Node3D = PickupS.new()
	host.add_child(orb)
	orb.call("setup", "hp", Vector3.ZERO)
	orb.call("_take", player)
	var kept: bool = float(orb.get("_block_t")) > 0.0 and is_equal_approx(float(player.get("hp")), full_hp)
	printerr("P5: orb_full_kept=" + str(kept) + " hp=" + str(player.get("hp")))
	orb.queue_free()
	player.set("hp", 10.0)
	var orb2: Node3D = PickupS.new()
	host.add_child(orb2)
	orb2.call("setup", "hp", Vector3.ZERO)
	orb2.call("_take", player)
	var ate: bool = float(player.get("hp")) > 10.0
	printerr("P5: orb_hurt_ate=" + str(ate) + " hp=" + str(player.get("hp")) + " orb_ok=" + str(kept and ate))
	player.set("hp", hp_keep)
	quit_in(host, 0.35)

## A smashed breakable: freed, or flagged dead (crack).
static func _gone(n: Variant) -> bool:
	return n != null and (not is_instance_valid(n) or bool((n as Node).get("dead")))

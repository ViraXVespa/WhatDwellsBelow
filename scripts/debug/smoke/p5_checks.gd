extends Object

## Split from smoke_p5.gd: _p5_shrine_fire, _p5_extract, _p5_shop....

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

## A smashed breakable: freed, or flagged dead (crack).
static func _gone(n: Variant) -> bool:
	return n != null and (not is_instance_valid(n) or bool((n as Node).get("dead")))

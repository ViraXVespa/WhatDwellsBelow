extends Object

const Cat := preload("res://scripts/data/catalog.gd")
const ForgeP := preload("res://scripts/data/progress_forge.gd")
const Escape := preload("res://scripts/debug/smoke/smoke_escape.gd")

static func tree(host: Node) -> SceneTree:
	return host.get_tree()

static func quit_in(host: Node, sec: float) -> void:
	tree(host).create_timer(sec).timeout.connect(func(): tree(host).quit())

static func p6(host: Node) -> void:
	var player: Variant = host.get("player")
	var ui: Variant = host.get("ui")
	_p6_sets()
	_p6_consumables(player)
	_p6_forge_extract()
	_p6_menus(ui)
	_p6_bag()
	var t: SceneTree = host.get_tree()
	await Escape.run(host)
	quit_in(t.current_scene, 0.4)  # the escape sweep may have replaced the camp scene

static func _p6_sets() -> void:
	printerr("P6: res=" + ProjectSettings.globalize_path("res://"))
	printerr("P6: sets=" + str(App.prog.SETS.size()) + " " + ", ".join(App.prog.SETS))
	var sizes: PackedStringArray = PackedStringArray()
	for s: String in App.prog.SETS:
		sizes.append("%s:%d" % [s, Cat.set_size(s)])
	printerr("P6: set_sizes=" + ", ".join(sizes))
	printerr("P6: eight_ok=" + str(App.prog.SETS.size() == 8))
	App.prog.add_item(App.prog.make_artifact("cinder_ember"))
	App.prog.add_item(App.prog.make_artifact("cinder_coil"))
	var c: Dictionary = App.prog.set_counts()
	var st: Dictionary = App.prog.set_stats()
	printerr("P6: cinder=" + str(c.get("cinder", 0)) + " bonus_dmg=" + str(st.dmg))
	printerr("P6: set_bonus_ok=" + str(int(c.get("cinder", 0)) >= 2 and float(st.dmg) > 0.0))
	printerr("P6: bonus_text=" + App.prog.set_bonus_text("cinder").replace("\n", " / "))

static func _p6_consumables(player: Variant) -> void:
	App.prog.add_item(App.prog.make_food("ration", 3))
	App.prog.add_item(App.prog.make_food("bread", 2))
	App.prog.add_item(App.prog.make_potion(2))
	var bonus_pot: Dictionary = App.prog.make_potion(2)
	bonus_pot["bonus_id"] = "dmg"
	bonus_pot["bonus_amt"] = 2.0
	bonus_pot["bonus_secs"] = 5.0
	App.prog.slots["potion"] = bonus_pot
	var ration: Dictionary = App.prog.make_food("ration", 3)
	App.prog.slots["food"] = ration
	player.set("hp", 40.0)
	var dmg0: float = App.gear("dmg")
	var p1: String = App.prog.use_potion()
	var hp1: float = float(player.get("hp"))
	printerr("P6: potion=" + p1 + " hp=" + str(hp1) + " instant_ok=" + str(hp1 > 40.0))
	var pot_d: float = App.gear("dmg") - dmg0
	printerr("P6: potion_bonus dmg+%.2f want +2.00 potion_bonus_ok=%s" % [pot_d, str(is_equal_approx(pot_d, 2.0))])
	player.set("hp", 40.0)
	var bonus_key: String = str(ration.get("bonus_id", ""))
	var def0: float = App.gear(bonus_key)
	var f1: String = App.prog.use_food()
	var food_d: float = App.gear(bonus_key) - def0
	printerr("P6: food_bonus %s+%.2f want +%.2f food_bonus_ok=%s" % [bonus_key, food_d, float(ration.get("bonus_amt", 0.0)), str(bonus_key != "" and is_equal_approx(food_d, float(ration.get("bonus_amt", 0.0))))])
	var f2: String = App.prog.use_food()
	printerr("P6: food1=" + f1 + " food_same=" + f2)
	printerr("P6: food_hot=" + str(App.prog.food_t > 0.0) + " same_blocked=" + str(f2.find("Already") >= 0))
	App.prog.slots["food"] = App.prog.make_food("bread", 2)
	var f3: String = App.prog.use_food()
	printerr("P6: food_swap=" + f3 + " id=" + App.prog.food_id + " swap_ok=" + str(App.prog.food_id == "bread"))
	var stew: Dictionary = App.prog.make_food("stew", 1)
	var mh0: float = float(player.get("max_hp"))
	App.prog.slots["food"] = stew
	App.prog.use_food()
	var mh1: float = float(player.get("max_hp"))
	App.prog.clear_food()
	var mh2: float = float(player.get("max_hp"))
	printerr("P6: stew_max_hp %.1f->%.1f->%.1f stew_hp_ok=%s" % [mh0, mh1, mh2, str(is_equal_approx(mh1 - mh0, float(stew.get("bonus_amt", 0.0))) and is_equal_approx(mh2, mh0))])
	App.prog.slots["food"] = App.prog.make_food("bread", 2)
	App.prog.use_food()

static func _p6_forge_extract() -> void:
	App.gold = 80
	App.ore = 12
	App.prog.root = 6
	var axe: Dictionary = App.prog.make_weapon("great_axe", "white")
	App.prog.add_item(axe)
	# Shared forge->hold route (anvil grant path). Never trust bag[-1] after mixed add_item calls.
	var forge: String = ForgeP.forge_hold(App.prog, "weapon", "great_axe", "white", int(axe.get("ilvl", 1)))
	var hold_n: int = ForgeP.holds_of(App.prog, "weapon", "great_axe").size()
	printerr("P6: forge=" + forge + " holds=" + str(hold_n) + " type=great_axe forge_ok=" + str(hold_n > 0))
	App.gold = 10
	App.ore = 8
	App.wood = 5
	App.prog.add_item(App.prog.make_armor("head", "white"))
	var ex: String = App.prog.extract_all("patty")
	printerr("P6: extract=" + ex + " extracted=" + str(App.extracted) + " bank_o=" + str(App.bank_ore))
	App.prog.quest_active = {}
	App.prog.roll_quests(false)
	var acc: String = App.prog.accept_quest(0)
	printerr("P6: quest=" + acc + " active=" + str(App.prog.quest_active.get("title", "")))
	App.prog.quest_active = {}
	App.quest_named_type = ""
	var named_q: bool = false
	for _r: int in 20:
		if App.prog.quests_offered.any(func(q: Dictionary) -> bool: return str(q.kind) == "named"):
			break
		App.prog.roll_quests(false)
	for i: int in App.prog.quests_offered.size():
		if str(App.prog.quests_offered[i].kind) == "named":
			App.prog.accept_quest(i)
			named_q = App.quest_named_type != ""
			break
	printerr("P6: named_lock=" + App.quest_named_type + " named_ok=" + str(named_q))

static func _p6_menus(ui: Variant) -> void:
	App.prog.tool_type = "hatchet"
	printerr("P6: tool_lock=" + App.prog.tool_type)
	ui.open_loadout()
	printerr("P6: loadout_open=" + str(ui.open) + " focus=" + str(ui.focus_btn != null))
	ui.close_ui()
	ui.open_inventory()
	printerr("P6: inv_open=" + str(ui.open) + " focus=" + str(ui.focus_btn != null))
	ui.close_ui()
	ui.open_anvil()
	printerr("P6: anvil_open=" + str(ui.open) + " focus=" + str(ui.focus_btn != null))
	ui.close_ui()
	ui.open_quest()
	printerr("P6: quest_open=" + str(ui.open) + " focus=" + str(ui.focus_btn != null))
	ui.close_ui()
	printerr("P6: food_hot_left=" + str(App.prog.food_left))

static func _p6_bag() -> void:
	printerr("P6: loop_ok=" + str(App.extracted and ForgeP.holds_of(App.prog, "weapon", "great_axe").size() > 0 and App.prog.SETS.size() == 8))
	var cap: int = int(App.bal.bag_cap)
	App.prog.bag.clear()
	for i: int in cap:
		App.prog.bag.append({"kind": "armor", "slot": "head", "name": "Pad", "uid": 8000 + i})
	App.toast_msg = ""
	App.toast_t = 0.0
	var extra: Dictionary = {"kind": "loot", "name": "Spare", "uid": 9001}
	var blocked: bool = not App.prog.add_to_bag(extra)
	printerr("P6: bag_full=" + str(App.prog.bag_full()) + " add_blocked=" + str(blocked) + " toast=" + App.toast_msg)
	App.toast_t = 1.5
	var hold: float = App.toast_t
	var extra2: Dictionary = {"kind": "loot", "name": "Spare", "uid": 9002}
	var blocked2: bool = not App.prog.add_to_bag(extra2)
	printerr("P6: toast_hold=" + str(App.toast_t) + " hold_ok=" + str(is_equal_approx(App.toast_t, hold) and blocked2 and App.toast_msg == "Bag full."))

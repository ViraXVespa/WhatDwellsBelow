extends Object

## Chest loot open for world interactables.

const Catalog := preload("res://scripts/data/catalog.gd")
const Affix := preload("res://scripts/data/affixes.gd")
const Kit := preload("res://scripts/data/gear_rules/rules_kit.gd")
const Prompt := preload("res://scripts/world/interact/interact_prompt.gd")
const InteractFx := preload("res://scripts/world/interact/interact_fx.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func open_chest(host: Node3D) -> String:
	if host.used:
		App.interact_locked = true
		return LocS.translate("common.empty")
	host.used = true
	var gold: int = _chest_gold(host)
	App.gain_gold(gold)
	var art: String = _roll_artifact(host)
	var msg_gear: String = _roll_gear(host)
	App.sfx("pickup")
	Prompt.refresh(host)
	InteractFx.paint_used_chest(host)
	var msg := LocS.translate("common.g") % gold
	if art != "":
		msg += "  ·  " + LocS.translate("shop.artifact_name").format({"name": art})
	if msg_gear != "":
		msg += "  ·  " + msg_gear
	App.toast(msg)
	return msg

static func _chest_gold(host: Node3D) -> int:
	var gold: int = int(App.bal.chest_gold_base) + randi() % maxi(1, int(App.bal.chest_gold_span))
	if host.kind == "chest":
		gold += int(App.bal.boss_chest_gold)
	return gold

static func _roll_artifact(host: Node3D) -> String:
	var give_art: bool = host.kind == "chest" or host.kind == "puzzle_chest" or (host.kind == "base_chest" and randf() < App.bal.chest_art)
	if host.kind == "chest":
		give_art = true
	if not give_art:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pick: Array = Catalog.pick(rng, 1)
	if pick.is_empty():
		return ""
	var art_it: Dictionary = App.prog.make_artifact(str(pick[0].id))
	var art: String = str(art_it.name)
	if not App.prog.add_item(art_it):
		App.spawn_floor_item(art_it, host.global_position)
	return art

static func _roll_gear(host: Node3D) -> String:
	var rarity := "white"
	if host.kind == "chest":
		rarity = "blue" if randf() < App.bal.boss_blue_chance else "green"
	elif randf() < App.bal.chest_green_chance:
		rarity = "green"
	if host.kind != "chest" and randf() >= App.bal.chest_gear_chance:
		return ""
	var gear: Dictionary = App.prog.make_armor(Affix.ARMOR_SLOTS[randi() % Affix.ARMOR_SLOTS.size()], rarity)
	if host.kind == "chest" and randf() < 0.5:
		gear = App.prog.make_weapon(Kit.BUILTIN_WEAPONS[randi() % Kit.BUILTIN_WEAPONS.size()], rarity)
	var msg_gear: String = str(gear.name)
	if not App.prog.add_item(gear):
		App.spawn_floor_item(gear, host.global_position)
	return msg_gear

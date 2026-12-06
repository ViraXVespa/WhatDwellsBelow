extends Object

const LocS := preload("res://scripts/localization/app_loc.gd")

## Guild restock helper for progress (progress_town.restock).

## Top up the potion slot to the restock level; returns true when it did.
static func _top_potion(p: Object, need: int, cons: GDScript) -> bool:
	if need <= 0:
		return false
	var pot: Dictionary = p.slots.get("potion", {})
	var charges: int = int(pot.get("charges", pot.get("stack", 0)))
	if pot.is_empty() or charges >= need:
		return false
	pot["charges"] = mini(need, maxi(need, int(pot.get("charge_max", need))))
	if int(pot.get("charge_max", 0)) < int(pot["charges"]):
		pot["charge_max"] = int(pot["charges"])
	p.slots["potion"] = pot
	cons.sync_slots(p)
	return true

## Top up the food slot to the restock level; returns true when it did.
static func _top_food(p: Object, need: int, cons: GDScript) -> bool:
	if need <= 0:
		return false
	var fd: Dictionary = p.slots.get("food", {})
	if fd.is_empty():
		return cons.give_food(p, "ration", need)
	if int(fd.get("stack", 0)) >= need:
		return false
	fd["stack"] = need
	p.slots["food"] = fd
	cons.sync_slots(p)
	return true

static func restock(p: Object) -> String:
	var Extract := load("res://scripts/data/progress_gear/extract.gd")
	Extract.withdraw_bank_consumables(p)
	var msg: String = ""
	if App.bank_gold < int(App.bal.restock_gold):
		App.bank_gold = int(App.bal.restock_gold)
		msg += LocS.translate("restock.a_few_coins") + " "
	var Cons: GDScript = load("res://scripts/data/progress_gear/consumable.gd")
	if _top_potion(p, int(App.bal.restock_potion), Cons):
		msg += LocS.translate("restock.potions") + " "
	if _top_food(p, int(App.bal.restock_food), Cons):
		msg += LocS.translate("restock.rations") + " "
	if msg == "":
		return ""
	return LocS.translate("restock.guild_restock").format({"msg": msg})

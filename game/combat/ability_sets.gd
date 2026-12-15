class_name AbilitySets
extends RefCounted

## The two ability sets as data (design/systems/input.md — the
## full gameplay map and Vira's 2026-12-14 set-swap ruling;
## design/systems/combat.md — the equipped special). Held by
## the combat core, which ticks it like the rest of the body.
##
## A set is a character-ability pair (the LB/RB slots) plus the
## set's own equipped special, chosen from the loadout's special
## options under combat.md's swap rule. The swap (Y) changes
## the pair and the equipped special together; the LT/RT weapon
## skills are not part of a set and never move.
##
## The ruling's cooldown discipline is the store's shape:
## cooldowns are keyed per set, every key ticks every tick —
## an inactive set's cooldowns run down exactly as the active
## set's do — and a swap touches no cooldown: nothing resets,
## nothing is shared, and the swap itself carries no cooldown
## and is never gated by one. (Combat.md's on-cooldown rule
## governs re-equipping a special WITHIN a set — the core's
## request_equip — and never blocks this swap.)
##
## Re-equipping within a set is pending until pause closes,
## per set: a pending choice belongs to the set it was made
## in and lands in that set, whenever the core reports the
## pause closed.

signal swapped(set_index: int)

const SET_COUNT := 2

var _sets: Array[Dictionary] = []
var _active := 0
var _cooldowns: Dictionary = {}


## Builds the two sets from the loadout. `ability_sets` (when
## the loadout declares it) is an array of up to two entries,
## each {"a", "b", "special"}; an undeclared slot reads "",
## and a set's special defaults to the loadout's first option
## when the entry names none — or names one the loadout does
## not offer.
func setup(loadout: Dictionary, options: Array) -> void:
	_sets.clear()
	_cooldowns.clear()
	_active = 0
	var fallback := ""
	if not options.is_empty():
		fallback = str(options[0].get("id", ""))
	var declared: Array = loadout.get("ability_sets", [])
	for i in SET_COUNT:
		var entry: Dictionary = {}
		if i < declared.size() and typeof(declared[i]) == TYPE_DICTIONARY:
			entry = declared[i]
		var special := str(entry.get("special", ""))
		if not _offers(options, special):
			special = fallback
		_sets.append({
			"a": str(entry.get("a", "")),
			"b": str(entry.get("b", "")),
			"special": special,
			"pending": "",
		})


func _offers(options: Array, special_id: String) -> bool:
	for entry in options:
		if str(entry.get("id", "")) == special_id:
			return true
	return false


# --- Reads ---------------------------------------------------------------

func active() -> int:
	return _active


## The set's character-ability id in a slot ("a" is LB's
## Character Ability A, "b" is RB's B); "" when the slot is
## undeclared.
func ability(set_index: int, slot: String) -> String:
	return str(_sets[set_index].get(slot, ""))


func special(set_index: int) -> String:
	return str(_sets[set_index]["special"])


func pending(set_index: int) -> String:
	return str(_sets[set_index]["pending"])


func active_special() -> String:
	return special(_active)


func active_pending() -> String:
	return pending(_active)


# --- Within-set equip (combat.md's rule; the core judges) -----------------

func set_pending(set_index: int, special_id: String) -> void:
	_sets[set_index]["pending"] = special_id


## A pending choice lands in its own set: the set's special
## changes and the pending clears.
func land_pending(set_index: int) -> String:
	var landed := pending(set_index)
	if landed != "":
		_sets[set_index]["special"] = landed
		_sets[set_index]["pending"] = ""
	return landed


# --- The swap --------------------------------------------------------------

## Changes the active set. No cooldown, no gate, no cooldown
## touched: the incoming set's pair, special, pending, and
## cooldown standings are exactly as they were left.
func swap() -> int:
	_active = 1 - _active
	swapped.emit(_active)
	return _active


# --- Cooldowns (per set; every key ticks) -----------------------------------

func tick_cooldowns(dt: float) -> void:
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(float(_cooldowns[key]) - dt, 0.0)


func start_cooldown(set_index: int, special_id: String, seconds: float) -> void:
	_cooldowns[_key(set_index, special_id)] = seconds


func cooldown_remaining(special_id: String) -> float:
	return cooldown_in(_active, special_id)


func cooldown_in(set_index: int, special_id: String) -> float:
	return float(_cooldowns.get(_key(set_index, special_id), 0.0))


func _key(set_index: int, special_id: String) -> String:
	return "%d:%s" % [set_index, special_id]

class_name HubService
extends RefCounted

## Hub construction and the guild upgrades track
## (design/world/hub.md, CM-world-hub; the sinks and the
## Soulshard currency are design/systems/economy.md's; the
## per-bonus discipline is design/systems/meta-progression.md's).
##
## Owns the systems layer of Vylenheim's growth: the
## construction table and its execution, the guild upgrades
## track and its purchases, the per-character Soulshard
## balance, and the `hub` domain store the three live in.
## VISUAL growth is not here: the hub scene and its art
## consume the state this service exposes (built entries, a
## unit's stage, the unlock flags) when hub art lands; this
## service builds no stages and places no units.
##
## The settled shape the systems implement (hub.md):
## - Construction is MILESTONE-GATED: a descent milestone
##   opens a tier of what CAN be built; spending typed
##   resources builds it. Neither half works alone. Milestone
##   reads come from the progression service's own record
##   (the deepest floor; the out-levelling determination) —
##   this service invents no second descent accounting.
## - Within a tier, UPGRADE EXISTING UNITS BEFORE NEW
##   CONSTRUCTION. The build door enforces it as the doc
##   states it: a "new" entry refuses while an "upgrade"
##   entry in the same tier stands unbuilt AND buildable
##   (its own milestone met, its own prerequisite built). An
##   upgrade that cannot be built yet does not block new
##   construction behind a gate the player cannot pass —
##   the principle orders what is reachable, it does not
##   wall off what is.
## - Guild upgrades are THEIR OWN TRACK: Soulshards buy
##   guild function on their own terms. Construction does
##   not gate them, milestones do not gate them, and
##   Soulshards buy nothing else — there is no general spend
##   door, only the purchase door.
## - Everything is PER-CHARACTER: the store is a character
##   store, one character's Vylenheim and guild are their
##   own, and nothing is profile-shared (save.md).
## - Effects stay DATA (HubRecord's vocabulary). The one
##   consumer wired end-to-end is the inventory service's
##   upgrade API: an inventory_upgrade effect is applied
##   through apply_upgrade when its entry is built or bought
##   (and re-asserted when the store opens, so the applied
##   set in the inventory store and the built state here can
##   be reconciled from either side). Unlock flags are
##   recorded and read through is_unlocked() — the farming
##   area's system and the hub's screens are their readers
##   when they land. No effect is a standing bonus rule:
##   meta-progression.md decides bonuses one by one, and
##   this layer only records what each entry grants, as its
##   data says.
##
## THE SOULSHARD WALLET lives in this store — the reading
## chosen, stated plainly: economy.md settles one store per
## domain, owned by its domain's service, and the balance's
## domain IS the guild track it funds — Soulshards have
## exactly one settled use (guild upgrades, this service's
## track), awarded by enemy drops and spent here. A separate
## economy store for a single balance with a single sink
## would be a store in search of a domain. Awards arrive
## through award_soulshards(), the door run resolution and
## loot call when they land (the dungeon drops themselves
## are not wired — no dungeon space exists yet). If a
## broader economy service lands (the vendor, a gold
## wallet), the balance's home is revisited then; the doors
## are the seam either way.
##
## GOLD: construction entries carry a gold cost in their
## shape (hub.md: "spending the typed resources (and gold)"),
## reported on the build result — but no gold wallet exists
## to charge (the forge's machinery names the same seam:
## it quotes, records, and refunds amounts until the
## economy's wallet lands). Fixture entries price gold at 0;
## charging arrives with the wallet, as a cost check in
## build_check, without the record shape moving.
##
## COSTS ARE WORKED FROM THE BAG, the making service's
## reading: what a delver holds is at the hub with them, and
## no doc settles construction drawing on banked stock
## directly. The flag is the same one making flies — the two
## services read the open question the same way until a doc
## settles it.
##
## The tables shipped here are the hub_growth set's FIXTURES
## (hub.md leaves the tier list, the costs, and the guild
## upgrade list open): a camp tier and a first gated tier over
## the carried roster — the forge and the guild hall deepened
## first, per the growth principle — plus the farming area as
## the one new construction. They prove the shapes; they are
## not settled content.
##
## Every refusal is a plain-words record ({"status":
## "refused", "reason": ...}), in the sibling services'
## style: milestone not reached, prerequisite not built, the
## tier's upgrades first, resources missing, already built,
## insufficient Soulshards, an effect already in effect.

const STORE_ID := "hub"
const STORE_VERSION := 1

var _save: SaveService
var _game_data: GameDataService
var _progression: ProgressionService = null
var _inventory: InventoryService = null

var _config_ok := false
var _construction: Dictionary = {}
var _construction_order: Array[String] = []
var _guild: Dictionary = {}
var _guild_order: Array[String] = []

var _character_id := ""
var _state: Dictionary = {}
var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the save service (its
## domain store) and the game-data service (the hub_growth
## set and the gear rules its effects name). Binding loads
## and cross-checks the tables; a malformed set is recorded
## in problems() and the systems refuse work rather than
## inventing a growth model.
func bind(save: SaveService, game_data: GameDataService) -> void:
	_save = save
	_game_data = game_data
	_load_config()


## The progression service: milestone gates read its descent
## record (the deepest floor, the out-levelling
## determination). Bound by the composer; milestone reads are
## only ever taken for the character progression is open on —
## another character's descent never opens this one's tiers.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## The inventory service: construction costs are consumed
## through its material door, and inventory_upgrade effects
## are applied through its upgrade door. Required for work —
## a build or purchase with no bag to draw from or land in
## is refused, never half-done.
func bind_inventory(inventory: InventoryService) -> void:
	_inventory = inventory


## Register the hub domain store with the save service's
## registry. Called by the composer, like the core roster.
func register_store() -> bool:
	if _save == null:
		_add_problem("hub service used before bind()")
		return false
	return _save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION, default_state(), Callable(self, "_validate_store"))


static func default_state() -> Dictionary:
	return {"built": [], "guild_upgrades": [], "soulshards": 0}


func problems() -> Array[String]:
	return _problems.duplicate()


## Drain the event outbox: the events operations have emitted
## since the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


func _load_config() -> void:
	_config_ok = false
	_construction.clear()
	_construction_order.clear()
	_guild.clear()
	_guild_order.clear()
	if _game_data == null:
		_add_problem("hub service bound without game data")
		return
	var set: Dictionary = _game_data.get_set("hub_growth")
	if set.is_empty():
		_add_problem("hub growth data set is not loaded; the hub systems have no tables")
		return
	# The inventory upgrades an effect may name: the gear
	# rules set's bag steps and forge widenings — the same
	# two tables the inventory service's apply_upgrade reads.
	var rules: Dictionary = _game_data.get_set("gear_rules")
	var known_upgrades: Dictionary = {}
	for upgrade in ((rules.get("bag", {}) as Dictionary).get("upgrades", {}) as Dictionary).keys():
		known_upgrades[str(upgrade)] = true
	for upgrade in (rules.get("forge_upgrades", {}) as Dictionary).keys():
		known_upgrades[str(upgrade)] = true
	if known_upgrades.is_empty():
		_add_problem("hub growth set: the gear rules name no inventory upgrades for effects to grant")
		return
	for entry in set.get("construction", []):
		if typeof(entry) != TYPE_DICTIONARY:
			_add_problem("hub growth set: a construction entry is not a record")
			return
		var row: Dictionary = entry
		var entry_problems := HubRecord.validate_construction(row)
		if not entry_problems.is_empty():
			_add_problem("hub growth set: construction '%s': %s"
					% [str(row.get("id", "?")), entry_problems[0]])
			return
		var id := str(row["id"])
		if _construction.has(id):
			_add_problem("hub growth set: duplicate construction id '%s'" % id)
			return
		_construction[id] = row.duplicate(true)
		_construction_order.append(id)
	for entry in set.get("guild_upgrades", []):
		if typeof(entry) != TYPE_DICTIONARY:
			_add_problem("hub growth set: a guild upgrade entry is not a record")
			return
		var row: Dictionary = entry
		var entry_problems := HubRecord.validate_guild_upgrade(row)
		if not entry_problems.is_empty():
			_add_problem("hub growth set: guild upgrade '%s': %s"
					% [str(row.get("id", "?")), entry_problems[0]])
			return
		var id := str(row["id"])
		if _guild.has(id):
			_add_problem("hub growth set: duplicate guild upgrade id '%s'" % id)
			return
		_guild[id] = row.duplicate(true)
		_guild_order.append(id)
	# Cross-entry rules: a `requires` names a real entry in
	# its own table, and every inventory_upgrade effect names
	# a real inventory upgrade.
	for id in _construction_order:
		var row: Dictionary = _construction[id]
		var requires := str(row.get("requires", ""))
		if requires != "" and not _construction.has(requires):
			_add_problem("hub growth set: construction '%s' requires unknown '%s'"
					% [id, requires])
			return
		if not _check_effect_targets(row, known_upgrades, "construction '%s'" % id):
			return
	for id in _guild_order:
		var row: Dictionary = _guild[id]
		var requires := str(row.get("requires", ""))
		if requires != "" and not _guild.has(requires):
			_add_problem("hub growth set: guild upgrade '%s' requires unknown '%s'"
					% [id, requires])
			return
		if not _check_effect_targets(row, known_upgrades, "guild upgrade '%s'" % id):
			return
	if _construction.is_empty() or _guild.is_empty():
		_add_problem("hub growth set: both tables must declare entries")
		return
	_config_ok = true


func _check_effect_targets(row: Dictionary, known_upgrades: Dictionary,
		where: String) -> bool:
	for effect in row.get("effects", []):
		var row_effect: Dictionary = effect
		if str(row_effect.get("kind", "")) == HubRecord.EFFECT_INVENTORY_UPGRADE \
				and not known_upgrades.has(str(row_effect.get("upgrade", ""))):
			_add_problem("hub growth set: %s grants unknown inventory upgrade '%s'"
					% [where, str(row_effect.get("upgrade", ""))])
			return false
	return true


# --- Character lifecycle ----------------------------------------------

## Open a character's hub state: load the domain store
## through the save service's normal discipline and make it
## current, then re-assert the built state's inventory
## effects (see the header: the applied set and the built
## state reconcile from either side).
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("hub service used before bind()")
		return false
	if not _save.store_ids().has(STORE_ID):
		_add_problem("hub store is not registered with the save service")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("hub save for %s refused: %s"
				% [character_id, str(result.get("problems", []))])
		return false
	_character_id = character_id
	_state = (result["data"] as Dictionary).duplicate(true)
	_reassert_inventory_effects()
	return true


## Persist the store and close it out.
func close_character() -> bool:
	if _character_id == "":
		return true
	var ok := _persist()
	_character_id = ""
	_state = {}
	return ok


func is_open() -> bool:
	return _character_id != ""


func character_id() -> String:
	return _character_id


func _persist() -> bool:
	if _character_id == "" or _save == null:
		return false
	if not _save.save_store(STORE_ID, _state, _character_id):
		_add_problem("hub state for %s failed to persist" % _character_id)
		return false
	return true


## Re-apply the inventory_upgrade effects of everything
## built and owned, through the inventory door: apply_upgrade
## refuses a re-application quietly, so the door is safe to
## walk through on every open — the applied set in the
## inventory store ends up exactly the built state's, even
## if one store was restored without the other.
func _reassert_inventory_effects() -> void:
	if _inventory == null or not _inventory.is_open() \
			or _inventory.character_id() != _character_id:
		return
	for entry_id in _state.get("built", []):
		var row: Dictionary = _construction.get(str(entry_id), {})
		if not row.is_empty():
			_apply_inventory_effects(row)
	for entry_id in _state.get("guild_upgrades", []):
		var row: Dictionary = _guild.get(str(entry_id), {})
		if not row.is_empty():
			_apply_inventory_effects(row)


func _apply_inventory_effects(row: Dictionary) -> void:
	if _inventory == null:
		return
	for effect in row.get("effects", []):
		var row_effect: Dictionary = effect
		if str(row_effect.get("kind", "")) == HubRecord.EFFECT_INVENTORY_UPGRADE:
			_inventory.apply_upgrade(str(row_effect["upgrade"]))


# --- Table reads ---------------------------------------------------------

## The construction table's ids, in the table's own order
## (the order the tiers are stated in — buildable() and the
## ordering rule both read the table in this order).
func construction_ids() -> Array[String]:
	return _construction_order.duplicate()


## One construction entry (a copy), or {} for an unknown id.
func construction_entry(entry_id: String) -> Dictionary:
	var row: Dictionary = _construction.get(entry_id, {})
	return row.duplicate(true)


## The guild track's ids, in the table's own order.
func guild_upgrade_ids() -> Array[String]:
	return _guild_order.duplicate()


## One guild upgrade entry (a copy), or {} for an unknown id.
func guild_upgrade_entry(entry_id: String) -> Dictionary:
	var row: Dictionary = _guild.get(entry_id, {})
	return row.duplicate(true)


# --- Built state reads ---------------------------------------------------

## The built construction ids, in build order.
func built() -> Array:
	return (_state.get("built", []) as Array).duplicate()


func is_built(entry_id: String) -> bool:
	return (_state.get("built", []) as Array).has(entry_id)


## A unit's stage: how many of its entries stand built —
## its growth steps, 0 when the unit stands at its camp
## stage. (The count, not the highest tier: a tier is the
## milestone band an entry sits in, and a unit whose first
## entry sits in a deep band has still grown exactly one
## step when it is built.) This is the state the hub scene
## and its art consume to show growth — the camp's stages
## are layout states of one place (hub.md), and this number
## is which state each unit is in.
func unit_stage(unit: String) -> int:
	var stage := 0
	for entry_id in _state.get("built", []):
		var row: Dictionary = _construction.get(str(entry_id), {})
		if not row.is_empty() and str(row.get("unit", "")) == unit:
			stage += 1
	return stage


## The purchased guild upgrade ids, in purchase order.
func owned_guild_upgrades() -> Array:
	return (_state.get("guild_upgrades", []) as Array).duplicate()


func has_guild_upgrade(entry_id: String) -> bool:
	return (_state.get("guild_upgrades", []) as Array).has(entry_id)


## The unlock flags the built and purchased state grants
## (sorted): every unlock effect on a built construction
## entry or an owned guild upgrade.
func unlocks() -> Array[String]:
	var flags: Dictionary = {}
	for entry_id in _state.get("built", []):
		var row: Dictionary = _construction.get(str(entry_id), {})
		if not row.is_empty():
			_collect_unlocks(row, flags)
	for entry_id in _state.get("guild_upgrades", []):
		var row: Dictionary = _guild.get(str(entry_id), {})
		if not row.is_empty():
			_collect_unlocks(row, flags)
	var out: Array[String] = []
	for flag in flags.keys():
		out.append(str(flag))
	out.sort()
	return out


func _collect_unlocks(row: Dictionary, flags: Dictionary) -> void:
	for effect in row.get("effects", []):
		var row_effect: Dictionary = effect
		if str(row_effect.get("kind", "")) == HubRecord.EFFECT_UNLOCK:
			flags[str(row_effect["flag"])] = true


## Whether a named availability stands granted by the built
## or purchased state — the door the systems and screens
## that consume a flag read (the farming area's system is
## the doc's named example).
func is_unlocked(flag: String) -> bool:
	return unlocks().has(flag)


## The construction entries that can be built right now, in
## table order: milestone met, prerequisite built, the
## tier's ordering satisfied, not yet built. Costs are NOT
## part of buildable — a delver can see what the tier offers
## before they can pay for it; build_check() prices one
## entry whole.
func buildable() -> Array[String]:
	var out: Array[String] = []
	for entry_id in _construction_order:
		if _gate_refusal(_construction[entry_id], true).is_empty():
			out.append(entry_id)
	return out


# --- Milestones ------------------------------------------------------------

## The open character's deepest floor, read from the
## progression record — and only from it when progression is
## open on THIS character. Otherwise the entrance floor, 1:
## progression's own never-below-1 rule, so the camp tier's
## gates read honestly and deeper tiers stay shut.
func _deepest_floor() -> int:
	if _progression == null or _character_id == "" \
			or _progression.character_id() != _character_id:
		return 1
	return _progression.deepest_floor()


## Whether an entry's milestone stands met for the open
## character, through progression's own determinations.
func _milestone_met(entry: Dictionary) -> bool:
	var milestone: Dictionary = entry.get("milestone", {})
	match str(milestone.get("kind", "")):
		HubRecord.MILESTONE_DEEPEST_FLOOR:
			return _deepest_floor() >= int(milestone.get("floor", 0))
		HubRecord.MILESTONE_BIOME_OUTLEVELLED:
			if _progression == null or _character_id == "" \
					or _progression.character_id() != _character_id:
				return false
			var biome := str(milestone.get("biome", ""))
			return _progression.outlevelled_biomes(
					{biome: int(milestone.get("final_floor", 0))}).has(biome)
	return false


## The milestone in plain words, for refusal reasons and for
## the screens that will show a locked tier's terms.
func milestone_words(entry: Dictionary) -> String:
	var milestone: Dictionary = entry.get("milestone", {})
	match str(milestone.get("kind", "")):
		HubRecord.MILESTONE_DEEPEST_FLOOR:
			return "reaching floor %d" % int(milestone.get("floor", 0))
		HubRecord.MILESTONE_BIOME_OUTLEVELLED:
			return "out-levelling %s (its Gate Master fallen)" \
					% str(milestone.get("biome", ""))
	return "an unnamed milestone"


# --- Construction ------------------------------------------------------------

## Price one construction entry whole, without building:
## {"status": "buildable", ...} with the entry, its costs,
## and its gold, or the refusal record build() would return.
## The screens render a tier from this door.
func build_check(entry_id: String) -> Dictionary:
	var entry: Dictionary = _construction.get(entry_id, {})
	if entry.is_empty():
		return _refuse("build refused: unknown construction '%s'" % entry_id)
	var refusal := _gate_refusal(entry, true)
	if not refusal.is_empty():
		return _refuse(str(refusal["reason"]))
	if _inventory == null or not _inventory.is_open():
		return _refuse("build refused: the bag is not open — construction materials have nowhere to come from")
	for row in entry.get("costs", []):
		var cost: Dictionary = row
		if _inventory.material_count(str(cost["item"])) < int(cost["count"]):
			return _refuse(("build refused: '%s' needs %d %s; the bag "
					+ "holds %d") % [entry_id, int(cost["count"]),
						str(cost["item"]),
						_inventory.material_count(str(cost["item"]))])
	return {"status": "buildable", "construction": entry_id,
		"unit": str(entry["unit"]), "tier": int(entry["tier"]),
		"costs": (entry["costs"] as Array).duplicate(true),
		"gold": int(entry["gold"]),
		"effects": (entry["effects"] as Array).duplicate(true)}


## Build one construction entry: every gate is checked
## before anything is consumed (build_check), the typed
## resources leave through the inventory's material door,
## the effects land, and the built state is recorded.
## Returns {"status": "built", ...} or a refusal record.
func build(entry_id: String) -> Dictionary:
	var check := build_check(entry_id)
	if str(check.get("status", "")) != "buildable":
		return check
	var entry: Dictionary = _construction[entry_id]
	for row in entry["costs"]:
		var cost: Dictionary = row
		_inventory.consume_material(str(cost["item"]), int(cost["count"]))
	_apply_inventory_effects(entry)
	(_state["built"] as Array).append(entry_id)
	_persist()
	var event := {"event": HubRecord.EVENT_CONSTRUCTION_BUILT,
		"construction": entry_id, "unit": str(entry["unit"]),
		"tier": int(entry["tier"]),
		"effects": (entry["effects"] as Array).duplicate(true)}
	_emit(event)
	return {"status": "built", "construction": entry_id,
		"unit": str(entry["unit"]), "tier": int(entry["tier"]),
		"costs": (entry["costs"] as Array).duplicate(true),
		"gold": int(entry["gold"]),
		"effects": (entry["effects"] as Array).duplicate(true)}


## The gates that stand before an entry's costs: {"reason":
## ...} for the first gate that refuses, or {} when they all
## pass. This is a PROBE — buildable() and the screens read
## it, so it records nothing; the doors (build_check, build)
## record the refusal they return. `with_order` applies the
## tier's upgrade-before-new rule; the rule's own probe of
## the tier's upgrades runs without it, so the rule never
## recurses into itself.
func _gate_refusal(entry: Dictionary, with_order: bool) -> Dictionary:
	var entry_id := str(entry.get("id", ""))
	if not is_open() or not _config_ok:
		return {"reason": "build refused: the hub systems are not open and configured"}
	if is_built(entry_id):
		return {"reason": "build refused: '%s' is already built" % entry_id}
	if not _milestone_met(entry):
		return {"reason": ("build refused: '%s' opens on %s; this delver "
				+ "has not reached it") % [entry_id, milestone_words(entry)]}
	var requires := str(entry.get("requires", ""))
	if requires != "" and not is_built(requires):
		return {"reason": ("build refused: '%s' comes after '%s', which "
				+ "is not built yet") % [entry_id, requires]}
	if with_order and str(entry.get("kind", "")) == HubRecord.KIND_NEW:
		for other_id in _construction_order:
			if other_id == entry_id:
				continue
			var other: Dictionary = _construction[other_id]
			if int(other.get("tier", 0)) != int(entry.get("tier", 0)):
				continue
			if str(other.get("kind", "")) != HubRecord.KIND_UPGRADE:
				continue
			if is_built(other_id):
				continue
			if _gate_refusal(other, false).is_empty():
				return {"reason": ("build refused: within a tier, existing "
						+ "units are upgraded before new construction — "
						+ "'%s' can be built first") % other_id}
	return {}


# --- Soulshards --------------------------------------------------------------

## The character's Soulshard balance.
func soulshard_balance() -> int:
	return int(_state.get("soulshards", 0))


## Award Soulshards: the door enemy drops, run resolution,
## and loot call when they land (economy.md: Soulshards are
## enemy-dropped; the drops themselves wire when a dungeon
## space exists to drop them). Returns {"status": "awarded",
## ...} with the new balance, or a refusal record.
func award_soulshards(amount: int, source: String = "") -> Dictionary:
	if not is_open():
		return _refuse("award refused: the hub systems are not open on a character")
	if amount < 1:
		return _refuse("award refused: a Soulshard award must be at least 1")
	_state["soulshards"] = soulshard_balance() + amount
	_persist()
	_emit({"event": HubRecord.EVENT_SOULSHARDS_AWARDED,
		"amount": amount, "balance": soulshard_balance(), "source": source})
	return {"status": "awarded", "amount": amount,
		"balance": soulshard_balance()}


# --- Guild upgrades ------------------------------------------------------------

## Price one guild upgrade whole, without buying:
## {"status": "purchasable", ...} or the refusal record
## purchase_guild_upgrade() would return.
func purchase_check(entry_id: String) -> Dictionary:
	var entry: Dictionary = _guild.get(entry_id, {})
	if entry.is_empty():
		return _refuse("purchase refused: unknown guild upgrade '%s'" % entry_id)
	if not is_open() or not _config_ok:
		return _refuse("purchase refused: the hub systems are not open and configured")
	if has_guild_upgrade(entry_id):
		return _refuse("purchase refused: '%s' is already the guild's" % entry_id)
	var requires := str(entry.get("requires", ""))
	if requires != "" and not has_guild_upgrade(requires):
		return _refuse(("purchase refused: '%s' comes after '%s', which "
				+ "the guild does not have yet") % [entry_id, requires])
	if soulshard_balance() < int(entry["soulshard_cost"]):
		return _refuse(("purchase refused: '%s' costs %d Soulshards; "
				+ "this delver holds %d") % [entry_id,
					int(entry["soulshard_cost"]), soulshard_balance()])
	if _inventory == null or not _inventory.is_open():
		return _refuse("purchase refused: the bag is not open — the guild's purchases have nowhere to land")
	# A guild upgrade's whole content is its effect: one
	# already in effect through another door buys nothing,
	# and refuses before a single shard moves. (Construction
	# is the contrast — the building itself is the content,
	# so an already-applied effect does not refuse a build.)
	for effect in entry.get("effects", []):
		var row: Dictionary = effect
		if str(row.get("kind", "")) == HubRecord.EFFECT_INVENTORY_UPGRADE \
				and (_inventory.upgrades() as Array).has(str(row["upgrade"])):
			return _refuse(("purchase refused: '%s' grants '%s', "
					+ "which already stands applied — the purchase "
					+ "would buy nothing") % [entry_id, str(row["upgrade"])])
	return {"status": "purchasable", "guild_upgrade": entry_id,
		"soulshard_cost": int(entry["soulshard_cost"]),
		"balance": soulshard_balance(),
		"effects": (entry["effects"] as Array).duplicate(true)}


## Buy one guild upgrade with Soulshards: the track's one
## spend door (Soulshards buy guild upgrades and nothing
## else — economy.md). Every check runs before a shard
## moves (purchase_check); the price leaves the balance,
## the effects land, and the purchase is recorded. Returns
## {"status": "purchased", ...} or a refusal record.
func purchase_guild_upgrade(entry_id: String) -> Dictionary:
	var check := purchase_check(entry_id)
	if str(check.get("status", "")) != "purchasable":
		return check
	var entry: Dictionary = _guild[entry_id]
	_state["soulshards"] = soulshard_balance() - int(entry["soulshard_cost"])
	(_state["guild_upgrades"] as Array).append(entry_id)
	_apply_inventory_effects(entry)
	_persist()
	var event := {"event": HubRecord.EVENT_GUILD_UPGRADE_PURCHASED,
		"guild_upgrade": entry_id,
		"soulshard_cost": int(entry["soulshard_cost"]),
		"balance": soulshard_balance(),
		"effects": (entry["effects"] as Array).duplicate(true)}
	_emit(event)
	return {"status": "purchased", "guild_upgrade": entry_id,
		"soulshard_cost": int(entry["soulshard_cost"]),
		"balance": soulshard_balance(),
		"effects": (entry["effects"] as Array).duplicate(true)}


func _emit(event: Dictionary) -> void:
	_events.append(event)


func _refuse(reason: String) -> Dictionary:
	_add_problem(reason)
	return {"status": "refused", "reason": reason}


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("HubService: " + problem)


# --- Store validation -----------------------------------------------------

## The store validator (the runtime mirror of the record
## shapes): the built and purchased lists are unique kebab
## ids (entries name hub_growth records by shape — a record
## the current table no longer declares is preserved data,
## per save.md, and the reads above simply find no entry for
## it), and the Soulshard balance is a non-negative count.
func _validate_store(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key in ["built", "guild_upgrades"]:
		if typeof(data.get(key)) != TYPE_ARRAY:
			problems.append("hub.%s must be a list of entry ids" % key)
			continue
		var seen: Dictionary = {}
		for entry in data[key]:
			if typeof(entry) != TYPE_STRING or not GearRecord.is_id(str(entry)):
				problems.append("hub.%s holds an entry that is not an id" % key)
			elif seen.has(str(entry)):
				problems.append("hub.%s names '%s' twice" % [key, str(entry)])
			seen[str(entry)] = true
	if not GearRecord.is_int_value(data.get("soulshards")) \
			or int(data.get("soulshards", 0)) < 0:
		problems.append("hub.soulshards must be a non-negative integer")
	return problems

extends Object

const U := preload("res://scripts/debug/playtest_ai/ai_util.gd")
const G := preload("res://scripts/debug/playtest_goals.gd")
const L := preload("res://scripts/debug/playtest_log.gd")
const A := preload("res://scripts/debug/playtest_ai/ai_act.gd")
const CLOSE := 2.4
const NEAR := 22.0
const GATHER := 9.0

const Misc := preload("res://scripts/debug/playtest_ai/ai_misc.gd")
const Policy := preload("res://scripts/debug/playtest_ai/ai_policy.gd")

static func _sip(pt: PlayHost, p: Node, delta: float) -> void:
	var wait: float = U._meta_f(pt, "food_wait", 0.0)
	if wait > 0.0:
		pt.set_meta("food_wait", maxf(0.0, wait - delta))
	if p.get("hp") == null or App.prog == null:
		return
	var ratio: float = float(p.hp) / maxf(1.0, float(p.max_hp))
	if ratio <= 0.0:
		return
	var slots_v: Variant = App.prog.get("slots")
	if not (slots_v is Dictionary):
		return
	if _sip_potion(pt, slots_v, ratio):
		return
	_sip_food(pt, slots_v, ratio)

static func _sip_potion(pt: PlayHost, slots: Dictionary, ratio: float) -> bool:
	var line: float = 0.2
	if App.bal != null:
		line = float(App.bal.near_death_hp)
	if ratio <= line and float(App.prog.potion_cd) <= 0.0:
		var pot_v: Variant = slots.get("potion", {})
		if pot_v is Dictionary:
			var pot: Dictionary = pot_v
			var charges: int = int(pot.get("charges", pot.get("stack", 0)))
			if charges > 0:
				pt.potion = true
				pt.just["potion"] = true
				return true
	return false

static func _sip_food(pt: PlayHost, slots: Dictionary, ratio: float) -> void:
	if ratio < 0.55 and float(App.prog.food_t) <= 0.0 and U._meta_f(pt, "food_wait", 0.0) <= 0.0:
		var food_v: Variant = slots.get("food", {})
		if food_v is Dictionary:
			var food: Dictionary = food_v
			if int(food.get("stack", 0)) > 0:
				pt.just["food"] = true
				pt.set_meta("food_wait", 2.0)

static func think(pt: PlayHost, p: Node, delta: float) -> void:
	U.tick_motion(pt, p, delta)
	pt.set_meta("flee_t", maxf(0.0, U._meta_f(pt, "flee_t", 0.0) - delta))
	_sip(pt, p, delta)
	if _think_head(pt, p, delta):
		return
	if _think_tail(pt, p, delta):
		return
	_wander(pt, p, delta)

static func _think_head(pt: PlayHost, p: Node, delta: float) -> bool:
	if _think_threat(pt, p):
		return true
	if _think_gathering(pt, p):
		return true
	_think_unstick(pt, p)
	if _think_hold(pt, p, delta):
		return true
	return Policy.steer(pt, p, delta)

static func _think_tail(pt: PlayHost, p: Node, delta: float) -> bool:
	if str(pt.slot) == "campaign" and Misc.campaign_depth(pt, p, delta):
		return true
	if _think_hunt(pt, p):
		return true
	if _think_clerk(pt, p):
		return true
	if _think_extract_stairs(pt, p):
		return true
	if _think_pickup(pt, p):
		return true
	if _think_local(pt, p):
		return true
	if _think_crystal_flee(pt, p):
		return true
	return Misc.campaign_depth(pt, p, delta)

static func _think_threat(pt: PlayHost, p: Node) -> bool:
	var foe: Node = G.nearest_foe(pt, p)
	U.note_threat(pt, p, foe)
	if foe and is_instance_valid(foe):
		if str(pt.slot) != "campaign" or Misc.must_swing(pt, p, foe):
			Misc._engage(pt, p, foe, "threat")
			return true
	return false

static func _think_gathering(pt: PlayHost, p: Node) -> bool:
	var gathering: Variant = p.get("gathering")
	if gathering != null and is_instance_valid(gathering):
		L.decide(pt, p, "gathering", "busy", L.target(gathering))
		pt.path.clear()
		pt.path_goal = null
		pt.move = Vector2.ZERO
		pt.aim = pt._xz_to(p, gathering)
		return true
	return false

static func _think_unstick(pt: PlayHost, p: Node) -> void:
	if U.should_unstick(pt, p):
		U.do_unstick(pt)

static func _think_hold(pt: PlayHost, p: Node, delta: float) -> bool:
	var hold: Node = U._locked(pt, delta)
	if hold == null or not is_instance_valid(hold):
		return false
	if _vet_lock(pt, p, hold):
		return true
	if not pt.has_meta("lock_n"):
		return false
	return _use_hold(pt, p, hold)

static func _vet_lock(pt: PlayHost, p: Node, hold: Node) -> bool:
	if U.is_foe_lock(hold):
		return _vet_lock_foe(pt, p, hold)
	if Misc._mail_if_close(pt, p, hold):
		return true
	if (str(hold.get("kind")) == "extract_gate" or str(hold.get("kind")).find("clerk") >= 0) and not Misc._wants_clerk(pt, hold):
		Misc._done_with_clerk(pt, hold)
		return false
	if Misc._is_junk(pt, hold) or not U.can_use(pt, hold):
		Misc._clear_lock(pt)
		return false
	if U.is_loot_kind(str(hold.get("kind"))) and pt._dist(p, hold) > GATHER + 2.0:
		Misc._clear_lock(pt)
		return false
	return false

static func _vet_lock_foe(pt: PlayHost, p: Node, hold: Node) -> bool:
	if pt._alive_enemy(hold) and (str(pt.slot) != "campaign" or Misc.must_swing(pt, p, hold)):
		Misc._engage(pt, p, hold, "hold_foe")
		return true
	Misc._clear_lock(pt)
	return false

static func _use_hold(pt: PlayHost, p: Node, hold: Node) -> bool:
	if U.spinning(pt) and U.is_loot_kind(str(hold.get("kind"))):
		U._ban(pt, hold)
		Misc._clear_lock(pt)
		return false
	L.decide(pt, p, "hold", "lock", L.target(hold))
	Misc.use_prop(pt, p, hold)
	Misc._mail_if_close(pt, p, hold)
	return true

static func _think_hunt(pt: PlayHost, p: Node) -> bool:
	var hunt: Node = pt._nearest_hunt(p)
	if hunt and is_instance_valid(hunt) and pt._dist(p, hunt) <= NEAR:
		U.note_threat(pt, p, hunt)
		U._lock(pt, hunt, 2.2)
		L.decide(pt, p, "hunt", "hunt", L.target(hunt))
		if pt._is_boss(hunt):
			A.approach_boss(pt, p, hunt)
		else:
			if U.spinning(pt):
				pt.path.clear()
				pt.move = pt._any_open(p)
			else:
				pt._follow_goal(p, hunt)
			pt.aim = pt._xz_to(p, hunt)
		return true
	return false

static func _think_clerk(pt: PlayHost, p: Node) -> bool:
	var clerk: Node = pt._best_clerk(p)
	if clerk and is_instance_valid(clerk) and Misc._wants_clerk(pt, clerk):
		if Misc._mail_if_close(pt, p, clerk):
			return true
		U._lock(pt, clerk, 4.0)
		L.decide(pt, p, "clerk", "cargo_near", L.target(clerk))
		Misc.use_prop(pt, p, clerk)
		Misc._mail_if_close(pt, p, clerk)
		return true
	return false

static func _think_extract_stairs(pt: PlayHost, p: Node) -> bool:
	if not U.really_extracted():
		return false
	var stairs: Node = pt._reachable_kind(p, "stairs")
	if stairs and is_instance_valid(stairs) and not U._banned(pt, stairs):
		U._lock(pt, stairs, 4.0)
		L.decide(pt, p, "extract_stairs", "extracted", L.target(stairs))
		Misc.use_prop(pt, p, stairs)
		return true
	return false

static func _think_pickup(pt: PlayHost, p: Node) -> bool:
	if _think_chest(pt, p):
		return true
	return _think_gather(pt, p)

static func _think_chest(pt: PlayHost, p: Node) -> bool:
	var chest: Node = pt._best_chest(p)
	if chest and is_instance_valid(chest) and U.can_use(pt, chest) and not Misc._is_junk(pt, chest) and pt._dist(p, chest) <= GATHER:
		U._lock(pt, chest, 4.0)
		L.decide(pt, p, "gather", "chest", L.target(chest))
		Misc.use_prop(pt, p, chest)
		return true
	return false

static func _think_gather(pt: PlayHost, p: Node) -> bool:
	var node: Node = pt._best_gather(p)
	if node and is_instance_valid(node) and U.can_use(pt, node) and not Misc._is_junk(pt, node) and pt._dist(p, node) <= GATHER:
		U._lock(pt, node, 6.0)
		L.decide(pt, p, "gather", "path_prop", L.target(node))
		Misc.use_prop(pt, p, node)
		return true
	return false

static func _think_local(pt: PlayHost, p: Node) -> bool:
	var local: Node = Misc._usable_local(pt, p, GATHER)
	if local == null:
		return false
	var lk: String = str(local.get("kind"))
	if lk == "mine" or lk == "wood" or U.is_loot_kind(lk) or lk.find("chest") >= 0:
		U._lock(pt, local, 6.0)
		L.decide(pt, p, "gather", "local_prop", L.target(local))
		Misc.use_prop(pt, p, local)
		return true
	if _think_local_clerk(pt, p, local):
		return true
	return _think_local_door(pt, p, local, lk)

static func _think_local_clerk(pt: PlayHost, p: Node, local: Node) -> bool:
	if not Misc._wants_clerk(pt, local):
		return false
	if Misc._mail_if_close(pt, p, local):
		return true
	U._lock(pt, local, 4.0)
	L.decide(pt, p, "clerk", "cargo_local", L.target(local))
	Misc.use_prop(pt, p, local)
	return true

static func _think_local_door(pt: PlayHost, p: Node, local: Node, lk: String) -> bool:
	var stairs_locked: bool = lk.find("stairs") >= 0 and bool(local.get("locked"))
	if str(pt.slot) != "campaign" and not stairs_locked and (lk.find("door") >= 0 or lk.find("stairs") >= 0):
		U._lock(pt, local, 2.5)
		L.decide(pt, p, "door", "local_exit", L.target(local))
		Misc.use_prop(pt, p, local)
		return true
	return false

static func _think_crystal_flee(pt: PlayHost, p: Node) -> bool:
	var fleeing: bool = U._meta_f(pt, "flee_t", 0.0) > 0.0
	if fleeing:
		return false
	var crystal: Node = G.closest_kind(pt, p, "crystal", 2.6)
	if crystal:
		Misc._leave_crystal(pt, p, crystal)
		return true
	if pt.has_meta("flee_c"):
		pt.remove_meta("flee_c")
	return false

static func _wander(pt: PlayHost, p: Node, delta: float) -> void:
	var why: String = "explore"
	if U.really_extracted():
		why = "no_stairs"
	L.decide(pt, p, "wander", why)
	U.wander(pt, p, delta)

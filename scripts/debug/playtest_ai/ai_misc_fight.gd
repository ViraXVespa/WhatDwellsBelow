extends Object

## Split from ai_misc.gd: must_swing, _see_reach, _engage....

const A := preload("res://scripts/debug/playtest_ai/ai_act.gd")
const Human := preload("res://scripts/debug/playtest_ai/ai_human.gd")
const L := preload("res://scripts/debug/playtest_log.gd")
const U := preload("res://scripts/debug/playtest_ai/ai_util.gd")
const G := preload("res://scripts/debug/playtest_goals.gd")

static func must_swing(pt: PlayHost, p: Node, foe: Node) -> bool:
	if foe == null or not is_instance_valid(foe):
		return false
	var dist: float = pt._dist(p, foe)
	if pt._is_boss(foe):
		return dist <= maxf(pt._weapon_range() + 1.2, _see_reach())
	return dist <= pt._weapon_range() + 1.2

static func _see_reach() -> float:
	return float(App.bal.fog_radius) + 1.0

static func _engage(pt: PlayHost, p: Node, foe: Node, why: String) -> void:
	U.stop_gather(p)
	U.note_threat(pt, p, foe)
	_clear_lock(pt)
	L.decide(pt, p, "fight", why, L.target(foe))
	var d: float = pt._dist(p, foe)
	if Human.reacting(pt, foe, d):
		pt.attack = false
		pt.aim = pt._xz_to(p, foe)
		return
	if pt._is_boss(foe):
		A.approach_boss(pt, p, foe)
	else:
		A.fight(pt, p, foe)
	Human.dodge(pt, p, foe, d)
	Human.blur_aim(pt, d)

static func _leave_crystal(pt: PlayHost, p: Node, crystal: Node) -> void:
	var _fac = load("res://scripts/debug/playtest_ai.gd")
	pt.set_meta("flee_c", true)
	pt.set_meta("flee_t", 6.0)
	pt.set_meta("wander_hold", 2.4)
	_fac._mark_pad(pt, crystal, 10)
	var flee_c: Vector2 = G.away_open(pt, p, crystal)
	if flee_c == Vector2.ZERO:
		flee_c = pt._any_open(p)
	L.decide(pt, p, "wander", "leave_crystal")
	pt.path.clear()
	pt.path_goal = null
	pt.move = flee_c
	pt.wander_dir = flee_c
	pt.aim = flee_c

static func _done_with_clerk(pt: PlayHost, n: Node) -> void:
	var _fac = load("res://scripts/debug/playtest_ai.gd")
	if n == null or not is_instance_valid(n):
		return
	U._ban(pt, n)
	_fac._mark_pad(pt, n, 2)
	_clear_lock(pt)
	pt.path.clear()
	pt.path_goal = null

static func _clear_lock(pt: PlayHost) -> void:
	if pt.has_meta("lock_n"):
		pt.remove_meta("lock_n")
	pt.set_meta("lock_t", 0.0)

static func _mail_if_close(pt: PlayHost, p: Node, clerk: Node) -> bool:
	if clerk == null or not is_instance_valid(clerk) or not _wants_clerk(pt, clerk):
		return false
	if pt._dist(p, clerk) > 1.6:
		return false
	G.mail_at(pt, clerk)
	_done_with_clerk(pt, clerk)
	L.decide(pt, p, "clerk", "mailed", L.target(clerk))
	pt.move = Vector2.ZERO
	pt.interact = true
	pt.just["interact"] = true
	return true

static func _wants_clerk(pt: PlayHost, n: Node) -> bool:
	if n == null or not is_instance_valid(n) or U._banned(pt, n):
		return false
	if (n.get("used") == true):
		return false
	var k: String = str(n.get("kind"))
	if not _clerk_kind(k):
		return false
	if k.find("gather") >= 0:
		return int(pt._gather_cargo()) > 0
	return int(App.gold) > 0 or int(pt._gather_cargo()) > 0 or int(pt._misc_cargo()) > 0

static func _clerk_kind(k: String) -> bool:
	return k == "extract_gate" or k.find("clerk") >= 0 or k == "patty" or k == "receptionist"

static func _tight(pt: PlayHost, p: Node, delta: float) -> bool:
	var here: Vector2i = pt._cell_of_node(p)
	var ax: int = here.x
	var ay: int = here.y
	if pt.has_meta("campaign_ax"):
		ax = int(pt.get_meta("campaign_ax"))
		ay = int(pt.get_meta("campaign_ay"))
	if absi(here.x - ax) + absi(here.y - ay) > 2:
		pt.set_meta("campaign_ax", here.x)
		pt.set_meta("campaign_ay", here.y)
		pt.set_meta("campaign_hold", 0.0)
		return false
	var hold: float = U._meta_f(pt, "campaign_hold", 0.0) + delta
	pt.set_meta("campaign_hold", hold)
	return hold > 2.0

static func _slip_side(pt: PlayHost, p: Node, goal: Node) -> Vector2:
	var to_goal: Vector2 = pt._xz_to(p, goal)
	var side: Vector2 = Vector2(-to_goal.y, to_goal.x)
	if side.length_squared() < 0.0001:
		return pt._any_open(p)
	side = side.normalized()
	if not pt._dir_open(p, side):
		side = -side
	if not pt._dir_open(p, side):
		if to_goal.length_squared() > 0.0001:
			return -to_goal.normalized()
		return pt._any_open(p)
	return side

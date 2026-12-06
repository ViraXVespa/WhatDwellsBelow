extends Object

const Pick := preload("res://scripts/debug/playtest_goals/pick.gd")

static func _near_prop(pt: PlayHost, p: Node, lim: float) -> Node:
	return Pick.nearest(pt, p, "interact", lim, func(n: Node) -> bool: return _prop_ok(pt, n))

static func _prop_ok(pt: PlayHost, n: Node) -> bool:
	var util: GDScript = load("res://scripts/debug/playtest_ai/ai_util.gd")
	if util._banned(pt, n):
		return false
	var k: String = str(n.get("kind"))
	if k.find("crystal") >= 0 or k == "vendor" or k == "shop":
		return false
	if n.get("used") == true:
		return false
	return not ((k == "mine" or k == "wood") and not util.tool_ok(n))

static func tick_motion(pt: PlayHost, p: Node, delta: float) -> void:
	var pos: Vector3 = (p as Node3D).global_position
	if pt.last_pos.distance_to(pos) > 0.08:
		pt.moved = true
		pt.stuck_t = 0.0
	else:
		pt.stuck_t += delta
	pt.last_pos = pos
	var here: Vector2i = pt._cell_of_node(p)
	var prev_c: Vector2i = Vector2i(-999, -999)
	if pt.has_meta("stuck_cell"):
		prev_c = pt.get_meta("stuck_cell")
	if here == prev_c:
		pt.set_meta("cell_t", load("res://scripts/debug/playtest_ai/ai_util.gd")._meta_f(pt, "cell_t", 0.0) + delta)
	else:
		pt.set_meta("stuck_cell", here)
		pt.set_meta("cell_t", 0.0)
		load("res://scripts/debug/playtest_ai/ai_util.gd")._trail(pt, here)
		load("res://scripts/debug/playtest_ai/ai_util.gd")._mark(pt, here)
	pt.set_meta("wander_hold", maxf(0.0, load("res://scripts/debug/playtest_ai/ai_util.gd")._meta_f(pt, "wander_hold", 0.0) - delta))
	pt.set_meta("dash_cd", maxf(0.0, load("res://scripts/debug/playtest_ai/ai_util.gd")._meta_f(pt, "dash_cd", 0.0) - delta))

static func do_unstick(pt: PlayHost) -> void:
	if pt.get("perf") is Dictionary:
		pt.perf["unstick_n"] = int(pt.perf.get("unstick_n", 0)) + 1
		pt.perf["stuck_max"] = maxf(float(pt.perf.get("stuck_max", 0.0)), pt.stuck_t)
	load("res://scripts/debug/playtest_ai/ai_util.gd")._ban(pt, load("res://scripts/debug/playtest_ai/ai_util.gd")._meta_n(pt, "lock_n"))
	if pt.path_goal:
		load("res://scripts/debug/playtest_ai/ai_util.gd")._ban(pt, pt.path_goal)
	if pt.has_meta("lock_n"):
		pt.remove_meta("lock_n")
	pt.set_meta("lock_t", 0.0)
	pt.set_meta("cell_t", 0.0)
	pt.set_meta("wander_hold", 0.0)
	if pt.has_meta("wander_cell"):
		pt.remove_meta("wander_cell")
	pt.path.clear()
	pt.path_goal = null
	pt.stuck_t = 0.0
	load("res://scripts/debug/playtest_ai/ai_util.gd").want_dash(pt)

static func _pick_front(pt: PlayHost, here: Vector2i, last: Vector2) -> Vector2i:
	var mem: Dictionary = {"seen": load("res://scripts/debug/playtest_ai/ai_util.gd")._seen(pt), "recent": load("res://scripts/debug/playtest_ai/ai_util.gd")._recent(pt)}
	var best: Vector2i = here
	var best_s: float = -9999.0
	for dy: int in range(-7, 8):
		for dx: int in range(-7, 8):
			if dx == 0 and dy == 0:
				continue
			var c: Vector2i = here + Vector2i(dx, dy)
			var s: float = _front_score(pt, here, c, mem, last)
			if s > best_s:
				best_s = s
				best = c
	return best

static func _front_score(pt: PlayHost, here: Vector2i, c: Vector2i, mem: Dictionary, last: Vector2) -> float:
	var seen: Dictionary = mem["seen"]
	var recent: Array = mem["recent"]
	var dx: int = c.x - here.x
	var dy: int = c.y - here.y
	if not pt._steer_floor(c):
		return -9999.0
	var md: int = absi(dx) + absi(dy)
	if md < 3:
		return -9999.0
	var visits: int = int(seen.get(c, 0))
	if recent.has(c):
		return -9999.0
	var open_n: int = load("res://scripts/debug/playtest_ai/ai_util.gd")._openness(pt, c)
	if open_n <= 1:
		return -9999.0
	var s: float = float(open_n) * 5.0 - float(visits) * 6.0 + float(md) * 0.35
	if visits == 0:
		s += 16.0
	if last != Vector2.ZERO:
		var v: Vector2 = Vector2(float(dx), float(dy))
		s += v.normalized().dot(last) * 4.0
	return s

static func wander(pt: PlayHost, p: Node, _delta: float = 0.0) -> void:
	var here: Vector2i = pt._cell_of_node(p)
	load("res://scripts/debug/playtest_ai/ai_util.gd")._mark(pt, here)
	load("res://scripts/debug/playtest_ai/ai_util.gd")._trail(pt, here)
	var last: Vector2 = pt.wander_dir if pt.get("wander_dir") != null else Vector2.ZERO
	var dest: Vector2i = _wander_dest(pt, here, last)
	var pos: Vector3 = (p as Node3D).global_position
	var tgt: Vector2 = Vector2(float(dest.x) + 0.5, float(dest.y) + 0.5)
	var heading: Vector2 = Vector2(tgt.x - pos.x, tgt.y - pos.z)
	if heading.length() < 0.12:
		pt.remove_meta("wander_cell")
		heading = last if last != Vector2.ZERO else pt._any_open(p)
	heading = heading.normalized()
	var desired: Vector2 = _wander_desired(pt, p, heading)
	pt.wander_dir = heading
	pt.aim = heading
	pt.move = pt._steer(p, desired)
	pt.path.clear()
	pt.path_goal = null

static func _wander_dest(pt: PlayHost, here: Vector2i, last: Vector2) -> Vector2i:
	var dest: Vector2i = here
	if pt.has_meta("wander_cell"):
		dest = pt.get_meta("wander_cell")
	var need: bool = load("res://scripts/debug/playtest_ai/ai_util.gd").spinning(pt) or load("res://scripts/debug/playtest_ai/ai_util.gd")._meta_f(pt, "wander_hold", 0.0) <= 0.0
	if dest == here or absi(dest.x - here.x) + absi(dest.y - here.y) <= 1:
		need = true
	if need:
		dest = _pick_front(pt, here, last)
		pt.set_meta("wander_cell", dest)
		pt.set_meta("wander_hold", 2.8)
	return dest

static func _wander_desired(pt: PlayHost, p: Node, heading: Vector2) -> Vector2:
	var pos: Vector3 = (p as Node3D).global_position
	var drift: float = sin(pos.x * 1.7 + pos.z * 1.1) * 0.18
	var perp: Vector2 = Vector2(-heading.y, heading.x)
	var desired: Vector2 = (heading + perp * drift).normalized()
	if not pt._dir_open(p, desired):
		desired = heading
	if not pt._dir_open(p, desired):
		desired = pt._any_open(p)
	return desired

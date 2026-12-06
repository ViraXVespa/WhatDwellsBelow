extends Object

const U := preload("res://scripts/debug/playtest_ai/ai_util.gd")
const G := preload("res://scripts/debug/playtest_goals.gd")
const L := preload("res://scripts/debug/playtest_log.gd")
const A := preload("res://scripts/debug/playtest_ai/ai_act.gd")
const GATHER := 9.0
const HAUL := 8
const Human := preload("res://scripts/debug/playtest_ai/ai_human.gd")
const PathU := preload("res://scripts/debug/playtest_path/path_util.gd")
const Step := preload("res://scripts/debug/playtest_path/path_step.gd")
const Net := preload("res://scripts/world/crystal/net.gd")

const Crystal := preload("res://scripts/debug/playtest_ai/ai_misc_crystal.gd")
const Prop := preload("res://scripts/debug/playtest_ai/ai_misc_prop.gd")
const Fight := preload("res://scripts/debug/playtest_ai/ai_misc_fight.gd")
static func must_swing(pt: PlayHost, p: Node, foe: Node) -> bool:
	return Fight.must_swing(pt, p, foe)

static func press_at(reach: float) -> float:
	return Prop.press_at(reach)

static func use_prop(pt: PlayHost, p: Node, dest: Node, reach: float = 1.18) -> void:
	Prop.use_prop(pt, p, dest, reach)

static func _wants_clerk(pt: PlayHost, n: Node) -> bool:
	return Fight._wants_clerk(pt, n)

static func _is_junk(pt: PlayHost, n: Node) -> bool:
	return Prop._is_junk(pt, n)

static func _usable_local(pt: PlayHost, p: Node, lim: float) -> Node:
	return Prop._usable_local(pt, p, lim)

static func _mail_if_close(pt: PlayHost, p: Node, clerk: Node) -> bool:
	return Fight._mail_if_close(pt, p, clerk)

static func _leave_crystal(pt: PlayHost, p: Node, crystal: Node) -> void:
	Fight._leave_crystal(pt, p, crystal)

static func _engage(pt: PlayHost, p: Node, foe: Node, why: String) -> void:
	Fight._engage(pt, p, foe, why)

static func _done_with_clerk(pt: PlayHost, n: Node) -> void:
	Fight._done_with_clerk(pt, n)

static func _clear_lock(pt: PlayHost) -> void:
	Fight._clear_lock(pt)

static func campaign_depth(pt: PlayHost, p: Node, delta: float) -> bool:
	if str(pt.slot) != "campaign":
		return false
	if p != null:
		var walked: Vector2i = pt._cell_of_node(p)
		U._mark(pt, walked)
		U._trail(pt, walked)
	if _campaign_stairs(pt, p):
		return true
	if _campaign_boss_near(pt, p):
		return true
	if _bind_here(pt, p):
		return true
	if _haul(pt, p):
		return true
	if _gather_near(pt, p):
		return true
	var door: Node = _known_guardian(pt, p)
	if door != null and _campaign_door(pt, p, door):
		return true
	return _explore(pt, p, delta)

static func _campaign_stairs(pt: PlayHost, p: Node) -> bool:
	if not App.boss_dead:
		return false
	var stairs_ready: Node = _floor_stairs(pt)
	if stairs_ready != null and not bool(stairs_ready.get("locked")) and not U._banned(pt, stairs_ready):
		U._lock(pt, stairs_ready, 4.0)
		L.decide(pt, p, "extract_stairs", "campaign_stairs", L.target(stairs_ready))
		use_prop(pt, p, stairs_ready)
		return true
	return false

static func _campaign_boss_near(pt: PlayHost, p: Node) -> bool:
	var boss_near: Node = _living_boss(pt, p)
	if boss_near != null and pt._dist(p, boss_near) <= Fight._see_reach():
		pt.set_meta("campaign_slip", 0.0)
		L.decide(pt, p, "hunt", "campaign_boss", L.target(boss_near))
		A.approach_boss(pt, p, boss_near)
		return true
	return false

static func _campaign_door(pt: PlayHost, p: Node, door: Node) -> bool:
	var aim_cell: Vector2i = pt._cell_of_node(door)
	if Crystal._crystal_here(pt, p, aim_cell):
		return true
	if Crystal._crystal_detour(pt, p, aim_cell):
		return true
	if bool(door.get("open")):
		return _campaign_open_door(pt, p, door)
	pt.set_meta("campaign_slip", 0.0)
	L.decide(pt, p, "hunt", "campaign_door", L.target(door))
	use_prop(pt, p, door, 1.85)
	return true

static func _campaign_open_door(pt: PlayHost, p: Node, door: Node) -> bool:
	var boss_live: Node = _living_boss(pt, p)
	var at_open: bool = pt._dist(p, door) <= 2.2
	if boss_live != null and (pt._dist(p, boss_live) <= A.SEE or at_open):
		L.decide(pt, p, "hunt", "campaign_boss", L.target(boss_live))
		if pt._dist(p, boss_live) > A.SEE:
			pt._follow_goal(p, boss_live)
			pt.aim = pt._xz_to(p, boss_live)
		else:
			A.approach_boss(pt, p, boss_live)
		return true
	if not at_open:
		L.decide(pt, p, "hunt", "campaign_door", L.target(door))
		pt._follow_goal(p, door)
		pt.aim = pt._xz_to(p, door)
		return true
	return false

static func _retreat_move(pt: PlayHost, p: Node) -> bool:
	var back: Vector2 = Step.retreat_dir(pt, p)
	if back == Vector2.ZERO:
		return false
	pt.path.clear()
	pt.path_i = 0
	pt.path_goal = null
	pt.move = pt._steer(p, back)
	pt.aim = back
	if pt.stuck_t > 1.0:
		pt.dash = true
		pt.just["dash"] = true
	return true

static func _known_guardian(pt: PlayHost, p: Node) -> Node:
	var kept: Node = _kept_guardian(pt, p)
	if kept != null:
		return kept
	var best: Node = _nearest_guardian_door(pt, p)
	if best != null:
		pt.set_meta("guardian_door", best)
	return best

static func _kept_guardian(pt: PlayHost, p: Node) -> Node:
	if not pt.has_meta("guardian_door"):
		return null
	var kept: Variant = pt.get_meta("guardian_door")
	if kept is Node and is_instance_valid(kept):
		var kept_door: Node = kept as Node
		if bool(kept_door.get("open")) and _living_boss(pt, p) == null:
			pt.remove_meta("guardian_door")
			return null
		return kept_door
	pt.remove_meta("guardian_door")
	return null

static func _nearest_guardian_door(pt: PlayHost, p: Node) -> Node:
	var tree: SceneTree = pt.get_tree()
	if tree == null:
		return null
	var best: Node = null
	var best_d: float = Fight._see_reach()
	for n: Node in tree.get_nodes_in_group("boss_door"):
		if n == null or not is_instance_valid(n):
			continue
		var dist: float = pt._dist(p, n)
		if dist <= best_d:
			best = n
			best_d = dist
	return best

static func _bind_here(pt: PlayHost, p: Node) -> bool:
	var at: Node = null
	var at_d: float = Fight._see_reach()
	for n: Node in Crystal._crystal_spots(pt):
		if n == null or not is_instance_valid(n) or bool(n.get("crystal_on")):
			continue
		var dist: float = pt._dist(p, n)
		if dist < at_d:
			at = n
			at_d = dist
	if at == null or not Net.volume_clear(at):
		return false
	L.decide(pt, p, "hunt", "campaign_crystal", L.target(at))
	if at_d < 1.85:
		Net.activate(at)
		pt.path.clear()
		pt.path_goal = null
		pt.move = Vector2.ZERO
		return true
	pt._follow_goal(p, at)
	pt.aim = pt._xz_to(p, at)
	return true

static func _haul(pt: PlayHost, p: Node) -> bool:
	var resources: int = int(pt._gather_cargo())
	var purse: int = int(App.gold)
	if resources < HAUL and purse < HAUL:
		return false
	var clerk: Node = pt._best_clerk(p)
	if clerk == null or not is_instance_valid(clerk) or not _wants_clerk(pt, clerk):
		return false
	if _mail_if_close(pt, p, clerk):
		return true
	var start_cell: Vector2i = pt._cell_of_pos((p as Node3D).global_position)
	var goal_cell: Vector2i = pt._stand_cell(p, clerk)
	var near_cell: Vector2i = PathU._toward(pt, start_cell, goal_cell)
	if PathU._manh(near_cell, goal_cell) > 1:
		return false
	U._lock(pt, clerk, 4.0)
	L.decide(pt, p, "clerk", "campaign_extract", L.target(clerk))
	use_prop(pt, p, clerk)
	return true

static func _gather_near(pt: PlayHost, p: Node) -> bool:
	var node: Node = pt._best_gather(p)
	if node == null or not is_instance_valid(node):
		return false
	if pt._dist(p, node) > GATHER or not U.can_use(pt, node) or _is_junk(pt, node):
		return false
	U._lock(pt, node, 6.0)
	L.decide(pt, p, "gather", "campaign_gather", L.target(node))
	use_prop(pt, p, node)
	return true

static func _explore(pt: PlayHost, p: Node, delta: float) -> bool:
	var here: Vector2i = pt._cell_of_node(p)
	var fresh: Vector2i = PathU.frontier_goal(pt, here)
	if fresh != here:
		if Crystal._crystal_here(pt, p, fresh):
			return true
		if Crystal._crystal_detour(pt, p, fresh, false, true):
			return true
		var same_mark: bool = false
		if pt.has_meta("seek_mark_cell"):
			var prev_c: Variant = pt.get_meta("seek_mark_cell")
			same_mark = prev_c is Vector2i and (prev_c as Vector2i) == fresh
		pt.set_meta("seek_mark_cell", fresh)
		var mark: Node3D = Prop._seek_mark(pt, fresh)
		if not same_mark:
			pt.path.clear()
			pt.path_i = 0
			pt.path_goal = null
		pt.set_meta("campaign_slip", 0.0)
		L.decide(pt, p, "wander", "campaign_seek", L.target(mark))
		pt._follow_goal(p, mark)
		pt.aim = pt._xz_to(p, mark)
		return true
	if _retreat_move(pt, p):
		L.decide(pt, p, "wander", "campaign_back")
		return true
	return _explore_slip(pt, p, null, delta)

static func _explore_slip(pt: PlayHost, p: Node, goal: Node, delta: float) -> bool:
	if Fight._tight(pt, p, delta):
		pt.set_meta("campaign_slip", 1.6)
		pt.set_meta("campaign_hold", 0.0)
		if goal != null:
			pt.set_meta("campaign_side", Fight._slip_side(pt, p, goal))
	var slip: float = U._meta_f(pt, "campaign_slip", 0.0)
	if slip <= 0.0:
		pt.move = Vector2.ZERO
		L.decide(pt, p, "wander", "campaign_seek")
		return true
	pt.set_meta("campaign_slip", maxf(0.0, slip - delta))
	pt.path.clear()
	pt.path_goal = null
	var side: Vector2 = pt._any_open(p)
	if goal != null:
		side = Fight._slip_side(pt, p, goal)
		if pt.has_meta("campaign_side") and pt.get_meta("campaign_side") is Vector2:
			side = pt.get_meta("campaign_side")
	pt.move = pt._steer(p, side)
	pt.dash = true
	pt.just["dash"] = true
	L.decide(pt, p, "wander", "campaign_slip", L.target(goal))
	return true

static func _living_boss(pt: PlayHost, p: Node) -> Node:
	var tree: SceneTree = pt.get_tree()
	if tree == null:
		return null
	var best: Node = null
	var best_d: float = 100000.0
	for n: Node in tree.get_nodes_in_group("boss"):
		if not U.alive_enemy(n):
			continue
		var dist: float = pt._dist(p, n)
		if best == null or dist < best_d:
			best = n
			best_d = dist
	return best

static func _floor_stairs(pt: PlayHost) -> Node:
	var dungeon: Node = pt._dungeon()
	if dungeon == null:
		return null
	var stairs: Variant = dungeon.get("stairs")
	if stairs is Node and is_instance_valid(stairs):
		return stairs as Node
	return null

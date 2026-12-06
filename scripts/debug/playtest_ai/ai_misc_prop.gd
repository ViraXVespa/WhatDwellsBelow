extends Object

## Split from ai_misc.gd: use_prop, press_at, _is_junk....

const U := preload("res://scripts/debug/playtest_ai/ai_util.gd")

const CLOSE := 2.4

static func use_prop(pt: PlayHost, p: Node, dest: Node, reach: float = 1.18) -> void:
	if dest == null or not is_instance_valid(dest):
		pt.move = Vector2.ZERO
		pt.path_goal = null
		return
	var d: float = pt._dist(p, dest)
	pt.aim = pt._xz_to(p, dest)
	pt.path_goal = dest
	var allow: float = reach
	if dest.get("reach") != null:
		allow = maxf(allow, float(dest.get("reach")))
	if d < press_at(allow):
		pt.path.clear()
		pt.path_i = 0
		pt.move = Vector2.ZERO
		pt.interact = true
		pt.just["interact"] = true
		return
	if d < CLOSE:
		pt.path.clear()
		pt.path_i = 0
		pt.move = pt._steer(p, pt._xz_to(p, dest))
		return
	if U.spinning(pt):
		pt.path.clear()
		pt.path_i = 0
		pt.move = pt._any_open(p)
		return
	pt._follow_goal(p, dest)

static func press_at(reach: float) -> float:
	if reach < 1.18:
		return 1.18
	return reach

static func _is_junk(pt: PlayHost, n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return true
	var k: String = str(n.get("kind"))
	if k.find("crystal") >= 0:
		return false
	if U._banned(pt, n):
		return true
	if n.get("used") == true:
		return true
	return _spent_node(pt, n, k)

static func _spent_node(pt: PlayHost, n: Node, k: String) -> bool:
	if (k == "mine" or k == "wood") and not U.tool_ok(n):
		return true
	if (k == "mine" or k == "wood") and int(n.get("hits")) <= 0:
		return true
	return false

static func _usable_local(pt: PlayHost, p: Node, lim: float) -> Node:
	var _fac = load("res://scripts/debug/playtest_ai.gd")
	var guard: int = 0
	while guard < 8:
		guard += 1
		var n: Node = U._near_prop(pt, p, lim)
		if n == null or not is_instance_valid(n):
			return null
		if _is_junk(pt, n) or not U.can_use(pt, n):
			U._ban(pt, n)
			_fac._mark_pad(pt, n, 1)
			continue
		return n
	return null

static func _seek_mark(pt: PlayHost, cell: Vector2i) -> Node3D:
	var mark: Node3D = pt.get_node_or_null("CampaignSeekMark") as Node3D
	if mark == null:
		mark = Node3D.new()
		mark.name = "CampaignSeekMark"
		pt.add_child(mark)
	mark.global_position = Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
	return mark

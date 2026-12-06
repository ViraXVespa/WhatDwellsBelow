extends Object

const SEE := 36.0
const Pick := preload("res://scripts/debug/playtest_goals/pick.gd")
const Cache := preload("res://scripts/debug/playtest_los/los_cache.gd")
const ROOM := 11.0

static func _gatherable(n: Node, tool: String) -> bool:
	if int(n.get("hits")) <= 0:
		return false
	return tool == ("hatchet" if str(n.get("kind")) == "wood" else "pickaxe")

static func best_gather(pt: PlayHost, p: Node) -> Node:
	if pt._gather_cargo() >= 8:
		return null
	var tool: String = str(App.prog.tool_type) if App.prog else "pickaxe"
	var best: Node = Pick.nearest(pt, p, "gather", SEE, func(n: Node) -> bool: return _gatherable(n, tool))
	if best and not pt._has_path(p, best):
		return null
	return best

static func best_clerk(pt: PlayHost, p: Node) -> Node:
	var best: Node = null
	var best_d: float = SEE
	var tree: SceneTree = pt.get_tree()
	if tree == null:
		return null
	for n: Node in tree.get_nodes_in_group("interact"):
		var d: float = _clerk_dist(pt, p, n)
		if d < 0.0 or d >= best_d:
			continue
		best_d = d
		best = n
	return best

## A clerk candidate's distance (-1 when not a clerk, not accepting, or not an interact node).
## Patty counts closer while the player carries both gather and misc cargo.
static func _clerk_dist(pt: PlayHost, p: Node, n: Node) -> float:
	if n == null or not is_instance_valid(n):
		return -1.0
	var k: String = str(n.get("kind"))
	if k == "vendor" or k == "shop" or k == "receptionist":
		return -1.0
	if pt._clerk_role(n) == "":
		return -1.0
	if not pt._clerk_accepts(n):
		return -1.0
	var d: float = pt._dist(p, n)
	if pt._clerk_role(n) == "patty" and pt._gather_cargo() > 0 and pt._misc_cargo() > 0:
		d *= 0.55
	return d

static func nearest_hunt(pt: PlayHost, p: Node) -> Node:
	var best: Node = null
	var best_d: float = 14.0
	if pt.get_tree() == null:
		return null
	Cache.foes(pt, p)
	for i: int in Cache.foe_n.size():
		var n: Node = Cache.foe_n[i]
		var d: float = Cache.foe_d[i]
		var score: float = _hunt_score(d, Cache.foe_boss[i] == 1, best_d)
		if score < 0.0:
			continue
		if pt._door_between(p, n):
			continue
		if pt._has_los(p, n):
			continue
		if score < best_d:
			best_d = score
			best = n
	if best and not pt._has_path(p, best):
		return null
	return best

## A hunt target's score (-1 when out of range): bosses count 1.5 closer and are hunted out to 10 m.
static func _hunt_score(d: float, is_boss: bool, best_d: float) -> float:
	if is_boss:
		if d > 10.0:
			return -1.0
		return d - 1.5
	if d > best_d:
		return -1.0
	return d

static func dismiss_world_ui(pt: PlayHost) -> bool:
	var w: Node = pt._world_ui()
	if w == null or not (w.get("open") == true):
		if not App.ui_open:
			return false
		w = pt._world_ui()
		if w == null:
			App.ui_open = false
			if pt.get_tree():
				pt.get_tree().paused = false
			return false
	var mode: String = str(w.get("mode"))
	if mode == "extract":
		var role: String = str(w.get("extract_role"))
		if pt._role_has_cargo(role):
			App.note_clerk()
			App.prog.extract_all(role)
		if w.has_method("close_ui"):
			w.close_ui()
		return true
	if w.has_method("close_ui"):
		w.close_ui()
		return true
	return false

static func nearest_visible_threat(pt: PlayHost, p: Node) -> Node:
	var best: Node = null
	var best_d: float = maxf(pt._notice_range(), 8.0)
	if pt.get_tree() == null:
		return null
	Cache.foes(pt, p)
	for i: int in Cache.foe_n.size():
		var n: Node = Cache.foe_n[i]
		var d: float = Cache.foe_d[i]
		if d >= best_d:
			continue
		if Cache.foe_boss[i] == 1 and d > 6.5:
			continue
		if pt._door_between(p, n):
			continue
		if not pt._has_los(p, n):
			continue
		best_d = d
		best = n
	return best

static func reachable_kind(pt: PlayHost, p: Node, prefix: String) -> Node:
	var best: Node = Pick.nearest(pt, p, "interact", SEE, func(n: Node) -> bool: return str(n.get("kind")).find(prefix) >= 0)
	if best and not pt._has_path(p, best):
		return null
	return best

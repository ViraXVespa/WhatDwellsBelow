extends Object

## Split from ai_misc.gd: _md, _crystal_cell, _crystal_spots....

const L := preload("res://scripts/debug/playtest_log.gd")
const Net := preload("res://scripts/world/crystal/net.gd")
const PathU := preload("res://scripts/debug/playtest_path/path_util.gd")

static func _md(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func _crystal_cell(n: Node) -> Vector2i:
	var cell_v: Variant = n.get("crystal_cell")
	if cell_v is Vector2i:
		return cell_v as Vector2i
	return Vector2i(-1, -1)

static func _crystal_spots(pt: PlayHost) -> Array:
	var tree: SceneTree = pt.get_tree()
	if tree == null:
		return []
	return tree.get_nodes_in_group("floor_crystals")

static func _crystal_here(pt: PlayHost, p: Node, boss_cell: Vector2i) -> bool:
	if boss_cell.x < 0:
		return false
	var found: Dictionary = _crystal_scan(pt, p, boss_cell)
	var at: Node = found["at"] as Node
	if at == null:
		return false
	if not bool(at.get("crystal_on")):
		return _activate_crystal(pt, p, at)
	var jump: Node = found["jump"] as Node
	if jump == null or jump == at:
		return false
	return _warp_crystal(pt, p, jump)

static func _crystal_scan(pt: PlayHost, p: Node, boss_cell: Vector2i) -> Dictionary:
	var at: Node = null
	var at_d: float = 1.85
	var jump: Node = null
	var jump_d: int = _md(pt._cell_of_node(p), boss_cell) - 8
	for n: Node in _crystal_spots(pt):
		if n == null or not is_instance_valid(n):
			continue
		var cell: Vector2i = _crystal_cell(n)
		if cell.x < 0:
			continue
		var dist: float = pt._dist(p, n)
		if dist < at_d:
			at = n
			at_d = dist
		if bool(n.get("crystal_on")):
			var cd: int = _md(cell, boss_cell)
			if cd < jump_d:
				jump = n
				jump_d = cd
	return {"at": at, "jump": jump}

static func _activate_crystal(pt: PlayHost, p: Node, at: Node) -> bool:
	if not Net.volume_clear(at):
		return false
	Net.activate(at)
	pt.path.clear()
	pt.path_goal = null
	pt.move = Vector2.ZERO
	L.decide(pt, p, "hunt", "campaign_crystal", L.target(at))
	return true

static func _warp_crystal(pt: PlayHost, p: Node, jump: Node) -> bool:
	var dung: Node = pt._dungeon()
	if dung == null or not Net.local_unlocked(dung):
		return false
	var dest: Vector2i = _crystal_cell(jump)
	if dest.x < 0:
		return false
	Net.warp_local(dung, dest)
	pt.path.clear()
	pt.path_goal = null
	pt.move = Vector2.ZERO
	L.decide(pt, p, "hunt", "campaign_crystal", L.target(jump))
	return true

static func _crystal_detour(pt: PlayHost, p: Node, boss_cell: Vector2i, hop_if_lost: bool = true, known_only: bool = false) -> bool:
	if boss_cell.x < 0:
		return false
	var found: Dictionary = _crystal_candidates(pt, p, boss_cell, hop_if_lost, known_only)
	var dest_n: Node = found["toward"] as Node
	if dest_n == null and hop_if_lost and found["hop"] != null:
		var dung: Node = pt._dungeon()
		if dung != null and Net.local_unlocked(dung):
			dest_n = found["hop"] as Node
	if dest_n == null:
		return false
	L.decide(pt, p, "hunt", "campaign_crystal", L.target(dest_n))
	pt._follow_goal(p, dest_n)
	pt.aim = pt._xz_to(p, dest_n)
	return true

static func _crystal_reachable(pt: PlayHost, here: Vector2i, cell: Vector2i, closer: bool, bound: bool, hop_if_lost: bool, known_only: bool) -> bool:
	if not closer and not (hop_if_lost and bound):
		return false
	if known_only and not bound and not PathU.revealed(pt, cell):
		return false
	return PathU.opens_toward(pt, here, cell)

static func _crystal_candidates(pt: PlayHost, p: Node, boss_cell: Vector2i, hop_if_lost: bool, known_only: bool) -> Dictionary:
	var here: Vector2i = pt._cell_of_node(p)
	var here_d: int = _md(here, boss_cell)
	var toward: Node = null
	var toward_d: int = here_d
	var hop: Node = null
	var hop_d: int = 999999
	for n: Node in _crystal_spots(pt):
		if n == null or not is_instance_valid(n):
			continue
		var cell: Vector2i = _crystal_cell(n)
		if cell.x < 0:
			continue
		var cd: int = _md(cell, boss_cell)
		var bound: bool = bool(n.get("crystal_on"))
		var closer: bool = cd + 6 < here_d and cd < toward_d
		if not _crystal_reachable(pt, here, cell, closer, bound, hop_if_lost, known_only):
			continue
		if closer:
			toward = n
			toward_d = cd
		if bool(n.get("crystal_on")):
			var walk: int = _md(here, cell)
			if walk < hop_d:
				hop = n
				hop_d = walk
	return {"toward": toward, "hop": hop}

extends Object

## Split from path_util.gd: _travel_axis, _axis_from_delta, _is_frontier....

const Floor := preload("res://scripts/debug/playtest_path/path_util_floor.gd")

const CRUMB_CAP := 400
const SIDE_LEAVE := 4

static func _travel_axis(pt: PlayHost, start: Vector2i) -> Vector2i:
	if not pt.has_meta("trail") or not (pt.get_meta("trail") is Array):
		return Vector2i.ZERO
	var trail: Array = pt.get_meta("trail")
	var i: int = trail.size() - 2
	while i >= 0:
		var c: Variant = trail[i]
		if c is Vector2i and (c as Vector2i) != start:
			var prev: Vector2i = c as Vector2i
			return _axis_from_delta(start.x - prev.x, start.y - prev.y)
		i -= 1
	return Vector2i.ZERO

static func _axis_from_delta(dx: int, dy: int) -> Vector2i:
	if absi(dx) >= absi(dy) and dx != 0:
		return Vector2i(1 if dx > 0 else -1, 0)
	if dy != 0:
		return Vector2i(0, 1 if dy > 0 else -1)
	return Vector2i.ZERO

static func _is_frontier(pt: PlayHost, cell: Vector2i) -> bool:
	if not Floor._floor_step(pt, cell) or not Floor.revealed(pt, cell):
		return false
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nb: Vector2i = cell + n
		if Floor._floor_step(pt, nb) and not Floor.revealed(pt, nb):
			return true
	return false

static func _seek_lock(pt: PlayHost) -> Vector2i:
	if not pt.has_meta("seek_goal"):
		return Vector2i(-999, -999)
	var v: Variant = pt.get_meta("seek_goal")
	if v is Vector2i:
		return v as Vector2i
	return Vector2i(-999, -999)

static func _meta_arr(pt: PlayHost, key: String) -> Array:
	if pt.has_meta(key) and pt.get_meta(key) is Array:
		return pt.get_meta(key)
	return []

static func _seek_banned(pt: PlayHost, cell: Vector2i) -> bool:
	return _meta_arr(pt, "seek_ban").has(cell)

static func _seek_ban(pt: PlayHost, cell: Vector2i) -> void:
	var bans: Array = _meta_arr(pt, "seek_ban")
	if bans.has(cell):
		return
	bans.append(cell)
	while bans.size() > 32:
		bans.pop_front()
	pt.set_meta("seek_ban", bans)

static func _crumb_note(pt: PlayHost, here: Vector2i) -> void:
	var crumb: Array = _meta_arr(pt, "crumb")
	if crumb.is_empty() or crumb[crumb.size() - 1] != here:
		crumb.append(here)
	while crumb.size() > CRUMB_CAP:
		crumb.pop_front()
	pt.set_meta("crumb", crumb)

static func _crumb_leave(pt: PlayHost, here: Vector2i) -> Vector2i:
	var crumb: Array = _meta_arr(pt, "crumb")
	var popped: bool = false
	while crumb.size() > 0:
		var tail: Variant = crumb[crumb.size() - 1]
		if not (tail is Vector2i):
			crumb.pop_back()
			popped = true
			continue
		var cell: Vector2i = tail as Vector2i
		if cell == here or _seek_banned(pt, cell):
			crumb.pop_back()
			popped = true
			continue
		break
	if crumb.is_empty():
		pt.set_meta("crumb", crumb)
		return here
	if popped:
		var extra: int = mini(5, crumb.size() - 1)
		var n: int = 0
		while n < extra:
			crumb.pop_back()
			n += 1
	var goal_v: Variant = crumb[crumb.size() - 1]
	pt.set_meta("crumb", crumb)
	if goal_v is Vector2i and Floor._floor_step(pt, goal_v as Vector2i):
		return goal_v as Vector2i
	return here

static func _into_dark(pt: PlayHost, cell: Vector2i) -> Vector2i:
	var travel: Vector2i = _travel_axis(pt, cell)
	var fallback: Vector2i = cell
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nb: Vector2i = cell + n
		if not Floor._floor_step(pt, nb) or Floor.revealed(pt, nb) or _seek_banned(pt, nb):
			continue
		if travel != Vector2i.ZERO and n == travel:
			return nb
		fallback = nb
	return fallback

static func frontier_goal(pt: PlayHost, start: Vector2i) -> Vector2i:
	var locked: Vector2i = _locked_goal(pt, start)
	if locked.x > -900:
		return locked
	if _is_frontier(pt, start):
		var into: Vector2i = _into_dark(pt, start)
		if into != start:
			_crumb_note(pt, start)
			pt.set_meta("seek_goal", into)
			return into
	var found: Vector2i = _scan_frontier(pt, start)
	if found != start:
		return found
	var back: Vector2i = _crumb_leave(pt, start)
	if back != start:
		pt.set_meta("seek_goal", back)
		return back
	if pt.has_meta("seek_goal"):
		pt.remove_meta("seek_goal")
	return start

static func _locked_goal(pt: PlayHost, start: Vector2i) -> Vector2i:
	var locked: Vector2i = _seek_lock(pt)
	if not _locked_usable(pt, locked, start):
		return Vector2i(-999, -999)
	var cell_t: float = 0.0
	if pt.has_meta("cell_t"):
		cell_t = float(pt.get_meta("cell_t"))
	if cell_t < 2.0 or Floor._manh(locked, start) > 2:
		if not _leaving_locked(pt, locked):
			_crumb_note(pt, start)
		return locked
	_seek_ban(pt, locked)
	return Vector2i(-999, -999)

static func _locked_usable(pt: PlayHost, locked: Vector2i, start: Vector2i) -> bool:
	if locked.x <= -900 or locked == start or not Floor._floor_step(pt, locked) or _seek_banned(pt, locked):
		return false
	if not Floor.revealed(pt, locked) and Floor._manh(locked, start) > 1:
		pt.remove_meta("seek_goal")
		return false
	return true

static func _leaving_locked(pt: PlayHost, locked: Vector2i) -> bool:
	var crumb: Array = _meta_arr(pt, "crumb")
	if crumb.is_empty():
		return false
	var tail: Variant = crumb[crumb.size() - 1]
	return tail is Vector2i and (tail as Vector2i) == locked

static func _rank_frontier(cur: Vector2i, start: Vector2i, md: int, travel: Vector2i, best_d: Dictionary) -> int:
	var along: int = (cur.x - start.x) * travel.x + (cur.y - start.y) * travel.y
	if along > 0 and (int(best_d["fwd"]) < 0 or md < int(best_d["fwd"])):
		return 1
	if along == 0 and md >= SIDE_LEAVE and (int(best_d["side"]) < 0 or md < int(best_d["side"])):
		return 2
	return 0

static func _expand_frontier(pt: PlayHost, q: Array[Vector2i], walked: Dictionary, cur: Vector2i) -> void:
	for n2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nxt: Vector2i = cur + n2
		if walked.has(nxt) or not Floor._floor_step(pt, nxt):
			continue
		if not Floor.revealed(pt, nxt) and not _is_frontier(pt, nxt):
			continue
		walked[nxt] = true
		q.append(nxt)

static func _scan_consider(pt: PlayHost, cur: Vector2i, start: Vector2i, travel: Vector2i, best_d: Dictionary) -> int:
	if cur == start or not _is_frontier(pt, cur) or _seek_banned(pt, cur):
		return 0
	return _rank_frontier(cur, start, Floor._manh(cur, start), travel, best_d)

static func _scan_frontier(pt: PlayHost, start: Vector2i) -> Vector2i:
	var travel: Vector2i = _travel_axis(pt, start)
	var best_fwd: Vector2i = start
	var best_side: Vector2i = start
	var best_d: Dictionary = {"fwd": -1, "side": -1}
	var q: Array[Vector2i] = [start]
	var walked: Dictionary = {start: true}
	var head: int = 0
	var guard: int = 0
	while head < q.size() and guard < Floor.ASTAR_GUARD:
		guard += 1
		var cur: Vector2i = q[head]
		head += 1
		var md: int = Floor._manh(cur, start)
		var rank: int = _scan_consider(pt, cur, start, travel, best_d)
		if rank == 1:
			best_fwd = cur
			best_d["fwd"] = md
		elif rank == 2:
			best_side = cur
			best_d["side"] = md
		if md >= Floor.REACH:
			continue
		_expand_frontier(pt, q, walked, cur)
	if int(best_d["fwd"]) >= 0:
		_crumb_note(pt, start)
		pt.set_meta("seek_goal", best_fwd)
		return best_fwd
	if int(best_d["side"]) >= 0:
		_crumb_note(pt, start)
		pt.set_meta("seek_goal", best_side)
		return best_side
	return start

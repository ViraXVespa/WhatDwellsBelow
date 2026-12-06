extends Object

const PlaytestLogUtil := preload("res://scripts/debug/playtest_log/log_util.gd")

static func decide(pt: PlayHost, p: Node, name: String, why: String, extra: Dictionary = {}) -> void:
	var _fac = load("res://scripts/debug/playtest_log/log_core.gd")
	var t: float = PlaytestLogUtil._t(pt)
	if _same_decide(_fac, pt, name, why, t):
		return
	_fac.last_goal = name
	_fac.last_decide_t = t
	pt.set_meta("decide_why", why)
	var ev: Dictionary = _decide_event(pt, p, name, why, extra)
	_fac.events.append(ev)

static func _same_decide(_fac: Variant, pt: PlayHost, name: String, why: String, t: float) -> bool:
	return name == _fac.last_goal and why == str(pt.get_meta("decide_why", "")) and t - _fac.last_decide_t < 2.0

static func _cargo() -> int:
	var cargo: int = int(App.gold)
	if App.get("ore") != null:
		cargo += int(App.ore)
	if App.get("wood") != null:
		cargo += int(App.wood)
	return cargo

static func _decide_dists(pt: PlayHost, scanned: Dictionary, extra: Dictionary) -> Dictionary:
	var clerk_d: float = float(scanned.clerk_d)
	var gather_d: float = float(scanned.gather_d)
	if pt.has_meta("log_clerk_d"):
		clerk_d = float(pt.get_meta("log_clerk_d"))
	if pt.has_meta("log_gather_d"):
		gather_d = float(pt.get_meta("log_gather_d"))
	var threat_d: float = 99.0
	if pt.has_meta("log_threat_d"):
		threat_d = float(pt.get_meta("log_threat_d"))
	elif extra.has("threat_d"):
		threat_d = float(extra.threat_d)
	return {"clerk_d": clerk_d, "gather_d": gather_d, "threat_d": threat_d}

static func _ban_count(pt: PlayHost) -> int:
	if pt.has_meta("skip_list") and pt.get_meta("skip_list") is Array:
		return (pt.get_meta("skip_list") as Array).size()
	return 0

static func _gather_kind(pt: PlayHost, scanned: Dictionary) -> String:
	var gk: String = str(scanned.gather_k)
	if pt.has_meta("log_gather_k"):
		gk = str(pt.get_meta("log_gather_k"))
	return gk

static func _add_wander_fields(pt: PlayHost, p: Node, ev: Dictionary, name: String, why: String) -> void:
	if name != "wander" and why != "explore":
		return
	var skip: String = PlaytestLogUtil._skip_hint(pt, p)
	if skip != "":
		ev["skip"] = skip
	var wd: String = PlaytestLogUtil._wd(pt)
	if wd != "":
		ev["wd"] = wd
	var seen_n: int = PlaytestLogUtil._seen_n(pt)
	if seen_n > 0:
		ev["seen"] = seen_n

static func _decide_event(pt: PlayHost, p: Node, name: String, why: String, extra: Dictionary) -> Dictionary:
	var t: float = PlaytestLogUtil._t(pt)
	var near: Array = PlaytestLogUtil._near(pt, p)
	var scanned: Dictionary = load("res://scripts/debug/playtest_log.gd")._scan_dists(near)
	var cargo: int = _cargo()
	var dists: Dictionary = _decide_dists(pt, scanned, extra)
	var clerk_d: float = float(dists["clerk_d"])
	var gather_d: float = float(dists["gather_d"])
	var threat_d: float = float(dists["threat_d"])
	var bans: int = _ban_count(pt)
	if extra.has("kind") and (str(extra.kind) == "<null>" or str(extra.kind) == "Null"):
		extra.erase("kind")
	var ev: Dictionary = {
		"ev": "decide",
		"t": t,
		"goal": name,
		"why": PlaytestLogUtil._relabel(why, clerk_d, gather_d, cargo),
		"fl": App.floor_n,
		"cell": PlaytestLogUtil._xy(pt, p),
		"gold": int(App.gold),
		"cargo": cargo,
		"near": near,
		"threat_d": threat_d,
		"clerk_d": clerk_d,
		"gather_d": gather_d,
	}
	if why != ev["why"]:
		ev["why_raw"] = why
	var gk: String = _gather_kind(pt, scanned)
	if gk != "":
		ev["gather_k"] = gk
	if bans > 0:
		ev["bans"] = bans
	if App.extracted:
		ev["ex"] = 1
	ev.merge(PlaytestLogUtil._lock_fields(pt, p))
	_add_wander_fields(pt, p, ev, name, why)
	if extra.size() > 0:
		ev.merge(extra)
	return ev

static func step(pt: PlayHost, p: Node) -> void:
	var _fac = load("res://scripts/debug/playtest_log/log_core.gd")
	if p == null or not is_instance_valid(p):
		return
	var t: float = PlaytestLogUtil._t(pt)
	var here: Vector2i = pt._cell_of_node(p)
	var pos: Vector3 = (p as Node3D).global_position
	if _same_step_cell(_fac, here, t):
		return
	_fac.last_step_t = t
	_fac.last_step_cell = here
	_fac.last_step_pos = pos
	var ev: Dictionary = _step_event(pt, p, _fac, t)
	if ev.is_empty():
		return
	if PlaytestLogUtil._coalesce_step(_fac.events, ev):
		return
	_fac.events.append(ev)

static func _moved(_fac: Variant, pos: Vector3) -> float:
	if _fac.last_step_pos != Vector3.ZERO:
		return _fac.last_step_pos.distance_to(pos)
	return 0.0

static func _same_step_cell(_fac: Variant, here: Vector2i, t: float) -> bool:
	return here == _fac.last_step_cell and t - _fac.last_step_t < 0.3

static func _step_want(pt: PlayHost) -> Vector2:
	var want: Vector2 = pt.move
	if want.length() < 0.05 and pt.get("wander_dir") != null:
		want = pt.wander_dir
	return want

static func _step_event(pt: PlayHost, p: Node, _fac: Variant, t: float) -> Dictionary:
	var here: Vector2i = pt._cell_of_node(p)
	var pos: Vector3 = (p as Node3D).global_position
	var moved: float = _moved(_fac, pos)
	var cards: Dictionary = PlaytestLogUtil._card_open(pt, p)
	var want: Vector2 = _step_want(pt)
	var cmd: String = PlaytestLogUtil._cmd(want)
	var g: String = PlaytestLogUtil._bits(cards.grid)
	var o: String = PlaytestLogUtil._bits(cards.open)
	var ts: String = PlaytestLogUtil._bits(cards.test)
	var mismatch: bool = g != ts or g != o
	if here == _fac.last_step_cell and not mismatch and t > 1.0 and moved < 0.2:
		return {}
	var ev: Dictionary = {
		"ev": "step",
		"t": t,
		"cell": [here.x, here.y],
		"cmd": cmd,
		"g": g,
		"o": o,
		"p": ts,
		"d": snappedf(moved, 0.01),
		"goal": _fac.last_goal,
	}
	if mismatch:
		ev["mis"] = 1
	ev.merge(PlaytestLogUtil._path_fields(pt))
	ev.merge(PlaytestLogUtil._tgt_cell(pt, ev))
	if _fac.last_goal == "wander":
		var wd: String = PlaytestLogUtil._wd(pt)
		if wd != "":
			ev["wd"] = wd
	return ev

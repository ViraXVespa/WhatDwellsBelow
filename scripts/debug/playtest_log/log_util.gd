extends Object

## Playtest journal helpers. Format bodies live in fmt.gd.

const Fmt := preload("res://scripts/debug/playtest_log/fmt.gd")

static func _t(pt: PlayHost) -> float:
	if pt.get("sim_t") == null:
		return 0.0
	return snappedf(float(pt.sim_t), 0.1)

static func _xy(pt: PlayHost, n: Node) -> Array:
	if n == null or not is_instance_valid(n):
		return [0, 0]
	var c: Vector2i = pt._cell_of_node(n)
	return [c.x, c.y]

static func _dir() -> String:
	var d: String = OS.get_user_data_dir().path_join("playtest").path_join("runs")
	DirAccess.make_dir_recursive_absolute(d)
	return d

static func _stamp(pt: PlayHost) -> String:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var save: String = "fresh"
	if pt.get("job") is Dictionary:
		save = str((pt.job as Dictionary).get("save", "fresh"))
	return "run_%04d%02d%02d_%02d%02d%02d_%s_%s.json" % [
		int(now.year), int(now.month), int(now.day),
		int(now.hour), int(now.minute), int(now.second),
		save, str(App.weapon),
	]

static func _cfg_hash() -> String:
	if App.tel and App.tel.get("cfg_hash") != null:
		return str(App.tel.cfg_hash)
	return ""

static func _bits(d: Dictionary) -> String:
	var s: String = ""
	for card: String in ["e", "w", "n", "s"]:
		s += "1" if d.get(card) == true else "0"
	return s

static func _cmd(want: Vector2) -> String:
	if want.length() < 0.15:
		return ""
	if absf(want.x) >= absf(want.y):
		return "e" if want.x > 0.0 else "w"
	return "s" if want.y > 0.0 else "n"

static func _tool_name() -> String:
	if App.prog:
		return str(App.prog.tool_type)
	return "pickaxe"

static func _kind_tool_ok(k: String) -> bool:
	var tool: String = _tool_name()
	if k == "wood":
		return tool == "hatchet"
	if k == "mine":
		return tool == "pickaxe"
	return true

static func _banned_n(pt: PlayHost, n: Node) -> bool:
	if n == null or not pt.has_meta("skip_list"):
		return false
	var a: Variant = pt.get_meta("skip_list")
	return a is Array and (a as Array).has(n)

static func _near(pt: PlayHost, p: Node, lim: float = 40.0) -> Array:
	return Fmt.near(pt, p, lim)

static func _skip_hint(pt: PlayHost, p: Node) -> String:
	return Fmt.skip_hint(pt, p)

static func _lock_fields(pt: PlayHost, p: Node) -> Dictionary:
	return Fmt.lock_fields(pt, p)

static func _path_fields(pt: PlayHost) -> Dictionary:
	return Fmt.path_fields(pt)

static func _wd(pt: PlayHost) -> String:
	if pt.get("wander_dir") == null:
		return ""
	return _cmd(pt.wander_dir)

static func _seen_n(pt: PlayHost) -> int:
	if not pt.has_meta("seen_map"):
		return 0
	var m: Variant = pt.get_meta("seen_map")
	if m is Dictionary:
		return (m as Dictionary).size()
	return 0

static func _tgt_cell(pt: PlayHost, extra: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if extra.has("tgt_c"):
		return out
	if not pt.has_meta("lock_n"):
		var g: Variant = pt.get("path_goal")
		if g != null and is_instance_valid(g):
			out["tgt_c"] = _xy(pt, g)
		return out
	var n: Variant = pt.get_meta("lock_n")
	if n != null and is_instance_valid(n):
		out["tgt_c"] = _xy(pt, n)
	return out

static func _use_fields(pt: PlayHost, _p: Node) -> Dictionary:
	var out: Dictionary = {}
	if not pt.interact:
		return out
	var n: Node = _use_target(pt)
	if n == null:
		return out
	var k: String = str(n.get("kind"))
	out["use_k"] = k
	if n.get("used") == true:
		out["used"] = 1
	if k == "mine" or k == "wood":
		out["hits"] = int(n.get("hits"))
		out["use_ok"] = 1 if _kind_tool_ok(k) else 0
	else:
		out["use_ok"] = 0 if n.get("used") == true else 1
	return out

static func _use_target(pt: PlayHost) -> Node:
	if pt.path_goal != null and is_instance_valid(pt.path_goal):
		return pt.path_goal
	if pt.has_meta("lock_n"):
		var v: Variant = pt.get_meta("lock_n")
		if v != null and is_instance_valid(v):
			return v
	return null

static func _beat_perf() -> Dictionary:
	var out: Dictionary = {}
	var fps: float = Engine.get_frames_per_second()
	if fps > 0.0 and fps < 50.0:
		out["fps"] = snappedf(fps, 0.1)
	return out

static func _relabel(why: String, clerk_d: float, gather_d: float, cargo: int) -> String:
	if why != "not_path" and why != "no_local_prop":
		return why
	if cargo > 0:
		return "no_clerk" if clerk_d < 0.0 else ("clerk_far" if clerk_d > 40.0 else "clerk_gated")
	if gather_d < 0.0:
		return "no_gather"
	return "gather_far" if gather_d > 16.0 else why

static func _card_open(pt: PlayHost, p: Node) -> Dictionary:
	var keys: Array[String] = ["e", "w", "n", "s"]
	var vecs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
	var grid: Dictionary = {}
	var open: Dictionary = {}
	var test: Dictionary = {}
	var here: Vector2i = pt._cell_of_node(p)
	var body: CharacterBody3D = p as CharacterBody3D
	for i: int in range(4):
		var card: String = keys[i]
		var v: Vector2 = vecs[i]
		var nb: Vector2i = here + Vector2i(int(round(v.x)), int(round(v.y)))
		grid[card] = pt._steer_floor(nb)
		open[card] = pt._dir_open(p, v)
		var blocked: bool = false
		if body:
			blocked = body.test_move(body.global_transform, Vector3(v.x, 0.0, v.y) * 0.42)
		test[card] = not blocked
	return {"grid": grid, "open": open, "test": test}

static func _maybe_combat(pt: PlayHost, last_combat_kills: int, last_combat_dealt: float, last_combat_taken: float) -> Dictionary:
	if App.tel == null:
		return {"changed": false}
	var kills: int = int(App.tel.kills)
	var dealt: float = float(App.tel.dmg_dealt)
	var taken: float = float(App.tel.dmg_taken)
	if kills == last_combat_kills and is_equal_approx(dealt, last_combat_dealt) and is_equal_approx(taken, last_combat_taken):
		return {"changed": false}
	return {
		"changed": true,
		"event": {
			"ev": "combat",
			"t": _t(pt),
			"kills": kills,
			"dk": kills - last_combat_kills,
			"dealt": snappedf(dealt, 0.1),
			"taken": snappedf(taken, 0.1),
		},
		"kills": kills,
		"dealt": dealt,
		"taken": taken,
	}

static func _coalesce_step(events: Array, ev: Dictionary) -> bool:
	if events.is_empty():
		return false
	var last: Variant = events[events.size() - 1]
	if not (last is Dictionary) or str(last.get("ev", "")) != "step":
		return false
	var prev: Dictionary = last
	if prev.get("cell") != ev.get("cell"):
		return false
	for key: String in ["cmd", "g", "o", "p", "goal"]:
		if str(prev.get(key, "")) != str(ev.get(key, "")):
			return false
	prev["n"] = int(prev.get("n", 1)) + 1
	prev["t1"] = ev.get("t")
	prev["d"] = ev.get("d")
	return true

static func _godot() -> Dictionary:
	var v: Dictionary = Engine.get_version_info()
	return {
		"s": str(v.get("string", "")),
		"h": str(v.get("hash", "")),
	}

static func _tel_slim() -> Dictionary:
	if App.tel == null:
		return {}
	var raw: Dictionary = App.tel.to_dict()
	raw.erase("cfg")
	return raw

static func _flush(file_name: String, events: Array, end_cond: String, end_fail: String) -> void:
	if file_name == "":
		file_name = "unknown.json"
	var path: String = _dir().path_join(file_name)
	var header: Dictionary = _flush_header(events)
	var tel: Dictionary = _tel_slim()
	var cond_fail: Array = _flush_cond(tel, end_cond, end_fail)
	_flush_stamp_run_id(events, tel)
	var body: Dictionary = {
		"kind": "wdb_playtest_journal",
		"ver": 2,
		"file": file_name,
		"cards": "EWNS",
		"header": header,
		"events": events,
		"godot": _godot(),
		"written": Time.get_datetime_string_from_system(false, true),
		"end_cond": cond_fail[0],
		"fail": cond_fail[1],
	}
	if not tel.is_empty():
		body["tel"] = tel
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(body))
		f.close()

static func _flush_header(events: Array) -> Dictionary:
	if events.size() > 0 and events[0] is Dictionary and str(events[0].get("ev", "")) == "begin":
		return events[0]
	return {}

static func _flush_cond(tel: Dictionary, end_cond: String, end_fail: String) -> Array:
	var cond: String = end_cond
	var fail: String = end_fail
	if cond == "" and tel.has("end_cond"):
		cond = str(tel.get("end_cond", ""))
	if fail == "" and cond != "":
		fail = cond
	return [cond, fail]

static func _flush_stamp_run_id(events: Array, tel: Dictionary) -> void:
	if App.tel == null:
		return
	var rid: String = str(App.tel.run_id)
	if rid == "":
		return
	for ev: Variant in events:
		if ev is Dictionary:
			(ev as Dictionary)["run_id"] = rid

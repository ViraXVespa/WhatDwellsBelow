extends Object

static func _flags(events: Array) -> PackedStringArray:
	var state: Dictionary = _flag_state()
	for ev: Variant in events:
		if not (ev is Dictionary):
			continue
		var kind: String = str(ev.get("ev", ""))
		if kind == "step":
			_step_flag(ev, state)
		elif kind == "decide":
			_decide_flag(ev, state)
	_finish_hold(state)
	return _flag_lines(state)

static func _flag_state() -> Dictionary:
	return {"spin_n": 0, "mis_n": 0, "hold_enemy_s": 0.0, "hold_t0": -1.0, "gather_busy": 0, "gather_n": 0, "prev": [], "prev2": [], "spin_run": 0}

static func _step_flag(ev: Dictionary, state: Dictionary) -> void:
	if ev.get("mis") == 1:
		state["mis_n"] = int(state["mis_n"]) + 1
	var cell: Variant = ev.get("cell", [])
	if not (cell is Array and (cell as Array).size() >= 2):
		return
	var c: Array = [int(cell[0]), int(cell[1])]
	if state["prev2"] == c and state["prev"] != c:
		state["spin_run"] = int(state["spin_run"]) + 1
		if int(state["spin_run"]) == 3:
			state["spin_n"] = int(state["spin_n"]) + 1
	else:
		state["spin_run"] = 0
	state["prev2"] = state["prev"]
	state["prev"] = c

static func _enemy_hold(ev: Dictionary, g: String) -> bool:
	return g == "hold" and (str(ev.get("kind", "")) == "" or str(ev.get("lock_k", "")).begins_with("<") or str(ev.get("tgt", "")).begins_with("@Character"))

static func _decide_flag(ev: Dictionary, state: Dictionary) -> void:
	var g: String = str(ev.get("goal", ""))
	if g == "gathering":
		state["gather_busy"] = int(state["gather_busy"]) + 1
	if g == "gather":
		state["gather_n"] = int(state["gather_n"]) + 1
	var t: float = float(ev.get("t", 0.0))
	if _enemy_hold(ev, g):
		if float(state["hold_t0"]) < 0.0:
			state["hold_t0"] = t
	elif float(state["hold_t0"]) >= 0.0:
		state["hold_enemy_s"] = float(state["hold_enemy_s"]) + maxf(0.0, t - float(state["hold_t0"]))
		state["hold_t0"] = -1.0

static func _finish_hold(state: Dictionary) -> void:
	if float(state["hold_t0"]) >= 0.0:
		state["hold_enemy_s"] = float(state["hold_enemy_s"]) + 1.0

static func _flag_lines(state: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if int(state["spin_n"]) > 0:
		out.append("spin_loops=%d" % int(state["spin_n"]))
	if int(state["mis_n"]) > 0:
		out.append("mis_steps=%d" % int(state["mis_n"]))
	if float(state["hold_enemy_s"]) >= 1.0:
		out.append("hold_enemy=%.1fs" % float(state["hold_enemy_s"]))
	if int(state["gather_busy"]) > 0:
		out.append("gathering_busy=%d" % int(state["gather_busy"]))
	if int(state["gather_n"]) > 0:
		out.append("gather_start=%d" % int(state["gather_n"]))
	return out

static func _goal_flow(events: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var last: String = ""
	var n: int = 0
	for ev: Variant in events:
		if not (ev is Dictionary) or str(ev.get("ev", "")) != "decide":
			continue
		var g: String = str(ev.get("goal", ""))
		var why: String = str(ev.get("why", ""))
		var tag: String = g if why == "" else "%s:%s" % [g, why]
		if tag == last:
			n += 1
			continue
		_goal_flow_push(parts, last, n)
		last = tag
		n = 1
	_goal_flow_push(parts, last, n)
	if parts.size() > 24:
		parts.resize(24)
		parts.append("…")
	return " → ".join(parts)

static func _goal_flow_push(parts: PackedStringArray, last: String, n: int) -> void:
	if last != "":
		parts.append("%s×%d" % [last, n] if n > 1 else last)

static func _goal_counts(events: Array) -> Dictionary:
	var out: Dictionary = {}
	for ev: Variant in events:
		if not (ev is Dictionary) or str(ev.get("ev", "")) != "decide":
			continue
		var g: String = str(ev.get("goal", ""))
		if g == "":
			continue
		out[g] = int(out.get(g, 0)) + 1
	return out

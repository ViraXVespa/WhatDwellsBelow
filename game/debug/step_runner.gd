extends RefCounted

## The flow runner (protocol/shot-protocol.md): loads a flow
## file's steps, runs them in order, writes flow.json into the
## frames directory, copies the last frame to the run's out path
## (pixels on), and prints the SHOT: result line the driver
## assesses. Ported from the demo's step_runner; the finish hook
## (the save guard) is the driver's, passed in the state dict.

const StepOps := preload("res://game/debug/step_ops.gd")

var _ops: Object


func _init() -> void:
	_ops = StepOps.new()


## A flow file is an object with header keys + `steps`, or a
## bare steps array. Returns {steps, header} or {} on failure
## (the error text rides in `err`).
static func load_steps(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return {"err": "cannot read steps file %s" % path}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_ARRAY:
		return {"steps": parsed, "header": {}}
	if typeof(parsed) == TYPE_DICTIONARY:
		var d := parsed as Dictionary
		return {"steps": d.get("steps", []), "header": d}
	return {"err": "steps file %s is not JSON steps" % path}


func run(st: Dictionary, steps: Array) -> Dictionary:
	var records: Array = []
	var failed := ""
	var index := 0
	for raw in steps:
		index += 1
		if typeof(raw) != TYPE_DICTIONARY:
			failed = "step %d is not an object" % index
			records.append({"i": index, "op": "?", "ok": false, "fail": failed})
			break
		var step := raw as Dictionary
		var problem := await _run_step(st, step)
		var record := {"i": index, "op": str(step.get("op", "?")), "ok": problem == ""}
		if problem != "":
			record["fail"] = problem
			failed = "step %d (%s): %s" % [index, str(step.get("op", "?")), problem]
		records.append(record)
		if problem != "":
			break
	return {"ok": failed == "", "fail": failed, "records": records}


## One step, with the repeat wrapper: {op:…, repeat:{max,
## until:{target,…assert fields…}}} re-runs the step until the
## until-assert passes or the cap is hit.
func _run_step(st: Dictionary, step: Dictionary) -> String:
	if not step.has("repeat"):
		return await _ops.call("run_op", st, step)
	var rep: Dictionary = step["repeat"]
	var inner := step.duplicate()
	inner.erase("repeat")
	var cap := int(rep.get("max", 10))
	var until: Dictionary = rep.get("until", {})
	for i in maxi(1, cap):
		var problem: String = str(await _ops.call("run_op", st, inner))
		if problem != "":
			return problem
		if until.is_empty():
			return ""
		var probe := {"op": "assert"}
		for key in until:
			probe[key] = until[key]
		if await _ops.call("run_op", st, probe) == "":
			return ""
	return "repeat: condition not met in %d tries" % cap


## Report the run: flow.json, the last-frame copy, the result
## line. `guard_check` (a Callable in st, the driver's save
## guard) runs before success is declared; its failure text
## fails the run. Returns the exit code.
func finish(st: Dictionary, result: Dictionary) -> int:
	var ok := bool(result["ok"])
	var fail := str(result["fail"])
	var guard: Variant = st.get("guard_check")
	if guard is Callable and (guard as Callable).is_valid():
		var guard_fail := str((guard as Callable).call())
		if guard_fail != "":
			ok = false
			fail = guard_fail
	var frames_dir := str(st["frames_dir"])
	var report := {"ok": ok, "fail": fail, "steps": result["records"],
			"frames": st["frames"], "checks": st["checks"]}
	if frames_dir != "":
		DirAccess.make_dir_recursive_absolute(
				ProjectSettings.globalize_path(frames_dir))
		var f := FileAccess.open(frames_dir.path_join("flow.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "\t"))
	var out := str(st["out"])
	if ok and not bool(st["nopix"]) and str(st["last_shot"]) != "" and frames_dir != "":
		var src := ProjectSettings.globalize_path(
				frames_dir.path_join(str(st["last_shot"])))
		if FileAccess.file_exists(src):
			# DirAccess.copy does not resolve a bare file name
			# against its directory in this engine version; the
			# absolute static form is the reliable one.
			DirAccess.copy_absolute(src, ProjectSettings.globalize_path(out))
	printerr("SHOT: ok=%s path=%s steps=%d frames=%d fail=%s" % [
		"true" if ok else "false", out, (result["records"] as Array).size(),
		(st["frames"] as Array).size(), fail])
	return 0 if ok else 1

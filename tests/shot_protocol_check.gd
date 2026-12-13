extends SceneTree

## Behavioural check for the GameRight shot protocol's game-side
## half (protocol/shot-protocol.md): the flag family's parsing
## edge cases (defaults, clamps, the seed convention, the scene
## mapping and its plain refusals), ref resolution over a node
## tree, the texts collection, the capture image pipeline, the
## save guard's signature, and a whole flow run through the step
## runner (pass and fail) with its flow.json report.
##
## The live end-to-end proof (GameRight's driver launching this
## game and assessing the runs) is the retest recorded in the PR
## that landed the protocol; this check is the headless,
## in-suite half.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/shot_protocol_check.gd
##
## Prints "WDB SHOT PROTOCOL CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise.
## Everything writes under user://shot_check/ — player saves are
## never touched.

const ShotArgs := preload("res://game/debug/shot_args.gd")
const ShotCapture := preload("res://game/debug/shot_capture.gd")
const StepRef := preload("res://game/debug/step_ref.gd")
const StepTexts := preload("res://game/debug/step_texts.gd")
const StepRunner := preload("res://game/debug/step_runner.gd")
const ShotDriver := preload("res://game/debug/shot_driver.gd")

var _failures: Array[String] = []


## A flow stand-in: StepRef only needs flow's current-space
## record, which is all this carries.
class FakeFlow:
	extends RefCounted
	var _current: Node


func _init() -> void:
	_run()


func _expect(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)


func _run() -> void:
	_check_args()
	await _check_refs_and_texts()
	_check_capture_pipeline()
	_check_guard_signature()
	await _check_runner()
	if _failures.is_empty():
		print("WDB SHOT PROTOCOL CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _check_args() -> void:
	# The artifact is the spellings' source: any problem it names
	# (missing, unstamped, a source gone) fails here in its own
	# plain words, and the parse cases below then read nothing.
	_expect(ShotArgs.problem() == "", "artifact: " + ShotArgs.problem())

	# Consumption proof: a renamed spelling table steers the
	# parse — the renamed flags read, the artifact's own spellings
	# stop reading. The driver follows the table, not this file's
	# memory of the protocol.
	var renamed := ShotArgs.spellings()
	renamed["<active>"] = "--renamed"
	renamed["seed"] = "--renamed-seed"
	var via_table := ShotArgs.parse(
			PackedStringArray(["--renamed", "--renamed-seed=42"]), renamed)
	_expect(bool(via_table["active"]) and int(via_table["seed"]) == 42,
			"artifact: a renamed table steers the parse")
	var via_artifact := ShotArgs.parse(
			PackedStringArray(["--gameright-shot", "--gameright-shot-seed=42"]),
			renamed)
	_expect(not bool(via_artifact["active"]) and int(via_artifact["seed"]) == 1,
			"artifact: the renamed table retires the old spellings")

	var bare := ShotArgs.parse(PackedStringArray(["--gameright-shot"]))
	_expect(bool(bare["active"]), "args: the bare flag activates the run")
	_expect(str(bare["scene"]) == "title", "args: no scene flag reads as title")
	_expect(int(bare["seed"]) == 1, "args: seed defaults to 1")
	_expect(int(bare["scale"]) == 100, "args: scale defaults to 100")
	_expect(int(bare["settle_ms"]) == 1000, "args: settle defaults to 1000")
	_expect(str(bare["out"]) == ShotArgs.DEFAULT_OUT, "args: default out path")
	_expect(bool(bare["hud"]), "args: hud defaults on")
	_expect(not bool(bare["nopix"]) and not bool(bare["texts"]),
			"args: nopix/texts default off")
	_expect(not bool(bare["has_pose"]), "args: no pose without px/pz")

	var full := ShotArgs.parse(PackedStringArray([
		"--gameright-shot", "--gameright-shot-scene=camp",
		"--gameright-shot-seed=0", "--gameright-shot-floor=3",
		"--gameright-shot-scale=250", "--gameright-shot-settle-ms=-5",
		"--gameright-shot-zoom=0.0", "--gameright-shot-hud=0",
		"--gameright-shot-width=1280", "--gameright-shot-height=720",
		"--gameright-shot-px=64", "--gameright-shot-pz=-12.5",
		"--gameright-shot-nopix=1", "--gameright-shot-texts=1",
		"--gameright-shot-aim=0", "--gameright-shot-dpr=2.0",
		"--gameright-shot-out=/tmp/x.png", "--gameright-shot-show=7",
		"--gameright-shot-steps=f.json", "--gameright-shot-frames=/tmp/f",
	]))
	_expect(str(full["scene"]) == "camp", "args: camp passes through")
	_expect(int(full["seed"]) == 1, "args: seed 0 reads as 1")
	_expect(int(full["floor"]) == 3, "args: floor reads")
	_expect(int(full["scale"]) == 100, "args: scale clamps to 100")
	_expect(int(full["settle_ms"]) == 0, "args: settle clamps at 0")
	_expect(is_equal_approx(float(full["zoom"]), 0.05), "args: zoom floors at 0.05")
	_expect(not bool(full["hud"]), "args: hud=0 hides")
	_expect(int(full["width"]) == 1280 and int(full["height"]) == 720,
			"args: window size reads")
	_expect(is_equal_approx(float(full["px"]), 64.0)
			and is_equal_approx(float(full["pz"]), -12.5), "args: pose reads")
	_expect(bool(full["has_pose"]), "args: pose present")
	_expect(bool(full["nopix"]) and bool(full["texts"]), "args: nopix/texts read")
	_expect(not bool(full["aim"]), "args: aim=0 reads")
	_expect(is_equal_approx(float(full["dpr"]), 2.0), "args: dpr reads")
	_expect(str(full["out"]) == "/tmp/x.png" and int(full["show"]) == 7,
			"args: out/show read")
	_expect(str(full["steps"]) == "f.json" and str(full["frames_dir"]) == "/tmp/f",
			"args: steps/frames read")

	_expect(str(ShotArgs.parse(PackedStringArray(
			["--gameright-shot-scene=weird"]))["scene"]) == "dungeon",
			"args: an unknown scene maps to dungeon (the driver's own mapping)")
	_expect(ShotArgs.scene_refused("splash") and ShotArgs.scene_refused("fs_gate"),
			"args: splash and fs_gate are the refused scenes")
	_expect(not ShotArgs.scene_refused("title") and not ShotArgs.scene_refused("camp")
			and not ShotArgs.scene_refused("dungeon"),
			"args: the real scenes are not refused")
	var junk := ShotArgs.parse(PackedStringArray(
			["--gameright-shot-seed=abc", "--gameright-shot-floor=x"]))
	_expect(int(junk["seed"]) == 1 and int(junk["floor"]) == 1,
			"args: unparsable numbers fall back")


func _check_refs_and_texts() -> void:
	var space := Control.new()
	space.name = "Space"
	var label := Label.new()
	label.name = "Title"
	label.text = "What Dwells Below"
	label.position = Vector2(10, 10)
	label.size = Vector2(300, 40)
	space.add_child(label)
	var button := Button.new()
	button.name = "PlayButton"
	button.text = "Play"
	button.position = Vector2(10, 60)
	button.size = Vector2(120, 36)
	space.add_child(button)
	root.add_child(space)
	await process_frame
	await process_frame

	var flow := FakeFlow.new()
	flow._current = space
	var ref := StepRef.new()
	ref.bind(flow, root, null)
	_expect(ref.resolve("host") == space, "ref: host is the current space")
	_expect(str(ref.resolve("host.name")) == "Space", "ref: property walk")
	_expect(ref.resolve("host.Title") == label, "ref: child walk by name")
	_expect(str(ref.resolve("host.Title.text")) == "What Dwells Below",
			"ref: nested property")
	_expect(ref.resolve("node:PlayButton") == button, "ref: node: root")
	_expect(ref.resolve("flow._current") == space, "ref: flow root")
	_expect(ref.resolve("host.Missing") == null, "ref: a miss is null, not a crash")
	_expect(StepRef.clean(2.0) == 2 and typeof(StepRef.clean(2.0)) == TYPE_INT,
			"ref: integral floats clean to ints")
	_expect(StepRef.clean({"v2": [3, 4]}) == Vector2(3, 4),
			"ref: v2 dicts clean to Vector2")
	_expect(ref.assign("host.Title.text", "Changed")
			and label.text == "Changed", "ref: assign walks to the leaf")

	var texts := StepTexts.new()
	var rows: Array = texts.collect(space)
	var pool := ""
	for row in rows:
		pool += str((row as Dictionary).get("text", "")) + "\n"
	_expect(pool.contains("Changed") and pool.contains("Play"),
			"texts: visible label and button rows are collected")
	_expect(not rows.is_empty() and float(rows[0].get("px", 0.0)) > 0.0,
			"texts: rows carry a pixel size")
	var cover := texts.cover(space)
	_expect((cover["rects"] as Array).size() >= 2,
			"texts: cover names the drawing leaves")
	space.queue_free()


func _check_capture_pipeline() -> void:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.6))
	var out := "user://shot_check/pipeline.png"
	var done := ShotCapture.finish_image(img, 50, out)
	_expect(bool(done.get("ok", false)), "capture: the pipeline writes")
	_expect(int(done.get("w", 0)) == 32 and int(done.get("h", 0)) == 16,
			"capture: scale halves the frame")
	_expect(int(done.get("bytes", 0)) > 0, "capture: bytes are counted")
	var empty := ShotCapture.finish_image(Image.new(), 100, out)
	_expect(not bool(empty.get("ok", true)), "capture: an empty frame refuses")


func _check_guard_signature() -> void:
	var dir := "user://shot_check/saves"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open(dir.path_join("profile.json"), FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	var driver := ShotDriver.new()
	var before := driver._signature(dir)
	_expect(before != "", "guard: a signature reads the tree")
	f = FileAccess.open(dir.path_join("profile.json"), FileAccess.WRITE)
	f.store_string("{\"changed\": true}")
	f.close()
	_expect(driver._signature(dir) != before,
			"guard: a changed save changes the signature")
	driver.free()


func _check_runner() -> void:
	var frames := "user://shot_check/frames"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(frames))
	var space := Node.new()
	space.name = "RunnerSpace"
	root.add_child(space)
	await process_frame
	var flow := FakeFlow.new()
	flow._current = space
	var ref := StepRef.new()
	ref.bind(flow, root, null)
	var st := {
		"tree": self, "ref": ref, "input": null, "texts": StepTexts.new(),
		"pose": null, "flow": flow, "frames_dir": frames,
		"dump_texts": false, "nopix": true, "scale": 100, "shot_count": 0,
		"frames": [], "checks": [], "last_shot": "",
		"out": "user://shot_check/last.png",
	}
	var runner := StepRunner.new()
	var passing: Dictionary = await runner.run(st, [
		{"op": "log", "msg": "hello"},
		{"op": "assert", "target": "host.name", "equals": "RunnerSpace"},
		{"op": "shot", "name": "only"},
	])
	_expect(bool(passing["ok"]), "runner: a sound flow passes (nopix shot included)")
	_expect((st["frames"] as Array) == ["01-only.png"],
			"runner: the frame is recorded")
	var code: int = runner.finish(st, passing)
	_expect(code == 0, "runner: finish reports success as exit 0")
	var report := FileAccess.get_file_as_string(frames.path_join("flow.json"))
	_expect(report.contains("\"ok\": true") or report.contains("\"ok\":true"),
			"runner: flow.json records the pass")

	var failing: Dictionary = await runner.run(st, [
		{"op": "assert", "target": "host.name", "equals": "Elsewhere"},
	])
	_expect(not bool(failing["ok"])
			and str(failing["fail"]).contains("step 1 (assert)"),
			"runner: a failed assert fails the flow with its step named")
	var refused: Dictionary = await runner.run(st, [{"op": "sweep"}])
	_expect(not bool(refused["ok"])
			and str(refused["fail"]).contains("sweep: needs a dungeon floor"),
			"runner: the sweep op refuses plainly")
	space.queue_free()

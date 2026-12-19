extends SceneTree

## Behavioural check for the shot protocol artifact
## (protocol/shot-protocol.md, CM-systems-shot-protocol;
## game/debug/shot_protocol.json — GameRight's emitted registry
## surface, GameRight #284/#477): the artifact loads clean, its
## spellings steer the parse, and a renamed spelling table —
## standing in for the next protocol rename — steers it instead.
## Split from tests/shot_protocol_check.gd, which sits at its
## caps baseline: artifact consumption is its own concern.
##
##   godot --headless --script tests/shot_artifact_check.gd
##
## Prints "WDB SHOT ARTIFACT CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise.

const ShotArgs := preload("res://game/debug/shot_args.gd")

var _failures: Array[String] = []


func _init() -> void:
	# Any problem the artifact names (missing, unstamped, a
	# source gone) fails here in its own plain words.
	_expect(ShotArgs.problem() == "", "artifact: " + ShotArgs.problem())

	# The artifact's own spellings read, through the table it
	# produced — activation included.
	var table := ShotArgs.spellings()
	_expect(not table.is_empty(), "artifact: the spelling table loads")
	_expect(ShotArgs.is_active(PackedStringArray(["--gameright-shot"])),
			"artifact: the activation flag reads")
	var cfg := ShotArgs.parse(PackedStringArray(
			["--gameright-shot", "--gameright-shot-seed=7"]))
	_expect(bool(cfg["active"]) and int(cfg["seed"]) == 7,
			"artifact: the artifact's spellings steer the parse")

	# Consumption proof: rename two spellings in a copy of the
	# table and the parse follows the copy — the renamed flags
	# read, the artifact's own spellings stop reading. The driver
	# follows the table, not a memory of the protocol in code.
	table["<active>"] = "--renamed"
	table["seed"] = "--renamed-seed"
	var via_table := ShotArgs.parse(
			PackedStringArray(["--renamed", "--renamed-seed=42"]), table)
	_expect(bool(via_table["active"]) and int(via_table["seed"]) == 42,
			"artifact: a renamed table steers the parse")
	var via_old := ShotArgs.parse(PackedStringArray(
			["--gameright-shot", "--gameright-shot-seed=42"]), table)
	_expect(not bool(via_old["active"]) and int(via_old["seed"]) == 1,
			"artifact: the renamed table retires the old spellings")

	if _failures.is_empty():
		print("WDB SHOT ARTIFACT CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)

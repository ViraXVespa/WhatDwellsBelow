extends SceneTree

## Behavioural check for the save service (design/systems/save.md,
## CM-systems-save).
##
## The Python suite (tests/test_save_system.py) validates the
## committed fixture DATA structurally (envelopes, checksums
## recomputed in Python); this script proves the service's
## behaviour: round-trips, atomic writes with rotating backups,
## fallback through the chain, golden saves loading clean, the
## append-only migration chain walking a v1 save to current with
## unknown keys preserved, the below-floor refusal, the
## unregistered store answering with its own status, and the
## playtest fixtures loading as isolated save roots.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/save_service_check.gd
##
## Prints "WDB SAVE CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All writes happen
## under user://save_check/ — player saves are never touched.

var _failures: Array[String] = []
var _loc: LocService


func _init() -> void:
	_loc = LocService.new()
	_round_trip_and_rotation()
	_fallback_chain()
	_golden_saves()
	_migration_chain()
	_version_floor()
	_playtest_fixtures()
	_run_state()
	_unregistered_store()
	if _failures.is_empty():
		print("WDB SAVE CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _service(root: String) -> SaveService:
	var service := SaveService.new(root)
	service.bind_loc(_loc)
	service.register_core_stores()
	return service


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	if dir == null:
		return
	for name in dir.get_directories():
		_copy_dir(from.path_join(name), to.path_join(name))
	for name in dir.get_files():
		if name.ends_with(".json"):
			var out := FileAccess.open(to.path_join(name), FileAccess.WRITE)
			out.store_string(FileAccess.get_file_as_string(from.path_join(name)))


func _corrupt(path: String, replacement: String) -> void:
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(replacement)
	out.close()


# --- Cases ----------------------------------------------------------

func _round_trip_and_rotation() -> void:
	var root := "user://save_check/round_trip"
	_wipe(root)
	var service := _service(root)
	_expect(service.store_ids() == ["character", "profile", "run"],
			"core roster registers exactly profile/character/run")
	var data := {"settings": {"language": "en", "last_seen_version": ""},
		"shared": {}, "marker": "one"}
	_expect(service.save_store("profile", data), "profile save succeeds")
	var loaded := service.load_store("profile")
	_expect(str(loaded["status"]) == "ok", "profile loads back ok")
	_expect(str(loaded["source"]) == "primary", "profile loads from primary")
	_expect(str((loaded["data"] as Dictionary).get("marker", "")) == "one",
			"round-trip preserves the written marker")
	# Two more saves rotate the backups; no temp file may remain.
	data["marker"] = "two"
	service.save_store("profile", data)
	data["marker"] = "three"
	service.save_store("profile", data)
	var dir := root.path_join("profile")
	_expect(not FileAccess.file_exists(dir.path_join("profile.json.tmp")),
			"atomic write leaves no temp file behind")
	_expect(FileAccess.file_exists(dir.path_join("profile.json.bak1")),
			"rotation produced .bak1")
	_expect(FileAccess.file_exists(dir.path_join("profile.json.bak2")),
			"rotation produced .bak2")
	var bak1: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(dir.path_join("profile.json.bak1")))
	_expect(str((bak1["data"] as Dictionary).get("marker", "")) == "two",
			".bak1 holds the previous generation")
	# Invalid data is refused at the door, never written.
	_expect(not service.save_store("profile", {"settings": "not-a-dict"}),
			"invalid data is refused on save")
	_expect(str(service.load_store("profile")["data"].get("marker", "")) == "three",
			"the refused save left the good save untouched")


func _fallback_chain() -> void:
	var root := "user://save_check/fallback"
	_wipe(root)
	var service := _service(root)
	for marker in ["one", "two", "three"]:
		service.save_store("profile",
				{"settings": {"language": "en"}, "shared": {}, "marker": marker})
	var base := root.path_join("profile").path_join("profile.json")
	_corrupt(base, "this is not json")
	var loaded := service.load_store("profile")
	_expect(str(loaded["status"]) == "ok", "corrupt primary still loads")
	_expect(str(loaded["source"]) == "bak1", "corrupt primary falls back to bak1")
	_expect(str((loaded["data"] as Dictionary).get("marker", "")) == "two",
			"fallback returns the last good generation")
	# The successful fallback healed the primary.
	_expect(str(service.load_store("profile")["source"]) == "primary",
			"a healed primary serves the next load")
	# Tamper with the data without fixing the checksum: the
	# checksum, not the parser, must catch it.
	var tampered := FileAccess.get_file_as_string(base).replace(
			"\"marker\": \"two\"", "\"marker\": \"evil\"")
	_corrupt(base, tampered)
	_corrupt(base + ".bak1", "garbage")
	loaded = service.load_store("profile")
	_expect(str(loaded["source"]) == "bak2",
			"checksum failure + corrupt bak1 falls back to bak2")
	_expect(str((loaded["data"] as Dictionary).get("marker", "")) == "one",
			"bak2 holds the oldest good generation")
	_corrupt(base, "garbage")
	_corrupt(base + ".bak1", "garbage")
	_corrupt(base + ".bak2", "garbage")
	loaded = service.load_store("profile")
	_expect(str(loaded["status"]) == "fresh",
			"every copy corrupt -> fresh state, not a crash")
	_expect(str(loaded["source"]) == "defaults",
			"fresh state is the store's defaults")


func _golden_saves() -> void:
	var root := "user://save_check/golden"
	_wipe(root)
	_copy_dir("res://tests/fixtures/saves/golden/profile", root.path_join("profile"))
	_copy_dir("res://tests/fixtures/saves/golden/character",
			root.path_join("characters/golden-delver"))
	# The golden files are named v1.json; the service reads <store>.json.
	DirAccess.rename_absolute(root.path_join("profile/v1.json"),
			root.path_join("profile/profile.json"))
	DirAccess.rename_absolute(root.path_join("characters/golden-delver/v1.json"),
			root.path_join("characters/golden-delver/character.json"))
	var service := _service(root)
	var profile := service.load_store("profile")
	_expect(str(profile["status"]) == "ok", "golden profile save loads")
	_expect((profile["data"] as Dictionary).has("future_shared_thing"),
			"golden profile keeps its unknown key through load")
	var character := service.load_store("character", "golden-delver")
	_expect(str(character["status"]) == "ok", "golden character save loads")
	_expect(str((character["data"] as Dictionary).get("name", "")) == "Golden Delver",
			"golden character is the golden delver")
	# The run golden shares its directory with the character golden;
	# stage it under its store name and load it too.
	_copy_dir("res://tests/fixtures/saves/golden/run",
			root.path_join("characters/golden-delver"))
	DirAccess.rename_absolute(root.path_join("characters/golden-delver/v1.json"),
			root.path_join("characters/golden-delver/run.json"))
	var run := service.load_store("run", "golden-delver")
	_expect(str(run["status"]) == "ok", "golden run save loads")
	_expect(bool((run["data"] as Dictionary).get("in_run", false)),
			"golden run is a run in progress")


func _widget_v1_to_v2(data: Dictionary) -> Dictionary:
	# Rename the one key v2 renamed; everything else — above all
	# the unknown keys — is carried through untouched.
	var out := data.duplicate(true)
	if out.has("old_name"):
		out["name"] = out["old_name"]
		out.erase("old_name")
	out["tier"] = 1
	return out


func _widget_v2_to_v3(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	out["level"] = 1
	return out


func _migration_chain() -> void:
	var root := "user://save_check/migration"
	_wipe(root)
	var service := SaveService.new(root)
	service.bind_loc(_loc)
	service.register_store("testwidget", SaveService.SCOPE_PROFILE, 3,
			{"name": "", "tier": 0, "level": 0},
			Callable(self, "_accept_all"))
	_expect(service.register_migration("testwidget", 1,
			Callable(self, "_widget_v1_to_v2")), "step v1->v2 registers")
	_expect(service.register_migration("testwidget", 2,
			Callable(self, "_widget_v2_to_v3")), "step v2->v3 registers")
	_expect(not service.register_migration("testwidget", 1,
			Callable(self, "_widget_v1_to_v2")),
			"a second step for the same version is refused (append-only)")
	_copy_dir("res://tests/fixtures/saves/golden/testwidget", root.path_join("profile"))
	DirAccess.rename_absolute(root.path_join("profile/v1.json"),
			root.path_join("profile/testwidget.json"))
	var loaded := service.load_store("testwidget")
	_expect(str(loaded["status"]) == "ok", "v1 golden migrates and loads")
	_expect(int(loaded["version"]) == 3, "migrated data is at the current version")
	var data: Dictionary = loaded["data"]
	_expect(str(data.get("name", "")) == "Widget", "the v2 rename landed")
	_expect(not data.has("old_name"), "the renamed key's old name is gone")
	_expect(int(data.get("tier", 0)) == 1 and int(data.get("level", 0)) == 1,
			"both steps ran, in order")
	_expect((data.get("mystery_key") as Dictionary).get("x") == 1,
			"the unknown key survived the whole chain untouched")
	# Commit only on success: the validated migration was written
	# back, so the on-disk envelope is now v3.
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			root.path_join("profile/testwidget.json")))
	_expect(int(on_disk.get("schema_version", 0)) == 3,
			"the migrated result was committed back to disk")


func _version_floor() -> void:
	var root := "user://save_check/floor"
	_wipe(root)
	var service := SaveService.new(root)
	service.bind_loc(_loc)
	service.register_store("testfloor", SaveService.SCOPE_PROFILE, 3,
			{"anything": false}, Callable(self, "_accept_all"), 2)
	_copy_dir("res://tests/fixtures/saves/golden/testfloor", root.path_join("profile"))
	DirAccess.rename_absolute(root.path_join("profile/v1.json"),
			root.path_join("profile/testfloor.json"))
	var path := root.path_join("profile/testfloor.json")
	var before := FileAccess.get_file_as_string(path)
	var loaded := service.load_store("testfloor")
	_expect(str(loaded["status"]) == "unsupported",
			"a save below the floor is refused, not loaded")
	_expect(int(loaded.get("found_version", 0)) == 1,
			"the refusal names the found version")
	_expect(service.refusal_message(loaded) != SaveService.REFUSAL_KEY,
			"the refusal is phrased through the localization door")
	_expect(FileAccess.get_file_as_string(path) == before,
			"the refused save is left on disk untouched")


func _playtest_fixtures() -> void:
	for fixture in ["progressed", "campaign"]:
		var root: String = "user://save_check/fixture_" + str(fixture)
		_wipe(root)
		_copy_dir("res://playtest/fixtures/" + fixture, root)
		var service := _service(root)
		_expect(str(service.load_store("profile")["status"]) == "ok",
				"%s fixture: profile loads" % fixture)
		var characters := service.list_characters()
		_expect(characters.size() == 1, "%s fixture: one character" % fixture)
		if characters.size() == 1:
			_expect(str(service.load_store("character", characters[0])["status"]) == "ok",
					"%s fixture: character loads" % fixture)
			_expect(str(service.load_store("run", characters[0])["status"]) == "ok",
					"%s fixture: run store loads" % fixture)
	var progressed := _service("user://save_check/fixture_progressed")
	_expect(progressed.has_active_run("progressed-delver"),
			"progressed fixture carries a resumable run")
	var campaign := _service("user://save_check/fixture_campaign")
	_expect(not campaign.has_active_run("campaign-delver"),
			"campaign fixture sits between runs")
	# The fresh fixture is an empty root: defaults, no files, and
	# crucially no interaction with the other fixtures' data.
	var fresh := _service("user://save_check/fixture_fresh")
	_expect(str(fresh.load_store("profile")["status"]) == "fresh",
			"fresh fixture loads as fresh defaults")
	_expect(fresh.list_characters().is_empty(),
			"fresh fixture has no characters")


func _run_state() -> void:
	var root := "user://save_check/run_state"
	_wipe(root)
	var service := _service(root)
	_expect(not service.has_active_run("delver-1"), "no run before one is saved")
	_expect(service.save_store("run", {
		"in_run": true,
		"floor": {"floor_number": 12, "generation": {"seed": 42}},
		"player": {"hp": 8},
		"run_inventory": {"items": ["placeholder"]},
	}, "delver-1"), "run state saves")
	_expect(service.has_active_run("delver-1"), "the saved run is resumable")
	var loaded := service.load_store("run", "delver-1")
	var floor: Dictionary = (loaded["data"] as Dictionary)["floor"]
	_expect(int(floor.get("floor_number", 0)) == 12,
			"the run's floor state round-trips")
	_expect(service.list_characters() == ["delver-1"],
			"the character appears in the roster")


## A store that was never registered has no defaults to hand
## out: the load answers with its own status, not a "fresh"
## dressed up over empty data (the contract load_store's doc
## states). Every composed caller registers first, so this is
## the contract's edge, pinned directly.
func _unregistered_store() -> void:
	var root := "user://save_check/unregistered"
	_wipe(root)
	var service := _service(root)
	var loaded := service.load_store("no-such-store")
	_expect(str(loaded.get("status", "")) == "unregistered",
			"an unregistered store loads with its own status")
	_expect((loaded["data"] as Dictionary).is_empty(),
			"an unregistered store hands out no data")
	_expect(int(loaded.get("version", -1)) == 0,
			"an unregistered store conforms to no version")
	_expect(not (loaded["problems"] as Array).is_empty(),
			"the unregistered load names its problem")
	_expect(not service.problems().is_empty(),
			"the unregistered load is recorded on the service")


func _accept_all(_data: Dictionary) -> Array[String]:
	return []

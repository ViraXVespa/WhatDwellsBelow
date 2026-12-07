extends SceneTree

## Behavioural check for the character roster plumbing
## (design/ui/character-creation.md, CM-ui-character-creation).
##
## The Python suite (tests/test_roster_system.py) guards the shape
## structurally; this script proves the behaviour against real
## SaveService stores on disk: create / list / select / delete
## round-trips, record-shape validation, the suggested-name
## fallback, id uniqueness for same-named characters, no aliasing
## between two characters' campaigns, deletion leaving the profile
## and the other characters untouched, and the below-floor refusal
## surfacing through selection in plain words.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/roster_service_check.gd
##
## Prints "WDB ROSTER CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise. All writes happen
## under user://roster_check/ — player saves are never touched.

const ROOT := "user://roster_check"

var _failures: Array[String] = []
var _loc: LocService
var _game_data: GameDataService


func _init() -> void:
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_wipe(ROOT)
	_create_list_round_trip()
	_record_validation()
	_suggested_names_and_unique_ids()
	_no_aliasing()
	_deletion()
	_below_floor_refusal()
	_wipe(ROOT)
	if _failures.is_empty():
		print("WDB ROSTER CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _save() -> SaveService:
	var service := SaveService.new(ROOT)
	service.bind_loc(_loc)
	service.register_core_stores()
	return service


func _roster(save: SaveService) -> RosterService:
	var roster := RosterService.new()
	roster.bind(save, _game_data)
	return roster


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


## Create persists a real record; a fresh service pair over the
## same root lists it back — the roster is the stores, not memory.
func _create_list_round_trip() -> void:
	var save := _save()
	var roster := _roster(save)
	var appearance := {
		"subject_ids": ["hair-long", "face-keen"],
		"choices": {"hair-long": {"colour": "black"}},
	}
	var created := roster.create_character("Ada Delver", "sword-and-shield", appearance)
	_expect(str(created.get("status", "")) == "ok", "create: Ada was refused")
	var ada_id := str(created.get("character_id", ""))
	_expect(ada_id == "ada-delver", "create: unexpected id %s" % ada_id)
	var record: Dictionary = created.get("record", {})
	_expect(str(record.get("name", "")) == "Ada Delver", "create: name not recorded")
	_expect(str(record.get("starting_configuration", "")) == "sword-and-shield",
			"create: starting configuration not recorded")
	var customization: Dictionary = record.get("customization", {})
	_expect(customization.get("subject_ids", []) == ["hair-long", "face-keen"],
			"create: appearance subject ids not recorded")
	_expect((customization.get("choices", {}) as Dictionary).has("hair-long"),
			"create: appearance choices not recorded")
	# The settled minimum: no appearance content at all is valid.
	var minimal := roster.create_character("Bo", "longbow")
	_expect(str(minimal.get("status", "")) == "ok",
			"create: the minimal record (name + configuration) was refused")
	# A fresh pair of services over the same root sees both.
	var fresh := _roster(_save())
	var summaries := fresh.characters()
	_expect(summaries.size() == 2, "list: expected 2 characters, got %d" % summaries.size())
	var ada: Dictionary = {}
	for summary in summaries:
		if str(summary["id"]) == ada_id:
			ada = summary
	_expect(str(ada.get("name", "")) == "Ada Delver", "list: Ada's name did not round-trip")
	_expect(str(ada.get("status", "")) == "ok", "list: Ada's status is not ok")
	_expect(not bool(ada.get("has_active_run", true)), "list: Ada should have no active run")
	_expect(fresh.has_character(ada_id), "list: has_character lost Ada")
	_expect(not fresh.has_character("nobody"), "list: has_character invented a character")


## The record-shape rules refuse bad picks and create nothing.
func _record_validation() -> void:
	var roster := _roster(_save())
	var before := roster.characters().size()
	var bad_config := roster.create_character("Cas", "banana")
	_expect(str(bad_config.get("status", "")) == "invalid",
			"validate: an unsettled configuration was accepted")
	var bad_subject := roster.create_character("Cas", "longbow",
			{"subject_ids": [7], "choices": {}})
	_expect(str(bad_subject.get("status", "")) == "invalid",
			"validate: a non-string subject id was accepted")
	var stray_choice := roster.create_character("Cas", "longbow",
			{"subject_ids": ["hair-long"], "choices": {"face-keen": {"x": 1}}})
	_expect(str(stray_choice.get("status", "")) == "invalid",
			"validate: a choice for an unlisted subject was accepted")
	var flat_choice := roster.create_character("Cas", "longbow",
			{"subject_ids": ["hair-long"], "choices": {"hair-long": "black"}})
	_expect(str(flat_choice.get("status", "")) == "invalid",
			"validate: a non-dictionary choice was accepted")
	_expect(roster.characters().size() == before,
			"validate: a refused create still made a character")
	# validate_record itself: a hand-built good record passes.
	var good := {"name": "Dee", "starting_configuration": "greatstaff",
		"customization": {"subject_ids": [], "choices": {}}}
	_expect(roster.validate_record(good).is_empty(),
			"validate: a well-formed record failed validation")


## Empty names take the suggested fallback; shared names take
## suffixed ids — names may repeat, ids never do.
func _suggested_names_and_unique_ids() -> void:
	var roster := _roster(_save())
	var nameless := roster.create_character("   ", "great-axe")
	_expect(str(nameless.get("status", "")) == "ok", "names: a blank name was refused")
	var given := str((nameless.get("record", {}) as Dictionary).get("name", ""))
	_expect(RosterService.FALLBACK_NAMES.has(given),
			"names: the fallback gave '%s', not a suggested name" % given)
	var first := roster.create_character("Twin", "great-axe")
	var second := roster.create_character("Twin", "greatstaff")
	_expect(str(first.get("character_id", "")) != str(second.get("character_id", "")),
			"names: two same-named characters share an id")
	_expect(str(second.get("character_id", "")) == "twin-2",
			"names: the second Twin's id is %s, not twin-2"
					% str(second.get("character_id", "")))


## Two characters' campaigns never alias: writes through one
## character's session never appear in the other's stores, and a
## session's accessors hand out copies, not its live state.
func _no_aliasing() -> void:
	var save := _save()
	var roster := _roster(save)
	var a_id := str(roster.create_character("Alias A", "great-axe").get("character_id", ""))
	var b_id := str(roster.create_character("Alias B", "longbow").get("character_id", ""))
	var a_selected := roster.select_character(a_id)
	var b_selected := roster.select_character(b_id)
	_expect(str(a_selected.get("status", "")) == "ok", "alias: A would not select")
	_expect(str(b_selected.get("status", "")) == "ok", "alias: B would not select")
	var a_session: CampaignSession = a_selected.get("session")
	var b_session: CampaignSession = b_selected.get("session")
	_expect(a_session.character_id() == a_id and b_session.character_id() == b_id,
			"alias: a session opened for the wrong character")
	_expect(str(a_session.character_data().get("name", "")) == "Alias A",
			"alias: A's session carries B's record")
	# Mutating a handed-out copy changes nothing inside the session.
	var copy := a_session.character_data()
	copy["name"] = "Impostor"
	_expect(str(a_session.character_data().get("name", "")) == "Alias A",
			"alias: a mutated copy rewrote the session's record")
	# A run begun and saved through B leaves A's run store fresh.
	b_session.begin_run(4)
	_expect(b_session.save_campaign(save), "alias: B's campaign failed to save")
	var a_run := save.load_store("run", a_id)
	_expect(not bool((a_run["data"] as Dictionary).get("in_run", true)),
			"alias: B's run leaked into A's run store")
	var b_run := save.load_store("run", b_id)
	_expect(bool((b_run["data"] as Dictionary).get("in_run", false)),
			"alias: B's run did not persist to B's store")
	_expect(str(roster.select_character("nobody").get("status", "")) == "missing",
			"alias: selecting a missing character did not say so")


## Deletion removes exactly one character: its stores are gone,
## the other character's record is byte-identical, the profile is
## untouched, and the live character is protected by the guard.
func _deletion() -> void:
	var save := _save()
	var roster := _roster(save)
	_expect(save.save_store("profile", {"settings": {"language": "en",
			"last_seen_version": ""}, "shared": {}, "roster_check_marker": "keep"}),
			"delete: profile marker write failed")
	var keep_id := str(roster.create_character("Keeper", "great-axe").get("character_id", ""))
	var drop_id := str(roster.create_character("Dropper", "longbow").get("character_id", ""))
	var keep_before: Dictionary = save.load_store("character", keep_id)["data"]
	var guarded := roster.delete_character(keep_id, keep_id)
	_expect(str(guarded.get("status", "")) == "active",
			"delete: the active character was not protected")
	_expect(roster.has_character(keep_id), "delete: the guard still removed the character")
	var removed := roster.delete_character(drop_id, keep_id)
	_expect(str(removed.get("status", "")) == "ok", "delete: Dropper was not removed")
	_expect(not roster.has_character(drop_id), "delete: Dropper is still listed")
	var gone := save.load_store("character", drop_id)
	_expect(str(gone.get("status", "")) == "fresh",
			"delete: Dropper's record store survived deletion")
	_expect(not DirAccess.dir_exists_absolute(
			ROOT.path_join("characters").path_join(drop_id)),
			"delete: Dropper's store directory survived deletion")
	var keep_after: Dictionary = save.load_store("character", keep_id)["data"]
	_expect(keep_after == keep_before, "delete: the other character's record changed")
	var profile := save.load_store("profile")
	_expect(str((profile["data"] as Dictionary).get("roster_check_marker", "")) == "keep",
			"delete: the profile store was touched")
	var missing := roster.delete_character("nobody")
	_expect(str(missing.get("status", "")) == "missing",
			"delete: a missing character did not say so")


## A below-floor campaign refuses plainly at selection: the
## refusal is the save service's localized message, the character
## is still listed (marked unsupported), and no session opens.
func _below_floor_refusal() -> void:
	var save := _save()
	var roster := _roster(save)
	var data := {"id": "floored", "name": "Floored", "starting_configuration": "longbow",
		"customization": {}, "created_with_version": ""}
	var envelope := SaveService.make_envelope("character", 0, data)
	var path := ROOT.path_join("characters").path_join("floored").path_join("character.json")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(JSON.stringify(envelope, "\t"))
	out.close()
	var summaries := roster.characters()
	var floored: Dictionary = {}
	for summary in summaries:
		if str(summary["id"]) == "floored":
			floored = summary
	_expect(str(floored.get("status", "")) == "unsupported",
			"floor: the below-floor character is not marked unsupported in the roster")
	var selected := roster.select_character("floored")
	_expect(str(selected.get("status", "")) == "unsupported",
			"floor: selection did not refuse the below-floor campaign")
	_expect(str(selected.get("refusal", "")) == _loc.text(SaveService.REFUSAL_KEY),
			"floor: the refusal is not the localized plain-words message")
	_expect(not selected.has("session"), "floor: a refused selection still opened a session")
	_expect(int(selected.get("found_version", -1)) == 0
			and int(selected.get("min_supported", -1)) == 1,
			"floor: the refusal lost the version facts")

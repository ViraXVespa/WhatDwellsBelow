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
## and the other characters untouched, deletion freeing the slot
## for reuse (no residue of the id anywhere under the save root,
## the same name retaking the same id), and the below-floor
## refusal surfacing through selection in plain words.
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
	_deletion_frees_the_slot()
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


## Deletion frees the slot completely — the property Vira asked
## to have proven (2026-12-07): after a character is deleted,
## nothing anywhere still holds its id, and the same name can be
## created again in the same session, retaking the same base id,
## so a deleted character can never lock a player out of a slot.
##
## The audit behind this section: a character's existence is
## recorded in exactly one place — its directory under
## characters/, which holds every character-scope store (record,
## run, and any domain store registered later: the save service's
## one path rule puts them all there) plus their rotating
## backups and temp files. The profile store's writers (settings,
## input binds) never record a character id — no roster list, no
## counter, no last-selected id. The campaign session and the
## domain services hold ids in memory only. The roster keeps no
## cache: every listing is read back from the stores on disk.
## There is no roster-size cap anywhere for deletion to hand
## back, and the id suffix counter derives from the on-disk
## listing, so a freed id — base or suffixed — is reusable the
## moment the directory is gone.
func _deletion_frees_the_slot() -> void:
	var save := _save()
	var roster := _roster(save)
	# A full store set with the backup chain populated: re-save
	# the record and the campaign so .bak1/.bak2 exist on disk.
	var created := roster.create_character("Slot Cycle", "great-axe")
	_expect(str(created.get("status", "")) == "ok", "slot: the first create was refused")
	var slot_id := str(created.get("character_id", ""))
	_expect(slot_id == "slot-cycle", "slot: unexpected first id %s" % slot_id)
	var record: Dictionary = created.get("record", {})
	for i in 3:
		_expect(save.save_store("character", record, slot_id),
				"slot: record re-save %d failed" % i)
	var selected := roster.select_character(slot_id)
	_expect(str(selected.get("status", "")) == "ok", "slot: the character would not select")
	var session: CampaignSession = selected.get("session")
	session.begin_run(3)
	_expect(session.save_campaign(save), "slot: the campaign failed to save")
	_expect(session.save_campaign(save), "slot: the campaign re-save failed")
	var slot_dir := ROOT.path_join("characters").path_join(slot_id)
	for leaf in ["character.json", "character.json.bak1", "character.json.bak2",
			"run.json", "run.json.bak1"]:
		_expect(FileAccess.file_exists(slot_dir.path_join(leaf)),
				"slot: expected %s on disk before deletion" % leaf)
	# Delete (the session is dropped, as return-to-title drops
	# it), then scan the WHOLE save root: no path and no file's
	# contents may still name the deleted id, profile included.
	session = null
	var removed := roster.delete_character(slot_id)
	_expect(str(removed.get("status", "")) == "ok", "slot: the delete was refused")
	var residue := _residue_of(slot_id)
	_expect(residue.is_empty(),
			"slot: residue of %s survived deletion: %s" % [slot_id, residue])
	_expect(not roster.has_character(slot_id), "slot: the deleted character is still listed")
	# Same session, same name: the base id itself comes back —
	# the slot was freed, not merely vacated under a suffix.
	var recreated := roster.create_character("Slot Cycle", "longbow")
	_expect(str(recreated.get("status", "")) == "ok", "slot: the recreate was refused")
	_expect(str(recreated.get("character_id", "")) == slot_id,
			"slot: the recreate took id %s, not the freed %s"
					% [str(recreated.get("character_id", "")), slot_id])
	# The recreated character is fully usable: select, run, save.
	var reselected := roster.select_character(slot_id)
	_expect(str(reselected.get("status", "")) == "ok", "slot: the recreate would not select")
	var new_session: CampaignSession = reselected.get("session")
	new_session.begin_run(1)
	_expect(new_session.save_campaign(save), "slot: the recreated campaign failed to save")
	new_session = null
	# Delete a second time: the id is just as gone, and a fresh
	# pair of services over the same root reports no problems.
	var removed_again := roster.delete_character(slot_id)
	_expect(str(removed_again.get("status", "")) == "ok", "slot: the second delete was refused")
	_expect(_residue_of(slot_id).is_empty(),
			"slot: residue of %s survived the second deletion" % slot_id)
	var third := roster.create_character("Slot Cycle", "greatstaff")
	_expect(str(third.get("character_id", "")) == slot_id,
			"slot: the third create did not retake the freed id")
	var fresh_save := _save()
	var fresh := _roster(fresh_save)
	_expect(fresh.has_character(slot_id), "slot: a fresh roster lost the recreated character")
	_expect(fresh_save.problems().is_empty(),
			"slot: a fresh save service reports problems after the cycle: %s"
					% [fresh_save.problems()])
	# Suffix slots free too: with pair and pair-2 both present,
	# deleting either one makes exactly its own id available again.
	var pair_one := str(roster.create_character("Pair", "great-axe").get("character_id", ""))
	var pair_two := str(roster.create_character("Pair", "longbow").get("character_id", ""))
	_expect(pair_one == "pair" and pair_two == "pair-2",
			"slot: unexpected pair ids %s / %s" % [pair_one, pair_two])
	_expect(str(roster.delete_character(pair_one).get("status", "")) == "ok",
			"slot: deleting pair was refused")
	_expect(str(roster.create_character("Pair", "greatstaff").get("character_id", "")) == "pair",
			"slot: the freed base id was not retaken while pair-2 lives")
	_expect(str(roster.delete_character(pair_two).get("status", "")) == "ok",
			"slot: deleting pair-2 was refused")
	_expect(str(roster.create_character("Pair", "wand-and-tome").get("character_id", "")) == "pair-2",
			"slot: the freed suffix id was not retaken")
	# No hidden cap: a batch created, fully deleted, and created
	# again never meets a refusal — cycles do not accumulate.
	for cycle in 2:
		var batch: Array[String] = []
		for display_name in ["Batch A", "Batch B", "Batch C", "Batch D", "Batch E"]:
			var made := roster.create_character(display_name, "great-axe")
			_expect(str(made.get("status", "")) == "ok",
					"slot: batch create refused %s in cycle %d" % [display_name, cycle])
			batch.append(str(made.get("character_id", "")))
		for character_id in batch:
			_expect(str(roster.delete_character(character_id).get("status", "")) == "ok",
					"slot: batch delete refused %s in cycle %d" % [character_id, cycle])


## Every trace of `needle` under the save root: directory and
## file paths that contain it, and files whose text contains it.
## An empty result is the proof a deleted id is fully gone.
func _residue_of(needle: String) -> Array[String]:
	var found: Array[String] = []
	_scan_residue(ROOT, needle, found)
	return found


func _scan_residue(path: String, needle: String, found: Array[String]) -> void:
	if path.contains(needle):
		found.append("path: " + path)
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_scan_residue(path.path_join(name), needle, found)
	for name in dir.get_files():
		var file_path := path.path_join(name)
		if file_path.contains(needle):
			found.append("path: " + file_path)
		if FileAccess.get_file_as_string(file_path).contains(needle):
			found.append("contents: " + file_path)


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

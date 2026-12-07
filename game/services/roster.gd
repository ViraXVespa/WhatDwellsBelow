class_name RosterService
extends RefCounted

## The character roster (design/ui/character-creation.md, "one flow
## family — title → characters → creator"; design/systems/save.md,
## "one profile, multiple characters"; CM-ui-character-creation).
##
## Profile-level plumbing over the save service: create, list,
## select, and delete the profile's characters. This is NOT the
## creator — the Phase 9 flow builds the assembly UI on top of
## these operations when the paperdoll system lands. What lives
## here is everything that flow (and the title and hub roster
## homes) needs from the system layer:
##
## - A character is created as a RECORD in its own "character"
##   store: a name, the starting configuration picked at creation
##   (combat.md's settled six, validated against the game-data
##   layer's starting_configurations set), and the appearance
##   record — a list of DepthDriver subject ids plus the chosen
##   variant/tunable values per subject (character-creation.md,
##   "the character record"). Never baked art: the assembled
##   appearance is re-derived from the export + this record.
##   Until customization subjects actually flow, a record is valid
##   with NO appearance content — name + starting configuration
##   are the settled minimum.
## - The roster keeps no index of its own. The characters ARE
##   their store sets under the save service (save.md: each
##   character's campaign is its own stores), enumerated through
##   the save service — a second roster list in the profile store
##   would be a copy that can drift from the stores it indexes.
##   Nothing is shared between characters: creating, selecting,
##   or deleting one never reads or writes another's stores.
## - Selection opens the campaign session through the lifecycle
##   the flow layer owns (CampaignSession.open — the same entry
##   the title → hub leg uses when a character is chosen;
##   boot-and-flow.md: the session is created at character choice
##   and destroyed at return-to-title). A below-floor campaign is
##   refused plainly through the save service's refusal, surfaced
##   here, never half-opened and never silently replaced.
## - Deletion removes the character's whole store set through the
##   save service and nothing else. save.md owns deletion
##   semantics per menus-and-hud.md but specifies no mechanics;
##   the conservative reading implemented here: deletion is total
##   for that character (record, run, every domain store, and
##   their backups), touches neither the profile nor any other
##   character, and refuses the character whose campaign session
##   is live (the caller passes its id; return to title first).
##   Deletion frees the slot for reuse, and that is verified
##   behaviour, not an assumption: a character's existence is
##   recorded only in its own store directory (the profile never
##   names a character id, and the roster holds no cache or
##   count), so once the directory is removed the same name can
##   be created again in the same session and retakes the same
##   id — base or suffixed. tests/roster_service_check.gd proves
##   the full create → delete → recreate cycle and scans the
##   whole save root for any residue of a deleted id.

## The appearance record's shape inside the character store's
## "customization" dictionary: a list of DepthDriver subject ids,
## and the chosen variant/tunable values keyed by subject id.
const APPEARANCE_SUBJECT_IDS := "subject_ids"
const APPEARANCE_CHOICES := "choices"

## Suggested delver names (character-creation.md, "name entry":
## typing is skippable — a generated/suggested fallback is always
## offered, so no player is blocked on a keyboard). The roster
## owns this list the way the bind table owns the binds: it is
## structural data for one system's behaviour, offered through
## suggest_name(), never typed by hand at a call site.
const FALLBACK_NAMES: Array[String] = [
	"Bram", "Odile", "Fenwick", "Sella", "Corin", "Maud",
	"Tibalt", "Wren", "Osric", "Petra", "Hob", "Ysolde",
]

var _save: SaveService
var _game_data: GameDataService
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the two things it works through:
## the save service (the stores) and the game-data service (the
## settled starting configurations a record is validated against).
func bind(save: SaveService, game_data: GameDataService) -> void:
	_save = save
	_game_data = game_data


func problems() -> Array[String]:
	return _problems.duplicate()


# --- Listing ------------------------------------------------------------

## The roster: one summary per character on the profile, in
## character-id order. A summary is the character record's display
## facts plus its store status — "ok", "fresh" (a directory with
## no readable record yet), or "unsupported" (a below-floor save:
## the character is listed, and selecting it surfaces the refusal;
## it is never silently dropped from the roster).
func characters() -> Array[Dictionary]:
	var summaries: Array[Dictionary] = []
	if _save == null:
		_add_problem("roster used before bind()")
		return summaries
	for character_id in _save.list_characters():
		var result := _save.load_store("character", character_id)
		var data: Dictionary = result.get("data", {})
		summaries.append({
			"id": character_id,
			"name": str(data.get("name", "")),
			"starting_configuration": str(data.get("starting_configuration", "")),
			"status": str(result.get("status", "")),
			"has_active_run": _save.has_active_run(character_id),
		})
	return summaries


func has_character(character_id: String) -> bool:
	if _save == null:
		return false
	return _save.list_characters().has(character_id)


# --- Creation -------------------------------------------------------------

## The settled starting configuration ids (combat.md), read from
## the game-data layer's named set — the one source for what a
## creation pick may be.
func configuration_ids() -> Array[String]:
	var ids: Array[String] = []
	if _game_data == null:
		_add_problem("roster used before bind()")
		return ids
	var set_data := _game_data.get_set("starting_configurations")
	for entry in set_data.get("configurations", []):
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			ids.append(str(entry["id"]))
	return ids


## Create a character and persist its record. `appearance` is the
## appearance record's content — {"subject_ids": [...],
## "choices": {subject_id: {...}}} — and may be omitted entirely
## (the settled minimum is name + starting configuration).
## An empty name is not an error: the suggested-name fallback
## fills it (typing is skippable, by design).
##
## Returns a Dictionary:
##   status: "ok" | "invalid" | "failed"
##   character_id / record: on "ok"
##   problems: the validation failures on "invalid" (returned to
##   the caller, not recorded as service problems — an invalid
##   pick is a normal outcome the creation flow answers, not a
##   system fault)
func create_character(display_name: String, starting_configuration: String,
		appearance: Dictionary = {}) -> Dictionary:
	if _save == null or _game_data == null:
		_add_problem("roster used before bind()")
		return {"status": "failed", "problems": ["roster used before bind()"]}
	var name := display_name.strip_edges()
	if name.is_empty():
		name = suggest_name()
	var record := {
		"id": "",
		"name": name,
		"starting_configuration": starting_configuration,
		"customization": _appearance_record(appearance),
		"created_with_version": _game_version(),
	}
	var failures := validate_record(record)
	if not failures.is_empty():
		return {"status": "invalid", "problems": failures}
	var character_id := _fresh_character_id(name)
	record["id"] = character_id
	if not _save.save_store("character", record, character_id):
		_add_problem("character record failed to persist: %s" % character_id)
		return {"status": "failed", "character_id": character_id,
			"problems": ["the character record failed to persist"]}
	return {"status": "ok", "character_id": character_id, "record": record}


## The record-shape rules, in one place (the creation flow and
## the tests both lean on them): a non-empty name; a starting
## configuration from the settled set; an appearance record whose
## subject ids are non-empty strings, whose choices are keyed by
## subjects in the list, and whose per-subject values are
## dictionaries of variant/tunable choices.
func validate_record(record: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	if str(record.get("name", "")).strip_edges().is_empty():
		failures.append("a character record needs a name")
	var configuration := str(record.get("starting_configuration", ""))
	if not configuration_ids().has(configuration):
		failures.append("starting configuration '%s' is not one of the settled configurations"
				% configuration)
	var customization: Variant = record.get("customization", {})
	if typeof(customization) != TYPE_DICTIONARY:
		failures.append("the appearance record must be a dictionary")
		return failures
	var subject_ids: Variant = (customization as Dictionary).get(APPEARANCE_SUBJECT_IDS, [])
	if typeof(subject_ids) != TYPE_ARRAY:
		failures.append("the appearance record's subject ids must be a list")
		return failures
	var id_set: Dictionary = {}
	for subject_id in (subject_ids as Array):
		if typeof(subject_id) != TYPE_STRING or str(subject_id).is_empty():
			failures.append("appearance subject ids must be non-empty strings")
			return failures
		id_set[str(subject_id)] = true
	var choices: Variant = (customization as Dictionary).get(APPEARANCE_CHOICES, {})
	if typeof(choices) != TYPE_DICTIONARY:
		failures.append("the appearance record's choices must be a dictionary")
		return failures
	for subject_id in (choices as Dictionary).keys():
		if not id_set.has(str(subject_id)):
			failures.append("choices name subject '%s', which is not in the appearance list"
					% str(subject_id))
		if typeof((choices as Dictionary)[subject_id]) != TYPE_DICTIONARY:
			failures.append("the choices for subject '%s' must be a dictionary" % str(subject_id))
	return failures


## A suggested name from the fallback list, preferring one no
## current character uses: the rotation starts at the roster size
## so consecutive suggestions differ.
func suggest_name() -> String:
	var used: Dictionary = {}
	var count := 0
	for summary in characters():
		used[str(summary["name"])] = true
		count += 1
	var start := count % FALLBACK_NAMES.size()
	for i in FALLBACK_NAMES.size():
		var candidate := FALLBACK_NAMES[(start + i) % FALLBACK_NAMES.size()]
		if not used.has(candidate):
			return candidate
	return FALLBACK_NAMES[start]


# --- Selection --------------------------------------------------------------

## Select a character: the roster-level door onto the campaign
## session lifecycle (CampaignSession.open — the same entry flow's
## title → hub leg uses; a surface that moves by legs passes the
## chosen id to the leg instead of holding this session itself).
##
## Returns a Dictionary:
##   status: "ok" | "missing" | "unsupported" | "failed"
##   session: the opened CampaignSession, on "ok"
##   refusal: the plain-words refusal (through the localization
##   door, via the save service) on "unsupported" — a below-floor
##   campaign refuses plainly; it is never half-opened.
func select_character(character_id: String) -> Dictionary:
	if _save == null:
		_add_problem("roster used before bind()")
		return {"status": "failed", "problems": ["roster used before bind()"]}
	if not has_character(character_id):
		return {"status": "missing", "character_id": character_id}
	for store_id in ["character", "run"]:
		var result := _save.load_store(store_id, character_id)
		if str(result.get("status", "")) == "unsupported":
			return {"status": "unsupported", "character_id": character_id,
				"refusal": _save.refusal_message(result),
				"found_version": int(result.get("found_version", 0)),
				"min_supported": int(result.get("min_supported", 0))}
	var session := CampaignSession.open(_save, character_id)
	if session == null:
		_add_problem("campaign session refused to open for %s" % character_id)
		return {"status": "failed", "character_id": character_id,
			"problems": ["the campaign session refused to open"]}
	return {"status": "ok", "character_id": character_id, "session": session}


## The plain-words refusal for a character whose campaign is
## below the supported floor, or "" when the character can be
## entered. This mirrors select_character's store check without
## opening a session: a surface that moves by legs (the roster
## home) asks this before running the leg, so the refusal is
## shown on the surface instead of the leg failing out of sight.
## The refusal itself is the save service's, phrased through the
## localization door — the same words select_character surfaces.
func refusal_for(character_id: String) -> String:
	if _save == null:
		_add_problem("roster used before bind()")
		return ""
	if not has_character(character_id):
		return ""
	for store_id in ["character", "run"]:
		var result := _save.load_store(store_id, character_id)
		if str(result.get("status", "")) == "unsupported":
			return _save.refusal_message(result)
	return ""


# --- Deletion -----------------------------------------------------------------

## Delete a character: its whole store set, and nothing else (see
## the header for the conservative semantics this implements).
## `active_character_id` is the character whose campaign session
## is live, when the caller has one: deleting that character is
## refused — return to title (which destroys the session) first.
##
## Returns a Dictionary with status:
##   "ok" | "missing" | "active" | "failed"
func delete_character(character_id: String, active_character_id: String = "") -> Dictionary:
	if _save == null:
		_add_problem("roster used before bind()")
		return {"status": "failed", "problems": ["roster used before bind()"]}
	if not has_character(character_id):
		return {"status": "missing", "character_id": character_id}
	if not active_character_id.is_empty() and character_id == active_character_id:
		return {"status": "active", "character_id": character_id}
	if not _save.delete_character_data(character_id):
		return {"status": "failed", "character_id": character_id,
			"problems": ["the character's data could not be fully removed"]}
	return {"status": "ok", "character_id": character_id}


# --- Internals ------------------------------------------------------------------

## Normalize caller-provided appearance content into the record's
## shape, filling the two halves the caller omitted. (Validation
## of the result is validate_record's job, not this one's.)
func _appearance_record(appearance: Dictionary) -> Dictionary:
	var subject_ids: Variant = appearance.get(APPEARANCE_SUBJECT_IDS, [])
	var choices: Variant = appearance.get(APPEARANCE_CHOICES, {})
	return {
		APPEARANCE_SUBJECT_IDS: subject_ids.duplicate() \
			if typeof(subject_ids) == TYPE_ARRAY else subject_ids,
		APPEARANCE_CHOICES: choices.duplicate(true) \
			if typeof(choices) == TYPE_DICTIONARY else choices,
	}


## A unique, save-safe character id derived from the name: the
## name slugified to the save service's id alphabet, with a
## numeric suffix when the slug is taken. Ids are storage keys,
## not display text — two characters may share a name, never an id.
func _fresh_character_id(display_name: String) -> String:
	var slug := ""
	var last_was_dash := true
	for ch in display_name.to_lower():
		if ("abcdefghijklmnopqrstuvwxyz0123456789-_".contains(ch)):
			slug += ch
			last_was_dash = ch == "-"
		elif not last_was_dash:
			slug += "-"
			last_was_dash = true
	slug = slug.trim_suffix("-")
	if slug.is_empty():
		slug = "delver"
	var taken: Dictionary = {}
	for existing in _save.list_characters():
		taken[existing] = true
	if not taken.has(slug):
		return slug
	var n := 2
	while taken.has("%s-%d" % [slug, n]):
		n += 1
	return "%s-%d" % [slug, n]


## The game version a record was created under (version.json at
## the repo root; "" when unreadable — the field is provenance,
## never a save-format signal, per save.md).
func _game_version() -> String:
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://version.json"))
	if typeof(parsed) == TYPE_DICTIONARY:
		return str((parsed as Dictionary).get("version", ""))
	return ""


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("RosterService: " + problem)

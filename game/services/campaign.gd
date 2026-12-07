class_name CampaignSession
extends RefCounted

## The campaign session (design/systems/boot-and-flow.md, "Run state
## is scoped to the campaign session", CM-systems-campaign).
##
## One session object per chosen character: flow creates it when a
## character is chosen (the title → hub leg) and destroys it at
## return-to-title or character switch. It holds the character's
## LIVE campaign state — above all the run state — while the save
## service persists it (save.md: the resumable run a campaign
## carries lives in the run store; the live state is the session's).
##
## Sessions can never alias, structurally: a session is a distinct
## object per character, it deep-copies everything it loads, its
## accessors hand out copies, and flow holds exactly one session at
## a time (a second cannot be opened over the first — see flow.gd).
## Run state is never a longer-lived singleton: when the session is
## destroyed, the live state goes with it.

var _character_id: String = ""
var _character: Dictionary = {}
var _run: Dictionary = {}
var _last_outcome: String = ""


## Open the session for a character: load the character record and
## the run store through the save service's normal discipline.
## Returns null when a store refuses (a below-floor save) — the
## caller surfaces the refusal; a session is never half-opened.
static func open(save: SaveService, character_id: String) -> CampaignSession:
	var character_result := save.load_store("character", character_id)
	if str(character_result.get("status", "")) == "unsupported":
		return null
	var run_result := save.load_store("run", character_id)
	if str(run_result.get("status", "")) == "unsupported":
		return null
	var session := CampaignSession.new()
	session._character_id = character_id
	session._character = (character_result["data"] as Dictionary).duplicate(true)
	if str(session._character.get("id", "")) == "":
		session._character["id"] = character_id
	session._run = (run_result["data"] as Dictionary).duplicate(true)
	return session


func character_id() -> String:
	return _character_id


## The character record (a copy — mutating it does not touch the
## session; write back through the save seam at a leg).
func character_data() -> Dictionary:
	return _character.duplicate(true)


## The live run state (a copy, same rule as character_data()).
func run_data() -> Dictionary:
	return _run.duplicate(true)


func is_run_active() -> bool:
	return bool(_run.get("in_run", false))


func current_floor() -> int:
	var floor_state: Dictionary = _run.get("floor", {})
	return int(floor_state.get("floor_number", 0))


## Mark the run begun at a floor (the hub → dungeon leg calls this
## before its save seam, so the persisted run state is the run
## actually being entered).
func begin_run(floor_number: int) -> void:
	_run["in_run"] = true
	var floor_state: Dictionary = (_run.get("floor", {}) as Dictionary).duplicate(true)
	floor_state["floor_number"] = floor_number
	_run["floor"] = floor_state


## Advance the run one floor (the next-floor leg); returns the new
## floor number.
func advance_floor() -> int:
	var next := current_floor() + 1
	var floor_state: Dictionary = (_run.get("floor", {}) as Dictionary).duplicate(true)
	floor_state["floor_number"] = next
	_run["floor"] = floor_state
	return next


## Close the run out (the run-end leg). `outcome` is the run's end
## condition — "extracted", "death", or "dispel" (boot-and-flow.md's
## leg 4); the recap presentation that consumes it lands with the
## menus, the outcome is recorded here so it survives the leg.
func end_run(outcome: String) -> void:
	_run["in_run"] = false
	_last_outcome = outcome


func last_outcome() -> String:
	return _last_outcome


## Replace the live run state wholesale (a copy is taken). Legs use
## this to roll the session back when a save seam fails after the
## state was advanced: a failed leg never leaves the live state
## ahead of what is persisted.
func replace_run(data: Dictionary) -> void:
	_run = data.duplicate(true)


## Persist the campaign through the save service: the character
## record and the run state, each in its own store. This is the
## save seam legs call — the save service's own API, invoked by
## flow at the seam, never a global save verb on a hub.
func save_campaign(save: SaveService) -> bool:
	var ok := save.save_store("character", _character, _character_id)
	ok = save.save_store("run", _run, _character_id) and ok
	return ok

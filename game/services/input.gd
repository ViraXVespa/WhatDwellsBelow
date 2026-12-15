class_name InputService
extends Node

## Input service (design/systems/input.md, CM-systems-input;
## roster: design/systems/boot-and-flow.md).
##
## Owns the input system as a service: it constructs the three
## facades screens call — Pad (device mode, aim, tab deltas),
## Binds (collect/apply/register/reset), Prompts (glyphs and
## labels for the current scheme) — plus the rebind capture
## state machine, and it is the one node that touches the event
## stream: every event (device or synthetic) is noted by Pad,
## offered to capture BEFORE any menu handler sees it, and used
## to teach the letter-fit the player's keyboard layout.
##
## Binds persist in the profile store through the save service
## (profile data key "binds": the collect() rows) — no parallel
## save path. The composer constructs this service, binds the
## save + localization leaves, and adds it to the tree; spaces
## receive it through their setup() like every other service.
##
## Modal state crosses exactly one seam: flow calls
## set_modal_open() (boot-and-flow.md). Input never polls a
## global for it, and nothing in the input layer loads UI, world,
## or other service code — the facades are handed down, never
## fetched.

var _binds := Binds.new()
var _pad := Pad.new()
var _prompts := Prompts.new()
var _capture := RebindCapture.new()
var _save: SaveService
var _loc: LocService


## The composer hands the service the save + localization leaves:
## binds persist through the save service's profile store, and
## action labels resolve through the one string door (the table
## names label KEYS; label() below is the only place they meet).
func bind(save: SaveService, loc: LocService) -> void:
	_save = save
	_loc = loc
	_prompts.bind(_pad)
	_capture.bind(_binds)
	_binds.changed = Callable(self, "_persist_binds")
	_binds.register()
	_load_binds()


# --- The facades --------------------------------------------------------

func pad() -> Pad:
	return _pad


func binds() -> Binds:
	return _binds


func prompts() -> Prompts:
	return _prompts


func capture() -> RebindCapture:
	return _capture


## An action's player-facing label, through the localization
## door: the Controls page lists rows by this, never by the
## table's raw label key.
func label(action: String) -> String:
	var key := BindTable.label_key(action)
	if key == "" or _loc == null:
		return action
	return _loc.text(key)


# --- The modal seam -------------------------------------------------------

## Flow's modal stack reports through here (boot-and-flow.md):
## world actions block, look mode clears, tab deltas arm.
func set_modal_open(open: bool) -> void:
	_pad.set_menu_open(open)


func modal_open() -> bool:
	return _pad.menu_open()


# --- The playtester seam ----------------------------------------------------

## Synthetic input enters here (design/systems/state-packets.md):
## the event is parsed into the engine's input stream exactly
## as a device event, so it flows through this service's _input,
## the InputMap, and every facade indistinguishably from real
## hardware. There is no test-only input path, and none may be
## added — the player never knows a tester exists.
func inject_event(event: InputEvent) -> void:
	Input.parse_input_event(event)


# --- Event flow ---------------------------------------------------------------

## Capture takes the next input before any menu handler: it is
## fed first, and a consumed event is marked handled here, ahead
## of the tree's GUI handling. Pad notes every event (device
## mode follows the last-used input), and key presses teach the
## letter-fit.
func _input(event: InputEvent) -> void:
	if _capture.feed(event):
		get_viewport().set_input_as_handled()
		return
	_pad.note_event(event)
	_binds.learn_letter(event)


func _process(delta: float) -> void:
	_pad.tick(delta)
	_prompts.tick(delta)


# --- Persistence (profile store, through the save service) ---------------------

func _load_binds() -> void:
	if _save == null:
		return
	var result := _save.load_store("profile")
	if str(result.get("status", "")) != "ok":
		return
	var stored: Variant = (result["data"] as Dictionary).get("binds", {})
	if typeof(stored) == TYPE_DICTIONARY:
		var rows: Variant = (stored as Dictionary).get("rows", [])
		if typeof(rows) == TYPE_ARRAY:
			_binds.apply(rows as Array)


func _persist_binds() -> void:
	if _save == null:
		return
	var result := _save.load_store("profile")
	var data: Dictionary = (result.get("data", {}) as Dictionary).duplicate(true)
	data["binds"] = {"rows": _binds.collect()}
	_save.save_store("profile", data)

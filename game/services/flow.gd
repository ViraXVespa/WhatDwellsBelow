class_name FlowService
extends Node

## Flow coordination (design/systems/boot-and-flow.md,
## CM-systems-flow).
##
## Flow owns exactly: which space is showing, the LEGS between
## spaces, the MODAL STACK over the current space, and the
## loader/transition overlay. It is a designed seam, not a hub — it
## holds no settings, no profile data, and no other system's state.
## The one piece of state scoped to it is the campaign session,
## whose lifecycle the doc settles here: created when a character
## is chosen, destroyed at return-to-title or character switch,
## handed to spaces through the same setup() injection as every
## other service.
##
## Spaces are the hybrid split of architecture §12: structured
## spaces are authored scenes (main menu, hub, character creator);
## generated content (the dungeon floor) is built in code by the
## dungeon builder.

signal space_changed(space_id: String)
signal leg_started(leg_id: String)
signal leg_step(leg_id: String, step: String)
signal leg_finished(leg_id: String, ok: bool)
signal modal_stack_changed(depth: int)

const MENU_SCENE := "res://game/spaces/main_menu.tscn"
const HUB_SCENE := "res://game/spaces/hub.tscn"
const CHARACTER_SCENE := "res://game/spaces/character_creator.tscn"

## The closed leg set (boot-and-flow.md): exactly these five.
const LEG_TITLE_TO_HUB := "title_to_hub"
const LEG_HUB_TO_DUNGEON := "hub_to_dungeon"
const LEG_NEXT_FLOOR := "next_floor"
const LEG_RUN_END := "run_end"
const LEG_TO_TITLE := "to_title"

## Run-end outcomes (leg 4): extraction, death, or "Dispel".
const OUTCOME_EXTRACTED := "extracted"
const OUTCOME_DEATH := "death"
const OUTCOME_DISPEL := "dispel"

## A leg's warm-up is bounded (boot-and-flow.md: "Waits are
## bounded. A leg that cannot complete in bounded time is a bug to
## surface, never a hang to sit in."). The demo's wait_scene cap,
## carried: 240 frames.
const MAX_WARMUP_FRAMES := 240

## The leg step discipline, in order, with the loader weights each
## step carries: cover → save at the seam → build/load → warm-up →
## reveal.
const LEG_STEPS: Array[Dictionary] = [
	{"name": "cover", "weight": 1.0},
	{"name": "save", "weight": 2.0},
	{"name": "build", "weight": 3.0},
	{"name": "warm_up", "weight": 2.0},
	{"name": "reveal", "weight": 2.0},
]

var _host: Node
var _loc: LocService
var _save: SaveService
var _current: Node = null
var _current_id: String = ""
var _session: CampaignSession = null
var _loader: FlowLoader
var _modal_stack: Array[Dictionary] = []
var _leg_in_progress: String = ""
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The boot scene calls this once. `host` is the node spaces are
## parented to; services are passed in, never fetched from a global.
func bind(host: Node, loc: LocService) -> void:
	_host = host
	_loc = loc
	_loader = FlowLoader.new()
	add_child(_loader)


## The composer hands flow the save service: legs persist through
## it at their save seams (the save service's own API, called at
## flow seams — the named replacement for the demo's global save
## verbs).
func bind_save(save: SaveService) -> void:
	_save = save


func current_space() -> String:
	return _current_id


func problems() -> Array[String]:
	return _problems.duplicate()


# --- Boot and title-family space shows (not legs) --------------------
#
# Boot lands on the title directly — there is no leg into the first
# space. The character creator is part of the title flow family
# (design/ui/character-creation.md: title → characters → creator is
# one flow family), reached and left within the title's orbit, so
# it is shown, not legged to. Everything else moves by legs, below.

func show_main_menu() -> void:
	_install("main_menu", _instantiate(MENU_SCENE))
	space_changed.emit("main_menu")


func show_character_creator() -> void:
	_install("character_creator", _instantiate(CHARACTER_SCENE))
	space_changed.emit("character_creator")


# --- The campaign session ---------------------------------------------

func campaign_session() -> CampaignSession:
	return _session


func has_campaign() -> bool:
	return _session != null


# --- Legs ---------------------------------------------------------------

## Leg 1, title → hub: a character is chosen; the campaign session
## is created (the leg's seam action — the stores load through the
## save service), then the hub builds. Fails if a session is
## already active: character switch goes through leg 5 first, so
## two campaigns can never overlap.
func leg_title_to_hub(character_id: String) -> bool:
	if _session != null:
		_add_problem("leg %s: a campaign session is already active for %s"
				% [LEG_TITLE_TO_HUB, _session.character_id()])
		return false
	var seam := func() -> bool:
		_session = CampaignSession.open(_save, character_id)
		return _session != null
	var ok := await _run_leg(LEG_TITLE_TO_HUB, "hub", seam,
			func() -> Node: return _instantiate(HUB_SCENE))
	if not ok:
		_session = null
	return ok


## Leg 2, hub → dungeon: descend at the chosen floor. The save seam
## guarantees the campaign is saved before the floor builds —
## entering the dungeon saves, always, at the seam. The floor
## itself is built behind the dungeon-builder seam (the real
## generator replaces the placeholder there, not here).
func leg_hub_to_dungeon(floor_number: int) -> bool:
	if _session == null:
		_add_problem("leg %s: no campaign session" % LEG_HUB_TO_DUNGEON)
		return false
	if _current_id != "hub":
		_add_problem("leg %s: the descent starts from the hub, not %s"
				% [LEG_HUB_TO_DUNGEON, _current_id])
		return false
	var seam := func() -> bool:
		var before := _session.run_data()
		_session.begin_run(floor_number)
		if _session.save_campaign(_save):
			return true
		_session.replace_run(before)
		return false
	return await _run_leg(LEG_HUB_TO_DUNGEON, "dungeon", seam,
			func() -> Node: return DungeonBuilder.build_floor(_loc))


## Leg 3, next floor: within a run. The run state advances and is
## saved at the seam before the next floor builds.
func leg_next_floor() -> bool:
	if _session == null or not _session.is_run_active():
		_add_problem("leg %s: no run in progress" % LEG_NEXT_FLOOR)
		return false
	if _current_id != "dungeon":
		_add_problem("leg %s: floors advance in the dungeon, not %s"
				% [LEG_NEXT_FLOOR, _current_id])
		return false
	var seam := func() -> bool:
		var before := _session.run_data()
		_session.advance_floor()
		if _session.save_campaign(_save):
			return true
		_session.replace_run(before)
		return false
	return await _run_leg(LEG_NEXT_FLOOR, "dungeon", seam,
			func() -> Node: return DungeonBuilder.build_floor(_loc))


## Leg 4, run end: extraction, death, or "Dispel" → hub. The run
## closes out and the campaign is saved at the seam. (The recap
## presentation sits between the dungeon and the hub when the
## menus land — design/ui/menus-and-hud.md owns it; the leg's
## destination is the hub, and the outcome rides the session.)
func leg_run_end(outcome: String) -> bool:
	if _session == null or not _session.is_run_active():
		_add_problem("leg %s: no run in progress" % LEG_RUN_END)
		return false
	if _current_id != "dungeon":
		_add_problem("leg %s: a run ends in the dungeon, not %s"
				% [LEG_RUN_END, _current_id])
		return false
	var seam := func() -> bool:
		var before := _session.run_data()
		_session.end_run(outcome)
		if _session.save_campaign(_save):
			return true
		_session.replace_run(before)
		return false
	return await _run_leg(LEG_RUN_END, "hub", seam,
			func() -> Node: return _instantiate(HUB_SCENE))


## Leg 5, any → title: the campaign session is destroyed. The seam
## persists the campaign first (a run in progress stays resumable —
## save.md: run state persists); the session is destroyed only when
## the leg completes, so a failed leg never strands the player
## without their campaign.
func leg_to_title() -> bool:
	var seam := func() -> bool:
		if _session == null:
			return true
		return _session.save_campaign(_save)
	var ok := await _run_leg(LEG_TO_TITLE, "main_menu", seam,
			func() -> Node: return _instantiate(MENU_SCENE))
	if ok:
		_session = null
	return ok


## The leg runner: every leg follows the same step discipline, in
## order — cover → save at the seam → build/load → warm-up →
## reveal — under the flow-owned loader. `seam` is the leg's save
## step (an invalid Callable skips it: the leg has nothing to
## persist); `build` produces the destination space. A step that
## fails ends the leg: the cover lifts, the problem is recorded,
## the current space stays where it was, and the leg returns false.
## Nothing here can hang: the only wait is the bounded warm-up.
func _run_leg(leg_id: String, target_id: String, seam: Callable, build: Callable) -> bool:
	if _save == null:
		_add_problem("leg %s: flow has no save service bound" % leg_id)
		return false
	if _leg_in_progress != "":
		_add_problem("leg %s requested while leg %s is in progress" % [leg_id, _leg_in_progress])
		return false
	_leg_in_progress = leg_id
	leg_started.emit(leg_id)
	_loader.begin(leg_id, LEG_STEPS)
	leg_step.emit(leg_id, "cover")
	_loader.advance("cover")
	var ok := true
	if seam.is_valid():
		leg_step.emit(leg_id, "save")
		ok = bool(seam.call())
		if not ok:
			_add_problem("leg %s: the save seam failed" % leg_id)
		else:
			_loader.advance("save")
	if ok:
		leg_step.emit(leg_id, "build")
		var built: Variant = build.call()
		if not (built is Node):
			_add_problem("leg %s: the build step produced no space" % leg_id)
			ok = false
		else:
			_loader.advance("build")
			_install(target_id, built)
			leg_step.emit(leg_id, "warm_up")
			ok = await _warm_up(leg_id, built)
			if ok:
				_loader.advance("warm_up")
	if ok:
		leg_step.emit(leg_id, "reveal")
		_loader.finish()
		space_changed.emit(target_id)
	else:
		_loader.cancel()
	_leg_in_progress = ""
	leg_finished.emit(leg_id, ok)
	return ok


## Bounded warm-up: the built space gets at most MAX_WARMUP_FRAMES
## frames to be in the tree and settled. Past the bound the leg
## fails with the problem recorded — surfaced, never hung.
func _warm_up(leg_id: String, node: Node) -> bool:
	if get_tree() == null:
		_add_problem("leg %s: flow is not inside the tree" % leg_id)
		return false
	var frames := 0
	while is_instance_valid(node) and not node.is_inside_tree() and frames < MAX_WARMUP_FRAMES:
		await get_tree().process_frame
		frames += 1
	if not is_instance_valid(node):
		_add_problem("leg %s: the built space was freed during warm-up" % leg_id)
		return false
	if not node.is_inside_tree():
		_add_problem("leg %s: the built space never entered the tree within %d frames"
				% [leg_id, MAX_WARMUP_FRAMES])
		return false
	# One settle frame, so the space's _ready has run before reveal.
	await get_tree().process_frame
	if not is_instance_valid(node):
		_add_problem("leg %s: the built space was freed during warm-up" % leg_id)
		return false
	return true


# --- The modal stack ----------------------------------------------------
#
# Flow owns which space is showing and which modal is over it —
# one stack (boot-and-flow.md). Menus and overlays register their
# layers here; nothing else keeps a private "a menu is up" flag
# (the demo's App.ui_open is ditched, this is its replacement).
#
# THE SEAM FOR INPUT: the input service reads modal state through
# exactly this surface — any_modal_open(), modal_depth(),
# current_modal() — per design/systems/input.md ("Modal state
# reaches input through one seam"). Input gating, look-mode
# suppression, and HUD hiding read the stack here, never a polled
# global. Flow tracks layer identity; the layer nodes themselves
# stay owned by the menus that made them.

## Register a modal layer over the current space. Ids are unique
## on the stack: re-registering an id that is already up is
## refused (a menu opening twice is a bug to surface, not a stack
## entry to duplicate).
func push_modal(modal_id: String, layer: Node = null) -> bool:
	if modal_id.is_empty():
		_add_problem("a modal layer was registered with no id")
		return false
	for entry in _modal_stack:
		if str(entry["id"]) == modal_id:
			_add_problem("modal layer already on the stack: %s" % modal_id)
			return false
	_modal_stack.append({"id": modal_id, "layer": layer})
	modal_stack_changed.emit(_modal_stack.size())
	return true


## Pop the top modal layer; returns its id ("" when none is up).
func pop_modal() -> String:
	if _modal_stack.is_empty():
		return ""
	var entry: Dictionary = _modal_stack.pop_back()
	modal_stack_changed.emit(_modal_stack.size())
	return str(entry["id"])


## Remove a specific layer wherever it sits (a menu closing out of
## order); returns whether it was on the stack.
func close_modal(modal_id: String) -> bool:
	for i in _modal_stack.size():
		if str(_modal_stack[i]["id"]) == modal_id:
			_modal_stack.remove_at(i)
			modal_stack_changed.emit(_modal_stack.size())
			return true
	return false


## The top modal layer's id, or "" when no modal is up.
func current_modal() -> String:
	if _modal_stack.is_empty():
		return ""
	return str(_modal_stack[_modal_stack.size() - 1]["id"])


func modal_depth() -> int:
	return _modal_stack.size()


func any_modal_open() -> bool:
	return not _modal_stack.is_empty()


func modal_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in _modal_stack:
		ids.append(str(entry["id"]))
	return ids


# --- Space plumbing -----------------------------------------------------

func _instantiate(scene_path: String) -> Node:
	var packed := load(scene_path) as PackedScene
	return packed.instantiate()


func _install(space_id: String, node: Node) -> void:
	if _current != null:
		_current.queue_free()
	_current = node
	_current_id = space_id
	if node.has_method("setup"):
		node.call("setup", self, _loc)
	if _session != null and node.has_method("setup_campaign"):
		node.call("setup_campaign", _session)
	_host.add_child(node)


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("FlowService: " + problem)

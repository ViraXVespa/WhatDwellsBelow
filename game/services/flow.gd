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
## The run-end leg's recap is up (the screen itself, so smokes and
## checks can drive its skip/confirm seam, as the demo's did).
signal recap_presented(screen: RecapScreen)
## The boot sequence's screens, as they are presented (the
## screens themselves, so the boot smoke can walk the sequence
## through their own skip/continue seams — the recap pattern).
signal fs_gate_presented(screen: FsGateScreen)
signal splash_presented(screen: SplashScreen)

const MENU_SCENE := "res://game/spaces/main_menu.tscn"
const HUB_SCENE := "res://game/spaces/hub.tscn"
const CHARACTER_SCENE := "res://game/spaces/character_creator.tscn"
const SPLASH_SCENE := "res://game/spaces/splash.tscn"
const FS_GATE_SCENE := "res://game/spaces/fs_gate.tscn"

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
var _progression: ProgressionService
var _gathering: GatheringService
var _quests: QuestService
var _story: StoryService
var _dialogue: DialogueService
var _combat: CombatService
var _inventory: InventoryService
var _making: MakingService
var _hub: HubService
var _roster: RosterService
var _settings: SettingsService
var _input: InputService
var _bug_report: BugReportService
var _last_recap_summary: Dictionary = {}
var _current: Node = null
var _current_id: String = ""
var _staged: Node = null
var _staged_id: String = ""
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


## The composer hands flow the progression service: the title →
## hub leg opens it on the chosen character and attaches the
## session (pending run XP lives in the session's run state, so
## the attachment is what lets grants land during a run), the
## descent legs note each entered floor into its deepest-floor
## record at their save seams, and the run-end leg resolves the
## run through it at its save seam. Flow owns none of
## progression's state — it drives the lifecycle the session's
## own lifecycle dictates, nothing more.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## The composer hands flow the gathering service: it holds no
## store of its own to open — its lifecycle is the session
## attachment progression's pattern sets. The title → hub leg
## attaches it to the fresh session (its venue and its loadout
## lock read the run state from there), and return to title
## detaches it and clears the locked loadout. Without the
## attachment the composed instance reads venue "hub" forever:
## yields would never land AT RISK, gathering XP would bank
## permanently mid-run, and the loadout lock would never
## refuse once a run has started — a silent wrong-venue
## failure, the class the venue discipline exists to prevent.
func bind_gathering(gathering: GatheringService) -> void:
	_gathering = gathering


## The composer hands flow the quest service: flow drives the
## quest unit's lifecycle at the leg seams that own each door —
## open_character at character choice (leg 1), note_delve_started
## at the descent (leg 2), note_delve_ended at run end (leg 4),
## close_character at return to title (leg 5). The board in the
## hub renders the unit this lifecycle keeps open.
func bind_quests(quests: QuestService) -> void:
	_quests = quests


## The composer hands flow the story service: the title → hub
## leg opens the character's story state (the progression
## flags and the interaction log the condition evaluator
## judges) at the same choice, and return to title closes it.
## It opens before the dialogue runtime that evaluates
## through it.
func bind_story(story: StoryService) -> void:
	_story = story


## The composer hands flow the dialogue service: its state
## (choices, visits, pool rotation) rides the same lifecycle —
## opened at character choice, after the story state its
## conditions read, and closed at return to title. The
## dialogue box composes over the open service through the
## dialogue() handover below.
func bind_dialogue(dialogue: DialogueService) -> void:
	_dialogue = dialogue


## The composer hands flow the combat service: flow drives its
## lifecycle at the same seams as progression's — the title →
## hub leg opens combat on the chosen character (its loadout
## assembles from the character record's starting
## configuration, read through the roster handover, and its
## grants bind the progression the same leg opened), and
## return to title closes it. Spaces reach the open core
## through the combat() handover below.
func bind_combat(combat: CombatService) -> void:
	_combat = combat


## The composer hands flow the inventory service: flow drives
## its lifecycle at the same seams as the quest unit's — the
## title → hub leg opens it on the chosen character and return
## to title closes it. The pause shell's Inventory page renders
## the bag this lifecycle keeps open; until it was bound, the
## live composition never opened the service and the page could
## only render its no-delver state.
func bind_inventory(inventory: InventoryService) -> void:
	_inventory = inventory


## The composer hands flow the making service: its recipes
## store rides the same lifecycle — opened at character choice,
## after the inventory it draws inputs from and lands outputs
## in, and closed at return to title.
func bind_making(making: MakingService) -> void:
	_making = making


## The composer hands flow the hub service: Vylenheim's growth
## state rides the same lifecycle, opened last of the domain
## stores at character choice — its open re-asserts the built
## state's inventory effects, so the inventory it writes
## through must already be open on the same character — and
## closed at return to title.
func bind_hub(hub: HubService) -> void:
	_hub = hub


## The composer hands flow the roster, settings, and input
## services — not for flow's own use (flow holds none of their
## state), but for the handover to spaces: the title and the hub
## compose their screens (the roster home, the notice board, the
## title's Settings and Updates layers) over these services, and
## a space is handed exactly the coordinator that installed it.
## The getters below are that handover, nothing more.
func bind_roster(roster: RosterService) -> void:
	_roster = roster


func bind_settings(settings: SettingsService) -> void:
	_settings = settings


func bind_input(input: InputService) -> void:
	_input = input


## The report client rides the same handover: the title's
## Settings layer composes its Report Bug form over it, as the
## pause shell does through the composer's own wiring.
func bind_bug_report(bug_report: BugReportService) -> void:
	_bug_report = bug_report


func roster() -> RosterService:
	return _roster


func quests() -> QuestService:
	return _quests


func story() -> StoryService:
	return _story


func dialogue() -> DialogueService:
	return _dialogue


func combat() -> CombatService:
	return _combat


func inventory() -> InventoryService:
	return _inventory


func making() -> MakingService:
	return _making


func hub_service() -> HubService:
	return _hub


func settings_service() -> SettingsService:
	return _settings


func input_service() -> InputService:
	return _input


func bug_report_service() -> BugReportService:
	return _bug_report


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

## The boot sequence (design/content/audio-visual-splash.md,
## CM-ui-splash): boot → splash → title, with the web fullscreen
## gate inserted before the splash when it still wants to show
## (web builds only, once per browser session; desktop and Xbox
## feature-tag builds skip the gate). Boot calls this; each
## screen's finish hands to the next show. show_main_menu()
## below stays the title's own show — the legs, the smokes, and
## the shot driver reach it as they always have.
func show_boot_sequence() -> void:
	if FsGateScreen.wants_to_show():
		show_fs_gate()
	else:
		show_splash()


func show_fs_gate() -> void:
	var gate := _instantiate(FS_GATE_SCENE) as FsGateScreen
	gate.finished.connect(show_splash)
	_install("fs_gate", gate)
	fs_gate_presented.emit(gate)
	space_changed.emit("fs_gate")


func show_splash() -> void:
	var splash := _instantiate(SPLASH_SCENE) as SplashScreen
	splash.finished.connect(show_main_menu)
	_install("splash", splash)
	splash_presented.emit(splash)
	space_changed.emit("splash")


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
		if _session == null:
			return false
		# Progression opens on the same choice and attaches to the
		# session, so the run's at-risk XP has somewhere to live
		# from the first descent on. A refused progression store
		# refuses the choice, exactly as a refused session does.
		if _progression != null:
			if not _progression.open_character(character_id):
				return false
			_progression.attach_session(_session)
		# Gathering attaches to the same session: its venue
		# and loadout lock read the run state from it, so the
		# composed instance is never callable unattached.
		if _gathering != null:
			_gathering.attach_session(_session)
		# The quest unit opens on the same choice: the hub's
		# notice board renders it, and the run-end door below
		# expects it open. A refused quest store refuses the
		# choice the same way.
		if _quests != null:
			if not _quests.open_character(character_id):
				return false
		# The story state opens on the same choice: the flags
		# and interaction log the condition evaluator judges
		# are this character's facts, loaded before anything
		# can ask what their story allows.
		if _story != null:
			if not _story.open_character(character_id):
				return false
		# The dialogue state opens after it: conversations
		# read the story state their lines' conditions judge,
		# and the runtime's own facts (choices, visits, pool
		# rotation) are per-character like every domain's.
		if _dialogue != null:
			if not _dialogue.open_character(character_id):
				return false
		# Combat opens on the same choice: the delver takes the
		# field in the hub (the practice yard is its host there),
		# with the loadout the character record's starting
		# configuration assembles. A refused loadout refuses the
		# choice the same way.
		if _combat != null:
			if not _combat.open_character(character_id,
					_character_record(character_id), _progression):
				return false
		# The inventory opens on the same choice: the pause
		# shell's Inventory page renders the bag it keeps open,
		# and the gathering and making systems move their goods
		# through its doors from the first hub moment on.
		if _inventory != null:
			if not _inventory.open_character(character_id):
				return false
		# The making systems open on the same choice, after the
		# inventory their crafts draw from and land in.
		if _making != null:
			if not _making.open_character(character_id):
				return false
		# Vylenheim's growth state opens last: its open
		# re-asserts the built state's inventory effects, which
		# needs the inventory above already open on this
		# character.
		if _hub != null:
			if not _hub.open_character(character_id):
				return false
		return true
	var ok := await _run_leg(LEG_TITLE_TO_HUB, "hub", seam,
			func() -> Node: return _instantiate(HUB_SCENE))
	if not ok:
		if _progression != null:
			_progression.close_character()
		if _gathering != null:
			_gathering.detach_session()
			_gathering.clear_loadout()
		if _quests != null:
			_quests.close_character()
		if _story != null:
			_story.close_character()
		if _dialogue != null:
			_dialogue.close_character()
		if _combat != null:
			_combat.close_character()
		if _inventory != null:
			_inventory.close_character()
		if _making != null:
			_making.close_character()
		if _hub != null:
			_hub.close_character()
		_session = null
	return ok


## The chosen character's record facts combat assembles its
## loadout from, read through the roster handover (the roster
## is the record's owner; flow only carries the facts across).
func _character_record(character_id: String) -> Dictionary:
	if _roster == null:
		return {}
	for summary in _roster.characters():
		if str(summary.get("id", "")) == character_id:
			return {"starting_configuration": str(
					summary.get("starting_configuration", ""))}
	return {}


## Character choice, as the roster home drives it: enter the
## chosen character's campaign, switching if another character's
## campaign is live. A switch goes through leg 5 first — two
## campaigns never overlap (leg 1's own rule) — then leg 1.
## Choosing the live character is already home: true at once.
## Surfaces call this fire-and-forget (the legs replace the space
## the surface lives in, so the surface cannot await its own
## replacement); a failure is recorded in flow's problems, and
## the designed refusal — a below-floor campaign — is the roster
## service's to surface before this is ever called (refusal_for).
func enter_character(character_id: String) -> bool:
	if _session != null and _session.character_id() == character_id:
		return true
	if _session != null:
		if not await leg_to_title():
			return false
	return await leg_title_to_hub(character_id)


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
			# The floor is entered and the entry is saved: the
			# descent's fact is progression's to record.
			if _progression != null:
				_progression.note_floor_reached(floor_number)
			# The delve has begun, on the same saved entry: the
			# quest board's refresh discipline reads it.
			if _quests != null:
				_quests.note_delve_started()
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
			if _progression != null:
				_progression.note_floor_reached(_session.current_floor())
			return true
		_session.replace_run(before)
		return false
	return await _run_leg(LEG_NEXT_FLOOR, "dungeon", seam,
			func() -> Node: return DungeonBuilder.build_floor(_loc))


## Leg 4, run end: extraction, death, or "Dispel" → recap → hub
## (boot-and-flow.md's leg 4, in that order).
##
## The seam resolves the run BEFORE the campaign is saved:
## resolve_run banks the kept XP into the progression store and
## clears the pending XP out of the session's run state, so the
## state the seam persists is the resolved state — a saved run
## can never resurrect XP that was already banked. (Saving first
## and resolving after would persist the at-risk XP as if still
## at risk, and the next session would resolve it a second time.)
##
## The recap presents at the leg's reveal seam (see _run_leg's
## `present` step): the hub builds and warms beneath the cover,
## the recap rides over it on the modal stack, and the reveal —
## the hub becoming the live space — waits for the player's
## Continue. The recap is this leg's missing consumer of the
## outcome the session carries and the summary resolution returns.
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
		# The delve ends with the run: the quest service's
		# run-end door (single-delve progress resets; the delved
		# flag is spent by the board later). Its run-start door
		# is wired at leg 2's seam.
		if _quests != null:
			_quests.note_delve_ended()
		_last_recap_summary = {}
		if _progression != null:
			_last_recap_summary = _progression.resolve_run(outcome)
		_session.end_run(outcome)
		if _session.save_campaign(_save):
			return true
		# Roll the run back — but never the resolution: the kept
		# XP is already banked in the progression store, so the
		# restored run state must not carry the pending key again
		# (a later resolution would bank it twice). Restoring the
		# run without it keeps the session consistent with the
		# progression service's own cleared pending state, and a
		# retried leg resolves nothing a second time.
		var restored := before
		restored.erase(ProgressionService.PENDING_KEY)
		_session.replace_run(restored)
		return false
	var present := func() -> void:
		await _present_recap(outcome)
	return await _run_leg(LEG_RUN_END, "hub", seam,
			func() -> Node: return _instantiate(HUB_SCENE), present)


## The recap presentation, at the run-end leg's reveal seam: the
## screen is flow's child (as the loader is — overlays are owned
## by the service that uses them), registered on the modal stack
## for the whole presentation, and dismissed by the player's
## Continue, which `finished` reports. Until then the leg — and
## with it the hub's reveal — waits.
func _present_recap(outcome: String) -> void:
	var recap := RecapScreen.new()
	add_child(recap)
	recap.setup(_loc, _progression)
	push_modal(RecapScreen.MODAL_ID, recap)
	recap.present(_last_recap_summary, _recap_facts(outcome))
	recap_presented.emit(recap)
	if not recap.is_finished():
		await recap.finished
	close_modal(RecapScreen.MODAL_ID)
	recap.queue_free()


## The run facts the recap renders from, read off the session at
## presentation time: the outcome, the floor the run reached, and
## whether the delver came back empty-handed (the run inventory
## the session carries is empty). Extracted goods join the facts
## when a system records them in the run state — none does yet —
## and the recap's extracted step renders from exactly these keys.
func _recap_facts(outcome: String) -> Dictionary:
	var run := _session.run_data()
	var inventory: Variant = run.get("run_inventory", {})
	var facts := {
		"outcome": outcome,
		"floor": _session.current_floor(),
		"empty_handed": typeof(inventory) != TYPE_DICTIONARY
				or (inventory as Dictionary).is_empty(),
	}
	if run.has("extracted_gold"):
		facts["extracted_gold"] = int(run["extracted_gold"])
	if run.has("extracted_items"):
		facts["extracted_items"] = (run["extracted_items"] as Array).duplicate()
	return facts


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
		# The session is destroyed, so its attachments go with it:
		# progression, the quest unit, the story and dialogue
		# state, combat, and the domain stores leg 1 opened
		# (inventory, making, hub) close on the character they
		# were opened for. Gathering's attachment goes with it
		# too, and its locked loadout clears with the campaign.
		if _progression != null:
			_progression.close_character()
		if _gathering != null:
			_gathering.detach_session()
			_gathering.clear_loadout()
		if _quests != null:
			_quests.close_character()
		if _story != null:
			_story.close_character()
		if _dialogue != null:
			_dialogue.close_character()
		if _combat != null:
			_combat.close_character()
		if _inventory != null:
			_inventory.close_character()
		if _making != null:
			_making.close_character()
		if _hub != null:
			_hub.close_character()
		_session = null
	return ok


## The leg runner: every leg follows the same step discipline, in
## order — cover → save at the seam → build/load → warm-up →
## reveal — under the flow-owned loader. `seam` is the leg's save
## step (an invalid Callable skips it: the leg has nothing to
## persist); `build` produces the destination space. `present` is
## the one presentation seam, used by the run-end leg alone: it
## runs after warm-up, while the cover is still up, and the reveal
## waits for it — what presents there (the recap) is dismissed
## into the reveal, so the destination is never interactive
## before its presentation. A step that fails ends the leg: the
## cover lifts, the problem is recorded, the current space stays
## where it was, and the leg returns false. Nothing here can hang:
## the only waits are the bounded warm-up and a presentation the
## player dismisses.
func _run_leg(leg_id: String, target_id: String, seam: Callable, build: Callable,
		present: Callable = Callable()) -> bool:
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
			# The new space stages under the cover; the swap
			# commits only once warm-up has passed, so a
			# warm-up failure leaves the current space where
			# it was (this runner's contract, above) and the
			# staged space is discarded instead.
			_stage(target_id, built)
			leg_step.emit(leg_id, "warm_up")
			ok = await _warm_up(leg_id, built)
			if ok:
				_loader.advance("warm_up")
				_commit_staged()
			else:
				_discard_staged()
	if ok and present.is_valid():
		await present.call()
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


## Install a space outright (the boot and title-family shows —
## no leg, no warm-up to survive): stage and commit in one move.
func _install(space_id: String, node: Node) -> void:
	_stage(space_id, node)
	_commit_staged()


## Stage a built space: it is set up and added under the host,
## beneath the leg's cover. The current space leaves the tree
## but is NOT freed — it waits aside until the staged space
## has warmed up. Out of the tree it takes no input and runs
## no per-frame work, so the destination warms up in a tree
## that holds only it (a space left live under the cover can
## still act — the title's own screens answer input there —
## and its acts would land on the incoming space's seams).
## `_current_id` does not move either: the leg contract is
## that a failed step leaves the current space where it was,
## so the swap commits only once warm-up has passed
## (_commit_staged); a leg that fails first discards the
## staged space and puts the waiting space back
## (_discard_staged).
func _stage(space_id: String, node: Node) -> void:
	if _current != null and _current.is_inside_tree():
		_host.remove_child(_current)
	_staged = node
	_staged_id = space_id
	if node.has_method("setup"):
		node.call("setup", self, _loc)
	if _session != null and node.has_method("setup_campaign"):
		node.call("setup_campaign", _session)
	_host.add_child(node)


## Commit the staged swap: the space that waited aside is
## freed and the staged space becomes the current one.
func _commit_staged() -> void:
	if _current != null:
		_current.queue_free()
	_current = _staged
	_current_id = _staged_id
	_staged = null
	_staged_id = ""


## Discard the staged space (a leg failed after the build):
## the staged space goes away and the space that waited aside
## returns to the tree, exactly where it was — never freed,
## its state untouched (leaving and re-entering the tree does
## not re-run its _ready; what it composed stays composed).
func _discard_staged() -> void:
	if _staged != null and is_instance_valid(_staged):
		_staged.queue_free()
	_staged = null
	_staged_id = ""
	if _current != null and is_instance_valid(_current) \
			and not _current.is_inside_tree():
		_host.add_child(_current)


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("FlowService: " + problem)

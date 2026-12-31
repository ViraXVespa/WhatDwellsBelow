extends Node

## Boot (design/systems/boot-and-flow.md, CM-systems-boot).
##
## The boot scene is a composer, not a hub: it constructs the domain
## services, hands each one only what it owns, and starts the flow's
## boot sequence. Services are passed down through setup() calls —
## there is no App autoload and no global state bag (architecture §1).

var _loc: LocService
var _game_data: GameDataService
var _export_reader: ExportReaderService
var _save: SaveService
var _quests: QuestService
var _roster: RosterService
var _progression: ProgressionService
var _inventory: InventoryService
var _gathering: GatheringService
var _making: MakingService
var _hub: HubService
var _story: StoryService
var _dialogue: DialogueService
var _combat: CombatService
var _input: InputService
var _settings: SettingsService
var _bug_report: BugReportService
var _audio: AudioService
var _flow: FlowService
var _pause: PauseMenu
var _dialogue_box: DialogueBox
var _smoke_walk: SmokeWalk


func _ready() -> void:
	# Boot is: construct the services (this composer) → load the
	# profile and apply settings → title. There is no other boot
	# path (design/systems/boot-and-flow.md, the closed roster).
	_loc = LocService.new()
	_game_data = GameDataService.new()
	_export_reader = ExportReaderService.new()
	_save = SaveService.new()
	_save.bind_loc(_loc)
	_save.register_core_stores()
	# Domain services register their own stores with the save
	# service's registry as their systems land (save.md); the
	# quest service is the first domain system to do so.
	_quests = QuestService.new()
	_quests.bind(_save, _game_data, _loc)
	_quests.register_store()
	_roster = RosterService.new()
	_roster.bind(_save, _game_data)
	_progression = ProgressionService.new()
	_progression.bind(_save, _game_data)
	# The inventory & gear machinery (inventory-and-gear.md):
	# its domain store joins the registry the same way, and it
	# reads the salvage discipline from the settings service and
	# pays Smithing XP through progression, both bound below
	# once they exist.
	_inventory = InventoryService.new()
	_inventory.bind(_save, _game_data)
	_inventory.register_store()
	# The quest service computes its roll context from
	# progression (the deepest-floor record and the out-levelling
	# determination) when a caller does not state it.
	_quests.bind_progression(_progression)
	# The combat service (combat.md): flow drives its lifecycle
	# at the character-choice seams; its core's XP grants bind
	# the progression the same leg opened.
	_combat = CombatService.new()
	_combat.bind(_game_data)
	_input = InputService.new()
	add_child(_input)
	_input.bind(_save, _loc)
	_settings = SettingsService.new()
	_settings.bind(_save, _loc)
	_settings.load_profile()
	_settings.apply_boot_settings()
	# The Report Bug client (menus-and-hud.md, the Report Bug
	# section): a child of the boot scene like input/audio/flow,
	# so a send in flight outlives any menu — the demo hung its
	# request on the App hub for the same reason. Its context
	# binding lands below, once flow exists.
	_bug_report = BugReportService.new()
	add_child(_bug_report)
	_bug_report.bind(_loc, _settings)
	_inventory.bind_progression(_progression)
	_inventory.bind_settings(_settings)
	# The gathering mechanics (the four gathering skill docs):
	# yields land through the inventory's material door, XP
	# grants through progression, extractions are noted into
	# the quest unit — all bound here, where they exist.
	_gathering = GatheringService.new()
	_gathering.bind(_game_data)
	_gathering.bind_progression(_progression)
	_gathering.bind_inventory(_inventory)
	_gathering.bind_quests(_quests)
	# The making skills' systems (the four making skill docs):
	# recipes arrive through its teach doors and level unlocks,
	# inputs and bag outputs move through the inventory's
	# doors, and crafting XP is paid through progression at
	# the hub venue.
	_making = MakingService.new()
	_making.bind(_save, _game_data)
	_making.register_store()
	_making.bind_progression(_progression)
	_making.bind_inventory(_inventory)
	# Hub construction and the guild upgrades track
	# (design/world/hub.md): the growth tables arrive through
	# the game-data service, milestone gates read the
	# progression service's descent record, and construction
	# costs and inventory-upgrade effects move through the
	# inventory service's doors.
	_hub = HubService.new()
	_hub.bind(_save, _game_data)
	_hub.register_store()
	_hub.bind_progression(_progression)
	_hub.bind_inventory(_inventory)
	# The story state and the dialogue runtime
	# (design/world/story-and-dialogue.md): the story service
	# holds the per-character facts DepthDriver's authored
	# conditions judge — the progression flags and the
	# interaction log — and walks the condition trees the
	# export carries; its catalogs arrive through the export
	# reader, and its built-in game keys resolve through the
	# progression and quest services. The dialogue runtime
	# selects lines through it (their `when` keys) and
	# registers its own game keys (choices, visits) on it.
	_story = StoryService.new()
	_story.bind(_save)
	_story.register_store()
	_story.bind_reader(_export_reader)
	_story.bind_progression(_progression)
	_story.bind_quests(_quests)
	_dialogue = DialogueService.new()
	_dialogue.bind(_save, _loc)
	_dialogue.register_store()
	_dialogue.bind_story(_story)
	_dialogue.bind_reader(_export_reader)
	_audio = AudioService.new()
	add_child(_audio)
	_flow = FlowService.new()
	add_child(_flow)
	_flow.bind(self, _loc)
	_flow.bind_save(_save)
	# Flow drives the domain lifecycles at its leg seams: the
	# progression service opens on the chosen character (title →
	# hub) and resolves the run at run end; the quest unit opens
	# at the same choice, takes its delve notes at the descent
	# and run-end seams, and closes at return to title; combat,
	# the inventory, the making systems, and Vylenheim's growth
	# state open at the same choice (the inventory first among
	# the stores the others write through, the hub state last —
	# its open re-asserts its effects into the open inventory)
	# and close at the same return. Gathering holds no store:
	# flow attaches it to the campaign session at the same
	# choice (its venue and loadout lock read the run state
	# from the session) and detaches it, loadout cleared, at
	# the same return.
	_flow.bind_progression(_progression)
	_flow.bind_gathering(_gathering)
	_flow.bind_quests(_quests)
	_flow.bind_combat(_combat)
	_flow.bind_inventory(_inventory)
	_flow.bind_making(_making)
	_flow.bind_hub(_hub)
	_flow.bind_story(_story)
	_flow.bind_dialogue(_dialogue)
	# Flow also hands the roster, settings, and input services
	# to the spaces it installs: the title and the hub compose
	# their screens (roster home, notice board, the title's
	# Settings and Updates layers) over them.
	_flow.bind_roster(_roster)
	_flow.bind_settings(_settings)
	_flow.bind_input(_input)
	# The report client's state-report context and its ride on
	# flow's handover (the title's Settings layer composes its
	# Report Bug form over it, like the pause shell below).
	_bug_report.bind_context(_flow, _progression, _combat)
	_flow.bind_bug_report(_bug_report)
	# The modal seam (boot-and-flow.md): flow owns the modal stack;
	# input reads it through this report — the stack's depth drives
	# input's modal state, so the two never keep separate flags.
	_flow.modal_stack_changed.connect(
		func(depth: int) -> void: _input.set_modal_open(depth > 0))
	# The pause shell (menus-and-hud.md): an authored layer over
	# the spaces, composed here and handed the services it
	# composes over. It registers itself on flow's modal stack
	# when it opens; it is not a space and no leg reaches it.
	_pause = (load("res://game/menus/pause_menu.tscn") as PackedScene) \
			.instantiate() as PauseMenu
	_pause.setup(_flow, _loc, _input, _settings, _progression, _quests, _inventory,
			_combat, _bug_report)
	add_child(_pause)
	# The conversation box (story-and-dialogue.md): a modal
	# surface over the dialogue runtime, composed here and
	# registered on flow's modal stack when it presents — it
	# is not a space and no leg reaches it.
	_dialogue_box = DialogueBox.new()
	_dialogue_box.setup(_flow, _loc, _dialogue)
	add_child(_dialogue_box)
	# The smoke walk (game/smoke_walk.gd): the boot scene's
	# harness machinery as its own composed piece, handed the
	# services it walks. It is entered only through the doors
	# below — the boot-smoke and data-selftest flags — and the
	# boot sequence's gate and splash are driven through its
	# handlers when the boot-smoke flag stands.
	_smoke_walk = SmokeWalk.new()
	add_child(_smoke_walk)
	_smoke_walk.bind(self, _loc)
	_smoke_walk.bind_game_data(_game_data)
	_smoke_walk.bind_export_reader(_export_reader)
	_smoke_walk.bind_save(_save)
	_smoke_walk.bind_flow(_flow)
	_smoke_walk.bind_progression(_progression)
	_smoke_walk.bind_quests(_quests)
	_smoke_walk.bind_roster(_roster)
	_smoke_walk.bind_inventory(_inventory)
	_smoke_walk.bind_making(_making)
	_smoke_walk.bind_hub(_hub)
	_smoke_walk.bind_story(_story)
	_smoke_walk.bind_dialogue(_dialogue)
	_smoke_walk.bind_combat(_combat)
	_smoke_walk.bind_input(_input)
	_smoke_walk.bind_settings(_settings)
	_smoke_walk.bind_bug_report(_bug_report)
	_smoke_walk.bind_pause(_pause)
	# The boot sequence (design/content/audio-visual-splash.md,
	# CM-ui-splash): the fullscreen gate (web builds only) and
	# the credit splash stand between boot and the title. Under
	# the boot-smoke flag the sequence is walked, not waited
	# out: each screen is driven through its own seam as it is
	# presented (deferred, so the show completes first), and
	# the walk records the spaces it passed through.
	if CliArgs.has("--wdb-boot-smoke"):
		_flow.fs_gate_presented.connect(_smoke_walk.boot_smoke_gate)
		_flow.splash_presented.connect(_smoke_walk.boot_smoke_splash)
	_flow.show_boot_sequence()
	if CliArgs.has("--wdb-boot-smoke"):
		_smoke_walk.boot_smoke()
	if CliArgs.has("--wdb-data-selftest"):
		_smoke_walk.data_selftest()
	# A GameRight shot run (protocol/shot-protocol.md) enters
	# through the debug door: in a release build the door opens
	# onto nothing and boot is untouched.
	var shot: Object = Dbg.shot_driver(self)
	if shot != null:
		add_child(shot as Node)
		shot.call("begin")
	# Session tracking for the crash marker begins once boot
	# settles: the service skips the game's own harness
	# launches itself, a shot run is named here (the composer
	# is the one who asked the door), and this scene's clean
	# exit ends the session.
	_bug_report.begin_session(self, shot != null)

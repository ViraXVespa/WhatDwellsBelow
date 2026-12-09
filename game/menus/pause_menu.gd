class_name PauseMenu
extends CanvasLayer

## The pause menu shell (design/ui/menus-and-hud.md, the closed
## menu inventory: Pause — five pages, owner flow (modal stack),
## entry Menu button / View (Inventory)).
##
## The shell is an authored scene composing the shared chrome —
## the panel frame, the tab strip, the footer strip — and
## hosting the five pages as named slots. Page switching
## preserves the shell: tabs never rebuild the menu, and per the
## transition law page changes are instant (the shell's own
## open/close are the fades, through the one helper).
##
## Settled behaviour this shell carries:
## - Pages in play-first order: Inventory, Abilities, Skills,
##   Quests, Settings — pinned, closed by the doc.
## - Plain pause opens on the last-used page (persisted in the
##   profile settings through the settings service), falling
##   back to Inventory. View opens on Inventory, always.
## - Opening/closing routes through flow's modal stack: pause
##   is one modal layer ("pause"), pushed on open and popped on
##   close — input's modal seam reads the stack's depth from
##   flow, so the world gates exactly while the layer is up.
## - The world pauses beneath: the tree pauses on open and
##   resumes on close; this layer runs always so it can hear
##   the close over the pause.
## - Back is one layer (the back-layer rule): a page's own
##   layer (a Skills drill-in, a Settings category) takes the
##   back first; at a page's root, Back closes the menu. Each
##   page owns its layer state — the shell only asks.
## - Focus-on-open: focus lands on the current page's tab.
##
## Pause exists inside a campaign (the hub and dungeon spaces);
## at the title there is no pause to open — the title is itself
## a menu, with its own Settings entry.

const MODAL_ID := "pause"

const PAGES: Array[Dictionary] = [
	{"id": "inventory", "title_key": "menu.page.inventory", "node": "InventoryPage"},
	{"id": "abilities", "title_key": "menu.page.abilities", "node": "AbilitiesPage"},
	{"id": "skills", "title_key": "menu.page.skills", "node": "SkillsPage"},
	{"id": "quests", "title_key": "menu.page.quests", "node": "QuestsPage"},
	{"id": "settings", "title_key": "menu.page.settings", "node": "SettingsPage"},
]
const FALLBACK_PAGE := "inventory"

var _flow: FlowService
var _loc: LocService
var _input: InputService
var _settings: SettingsService
var _combat: CombatService
var _fade := MenuFade.new()
var _open := false
var _current := ""
var _pages: Dictionary = {}
var _collected := false


## The composer hands the shell the services it composes over:
## flow (the modal stack it registers on), the string door, the
## input service (its Pad polls open the menu; its Prompts feed
## the footer), the settings service (the last-used page's home,
## and the Settings page's), and the two landed domain services
## the real pages render from.
func setup(flow: FlowService, loc: LocService, input: InputService,
		settings: SettingsService, progression: ProgressionService,
		quests: QuestService, inventory: InventoryService,
		combat: CombatService, bug_report: BugReportService) -> void:
	_collect()
	_flow = flow
	_loc = loc
	_input = input
	_settings = settings
	_combat = combat
	_pages["inventory"].setup(loc, inventory)
	_pages["abilities"].setup(loc, combat)
	_pages["skills"].setup(loc, progression)
	_pages["quests"].setup(loc, quests)
	_pages["settings"].setup(loc, settings, input, bug_report)
	_refresh_chrome()


func _ready() -> void:
	_collect()
	(get_node("Root") as Control).visible = false


## Find the page nodes and wire the tab strip, once. The
## composer calls setup() before the shell enters the tree (the
## spaces' setup() pattern), so collection cannot wait for
## _ready; it is idempotent and _ready re-runs it harmlessly.
func _collect() -> void:
	if _collected:
		return
	_collected = true
	for page in PAGES:
		_pages[str(page["id"])] = get_node(
				"Root/Center/Panel/Content/ShellBody/PageHost/" + str(page["node"]))
	(get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip) \
			.tab_selected.connect(func(index: int) -> void:
				show_page(str(PAGES[index]["id"])))


# --- Open / close -----------------------------------------------------

func is_open() -> bool:
	return _open


func current_page() -> String:
	return _current


func page_ids() -> Array[String]:
	var ids: Array[String] = []
	for page in PAGES:
		ids.append(str(page["id"]))
	return ids


## Open on the last-used page (plain pause), falling back to
## Inventory when no page has been used or the remembered page
## is not in the closed set.
func open() -> void:
	var remembered := FALLBACK_PAGE
	if _settings != null:
		var saved := str(_settings.get_setting("pause_last_page"))
		if _pages.has(saved):
			remembered = saved
	_open_on(remembered)


## Open on Inventory (the View shortcut — the demo's
## muscle-memory feature, kept by the doc).
func open_inventory() -> void:
	_open_on(FALLBACK_PAGE)


func _open_on(page_id: String) -> void:
	if _open or _flow == null or not _flow.has_campaign():
		return
	if _flow.any_modal_open():
		return
	if not _flow.push_modal(MODAL_ID, self):
		return
	_open = true
	_refresh_chrome()
	show_page(page_id)
	(get_node("Root") as Control).visible = true
	_fade.fade_in(get_node("Root/Center/Panel") as Control)
	get_tree().paused = true
	var strip := get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
	var button := strip.selected_button()
	if button != null:
		button.grab_focus.call_deferred()


func close() -> void:
	if not _open:
		return
	_open = false
	# Pop exactly our layer: it is the stack's top in every
	# settled flow (pages keep their layers inside themselves),
	# but close by id so an out-of-order stack can never strand
	# another menu's layer.
	if _flow.current_modal() == MODAL_ID:
		_flow.pop_modal()
	else:
		_flow.close_modal(MODAL_ID)
	get_tree().paused = false
	# Pause closing is a combat event (combat.md): a pending
	# special swap lands now, with its fresh cooldown.
	if _combat != null:
		_combat.note_pause_closed()
	if _input != null:
		_input.pad().swallow_close()
	_fade.fade_out(get_node("Root/Center/Panel") as Control,
			func() -> void: (get_node("Root") as Control).visible = false)


## Show one page, instantly (transition law), preserving the
## shell. Records the page as the last used, through the
## settings service — the profile is its home.
func show_page(page_id: String) -> void:
	if not _pages.has(page_id):
		return
	_current = page_id
	for page in PAGES:
		(_pages[str(page["id"])] as Control).visible = str(page["id"]) == page_id
	var strip := get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
	strip.select(_page_index(page_id))
	(_pages[page_id] as Node).call("refresh")
	if _settings != null:
		_settings.set_setting("pause_last_page", page_id)


## Back, one layer: the current page's own layer takes it first
## (a drill-in, a category); at the page's root, Back closes.
func back() -> void:
	if not _open:
		return
	var page := _pages[_current] as Node
	if page.has_method("back_layer") and bool(page.call("back_layer")):
		return
	close()


# --- Input --------------------------------------------------------------

## The open triggers are polled off the Pad facade (the input
## service's own edge tracking, the same seam the playtester
## feeds): Menu opens plain pause, the Inventory action is the
## View shortcut. Both are gated on a campaign existing and no
## modal already being up — _open_on re-checks both.
func _process(_delta: float) -> void:
	if _open or _input == null or _flow == null:
		return
	if not _flow.has_campaign() or _flow.any_modal_open():
		return
	if _input.pad().pause_just():
		open()
	elif _input.pad().just("inventory"):
		open_inventory()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tab_left"):
		_cycle(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tab_right"):
		_cycle(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		show_page(FALLBACK_PAGE)
		get_viewport().set_input_as_handled()


func _cycle(direction: int) -> void:
	var index := wrapi(_page_index(_current) + direction, 0, PAGES.size())
	show_page(str(PAGES[index]["id"]))
	var strip := get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
	var button := strip.selected_button()
	if button != null:
		button.grab_focus()


# --- Plumbing -----------------------------------------------------------

func _page_index(page_id: String) -> int:
	for i in PAGES.size():
		if str(PAGES[i]["id"]) == page_id:
			return i
	return 0


## Tab titles and the footer re-resolve on open and on setup:
## strings follow the active language through the one door, and
## the footer's glyph chips follow the current scheme.
func _refresh_chrome() -> void:
	if _loc == null or _input == null:
		return
	var titles: Array[String] = []
	for page in PAGES:
		titles.append(_loc.text(str(page["title_key"])))
	(get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip).setup(titles)
	(get_node("Root/Center/Panel/Content/ShellBody/Footer") as FooterStrip).setup(
			_input.prompts(), [
				["ui_accept", _loc.text("menu.select")],
				["ui_cancel", _loc.text("menu.back")],
			])
	if _current != "":
		var strip := get_node("Root/Center/Panel/Content/ShellBody/TabStrip") as TabStrip
		strip.select(_page_index(_current))

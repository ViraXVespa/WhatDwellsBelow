class_name UpdatesScreen
extends CanvasLayer

## The title's Updates layer — the "what's new" overlay
## (design/ui/menus-and-hud.md: a version-gated changelog
## overlay on the title screen, fed by this repo's changelog
## mechanics; dismissing it records the seen version).
##
## The source is the changelog mechanics' own output: the
## assembled per-release files (design/changelog/<M.m.p>.md)
## the release step writes. The newest one is what shows. No
## release has assembled one yet, so the honest state — stated
## on the screen, never papered over with fabricated notes —
## is that nothing has shipped. When a release exists, opening
## (or the title's version gate auto-opening) shows its notes,
## and closing records its version as seen through the settings
## service, so the gate opens once per release.

const MODAL_ID := "updates"
const DEFAULT_CHANGELOG_DIR := "res://design/changelog"

## Where assembled release files are read from. A variable, not
## a constant, so checks can point the screen at a fixture
## directory; the game leaves it at the mechanics' home.
var changelog_dir := DEFAULT_CHANGELOG_DIR

var _flow: FlowService
var _loc: LocService
var _input: InputService
var _settings: SettingsService
var _fade := MenuFade.new()
var _open := false
var _collected := false
var _footer: FooterStrip
var _shown_version := ""

var _version_re := RegEx.new()


## The title hands the screen the coordinator that installed it
## and the services it composes over: the string door, the
## input service (its Prompts feed the footer), and the
## settings service (the seen version's home).
func setup(flow: FlowService, loc: LocService, input: InputService,
		settings: SettingsService) -> void:
	_collect()
	_flow = flow
	_loc = loc
	_input = input
	_settings = settings


func _ready() -> void:
	_collect()
	(get_node("Root") as Control).visible = false


func _collect() -> void:
	if _collected:
		return
	_collected = true
	_footer = get_node("Root/Center/Panel/Content/Body/Footer") as FooterStrip
	_version_re.compile("^(\\d+)\\.(\\d+)\\.(\\d+)\\.md$")


func is_open() -> bool:
	return _open


# --- The mechanics' output ----------------------------------------------

## The newest assembled release: {"version": "M.m.p", "text":
## the file's contents}, or an empty Dictionary when no release
## has been assembled. Versions compare as numbers, not text —
## 0.10.0 is newer than 0.9.0.
func latest_release() -> Dictionary:
	var dir := DirAccess.open(changelog_dir)
	if dir == null:
		return {}
	var best: Array = []
	var best_name := ""
	for name in dir.get_files():
		var match := _version_re.search(name)
		if match == null:
			continue
		var version: Array = [int(match.get_string(1)),
				int(match.get_string(2)), int(match.get_string(3))]
		if best.is_empty() or _version_after(version, best):
			best = version
			best_name = name
	if best_name.is_empty():
		return {}
	return {"version": "%d.%d.%d" % [best[0], best[1], best[2]],
		"text": FileAccess.get_file_as_string(
				changelog_dir.path_join(best_name))}


func _version_after(a: Array, b: Array) -> bool:
	for i in 3:
		if int(a[i]) != int(b[i]):
			return int(a[i]) > int(b[i])
	return false


## The version gate: a release exists that the player has not
## seen (the profile's seen version differs from the newest
## assembled one).
func has_unseen() -> bool:
	if _settings == null:
		return false
	var latest := latest_release()
	if latest.is_empty():
		return false
	return str(latest["version"]) != str(_settings.get_setting("last_seen_version"))


# --- Open / close -----------------------------------------------------

func open() -> void:
	if _open or _flow == null:
		return
	if not _flow.push_modal(MODAL_ID, self):
		return
	_open = true
	_refresh_chrome()
	refresh()
	(get_node("Root") as Control).visible = true
	_fade.fade_in(get_node("Root/Center/Panel") as Control)


## Dismissing records the seen version (the doc's rule): the
## version gate will not auto-open for this release again. With
## nothing shipped there is nothing to record.
func close() -> void:
	if not _open:
		return
	_open = false
	if not _shown_version.is_empty() and _settings != null:
		_settings.set_setting("last_seen_version", _shown_version)
	_shown_version = ""
	if _flow.current_modal() == MODAL_ID:
		_flow.pop_modal()
	else:
		_flow.close_modal(MODAL_ID)
	_fade.fade_out(get_node("Root/Center/Panel") as Control,
			func() -> void: (get_node("Root") as Control).visible = false)


func _exit_tree() -> void:
	if _open and _flow != null:
		_flow.close_modal(MODAL_ID)
		_open = false


# --- Rendering ----------------------------------------------------------

## Render the newest release, or the honest empty state. The
## assembled file is the mechanics' plain-words markdown; the
## screen shows its words with the heading marks stripped —
## presentation of the source, never a rewrite of it.
func refresh() -> void:
	if _loc == null:
		return
	var title := get_node("Root/Center/Panel/Content/Body/Title") as Label
	var body := get_node("Root/Center/Panel/Content/Body/Scroll/Text") as Label
	var latest := latest_release()
	if latest.is_empty():
		_shown_version = ""
		title.text = _loc.text("updates.title")
		body.text = _loc.text("updates.empty")
		return
	_shown_version = str(latest["version"])
	title.text = _loc.text("updates.version").format(
			{"version": _shown_version})
	var lines: Array[String] = []
	for line in str(latest["text"]).split("\n"):
		var stripped := line.strip_edges()
		if stripped.begins_with("#"):
			# Heading marks are presentation, not words.
			stripped = stripped.lstrip("#").strip_edges()
		lines.append(stripped)
	body.text = "\n".join(lines)


# --- Input ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# --- Plumbing ---------------------------------------------------------------

func _refresh_chrome() -> void:
	if _loc == null or _input == null:
		return
	_footer.setup(_input.prompts(), [
		["ui_cancel", _loc.text("menu.back")],
	])

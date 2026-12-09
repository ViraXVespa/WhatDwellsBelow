class_name BugReportService
extends Node

## Report Bug (design/ui/menus-and-hud.md, the Report Bug
## section; CM-ui-report-bug).
##
## The client half of the settled mechanism: bugs go through
## this in-game system to the relay the demo shipped against —
## players need no GitHub account, and an email given here (and
## only here) can opt in to updates on the report. The game
## holds no token, only the relay's URL.
##
## Owns: the stable install id, the payload and its category
## discipline, the game's own state report, the crash marker,
## and the send itself. It is a Node composed as a child of the
## boot scene (the input/audio/flow pattern) because the send
## must outlive the menus: the request node is this service's
## child, so closing the pause menu cannot kill a send in
## flight — the demo hung the request on its App hub for exactly
## that reason, and the composer is this game's equivalent
## always-alive home. No roster service owns outbound player
## reports, so the machinery is its own leaf service, named in
## menus-and-hud.md and the codemap rather than accreted.
##
## The state report carries ONLY the relay's state keys (the
## relay drops anything else, and this client never builds
## anything else): no logs, no names, no machine paths. The
## optional email rides only in the payload's email field.

const RELAY_URL := "https://wdb-bug-relay.viraxvespa.workers.dev/report"
const VERSION_PATH := "res://version.json"
const LOG_DIR := "user://logs"
const LOG_TAIL := 16000
const SHOT_W := 1280
const SHOT_MAX := 1_400_000

## The relay's state keys, in the relay's order — the whole
## vocabulary build_state() may speak.
const STATE_KEYS: Array[String] = ["version", "platform", "build", "scene",
	"floor", "seed", "pos", "loadout", "recent", "perf", "settings",
	"run", "uptime_s"]

## Quick "what happened" picks, so a gamepad-only player can
## send without typing (the demo's set, through the string
## layer) plus the translation pick — the localization
## reporting route (issue #126, ruling R2 of the identity
## audit: a player can report a bad translation in-game, with
## no GitHub account).
const KINDS: Array[String] = ["bug_report.kind_looks_wrong",
	"bug_report.kind_stuck", "bug_report.kind_controls",
	"bug_report.kind_crash", "bug_report.kind_translation",
	"bug_report.kind_other"]

## The relay's localization door: it sits in the accepted set
## with no jobs under it, and the live relay accepts it —
## verified against the relay's dry-run on 2026-12-08, where
## the category rendered as a would-be issue labelled for the
## localization door (and an unknown door or job is refused
## 422 bad_category).
const LOCALIZATION_DOOR := "localization"

## The relay's accepted category set: door -> its jobs. A
## category is "" (no door — the relay files it as triage), a
## door, or door.job from this table; the relay refuses
## anything else, so the picker offers exactly this set and
## the payload validates against it before sending. Mirrors
## the relay's own list (the demo's generated bug_doors data,
## verified identical to the relay's doors table and against
## the live relay's health on 2026-12-08). The picker's NAMES
## are this game's own strings (bug_report.door.* /
## bug_report.job.*) — the demo's doc-generated names were
## coupled to its doc library and do not carry.
const DOORS: Dictionary = {
	"overview": [],
	"input": ["platforms_gamepad", "rebind_prompts", "kb_mouse",
		"web_touch", "input_live"],
	"localization": [],
	"camera": [],
	"graphics": ["env", "ground", "volume", "buffer", "actor"],
	"player": [],
	"combat": [],
	"skills": [],
	"inventory": ["bag", "gear", "meta", "inventory_live"],
	"gear_ui": ["board", "stats", "reequip", "chrome"],
	"hub": ["crystal", "benches", "guild", "yard", "bake"],
	"dungeon": ["gen", "gates", "crystals", "stream"],
	"enemies": [],
	"interactables": [],
	"ui": ["theme", "title_web", "hud", "pause", "run_flow",
		"gear_entry", "style", "controls", "anvil", "loadout",
		"extract", "ghost_shop", "recap", "quest_board",
		"receptionist", "transitions"],
	"debug": ["menu", "playtest", "bench", "anim_browser", "smokes"],
	"audio_visual": [],
	"save_tech": ["persist", "web", "runtime", "benchmarks"],
	"feel": [],
	"edge_cases": [],
	"coverage": [],
	"art_pipeline": ["content", "mesh"],
	"archives": ["catalog", "play", "ui"],
}

var _root := "user://"
var _id := ""
var _loc: LocService
var _settings: SettingsService
var _flow: FlowService
var _progression: ProgressionService
var _combat: CombatService
var _crashed_log := ""
var _session_begun := false

## Test seam: the send target is the recorded relay unless a
## check points the service at a dead address to prove the
## failure wording. Nothing in play reassigns it.
var relay_url := RELAY_URL


## The root the install id and the session marker live under
## (user:// in play; checks root the service in a smoke
## directory so player state is never touched).
func _init(root := "user://") -> void:
	_root = root
	process_mode = Node.PROCESS_MODE_ALWAYS


## The composer hands the service the string door (the kind
## picks and status lines resolve through it) and the settings
## service (the state report's settings block is its values).
func bind(loc: LocService, settings: SettingsService) -> void:
	_loc = loc
	_settings = settings


## The state report's context: flow (which space is showing,
## the campaign session's run state), progression (the descent
## record), and combat (the live core's position and equipped
## special). All read-only, all guarded — the report builds
## honestly from whatever is bound and open.
func bind_context(flow: FlowService, progression: ProgressionService,
		combat: CombatService) -> void:
	_flow = flow
	_progression = progression
	_combat = combat


# --- Install id ---------------------------------------------------------

func _id_path() -> String:
	return _root.path_join("install_id.txt")


## The stable install id: generated once, kept in the user
## folder, read back on every later boot. The relay's rate
## limits and duplicate check key on it; it names no player.
func install_id() -> String:
	if _id != "":
		return _id
	if FileAccess.file_exists(_id_path()):
		var have: String = FileAccess.get_file_as_string(_id_path()).strip_edges()
		if valid_id(have):
			_id = have
			return _id
	_id = "i" + Crypto.new().generate_random_bytes(12).hex_encode()
	var f := FileAccess.open(_id_path(), FileAccess.WRITE)
	if f:
		f.store_string(_id)
		f.close()
	return _id


static func valid_id(s: String) -> bool:
	var re := RegEx.create_from_string("^[A-Za-z0-9_-]{8,64}$")
	return re.search(s) != null


# --- Categories -----------------------------------------------------------

## The doors in the relay's order (the picker's order).
static func door_ids() -> Array[String]:
	var ids: Array[String] = []
	for door in DOORS:
		ids.append(str(door))
	return ids


static func job_ids(door: String) -> Array[String]:
	var jobs: Array[String] = []
	if DOORS.has(door):
		for job in DOORS[door]:
			jobs.append(str(job))
	return jobs


## "" (triage), a door, or door.job from the accepted set —
## anything else the relay would refuse, so the client
## refuses it first.
static func valid_category(cat: String) -> bool:
	if cat == "":
		return true
	var parts: PackedStringArray = cat.split(".")
	if parts.size() > 2 or not DOORS.has(parts[0]):
		return false
	return parts.size() == 1 or (DOORS[parts[0]] as Array).has(parts[1])


## Picked door and job -> the relay category: "" (no door,
## triage), "door", or "door.job".
static func category(door: String, job: String) -> String:
	if door == "":
		return ""
	return door + ("." + job if job != "" else "")


## The door a quick pick routes its report to, or "" when the
## pick routes nowhere in particular. The translation pick
## files under the localization door, so a bad-translation
## report lands where translation reports are tracked
## without the player having to know the category set exists.
## The form shows the routed door on its Door row, so the
## routing is never hidden from the player.
static func kind_door(index: int) -> String:
	var key: String = KINDS[clampi(index, 0, KINDS.size() - 1)]
	return LOCALIZATION_DOOR if key == "bug_report.kind_translation" else ""


static func email_ok(e: String) -> bool:
	var s: String = e.strip_edges()
	return s == "" or RegEx.create_from_string(
			"^[^\\s@]+@[^\\s@]+\\.[^\\s@]{2,}$").search(s) != null


# --- Payload --------------------------------------------------------------

## form: summary, door, job, kind (index), details, email,
## opt_in, crash (attach the crashed session's log). shot is
## the captured view as base64, or "". The shape is the
## relay's: the email block exists only when an email was
## given (the opt-in rides with it, never alone), the crash
## block only when the player accepted the offered log, and
## an unaccepted category degrades to "" (triage) rather
## than failing the send.
func payload(form: Dictionary, shot: String, dry_run: bool) -> Dictionary:
	var kind: String = _kind_text(int(form.get("kind", 0)))
	var summary: String = str(form.get("summary", "")).strip_edges().left(80)
	var details: String = str(form.get("details", "")).strip_edges().left(3800)
	var cat: String = category(str(form.get("door", "")),
			str(form.get("job", "")))
	var body := {
		"install_id": install_id(),
		"title": summary if summary != "" else kind,
		"description": kind + "\n\n" + (details if details != ""
				else _loc_text("bug_report.no_details")),
		"category": cat if valid_category(cat) else "",
		"state": build_state(),
	}
	var email: String = str(form.get("email", "")).strip_edges()
	if email != "":
		body["email"] = email
		body["opt_in"] = bool(form.get("opt_in", false))
	if bool(form.get("crash", false)) and _crashed_log != "":
		body["crash"] = true
		body["log"] = _crashed_log
	if shot != "":
		body["screenshot"] = shot
	if dry_run:
		body["dry_run"] = true
	return body


func _kind_text(index: int) -> String:
	return _loc_text(KINDS[clampi(index, 0, KINDS.size() - 1)])


func _loc_text(key: String) -> String:
	return _loc.text(key) if _loc != null else key


# --- State report -----------------------------------------------------------

## The game's own state report: only the relay's state keys
## (STATE_KEYS), built from the bound services. No logs, no
## names, no machine paths — where the player is, what the
## build is, and the settings in play, nothing about who the
## player is.
func build_state() -> Dictionary:
	var session: CampaignSession = null
	if _flow != null:
		session = _flow.campaign_session()
	var in_run := session != null and session.is_run_active()
	var space := _flow.current_space() if _flow != null else ""
	return {
		"version": version_label(),
		"platform": platform_name(),
		"build": build_kind(),
		"scene": space,
		"floor": session.current_floor() if in_run else 0,
		"seed": _run_seed(session) if in_run else 0,
		"pos": _player_pos(),
		"loadout": _loadout(session),
		"recent": {"toast": "", "where": space},
		"perf": {"fps": Engine.get_frames_per_second(),
			"renderer": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"window": str(DisplayServer.window_get_size())},
		"settings": _settings_block(),
		"run": {"in_dungeon": in_run,
			"deepest": _progression.deepest_floor()
				if _progression != null else 0},
		"uptime_s": int(Time.get_ticks_msec() / 1000.0),
	}


func _run_seed(session: CampaignSession) -> int:
	var floor_data: Variant = session.run_data().get("floor", {})
	if floor_data is Dictionary:
		var generation: Variant = (floor_data as Dictionary).get("generation", {})
		if generation is Dictionary:
			return int((generation as Dictionary).get("seed", 0))
	return 0


func _player_pos() -> Array:
	if _combat != null and _combat.is_open() and _combat.player() != null:
		var pos: Vector2 = _combat.player().position
		return [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)]
	return []


func _loadout(session: CampaignSession) -> Dictionary:
	var out := {}
	if session != null:
		var config := str(session.character_data().get(
				"starting_configuration", ""))
		if config != "":
			out["weapon"] = config
	if _combat != null and _combat.is_open():
		var special := _combat.equipped_special()
		if special != "":
			out["special"] = special
	return out


func _settings_block() -> Dictionary:
	if _settings == null:
		return {}
	return {"zoom": _settings.camera_zoom(),
		"hud_scale": _settings.hud_scale(),
		"sprite_filter": _settings.sprite_filter(),
		"display": _settings.display_mode(),
		"locale": _loc.locale() if _loc != null else ""}


## The game version label (version.json at the repo root, the
## file the build stamps at release; the roster's provenance
## read, shared shape).
static func version_label() -> String:
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(VERSION_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		return str((parsed as Dictionary).get("version", ""))
	return ""


static func platform_name() -> String:
	if OS.has_feature("web"):
		return "web"
	match OS.get_name():
		"Windows":
			return "windows"
		"macOS":
			return "macos"
		"Android":
			return "android"
		"iOS":
			return "ios"
	return "linux"


static func build_kind() -> String:
	if OS.has_feature("editor"):
		return "dev"
	return "debug" if OS.is_debug_build() else "release"


# --- Send -------------------------------------------------------------------

## POST the payload under this service (see the header: the
## request outlives any menu). done(code, data): code is the
## relay's HTTP status, or 0 when no answer came back.
func post(body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	http.request_completed.connect(
			func(result: int, code: int, _h: PackedStringArray,
					raw: PackedByteArray) -> void:
		var data: Variant = JSON.parse_string(raw.get_string_from_utf8()) \
				if raw.size() > 0 else null
		http.queue_free()
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0,
				data if data is Dictionary else {}))
	var err: int = http.request(relay_url,
			["Content-Type: application/json"], HTTPClient.METHOD_POST,
			JSON.stringify(body))
	if err != OK:
		http.queue_free()
		done.call(0, {})


## The plain-words outcome of a send, through the string
## layer: success names the reporter code the relay issued,
## every failure says what happened and nothing is silent.
func status_text(code: int, data: Dictionary) -> String:
	match code:
		201:
			return _loc_text("bug_report.sent") % str(data.get("reporter", ""))
		200:
			return _loc_text("bug_report.sent_dry")
		409:
			return _loc_text("bug_report.dupe")
		429:
			return _loc_text("bug_report.rate")
		0:
			return _loc_text("bug_report.offline")
	if code == 422 and str(data.get("error", "")) == "bad_email":
		return _loc_text("bug_report.bad_email")
	return _loc_text("bug_report.failed") % code


## Hides the menu layer for two drawn frames and returns the
## game view as base64 JPEG ("" when unavailable — headless,
## an empty view, or a frame over the size cap).
func capture(layer: CanvasLayer) -> String:
	if DisplayServer.get_name() == "headless" or layer == null:
		return ""
	var was: bool = layer.visible
	layer.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = layer.get_viewport().get_texture().get_image()
	layer.visible = was
	if img == null or img.is_empty():
		return ""
	if img.get_width() > SHOT_W:
		img.resize(SHOT_W, int(img.get_height() * SHOT_W / float(img.get_width())),
				Image.INTERPOLATE_BILINEAR)
	var buf: PackedByteArray = img.save_jpg_to_buffer(0.82)
	return "" if buf.size() > SHOT_MAX else Marshalls.raw_to_base64(buf)


# --- Crash marker -------------------------------------------------------------

func _mark_path() -> String:
	return _root.path_join("session_open.txt")


## True when this launch is one of the game's own harness
## runs (the boot smoke, the data selftest): session tracking
## is skipped there, as the demo skipped it in smokes — a
## harness quit is not a crash and must not offer one. (Shot
## runs enter through the debug door; the composer knows one
## when it sees it and says so through begin_session's second
## argument — live code here names no debug flags, per the
## door discipline.)
static func smoke_launch() -> bool:
	return CliArgs.has("--wdb-boot-smoke") \
			or CliArgs.has("--wdb-data-selftest")


## Begin the session: if the marker survived from the last
## session, that session ended without quitting — its rotated
## log's tail, scrubbed, becomes the offered attachment. The
## marker is then (re)written, and the host's clean exit
## removes it. Skipped on web (closing a tab is never a clean
## exit, and there is no file log) and in harness launches.
func begin_session(host: Node, harness_launch := false) -> void:
	if OS.has_feature("web") or smoke_launch() or harness_launch \
			or _session_begun:
		return
	_session_begun = true
	if FileAccess.file_exists(_mark_path()):
		_crashed_log = scrub(last_log())
	var f := FileAccess.open(_mark_path(), FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()
	if host != null:
		host.tree_exiting.connect(end_session)


## The clean exit: the marker goes, so the next boot knows
## this session quit properly.
func end_session() -> void:
	if FileAccess.file_exists(_mark_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_mark_path()))


func has_crash_log() -> bool:
	return _crashed_log != ""


func crashed_log() -> String:
	return _crashed_log


## The newest rotated log's tail (godot.log is this session's
## own, so it is never the crashed one).
static func last_log() -> String:
	var dir := DirAccess.open(LOG_DIR)
	if dir == null:
		return ""
	var best := ""
	var best_t := 0
	for file in dir.get_files():
		if not file.ends_with(".log") or file == "godot.log":
			continue
		var t: int = FileAccess.get_modified_time(LOG_DIR.path_join(file))
		if t > best_t:
			best_t = t
			best = file
	if best == "":
		return ""
	var txt: String = FileAccess.get_file_as_string(LOG_DIR.path_join(best))
	return txt.right(LOG_TAIL) if txt.length() > LOG_TAIL else txt


## Machine paths carry the OS user name: replace them before
## the log leaves the game.
static func scrub(txt: String) -> String:
	var s: String = txt.replace(OS.get_user_data_dir(), "user://")
	for env in ["HOME", "USERPROFILE"]:
		var home: String = OS.get_environment(env)
		if home.length() > 3:
			s = s.replace(home, "~")
	return s

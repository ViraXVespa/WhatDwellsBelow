class_name SettingsService
extends RefCounted

## Settings/profile (design/systems/boot-and-flow.md, the closed
## service roster, CM-systems-settings-profile).
##
## Owns the profile's settings and their application. The settings
## themselves persist in the save service's profile store (save.md:
## the profile store holds settings); this service is the facade
## over that store — it loads the profile, fills per-key defaults
## for keys the save predates, applies settings at boot, and writes
## changes back through the save service, preserving keys it does
## not know (the profile is also the designated home for anything
## shared between characters, when a shared system arrives).
##
## Applying saved display/UI settings at boot lives here, not in
## the boot scene — in the demo it was an App chore, and the roster
## settles it here so it never lands in the boot scene by default.

const DEFAULT_SETTINGS := {
	"language": "en",
	"last_seen_version": "",
	"camera_zoom": 1.0,
	"hud_scale": 1.0,
	"sprite_filter": "nearest",
	"display_mode": "windowed",
	# The pause menu's last-used page (menus-and-hud.md: plain
	# pause opens on the last-used page, falling back to
	# Inventory). A profile-level UI preference, so it lives with
	# the settings; "" means no page has been used yet.
	"pause_last_page": "",
	# Opt-in salvage (inventory-and-gear.md): off by default,
	# with the demo's two keep-bars — a duplicate meeting either
	# bar is kept. A bar of 0 is no bar at all (it protects
	# nothing), so with neither bar set salvage breaks nothing
	# down: the toggle alone never destroys a piece.
	"salvage_spare_gear": false,
	"salvage_finish_at_least": 0.0,
	"salvage_fortune_at_least": 0.0,
}

var _save: SaveService
var _loc: LocService
var _profile: Dictionary = {}
var _loaded := false
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


## The composer hands the service the two things it works through:
## the save service (persistence) and localization (boot applies
## the saved language through the one string door).
func bind(save: SaveService, loc: LocService) -> void:
	_save = save
	_loc = loc


## Load the profile store and make its settings current. A fresh
## profile is the defaults; a refused (below-floor) profile is a
## problem, surfaced — never silently replaced.
func load_profile() -> bool:
	if _save == null:
		_add_problem("settings service used before bind()")
		return false
	var result := _save.load_store("profile")
	if str(result.get("status", "")) == "unsupported":
		_add_problem("profile save refused: %s" % str(result.get("problems", [])))
		return false
	_profile = (result["data"] as Dictionary).duplicate(true)
	var settings: Dictionary = (_profile.get("settings", {}) as Dictionary).duplicate(true)
	for key in DEFAULT_SETTINGS:
		if not settings.has(key):
			settings[key] = DEFAULT_SETTINGS[key]
	_profile["settings"] = settings
	if not _profile.has("shared"):
		_profile["shared"] = {}
	_loaded = true
	return true


func is_loaded() -> bool:
	return _loaded


## The current settings (a copy).
func settings() -> Dictionary:
	if not _loaded:
		return DEFAULT_SETTINGS.duplicate(true)
	return (_profile["settings"] as Dictionary).duplicate(true)


func get_setting(key: String) -> Variant:
	return settings().get(key, DEFAULT_SETTINGS.get(key))


## Change one setting and persist the whole profile through the
## save service. Unknown keys — in settings and elsewhere in the
## profile — are written back untouched (save.md: unknown keys are
## preserved data, not errors).
func set_setting(key: String, value: Variant) -> bool:
	if not _loaded and not load_profile():
		return false
	var settings: Dictionary = _profile["settings"]
	settings[key] = value
	_profile["settings"] = settings
	if not _save.save_store("profile", _profile):
		_add_problem("settings change for key %s failed to persist" % key)
		return false
	return true


## Apply the loaded settings at boot (boot-and-flow.md: boot is
## construct services → load the profile and apply settings →
## title). The language goes through the localization door; the
## display mode goes to the display server when there is a real
## one (a headless run records it as the effective value and moves
## on). Zoom, HUD scale, and sprite filter are consumed by the
## camera, HUD, and rendering when those are built — this service
## is their one source, via the getters below. Returns the
## effective settings the boot applied.
func apply_boot_settings() -> Dictionary:
	if not _loaded:
		load_profile()
	var effective := settings()
	if _loc != null:
		_loc.load_locale(str(effective.get("language", "en")))
	if DisplayServer.get_name() != "headless":
		match str(effective.get("display_mode", "windowed")):
			"fullscreen":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			_:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	return effective


func camera_zoom() -> float:
	return float(get_setting("camera_zoom"))


func hud_scale() -> float:
	return float(get_setting("hud_scale"))


func sprite_filter() -> String:
	return str(get_setting("sprite_filter"))


func display_mode() -> String:
	return str(get_setting("display_mode"))


func problems() -> Array[String]:
	return _problems.duplicate()


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("SettingsService: " + problem)

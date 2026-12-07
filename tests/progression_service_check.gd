extends SceneTree

## Behavioural check for the progression framework
## (design/systems/progression.md, CM-systems-progression).
##
## The Python suite (tests/test_progression_system.py) guards the
## code shape structurally; this script proves the behaviour: the
## curve's math (the doubling period, exact thresholds, fully
## uncapped levels), the paired grants (the greatstaff's melee
## feeding Strength and its special Magic, a kill's Hitpoints /
## Defense bonus), the demo's Combat Level calibration, the venue
## rule (hub XP permanent at once; dungeon XP at risk), run-end
## resolution (extraction keeps all; death and Dispel keep the
## 20% fragment, endings equal), pending XP surviving a mid-run
## quit through the run store, and the stat layer with its
## milestone keying persisting across service instances, the
## deepest-floor record and the out-levelling determination the
## quest generator's guardian gate consumes, and the golden
## progression save (written before the deepest-floor field
## existed) loading with the field's default filled.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/progression_service_check.gd
##
## Prints "WDB PROGRESSION CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise. All
## saves happen under user://progression_check/ — player saves
## are never touched.

const ROOT := "user://progression_check"
const UNIT := 100.0
const PERIOD := 14.0

var _failures: Array[String] = []
var _game_data: GameDataService


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe(ROOT)
	_game_data = GameDataService.new()
	_curve_math()
	_pairing_and_combat_level()
	_venue_and_resolution()
	_stats_and_milestones()
	_deepest_floor_and_outlevelling()
	_golden_save()
	if _failures.is_empty():
		print("WDB PROGRESSION CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _expect_near(actual: float, expected: float, label: String) -> void:
	if absf(actual - expected) > 0.01:
		_failures.append("%s (got %f, expected %f)" % [label, actual, expected])


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_wipe(path.path_join(name))
	for name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)


func _save_service() -> SaveService:
	var save := SaveService.new(ROOT)
	save.register_core_stores()
	return save


func _progression(save: SaveService) -> ProgressionService:
	var prog := ProgressionService.new()
	prog.bind(save, _game_data)
	return prog


# --- The curve --------------------------------------------------------

func _curve_math() -> void:
	_expect_near(XpCurve.xp_to_reach(1, UNIT, PERIOD), 0.0,
			"curve: level 1 is reached at 0 XP")
	_expect_near(XpCurve.xp_to_reach(2, UNIT, PERIOD), UNIT,
			"curve: the first step costs the unit")
	_expect_near(XpCurve.step_cost(15, UNIT, PERIOD), 2.0 * UNIT,
			"curve: the step cost doubles after 14 levels")
	_expect_near(XpCurve.step_cost(29, UNIT, PERIOD), 4.0 * UNIT,
			"curve: the step cost doubles again after 28 levels")
	for lv in [1, 2, 3, 14, 15, 28, 50, 100, 250, 500]:
		var reach := XpCurve.xp_to_reach(lv, UNIT, PERIOD)
		_expect(XpCurve.level_from_xp(reach, UNIT, PERIOD) == lv,
				"curve: the exact threshold of level %d reads as that level" % lv)
		_expect(XpCurve.level_from_xp(reach + XpCurve.step_cost(lv, UNIT, PERIOD) / 2.0,
				UNIT, PERIOD) == lv,
				"curve: halfway through level %d still reads as level %d" % [lv, lv])
		if lv > 1:
			_expect(XpCurve.level_from_xp(reach - 0.5, UNIT, PERIOD) == lv - 1,
					"curve: just under level %d's threshold reads as level %d" % [lv, lv - 1])
	_expect(XpCurve.level_from_xp(1.0e15, UNIT, PERIOD) >= 300,
			"curve: levels are fully uncapped (1e15 XP stands past level 300)")
	_expect(XpCurve.level_from_xp(0.0, UNIT, PERIOD) == 1,
			"curve: 0 XP is level 1")
	var mid := XpCurve.xp_to_reach(2, UNIT, PERIOD) + 50.0
	_expect_near(XpCurve.xp_into_level(mid, UNIT, PERIOD), 50.0,
			"curve: XP into the level is measured from its threshold")
	_expect(XpCurve.xp_ratio(mid, UNIT, PERIOD) > 0.0
			and XpCurve.xp_ratio(mid, UNIT, PERIOD) < 1.0,
			"curve: the ratio sits inside the level mid-way through it")
	_expect_near(XpCurve.xp_to_next(mid, UNIT, PERIOD),
			XpCurve.step_cost(2, UNIT, PERIOD) - 50.0,
			"curve: XP to next is the step's remainder")


# --- Pairing and Combat Level ------------------------------------------

func _pairing_and_combat_level() -> void:
	var save := _save_service()
	var prog := _progression(save)
	_expect(prog.open_character("pair-delver"), "pairing: the character opens")
	# The greatstaff's two partners (progression.md): its melee
	# feeds Strength, its special feeds Magic; both feed the
	# greatstaff proficiency.
	var applied := prog.grant_weapon_use("greatstaff",
			ProgressionService.KIND_ATTACK, 50.0, ProgressionService.VENUE_HUB)
	_expect_near(float(applied.get("greatstaff", 0.0)), 50.0,
			"pairing: a greatstaff attack grants greatstaff proficiency")
	_expect_near(float(applied.get("strength", 0.0)), 50.0,
			"pairing: a greatstaff attack grants Strength")
	_expect_near(prog.permanent_xp("magic"), 0.0,
			"pairing: a greatstaff attack grants no Magic")
	applied = prog.grant_weapon_use("greatstaff",
			ProgressionService.KIND_SPECIAL, 50.0, ProgressionService.VENUE_HUB)
	_expect_near(float(applied.get("magic", 0.0)), 50.0,
			"pairing: a greatstaff special grants Magic")
	_expect_near(prog.permanent_xp("greatstaff"), 100.0,
			"pairing: both greatstaff grants feed the one proficiency")
	# A kill: the weapon split plus the Hitpoints / Defense bonus.
	applied = prog.grant_kill("longbow", 22.0, ProgressionService.VENUE_HUB)
	_expect_near(float(applied.get("longbow", 0.0)), 22.0,
			"pairing: a kill grants the weapon proficiency")
	_expect_near(float(applied.get("ranged", 0.0)), 22.0,
			"pairing: a kill grants the partner style")
	_expect_near(float(applied.get("hitpoints", 0.0)), 11.0,
			"pairing: a kill grants the Hitpoints bonus")
	_expect_near(float(applied.get("defense", 0.0)), 11.0,
			"pairing: a kill grants the Defense bonus")
	# Refusals are loud, never silent.
	_expect(prog.grant_weapon_use("spoon", ProgressionService.KIND_ATTACK,
			10.0, ProgressionService.VENUE_HUB).is_empty(),
			"pairing: an unknown weapon type is refused")
	_expect_near(prog.grant("nonsense", 10.0, ProgressionService.VENUE_HUB), 0.0,
			"pairing: an unknown track is refused")
	_expect(not prog.problems().is_empty(),
			"pairing: refusals are recorded as problems")
	prog.close_character()

	# The demo's calibration (its combat-level doc): proficiency,
	# style, Defense, and Hitpoints all at 11 give Combat Level 11.
	var calib := _progression(_save_service())
	_expect(calib.open_character("calib-delver"), "CL: the character opens")
	var to_eleven := XpCurve.xp_to_reach(11, UNIT, PERIOD)
	for track in ["great-axe", "strength", "defense", "hitpoints"]:
		calib.grant(track, to_eleven, ProgressionService.VENUE_HUB)
		_expect(calib.level(track) == 11, "CL: %s stands at level 11" % track)
	_expect_near(calib.weapon_score("great-axe"), 11.0,
			"CL: the calibration weapon score is 11")
	_expect_near(calib.style_score("strength"), 11.0,
			"CL: the calibration style score is 11")
	_expect_near(calib.combat_level(), 11.0,
			"CL: the calibration Combat Level is 11")
	_expect(calib.combat_level_display() == 11,
			"CL: the displayed Combat Level is 11")
	# A style's standing is its best weapon's: the sword, granted
	# further, lifts the strength score above the great-axe's.
	calib.grant("sword", XpCurve.xp_to_reach(15, UNIT, PERIOD),
			ProgressionService.VENUE_HUB)
	_expect(calib.style_score("strength") > calib.weapon_score("great-axe"),
			"CL: a style's score follows its best proficiency")
	calib.close_character()


# --- Venue rule and run-end resolution -----------------------------------

func _venue_and_resolution() -> void:
	var save := _save_service()
	var prog := _progression(save)
	_expect(prog.open_character("run-delver"), "venue: the character opens")
	# Hub XP is permanent the moment it lands.
	prog.grant("fishing", 40.0, ProgressionService.VENUE_HUB)
	_expect_near(prog.permanent_xp("fishing"), 40.0,
			"venue: a hub grant is permanent at once")
	_expect_near(prog.pending_xp("fishing"), 0.0,
			"venue: a hub grant is never at risk")
	# Dungeon XP with no run in progress is refused.
	_expect_near(prog.grant("fishing", 10.0, ProgressionService.VENUE_DUNGEON), 0.0,
			"venue: a dungeon grant with no run is refused")
	# In a run, dungeon XP is pending — visible in the level,
	# absent from the permanent total.
	var session := CampaignSession.open(save, "run-delver")
	_expect(session != null, "venue: the campaign session opens")
	prog.attach_session(session)
	session.begin_run(1)
	prog.grant("fishing", 200.0, ProgressionService.VENUE_DUNGEON)
	prog.grant_weapon_use("great-axe", ProgressionService.KIND_ATTACK,
			60.0, ProgressionService.VENUE_DUNGEON)
	_expect_near(prog.pending_xp("fishing"), 200.0,
			"venue: dungeon XP is held pending")
	_expect_near(prog.permanent_xp("fishing"), 40.0,
			"venue: pending XP is not permanent yet")
	_expect_near(prog.total_xp("fishing"), 240.0,
			"venue: the standing total reads permanent + pending")
	# An unknown outcome refuses and leaves the pending XP intact.
	_expect(prog.resolve_run("victory").is_empty(),
			"resolution: an unknown outcome is refused")
	_expect_near(prog.pending_xp("fishing"), 200.0,
			"resolution: a refused resolution changes nothing")
	# A mid-run quit: the session saves, everything reopens, and
	# the at-risk XP is still there (save.md: run state persists).
	_expect(session.save_campaign(save), "venue: the campaign saves mid-run")
	prog.detach_session()
	var save2 := _save_service()
	var prog2 := _progression(save2)
	_expect(prog2.open_character("run-delver"), "venue: the character reopens")
	var session2 := CampaignSession.open(save2, "run-delver")
	_expect(session2 != null and session2.is_run_active(),
			"venue: the run resumes after the quit")
	prog2.attach_session(session2)
	_expect_near(prog2.pending_xp("fishing"), 200.0,
			"venue: pending XP survives the mid-run quit")
	_expect_near(prog2.pending_xp("great-axe"), 60.0,
			"venue: pending proficiency survives the mid-run quit")
	# Extraction keeps all of it.
	var summary := prog2.resolve_run(ProgressionService.OUTCOME_EXTRACTED)
	_expect_near(float(summary.get("keep_fraction", 0.0)), 1.0,
			"resolution: extraction keeps everything")
	_expect_near(prog2.permanent_xp("fishing"), 240.0,
			"resolution: extraction banks the full pending amount")
	_expect_near(prog2.pending_xp("fishing"), 0.0,
			"resolution: nothing stays pending after resolution")
	var entries: Array = summary.get("entries", [])
	_expect(entries.size() == 3,
			"resolution: the summary carries one entry per earning track")
	for entry in entries:
		_expect_near(float(entry["kept"]), float(entry["earned"]),
				"resolution: extraction keeps each track's full amount")
	# Death keeps the fragment; Dispel keeps the same fragment —
	# the endings are equals.
	session2.end_run(ProgressionService.OUTCOME_DEATH)
	session2.begin_run(2)
	prog2.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
	summary = prog2.resolve_run(ProgressionService.OUTCOME_DEATH)
	_expect_near(prog2.permanent_xp("mining"), 20.0,
			"resolution: death keeps the 20% fragment")
	session2.end_run(ProgressionService.OUTCOME_DISPEL)
	session2.begin_run(3)
	prog2.grant("mining", 100.0, ProgressionService.VENUE_DUNGEON)
	summary = prog2.resolve_run(ProgressionService.OUTCOME_DISPEL)
	_expect_near(prog2.permanent_xp("mining"), 40.0,
			"resolution: Dispel keeps the same 20% fragment")
	entries = summary.get("entries", [])
	_expect(entries.size() == 1, "resolution: the Dispel summary has its one entry")
	if entries.size() == 1:
		_expect_near(float(entries[0]["lost"]), 80.0,
				"resolution: the summary shows what the fragment cost")
	prog2.close_character()


# --- The stat layer --------------------------------------------------------

func _stats_and_milestones() -> void:
	var save := _save_service()
	var prog := _progression(save)
	_expect(prog.open_character("stat-delver"), "stats: the character opens")
	prog.record_stat("check_kills", 5.0)
	prog.record_stat("check_kills", 2.0)
	prog.record_stat("check_extracts")
	_expect_near(prog.stat_total("check_kills"), 7.0,
			"stats: lifetime totals accumulate in the one layer")
	_expect_near(prog.stat_total("check_extracts"), 1.0,
			"stats: a bare record counts one")
	_expect_near(prog.stat_total("check_never"), 0.0,
			"stats: an unrecorded total reads zero")
	var definitions := [
		{"id": "check-first-blood", "stat": "check_kills", "threshold": 5},
		{"id": "check-centurion", "stat": "check_kills", "threshold": 100},
	]
	_expect(prog.reached_milestones(definitions) == ["check-first-blood"],
			"stats: a milestone keys on the lifetime total it names")
	_expect(prog.claim_milestone("check-first-blood"),
			"stats: a reached milestone claims")
	_expect(not prog.claim_milestone("check-first-blood"),
			"stats: a milestone pays exactly once")
	_expect(prog.reached_milestones(definitions).is_empty(),
			"stats: a claimed milestone does not offer itself again")
	prog.close_character()
	# A fresh service over the same saves reads the same layer:
	# totals and claims are the character's, persisted.
	var save2 := _save_service()
	var prog2 := _progression(save2)
	_expect(prog2.open_character("stat-delver"), "stats: the character reopens")
	_expect_near(prog2.stat_total("check_kills"), 7.0,
			"stats: lifetime totals persist across instances")
	_expect(prog2.claimed_milestones() == ["check-first-blood"],
			"stats: milestone claims persist across instances")
	prog2.close_character()


# --- Deepest floor and out-levelling -------------------------------------

func _deepest_floor_and_outlevelling() -> void:
	# A note with no character open is refused loudly, never
	# silently eaten.
	var closed := _progression(_save_service())
	closed.note_floor_reached(3)
	_expect(not closed.problems().is_empty(),
			"deepest: a note with no character open was not refused")
	var save := _save_service()
	var prog := _progression(save)
	_expect(prog.open_character("deep-delver"), "deepest: the character opens")
	# A fresh character stands at the entrance: the read floors
	# at floor 1, and nothing is out-levelled.
	_expect(prog.deepest_floor() == 1,
			"deepest: a fresh character reads the entrance floor")
	_expect(prog.outlevelled_biomes({"ashen-reach": 5}).is_empty(),
			"outlevelled: nothing is out-levelled before any descent")
	# Standing ON a biome's final floor is not passing it: the
	# Gate Master at that floor has not fallen until the
	# character stands deeper (the stairs rule).
	prog.note_floor_reached(5)
	_expect(prog.deepest_floor() == 5, "deepest: the record takes the noted floor")
	_expect(prog.outlevelled_biomes({"ashen-reach": 5}).is_empty(),
			"outlevelled: a biome's final floor alone does not out-level it")
	prog.note_floor_reached(6)
	_expect(prog.outlevelled_biomes({"ashen-reach": 5}) == ["ashen-reach"],
			"outlevelled: one floor past the biome's end out-levels it")
	_expect(prog.outlevelled_biomes({"ashen-reach": 5, "frost-reach": 10,
			"the-deep": 100}) == ["ashen-reach"],
			"outlevelled: only fully passed biomes are named")
	# The record never shrinks.
	prog.note_floor_reached(3)
	_expect(prog.deepest_floor() == 6,
			"deepest: a shallower note does not shrink the record")
	prog.close_character()
	# The record persists across instances.
	var prog2 := _progression(_save_service())
	_expect(prog2.open_character("deep-delver"), "deepest: the character reopens")
	_expect(prog2.deepest_floor() == 6,
			"deepest: the record persists across instances")
	# A resumed run's floor folds in on attach: the session
	# stands on floor 9, deeper than the record.
	var session := CampaignSession.open(save, "deep-delver")
	_expect(session != null, "deepest: the campaign session opens")
	session.begin_run(9)
	prog2.attach_session(session)
	_expect(prog2.deepest_floor() == 9,
			"deepest: a resumed run's floor folds in on attach")
	prog2.detach_session()
	prog2.close_character()


# --- The golden save -------------------------------------------------------

## The golden progression save (tests/fixtures/saves/golden/
## progression/v1.json) is the store's shipped v1 shape — written
## before the deepest-floor field existed. It loads clean through
## the real discipline, presents its XP and stat layer exactly,
## and gains the field by the additive default (the store stays
## version 1): the read floors at the entrance, and the record
## grows and persists from there.
func _golden_save() -> void:
	var target := ROOT.path_join("characters/golden-delver")
	DirAccess.make_dir_recursive_absolute(target)
	var out := FileAccess.open(target.path_join("progression.json"), FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(
			"res://tests/fixtures/saves/golden/progression/v1.json"))
	out.close()
	var prog := _progression(_save_service())
	_expect(prog.open_character("golden-delver"), "golden: the golden save did not open")
	_expect_near(prog.permanent_xp("greatstaff"), 250.0,
			"golden: the golden XP did not present")
	_expect_near(prog.stat_total("kills"), 17.0,
			"golden: the golden stat layer did not present")
	_expect(prog.deepest_floor() == 1,
			"golden: a pre-field save reads the entrance floor")
	_expect(prog.problems().is_empty(),
			"golden: unexpected problems %s" % str(prog.problems()))
	prog.note_floor_reached(6)
	_expect(prog.outlevelled_biomes({"ashen-reach": 5}) == ["ashen-reach"],
			"golden: the grown record drives the determination")
	prog.close_character()
	var prog2 := _progression(_save_service())
	_expect(prog2.open_character("golden-delver"), "golden: the golden save did not reopen")
	_expect(prog2.deepest_floor() == 6, "golden: the grown record persisted")
	prog2.close_character()

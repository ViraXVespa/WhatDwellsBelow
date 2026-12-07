class_name ProgressionService
extends RefCounted

## Progression (design/systems/progression.md,
## CM-systems-progression).
##
## Owns the progression framework: the XP tracks and their
## levels, the paired grant rules, Combat Level, the run-XP risk
## model, and the one stat layer telemetry and achievements read.
## Combat, gathering, and the rest CALL the grant API as their
## systems land; this service is the framework they call, not a
## wiring of any one of them.
##
## The landscape (progression.md; skills.md's door):
## - the nine standalone skills — Fishing, Woodcutting, Mining,
##   Foraging, Crafting, Smithing, Cooking, Alchemy, Farming —
##   each with its OWN track. No umbrella anywhere: no track is
##   shared between skills, and no skill's XP pool feeds another.
## - the five combat skills — Strength, Magic, Ranged (styles)
##   and Defense, Hitpoints (survivability) — character-wide
##   levels, a separate layer from the nine.
## - one weapon proficiency track per weapon type, a third layer
##   again: a proficiency is not a combat skill and not one of
##   the nine. (Off-hand proficiencies are an open question in
##   progression.md — shield, tome, and quiver have NO tracks
##   here until that question settles; see _weapon_styles.)
##
## The numbers are gamewide data, never literals: the `progression`
## named set (data/sets/progression.json) carries the curve, the
## keep fraction, the venue rates, the kill bonus, and the weapon
## pairing table, and arrives through the game-data service.
##
## Persistence: permanent XP, the lifetime totals, and the claimed
## milestones live in the `progression` domain store (save.md's
## domain split — one store per domain, owned by its domain's
## service), registered with the save service in bind(). PENDING
## run XP — XP earned in the dungeon, at risk until the run ends —
## lives in the run state on the campaign session (boot-and-flow:
## run state is the session's), under PENDING_KEY in the session's
## run dict, so it persists with the resumable run and survives a
## mid-run quit exactly as the run does.
##
## The store also records the DEEPEST FLOOR the character has
## stood on — a permanent fact (meta-progression.md: how far down
## a character has reached stays reached). Flow notes it at the
## descent seams (the descent leg and the next-floor leg, the
## seams that move the run's floor), and attaching a session
## folds in the floor of a run resumed from before the record
## existed. The record is the input to out-levelling, below.
##
## OUT-LEVELLING — the determination the quest generator's
## guardian gate consumes (quests.md: errands may target
## guardians "once the player out-levels a biome"). Who decides
## out-levelling is progression's to answer; the generator
## consumes the determination and does not invent the formula.
## THE READING IMPLEMENTED HERE — flagged for Vira's review,
## because the docs name the concept but settle no formula: a
## biome is out-levelled once the character's deepest floor lies
## PAST the biome's final floor — the character has descended
## through the whole biome and out its bottom, which under the
## stairs rule (dungeon-generation.md: stairs stay locked until
## the floor's boss falls, and stairs are the only way deeper)
## means its Gate Master has fallen. "Out-level" is read as
## levelled-past in the descent — the floors are the game's
## levels. A Combat-Level threshold would need a per-biome
## expected-level table that no doc settles (enemy scaling math
## is explicitly deferred — shapes only), so this reading is
## built from settled facts alone: the descent's shape and the
## deepest-floor record. The caller supplies each biome's final
## floor (biome ids and spans are content, not framework — the
## same caller-supplied-definitions pattern as the milestone
## keying below).

const STORE_ID := "progression"
const STORE_VERSION := 1
const PENDING_KEY := "progression_run_xp"

const VENUE_HUB := "hub"
const VENUE_DUNGEON := "dungeon"

const OUTCOME_EXTRACTED := "extracted"
const OUTCOME_DEATH := "death"
const OUTCOME_DISPEL := "dispel"

const KIND_ATTACK := "attack"
const KIND_SPECIAL := "special"

## The nine standalone skills (skills.md's landscape).
const SKILLS: Array[String] = [
	"fishing", "woodcutting", "mining", "foraging",
	"crafting", "smithing", "cooking", "alchemy", "farming",
]
## The style combat skills.
const STYLES: Array[String] = ["strength", "magic", "ranged"]
## The survivability combat skills.
const SURVIVABILITY: Array[String] = ["defense", "hitpoints"]
## All five combat skills.
const COMBAT_SKILLS: Array[String] = [
	"strength", "magic", "ranged", "defense", "hitpoints",
]

var _save: SaveService
var _game_data: GameDataService
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}

# Framework numbers, loaded from the progression named set.
var _config_ok := false
var _xp_unit := 0.0
var _double_every := 0.0
var _keep_fraction := 0.0
var _venue_rates: Dictionary = {}
var _kill_bonus: Dictionary = {}
var _weapon_styles: Dictionary = {}

# The open character's permanent state (the progression store).
var _character_id := ""
var _xp: Dictionary = {}
var _stats: Dictionary = {}
var _claimed: Array[String] = []
var _deepest_floor := 0

# The attached campaign session and the run XP pending on it.
var _session: CampaignSession = null
var _pending: Dictionary = {}


## The composer hands the service the two things it works
## through: the save service (its domain store) and the game-data
## service (the framework numbers). Binding registers the store
## and loads the numbers; a malformed set is recorded in
## problems() and refuses grants rather than inventing defaults.
func bind(save: SaveService, game_data: GameDataService) -> void:
	_save = save
	_game_data = game_data
	_save.register_store(STORE_ID, SaveService.SCOPE_CHARACTER,
			STORE_VERSION,
			{"xp": {}, "stats": {}, "milestones_claimed": [],
				"deepest_floor": 0},
			Callable(self, "_validate_progression"))
	_load_config()


func problems() -> Array[String]:
	return _problems.duplicate()


func _load_config() -> void:
	_config_ok = false
	var set: Dictionary = _game_data.get_set("progression")
	if set.is_empty():
		_add_problem("progression data set is not loaded; the framework has no numbers")
		return
	var curve: Dictionary = set.get("curve", {})
	_xp_unit = float(curve.get("xp_unit", 0.0))
	_double_every = float(curve.get("double_every_levels", 0.0))
	_keep_fraction = float(set.get("run_end_keep_fraction", -1.0))
	_venue_rates = (set.get("venue_rates", {}) as Dictionary).duplicate(true)
	_kill_bonus = (set.get("kill_bonus_xp", {}) as Dictionary).duplicate(true)
	_weapon_styles = (set.get("weapon_styles", {}) as Dictionary).duplicate(true)
	if _xp_unit < 1.0 or _double_every < 1.0:
		_add_problem("progression set: the curve needs xp_unit >= 1 and double_every_levels >= 1")
		return
	if _keep_fraction < 0.0 or _keep_fraction > 1.0:
		_add_problem("progression set: run_end_keep_fraction must lie in [0, 1]")
		return
	for venue in [VENUE_HUB, VENUE_DUNGEON]:
		if not _venue_rates.has(venue) or float(_venue_rates[venue]) <= 0.0:
			_add_problem("progression set: venue_rates needs a positive '%s' rate" % venue)
			return
	for key in ["hitpoints", "defense"]:
		if not _kill_bonus.has(key) or float(_kill_bonus[key]) < 0.0:
			_add_problem("progression set: kill_bonus_xp needs a non-negative '%s'" % key)
			return
	if _weapon_styles.is_empty():
		_add_problem("progression set: weapon_styles is empty; no weapon can grant XP")
		return
	for weapon in _weapon_styles.keys():
		var row: Dictionary = _weapon_styles[weapon]
		if not STYLES.has(str(row.get("style", ""))) \
				or not STYLES.has(str(row.get("attack_partner", ""))):
			_add_problem("progression set: weapon '%s' pairs with an unknown style" % weapon)
			return
	_config_ok = true


## The store's structural mirror: xp and stats are dictionaries
## of numbers, milestones_claimed a list of ids. Unknown keys are
## preserved data (save.md), not errors.
func _validate_progression(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key in ["xp", "stats"]:
		if data.has(key):
			if typeof(data[key]) != TYPE_DICTIONARY:
				problems.append("key %s: expected a dictionary" % key)
			else:
				for track in (data[key] as Dictionary).keys():
					var value: Variant = (data[key] as Dictionary)[track]
					if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
						problems.append("key %s.%s: expected a number" % [key, str(track)])
	if data.has("milestones_claimed"):
		if typeof(data["milestones_claimed"]) != TYPE_ARRAY:
			problems.append("key milestones_claimed: expected an array")
		else:
			for entry in (data["milestones_claimed"] as Array):
				if typeof(entry) != TYPE_STRING:
					problems.append("key milestones_claimed: entries must be ids")
	if data.has("deepest_floor"):
		var deepest: Variant = data["deepest_floor"]
		if (typeof(deepest) != TYPE_INT and typeof(deepest) != TYPE_FLOAT) \
				or int(deepest) < 0:
			problems.append("key deepest_floor: expected a non-negative floor number")
	return problems


# --- Character lifecycle --------------------------------------------

## Open a character's progression: load the domain store through
## the save discipline. A refused (below-floor) store returns
## false and records the problem — progression is never
## half-opened over a save it could not read.
func open_character(character_id: String) -> bool:
	if _save == null:
		_add_problem("progression service used before bind()")
		return false
	var result := _save.load_store(STORE_ID, character_id)
	if str(result.get("status", "")) == "unsupported":
		_add_problem("progression store for %s refused: below the supported version floor"
				% character_id)
		return false
	_character_id = character_id
	var data: Dictionary = result["data"]
	_xp = (data.get("xp", {}) as Dictionary).duplicate(true)
	_stats = (data.get("stats", {}) as Dictionary).duplicate(true)
	_claimed.clear()
	for entry in (data.get("milestones_claimed", []) as Array):
		_claimed.append(str(entry))
	# A store written before the field existed loads with the
	# registered default (0) filled by the save service — the
	# field is purely additive, so the store stays version 1.
	_deepest_floor = int(data.get("deepest_floor", 0))
	for track in track_ids():
		if not _xp.has(track):
			_xp[track] = 0.0
	return true


## Close the open character, persisting first. The session (if
## any) is detached: pending run XP belongs to the run, and the
## run belongs to the session, not to the next character.
func close_character() -> void:
	_persist()
	_character_id = ""
	_xp.clear()
	_stats.clear()
	_claimed.clear()
	_deepest_floor = 0
	detach_session()


func character_id() -> String:
	return _character_id


func _persist() -> void:
	if _save == null or _character_id == "":
		return
	_save.save_store(STORE_ID, {
		"xp": _xp.duplicate(true),
		"stats": _stats.duplicate(true),
		"milestones_claimed": _claimed.duplicate(),
		"deepest_floor": _deepest_floor,
	}, _character_id)


# --- Tracks -----------------------------------------------------------

## Every XP track the framework knows: the nine skills, the five
## combat skills, and one proficiency per weapon type in the
## pairing table. Sorted, so summaries are deterministic.
func track_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.append_array(SKILLS)
	ids.append_array(COMBAT_SKILLS)
	for weapon in _weapon_styles.keys():
		ids.append(str(weapon))
	ids.sort()
	return ids


func is_track(track: String) -> bool:
	return SKILLS.has(track) or COMBAT_SKILLS.has(track) \
			or _weapon_styles.has(track)


## The weapon types with proficiency tracks (the pairing table's
## keys). Off-hand types are absent on purpose: whether shield,
## tome, and quiver carry proficiencies is open in
## progression.md, and no track exists here until it settles.
func weapon_types() -> Array[String]:
	var types: Array[String] = []
	for weapon in _weapon_styles.keys():
		types.append(str(weapon))
	types.sort()
	return types


# --- Session (pending run XP lives in run state) ----------------------

## Attach the campaign session: pending run XP is read out of the
## session's run state, and every change is written back through
## the session, so the run store persists it at flow's save seams
## and a mid-run quit resumes with the at-risk XP intact.
func attach_session(session: CampaignSession) -> void:
	_session = session
	_pending.clear()
	if _session == null:
		return
	var run := _session.run_data()
	var held: Dictionary = run.get(PENDING_KEY, {})
	for track in held.keys():
		_pending[str(track)] = float(held[track])
	# A run resumed from before the deepest-floor record existed
	# (or from any gap in the descent seams' noting) states the
	# floor it stands on in its run state; that floor was reached,
	# so the record folds it in.
	if _character_id != "" and _session.is_run_active():
		_fold_floor(_session.current_floor())


func detach_session() -> void:
	_session = null
	_pending.clear()


func _write_pending() -> void:
	if _session == null:
		return
	var run := _session.run_data()
	if _pending.is_empty():
		run.erase(PENDING_KEY)
	else:
		run[PENDING_KEY] = _pending.duplicate(true)
	_session.replace_run(run)


# --- Deepest floor and out-levelling --------------------------------

## Note that the character has stood on `floor_number` — flow
## calls this at the descent seams, when the run's floor is
## actually entered and saved. The record only ever grows: how
## far down a character has reached stays reached. A note with
## no character open is refused and recorded, never silent.
func note_floor_reached(floor_number: int) -> void:
	if _character_id == "":
		_add_problem("floor note refused: progression is not open on a character")
		return
	_fold_floor(floor_number)


func _fold_floor(floor_number: int) -> void:
	if floor_number > _deepest_floor:
		_deepest_floor = floor_number
		_persist()


## The deepest floor the character has reached, for consumers
## (the quest roll context is the first). Never below 1: floor 1
## is the descent's entrance, reached by standing at its top —
## a character who has never descended reads 1, so the first
## board can offer the first floor's errands.
func deepest_floor() -> int:
	return maxi(_deepest_floor, 1)


## The biomes the character out-levels, for quest generation
## (see the header for the reading, flagged for review):
## `biome_final_floors` maps each candidate biome's subject id
## to the final floor of its span, and a biome is out-levelled
## when the character's deepest floor lies past that final
## floor. Sorted, so consumers are deterministic.
func outlevelled_biomes(biome_final_floors: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for biome in biome_final_floors.keys():
		if _deepest_floor > int(biome_final_floors[biome]):
			out.append(str(biome))
	out.sort()
	return out


# --- Grants -----------------------------------------------------------

## Grant XP to one track at a venue. The venue rule
## (progression.md) is the whole of the risk model: hub XP is
## scaled by the hub rate and permanent the moment it lands;
## dungeon XP is scaled by the dungeon rate and held at risk as
## pending run XP until the run resolves. Returns the amount
## actually applied (post-rate), or 0 when the grant is refused
## (unknown track, bad venue, no character open, a dungeon grant
## with no run in progress) — a refusal is recorded in problems(),
## never silent.
func grant(track: String, amount: float, venue: String) -> float:
	if not _config_ok or _character_id == "":
		_add_problem("grant refused: progression is not open on a character")
		return 0.0
	if not is_track(track):
		_add_problem("grant refused: unknown XP track '%s'" % track)
		return 0.0
	if amount < 0.0:
		_add_problem("grant refused: negative amount for track '%s'" % track)
		return 0.0
	if amount == 0.0:
		return 0.0
	match venue:
		VENUE_HUB:
			var applied := amount * float(_venue_rates[VENUE_HUB])
			_xp[track] = float(_xp.get(track, 0.0)) + applied
			_persist()
			return applied
		VENUE_DUNGEON:
			if _session == null or not _session.is_run_active():
				_add_problem("grant refused: dungeon XP for '%s' with no run in progress" % track)
				return 0.0
			var applied := amount * float(_venue_rates[VENUE_DUNGEON])
			_pending[track] = float(_pending.get(track, 0.0)) + applied
			_write_pending()
			return applied
		_:
			_add_problem("grant refused: unknown venue '%s'" % venue)
			return 0.0


## Grant for using a weapon: the demo's paired grants
## (progression.md). The weapon type's proficiency and the
## partner combat skill gain together — `amount` to each. The
## partner for a basic attack is the pairing table's
## attack_partner (the greatstaff's melee feeds Strength, as the
## demo's staff did); for a special it is the weapon's own style.
## Returns the applied grants keyed by track, or an empty
## Dictionary for an unknown weapon or kind.
func grant_weapon_use(weapon_type: String, kind: String, amount: float,
		venue: String) -> Dictionary:
	if not _weapon_styles.has(weapon_type):
		_add_problem("weapon grant refused: unknown weapon type '%s'" % weapon_type)
		return {}
	var row: Dictionary = _weapon_styles[weapon_type]
	var partner := ""
	match kind:
		KIND_ATTACK:
			partner = str(row["attack_partner"])
		KIND_SPECIAL:
			partner = str(row["style"])
		_:
			_add_problem("weapon grant refused: unknown grant kind '%s'" % kind)
			return {}
	var applied: Dictionary = {}
	applied[weapon_type] = grant(weapon_type, amount, venue)
	applied[partner] = grant(partner, amount, venue)
	return applied


## Grant for a kill with a weapon: the weapon's paired split,
## plus the flat Hitpoints and Defense bonus the demo's kill rule
## stacks on top (progression.md: kills grant Hitpoints and
## Defense XP, on top of Defense-from-being-hit and
## Hitpoints-from-healing, which arrive as plain grant() calls
## from the systems that own those events). Returns the applied
## grants keyed by track.
func grant_kill(weapon_type: String, amount: float, venue: String) -> Dictionary:
	var applied := grant_weapon_use(weapon_type, KIND_ATTACK, amount, venue)
	if applied.is_empty():
		return {}
	applied["hitpoints"] = grant("hitpoints", float(_kill_bonus["hitpoints"]), venue)
	applied["defense"] = grant("defense", float(_kill_bonus["defense"]), venue)
	return applied


# --- Levels and Combat Level ------------------------------------------

func permanent_xp(track: String) -> float:
	return float(_xp.get(track, 0.0))


func pending_xp(track: String) -> float:
	return float(_pending.get(track, 0.0))


## Permanent + pending: what a track stands at right now. The
## demo read levels off run + permanent mid-run, and so does
## level() — the at-risk XP is visible in the level before it is
## safe, which is what makes losing it legible.
func total_xp(track: String) -> float:
	return permanent_xp(track) + pending_xp(track)


func level(track: String) -> int:
	return XpCurve.level_from_xp(total_xp(track), _xp_unit, _double_every)


func permanent_level(track: String) -> int:
	return XpCurve.level_from_xp(permanent_xp(track), _xp_unit, _double_every)


## One track's standing, shaped for display (the Skills page):
## the current level, the XP earned into it, the XP the next
## level costs, and the fraction between the two. Levels read off
## permanent + pending, as level() does.
func progress_detail(track: String) -> Dictionary:
	var total := total_xp(track)
	return {
		"level": level(track),
		"total_xp": total,
		"into_level": XpCurve.xp_into_level(total, _xp_unit, _double_every),
		"to_next": XpCurve.xp_to_next(total, _xp_unit, _double_every),
		"ratio": XpCurve.xp_ratio(total, _xp_unit, _double_every),
	}


## One weapon's style score: (proficiency + style + Defense +
## Hitpoints) / 4, equally weighted (progression.md; the demo's
## combat-level doc).
func weapon_score(weapon_type: String) -> float:
	if not _weapon_styles.has(weapon_type):
		_add_problem("score refused: unknown weapon type '%s'" % weapon_type)
		return 0.0
	var style := str((_weapon_styles[weapon_type] as Dictionary)["style"])
	return (float(level(weapon_type)) + float(level(style)) \
			+ float(level("defense")) + float(level("hitpoints"))) / 4.0


## A style's score. A style now has two weapon types where the
## demo had one; the style's proficiency standing is its best
## weapon's — the other three terms are shared, so this equals
## the better of the style's two weapon scores.
func style_score(style: String) -> float:
	if not STYLES.has(style):
		_add_problem("score refused: unknown style '%s'" % style)
		return 0.0
	var best := 0
	for weapon in _weapon_styles.keys():
		if str((_weapon_styles[weapon] as Dictionary)["style"]) == style:
			best = maxi(best, level(str(weapon)))
	return (float(best) + float(level(style)) \
			+ float(level("defense")) + float(level("hitpoints"))) / 4.0


## The global Combat Level: the highest of the three style
## scores, as the demo computed and displayed it.
func combat_level() -> float:
	var best := 0.0
	for style in STYLES:
		best = maxf(best, style_score(style))
	return best


## The displayed Combat Level: the global score rounded, never
## below 1 (the demo's HUD rule).
func combat_level_display() -> int:
	return maxi(1, int(round(combat_level())))


# --- Run-end resolution -------------------------------------------------

## Resolve the run's pending XP at its end — the one explicit
## resolution operation (progression.md). Extraction keeps all of
## it; death or Dispel keep the keep-fraction as permanent XP,
## the two endings equal. The kept amounts land in the permanent
## tracks (and the store), the pending state clears from the run,
## and the returned summary is the recap-shaped record the recap
## sequence consumes: one entry per track that earned, with what
## was earned, kept, and lost, and the permanent level before and
## after. An unknown outcome (or no session) refuses: the pending
## XP is left exactly as it was.
func resolve_run(outcome: String) -> Dictionary:
	var fraction := -1.0
	match outcome:
		OUTCOME_EXTRACTED:
			fraction = 1.0
		OUTCOME_DEATH, OUTCOME_DISPEL:
			fraction = _keep_fraction
		_:
			_add_problem("run resolution refused: unknown outcome '%s'" % outcome)
			return {}
	if _session == null:
		_add_problem("run resolution refused: no campaign session attached")
		return {}
	var entries: Array = []
	var tracks := _pending.keys()
	tracks.sort()
	for track in tracks:
		var earned := float(_pending[track])
		if earned <= 0.0:
			continue
		var before := permanent_level(str(track))
		var kept := earned * fraction
		_xp[str(track)] = float(_xp.get(str(track), 0.0)) + kept
		entries.append({
			"track": str(track),
			"earned": earned,
			"kept": kept,
			"lost": earned - kept,
			"level_before": before,
			"level_after": permanent_level(str(track)),
		})
	_pending.clear()
	_write_pending()
	_persist()
	return {"outcome": outcome, "keep_fraction": fraction, "entries": entries}


# --- The stat layer -----------------------------------------------------

## Record into the one stat layer: lifetime totals per character
## (progression.md). Gameplay systems count their events here,
## once; achievements key on these totals and reporting reads
## them — there is no second counting system.
func record_stat(stat_id: String, amount: float = 1.0) -> void:
	if _character_id == "":
		_add_problem("stat refused: progression is not open on a character")
		return
	if stat_id == "" or amount == 0.0:
		return
	_stats[stat_id] = float(_stats.get(stat_id, 0.0)) + amount
	_persist()


func stat_total(stat_id: String) -> float:
	return float(_stats.get(stat_id, 0.0))


## All lifetime totals (a copy).
func lifetime_stats() -> Dictionary:
	return _stats.duplicate(true)


## The milestone keying mechanism: given milestone definitions —
## {id, stat, threshold} dictionaries, content that lives with
## the achievement design, not in this framework — return the
## ids whose lifetime total has reached the threshold and that
## have not been claimed. Claiming is separate so the caller can
## pay the (permanent, character-specific) bonus first.
func reached_milestones(definitions: Array) -> Array[String]:
	var reached: Array[String] = []
	for definition in definitions:
		if typeof(definition) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = definition
		var id := str(row.get("id", ""))
		if id == "" or _claimed.has(id):
			continue
		if stat_total(str(row.get("stat", ""))) >= float(row.get("threshold", INF)):
			reached.append(id)
	return reached


## Record a milestone as claimed, so it pays exactly once.
## Returns false when it was already claimed.
func claim_milestone(milestone_id: String) -> bool:
	if _character_id == "":
		_add_problem("milestone claim refused: progression is not open on a character")
		return false
	if milestone_id == "" or _claimed.has(milestone_id):
		return false
	_claimed.append(milestone_id)
	_persist()
	return true


func claimed_milestones() -> Array[String]:
	return _claimed.duplicate()


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("ProgressionService: " + problem)

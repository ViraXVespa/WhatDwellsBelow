class_name GatheringService
extends RefCounted

## The gathering mechanics (design/systems/skills.md and the
## four gathering skill docs: fishing.md, woodcutting.md,
## mining.md, foraging.md).
##
## Owns the mechanics layer the four gathering skills share:
## the gathering loadout and its pre-run lock, the per-attempt
## resolution of a node (hit rolls, catch rolls, harvest rolls),
## the yields' landing in the inventory bag, the gathering XP
## grants through the progression service, and the quest
## system's resource_extracted notes. It owns no store: nodes
## are floor state (the generator places them — Phase 6 — and
## floor state is the run's), the loadout is run-scoped state
## the pre-run lock produces, and everything permanent lands in
## the stores of the services this one calls.
##
## The settled shape the mechanics implement:
## - Node families are data (GatherNode): at least one mining
##   and one wood family per biome in the full content, ore
##   grade / wood type as the biome's material identity. The
##   families shipped here are the gathering set's fixtures —
##   one per skill, the demo's mining/woodcutting numbers
##   carried as the reference split (Mining: 4 hits at 2.4 s,
##   65% per-hit; Woodcutting: 8 hits at 1.2 s, ~32% per-hit).
##   Per-biome families are DepthDriver subjects; the service
##   spawns nodes from records, so the source can change
##   without the mechanics moving.
## - Yields are a primary resource per hit plus a rare
##   secondary; material grade tiers are keyed to descent depth
##   (the set's grade bands). Roots are dual-sourced, as the
##   economy settle has it: Woodcutting's rare secondary and a
##   Foraging find both produce them.
## - The gathering skills share one XP curve and rate profile
##   (the progression framework's curve; the set's profile
##   numbers for what an attempt pays). Grants go through the
##   progression service at the venue the session states —
##   in a run, dungeon (at risk until the run resolves); the
##   same note progression itself enforces.
## - Gathering is NOT combat: nodes are not enemies, a work
##   attempt is not a strike, and nothing here routes through
##   the texel model or the enemy damage path. The host shape
##   is borrowed (a service the spaces call per attempt, the
##   family's interval_seconds as the host's work rhythm), the
##   damage path is not.
##
## The loadout: the gathering slot holds ONE tool and its
## paired kit, locked before a run starts (inventory-and-gear
## owns the rule; this service is its enforcement point at the
## mechanics layer). A tool can itself be gated by a level
## requirement in its associated skill — the pickaxe-gated-on-
## Mining rule: the gate rides the tool's descriptor (in
## production built from the tool's DepthDriver subject record)
## and is checked against the character's PERMANENT level in
## that skill at the lock — at-risk run XP does not unlock a
## tool the run itself would pay for. Locking while a run is
## in progress is refused: what you bring is what you gather
## with. Foraging's tool+kit pairing is unsettled in its doc
## (it may have none); the set's pairing table names only the
## three settled pairings, and a skill with no named kit locks
## with any kit — flagged here, as in the doc, as open.
##
## Fishing's shape differs, per its doc: the interesting roll
## is what you catch, not whether — a cast always produces
## something, and the quality-weighted catch table decides
## what. Depth moves the table through grade eligibility (the
## framework's grade tiers); how the weighting itself moves
## with Fishing level and tool quality is an open question in
## fishing.md and is NOT implemented — the raw weights decide,
## flagged here so the gap is visible. A cast does not deplete
## its spot (see GatherNode). Foraging's doc settles the least
## of the four — its patch model here (a few harvest attempts,
## each rolling its yield, no tool) is framework shape over the
## shared profile, flagged as such; what Foraging gathers and
## how its yields sort against Woodcutting's secondaries are
## the two docs' open questions, not settled by this code.

var _game_data: GameDataService
var _progression: ProgressionService = null
var _inventory: InventoryService = null
var _quests: QuestService = null
var _session: CampaignSession = null

var _config_ok := false
var _profile: Dictionary = {}
var _grade_bands: Array = []
var _kits: Dictionary = {}
var _families: Dictionary = {}

var _loadout: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _events: Array = []
var _problems: Array[String] = []
var _problem_seen: Dictionary = {}


func _init() -> void:
	_rng.randomize()


## The composer hands the service the game-data service (the
## gathering set: profile, grade bands, pairings, fixture
## families). A malformed set is recorded in problems() and the
## mechanics refuse work rather than inventing numbers.
func bind(game_data: GameDataService) -> void:
	_game_data = game_data
	_load_config()


## The progression service: gathering XP grants go through it,
## and the loadout's skill gates read its levels. Optional in
## the inventory service's sense — unbound, the mechanics still
## resolve and report every amount on their results; the grants
## themselves are what is lost.
func bind_progression(progression: ProgressionService) -> void:
	_progression = progression


## The inventory service: yields land in its bag through its
## material door. Required for work — a yield with nowhere to
## land is refused, never dropped on the floor of the code.
func bind_inventory(inventory: InventoryService) -> void:
	_inventory = inventory


## The quest service: resource extractions are noted into it
## (its canonical vocabulary — the extract and gather errands
## count them, and fish/cook advances on them, per the quest
## generator). Optional: unbound, extractions are simply not
## noted; they still ride this service's own outbox.
func bind_quests(quests: QuestService) -> void:
	_quests = quests


## Attach the campaign session: the run's venue and its lock
## state read from it, the way the progression service reads
## its pending XP from the same object.
func attach_session(session: CampaignSession) -> void:
	_session = session


func detach_session() -> void:
	_session = null


## Deterministic rolls for tests and fixtures; the live game
## leaves the service's RNG randomized.
func seed_rng(seed_value: int) -> void:
	_rng.seed = seed_value


func problems() -> Array[String]:
	return _problems.duplicate()


## Drain the event outbox: the events work has emitted since
## the last drain, in order.
func drain_events() -> Array:
	var out := _events.duplicate(true)
	_events.clear()
	return out


func _load_config() -> void:
	_config_ok = false
	if _game_data == null:
		_add_problem("gathering service bound without game data")
		return
	var set: Dictionary = _game_data.get_set("gathering")
	if set.is_empty():
		_add_problem("gathering data set is not loaded; the mechanics have no numbers")
		return
	_profile = (set.get("profile", {}) as Dictionary).duplicate(true)
	_grade_bands = (set.get("grade_bands", []) as Array).duplicate(true)
	_kits = (set.get("kits", {}) as Dictionary).duplicate(true)
	_families = (set.get("families", {}) as Dictionary).duplicate(true)
	for key in ["xp_per_hit", "xp_on_deplete", "xp_per_cast", "xp_per_harvest",
			"chance_per_level", "chance_per_quality", "chance_cap"]:
		if not _profile.has(key) or float(_profile.get(key, -1.0)) < 0.0:
			_add_problem("gathering set: profile needs a non-negative '%s'" % key)
			return
	if float(_profile["chance_cap"]) <= 0.0 or float(_profile["chance_cap"]) > 1.0:
		_add_problem("gathering set: profile chance_cap must lie in (0, 1]")
		return
	if _grade_bands.is_empty():
		_add_problem("gathering set: grade_bands is empty; depth keys no grades")
		return
	var last_floor := 0
	for band in _grade_bands:
		if int((band as Dictionary).get("min_floor", 0)) <= last_floor \
				or int((band as Dictionary).get("grade", 0)) < 1:
			_add_problem("gathering set: grade_bands must ascend by min_floor with grades >= 1")
			return
		last_floor = int((band as Dictionary)["min_floor"])
	for skill in _kits.keys():
		if not GatherNode.SKILLS.has(str(skill)) \
				or not GearRecord.is_id(str(_kits[skill])):
			_add_problem("gathering set: kits names an unknown skill or a malformed kit id")
			return
	for family_id in _families.keys():
		var family_problems := GatherNode.validate_family(_families[family_id])
		if not family_problems.is_empty():
			_add_problem("gathering set: family '%s': %s" % [family_id, family_problems[0]])
			return
	_config_ok = true


# --- Data reads -----------------------------------------------------------

## The fixture family ids the set ships (sorted).
func family_ids() -> Array[String]:
	var ids: Array[String] = []
	for family_id in _families.keys():
		ids.append(str(family_id))
	ids.sort()
	return ids


## One fixture family record (a copy), or {} for an unknown id.
func family(family_id: String) -> Dictionary:
	var record: Dictionary = _families.get(family_id, {})
	return record.duplicate(true)


## The material grade a floor's depth keys to.
func grade_for_floor(floor_number: int) -> int:
	return GatherNode.grade_for_floor(_grade_bands, floor_number)


## The kit a skill's tool pairs with, or "" when the pairing is
## unsettled for that skill (Foraging's, today).
func kit_for_skill(skill: String) -> String:
	return str(_kits.get(skill, ""))


# --- The loadout ------------------------------------------------------------

## The tool descriptor's shape — what the lock validates and
## the mechanics read. In production the descriptor is built
## from the tool's DepthDriver subject record at the export
## seam; the machinery validates its shape here and never asks
## where it came from (the gear machinery's descriptor
## discipline, carried over):
##   class_id    the tool's subject id
##   skill       its associated gathering skill
##   tool_family the family of nodes it works ("pickaxe")
##   quality     the tool instance's rolled Quality (default 1)
##   gate_level  the associated-skill level the tool requires
##               (0 = ungated)
static func validate_tool(tool: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not GearRecord.is_id(str(tool.get("class_id", ""))):
		problems.append("tool class_id must be a kebab-case subject id")
	if not GatherNode.SKILLS.has(str(tool.get("skill", ""))):
		problems.append("tool skill must be one of the four gathering skills")
	if not GearRecord.is_id(str(tool.get("tool_family", ""))):
		problems.append("tool tool_family must be a kebab-case tool id")
	if tool.has("quality") and (typeof(tool["quality"]) not in [TYPE_INT, TYPE_FLOAT]
			or float(tool["quality"]) < 0.0):
		problems.append("tool quality must be a non-negative number")
	if tool.has("gate_level") and (not GearRecord.is_int_value(tool["gate_level"])
			or int(tool["gate_level"]) < 0):
		problems.append("tool gate_level must be a non-negative integer")
	return problems


## Lock the gathering loadout for the run ahead: one tool and
## its paired kit. Refusals are plain-words data (the returned
## record's reason, and problems()): a malformed tool, a kit
## that is not the tool's pairing, a run already in progress,
## or a tool whose associated-skill gate the character has not
## met. Returns {"status": "locked", ...} on success.
func lock_loadout(tool: Dictionary, kit_class_id: String) -> Dictionary:
	var tool_problems := validate_tool(tool)
	if not tool_problems.is_empty():
		return _refuse("loadout refused: %s" % tool_problems[0])
	if _session != null and _session.is_run_active():
		return _refuse("loadout refused: the gathering loadout is locked "
				+ "once the run has started — what you bring is what you gather with")
	var skill := str(tool["skill"])
	var expected_kit := kit_for_skill(skill)
	if expected_kit != "" and kit_class_id != expected_kit:
		return _refuse("loadout refused: a %s tool pairs with the %s, not '%s'"
				% [skill, expected_kit, kit_class_id])
	var gate_level := int(tool.get("gate_level", 0))
	if gate_level > 0:
		if _progression == null or _progression.character_id() == "":
			return _refuse(("loadout refused: the %s gate on '%s' cannot be "
					+ "checked — progression is not open on a character")
					% [skill, str(tool["class_id"])])
		var level := _progression.permanent_level(skill)
		if level < gate_level:
			return _refuse(("loadout refused: '%s' is gated on %s %d; "
					+ "this delver is %s %d")
					% [str(tool["class_id"]), skill.capitalize(), gate_level,
						skill.capitalize(), level])
	_loadout = {
		"class_id": str(tool["class_id"]),
		"skill": skill,
		"tool_family": str(tool["tool_family"]),
		"quality": float(tool.get("quality", 1.0)),
		"gate_level": gate_level,
		"kit": kit_class_id,
	}
	return {"status": "locked", "loadout": _loadout.duplicate(true)}


## The locked loadout (a copy), or {} when none is locked.
func loadout() -> Dictionary:
	return _loadout.duplicate(true)


## Clear the lock (the run is over; the next run locks its own).
func clear_loadout() -> void:
	_loadout = {}


# --- Nodes ------------------------------------------------------------------

## Spawn a node of a fixture family at a floor. Returns null
## (and records the problem) for an unknown family or a broken
## set — a node is never half-spawned over bad data.
func spawn_node(family_id: String, floor_number: int) -> GatherNode:
	if not _config_ok:
		_add_problem("node refused: the gathering mechanics are not configured")
		return null
	var record := family(family_id)
	if record.is_empty():
		_add_problem("node refused: unknown family '%s'" % family_id)
		return null
	return GatherNode.spawn(family_id, record, floor_number, _grade_bands)


## Spawn a node from a caller-supplied family record — the
## DepthDriver seam: a biome subject's numbers arrive as a
## record of the same shape the set's fixtures use, validated
## by the same validator before a node is built from it.
func spawn_node_from_record(family_id: String, record: Dictionary,
		floor_number: int) -> GatherNode:
	if not _config_ok:
		_add_problem("node refused: the gathering mechanics are not configured")
		return null
	var record_problems := GatherNode.validate_family(record)
	if not record_problems.is_empty():
		_add_problem("node refused: family '%s': %s" % [family_id, record_problems[0]])
		return null
	return GatherNode.spawn(family_id, record, floor_number, _grade_bands)


# --- Work -------------------------------------------------------------------

## Work a node once, by its family's mechanic. The one door the
## spaces call; hit_node / cast_at / harvest are the named
## forms for call sites that know their mechanic. Every return
## is a record: {"status": "worked", ...} with the attempt's
## yields, XP, and the node's standing, or {"status":
## "refused", "reason": ...} in plain words.
func work_node(node: GatherNode) -> Dictionary:
	match node.mechanic():
		GatherNode.MECHANIC_HITS:
			return hit_node(node)
		GatherNode.MECHANIC_CAST:
			return cast_at(node)
		GatherNode.MECHANIC_HARVEST:
			return harvest(node)
	return _refuse("work refused: unknown mechanic '%s'" % node.mechanic())


## Strike a hit-family node (Mining, Woodcutting): the attempt
## rolls its yield at the chance the shared profile scales,
## lands what it won in the bag, and counts — in that order, so
## a yield that cannot land works nothing: the hit is not
## spent and the resource stays in the node.
func hit_node(node: GatherNode) -> Dictionary:
	var gate := _work_gate(node)
	if not gate.is_empty():
		return gate
	var row := node.yield_row()
	var yields: Array = []
	if _rng.randf() < _effective_chance(node):
		yields.append({"item": str(row["primary"]),
			"count": int(row["primary_count"]), "secondary": false})
		var secondary := str(row.get("secondary", ""))
		if secondary != "" and _rng.randf() < float(row["secondary_chance"]):
			yields.append({"item": secondary, "count": 1, "secondary": true})
	return _land_and_count(node, yields, float(_profile["xp_per_hit"]))


## Cast at a fishing spot: a cast always produces something —
## the quality-weighted catch table decides what, among the
## rows the spot's grade can produce. The spot is not depleted
## by casting (GatherNode carries the reasoning).
func cast_at(node: GatherNode) -> Dictionary:
	var gate := _work_gate(node)
	if not gate.is_empty():
		return gate
	var eligible := node.eligible_catches()
	if eligible.is_empty():
		return _refuse("cast refused: the spot's grade produces nothing "
				+ "from its catch table")
	var total_weight := 0.0
	for row in eligible:
		total_weight += float((row as Dictionary)["weight"])
	var pick := _rng.randf() * total_weight
	var caught: Dictionary = eligible[eligible.size() - 1]
	for row in eligible:
		pick -= float((row as Dictionary)["weight"])
		if pick < 0.0:
			caught = row
			break
	var yields: Array = [{"item": str(caught["item"]), "count": 1,
		"secondary": false}]
	return _land_and_count(node, yields, float(_profile["xp_per_cast"]))


## Harvest a forage patch once: an attempt rolls its yield like
## a hit (the patch model is framework shape — foraging.md
## settles the least of the four docs), and the patch's
## attempts are finite where a fishing spot's are not.
func harvest(node: GatherNode) -> Dictionary:
	var gate := _work_gate(node)
	if not gate.is_empty():
		return gate
	var row := node.yield_row()
	var yields: Array = []
	if _rng.randf() < _effective_chance(node):
		yields.append({"item": str(row["primary"]),
			"count": int(row["primary_count"]), "secondary": false})
		var secondary := str(row.get("secondary", ""))
		if secondary != "" and _rng.randf() < float(row["secondary_chance"]):
			yields.append({"item": secondary, "count": 1, "secondary": true})
	return _land_and_count(node, yields, float(_profile["xp_per_harvest"]))


## The checks every attempt passes before any dice roll, in
## the order a player meets them: the mechanics are configured,
## the node still has work in it, the loadout carries the
## family's tool, and yields have somewhere to land. Returns {}
## when the attempt may proceed, else the refusal record.
func _work_gate(node: GatherNode) -> Dictionary:
	if not _config_ok:
		return _refuse("work refused: the gathering mechanics are not configured")
	if node == null:
		return _refuse("work refused: no node")
	if node.depleted():
		return _refuse("work refused: the %s is depleted" % node.family_id())
	var needed := node.tool_family()
	if needed != "":
		if _loadout.is_empty():
			return _refuse(("work refused: a %s needs a %s in the gathering "
					+ "loadout, and no loadout is locked")
					% [node.family_id(), needed])
		if str(_loadout["tool_family"]) != needed:
			return _refuse(("work refused: a %s needs a %s; the loadout "
					+ "carries a %s") % [node.family_id(), needed,
						str(_loadout["tool_family"])])
	if _inventory == null or not _inventory.is_open():
		return _refuse("work refused: the bag is not open — yields have "
				+ "nowhere to land")
	return {}


## Land an attempt's yields in the bag, then count the attempt
## and pay its XP. Landing is all-or-nothing per attempt: every
## rolled yield must land (a merge always lands; a new stack
## needs a free tile), or the attempt is refused whole and the
## node keeps its work — a yield never vanishes into a full bag.
func _land_and_count(node: GatherNode, yields: Array, xp_amount: float) -> Dictionary:
	var at_risk := _venue() == ProgressionService.VENUE_DUNGEON
	# All-or-nothing, checked before anything lands: each yield
	# item with no bag stack yet needs a free tile (a merge into
	# a held stack always lands). If the tiles are not there,
	# the attempt is refused whole and the node keeps its work.
	var new_stacks := 0
	var seen: Dictionary = {}
	for entry in yields:
		var item := str((entry as Dictionary)["item"])
		if seen.has(item):
			continue
		seen[item] = true
		if _inventory.material_count(item) == 0:
			new_stacks += 1
	if new_stacks > _inventory.bag_capacity() - _inventory.bag_count():
		return _refuse(("work refused: the bag is full — the %s's yield "
				+ "stays in the node") % node.family_id())
	for entry in yields:
		var item := str((entry as Dictionary)["item"])
		var count := int((entry as Dictionary)["count"])
		_inventory.receive_material(item, count, at_risk)
	node.register_attempt()
	for entry in yields:
		var item := str((entry as Dictionary)["item"])
		var count := int((entry as Dictionary)["count"])
		_events.append({"event": GatherNode.EVENT_RESOURCE_GATHERED,
			"subject": item, "count": count,
			"secondary": bool((entry as Dictionary)["secondary"]),
			"skill": node.skill(), "family": node.family_id(),
			"floor": node.floor_number()})
		if _quests != null:
			_quests.note_event(QuestRecord.EVENT_RESOURCE_EXTRACTED,
					{"subject": item, "count": count,
						"floor": node.floor_number()})
	var just_depleted := node.depleted()
	var xp := xp_amount
	if just_depleted:
		xp += float(_profile["xp_on_deplete"])
		_events.append({"event": GatherNode.EVENT_NODE_DEPLETED,
			"family": node.family_id(), "skill": node.skill(),
			"floor": node.floor_number()})
	var applied := -1.0
	if _progression != null and _progression.character_id() != "":
		applied = _progression.grant(node.skill(), xp_amount, _venue())
		if just_depleted:
			applied += _progression.grant(node.skill(),
					float(_profile["xp_on_deplete"]), _venue())
	return {"status": "worked", "mechanic": node.mechanic(),
		"yields": yields, "xp": xp, "xp_applied": applied,
		"attempts_taken": node.attempts_taken(),
		"attempts_left": node.attempts_left(),
		"depleted": just_depleted}


## The per-attempt yield chance the shared profile scales: the
## family's base chance, grown by the gatherer's level in the
## associated skill and by the locked tool's Quality, capped
## by the profile. (The demo's scaling terms, as framework
## data; Fishing's cast does not use it — its table is the roll.)
func _effective_chance(node: GatherNode) -> float:
	var base := float(node.family().get("yield_chance", 0.0))
	var level := 1
	if _progression != null and _progression.character_id() != "":
		level = _progression.level(node.skill())
	var quality := 1.0
	if not _loadout.is_empty() \
			and str(_loadout.get("tool_family", "")) == node.tool_family():
		quality = float(_loadout.get("quality", 1.0))
	var chance := base + float(_profile["chance_per_level"]) * float(level - 1) \
			+ (quality - 1.0) * float(_profile["chance_per_quality"])
	return minf(float(_profile["chance_cap"]), chance)


## The venue the session states: dungeon while a run is in
## progress (yields at risk, XP at risk), hub otherwise.
func _venue() -> String:
	if _session != null and _session.is_run_active():
		return ProgressionService.VENUE_DUNGEON
	return ProgressionService.VENUE_HUB


func _refuse(reason: String) -> Dictionary:
	_add_problem(reason)
	return {"status": "refused", "reason": reason}


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("GatheringService: " + problem)

class_name BehaviourBlock
extends RefCounted

## A behaviour block: the per-enemy data that composes the
## primitive library (design/systems/enemy-ai.md, "behaviour is
## primitives in code, blocks in subjects";
## design/content/enemies-and-npcs.md, "one subject is one
## enemy's full content set").
##
## A block names which primitives the enemy uses, its role, its
## telegraph profile, and its tunables. Blocks are authored in
## DepthDriver as part of the subject record and arrive through
## the export; this class is the game-side half of that schema —
## the validator and the defaults the behaviour engine runs on.
##
## FLAGGED, not settled: the content doc names the block's exact
## field schema "integration-time specification, worked out with
## the DepthDriver side" (enemies-and-npcs.md, open questions).
## The field list below is the minimal game-side spec the
## primitives need, written to be reconciled with DepthDriver at
## integration time — it is deliberately small and extensible
## (new primitives and tunables are added here, by design
## decision, never by an authoring accident), and unknown fields
## fail loud rather than being silently carried, so drift between
## the two sides surfaces at parse time instead of mid-fight.
##
## Validation discipline matches the data layer's: `validate`
## answers every problem in plain words; `parse` refuses a block
## with any problem. Tunables a block omits take the schema's
## declared defaults — the defaults are part of this schema, so
## an omitted tunable is a stated value, never a silent one.

## The six settled roles (enemy-ai.md). Role is a field on the
## subject; the roster is closed by design, not by code habit.
const ROLES: Array[String] = [
	"bruiser", "tank", "ranged", "mage", "support", "skirmisher",
]

## The primitive vocabulary. Locomotion/engagement primitives
## (wander, chase, kite, hold_and_cast) pick how an engaged enemy
## moves; attack primitives (melee_strike, lunge, volley, cast)
## pick how its telegraph resolves; the rest are event
## primitives. The aggro/hunt/leash contract is not in this list:
## it is the shared core every block runs (enemy-ai.md settles
## it as one contract for all enemies).
const PRIMITIVES: Array[String] = [
	"wander", "chase", "kite", "hold_and_cast",
	"melee_strike", "lunge", "volley", "cast",
	"flee_for_reinforcements", "summon",
]

## Telegraph families (enemy-ai.md, the telegraph law): what the
## wind-up locks when it starts — melee locks a direction, ranged
## locks a direction on draw, cast locks a target position.
const TELEGRAPH_FAMILIES: Array[String] = ["melee", "ranged", "cast"]

## Tunable spec: name -> [default, minimum]. Every tunable is a
## number; the behaviour engine reaches behaviour only through
## these names (enemy-ai.md: tunables stay named tunables).
const TUNABLES := {
	"max_hp": [10.0, 0.01],
	"move_speed": [60.0, 0.0],
	"wander_speed_factor": [0.5, 0.0],
	"wander_radius": [48.0, 0.0],
	"wander_pause_seconds": [1.5, 0.0],
	"aggro_range": [240.0, 0.0],
	"leash_range": [320.0, 0.0],
	"hunt_duration": [3.0, 0.0],
	"attack_range": [30.0, 0.0],
	"attack_damage": [5.0, 0.0],
	"attack_cooldown": [1.2, 0.0],
	"kite_range": [160.0, 0.0],
	"kite_band": [24.0, 0.0],
	"cast_range": [200.0, 0.0],
	"lunge_range": [96.0, 0.0],
	"lunge_speed_factor": [3.0, 0.0],
	"volley_count": [3.0, 1.0],
	"volley_gap_seconds": [0.15, 0.0],
	"summon_interval": [8.0, 0.0],
	"summon_count": [1.0, 1.0],
	"poise_max": [30.0, 0.0],
	"poise_resist": [0.0, 0.0],
	"stagger_seconds": [1.0, 0.0],
	"knockback_resist": [0.0, 0.0],
	"separation_radius": [20.0, 0.0],
	"flee_group_damage_fraction": [0.5, 0.0],
	"flee_speed_boost": [1.5, 1.0],
	"xp_value": [10.0, 0.0],
}

const TOP_LEVEL_FIELDS: Array[String] = [
	"role", "primitives", "telegraph", "tunables",
	"death_animation", "death_animation_seconds",
	"telegraph_animation", "phase_thresholds", "summon_subject",
]

var role: String = ""
var primitives: Array[String] = []
var telegraph_family: String = "melee"
var windup_seconds: float = 0.5
var tunables: Dictionary = {}
var death_animation: String = ""
var death_animation_seconds: float = 0.8
var telegraph_animation: String = "telegraph"
var phase_thresholds: Array[float] = []
var summon_subject: String = ""


## Every problem with a candidate block, in plain words; an
## empty answer means the block parses.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key in data.keys():
		if not TOP_LEVEL_FIELDS.has(str(key)):
			problems.append("behaviour block: unknown field '%s'" % str(key))
	if not data.has("role") or typeof(data["role"]) != TYPE_STRING \
			or not ROLES.has(str(data["role"])):
		problems.append("behaviour block: 'role' must be one of %s" % ", ".join(ROLES))
	if not data.has("primitives") or typeof(data["primitives"]) != TYPE_ARRAY \
			or (data["primitives"] as Array).is_empty():
		problems.append("behaviour block: 'primitives' must be a non-empty array")
	else:
		for primitive in data["primitives"]:
			if typeof(primitive) != TYPE_STRING or not PRIMITIVES.has(str(primitive)):
				problems.append("behaviour block: unknown primitive '%s'" % str(primitive))
	if data.has("telegraph"):
		if typeof(data["telegraph"]) != TYPE_DICTIONARY:
			problems.append("behaviour block: 'telegraph' must be an object")
		else:
			var telegraph: Dictionary = data["telegraph"]
			for key in telegraph.keys():
				if str(key) not in ["family", "windup_seconds"]:
					problems.append("behaviour block: unknown telegraph field '%s'" % str(key))
			if telegraph.has("family") and str(telegraph["family"]) not in TELEGRAPH_FAMILIES:
				problems.append("behaviour block: telegraph 'family' must be one of %s"
						% ", ".join(TELEGRAPH_FAMILIES))
			if telegraph.has("windup_seconds") and not _is_number(telegraph["windup_seconds"]) \
					or telegraph.has("windup_seconds") and float(telegraph["windup_seconds"]) < 0.0:
				problems.append("behaviour block: telegraph 'windup_seconds' must be a non-negative number")
	if data.has("tunables"):
		if typeof(data["tunables"]) != TYPE_DICTIONARY:
			problems.append("behaviour block: 'tunables' must be an object")
		else:
			var given: Dictionary = data["tunables"]
			for key in given.keys():
				if not TUNABLES.has(str(key)):
					problems.append("behaviour block: unknown tunable '%s'" % str(key))
				elif not _is_number(given[key]):
					problems.append("behaviour block: tunable '%s' must be a number" % str(key))
				elif float(given[key]) < float(TUNABLES[str(key)][1]):
					problems.append("behaviour block: tunable '%s' must be at least %s"
							% [str(key), str(TUNABLES[str(key)][1])])
	if not data.has("death_animation") or typeof(data["death_animation"]) != TYPE_STRING \
			or str(data["death_animation"]).is_empty():
		problems.append("behaviour block: 'death_animation' must name the authored death clip "
				+ "(authored death animation is required content, enemies-and-npcs.md)")
	if data.has("death_animation_seconds"):
		if not _is_number(data["death_animation_seconds"]) \
				or float(data["death_animation_seconds"]) < 0.0:
			problems.append("behaviour block: 'death_animation_seconds' must be a non-negative number")
	if data.has("phase_thresholds"):
		if typeof(data["phase_thresholds"]) != TYPE_ARRAY:
			problems.append("behaviour block: 'phase_thresholds' must be an array")
		else:
			var previous := 1.0
			for threshold in data["phase_thresholds"]:
				if not _is_number(threshold) or float(threshold) <= 0.0 or float(threshold) >= 1.0:
					problems.append("behaviour block: phase thresholds must be HP fractions in (0, 1)")
					break
				if float(threshold) >= previous:
					problems.append("behaviour block: phase thresholds must be strictly descending")
					break
				previous = float(threshold)
	if data.has("summon_subject"):
		if typeof(data["summon_subject"]) != TYPE_STRING or str(data["summon_subject"]).is_empty():
			problems.append("behaviour block: 'summon_subject' must be a subject id string")
	return problems


## Parses a block, or returns null when `validate` objects. The
## parsed block carries every tunable (defaults filled), so the
## engine never looks a name up twice.
static func parse(data: Dictionary) -> BehaviourBlock:
	if not validate(data).is_empty():
		return null
	var block := BehaviourBlock.new()
	block.role = str(data["role"])
	for primitive in data["primitives"]:
		block.primitives.append(str(primitive))
	if data.has("telegraph"):
		var telegraph: Dictionary = data["telegraph"]
		block.telegraph_family = str(telegraph.get("family", "melee"))
		block.windup_seconds = float(telegraph.get("windup_seconds", 0.5))
	for key in TUNABLES.keys():
		block.tunables[key] = float(TUNABLES[key][0])
	if data.has("tunables"):
		for key in (data["tunables"] as Dictionary).keys():
			block.tunables[str(key)] = float(data["tunables"][key])
	block.death_animation = str(data["death_animation"])
	block.death_animation_seconds = float(data.get("death_animation_seconds", 0.8))
	block.telegraph_animation = str(data.get("telegraph_animation", "telegraph"))
	if data.has("phase_thresholds"):
		for threshold in data["phase_thresholds"]:
			block.phase_thresholds.append(float(threshold))
	block.summon_subject = str(data.get("summon_subject", ""))
	return block


func has_primitive(primitive: String) -> bool:
	return primitives.has(primitive)


## One tunable by name. Names outside the schema are a caller
## bug, not data: push an error and answer the schema default
## rather than inventing a silent zero.
func tunable(name: String) -> float:
	if not TUNABLES.has(name):
		push_error("behaviour block: no such tunable '%s'" % name)
		return 0.0
	return float(tunables.get(name, float(TUNABLES[name][0])))


static func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]

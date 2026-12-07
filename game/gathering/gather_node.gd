class_name GatherNode
extends RefCounted

## A gathering node instance (design/systems/skills.md and the
## four gathering skill docs, CM-systems-fishing / -woodcutting /
## -mining / -skills-foraging).
##
## A node is a placed instance of a node FAMILY: the family's
## record carries its own numbers (hit count, yield table, catch
## table — the subject split in the skill docs: a family's numbers
## ride its record), and the node adds only what placement adds —
## the floor it stands on and the material grade that floor's
## depth keys it to, and how much of it has been worked. The
## mechanics (per-hit rolls, XP, bag landing, quest notes) live in
## the gathering service; this is the node's own state and the
## family record's one validator, the shape's home in the same
## way GearRecord is the gear instance's.
##
## Families come from two places, one shape: the gathering set's
## fixture families now (framework fixtures, in the combat set's
## sense), and per-biome DepthDriver subject records when content
## flows — the service spawns from a record either way, so the
## seam does not move when the source does.
##
## Depletion: hit and harvest families carry a finite attempt
## count and are done when it runs out — what a depleted node
## does next (respawn, regrowth) is the generator's concern, not
## the mechanics'. A fishing spot carries no attempt count: a
## cast does not use up water. Whether fishing spots should
## deplete at all is unsettled in fishing.md; the mechanics take
## no position beyond not inventing one.

## The gathering skills (skills.md's landscape — the four of the
## nine standalone skills that gather).
const SKILLS: Array[String] = ["fishing", "woodcutting", "mining", "foraging"]

## The node mechanics: hits (Mining, Woodcutting — strike the
## node, each hit rolls its yield), cast (Fishing — the catch
## table decides what a cast produces), harvest (Foraging — work
## a patch a few times, each attempt rolls its yield).
const MECHANIC_HITS := "hits"
const MECHANIC_CAST := "cast"
const MECHANIC_HARVEST := "harvest"
const MECHANICS: Array[String] = [MECHANIC_HITS, MECHANIC_CAST, MECHANIC_HARVEST]

## Events the gathering system emits (the established style: the
## inventory service's outbox dictionaries are the pattern, and
## the state-packet stream carries the same names). The quest
## system's canonical resource_extracted is noted into it
## separately — it is the quests' vocabulary, not this one.
const EVENT_RESOURCE_GATHERED := "resource_gathered"
const EVENT_NODE_DEPLETED := "node_depleted"

var _family_id := ""
var _family: Dictionary = {}
var _floor_number := 0
var _grade := 1
var _attempts_taken := 0


## Build a node from a family record at a floor, its grade read
## off the descent's grade bands. The record is copied — a node
## never aliases the set's (or a subject's) data.
static func spawn(family_id: String, family: Dictionary, floor_number: int,
		grade_bands: Array) -> GatherNode:
	var node := GatherNode.new()
	node._family_id = family_id
	node._family = family.duplicate(true)
	node._floor_number = floor_number
	node._grade = grade_for_floor(grade_bands, floor_number)
	return node


## The material grade a floor's depth keys to: the grade of the
## deepest band whose floor the descent has reached. Bands are
## the gathering set's framework data, ascending by min_floor.
static func grade_for_floor(grade_bands: Array, floor_number: int) -> int:
	var grade := 1
	for band in grade_bands:
		if floor_number >= int((band as Dictionary).get("min_floor", 1)):
			grade = int((band as Dictionary).get("grade", grade))
	return grade


## The yield row a grade draws from: the family's row for the
## grade, or the highest row at or below it (a family's table is
## not required to name every grade — deeper rows are its better
## stock, and a grade beyond the table takes its best row).
static func yield_row_for(family: Dictionary, grade: int) -> Dictionary:
	var rows: Array = family.get("yields", [])
	var best: Dictionary = {}
	for row in rows:
		var row_grade := int((row as Dictionary).get("grade", 0))
		if row_grade <= grade and (best.is_empty()
				or row_grade > int(best.get("grade", 0))):
			best = row
	if best.is_empty() and not rows.is_empty():
		best = rows[0]
	return (best as Dictionary).duplicate(true)


## The family record's validator — the mirror the game-data
## service's set check and any caller-supplied record (a
## DepthDriver subject's numbers, at the export seam) both answer
## to. Returns plain-words problems; empty means the record is
## workable.
static func validate_family(family: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not SKILLS.has(str(family.get("skill", ""))):
		problems.append("family skill must be one of the four gathering skills")
	if not MECHANICS.has(str(family.get("mechanic", ""))):
		problems.append("family mechanic must be one of %s" % ", ".join(MECHANICS))
		return problems
	var tool_family := str(family.get("tool_family", ""))
	if tool_family != "" and not GearRecord.is_id(tool_family):
		problems.append("family tool_family must be a kebab-case tool id or empty")
	if typeof(family.get("interval_seconds")) not in [TYPE_INT, TYPE_FLOAT] \
			or float(family.get("interval_seconds", -1.0)) < 0.0:
		problems.append("family interval_seconds must be a non-negative number")
	match str(family.get("mechanic", "")):
		MECHANIC_HITS, MECHANIC_HARVEST:
			if not GearRecord.is_int_value(family.get("hits")) \
					or int(family.get("hits", 0)) < 1:
				problems.append("family hits must be a positive integer")
			if typeof(family.get("yield_chance")) not in [TYPE_INT, TYPE_FLOAT] \
					or float(family.get("yield_chance", -1.0)) <= 0.0 \
					or float(family.get("yield_chance", -1.0)) > 1.0:
				problems.append("family yield_chance must lie in (0, 1]")
			var rows: Array = family.get("yields", [])
			if typeof(family.get("yields")) != TYPE_ARRAY or rows.is_empty():
				problems.append("family yields must be a non-empty list of grade rows")
			else:
				var seen_grades: Dictionary = {}
				for row in rows:
					if typeof(row) != TYPE_DICTIONARY:
						problems.append("family yield rows must be dictionaries")
						break
					var r: Dictionary = row
					if not GearRecord.is_int_value(r.get("grade")) \
							or int(r.get("grade", 0)) < 1:
						problems.append("yield row grade must be a positive integer")
						break
					if seen_grades.has(int(r["grade"])):
						problems.append("yield rows repeat grade %d" % int(r["grade"]))
						break
					seen_grades[int(r["grade"])] = true
					if not GearRecord.is_id(str(r.get("primary", ""))):
						problems.append("yield row primary must be a kebab-case item id")
						break
					if not GearRecord.is_int_value(r.get("primary_count")) \
							or int(r.get("primary_count", 0)) < 1:
						problems.append("yield row primary_count must be a positive integer")
						break
					if typeof(r.get("secondary_chance")) not in [TYPE_INT, TYPE_FLOAT] \
							or float(r.get("secondary_chance", -1.0)) < 0.0 \
							or float(r.get("secondary_chance", -1.0)) >= 1.0:
						problems.append("yield row secondary_chance must lie in [0, 1)")
						break
					var secondary := str(r.get("secondary", ""))
					if secondary != "" and not GearRecord.is_id(secondary):
						problems.append("yield row secondary must be a kebab-case item id")
						break
		MECHANIC_CAST:
			var table: Array = family.get("catch_table", [])
			if typeof(family.get("catch_table")) != TYPE_ARRAY or table.is_empty():
				problems.append("family catch_table must be a non-empty list of catch rows")
			else:
				for row in table:
					if typeof(row) != TYPE_DICTIONARY:
						problems.append("family catch rows must be dictionaries")
						break
					var r: Dictionary = row
					if not GearRecord.is_id(str(r.get("item", ""))):
						problems.append("catch row item must be a kebab-case item id")
						break
					if typeof(r.get("weight")) not in [TYPE_INT, TYPE_FLOAT] \
							or float(r.get("weight", 0.0)) <= 0.0:
						problems.append("catch row weight must be a positive number")
						break
					if not GearRecord.is_int_value(r.get("min_grade")) \
							or int(r.get("min_grade", 0)) < 1:
						problems.append("catch row min_grade must be a positive integer")
						break
	return problems


func family_id() -> String:
	return _family_id


## The family record (a copy).
func family() -> Dictionary:
	return _family.duplicate(true)


func skill() -> String:
	return str(_family.get("skill", ""))


func mechanic() -> String:
	return str(_family.get("mechanic", ""))


## The tool family the node needs in the gathering loadout, or
## "" when the family works without one (Foraging's pairing is
## unsettled in its doc; its fixture family declares none).
func tool_family() -> String:
	return str(_family.get("tool_family", ""))


## The family's work rhythm, in seconds between attempts — the
## host's timing data (the player stands and works at this
## interval, as in the demo); the mechanics resolve per attempt
## and own no clock.
func interval_seconds() -> float:
	return float(_family.get("interval_seconds", 0.0))


func floor_number() -> int:
	return _floor_number


func grade() -> int:
	return _grade


## Attempts the family allows before the node is done; 0 means
## the mechanic does not deplete the node (Fishing's casts).
func attempts_total() -> int:
	if mechanic() == MECHANIC_CAST:
		return 0
	return int(_family.get("hits", 0))


func attempts_taken() -> int:
	return _attempts_taken


func attempts_left() -> int:
	var total := attempts_total()
	if total <= 0:
		return -1
	return maxi(0, total - _attempts_taken)


func depleted() -> bool:
	var total := attempts_total()
	return total > 0 and _attempts_taken >= total


## Record one worked attempt (the service calls this only when
## the attempt's yields have landed — a refused attempt works
## nothing).
func register_attempt() -> void:
	_attempts_taken += 1


## This node's yield row at its grade (hit/harvest families).
func yield_row() -> Dictionary:
	return yield_row_for(_family, _grade)


## The catch rows this node's grade can produce (cast families):
## the table's rows whose minimum grade the node's grade meets.
func eligible_catches() -> Array:
	var out: Array = []
	for row in _family.get("catch_table", []):
		if int((row as Dictionary).get("min_grade", 1)) <= _grade:
			out.append((row as Dictionary).duplicate(true))
	return out

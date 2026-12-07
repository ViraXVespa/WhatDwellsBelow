class_name QuestRecord
extends RefCounted

## The quest record (design/systems/quests.md, CM-systems-quests).
##
## One rolled (or hand-authored) quest, as data. The demo's record
## — kind / type / need / have / reward / floor / name — is the
## seed shape; the rework extends it with `target_subject` (a
## DepthDriver subject id), `where` (biome and floor band), and a
## structured `reward` in place of the demo's one-word reward tag.
## The same record format serves rolled board errands and
## hand-authored story quests (the `source` field is the only
## difference): one tracker serves both, and the generator never
## impersonates story.
##
## A record is plain data — a Dictionary — so it persists in the
## quest domain store as-is and rides the state-packet surface
## unchanged. This class is the record's shape discipline: the
## field vocabulary, and `validate_record`, the structural check
## the store's validator and the generator both run. A record that
## fails validation is invalid data wherever it appears.
##
## Fields:
##   id             unique instance id within a character's unit
##   kind           the template id that rolled it (story quests
##                  name their authored kind the same way)
##   source         "board" (rolled) or "story" (hand-authored)
##   event          the canonical intake event that advances it
##   target_subject the DD subject id the errand points at
##   target_name    the authored named enemy's name, for named
##                  targets; "" otherwise (display names for
##                  ordinary subjects resolve through the string
##                  layer at the board, never stored here)
##   need / have    the condition count and progress toward it
##   floor          the placement floor for fetch-style errands
##                  (their object is placed, guaranteeing the
##                  errand is completable); 0 when nothing is placed
##   where          {biome, floor_min, floor_max} — the biome
##                  subject id and floor band the errand lives in
##   progress_mode  "persistent" (progress survives between
##                  delves) or "single_delve" (progress counts
##                  within one delve only)
##   reward         the structured reward (below)
##   title_key      the string-layer key the offer title is built
##                  from, with `title_args` as its format arguments
##   title_args     {target, count, ...} — subject ids and numbers,
##                  resolved to display text by the board
##   spawn_lock     true when accepting this quest holds the
##                  named-enemy spawn lock (vanquish errands)
##
## The structured reward — aimable and varied (quests.md): every
## component is optional, at least one must be present.
##   xp        [{skill, amount}] — XP that NAMES its skill(s),
##             tied to the errand's verb; the demo's random-skill
##             XP is ditched, so an xp component without a skill
##             is invalid here
##   gold      an integer amount
##   materials [{subject, count}] — crafting materials, by subject
##   recipe    a kit-recipe subject id (errands are a second
##             recipe source alongside dungeon drops)
##   unlock    a cosmetic / customization / hub-guild unlock
##             subject id
##   gear      {rarity} — a gear reward named by its rung on the
##             rarity ladder, never a hardcoded colour

## The canonical event vocabulary (quests.md, "Canonical quest
## events") — shared with the state-packet event stream
## (design/systems/state-packets.md). The first five are the
## intake events game systems note into the quest store; the last
## two are emitted BY the quest system, never noted into it.
const EVENT_ENEMY_KILLED := "enemy_killed"
const EVENT_RESOURCE_EXTRACTED := "resource_extracted"
const EVENT_ITEM_RETRIEVED := "item_retrieved"
const EVENT_BASE_CLEARED := "base_cleared"
const EVENT_GUARDIAN_KILLED := "guardian_killed"
const EVENT_QUEST_PROGRESSED := "quest_progressed"
const EVENT_QUEST_COMPLETED := "quest_completed"

const INTAKE_EVENTS: Array[String] = [
	EVENT_ENEMY_KILLED, EVENT_RESOURCE_EXTRACTED, EVENT_ITEM_RETRIEVED,
	EVENT_BASE_CLEARED, EVENT_GUARDIAN_KILLED,
]
const EMITTED_EVENTS: Array[String] = [
	EVENT_QUEST_PROGRESSED, EVENT_QUEST_COMPLETED,
]

const SOURCE_BOARD := "board"
const SOURCE_STORY := "story"
const SOURCES: Array[String] = [SOURCE_BOARD, SOURCE_STORY]

const MODE_PERSISTENT := "persistent"
const MODE_SINGLE_DELVE := "single_delve"
const PROGRESS_MODES: Array[String] = [MODE_PERSISTENT, MODE_SINGLE_DELVE]

## The rarity ladder (design/systems/inventory-and-gear.md): six
## rolled tiers, white to red. Gear rewards name a rung.
const RARITY_LADDER: Array[String] = [
	"white", "green", "blue", "purple", "orange", "red",
]

## Boss classification for target filtering (quests.md, "boss
## targets"): errands never target Gate Masters or milestone
## bosses; guardians only through the guardian-cull gate.
const BOSS_NONE := "none"
const BOSS_GUARDIAN := "guardian"
const BOSS_GATE_MASTER := "gate_master"
const BOSS_MILESTONE := "milestone"
const BOSS_CLASSES: Array[String] = [
	BOSS_NONE, BOSS_GUARDIAN, BOSS_GATE_MASTER, BOSS_MILESTONE,
]

const REWARD_COMPONENTS: Array[String] = [
	"xp", "gold", "materials", "recipe", "unlock", "gear",
]


## Subject ids are kebab-case, the same rule the data layer
## enforces for its files (game/services/game_data.gd). A quest
## referent is validated for SHAPE only — whether the subject
## exists is DepthDriver's business, and DD content does not flow
## yet.
static func is_subject_id(id: String) -> bool:
	if id.is_empty():
		return false
	for c in id:
		if not ("abcdefghijklmnopqrstuvwxyz0123456789-".contains(c)):
			return false
	return not id.begins_with("-") and not id.ends_with("-")


static func _is_int_value(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return float(value) == floor(float(value))
	return false


## The structural check for one record. Returns problem strings;
## empty means the record is well-formed. Unknown keys are NOT a
## problem — like the save discipline, they are preserved data a
## newer shape may have written, not errors.
static func validate_record(record: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if str(record.get("id", "")).is_empty():
		problems.append("quest record without an id")
	if str(record.get("kind", "")).is_empty():
		problems.append("quest record without a kind (template id)")
	if not SOURCES.has(str(record.get("source", ""))):
		problems.append("quest record source must be one of %s"
				% ", ".join(SOURCES))
	if not INTAKE_EVENTS.has(str(record.get("event", ""))):
		problems.append("quest record event '%s' is not a canonical intake event"
				% str(record.get("event", "")))
	if not is_subject_id(str(record.get("target_subject", ""))):
		problems.append("quest record target_subject '%s' is not a subject id"
				% str(record.get("target_subject", "")))
	if typeof(record.get("target_name", "")) != TYPE_STRING:
		problems.append("quest record target_name must be a string")
	if not _is_int_value(record.get("need")) or int(record.get("need", 0)) < 1:
		problems.append("quest record need must be a positive integer")
	if not _is_int_value(record.get("have")) or int(record.get("have", -1)) < 0:
		problems.append("quest record have must be a non-negative integer")
	if not _is_int_value(record.get("floor")) or int(record.get("floor", -1)) < 0:
		problems.append("quest record floor must be a non-negative integer")
	var where: Variant = record.get("where")
	if typeof(where) != TYPE_DICTIONARY:
		problems.append("quest record where must be an object")
	else:
		var w: Dictionary = where
		var biome := str(w.get("biome", ""))
		if not biome.is_empty() and not is_subject_id(biome):
			problems.append("quest record where.biome '%s' is not a subject id" % biome)
		if not _is_int_value(w.get("floor_min")) or not _is_int_value(w.get("floor_max")) \
				or int(w.get("floor_min", 0)) < 0 or int(w.get("floor_max", 0)) < 0:
			problems.append("quest record where floor band must be non-negative integers")
		elif int(w["floor_max"]) > 0 and int(w["floor_max"]) < int(w["floor_min"]):
			problems.append("quest record where floor band is empty (max below min)")
	if not PROGRESS_MODES.has(str(record.get("progress_mode", ""))):
		problems.append("quest record progress_mode must be one of %s"
				% ", ".join(PROGRESS_MODES))
	if typeof(record.get("title_key", "")) != TYPE_STRING \
			or str(record.get("title_key", "")).is_empty():
		problems.append("quest record without a title_key")
	if typeof(record.get("title_args", {})) != TYPE_DICTIONARY:
		problems.append("quest record title_args must be an object")
	if typeof(record.get("spawn_lock", false)) != TYPE_BOOL:
		problems.append("quest record spawn_lock must be a boolean")
	var reward: Variant = record.get("reward")
	if typeof(reward) != TYPE_DICTIONARY:
		problems.append("quest record reward must be an object")
	else:
		problems.append_array(validate_reward(reward))
	return problems


## The structured reward's shape: known components only, each
## well-formed, at least one present — a quest always pays
## something, and XP always names its skill.
static func validate_reward(reward: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if reward.is_empty():
		problems.append("quest reward is empty (a quest always pays something)")
	for key in reward.keys():
		if not REWARD_COMPONENTS.has(str(key)):
			problems.append("quest reward component '%s' is not a settled kind" % str(key))
	if reward.has("xp"):
		if typeof(reward["xp"]) != TYPE_ARRAY or (reward["xp"] as Array).is_empty():
			problems.append("quest reward xp must be a non-empty list of {skill, amount}")
		else:
			for grant in reward["xp"]:
				if typeof(grant) != TYPE_DICTIONARY \
						or str((grant as Dictionary).get("skill", "")).is_empty() \
						or not _is_int_value((grant as Dictionary).get("amount")) \
						or int((grant as Dictionary).get("amount", 0)) < 1:
					problems.append("quest reward xp grant must name a skill and a positive amount")
	if reward.has("gold"):
		if not _is_int_value(reward["gold"]) or int(reward["gold"]) < 1:
			problems.append("quest reward gold must be a positive integer")
	if reward.has("materials"):
		if typeof(reward["materials"]) != TYPE_ARRAY or (reward["materials"] as Array).is_empty():
			problems.append("quest reward materials must be a non-empty list of {subject, count}")
		else:
			for grant in reward["materials"]:
				if typeof(grant) != TYPE_DICTIONARY \
						or not is_subject_id(str((grant as Dictionary).get("subject", ""))) \
						or not _is_int_value((grant as Dictionary).get("count")) \
						or int((grant as Dictionary).get("count", 0)) < 1:
					problems.append("quest reward material must name a subject and a positive count")
	if reward.has("recipe"):
		if not is_subject_id(str(reward["recipe"])):
			problems.append("quest reward recipe '%s' is not a subject id" % str(reward["recipe"]))
	if reward.has("unlock"):
		if not is_subject_id(str(reward["unlock"])):
			problems.append("quest reward unlock '%s' is not a subject id" % str(reward["unlock"]))
	if reward.has("gear"):
		if typeof(reward["gear"]) != TYPE_DICTIONARY \
				or not RARITY_LADDER.has(str((reward["gear"] as Dictionary).get("rarity", ""))):
			problems.append("quest reward gear must name a rarity on the ladder")
	return problems


## Whether the record's progress has reached its condition.
static func is_complete(record: Dictionary) -> bool:
	return int(record.get("have", 0)) >= int(record.get("need", 1))

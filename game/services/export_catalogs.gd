class_name ExportCatalogs
extends RefCounted

## The data document's catalogs, loaded and shape-checked for
## the export reader (game/services/export_reader.gd — the one
## door through which exported content enters the game): the
## flag catalog, the named conditions and the relation catalog
## (DepthDriver PR #297, the interaction-history design), and
## the decision-name index (DepthDriver issue #1911). The
## reader composes this set, judges the problems it reports as
## the export's corruption, and re-exports the catalogs through
## its own accessors, gated on the export being ready; this
## class only loads and holds. Definitions only — DepthDriver
## holds no playthrough state; the story service keeps the
## facts and walks the trees.

var _flags: Array = []
var _conditions: Array = []
var _relations: Array = []
var _decisions: Dictionary = {}


## The data document's catalogs (DepthDriver PR #297): the flag
## catalog (`flags`: plain flags, and stage flags with their stages
## in order), the named conditions (`conditions`: one definition
## tree each), and the relation catalog (`relations`, including
## each relation's recordable `interactions`). Definitions only —
## DepthDriver holds no playthrough state; the story service keeps
## the facts and walks the trees. The keys are a compatible
## addition: an export without them reads as empty catalogs, and a
## key of the wrong kind, an entry without its id, or a duplicate
## id is corruption, in plain words, like every shape break here.
## The decision-name index (`decisions`, DepthDriver issue #1911)
## loads with them, under the same discipline: an object keyed by
## subject (type/id), each entry an object of decision id to the
## list of its option ids — a shape break is corruption, and an
## export without the key reads as an empty index.
## What a condition tree MEANS is the evaluator's business; this
## reader checks only that each definition is an object with an id
## and exactly one tree shape at its top. The shape vocabulary is
## the condition vocabulary's one list (ConditionVocabulary —
## shared with the story service's evaluator, so the two cannot
## drift apart; it carries the `picked` leaf of DD PR #326 beside
## the original shapes).
func load_from(data: Dictionary, data_path: String) -> Array[String]:
	var problems: Array[String] = []
	if data.has("flags"):
		var flags: Variant = data["flags"]
		if typeof(flags) != TYPE_ARRAY:
			problems.append("export data document %s: 'flags' is not a list" % data_path)
		else:
			var seen: Dictionary = {}
			for entry in flags:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					problems.append("export data document: a flag entry is not an object with an id")
					continue
				var flag_id := str(entry["id"])
				if entry.has("stages"):
					var stages: Variant = entry["stages"]
					var stages_ok := typeof(stages) == TYPE_ARRAY
					if stages_ok:
						for stage in stages:
							if typeof(stage) != TYPE_STRING:
								stages_ok = false
					if not stages_ok:
						problems.append(
							"export data document: flag '%s' carries 'stages' that is not a list of stage names" % flag_id)
						continue
				if seen.has(flag_id):
					problems.append("export data document: duplicate flag id '%s'" % flag_id)
					continue
				seen[flag_id] = true
				_flags.append(entry)
	if data.has("conditions"):
		var conditions: Variant = data["conditions"]
		if typeof(conditions) != TYPE_ARRAY:
			problems.append("export data document %s: 'conditions' is not a list" % data_path)
		else:
			var seen: Dictionary = {}
			for entry in conditions:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					problems.append("export data document: a condition entry is not an object with an id")
					continue
				var condition_id := str(entry["id"])
				var shapes := 0
				for shape in ConditionVocabulary.SHAPE_KEYS:
					if entry.has(shape):
						shapes += 1
				if shapes != 1:
					problems.append(
						"export data document: condition '%s' does not carry exactly one condition tree" % condition_id)
					continue
				if seen.has(condition_id):
					problems.append("export data document: duplicate condition id '%s'" % condition_id)
					continue
				seen[condition_id] = true
				_conditions.append(entry)
	if data.has("relations"):
		var relations: Variant = data["relations"]
		if typeof(relations) != TYPE_ARRAY:
			problems.append("export data document %s: 'relations' is not a list" % data_path)
		else:
			var seen: Dictionary = {}
			for entry in relations:
				if typeof(entry) != TYPE_DICTIONARY \
						or typeof(entry.get("id")) != TYPE_STRING \
						or str(entry.get("id", "")).is_empty():
					problems.append("export data document: a relation entry is not an object with an id")
					continue
				var relation_id := str(entry["id"])
				var shape_ok := true
				for key in ["from", "to", "interactions"]:
					if entry.has(key):
						if typeof(entry[key]) != TYPE_ARRAY:
							shape_ok = false
						else:
							for member in entry[key]:
								if typeof(member) != TYPE_STRING:
									shape_ok = false
				if not shape_ok:
					problems.append(
						"export data document: relation '%s' carries a 'from', 'to' or 'interactions' that is not a list of names"
						% relation_id)
					continue
				if seen.has(relation_id):
					problems.append("export data document: duplicate relation id '%s'" % relation_id)
					continue
				seen[relation_id] = true
				_relations.append(entry)
	if data.has("decisions"):
		var decisions: Variant = data["decisions"]
		if typeof(decisions) != TYPE_DICTIONARY:
			problems.append("export data document %s: 'decisions' is not an object" % data_path)
		else:
			for subject_ref in (decisions as Dictionary).keys():
				var authored: Variant = (decisions as Dictionary)[subject_ref]
				if typeof(authored) != TYPE_DICTIONARY:
					problems.append(
						"export data document: the decisions entry for '%s' is not an object" % str(subject_ref))
					continue
				var by_decision: Dictionary = {}
				var bad_decision := ""
				for decision_id in (authored as Dictionary).keys():
					var options: Variant = (authored as Dictionary)[decision_id]
					var options_ok := typeof(options) == TYPE_ARRAY
					if options_ok:
						for option_id in (options as Array):
							if typeof(option_id) != TYPE_STRING:
								options_ok = false
								break
					if not options_ok:
						bad_decision = str(decision_id)
						break
					by_decision[str(decision_id)] = (options as Array).duplicate()
				if not bad_decision.is_empty():
					problems.append(
						"export data document: decision '%s' of '%s' does not carry a list of option ids"
						% [bad_decision, str(subject_ref)])
					continue
				_decisions[str(subject_ref)] = by_decision
	return problems


## The data document's catalogs and decision-name index, in
## authored order (see load_from).
func flags() -> Array:
	return _flags.duplicate(true)


func conditions() -> Array:
	return _conditions.duplicate(true)


func relations() -> Array:
	return _relations.duplicate(true)


## The decision-name index: {subject type/id: {decision id:
## [option ids, in authored order]}} — names only.
func decisions() -> Dictionary:
	return _decisions.duplicate(true)

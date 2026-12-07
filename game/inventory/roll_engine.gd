class_name RollEngine
extends RefCounted

## The roll engine (design/systems/inventory-and-gear.md, "the
## roll machinery carries", CM-systems-inventory-and-gear).
##
## Rolls gear from the gear rules set's data tables — pools are
## data, never roll code (the doc): a piece's affix rows are
## `base(item level, rarity) × Quality × Luck`, values rolled,
## not stamped, so two pieces of the same class and tier differ.
##
## The engine is deliberately narrow: it knows the rules set and
## an injected RNG, and nothing about stores, characters, or
## saves. Every roll draws ONLY from the injected generator, so
## a seeded generator makes rolls deterministic end to end (the
## behavioural check pins exactly that). The inventory service
## owns placement and persistence; the engine owns the dice.
##
## Source bands are explicit (the doc replaces the demo's vague
## chest language with bands): a drop's tier is picked by weight
## from the tiers inside its source's band, and no code path can
## produce a tier outside the band — impossibility by
## construction, not by filtering after the fact.

var _tiers: Dictionary = {}
var _ladder: Array[String] = []
var _affixes: Dictionary = {}
var _families: Dictionary = {}
var _sources: Dictionary = {}
var _white_quality := 1.0
var _white_luck := 1.0
var _quality_min := 0.0
var _quality_max := 0.0
var _luck_min := 0.0
var _luck_max := 0.0


## Build from the gear rules set (the game-data service's copy —
## already shape-checked at load; the inventory service validates
## the semantics it relies on before constructing the engine).
func _init(rules: Dictionary) -> void:
	for tier in rules.get("rarity_order", []):
		_ladder.append(str(tier))
	_tiers = (rules.get("rarity_tiers", {}) as Dictionary).duplicate(true)
	_affixes = (rules.get("affixes", {}) as Dictionary).duplicate(true)
	_families = (rules.get("slot_families", {}) as Dictionary).duplicate(true)
	_sources = (rules.get("sources", {}) as Dictionary).duplicate(true)
	var white: Dictionary = rules.get("white_fixed", {})
	_white_quality = float(white.get("quality", 1.0))
	_white_luck = float(white.get("luck", 1.0))
	var quality: Dictionary = rules.get("quality_range", {})
	_quality_min = float(quality.get("min", 0.0))
	_quality_max = float(quality.get("max", 0.0))
	var luck: Dictionary = rules.get("luck_range", {})
	_luck_min = float(luck.get("min", 0.0))
	_luck_max = float(luck.get("max", 0.0))


func source_ids() -> Array[String]:
	var ids: Array[String] = []
	for source in _sources.keys():
		ids.append(str(source))
	ids.sort()
	return ids


## The tiers a source can produce, in ladder order — its band,
## stated as data. Empty for an unknown source.
func source_band(source_id: String) -> Array[String]:
	var band: Array[String] = []
	if not _sources.has(source_id):
		return band
	var row: Dictionary = _sources[source_id]
	var lo := _ladder.find(str(row.get("min_tier", "")))
	var hi := _ladder.find(str(row.get("max_tier", "")))
	if lo < 0 or hi < lo:
		return band
	for i in range(lo, hi + 1):
		band.append(_ladder[i])
	return band


## Pick a drop's tier from its source's band, weighted by the
## band's weights. Only band tiers are reachable — this is the
## one door tier selection happens through.
func roll_tier(source_id: String, rng: RandomNumberGenerator) -> String:
	var band := source_band(source_id)
	if band.is_empty():
		return ""
	var weights: Dictionary = (_sources[source_id] as Dictionary).get("weights", {})
	var total := 0
	for tier in band:
		total += int(weights.get(tier, 0))
	if total <= 0:
		return ""
	var pick := rng.randi_range(1, total)
	for tier in band:
		pick -= int(weights.get(tier, 0))
		if pick <= 0:
			return tier
	return band[band.size() - 1]


## One affix's rolled value: base(item level, rarity) × Quality
## × Luck, where the base grows linearly with item level from
## the affix table and scales by the tier's base multiplier.
func affix_value(affix_id: String, item_level: int, rarity: String,
		quality: float, luck: float) -> float:
	var row: Dictionary = _affixes.get(affix_id, {})
	var base := float(row.get("base", 0.0)) \
			+ float(row.get("per_item_level", 0.0)) * float(maxi(0, item_level - 1))
	var tier: Dictionary = _tiers.get(rarity, {})
	return base * float(tier.get("base_multiplier", 1.0)) * quality * luck


## Roll a dungeon drop: the tier comes from the source's band,
## Quality and Luck from their ranges (white's are the fixed
## values — the starter tier never varies), and the affix rows
## are the family's primaries plus the tier's bonus count drawn
## from the family pool under the no-duplicate rule.
func roll_drop(descriptor: Dictionary, source_id: String, item_level: int,
		rng: RandomNumberGenerator) -> Dictionary:
	var rarity := roll_tier(source_id, rng)
	if rarity == "":
		return {}
	var quality := _white_quality if rarity == "white" \
			else rng.randf_range(_quality_min, _quality_max)
	var luck := _white_luck if rarity == "white" \
			else rng.randf_range(_luck_min, _luck_max)
	var instance := GearRecord.blank()
	instance["class_id"] = str(descriptor.get("class_id", ""))
	instance["slot"] = str(descriptor.get("slot", ""))
	instance["type"] = str(descriptor.get("type", ""))
	instance["kind"] = GearRecord.KIND_GEAR
	instance["item_level"] = maxi(1, item_level)
	instance["rarity"] = rarity
	instance["quality"] = quality
	instance["luck"] = luck
	instance["selectable_starter"] = bool(descriptor.get("selectable_starter", false))
	instance["affixes"] = _roll_affixes(str(descriptor.get("slot", "")),
			rarity, maxi(1, item_level), quality, luck, rng, [])
	return instance


## Roll a forged piece: rarity and item level are the player's
## picks (the service enforces the book's unlock and the item
## level clamp), Quality rolls in its range, and Luck rolls in
## the forge-luck window — [floor × peak, peak) against the
## book's analyzed peak for the type + rarity, so the forge can
## approach the peak and the dungeon remains the only source of
## a new one. Locked traits (already validated against the book
## by the service) occupy bonus slots first.
func roll_forged(descriptor: Dictionary, rarity: String, item_level: int,
		locks: Array, luck_peak: float, luck_window_floor: float,
		rng: RandomNumberGenerator) -> Dictionary:
	var quality := rng.randf_range(_quality_min, _quality_max)
	var luck := rng.randf_range(luck_window_floor * luck_peak, luck_peak)
	# randf_range can return its upper bound; the window is
	# open at the top — a forged piece never equals the peak.
	if luck >= luck_peak:
		luck = luck_peak * luck_window_floor
	var instance := GearRecord.blank()
	instance["class_id"] = str(descriptor.get("class_id", ""))
	instance["slot"] = str(descriptor.get("slot", ""))
	instance["type"] = str(descriptor.get("type", ""))
	instance["kind"] = GearRecord.KIND_GEAR
	instance["item_level"] = maxi(1, item_level)
	instance["rarity"] = rarity
	instance["quality"] = quality
	instance["luck"] = luck
	instance["selectable_starter"] = bool(descriptor.get("selectable_starter", false))
	instance["affixes"] = _roll_affixes(str(descriptor.get("slot", "")),
			rarity, maxi(1, item_level), quality, luck, rng, locks)
	return instance


## Build a white: the starter path's piece — primary affix only,
## fixed Quality and Luck, never rolled. Deterministic by
## construction (a "pick one" family takes its first listed
## primary), because a character's permanent starter must be
## the same piece every time it is derived.
func make_white(descriptor: Dictionary, item_level: int) -> Dictionary:
	var instance := GearRecord.blank()
	instance["class_id"] = str(descriptor.get("class_id", ""))
	instance["slot"] = str(descriptor.get("slot", ""))
	instance["type"] = str(descriptor.get("type", ""))
	instance["kind"] = GearRecord.KIND_GEAR
	instance["item_level"] = maxi(1, item_level)
	instance["rarity"] = "white"
	instance["quality"] = _white_quality
	instance["luck"] = _white_luck
	instance["selectable_starter"] = bool(descriptor.get("selectable_starter", false))
	var primaries := _primaries_for(str(descriptor.get("slot", "")), null)
	instance["affixes"] = _rows(primaries, maxi(1, item_level),
			"white", _white_quality, _white_luck)
	return instance


## The primary affix ids a piece of this family carries. A
## "pick one" family (the quiver: Attack Speed or Damage) takes
## a random one when an RNG is at hand, its first listed one
## when the piece is built deterministically (whites).
func _primaries_for(family_id: String, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	var family: Dictionary = _families.get(family_id, {})
	var listed: Array = family.get("primaries", [])
	if str(family.get("primary_pick", "all")) == "one" and not listed.is_empty():
		if rng == null:
			out.append(str(listed[0]))
		else:
			out.append(str(listed[rng.randi_range(0, listed.size() - 1)]))
		return out
	for primary in listed:
		out.append(str(primary))
	return out


## Affix rows for a roll: the primaries, then bonus picks.
## Bonus candidates are the family pool minus what is already
## on the piece, plus the doc's one exception — Damage and
## Defense may re-roll as a bonus on top of being the piece's
## primary (once; they are what make five-bonus pieces rollable
## at all). Forced picks (forge locks) are placed first and
## count against the tier's bonus count.
func _roll_affixes(family_id: String, rarity: String, item_level: int,
		quality: float, luck: float, rng: RandomNumberGenerator,
		forced: Array) -> Array:
	var family: Dictionary = _families.get(family_id, {})
	var tier: Dictionary = _tiers.get(rarity, {})
	var want := int(tier.get("bonus_affixes", 0))
	var picked: Array[String] = []
	var on_piece: Dictionary = {}
	var primaries := _primaries_for(family_id, rng)
	for primary in primaries:
		on_piece[primary] = 1
	for lock in forced:
		var affix_id := str(lock)
		if want <= 0:
			break
		if on_piece.has(affix_id):
			# A lock on the primary itself: for Damage/Defense it
			# buys the exception re-roll (a second row, a bonus
			# slot spent); any other primary is already guaranteed
			# and the lock is spent on nothing.
			if affix_id in ["damage", "defense"] and int(on_piece[affix_id]) < 2:
				picked.append(affix_id)
				on_piece[affix_id] = 2
				want -= 1
			continue
		picked.append(affix_id)
		on_piece[affix_id] = 1
		want -= 1
	var candidates: Array[String] = []
	for affix_id in family.get("pool", []):
		if not on_piece.has(str(affix_id)):
			candidates.append(str(affix_id))
	# The exception: a Damage or Defense primary may be drawn
	# once more as a bonus, so it re-enters the candidate list —
	# unless a lock already bought that second copy.
	for primary in primaries:
		if primary in ["damage", "defense"] and int(on_piece.get(primary, 0)) == 1:
			candidates.append(primary)
	while want > 0 and not candidates.is_empty():
		var index := rng.randi_range(0, candidates.size() - 1)
		var affix_id := candidates[index]
		candidates.remove_at(index)
		picked.append(affix_id)
		want -= 1
	var rows := _rows(primaries, item_level, rarity, quality, luck)
	rows.append_array(_rows(picked, item_level, rarity, quality, luck))
	return rows


func _rows(affix_ids: Array, item_level: int, rarity: String,
		quality: float, luck: float) -> Array:
	var rows: Array = []
	for affix_id in affix_ids:
		rows.append({"id": str(affix_id),
			"value": affix_value(str(affix_id), item_level, rarity, quality, luck)})
	return rows

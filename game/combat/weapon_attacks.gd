class_name WeaponAttacks
extends RefCounted

## The attack definitions: the combat set's weapon table,
## parsed into the shapes the player combat core runs on
## (design/systems/combat.md, CM-systems-combat).
##
## Attacks are DATA, never per-weapon code paths: a definition
## names a kind (melee_arc / projectile / area / lunge), its
## damage, timing, and shape numbers, and the core resolves
## every weapon through the same four shapes. The combat-data
## split the doc defers (which tunables live in DepthDriver
## subject records) moves rows between data homes; it does not
## change this shape.
##
## A loadout is what a starting configuration assembles from
## the definitions: the main-hand type's primary, and the
## special OPTIONS the configuration offers — a two-hander's
## two specials, or a combo's main-hand special + off-hand
## special + the main-hand's second special (the doc's
## "in place of the off-hand's" alternative, offered as an
## option like the others). Exactly one option is equipped at
## a time; that rule is the core's, not this parser's.

## Field defaults for an attack definition: a definition states
## the numbers its kind needs; the rest take these stated
## values, so an omitted number is a stated value, never a
## silent one.
const ATTACK_DEFAULTS := {
	"range": 0.0,
	"arc_degrees": 90.0,
	"duration_seconds": 0.4,
	"hit_at": 0.4,
	"knockback": 0.0,
	"poise_damage": 0.0,
	"projectile_speed": 0.0,
	"projectile_count": 1,
	"spread_degrees": 0.0,
	"pierce": false,
	"radius": 0.0,
	"target_distance": 0.0,
	"lunge_distance": 0.0,
	"mana_cost": 0.0,
	"cooldown_seconds": 0.0,
	"windup_seconds": 0.0,
	"recovery_seconds": 0.3,
}

const OFF_HAND_TYPES: Array[String] = ["shield", "tome", "quiver"]


## Fills a raw definition out to the full field set.
static func normalize(raw: Dictionary) -> Dictionary:
	var def: Dictionary = ATTACK_DEFAULTS.duplicate()
	for key in raw.keys():
		def[key] = raw[key]
	def["kind"] = str(def.get("kind", ""))
	def["damage"] = float(def.get("damage", 0.0))
	for field in ["range", "arc_degrees", "duration_seconds", "hit_at",
			"knockback", "poise_damage", "projectile_speed", "spread_degrees",
			"radius", "target_distance", "lunge_distance", "mana_cost",
			"cooldown_seconds", "windup_seconds", "recovery_seconds"]:
		def[field] = float(def[field])
	def["projectile_count"] = int(def["projectile_count"])
	def["pierce"] = bool(def["pierce"])
	return def


## Assembles the loadout a starting configuration carries.
## `weapons` is the combat set's weapon table; `configuration`
## is one entry of the starting_configurations set. Answers {}
## (with the reason in `problems`) when the configuration names
## a type the table does not define.
static func build_loadout(weapons: Dictionary, configuration: Dictionary,
		problems: Array[String]) -> Dictionary:
	var pieces: Array = configuration.get("pieces", [])
	if pieces.is_empty():
		problems.append("combat: configuration '%s' names no pieces"
				% str(configuration.get("id", "?")))
		return {}
	var main_type := str(pieces[0])
	if not weapons.has(main_type):
		problems.append("combat: no attack definitions for weapon type '%s'" % main_type)
		return {}
	var main: Dictionary = weapons[main_type]
	if not main.has("primary"):
		problems.append("combat: main-hand type '%s' defines no primary" % main_type)
		return {}
	var specials: Array[Dictionary] = []
	var main_specials: Array = main.get("specials", [])
	if pieces.size() == 1:
		# A two-hander: both of its special options.
		for entry in main_specials:
			specials.append(_special_option(entry, main_type))
	else:
		# A one-hand combo: the main-hand's first special and the
		# off-hand's special, plus the main-hand's second special
		# as the settled alternative to the off-hand's.
		var off_type := str(pieces[1])
		if not weapons.has(off_type):
			problems.append("combat: no attack definitions for off-hand type '%s'" % off_type)
			return {}
		if not main_specials.is_empty():
			specials.append(_special_option(main_specials[0], main_type))
		var off_specials: Array = (weapons[off_type] as Dictionary).get("specials", [])
		if not off_specials.is_empty():
			specials.append(_special_option(off_specials[0], off_type))
		if main_specials.size() > 1:
			specials.append(_special_option(main_specials[1], main_type))
	if specials.is_empty():
		problems.append("combat: configuration '%s' offers no special options"
				% str(configuration.get("id", "?")))
		return {}
	return {
		"configuration_id": str(configuration.get("id", "")),
		"main_type": main_type,
		"primary": normalize(main["primary"]),
		"specials": specials,
	}


static func _special_option(raw: Dictionary, source_type: String) -> Dictionary:
	var def := normalize(raw)
	def["id"] = str(raw.get("id", ""))
	def["name_key"] = str(raw.get("name_key", ""))
	def["source_type"] = source_type
	return def

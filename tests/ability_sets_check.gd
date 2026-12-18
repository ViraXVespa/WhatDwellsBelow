extends SceneTree

## Behavioural check for the ability-set swap (design/systems/
## input.md — the full gameplay map and Vira's 2026-12-14
## set-swap ruling; design/systems/combat.md, CM-systems-combat
## — the equipped special). Split out of combat_check.gd, which sits at its
## caps baseline (the shot_artifact_check precedent).
##
## The ruling, case by case: the swap changes the LB/RB
## character-ability pair and the equipped special — each set
## has its own special — while the weapon skills (the primary
## def, the main type) never move; the swap carries no
## cooldown and no gate, landing even while the equipped
## special is on cooldown; each set's cooldowns are its own,
## tick while the set is inactive, and stand as they were on
## swap-back (no reset, no sharing); combat.md's on-cooldown
## rule governs re-equipping a special WITHIN a set and never
## blocks the set swap; a pending re-equip belongs to the set
## it was made in and lands in that set at pause close.
##
## Run it headlessly after an import:
##
##   godot --headless --script tests/ability_sets_check.gd
##
## Prints "WDB ABILITY SETS CHECK OK" and exits 0 on success;
## prints one FAIL line per failure and exits 1 otherwise.

var _failures: Array[String] = []

const IDLE := {"move": Vector2.ZERO, "aim": Vector2.RIGHT}

const SPECIALS: Array = [
	{"id": "slam", "name_key": "ability.great_axe.slam",
		"source_type": "greataxe", "mana_cost": 20.0,
		"cooldown_seconds": 1.5, "kind": "area",
		"windup_seconds": 0.22, "recovery_seconds": 0.3,
		"damage": 29.0, "radius": 60.0, "target_distance": 84.0,
		"knockback": 320.0, "poise_damage": 60.0},
	{"id": "whirlwind", "name_key": "ability.great_axe.whirlwind",
		"source_type": "greataxe", "mana_cost": 20.0,
		"cooldown_seconds": 1.5, "kind": "area",
		"windup_seconds": 0.22, "recovery_seconds": 0.3,
		"damage": 12.0, "radius": 60.0, "target_distance": 84.0,
		"knockback": 200.0, "poise_damage": 20.0},
]

const TUNING := {"max_hp": 100.0, "mana_max": 100.0,
	"mana_regen": 0.0, "radius": 14.0, "move_speed": 200.0}


func _init() -> void:
	_model_and_scope()
	_cooldown_discipline()
	_pending_belongs_to_its_set()
	_undeclared_sets_default()
	if _failures.is_empty():
		print("WDB ABILITY SETS CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _make_core(declared: bool = true) -> PlayerCombat:
	var loadout := {
		"main_type": "greataxe",
		"primary": {"id": "greataxe_primary"},
		"specials": SPECIALS,
	}
	if declared:
		loadout["ability_sets"] = [
			{"a": "dawn_dash", "b": "iron_skin", "special": "whirlwind"},
			{"a": "night_step", "b": "ward_call", "special": "slam"},
		]
	var core := PlayerCombat.new()
	core.setup(loadout, TUNING, "hub", Vector2.ZERO)
	return core


func _tick(core: PlayerCombat, seconds: float,
		input: Dictionary = IDLE) -> void:
	var steps := int(round(seconds / 0.05))
	for i in steps:
		core.tick(0.05, input)


func _fire_special(core: PlayerCombat) -> void:
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"special_just": true})
	_tick(core, 0.3)


# --- Cases ---------------------------------------------------------------

## The model as data, and the swap's scope: the pair and the
## equipped special change; the weapon side never does. The
## swap has no cooldown — two swaps on consecutive ticks both
## land.
func _model_and_scope() -> void:
	var core := _make_core()
	var sets := core.ability_sets()
	_check(core.active_ability_set() == 0,
			"model: the core did not open on set 0")
	_check(core.equipped_special() == "whirlwind",
			"model: set 0's own special is not the equipped one")
	_check(sets.ability(0, "a") == "dawn_dash"
			and sets.ability(0, "b") == "iron_skin"
			and sets.ability(1, "a") == "night_step"
			and sets.ability(1, "b") == "ward_call",
			"model: the sets do not carry their declared pairs")
	var seen: Array[int] = []
	core.ability_set_swapped.connect(
			func(set_index: int) -> void: seen.append(set_index))
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"swap_just": true})
	_check(core.active_ability_set() == 1
			and core.equipped_special() == "slam",
			"scope: the swap did not change pair and special together")
	_tick(core, 0.05, {"move": Vector2.ZERO, "aim": Vector2.RIGHT,
			"swap_just": true})
	_check(core.active_ability_set() == 0
			and core.equipped_special() == "whirlwind",
			"scope: a second swap on the next tick did not land (a swap cooldown?)")
	_check(seen == [1, 0], "scope: the swap signal did not report both swaps")
	_check(core.main_type() == "greataxe"
			and str(core.primary_def().get("id", "")) == "greataxe_primary",
			"scope: the weapon side moved with the set")


## The cooldown discipline: a set's cooldown ticks while the
## set is inactive and stands as it was on swap-back; the
## other set's standings are untouched (no sharing); and the
## swap itself is never gated by a running cooldown, while
## the within-set re-equip rule still refuses on one.
func _cooldown_discipline() -> void:
	var core := _make_core()
	_fire_special(core)  # whirlwind, in set 0: cooldown 1.5 stands
	_check(core.cooldown_remaining("whirlwind") > 1.3,
			"cooldown: firing did not start set 0's cooldown")
	var answer := core.request_equip("slam")
	_check(str(answer["status"]) == "on_cooldown",
			"cooldown: the within-set rule no longer refuses on cooldown")
	core.swap_ability_set()
	_check(core.active_ability_set() == 1
			and core.equipped_special() == "slam",
			"cooldown: the set swap was gated by the running cooldown")
	_check(core.ability_sets().cooldown_in(1, "slam") == 0.0,
			"cooldown: set 1's standings were touched by set 0's firing")
	_tick(core, 0.5)
	core.swap_ability_set()
	var standing := core.cooldown_remaining("whirlwind")
	_check(standing > 0.8 and standing < 1.2,
			"cooldown: the inactive set's cooldown did not tick as it stood (got %f)"
			% standing)
	core.swap_ability_set()
	_fire_special(core)  # slam, in set 1
	_check(core.ability_sets().cooldown_in(1, "slam") > 1.3,
			"cooldown: firing in set 1 did not start set 1's own cooldown")
	core.swap_ability_set()
	_check(core.cooldown_remaining("whirlwind") < standing
			and core.cooldown_remaining("whirlwind") > 0.0,
			"cooldown: set 0's standing was reset or shared by set 1's firing")


## A pending re-equip belongs to the set it was made in: made
## in set 0, it is invisible in set 1, and pause closing lands
## it in set 0 with its fresh cooldown — set 1's own special
## and standings untouched.
func _pending_belongs_to_its_set() -> void:
	var core := _make_core()
	var answer := core.request_equip("slam")
	_check(str(answer["status"]) == "pending",
			"pending: an off-cooldown choice did not go pending in set 0")
	core.swap_ability_set()
	_check(core.pending_special() == "",
			"pending: set 0's pending choice leaked into set 1")
	_check(core.equipped_special() == "slam",
			"pending: set 1 lost its own special")
	core.note_pause_closed()
	_check(core.ability_sets().cooldown_in(1, "slam") == 0.0,
			"pending: the landing touched set 1's standings")
	core.swap_ability_set()
	_check(core.equipped_special() == "slam",
			"pending: pause closing did not land the choice in its own set")
	_check(core.cooldown_remaining("slam") > 1.4,
			"pending: the landed special did not start its fresh cooldown in set 0")


## A loadout that declares no sets still swaps: both sets
## default to the loadout's first special, the pair slots read
## empty, and nothing errors.
func _undeclared_sets_default() -> void:
	var core := _make_core(false)
	_check(core.equipped_special() == "slam",
			"default: an undeclared loadout did not open on its first special")
	_check(core.ability_sets().ability(0, "a") == "",
			"default: an undeclared pair slot does not read empty")
	core.swap_ability_set()
	_check(core.active_ability_set() == 1
			and core.equipped_special() == "slam",
			"default: the swap does not land on undeclared sets")

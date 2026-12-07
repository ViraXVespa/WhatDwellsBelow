class_name SpawnEcology
extends RefCounted

## The spawn ecology: ONE placement system with one discipline
## (design/systems/enemy-ai.md, "the spawn ecology is one
## system"; the tuning in data/sets/enemy_tuning.json).
##
## Room packs, hall travellers, ambushes, pressure waves, enemy
## bases, reinforcements, and summons are not five features:
## every one of them comes through the doors here, and every
## door enforces the same settled rules —
##
## - **everything is capped** (per-kind caps plus the shared
##   active-enemy cap);
## - **everything that grants XP is budgeted** (the per-floor
##   XP budget's composition: room kills, plus capped ambushes,
##   plus capped pressure waves — a spawn that would overrun
##   its category's budget is refused whole);
## - **safe rooms are always enemy-free** — a spawn anchored in
##   or landing on a safe cell is refused, pressure included,
##   no exceptions;
## - **placement obeys the spawn law**: loose spawns
##   (reinforcements, pressure) land in the connected hallway
##   the player stands in, via the grid's BFS placement;
## - **reinforcements never arrive during a boss fight** (the
##   boss encounter seals that door while its ritual runs).
##
## A fled enemy's pending reinforcements are floor state the
## run save carries (enemy-ai.md, the flee event): `owe` /
## `pending` / `fulfil_pending` plus the floor-state round-trip
## (`to_floor_state` / `restore_floor_state`) are that
## dependency's shape here — the run save ferries the
## dictionary; the ecology owns what it means.
##
## Refusals are plain words in `last_refusal` and counted in
## the per-kind tallies; nothing here spawns partially or
## silently.

signal spawned(brain: EnemyBrain, kind: String)

const KIND_PACK := "pack"
const KIND_TRAVELLER := "traveller"
const KIND_AMBUSH := "ambush"
const KIND_PRESSURE := "pressure"
const KIND_REINFORCEMENT := "reinforcement"
const KIND_SUMMON := "summon"

var _tuning: Dictionary = {}
var _grid: FloorGrid
var _rng: RandomNumberGenerator
var _pool: Array = []  # [{subject_id, role, block (Dictionary)}]
var _active: Array[EnemyBrain] = []
var _pending_activation: Array[EnemyBrain] = []
var _activation_credit: float = 0.0
var _counts: Dictionary = {}
var _xp_spent: Dictionary = {"room": 0, "ambush": 0, "pressure": 0}
var _ambush_cells: Dictionary = {}  # Vector2i -> bool
var _boss_fight_active: bool = false
var _pending_reinforcements: int = 0
var _problems: Array[String] = []

var last_refusal: String = ""


func setup(tuning: Dictionary, grid: FloorGrid, rng: RandomNumberGenerator) -> void:
	_tuning = tuning
	_grid = grid
	_rng = rng
	for kind in [KIND_PACK, KIND_TRAVELLER, KIND_AMBUSH, KIND_PRESSURE,
			KIND_REINFORCEMENT, KIND_SUMMON]:
		_counts[kind] = 0


## The floor's pool: the subjects generation may place, each
## with its role and its raw behaviour block (parsed at spawn
## time — a malformed block refuses its spawn, fail-loud).
func set_floor_pool(entries: Array) -> void:
	_pool = entries.duplicate()


## Cells generation has anchored ambushes on: hall travellers
## are skipped there (ambushes stay the surprise).
func set_ambush_cells(cells: Array) -> void:
	_ambush_cells.clear()
	for cell in cells:
		_ambush_cells[cell] = true


func set_boss_fight_active(active: bool) -> void:
	_boss_fight_active = active


func active_enemies() -> Array[EnemyBrain]:
	return _active.duplicate()


func count(kind: String) -> int:
	return int(_counts.get(kind, 0))


func xp_spent(category: String) -> int:
	return int(_xp_spent.get(category, 0))


func problems() -> Array[String]:
	return _problems.duplicate()


## Room packs and enemy bases: a pack template's role slots,
## filled from the floor's pool. Streamed packs activate at
## the ecology's capped rate (room packs fill rooms as
## streaming admits them); unstreamed packs are live at once.
## Bases are packs anchored on a guarded room — same door,
## same discipline.
func spawn_pack(template_id: String, anchor_cell: Vector2i, streamed: bool = false) -> Array[EnemyBrain]:
	var template := _template(template_id)
	if template.is_empty():
		return _refuse("unknown pack template '%s'" % template_id)
	if _grid.is_safe(anchor_cell):
		return _refuse("safe rooms are always enemy-free (pack '%s')" % template_id)
	if not _grid.is_walkable(anchor_cell):
		return _refuse("pack '%s' anchor is not walkable" % template_id)
	var slots: Array = template["slots"]
	var picks := _pick_slots(slots)
	if picks.is_empty():
		return []
	if not _budget_allows("room", picks):
		return _refuse("pack '%s' would overrun the floor's room XP budget" % template_id)
	if _active.size() + _pending_activation.size() + picks.size() > _cap("max_active_enemies"):
		return _refuse("pack '%s' would exceed the active-enemy cap" % template_id)
	return _spawn_picks(picks, anchor_cell, KIND_PACK, "room", not streamed)


## Hall travellers: spaced along a corridor run of hallway
## cells, skipped on ambush cells.
func spawn_travellers(corridor_cells: Array) -> Array[EnemyBrain]:
	var spawned_brains: Array[EnemyBrain] = []
	var spacing := int(_placement("traveller_spacing"))
	var since_last := spacing
	for cell in corridor_cells:
		since_last += 1
		if since_last < spacing:
			continue
		var typed: Vector2i = cell
		if _ambush_cells.has(typed) or not _grid.is_hallway(typed):
			continue
		var pick := _pick_role(_traveller_role())
		if pick.is_empty():
			continue
		if not _budget_allows("room", [pick]) or _at_active_cap(1):
			break
		var brains := _spawn_picks([pick], typed, KIND_TRAVELLER, "room", true)
		if not brains.is_empty():
			spawned_brains.append_array(brains)
			since_last = 0
	return spawned_brains


## Ambushes: anchored on hallway cells outside rooms, spaced
## and capped per floor — hard-capped, because ambush kills
## grant XP.
func spawn_ambush(anchor_cell: Vector2i, size: int = 2) -> Array[EnemyBrain]:
	if count(KIND_AMBUSH) >= _cap("ambushes_per_floor"):
		return _refuse("the floor's ambush cap is reached")
	if not _grid.is_hallway(anchor_cell):
		return _refuse("ambushes anchor on hallway cells outside rooms")
	var picks: Array = []
	for i in size:
		var pick := _pick_role(_any_pool_role())
		if not pick.is_empty():
			picks.append(pick)
	if picks.is_empty():
		return _refuse("the floor pool has nothing to ambush with")
	if not _budget_allows("ambush", picks):
		return _refuse("the ambush would overrun the floor's ambush XP budget")
	if _at_active_cap(picks.size()):
		return _refuse("the ambush would exceed the active-enemy cap")
	_counts[KIND_AMBUSH] += 1
	return _spawn_picks(picks, anchor_cell, KIND_AMBUSH, "ambush", true)


## Pressure: the player idled outside a safe room (or stopped
## revealing map) for the tunable duration — a wave lands
## around them under the placement law, per-floor capped like
## everything else. The caller owns the idle clock; this door
## owns the rule and the cap.
func update_pressure(player_cell: Vector2i, idle_seconds: float,
		player_in_safe_room: bool) -> Array[EnemyBrain]:
	if player_in_safe_room:
		return []
	if idle_seconds < float(_tuning.get("pressure", {}).get("idle_seconds", 45.0)):
		return []
	if count(KIND_PRESSURE) >= _cap("pressure_waves_per_floor"):
		return _refuse("the floor's pressure-wave cap is reached")
	var size := int(_tuning.get("pressure", {}).get("wave_size", 3))
	var picks: Array = []
	for i in size:
		var pick := _pick_role(_any_pool_role())
		if not pick.is_empty():
			picks.append(pick)
	if picks.is_empty():
		return _refuse("the floor pool has nothing to pressure with")
	if not _budget_allows("pressure", picks):
		return _refuse("the pressure wave would overrun the floor's pressure XP budget")
	if _at_active_cap(picks.size()):
		return _refuse("the pressure wave would exceed the active-enemy cap")
	var spawn_cell := _grid.find_spawn_cell(player_cell,
			int(_placement("spawn_min_distance")), int(_placement("spawn_max_distance")), _rng)
	if spawn_cell == Vector2i(-1, -1):
		return _refuse("the placement law has no hallway cell for the pressure wave")
	_counts[KIND_PRESSURE] += 1
	return _spawn_picks(picks, spawn_cell, KIND_PRESSURE, "pressure", true)


## Reinforcements for a fled runner: placed by the same law,
## gated by the per-floor flee-event cap — and never during a
## boss fight.
func spawn_reinforcements(player_cell: Vector2i) -> Array[EnemyBrain]:
	if _boss_fight_active:
		return _refuse("reinforcements never arrive during a boss fight")
	if count(KIND_REINFORCEMENT) >= _cap("flee_events_per_floor"):
		return _refuse("the floor's flee-event cap is reached")
	var picks: Array = []
	for i in _cap("reinforcements_per_flee"):
		var pick := _pick_role(_any_pool_role())
		if not pick.is_empty():
			picks.append(pick)
	if picks.is_empty():
		return _refuse("the floor pool has nothing to reinforce with")
	if _at_active_cap(picks.size()):
		return _refuse("the reinforcements would exceed the active-enemy cap")
	var spawn_cell := _grid.find_spawn_cell(player_cell,
			int(_placement("spawn_min_distance")), int(_placement("spawn_max_distance")), _rng)
	if spawn_cell == Vector2i(-1, -1):
		return _refuse("the placement law has no hallway cell for the reinforcements")
	_counts[KIND_REINFORCEMENT] += 1
	return _spawn_picks(picks, spawn_cell, KIND_REINFORCEMENT, "", true)


## A support's summon: same caps, counted per encounter by the
## caller-facing cap in the tuning.
func spawn_summon(summoner: EnemyBrain, subject_id: String, amount: int) -> Array[EnemyBrain]:
	if count(KIND_SUMMON) >= _cap("summons_per_encounter"):
		return _refuse("the summon cap is reached")
	var pick := _pool_entry(subject_id)
	if pick.is_empty():
		return _refuse("summoned subject '%s' is not in the floor pool" % subject_id)
	var picks: Array = []
	for i in mini(amount, _cap("summons_per_encounter") - count(KIND_SUMMON)):
		picks.append(pick)
	if _at_active_cap(picks.size()):
		return _refuse("the summons would exceed the active-enemy cap")
	return _spawn_picks(picks, _grid.cell_at(summoner.body.position), KIND_SUMMON, "", true)


## Pending reinforcements are floor state (see the header): a
## floor left mid-flee resumes with the reinforcement still
## owed.
func owe_reinforcements(amount: int) -> void:
	_pending_reinforcements += amount


func pending_reinforcements() -> int:
	return _pending_reinforcements


func fulfil_pending(player_cell: Vector2i) -> Array[EnemyBrain]:
	var spawned_brains: Array[EnemyBrain] = []
	while _pending_reinforcements > 0:
		var wave := spawn_reinforcements(player_cell)
		if wave.is_empty():
			break
		_pending_reinforcements = maxi(_pending_reinforcements - 1, 0)
		spawned_brains.append_array(wave)
	return spawned_brains


func to_floor_state() -> Dictionary:
	return {
		"counts": _counts.duplicate(),
		"xp_spent": _xp_spent.duplicate(),
		"pending_reinforcements": _pending_reinforcements,
	}


func restore_floor_state(state: Dictionary) -> void:
	if state.has("counts"):
		for kind in (state["counts"] as Dictionary).keys():
			_counts[str(kind)] = int(state["counts"][kind])
	if state.has("xp_spent"):
		for category in (state["xp_spent"] as Dictionary).keys():
			_xp_spent[str(category)] = int(state["xp_spent"][category])
	_pending_reinforcements = int(state.get("pending_reinforcements", 0))


## Streaming activation at the capped rate: streamed packs
## become live a few at a time, keeping counts inside budget as
## rooms fill.
func activation_tick(dt: float) -> void:
	_activation_credit += dt * float(_placement("activation_rate_per_second"))
	while _activation_credit >= 1.0 and not _pending_activation.is_empty():
		_activation_credit -= 1.0
		_pending_activation.pop_front().activate()


func _spawn_picks(picks: Array, anchor_cell: Vector2i, kind: String,
		xp_category: String, activate_now: bool) -> Array[EnemyBrain]:
	var cells := _grid.walkable_near(anchor_cell, picks.size())
	if kind in [KIND_REINFORCEMENT, KIND_PRESSURE]:
		var halls := _grid.hallway_near(anchor_cell, picks.size())
		if halls.size() >= picks.size():
			cells = halls
	var brains: Array[EnemyBrain] = []
	for i in picks.size():
		var cell: Vector2i = cells[mini(i, cells.size() - 1)]
		if _grid.is_safe(cell):
			_problems.append("spawn refused mid-pack: cell %s is a safe room" % str(cell))
			continue
		var brain := _make_brain(picks[i], cell)
		if brain == null:
			continue
		_active.append(brain)
		if activate_now:
			brain.activate()
		else:
			_pending_activation.append(brain)
		if not xp_category.is_empty():
			_xp_spent[xp_category] = int(_xp_spent[xp_category]) + _pick_xp(picks[i])
		spawned.emit(brain, kind)
		brains.append(brain)
	# Entity kinds count what they placed; the event kinds
	# (ambush, pressure, reinforcement) count their events at
	# their own doors, where the caps live.
	if kind in [KIND_PACK, KIND_TRAVELLER, KIND_SUMMON]:
		_counts[kind] = int(_counts.get(kind, 0)) + brains.size()
	for made in brains:
		made.despawned.connect(_on_brain_despawned)
	return brains


func _make_brain(pick: Dictionary, cell: Vector2i) -> EnemyBrain:
	var parsed := BehaviourBlock.parse(pick.get("block", {}))
	if parsed == null:
		for problem in BehaviourBlock.validate(pick.get("block", {})):
			_problems.append("pool subject '%s': %s" % [str(pick.get("subject_id", "?")), problem])
		return null
	var body := EnemyBody.new()
	body.setup(parsed, _grid.cell_center(cell))
	var brain := EnemyBrain.new()
	brain.subject_id = str(pick.get("subject_id", ""))
	brain.setup(parsed, body, _grid, _rng, _grid.cell_center(cell))
	brain.state = EnemyBrain.State.INACTIVE
	return brain


func _on_brain_despawned(brain: EnemyBrain) -> void:
	_active.erase(brain)
	_pending_activation.erase(brain)


func _template(template_id: String) -> Dictionary:
	for entry in _tuning.get("pack_templates", []):
		if str(entry.get("id", "")) == template_id:
			return entry
	return {}


func _pick_slots(slots: Array) -> Array:
	var picks: Array = []
	for slot in slots:
		var pick := _pick_role(str(slot))
		if pick.is_empty():
			last_refusal = "the floor pool has no subject for role slot '%s'" % str(slot)
			return []
		picks.append(pick)
	return picks


func _pick_role(role: String) -> Dictionary:
	var matches: Array = []
	for entry in _pool:
		if str(entry.get("role", "")) == role:
			matches.append(entry)
	if matches.is_empty():
		return {}
	return matches[_rng.randi_range(0, matches.size() - 1)]


func _pool_entry(subject_id: String) -> Dictionary:
	for entry in _pool:
		if str(entry.get("subject_id", "")) == subject_id:
			return entry
	return {}


func _any_pool_role() -> String:
	if _pool.is_empty():
		return ""
	return str(_pool[_rng.randi_range(0, _pool.size() - 1)].get("role", ""))


func _traveller_role() -> String:
	return _any_pool_role()


func _pick_xp(pick: Dictionary) -> int:
	var parsed := BehaviourBlock.parse(pick.get("block", {}))
	if parsed == null:
		return 0
	return int(parsed.tunable("xp_value"))


func _budget_allows(category: String, picks: Array) -> bool:
	var budget := int(_tuning.get("xp_budget", {}).get(category, 0))
	var cost := 0
	for pick in picks:
		cost += _pick_xp(pick)
	return int(_xp_spent[category]) + cost <= budget


func _at_active_cap(extra: int) -> bool:
	return _active.size() + _pending_activation.size() + extra > _cap("max_active_enemies")


func _cap(name: String) -> int:
	return int(_tuning.get("caps", {}).get(name, 0))


func _placement(name: String) -> float:
	return float(_tuning.get("placement", {}).get(name, 0.0))


func _refuse(reason: String) -> Array[EnemyBrain]:
	last_refusal = reason
	return []

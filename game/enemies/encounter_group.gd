class_name EncounterGroup
extends RefCounted

## An encounter: the group an enemy fights in, and the shared
## state the flee event reads (design/systems/enemy-ai.md, "the
## flee event, at campaign scale").
##
## After the group has taken sufficient damage, the fastest
## enemy in the encounter flashes a "!" and flees to spawn
## reinforcements. The threshold is the flee-capable members'
## `flee_group_damage_fraction` tunable (the lowest, so the
## first block that wants the event arms it); the runner is the
## fastest living member whose block carries the
## flee_for_reinforcements primitive — the Skirmisher is its
## natural carrier. The event fires once per encounter.
##
## FLAGGED reading (enemy-ai.md, open questions): whether a
## trap kill counts toward a group's flee threshold is
## undecided in the doc. This group counts only damage tagged
## "player" — the conservative reading, since the doc settles
## that trap kills *credit* the player in full but leaves the
## threshold question open. If the answer lands the other way,
## the change is this one filter, and the check pins the
## current behaviour so the flip is deliberate.

signal flee_triggered(runner: EnemyBrain)

var _members: Array[EnemyBrain] = []
var _damage_taken: float = 0.0
var _fled: bool = false


func register(brain: EnemyBrain) -> void:
	if _members.has(brain):
		return
	_members.append(brain)
	brain.body.damaged.connect(_on_member_damaged)
	brain.despawned.connect(_on_member_despawned)


func members() -> Array[EnemyBrain]:
	return _members.duplicate()


func has_fled() -> bool:
	return _fled


func damage_fraction() -> float:
	var total := 0.0
	for member in _members:
		total += member.body.max_hp
	if total <= 0.0:
		return 0.0
	return clampf(_damage_taken / total, 0.0, 1.0)


func _on_member_damaged(amount: float, source: String) -> void:
	if source != "player":
		return
	_damage_taken += amount
	if _fled:
		return
	var threshold := _flee_threshold()
	if threshold <= 0.0:
		return
	if damage_fraction() >= threshold:
		var runner := _fastest_flee_capable()
		if runner != null:
			_fled = true
			flee_triggered.emit(runner)


func _on_member_despawned(brain: EnemyBrain) -> void:
	_members.erase(brain)


func _flee_threshold() -> float:
	var threshold := 0.0
	for member in _members:
		if member.block.has_primitive("flee_for_reinforcements"):
			var value := member.block.tunable("flee_group_damage_fraction")
			if threshold <= 0.0 or value < threshold:
				threshold = value
	return threshold


func _fastest_flee_capable() -> EnemyBrain:
	var best: EnemyBrain = null
	for member in _members:
		if not member.block.has_primitive("flee_for_reinforcements"):
			continue
		if not member.is_active() or member.body.is_dead():
			continue
		if best == null or member.block.tunable("move_speed") > best.block.tunable("move_speed"):
			best = member
	return best

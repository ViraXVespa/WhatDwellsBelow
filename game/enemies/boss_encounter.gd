class_name BossEncounter
extends RefCounted

## The boss ritual: the encounter sequence every boss tier
## inherits deliberately (design/systems/enemy-ai.md, "the boss
## ritual and boss poise").
##
## The ritual is a state sequence, not a per-boss script:
## PREPARE (the boss doors seal, the stairs lock) → FIGHT (the
## boss brain runs) → DEFEATED (the stairs unlock, the
## guaranteed-gear-plus-Artifact chest is granted). Placement
## rules around it — the boss room far from spawn, the boss
## arriving as a stream job — are generation's side; this class
## owns the encounter's doors and locks.
##
## Guardians and Gate Masters run the identical sequence: what
## differs is block data (a guardian's block carries no phase
## thresholds; a Gate Master's carries one), never a code path.
## While the ritual runs, the spawn ecology's reinforcement
## door is sealed — reinforcements never arrive during a boss
## fight.

signal doors_sealed
signal stairs_locked
signal fight_started
signal boss_defeated
signal stairs_unlocked
signal chest_granted

enum Phase { IDLE, PREPARED, FIGHTING, DEFEATED }

var phase: int = Phase.IDLE

var _boss: EnemyBrain
var _ecology: SpawnEcology


func bind_ecology(ecology: SpawnEcology) -> void:
	_ecology = ecology


## PREPARE: the doors seal and the stairs lock before the
## fight can start. Idempotent only in sequence — preparing
## twice is a caller bug and says so.
func prepare() -> bool:
	if phase != Phase.IDLE:
		push_error("boss encounter: prepare() out of sequence (phase %d)" % phase)
		return false
	phase = Phase.PREPARED
	if _ecology != null:
		_ecology.set_boss_fight_active(true)
	doors_sealed.emit()
	stairs_locked.emit()
	return true


## The fight begins: the boss brain activates (bosses arrive
## inactive, as stream jobs) and its death is the encounter's.
func begin_fight(boss: EnemyBrain) -> bool:
	if phase != Phase.PREPARED:
		push_error("boss encounter: begin_fight() before prepare()")
		return false
	_boss = boss
	phase = Phase.FIGHTING
	boss.activate()
	boss.died.connect(_on_boss_died)
	fight_started.emit()
	return true


func stairs_are_locked() -> bool:
	return phase in [Phase.PREPARED, Phase.FIGHTING]


func _on_boss_died(_boss_brain: EnemyBrain) -> void:
	if phase != Phase.FIGHTING:
		return
	phase = Phase.DEFEATED
	if _ecology != null:
		_ecology.set_boss_fight_active(false)
	boss_defeated.emit()
	stairs_unlocked.emit()
	chest_granted.emit()

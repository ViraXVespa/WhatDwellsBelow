class_name EnemyBody
extends RefCounted

## The shared enemy body: the physical and damage state every
## primitive drives (design/systems/enemy-ai.md — the primitives
## are built on one movement floor; design/systems/combat.md —
## the feel pillars the damage path serves).
##
## The body owns position and its two velocity channels (the
## brain's steering, and knockback — hits move what they land
## on), hit points, and poise. The brain owns decisions; the
## body owns what a hit does when it lands:
##
## - damage passes through the one-shot guard hook
##   (one_shot_guard.gd — intent settled, numbers deferred);
## - poise damage accumulates against the block's poise_max,
##   scaled by poise_resist (the boss tunable's general form:
##   stagger resistance carried as data, not a per-weapon note);
##   crossing the threshold breaks poise and the brain staggers;
## - knockback is an impulse that decays, scaled by the block's
##   knockback_resist;
## - at 0 HP the body is dead and says so once; the death
##   *sequence* (animation → drops → despawn) is the brain's.

signal damaged(amount: float, source: String)
signal poise_broken
signal died

var position: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var steering_velocity: Vector2 = Vector2.ZERO
var knockback_velocity: Vector2 = Vector2.ZERO
var hp: float = 1.0
var max_hp: float = 1.0
var poise: float = 0.0
## Combat level, carried for the one-shot guard's deferred math
## (the distance/depth axes are generation and scaling data;
## the library only ferries the number to the hook).
var combat_level: int = 1

var _poise_max: float = 0.0
var _poise_resist: float = 0.0
var _knockback_resist: float = 0.0
var _dead: bool = false


func setup(block: BehaviourBlock, start: Vector2) -> void:
	max_hp = block.tunable("max_hp")
	hp = max_hp
	_poise_max = block.tunable("poise_max")
	_poise_resist = clampf(block.tunable("poise_resist"), 0.0, 1.0)
	_knockback_resist = clampf(block.tunable("knockback_resist"), 0.0, 1.0)
	position = start


func is_dead() -> bool:
	return _dead


func hp_fraction() -> float:
	return clampf(hp / maxf(max_hp, 0.01), 0.0, 1.0)


## Applies one hit. `source` names who dealt it ("player",
## "trap", ...): the flee event's accounting reads it, and the
## open question in enemy-ai.md — whether trap kills count
## toward a group's flee threshold — is answered by callers
## tagging the source honestly, never by this body guessing.
## Returns the damage actually dealt, after the guard.
func apply_damage(amount: float, source: String = "player", attacker_level: int = 1,
		poise_damage: float = 0.0, knockback: Vector2 = Vector2.ZERO) -> float:
	if _dead:
		return 0.0
	var dealt := OneShotGuard.adjust_damage(amount, attacker_level, combat_level)
	hp = maxf(hp - dealt, 0.0)
	if poise_damage > 0.0 and _poise_max > 0.0:
		poise += poise_damage * (1.0 - _poise_resist)
		if poise >= _poise_max:
			poise = 0.0
			poise_broken.emit()
	if knockback != Vector2.ZERO:
		knockback_velocity += knockback * (1.0 - _knockback_resist)
	damaged.emit(dealt, source)
	if hp <= 0.0:
		_dead = true
		died.emit()
	return dealt


## Integrates one tick of movement: steering (the brain's) plus
## knockback (decaying). Stuck-handling and separation are the
## brain's side of the movement floor; this is the shared
## integration both stand on.
func integrate(dt: float) -> void:
	position += (steering_velocity + knockback_velocity) * dt
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 600.0 * dt)
	if steering_velocity != Vector2.ZERO:
		facing = steering_velocity.normalized()

class_name TrainingDummy
extends RefCounted

## The training dummy: a fixture, not an enemy
## (design/content/enemies-and-npcs.md, "the dummy as a fixture
## subject"). Its contract carries from the demo:
##
## - it registers hits under the **same opaque-texel hit model**
##   as everything else — here, the hit test is a seam: combat
##   (Queue D) supplies the real texel test; the dummy counts a
##   hit only when the test says the point is on an opaque
##   texel;
## - it takes **no knockback** — there is deliberately no
##   knockback door on this class at all; its position cannot
##   be moved by a hit;
## - at 0 HP it **refills instead of despawning** — a target
##   with exactly these properties is what character creation
##   and the testbed need, so it is built once, as a fixture.
##
## It never moves, never attacks, never aggros: `tick` exists
## so a harness can pump it alongside real enemies, and it
## does nothing, on purpose. What it does is report: hits
## taken, damage taken, the last hit, and how often it
## refilled — the terms combat tuning reads off a dummy.

signal hit_registered(damage: float)
signal refilled

var position: Vector2 = Vector2.ZERO
var max_hp: float = 1000.0
var hp: float = 1000.0
## The opaque-texel test: (point) -> is the point on an opaque
## texel of the dummy's sprite. The default admits every point
## (a harness with no sprite loaded); combat supplies the real
## test when it lands.
var hit_test: Callable = func(_point: Vector2) -> bool: return true

var _hits_taken: int = 0
var _total_damage: float = 0.0
var _last_hit_damage: float = 0.0
var _refills: int = 0


func setup(start: Vector2, p_max_hp: float = 1000.0) -> void:
	position = start
	max_hp = p_max_hp
	hp = p_max_hp


## Registers one hit at a world point. Answers whether the hit
## registered: a point the hit test rejects (a transparent
## texel, a whiff) is not a hit and changes nothing.
func register_hit(damage: float, point: Vector2) -> bool:
	if not bool(hit_test.call(point)):
		return false
	_hits_taken += 1
	_total_damage += damage
	_last_hit_damage = damage
	hp -= damage
	hit_registered.emit(damage)
	if hp <= 0.0:
		hp = max_hp
		_refills += 1
		refilled.emit()
	return true


## The dummy's whole behaviour system: nothing. It is a
## fixture; pumping it must never move, damage, or animate it.
func tick(_dt: float) -> void:
	pass


func report() -> Dictionary:
	return {
		"hits_taken": _hits_taken,
		"total_damage": _total_damage,
		"last_hit_damage": _last_hit_damage,
		"refills": _refills,
		"hp": hp,
	}

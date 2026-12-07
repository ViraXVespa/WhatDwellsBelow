class_name OneShotGuard
extends RefCounted

## The one-shot guard, as intent (design/systems/enemy-ai.md,
## "scaling shapes — numbers deferred").
##
## The settled intent: rank falloff is shallow — a player a few
## levels above an enemy must not one-shot it; a player a few
## levels below must still take real hits; packs take more than
## one swing. The math that satisfies the intent is deferred to
## implementation-time tuning, alongside the two combat-level
## axes (distance within a floor, depth across the game) the
## deferred math must reconcile.
##
## This hook is where that math will live. Until it lands, the
## guard adjusts nothing: every damage event in the enemy
## library passes through `adjust_damage`, so the deferral is a
## single named seam, not a behaviour smeared across the damage
## path — and the behavioural check pins that the seam exists
## and currently passes damage through unchanged, so nobody
## mistakes the placeholder for the design.
static func adjust_damage(amount: float, _attacker_level: int, _defender_level: int) -> float:
	return amount

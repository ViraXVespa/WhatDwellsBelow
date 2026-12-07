class_name XpCurve
extends RefCounted

## The XP curve (design/systems/progression.md, "the curve
## carries, and levels are fully uncapped", CM-systems-progression).
##
## Pure math, ported with rework from the demo's curve (its
## skills-gain / skills-cl docs and xp_curve leaf): the cost of
## stepping from one level to the next grows geometrically, and
## the requirement doubles every `double_every` levels. Levels
## start at 1 and are FULLY UNCAPPED — no cap lives here or in any
## caller; the functions stay exact as far out as floats honestly
## reach.
##
## The two parameters are gamewide data (the `progression` named
## set in data/sets/: `curve.xp_unit`, the cost of the first step,
## and `curve.double_every_levels`); they arrive as arguments so
## this leaf stays pure and testable, and no literal lives here.
##
## Shape: with r = 2^(1/double_every), the step from level n to
## n+1 costs unit * r^(n-1), and the cumulative XP to reach a
## level is the geometric sum unit * (r^(level-1) - 1) / (r - 1).


static func _ratio(double_every: float) -> float:
	return pow(2.0, 1.0 / maxf(1.0, double_every))


## The cost of stepping from `level` to `level + 1`.
static func step_cost(level: int, unit: float, double_every: float) -> float:
	return maxf(1.0, unit) * pow(_ratio(double_every), float(maxi(1, level) - 1))


## The total XP at which `level` is reached (0 for level 1).
static func xp_to_reach(level: int, unit: float, double_every: float) -> float:
	var lv := maxi(1, level)
	if lv <= 1:
		return 0.0
	var r := _ratio(double_every)
	return maxf(1.0, unit) * (pow(r, float(lv - 1)) - 1.0) / (r - 1.0)


## The level a total XP amount stands at (at least 1, uncapped).
static func level_from_xp(total: float, unit: float, double_every: float) -> int:
	var t := maxf(0.0, total)
	var r := _ratio(double_every)
	var u := maxf(1.0, unit)
	var estimate := 1.0 + log(1.0 + t * (r - 1.0) / u) / log(r)
	var lv := maxi(1, int(estimate))
	# Correct float drift at exact thresholds, so an amount that
	# is exactly a level's threshold reads as that level.
	while xp_to_reach(lv + 1, u, double_every) <= t:
		lv += 1
	while lv > 1 and xp_to_reach(lv, u, double_every) > t:
		lv -= 1
	return lv


## XP accumulated inside the current level (total minus the
## current level's threshold).
static func xp_into_level(total: float, unit: float, double_every: float) -> float:
	var t := maxf(0.0, total)
	return t - xp_to_reach(level_from_xp(t, unit, double_every), unit, double_every)


## XP still needed to reach the next level from `total`.
static func xp_to_next(total: float, unit: float, double_every: float) -> float:
	var t := maxf(0.0, total)
	var lv := level_from_xp(t, unit, double_every)
	return maxf(0.0, xp_to_reach(lv + 1, unit, double_every) - t)


## Progress through the current level as a 0..1 ratio (what a
## level bar displays).
static func xp_ratio(total: float, unit: float, double_every: float) -> float:
	var t := maxf(0.0, total)
	var lv := level_from_xp(t, unit, double_every)
	var a := xp_to_reach(lv, unit, double_every)
	var span := xp_to_reach(lv + 1, unit, double_every) - a
	if span <= 0.0001:
		return 1.0
	return clampf((t - a) / span, 0.0, 1.0)

extends "res://scripts/data/balance/vars.gd"

## All Phase 2 combat numbers. Mutated by the secret debug menu. Saves never store them: code defaults ship as-is;
## debug builds persist menu edits to user://debug_tunables.json (scripts/debug/tunable_overrides.gd).
const Schema := preload("res://scripts/data/balance/schema.gd")
const Enemies := preload("res://scripts/data/balance/enemies.gd")
const Access := preload("res://scripts/data/balance/access.gd")

var enemy_stats: Dictionary = {}

func schema() -> Array:
	var rows: Array = Schema.rows()
	_ensure_enemies()
	Enemies.append_schema(rows)
	return rows

func _init() -> void:
	_ensure_enemies()

func _ensure_enemies() -> void:
	Enemies.fill(enemy_stats)

## Shipped enemy stat rows by id (roster reads these through here, not through balance/enemies.gd).
static func enemy_defaults() -> Dictionary:
	return Enemies.defaults()

## The live balance instance. Whoever creates or replaces the balance on the App instance points this at the same
## instance (Boot at boot, fresh_delver on a fresh save, the debug bal swaps), so the static
## reader below can reach the tunables without balance.gd referencing the App autoload.
static var active: RefCounted = null

## Static reader: the active balance's value of `key` as float, else `fallback` (no bal yet, or no such tunable).
static func f(key: String, fallback: float) -> float:
	if active != null and active.get(key) != null:
		return float(active.get(key))
	return fallback

func getv(name: String) -> float:
	return Access.getv(self, name)

func setv(name: String, value: float) -> void:
	Access.setv(self, name, value)

func snapshot() -> Dictionary:
	return Access.snapshot(self)

func apply_defense(raw: float, defense: float) -> float:
	return raw * (defense_k / (defense_k + maxf(0.0, defense)))

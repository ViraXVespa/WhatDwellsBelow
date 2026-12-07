class_name BindMigrate
extends RefCounted

## Saved-bind migration (design/systems/input.md, CM-systems-input).
##
## Saved binds carry the table layout they were collected under
## (the "_layout" row binds.gd writes). When the table's defaults
## change and LAYOUT bumps, a saved pool the player never changed
## moves to the current defaults whole; a pool with any rebind
## keeps the player's rows as they were, and an action the old
## layout did not have receives only the defaults that do not
## collide with that pool's saved inputs. Customized pools are
## never edited by migration — that is the settled law.
##
## LEGACY holds the superseded layouts' defaults: layout number ->
## {action id: row fragment in BindTable's shape} for the rows that
## layout changed, plus a "new" list of actions that layout
## introduced. LAYOUT is 1 — this table's first version — so the
## registry is empty and migrate() is the identity today. When
## LAYOUT bumps, the old defaults land here in the same change,
## and the algorithm below is already the one that will run.
## (The behavioural check exercises the algorithm against a
## synthetic legacy passed through the `legacy` parameter, so the
## machinery is proven before the first real bump needs it.)

const LAYOUT_ROW := "_layout"

## layout -> {"rows": {action: fragment}, "new": [action, ...]}
const LEGACY: Dictionary = {}


static func layout_of(rows: Array) -> int:
	for r: Variant in rows:
		if r is Dictionary and str((r as Dictionary).get("action", "")) == LAYOUT_ROW:
			return int((r as Dictionary).get("v", 1))
	return 1


## Migrate saved rows to the current layout. `legacy` defaults to
## the table's LEGACY registry; the parameter exists so tests can
## prove the algorithm against a synthetic older layout.
static func migrate(rows: Array, legacy: Dictionary = LEGACY) -> Array:
	var from := layout_of(rows)
	if from >= BindTable.LAYOUT:
		return rows
	var spec: Dictionary = legacy.get(from, {})
	var legacy_rows: Dictionary = spec.get("rows", {})
	var new_actions: PackedStringArray = PackedStringArray(
			spec.get("new", []) as Array)
	var out: Array = []
	for a: String in new_actions:
		# Binds.apply clears the action first, then adds what
		# survives; a "none" row is the clear marker.
		out.append({"action": a, "type": "none"})
	for pool: String in ["kb", "pad"]:
		out.append_array(_migrate_pool(rows, pool, legacy_rows, new_actions))
	out.append({"action": LAYOUT_ROW, "v": BindTable.LAYOUT})
	return out


static func _migrate_pool(rows: Array, pool: String, legacy_rows: Dictionary,
		new_actions: PackedStringArray) -> Array:
	var mine: Array = _pool_rows(rows, pool)
	if untouched(mine, pool, legacy_rows, new_actions):
		var out: Array = []
		for r: Dictionary in BindTable.ROWS:
			for e: InputEvent in BindTable.stock(r, pool):
				out.append(row_of(str(r.id), e, pool))
		return out
	var out: Array = []
	out.append_array(mine)
	var taken: Dictionary = {}
	for m: Dictionary in mine:
		taken[sig_row(m)] = true
	for a: String in new_actions:
		for e: InputEvent in BindTable.stock(BindTable.row(a), pool):
			var nr: Dictionary = row_of(a, e, pool)
			if not taken.has(sig_row(nr)):
				out.append(nr)
	return out


## True when the saved pool is exactly the legacy layout's
## defaults (any order) — the player never changed this pool.
static func untouched(mine: Array, pool: String, legacy_rows: Dictionary,
		new_actions: PackedStringArray) -> bool:
	var want: Dictionary = {}
	for r: Dictionary in BindTable.ROWS:
		if new_actions.has(str(r.id)):
			continue
		var old: Dictionary = legacy_rows.get(str(r.id), r)
		for e: InputEvent in BindTable.stock(old, pool):
			want[str(r.id) + "|" + sig_row(row_of(str(r.id), e, pool))] = true
	var have: Dictionary = {}
	for m: Dictionary in mine:
		have[str(m.get("action", "")) + "|" + sig_row(m)] = true
	return have == want


static func _pool_rows(rows: Array, pool: String) -> Array:
	var out: Array = []
	for r: Variant in rows:
		if not (r is Dictionary):
			continue
		var d: Dictionary = r
		if str(d.get("action", "")) == LAYOUT_ROW \
				or BindTable.row(str(d.get("action", ""))).is_empty():
			continue
		var t: String = str(d.get("type", ""))
		var p: String = "pad" if t == "joy" or t == "axis" else "kb"
		if p == pool:
			out.append(d)
	return out


## A saved row's signature: two rows with the same signature are
## the same bind, whatever order the save listed them in.
static func sig_row(d: Dictionary) -> String:
	var t: String = str(d.get("type", ""))
	if t == "axis":
		return "a:%d:%d" % [int(d.get("code", 0)), int(signf(float(d.get("value", 1.0))))]
	return "%s:%d" % [t, int(d.get("code", 0))]


## Serialize one live event as a saved row (the shape binds.gd
## collect writes and apply reads).
static func row_of(action: String, e: InputEvent, pool: String) -> Dictionary:
	var d: Dictionary = {"action": action, "pool": pool}
	if e is InputEventKey:
		var k: InputEventKey = e as InputEventKey
		d["type"] = "key"
		d["code"] = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		if k.physical_keycode == 0:
			d["letter"] = true
	elif e is InputEventMouseButton:
		d["type"] = "mouse"
		d["code"] = (e as InputEventMouseButton).button_index
	elif e is InputEventJoypadButton:
		d["type"] = "joy"
		d["code"] = (e as InputEventJoypadButton).button_index
	elif e is InputEventJoypadMotion:
		d["type"] = "axis"
		d["code"] = (e as InputEventJoypadMotion).axis
		d["value"] = (e as InputEventJoypadMotion).axis_value
	return d

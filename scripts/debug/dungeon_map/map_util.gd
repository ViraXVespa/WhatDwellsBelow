extends Object

const Cells := preload("res://scripts/world/dungeon/dungeon_cells.gd")
const Gen := preload("res://scripts/dungeon/gen.gd")

static func _out(lines: Array[String], text: String) -> void:
	lines.append(text)
	printerr("MAP: " + text)

static func _fmt(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]

static func _in_room(r: Dictionary, cell: Vector2i) -> bool:
	return cell.x >= int(r.x) and cell.y >= int(r.y) and cell.x < int(r.x) + int(r.w) and cell.y < int(r.y) + int(r.h)

static func _kind_of(n: Node) -> String:
	if n.is_in_group("boss"):
		return "boss_enemy"
	if n.is_in_group("floor_crystals"):
		return "crystal"
	if n.is_in_group("boss_door"):
		return "boss_door"
	var k: Variant = n.get("kind")
	if k != null and str(k) != "":
		return str(k)
	return n.get_class()

static func _cell_of(n: Node) -> Vector2i:
	var cc: Variant = n.get("crystal_cell")
	if cc is Vector2i:
		return cc
	return Cells.world_cell(n.global_position)

static func _mark(overlays: Dictionary, cell: Vector2i, kind: String) -> void:
	if cell.x < 0 or cell.y < 0:
		return
	var cur: String = str(overlays.get(cell, ""))
	if cur == "" or _rank(kind) >= _rank(cur):
		overlays[cell] = kind

const RANK: Dictionary = {
	"spawn": 100,
	"boss": 95, "boss_enemy": 95,
	"stairs": 90,
	"boss_door": 85,
	"extract_gate": 80,
	"crystal": 75,
	"shop": 70,
	"gate": 68,
	"puzzle": 65,
	"chest": 60, "base_chest": 60, "puzzle_chest": 60,
	"shrine": 50, "campfire": 50,
	"mine": 40, "wood": 40, "pot": 40, "break": 40, "barrel": 40, "crack": 40,
	"lever": 35, "plate": 35, "quest_item": 35,
	"named": 30,
	"enemy_job": 20,
	"ambush": 10,
	"rim_hole": 8,
}

static func _rank(kind: String) -> int:
	return int(RANK.get(kind, 5))

const GLYPH: Dictionary = {
	"spawn": "S",
	"boss": "B", "boss_enemy": "B",
	"boss_door": "D",
	"stairs": "T",
	"crystal": "C",
	"extract_gate": "G",
	"shop": "$",
	"puzzle": "P",
	"gate": "U",
	"chest": "X", "base_chest": "X", "puzzle_chest": "X",
	"mine": "M",
	"wood": "W",
	"pot": "K", "break": "K", "barrel": "K",
	"crack": "R",
	"campfire": "F",
	"shrine": "H",
	"lever": "L", "plate": "L",
	"ambush": "A",
	"rim_hole": "!",
	"enemy_job": "E",
	"named": "N",
	"quest_item": "Q",
}

static func _glyph(kind: String) -> String:
	return str(GLYPH.get(kind, "?"))

static func _tally_objs(objs: Array) -> Dictionary:
	var t: Dictionary = {}
	for raw: Variant in objs:
		var k: String = str(raw.get("kind", ""))
		t[k] = int(t.get(k, 0)) + 1
	return t

static func _cells_of(objs: Array, kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for raw: Variant in objs:
		if str(raw.get("kind", "")) == kind:
			out.append(Vector2i(raw.get("cell", Vector2i.ZERO)))
	return out

static func _min_pair_sep(cells: Array[Vector2i]) -> int:
	if cells.size() < 2:
		return 1 << 30
	var best: int = 1 << 30
	for i: int in cells.size():
		for j: int in range(i + 1, cells.size()):
			var d: int = Cells.cell_manhattan(cells[i], cells[j])
			if d < best:
				best = d
	return best

static func _crystal_buckets(rooms: Array, spawn: Vector2i, crystals: Array[Vector2i]) -> Dictionary:
	var entrance_n: int = 0
	var extra_n: int = 0
	var deadend_n: int = 0
	for c: Vector2i in crystals:
		if Cells.cell_manhattan(c, spawn) <= 1:
			entrance_n += 1
			continue
		if _crystal_in_combat(rooms, c):
			extra_n += 1
		else:
			deadend_n += 1
	return {"entrance": entrance_n, "extra": extra_n, "deadend": deadend_n}

## A crystal inside a combat room (not a safe room: spawn, boss, gate, shop, puzzle, stash or vein).
static func _crystal_in_combat(rooms: Array, c: Vector2i) -> bool:
	for r: Variant in rooms:
		var k: String = str(r.get("kind", "normal"))
		if Gen.is_safe_kind(k) or k == "boss":
			continue
		if _in_room(r, c):
			return true
	return false

static func _spec(lines: Array[String], key: String, ok: bool, detail: String) -> int:
	_out(lines, "spec %s ok=%s %s" % [key, str(ok).to_lower(), detail])
	if ok:
		return 0
	return 1

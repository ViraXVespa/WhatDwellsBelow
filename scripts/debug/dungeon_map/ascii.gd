extends Object

const Gen := preload("res://scripts/dungeon/gen.gd")
const Util := preload("res://scripts/debug/dungeon_map/map_util.gd")

static func _emit_ascii(lines: Array[String], data: Dictionary, overlays: Dictionary) -> void:
	var grid: PackedByteArray = data.get("grid", PackedByteArray()) as PackedByteArray
	var grid_w: int = int(data.get("w", 0))
	var grid_h: int = int(data.get("h", 0))
	var Fac: GDScript = load("res://scripts/debug/dungeon_map.gd") as GDScript
	var sc: int = Fac.ascii_scale()
	var dw: int = int((float(grid_w) + float(sc) - 1.0) / float(sc))
	var dh: int = int((float(grid_h) + float(sc) - 1.0) / float(sc))
	Util._out(lines, "ascii scale=%d dw=%d dh=%d" % [sc, dw, dh])
	Util._out(lines, "legend #=wall .=floor !=rim_hole S=spawn B=boss D=door T=stairs C=crystal G=extract_gate $=shop P=puzzle U=puzzle_gate X=chest M=mine W=wood K=break/barrel R=crack F=campfire H=shrine L=lever/plate A=ambush E=enemy_job N=named Q=quest")
	for gy: int in dh:
		var row: String = ""
		for gx: int in dw:
			row += _sample(grid, Vector2i(grid_w, grid_h), overlays, Vector2i(gx * sc, gy * sc), sc)
		Util._out(lines, "ascii=%s" % row)

static func _sample(grid: PackedByteArray, size: Vector2i, overlays: Dictionary, origin: Vector2i, sc: int) -> String:
	var best_kind: String = _block_overlay(overlays, origin, sc)
	if best_kind != "":
		return Util._glyph(best_kind)
	if _block_floor(grid, size, origin, sc):
		return "."
	return "#"

## Highest-ranked overlay kind in the block ("" when none).
static func _block_overlay(overlays: Dictionary, origin: Vector2i, sc: int) -> String:
	var best_kind: String = ""
	var best_rank: int = -1
	for y: int in range(origin.y, origin.y + sc):
		for x: int in range(origin.x, origin.x + sc):
			var cell: Vector2i = Vector2i(x, y)
			if overlays.has(cell):
				var k: String = str(overlays[cell])
				var rnk: int = Util._rank(k)
				if rnk > best_rank:
					best_rank = rnk
					best_kind = k
	return best_kind

## True when any cell of the block is floor.
static func _block_floor(grid: PackedByteArray, size: Vector2i, origin: Vector2i, sc: int) -> bool:
	for y: int in range(origin.y, origin.y + sc):
		for x: int in range(origin.x, origin.x + sc):
			if x < 0 or y < 0 or x >= size.x or y >= size.y:
				continue
			if int(grid[Gen.idx(x, y, size.x)]) == Gen.FLOOR:
				return true
	return false

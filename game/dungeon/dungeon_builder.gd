class_name DungeonBuilder
extends RefCounted

## Dungeon floor entry point — CODE-BUILT (architecture §12: generated
## content is built in code, never authored as a scene; there is
## deliberately no dungeon .tscn in this repo).
##
## PLACEHOLDER GENERATION: this builds a flat grid of marker panels so
## the code-built path exists and boots. It is NOT the dungeon
## generator — the real generator is ported with rework in design order
## (design/systems/dungeon-generation.md), including the
## DepthDriver-integration retune and water/fishing nodes. Nothing here
## is gameplay.

const PLACEHOLDER_W := 12
const PLACEHOLDER_H := 8
const CELL := 48.0


static func build_floor(loc: LocService) -> Node2D:
	var root := Node2D.new()
	root.name = "DungeonFloor"
	for y in PLACEHOLDER_H:
		for x in PLACEHOLDER_W:
			var cell := ColorRect.new()
			cell.color = Color(0.16, 0.15, 0.22) if (x + y) % 2 == 0 else Color(0.13, 0.12, 0.19)
			cell.position = Vector2(x * CELL, y * CELL)
			cell.size = Vector2(CELL - 2.0, CELL - 2.0)
			root.add_child(cell)
	var label := Label.new()
	label.text = loc.text("dungeon.placeholder_note")
	label.position = Vector2(0, PLACEHOLDER_H * CELL + 12.0)
	root.add_child(label)
	return root

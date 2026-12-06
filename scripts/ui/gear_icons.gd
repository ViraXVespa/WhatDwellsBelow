# Inventory / loadout icon lookup. Rarity wash is color only; plates stay chroma-keyed art.
extends Object

const Fmt := preload("res://scripts/ui/gear_board/text_fmt.gd")

const DIR := "res://assets/ui/gear/"
const RISK := Color(0.86, 0.22, 0.18)

const EMPTY_PATHS := {
	"head": DIR + "slot_head.png",
	"body": DIR + "slot_body.png",
	"legs": DIR + "slot_legs.png",
	"potion": DIR + "slot_potion.png",
	"food": DIR + "slot_food.png",
}

const ITEM_PATHS := {
	"weapon:great_axe": DIR + "great_axe.png",
	"weapon:staff": DIR + "staff.png",
	"weapon:longbow": DIR + "longbow.png",
	"tool:pickaxe": DIR + "pickaxe.png",
	"tool:hatchet": DIR + "hatchet.png",
	"head": DIR + "head.png",
	"body": DIR + "body.png",
	"legs": DIR + "legs.png",
	"potion": DIR + "potion.png",
	"food:ration": DIR + "ration.png",
	"food:trail_bread": DIR + "trail_bread.png",
	"food:stew": DIR + "stew.png",
	"food:moldy_bread": DIR + "moldy_bread.png",
}

static var _cache: Dictionary = {}

static func tex_for_slot(slot: String, it: Dictionary) -> Texture2D:
	if it.is_empty():
		return _load_path(str(EMPTY_PATHS.get(slot, "")))
	var filled: Texture2D = tex_for_item(it)
	if filled != null:
		return filled
	return _load_path(str(EMPTY_PATHS.get(slot, "")))

static func tex_for_item(it: Dictionary) -> Texture2D:
	return _load_path(_item_path(it))

static func tex_snack() -> Texture2D:
	return _load_path(DIR + "snack.png")

## Button shows `tex` centered and scaled to the button.
static func fit_btn(b: Button, tex: Texture2D) -> void:
	b.icon = tex
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER

## Focusable 72x72 icon-only button for item `it` (forge pick and sub-pick grids).
static func pick_btn(it: Dictionary) -> Button:
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(72, 72)
	b.focus_mode = Control.FOCUS_ALL
	fit_btn(b, tex_for_item(it))
	return b

static func has_item_icon(it: Dictionary) -> bool:
	return _item_path(it) != ""

## Icon frame fill / border per rarity (white and unknown use the fallback in each func).
const _FILL := {"green": Color(0.16, 0.28, 0.16), "blue": Color(0.14, 0.2, 0.34)}
const _BORDER := {"green": Color(0.35, 0.72, 0.34), "blue": Color(0.4, 0.58, 0.95)}

static func rarity_fill(it: Dictionary) -> Color:
	if it.is_empty():
		return Color(0.16, 0.13, 0.1)
	return Fmt.by_rarity(it, _FILL, Color(0.28, 0.24, 0.18))

static func rarity_border(it: Dictionary) -> Color:
	if _at_risk(it):
		return RISK
	if it.is_empty():
		return Color(0.4, 0.3, 0.18)
	return Fmt.by_rarity(it, _BORDER, Color(0.78, 0.7, 0.48))

static func _at_risk(it: Dictionary) -> bool:
	return Fmt.is_risk(it)

static func _artifact_path(it: Dictionary) -> String:
	var art_id: String = str(it.get("id", ""))
	if art_id == "":
		return ""
	return DIR + art_id + ".png"

static func _keyed_item_key(slot: String, kind: String, it: Dictionary) -> String:
	if slot == "weapon" or kind == "weapon":
		return "weapon:" + _weapon_key(it)
	if slot == "tool" or kind == "tool":
		return "tool:" + _tool_key(it)
	if slot == "food" or kind == "food":
		return "food:" + _food_key(it)
	return ""

static func _fixed_item_key(slot: String, kind: String) -> String:
	if slot == "potion" or kind == "potion":
		return "potion"
	if slot == "head" or kind == "head":
		return "head"
	if slot == "body" or kind == "body":
		return "body"
	if slot == "legs" or kind == "legs":
		return "legs"
	return ""

static func _item_key(slot: String, kind: String, it: Dictionary) -> String:
	var keyed: String = _keyed_item_key(slot, kind, it)
	if keyed != "":
		return keyed
	return _fixed_item_key(slot, kind)

static func _item_path(it: Dictionary) -> String:
	if it.is_empty():
		return ""
	var slot: String = str(it.get("slot", ""))
	var kind: String = str(it.get("kind", slot))
	var key: String = _item_key(slot, kind, it)
	if key != "":
		return str(ITEM_PATHS.get(key, ""))
	if slot == "artifact" or kind == "artifact":
		return _artifact_path(it)
	return ""

static func _weapon_key(it: Dictionary) -> String:
	var w: String = str(it.get("weapon", "")).to_lower()
	if w == "staff" or w == "longbow" or w == "great_axe":
		return w
	var n: String = str(it.get("name", "")).to_lower()
	if n.find("staff") >= 0:
		return "staff"
	if n.find("bow") >= 0:
		return "longbow"
	return "great_axe"

static func _tool_key(it: Dictionary) -> String:
	var t: String = str(it.get("tool", "")).to_lower()
	if t == "hatchet":
		return "hatchet"
	if t == "pickaxe" or t.find("pick") >= 0:
		return "pickaxe"
	var n: String = str(it.get("name", "")).to_lower()
	if n.find("hatchet") >= 0:
		return "hatchet"
	return "pickaxe"

static func _food_key_by_name(n: String) -> String:
	if n.find("mold") >= 0:
		return "moldy_bread"
	if n.find("stew") >= 0:
		return "stew"
	if n.find("ration") >= 0:
		return "ration"
	if n.find("bread") >= 0:
		return "trail_bread"
	return ""

static func _food_key(it: Dictionary) -> String:
	var f: String = str(it.get("food", "")).to_lower()
	if f == "ration":
		return "ration"
	if f == "trail_bread" or f == "bread":
		return "trail_bread"
	if f == "stew":
		return "stew"
	if f == "moldy_bread" or f == "moldy":
		return "moldy_bread"
	return _food_key_by_name(str(it.get("name", "")).to_lower())

static func _load_path(path: String) -> Texture2D:
	if path == "":
		return null
	if _cache.has(path):
		return _cache[path] as Texture2D
	var res: Resource = load(path)
	var tex: Texture2D = res as Texture2D
	_cache[path] = tex
	return tex

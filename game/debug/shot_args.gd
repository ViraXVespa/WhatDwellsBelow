extends RefCounted

## Readers for the --gameright-shot-* flag family
## (protocol/shot-protocol.md), over the CliArgs door. parse()
## takes an explicit argument list so the protocol's edge cases
## are testable headlessly (tests/shot_protocol_check.gd); the
## driver uses from_cli().
##
## Scenes: GameRight's scene mapping sends only dungeon, camp,
## title, splash, fs_gate. splash and fs_gate are screens this
## game ditched by name — the driver refuses them plainly rather
## than faking a capture (see the protocol doc).

const SCENES: Array[String] = ["dungeon", "camp", "title", "splash", "fs_gate"]
const REFUSED_SCENES: Array[String] = ["splash", "fs_gate"]
const DEFAULT_OUT := "user://gameright_shot.png"


static func from_cli() -> Dictionary:
	return parse(CliArgs.args())


static func parse(source: PackedStringArray) -> Dictionary:
	var cfg := {
		"active": _has(source, "--gameright-shot"),
		"seed": _seed(source, "--gameright-shot-seed", 1),
		"show": _int(source, "--gameright-shot-show", 0),
		"floor": maxi(1, _int(source, "--gameright-shot-floor", 1)),
		"out": _value(source, "--gameright-shot-out", DEFAULT_OUT),
		"scale": clampi(_int(source, "--gameright-shot-scale", 100), 1, 100),
		"settle_ms": maxi(0, _int(source, "--gameright-shot-settle-ms", 1000)),
		"scene": _scene(source),
		"zoom": maxf(0.05, _float(source, "--gameright-shot-zoom", 1.0)),
		"hud": _int(source, "--gameright-shot-hud", 1) != 0,
		"width": maxi(0, _int(source, "--gameright-shot-width", 0)),
		"height": maxi(0, _int(source, "--gameright-shot-height", 0)),
		"px": _float(source, "--gameright-shot-px", 0.0),
		"pz": _float(source, "--gameright-shot-pz", 0.0),
		"has_pose": _value(source, "--gameright-shot-px", "") != "" \
				or _value(source, "--gameright-shot-pz", "") != "",
		"steps": _value(source, "--gameright-shot-steps", ""),
		"frames_dir": _value(source, "--gameright-shot-frames", ""),
		"nopix": _int(source, "--gameright-shot-nopix", 0) != 0,
		"texts": _int(source, "--gameright-shot-texts", 0) != 0,
		"aim": _int(source, "--gameright-shot-aim", 1) != 0,
		"dpr": _float(source, "--gameright-shot-dpr", 0.0),
	}
	return cfg


## The scene the run routes to. An absent flag means the title
## (the game boots there anyway); a value outside the family's
## five names reads as the dungeon, matching the driver's own
## mapping of unknown scenes.
static func _scene(source: PackedStringArray) -> String:
	var raw := _value(source, "--gameright-shot-scene", "")
	if raw == "":
		return "title"
	return raw if SCENES.has(raw) else "dungeon"


static func scene_refused(scene: String) -> bool:
	return REFUSED_SCENES.has(scene)


static func _has(source: PackedStringArray, flag: String) -> bool:
	for a in source:
		if a == flag:
			return true
	return false


static func _value(source: PackedStringArray, flag: String, fallback: String) -> String:
	var prefix := flag + "="
	for a in source:
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback


static func _int(source: PackedStringArray, flag: String, fallback: int) -> int:
	var raw := _value(source, flag, "")
	if raw == "" or not raw.is_valid_int():
		return fallback
	return raw.to_int()


static func _float(source: PackedStringArray, flag: String, fallback: float) -> float:
	var raw := _value(source, flag, "")
	if raw == "" or not raw.is_valid_float():
		return fallback
	return raw.to_float()


static func _seed(source: PackedStringArray, flag: String, fallback: int) -> int:
	var n := _int(source, flag, fallback)
	return 1 if n == 0 else n

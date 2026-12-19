extends RefCounted

## Readers for the shot protocol's flag family
## (protocol/shot-protocol.md), over the CliArgs door. parse()
## takes an explicit argument list so the protocol's edge cases
## are testable headlessly (tests/shot_protocol_check.gd); the
## driver uses from_cli().
##
## The spellings are NOT spelled out in this file. They are read
## from the emitted protocol artifact (shot_protocol.json, beside
## this file): GameRight's generated registry surface, written by
## `gameright shot protocol-emit` from the one source of truth
## (GameRight's protocol.py). A protocol rename lands here by
## re-emitting the artifact, never by editing this driver. What
## stays in code is this game's side of the contract: which
## artifact source feeds which config key (SOURCE_BY_KEY), and
## the defaults and clamps parse() applies — the game's semantics,
## not the protocol's spellings.
##
## Scenes: GameRight's scene mapping sends only dungeon, camp,
## title, splash, fs_gate. splash and fs_gate are stages of
## flow's boot sequence (boot → gate → splash → title, built
## under CM-ui-splash) — screens this game has, but not scenes
## the driver can route to: the handler drives flow's legs over
## spaces, and the boot sequence has already played by the time
## the driver composes. The driver refuses them plainly rather
## than faking a capture (see the protocol doc).

const ARTIFACT_PATH := "res://game/debug/shot_protocol.json"

const SCENES: Array[String] = ["dungeon", "camp", "title", "splash", "fs_gate"]
const REFUSED_SCENES: Array[String] = ["splash", "fs_gate"]
const DEFAULT_OUT := "user://gameright_shot.png"

## Config key -> the artifact's source name for its flag. Two of
## this game's keys predate the registry's names: nopix reads the
## no_pixels source, aim reads aim_line.
const SOURCE_BY_KEY := {
	"seed": "seed",
	"show": "show",
	"floor": "floor",
	"out": "out",
	"scale": "scale",
	"settle_ms": "settle_ms",
	"scene": "scene",
	"zoom": "zoom",
	"hud": "hud",
	"width": "width",
	"height": "height",
	"px": "px",
	"pz": "pz",
	"steps": "steps",
	"frames_dir": "frames_dir",
	"nopix": "no_pixels",
	"texts": "texts",
	"aim": "aim_line",
	"dpr": "dpr",
}

static var _table: Dictionary = {}
static var _activation := ""
static var _problem := ""
static var _loaded := false


## The plain-words problem with the protocol artifact, or "" when
## it loaded clean. The drift gate (tests/shot_protocol_check.gd,
## tests/test_shot_protocol.py) fails on any problem named here.
static func problem() -> String:
	_load()
	return _problem


## The resolved spelling table (config key -> flag, plus
## "<active>"), as read from the artifact. The headless check
## renames entries in a copy to prove the parse follows it.
static func spellings() -> Dictionary:
	_load()
	return _table.duplicate()


## Whether this launch's arguments open a shot run: the
## artifact's bare activation flag is among them.
static func is_active(source: PackedStringArray) -> bool:
	_load()
	if _problem != "" or _activation == "":
		return false
	return _has(source, _activation)


static func from_cli() -> Dictionary:
	return parse(CliArgs.args())


## Parse with the artifact's spellings. `table` overrides the
## spelling table (config key -> flag, plus "<active>") — the
## headless check passes a renamed table to prove the parse reads
## its spellings from the table and not from this file.
static func parse(source: PackedStringArray, table := {}) -> Dictionary:
	var t := table
	if t.is_empty():
		_load()
		t = _table
	var cfg := {
		"active": _has(source, str(t.get("<active>", ""))),
		"seed": _seed(source, _flag(t, "seed"), 1),
		"show": _int(source, _flag(t, "show"), 0),
		"floor": maxi(1, _int(source, _flag(t, "floor"), 1)),
		"out": _value(source, _flag(t, "out"), DEFAULT_OUT),
		"scale": clampi(_int(source, _flag(t, "scale"), 100), 1, 100),
		"settle_ms": maxi(0, _int(source, _flag(t, "settle_ms"), 1000)),
		"scene": _scene(source, _flag(t, "scene")),
		"zoom": maxf(0.05, _float(source, _flag(t, "zoom"), 1.0)),
		"hud": _int(source, _flag(t, "hud"), 1) != 0,
		"width": maxi(0, _int(source, _flag(t, "width"), 0)),
		"height": maxi(0, _int(source, _flag(t, "height"), 0)),
		"px": _float(source, _flag(t, "px"), 0.0),
		"pz": _float(source, _flag(t, "pz"), 0.0),
		"has_pose": _value(source, _flag(t, "px"), "") != "" \
				or _value(source, _flag(t, "pz"), "") != "",
		"steps": _value(source, _flag(t, "steps"), ""),
		"frames_dir": _value(source, _flag(t, "frames_dir"), ""),
		"nopix": _int(source, _flag(t, "nopix"), 0) != 0,
		"texts": _int(source, _flag(t, "texts"), 0) != 0,
		"aim": _int(source, _flag(t, "aim"), 1) != 0,
		"dpr": _float(source, _flag(t, "dpr"), 0.0),
	}
	return cfg


## The scene the run routes to. An absent flag means the title
## (the game boots there anyway); a value outside the family's
## five names reads as the dungeon, matching the driver's own
## mapping of unknown scenes.
static func _scene(source: PackedStringArray, flag: String) -> String:
	var raw := _value(source, flag, "")
	if raw == "":
		return "title"
	return raw if SCENES.has(raw) else "dungeon"


static func scene_refused(scene: String) -> bool:
	return REFUSED_SCENES.has(scene)


static func _flag(table: Dictionary, key: String) -> String:
	return str(table.get(key, ""))


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(ARTIFACT_PATH):
		_problem = "the shot protocol artifact is missing (game/debug/shot_protocol.json) — re-emit it with: gameright shot protocol-emit game/debug/shot_protocol.json"
		return
	var text := FileAccess.get_file_as_string(ARTIFACT_PATH)
	var doc = JSON.parse_string(text)
	if typeof(doc) != TYPE_DICTIONARY:
		_problem = "the shot protocol artifact is not readable JSON — re-emit it with: gameright shot protocol-emit game/debug/shot_protocol.json"
		return
	var producer = doc.get("producer", {})
	if typeof(producer) != TYPE_DICTIONARY or not producer.has("body_sha256"):
		_problem = "the shot protocol artifact carries no producer stamp — it was not written by the generator; re-emit it with: gameright shot protocol-emit game/debug/shot_protocol.json"
		return
	var by_source := {}
	for entry in doc.get("flags", []):
		if typeof(entry) != TYPE_DICTIONARY or not entry.has("flag"):
			continue
		var src := str(entry.get("source", ""))
		if src == "":
			_activation = str(entry["flag"])
		else:
			by_source[src] = str(entry["flag"])
	if _activation == "":
		_problem = "the shot protocol artifact names no activation flag — re-emit it with: gameright shot protocol-emit game/debug/shot_protocol.json"
		return
	for key in SOURCE_BY_KEY:
		var src := str(SOURCE_BY_KEY[key])
		if not by_source.has(src):
			_problem = "the shot protocol artifact has no flag for the '%s' source this driver reads — the protocol has moved; re-emit the artifact, and if the source is gone, the protocol contract changed" % src
			_table = {}
			return
		_table[key] = by_source[src]
	_table["<active>"] = _activation


static func _has(source: PackedStringArray, flag: String) -> bool:
	if flag == "":
		return false
	for a in source:
		if a == flag:
			return true
	return false


static func _value(source: PackedStringArray, flag: String, fallback: String) -> String:
	if flag == "":
		return fallback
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

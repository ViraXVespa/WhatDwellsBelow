extends Object

## Baked game version + current-series changelog. Web overlay prefers window.__wdbNotes.

const VERSION_PATH := "res://scripts/data/version.json"
const LOG_PATH := "res://scripts/data/changelog.json"
const PAGES_CHANGELOG := "https://viraxvespa.github.io/WhatDwellsBelow/changelog/"
const Store := preload("res://scripts/data/save_store.gd")

static var _web_notes: Dictionary = {}
static var _web_tried: bool = false

static func label() -> String:
    var d := _read_json(VERSION_PATH)
    var s := str(d.get("label", "")).strip_edges()
    if s != "":
        return s
    var e := int(d.get("epoch", 0))
    var series := int(d.get("series", 0))
    var patch := int(d.get("patch", 0))
    return "%d.%d.%d" % [e, series, patch]

static func cmp(a: String, b: String) -> int:
    var pa := _parts(a)
    var pb := _parts(b)
    for i in 3:
        if pa[i] < pb[i]:
            return -1
        if pa[i] > pb[i]:
            return 1
    return 0

static func is_blank(ver: String) -> bool:
    return ver.strip_edges() == ""

static func same_series(a: String, b: String) -> bool:
    var pa := _parts(a)
    var pb := _parts(b)
    return pa[0] == pb[0] and pa[1] == pb[1]

static func entries() -> Array:
    var raw: Variant = _read_json(LOG_PATH).get("entries", [])
    if raw is Array:
        return raw
    return []

## One changelog entry the player has not seen: a labelled entry newer than last seen,
## and (for an older series) in the current series.
static func _unseen_entry(e: Variant, last_seen: String, cur: String, older_series: bool) -> bool:
    if typeof(e) != TYPE_DICTIONARY:
        return false
    var lab := str((e as Dictionary).get("label", ""))
    if lab == "":
        return false
    if older_series:
        return same_series(lab, cur) and cmp(lab, last_seen) > 0
    return cmp(lab, last_seen) > 0

static func unseen(last_seen: String) -> Dictionary:
    var cur := label()
    var out: Array = []
    var older_series := false
    if is_blank(last_seen):
        var one := _entry_for(cur)
        if not one.is_empty():
            out.append(one)
        return {"entries": out, "older_series": false, "current": cur}
    if cmp(cur, last_seen) <= 0:
        return {"entries": out, "older_series": false, "current": cur}
    if not same_series(last_seen, cur):
        older_series = true
    for e in entries():
        if _unseen_entry(e, last_seen, cur, older_series):
            out.append(e)
    out.sort_custom(func(x, y): return cmp(str(x.get("label", "")), str(y.get("label", ""))) > 0)
    return {"entries": out, "older_series": older_series, "current": cur}

static func _entry_for(lab: String) -> Dictionary:
    for e in entries():
        if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("label", "")) == lab:
            return e
    return {}

static func _parts(ver: String) -> Array:
    var bits := ver.strip_edges().split(".")
    var out: Array = [0, 0, 0]
    for i in mini(3, bits.size()):
        if bits[i].is_valid_int():
            out[i] = int(bits[i])
    return out

static func _web_notes_payload() -> Dictionary:
    if _web_tried:
        return _web_notes
    _web_tried = true
    if not OS.has_feature("web"):
        return {}
    if not ClassDB.class_exists("JavaScriptBridge"):
        return {}
    var raw: Variant = JavaScriptBridge.eval("JSON.stringify(window.__wdbNotes || null)")
    if typeof(raw) != TYPE_STRING:
        return {}
    var text := str(raw)
    if text == "" or text == "null":
        return {}
    var parsed: Variant = JSON.parse_string(text)
    if parsed is Dictionary:
        _web_notes = parsed
    return _web_notes

static func _read_json(path: String) -> Dictionary:
    var web := _web_notes_payload()
    if path == VERSION_PATH:
        var hit: Variant = web.get("version", {})
        if hit is Dictionary and not hit.is_empty():
            return hit
    if path == LOG_PATH:
        var hit2: Variant = web.get("changelog", {})
        if hit2 is Dictionary and not hit2.is_empty():
            return hit2
    return Store.read_payload(path)

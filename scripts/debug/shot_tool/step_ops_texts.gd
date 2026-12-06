extends Object

## Split from step_ops.gd: fail, op_texts, op_assert_texts....

const Ref := preload("res://scripts/debug/shot_tool/step_ref.gd")
const Texts := preload("res://scripts/debug/shot_tool/step_texts.gd")
const Args := preload("res://scripts/debug/shot_tool/tool_args.gd")

static func fail(st: Dictionary, op: String, why: String) -> void:
	if str(st.fail).is_empty():
		st.fail = "%s: %s" % [op, why]
	printerr("SHOT: fail op=%s why=%s" % [op, why])

static func op_texts(st: Dictionary, step: Dictionary) -> Array:
	var root: Node = null
	if step.has("root"):
		root = Ref.get_value(st.host, str(step.root)) as Node
		if root == null:
			fail(st, "texts", "root %s not found" % str(step.root))
			return []
	return Texts.collect_ui(st.host, root)

static func op_assert_texts(st: Dictionary, step: Dictionary) -> void:
	var rows: Array = op_texts(st, step)
	if not str(st.fail).is_empty():
		return
	var min_font: int = int(step.get("min_font", 0))
	var max_chars: int = int(step.get("max_chars", 0))
	var bad: PackedStringArray = PackedStringArray()
	var all_text: String = ""
	for r: Dictionary in rows:
		var t: String = str(r.text)
		all_text += t + "\n"
		bad.append_array(_row_bad(r, min_font, max_chars, t))
	_texts_needs(step, all_text, bad)
	st.checks.append({"op": "assert_texts", "rows": rows.size(), "bad": Array(bad), "ok": bad.is_empty()})
	printerr("SHOT: assert_texts rows=%d bad=%d" % [rows.size(), bad.size()])
	if not bad.is_empty():
		fail(st, "assert_texts", "; ".join(bad.slice(0, 3)))

static func _row_bad(r: Dictionary, min_font: int, max_chars: int, t: String) -> PackedStringArray:
	var bad: PackedStringArray = PackedStringArray()
	if min_font > 0 and int(r.font_size) < min_font:
		bad.append("font %d < %d: %s" % [int(r.font_size), min_font, t.left(40)])
	if max_chars > 0 and t.length() > max_chars:
		bad.append("len %d > %d: %s" % [t.length(), max_chars, t.left(40)])
	return bad

static func _texts_needs(step: Dictionary, all_text: String, bad: PackedStringArray) -> void:
	for need: Variant in step.get("must_contain", []):
		if all_text.find(str(need)) < 0:
			bad.append("missing text: " + str(need))
	for nope: Variant in step.get("forbid", []):
		if all_text.find(str(nope)) >= 0:
			bad.append("forbidden text: " + str(nope))

static func _dump_texts(st: Dictionary, step: Dictionary, stem: String) -> void:
	if not bool(step.get("texts", false)) and not Args.texts_all():
		return
	var rows: Array = op_texts(st, step)
	var f: FileAccess = FileAccess.open(Args.frames_dir().path_join(stem + ".texts.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rows, "  "))
	f = FileAccess.open(Args.frames_dir().path_join(stem + ".cover.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(Texts.cover(st.host)))

static func _op_texts_dump(st: Dictionary, step: Dictionary) -> void:
	var rows: Array = op_texts(st, step)
	var f: FileAccess = FileAccess.open(Args.frames_dir().path_join("%s.texts.json" % str(step.get("name", "texts"))), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rows, "  "))
	printerr("SHOT: texts rows=%d name=%s" % [rows.size(), str(step.get("name", "texts"))])

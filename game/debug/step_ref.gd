extends RefCounted

## Step target resolution (protocol/shot-protocol.md): a flow
## step names what it acts on as a dotted path whose first token
## is a root —
##   host          the space flow is currently showing (resolved
##                 per call: legs replace the space as they walk)
##   flow          the flow service
##   main          the composer node
##   shot          the shot driver (shot.character_id, shot.scene)
##   kind:<K>      first node under the current space whose
##                 `kind` property equals K
##   group:<G>     first node in group G
##   node:<path>   a child path under the current space
##   script:<path> a fresh instance of res://game/debug/<path>.gd
## Remaining segments walk properties, methods (a trailing ()
## calls with no arguments — call with arguments goes through
## the `call` op), child nodes, dictionary keys, array indices,
## and Vector2/Vector3 components. Ported from the demo's
## step_ref with the App root replaced by this game's seams.

var flow: Object
var main: Node
var shot: Object


func bind(p_flow: Object, p_main: Node, p_shot: Object) -> void:
	flow = p_flow
	main = p_main
	shot = p_shot


## The space flow is currently showing. Flow owns which space
## that is; the driver reaches it through flow's own record.
func host() -> Node:
	if flow == null:
		return null
	return flow.get("_current") as Node


func resolve(path: String) -> Variant:
	var segs := path.split(".")
	if segs.is_empty():
		return null
	var cur: Variant = _root(segs[0])
	for i in range(1, segs.size()):
		if cur == null:
			return null
		cur = _step(cur, segs[i])
	return cur


func _root(token: String) -> Variant:
	if token == "host":
		return host()
	if token == "flow":
		return flow
	if token == "main":
		return main
	if token == "shot":
		return shot
	if token.begins_with("kind:"):
		return find_kind(token.trim_prefix("kind:"))
	if token.begins_with("group:"):
		var nodes := (main.get_tree().get_nodes_in_group(
				token.trim_prefix("group:")) if main != null else [])
		return nodes[0] if not nodes.is_empty() else null
	if token.begins_with("node:"):
		var base := host()
		if base == null:
			return null
		var rel := token.trim_prefix("node:")
		return base if rel == "" else base.get_node_or_null(rel)
	if token.begins_with("script:"):
		var script_path := "res://game/debug/%s.gd" % token.trim_prefix("script:")
		if not ResourceLoader.exists(script_path):
			return null
		var script := load(script_path) as GDScript
		return script.new() if script != null else null
	# A bare name: a child of the composer (a service node, the
	# pause shell) — the no-autoload equivalent of the demo's
	# root-node lookup.
	if main != null:
		var child := main.get_node_or_null(token)
		if child != null:
			return child
	return null


func _step(cur: Variant, seg: String) -> Variant:
	if seg.ends_with("()"):
		var method := seg.trim_suffix("()")
		if typeof(cur) == TYPE_OBJECT and (cur as Object).has_method(method):
			return (cur as Object).call(method)
		return null
	if typeof(cur) == TYPE_DICTIONARY:
		return (cur as Dictionary).get(seg)
	if typeof(cur) == TYPE_ARRAY:
		return (cur as Array)[seg.to_int()] if seg.is_valid_int() \
				and seg.to_int() >= 0 and seg.to_int() < (cur as Array).size() else null
	if typeof(cur) == TYPE_VECTOR2:
		var v := cur as Vector2
		return v.x if seg == "x" else (v.y if seg == "y" else null)
	if typeof(cur) == TYPE_VECTOR3:
		var w := cur as Vector3
		return w.x if seg == "x" else (w.y if seg == "y" else (w.z if seg == "z" else null))
	if typeof(cur) == TYPE_OBJECT:
		var obj := cur as Object
		var value: Variant = obj.get(seg)
		if value != null:
			return value
		if obj is Node:
			return (obj as Node).get_node_or_null(seg)
	return null


func find_kind(kind: String, root: Node = null) -> Node:
	var base := root if root != null else host()
	if base == null:
		return null
	if base.get("kind") != null and str(base.get("kind")) == kind:
		return base
	for child in base.get_children():
		var found := find_kind(kind, child)
		if found != null:
			return found
	return null


## Assign the last segment of `path` (the demo's set-op walk:
## resolve the parent, then set the leaf).
func assign(path: String, value: Variant) -> bool:
	var cut := path.rfind(".")
	if cut < 0:
		return false
	var parent: Variant = resolve(path.substr(0, cut))
	var leaf := path.substr(cut + 1)
	if typeof(parent) == TYPE_DICTIONARY:
		(parent as Dictionary)[leaf] = value
		return true
	if typeof(parent) == TYPE_OBJECT:
		(parent as Object).set(leaf, value)
		return true
	return false


## JSON values arrive as floats/strings/dicts; steps mean ints
## and vectors. Integral floats become ints; {"v2":[x,y]} becomes
## a Vector2, {"v3":[x,y,z]} a Vector3 (recursively).
static func clean(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT and is_equal_approx(value, roundf(value)) \
			and absf(value) < 9.0e15:
		return int(roundf(value))
	if typeof(value) == TYPE_DICTIONARY:
		var d := value as Dictionary
		if d.has("v2") and typeof(d["v2"]) == TYPE_ARRAY and (d["v2"] as Array).size() == 2:
			return Vector2(float(d["v2"][0]), float(d["v2"][1]))
		if d.has("v3") and typeof(d["v3"]) == TYPE_ARRAY and (d["v3"] as Array).size() == 3:
			return Vector3(float(d["v3"][0]), float(d["v3"][1]), float(d["v3"][2]))
		var out := {}
		for key in d:
			out[key] = clean(d[key])
		return out
	if typeof(value) == TYPE_ARRAY:
		var arr: Array = []
		for item in value:
			arr.append(clean(item))
		return arr
	return value


static func clean_args(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			out.append(clean(item))
	return out

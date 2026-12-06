extends Object

## Wall mesh quad emit and corner math. Owns the UV2 buffer.

static var _uv2_buf: PackedVector2Array = PackedVector2Array()
static var _uv2_in: Vector2 = Vector2.ZERO

static func _quad(corners: PackedVector3Array, n: Vector3, sink: Dictionary) -> void:
	var verts: PackedVector3Array = sink["verts"]
	var norms: PackedVector3Array = sink["norms"]
	var uvs: PackedVector2Array = sink["uvs"]
	var indices: PackedInt32Array = sink["indices"]
	var base: int = verts.size()
	for i in range(corners.size()):
		verts.append(corners[i])
		norms.append(n)
		uvs.append(Vector2.ZERO)
		_uv2_buf.append(_uv2_in)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base)
	indices.append(base + 3)
	indices.append(base + 2)
static func _uv4(sink: Dictionary, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var uvs: PackedVector2Array = sink["uvs"]
	var base: int = uvs.size() - 4
	uvs[base] = a
	uvs[base + 1] = b
	uvs[base + 2] = c
	uvs[base + 3] = d
## The quad's corners for a face normal, inside the box lo..hi.
static func _corners(n2: Vector2i, lo: Vector3, hi: Vector3) -> PackedVector3Array:
	var quad: PackedVector3Array = PackedVector3Array()
	if n2.x > 0:
		quad.append(Vector3(hi.x, lo.y, hi.z))
		quad.append(Vector3(hi.x, lo.y, lo.z))
		quad.append(Vector3(hi.x, hi.y, lo.z))
		quad.append(Vector3(hi.x, hi.y, hi.z))
	elif n2.x < 0:
		quad.append(Vector3(lo.x, lo.y, lo.z))
		quad.append(Vector3(lo.x, lo.y, hi.z))
		quad.append(Vector3(lo.x, hi.y, hi.z))
		quad.append(Vector3(lo.x, hi.y, lo.z))
	elif n2.y > 0:
		quad.append(Vector3(lo.x, lo.y, hi.z))
		quad.append(Vector3(hi.x, lo.y, hi.z))
		quad.append(Vector3(hi.x, hi.y, hi.z))
		quad.append(Vector3(lo.x, hi.y, hi.z))
	else:
		quad.append(Vector3(hi.x, lo.y, lo.z))
		quad.append(Vector3(lo.x, lo.y, lo.z))
		quad.append(Vector3(lo.x, hi.y, lo.z))
		quad.append(Vector3(hi.x, hi.y, lo.z))
	return quad
static func _ni(n2: Vector2i) -> int:
	if n2.x > 0:
		return 0
	if n2.x < 0:
		return 1
	if n2.y > 0:
		return 2
	return 3

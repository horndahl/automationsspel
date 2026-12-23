extends RefCounted
## Små tredimensionella tuvor, prästkragar och kaveldun. Ett nät per sort
## för hela kartan. UV.x är växtdel och UV.y ger ljusare spetsar i gräset.
const LEAF := 0.0
const PETAL := 1.0
const POLLEN := 2.0
const REED := 3.0

static func _tri(st: SurfaceTool, part: float, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p in [a, b, c]:
		st.set_uv(Vector2(part, clampf(p.y * 4.0, 0.0, 1.0)))
		st.add_vertex(p)

static func _stem(st: SurfaceTool, a: Vector3, b: Vector3, r: float, part: float, sides: int) -> void:
	for k in sides:
		var u := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / sides) * r
		var v := Vector3.RIGHT.rotated(Vector3.UP, (k + 1) * TAU / sides) * r
		_tri(st, part, a + u, a + v, b + v)
		_tri(st, part, a + u, b + v, b + u)
		if part == REED:
			_tri(st, part, b + u, b + v, b + Vector3.UP * 0.014)

static func _bloom(st: SurfaceTool, foot: Vector3, h: float, r: float) -> void:
	var head := foot * 1.12 + Vector3.UP * h
	_stem(st, foot, head, 0.009, LEAF, 3)
	for j in 6:
		var u := Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 6) * r
		var side := u.cross(Vector3.UP) * 0.43
		var tip := head + u + Vector3.UP * r * (0.25 + 0.13 * sin(j * 3.6))
		_tri(st, PETAL, head, tip + side, tip - side)
		_tri(st, POLLEN, head + Vector3.UP * r * 0.45, head + u * 0.44, head + u.rotated(Vector3.UP, TAU / 6) * 0.44)

static func build(kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var reed := kind == "reed"
	for i in (12 if reed else 6):
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var a := dir * (0.045 + 0.032 * sin(i * 1.6))
		var off := dir.cross(Vector3.UP) * (0.026 if reed else 0.021)
		var h := (0.5 if reed else 0.172) * (0.85 + 0.29 * sin(i * 4.2))
		var b := a + Vector3.UP * h * 0.64 + dir * 0.045
		var tip := a + Vector3.UP * h + dir * (0.21 if reed else 0.11)
		_tri(st, LEAF, a - off, a + off, b + off)
		_tri(st, LEAF, a - off, b + off, b - off)
		_tri(st, LEAF, b - off, b + off, tip)
	if kind == "flower":
		_bloom(st, Vector3.ZERO, 0.29, 0.091)
		_bloom(st, Vector3(0.13, 0, 0.045), 0.21, 0.064)
		_bloom(st, Vector3(-0.06, 0, -0.13), 0.245, 0.074)
	elif reed:
		for i in 2:
			var a := Vector3(-0.075 + 0.15 * i, 0, 0.08 * i)
			var b := a * 1.3 + Vector3.UP * (0.54 + 0.09 * i)
			_stem(st, a, b, 0.013, LEAF, 3)
			_stem(st, b, b + Vector3.UP * 0.14, 0.036, REED, 5)
	st.index()
	return st.commit()

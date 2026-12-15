extends RefCounted
## Treaxligt distributionsfordon. Framåt är -Z. Hytt och skåp ritas tillsammans,
## hjulen delar nät och de främre sitter på egna styrleder.
const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const WHEELS := ["WheelFL", "WheelFR", "WheelML", "WheelMR", "WheelRL", "WheelRR"]
const RADIUS := 0.45
static var _body: Mesh
static var _wheel: Mesh

static func build() -> Node3D:
	if _body == null:
		var parts := Node3D.new()
		_chassis(parts)
		_body = Models.one_surface(S.merged(parts))
		parts.free()
		parts = Node3D.new()
		_rim(parts)
		_wheel = Models.one_surface(S.merged(parts))
		parts.free()
	var truck := Node3D.new()
	truck.name = "BoxTruck"
	truck.set_meta("box_truck", true)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _body
	truck.add_child(body)
	for i in 6:
		var pos := Vector3(-0.88 if i % 2 == 0 else 0.88, RADIUS, [-1.84, 0.99, 2.03][i / 2])
		var joint := truck
		if i < 2:
			joint = Node3D.new()
			joint.name = "SteerL" if i == 0 else "SteerR"
			joint.position = pos
			truck.add_child(joint)
		var tire := MeshInstance3D.new()
		tire.mesh = _wheel
		tire.name = WHEELS[i]
		tire.position = pos if i >= 2 else Vector3.ZERO
		if i % 2 == 0:
			tire.rotation.y = PI
		joint.add_child(tire)
	return truck

static func _block(n: Node3D, mat: Material, w: float, h: float, d: float, x: float, y: float, z: float, rot := Vector3.ZERO) -> void:
	S._part(n, S._box(w, h, d), mat, Vector3(x, y, z), rot)

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for pt in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.add_vertex(pt)

## Fasade hörn och en smalare övre kant för vindrutan och takets luftavvisare.
static func _shell(n: Node3D, mat: Material, w: float, d: float, z: float, low: float, high: float, bevel: float, taper := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for i in 2:
		var x := w * 0.5 - i * taper
		var r := d * 0.5 - i * taper
		var y := low if i == 0 else high
		var ring := []
		for pt in [Vector2(-x + bevel, -r), Vector2(x - bevel, -r), Vector2(x, -r + bevel), Vector2(x, r - bevel),
				Vector2(x - bevel, r), Vector2(-x + bevel, r), Vector2(-x, r - bevel), Vector2(-x, -r + bevel)]:
			ring.append(Vector3(pt.x, y, pt.y + z))
		rings.append(ring)
	for i in 8:
		var j := (i + 1) % 8
		_face(st, rings[0][i], rings[0][j], rings[1][j], rings[1][i])
	for i in [1, 3, 5]:
		_face(st, rings[1][0], rings[1][i], rings[1][i+1], rings[1][i+2])
		_face(st, rings[0][0], rings[0][i+2], rings[0][i+1], rings[0][i])
	# Samma material delas med indexerade lådor när hytten slås ihop.
	st.index()
	S._part(n, st.commit(), mat, Vector3.ZERO)

static func _rim(n: Node3D) -> void:
	var tire := S._mat(Color("161d28"), 0.0, 0.93)
	var tread := S._mat(Color("2c3440"))
	var chrome := S._mat(Color("bcc8d0"), 0.0, 0.32, 0.45)
	var hub := S._mat(Color("677482"), 0.0, 0.4, 0.45)
	for spec in [[RADIUS, 0.26, 0.0, tire], [0.427, 0.285, 0.0, tread], [0.409, 0.3, 0.0, tire],
			[0.285, 0.023, 0.152, chrome], [0.236, 0.026, 0.16, hub], [0.138, 0.04, 0.175, chrome], [0.093, 0.04, 0.19, hub]]:
		S._part(n, S._cyl(spec[0], spec[0], spec[1], 20), spec[3], Vector3(spec[2], 0, 0), Vector3(0, 0, PI/2))
	for i in 8:
		var a := i * TAU / 8.0
		S._part(n, S._cyl(0.032, 0.032, 0.014, 6), tire, Vector3(0.176, cos(a)*0.188, sin(a)*0.188), Vector3(0, 0, PI/2))

static func _chassis(n: Node3D) -> void:
	var red := S._mat(Color("d72220"), 0.0, 0.34, 0.12)
	var paint := S._mat(Color("f13422"), 0.0, 0.32, 0.1)
	var dark := S._mat(Color("222b39"), 0.0, 0.64)
	var black := S._mat(Color("101924"))
	var steel := S._mat(Color("687688"), 0.0, 0.48, 0.36)
	var chrome := S._mat(Color("b7c5d0"), 0.0, 0.36, 0.44)
	var glass := S._mat(Color("183451"), 0.0, 0.16, 0.35)
	var glint := S._mat(Color("406481"), 0.0, 0.24, 0.28)
	var white := S._mat(Color("e5e9ec"), 0.0, 0.48)
	var edge := S._mat(Color("b9c9d6"))
	var lamp := S._mat(Color("fff5cb"), 0.62)
	var amber := S._mat(Color("ff9c23"), 0.32)
	var tail := S._mat(Color("ee3522"), 0.4)
	_block(n, dark, 1.52, 0.44, 5.2, 0, 0.69, -0.02)
	_block(n, steel, 1.86, 0.16, 5.25, 0, 0.88, 0.01)
	# Hytt, glas och taklucka
	_shell(n, dark, 2.02, 1.81, -1.87, 0.3, 0.75, 0.16)
	_shell(n, red, 2.01, 1.78, -1.86, 0.73, 1.50, 0.16)
	_shell(n, black, 1.995, 1.77, -1.86, 1.49, 2.34, 0.16, 0.055)
	_block(n, glass, 1.65, 0.694, 0.028, 0, 1.91, -2.732, Vector3(-0.067, 0, 0))
	_block(n, glint, 1.65, 0.103, 0.018, 0, 2.15, -2.72)
	_shell(n, red, 2.04, 1.87, -1.9, 2.28, 2.41, 0.15, 0.04)
	_shell(n, paint, 1.96, 1.73, -1.86, 2.4, 2.66, 0.15, 0.14)
	_block(n, red, 1.23, 0.065, 0.87, 0, 2.67, -1.77)
	_block(n, dark, 0.97, 0.067, 0.64, 0, 2.695, -1.77)
	_block(n, glass, 0.86, 0.032, 0.53, 0, 2.733, -1.77)
	_block(n, glint, 0.86, 0.014, 0.095, 0, 2.75, -1.95)
	# Grill, ribbor och nedre luftintag
	_block(n, black, 1.28, 1.03, 0.088, 0, 0.939, -2.762)
	for i in 4:
		_block(n, chrome, 1.24 - i * 0.04, 0.052, 0.045, 0, 0.57 + i * 0.195, -2.82)
	_block(n, steel, 1.18, 0.178, 0.043, 0, 1.309, -2.81)
	_block(n, dark, 1.77, 0.13, 0.12, 0, 0.34, -2.75)
	_block(n, white, 0.4, 0.095, 0.017, 0, 0.36, -2.818)
	# Skåp med taklister, dubbelport och bakgavellyft
	_shell(n, edge, 2.09, 3.64, 0.924, 0.96, 2.84, 0.055)
	_block(n, white, 2.102, 1.72, 3.53, 0, 1.93, 0.924)
	_block(n, white, 1.97, 0.04, 3.53, 0, 2.85, 0.924)
	# De längsgående fogarna syns också uppifrån på rutt.
	for k in range(-2,3):
		_block(n, edge, 0.032, 0.024, 3.412, k*0.372, 2.881, 0.924)
	_block(n, dark, 2.05, 0.14, 3.62, 0, 0.963, 0.924)
	_block(n, black, 2.03, 1.82, 0.044, 0, 1.901, 2.744)
	_block(n, dark, 1.9, 0.32, 0.12, 0, 0.81, 2.718)
	_block(n, steel, 1.84, 0.12, 0.13, 0, 0.34, 2.717)
	for sign in [-1.0, 1.0]:
		var f: float = sign
		_block(n, chrome, 0.22, 0.05, 0.022, f*0.095, 1.31, -2.845, Vector3(0, 0, f*0.42))
		_block(n, dark, 0.69, 0.025, 0.034, f*0.42, 1.62, -2.763, Vector3(0, 0, 0.11))
		_block(n, black, 0.258, 0.33, 0.074, f*0.79, 0.65, -2.737)
		_block(n, lamp, 0.215, 0.114, 0.064, f*0.79, 0.711, -2.768)
		_block(n, amber, 0.196, 0.05, 0.067, f*0.79, 0.582, -2.766)
		_block(n, lamp, 0.143, 0.048, 0.056, f*0.7, 2.366, -2.802)
		_block(n, red, 0.087, 0.86, 0.34, f*0.937, 1.91, -1.33)
		_block(n, glass, 0.028, 0.637, 0.866, f*0.981, 1.915, -2.01, Vector3(0, 0, f*0.065))
		_block(n, glint, 0.027, 0.089, 0.866, f*0.979, 2.137, -2.01)
		_block(n, dark, 0.04, 0.09, 0.165, f*1.004, 1.35, -1.47)
		_block(n, dark, 0.294, 0.052, 0.056, f*1.057, 2.192, -2.506)
		_block(n, black, 0.112, 0.46, 0.205, f*1.174, 2.01, -2.49)
		_block(n, steel, 0.079, 0.36, 0.019, f*1.174, 2.013, -2.381)
		_block(n, chrome, 0.06, 0.03, 1.29, f*0.731, 2.63, -1.84)
		# Skärmar, fotsteg, tank och sidounderkörningsskydd
		for i in 7:
			var a := (i - 3) * 0.432
			_block(n, dark, 0.266, 0.103, 0.24, f*0.918, 0.45+cos(a)*0.52, -1.84+sin(a)*0.52, Vector3(a, 0, 0))
		_block(n, dark, 0.234, 0.12, 2.1, f*0.917, 0.942, 1.511)
		_block(n, black, 0.324, 0.61, 0.07, f*0.868, 0.52, 2.56)
		for y in [0.405, 0.602]:
			_block(n, chrome, 0.145, 0.052, 0.363, f*0.967, y, -1.107)
		_block(n, steel, 0.28, 0.49, 1.17, f*0.786, 0.631, -0.243)
		for z in [-0.69, 0.17]:
			_block(n, dark, 0.044, 0.53, 0.076, f*0.942, 0.631, z)
		_block(n, chrome, 0.076, 0.118, 1.31, f*0.997, 0.43, -0.199)
		_block(n, chrome, 0.056, 0.05, 3.5, f*1.036, 2.84, 0.924)
		_block(n, edge, 0.023, 0.079, 3.45, f*1.053, 1.173, 0.924)
		for z in [-0.614, 0.414, 1.442, 2.47]:
			_block(n, tail, 0.022, 0.061, 0.369, f*1.068, 1.173, z)
		for z in [-0.783, 2.627]:
			_block(n, chrome, 0.025, 1.57, 0.064, f*1.054, 1.986, z)
		for z in [-0.71, 0.328, 1.515, 2.541]:
			_block(n, amber, 0.028, 0.062, 0.123, f*1.054, 1.017, z)
		for z in [-0.68, 0.39, 1.46, 2.53]:
			_block(n, edge, 0.126, 0.019, 0.054, f*0.982, 2.865, z)
		_block(n, white, 0.959, 1.708, 0.038, f*0.49, 1.92, 2.772)
		_block(n, steel, 0.039, 1.679, 0.03, f*0.273, 1.925, 2.8)
		_block(n, dark, 0.214, 0.071, 0.052, f*0.203, 1.405, 2.825)
		for y in [1.223, 1.904, 2.55]:
			_block(n, steel, 0.18, 0.072, 0.044, f*0.913, y, 2.797)
		_block(n, tail, 0.243, 0.112, 0.046, f*0.727, 0.847, 2.792)
		_block(n, lamp, 0.083, 0.112, 0.046, f*0.546, 0.847, 2.792)
		_block(n, dark, 0.103, 0.419, 0.094, f*0.578, 0.529, 2.645)

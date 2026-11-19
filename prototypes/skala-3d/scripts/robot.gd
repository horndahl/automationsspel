extends RefCounted
## Lärlingens kropp, byggd av enkla former. Framåt är -Z, som för gubben.

static func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

static func _part(mesh: Mesh, mat: Material, pos: Vector3, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if name != "":
		mi.name = name
	return mi

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	return c

static func build() -> Node3D:
	var n := Node3D.new()
	var orange := _mat(Color("e8862e"))
	var grey := _mat(Color("d9dde3"))
	var dark := _mat(Color("2c3038"))
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	body.add_child(_part(_box(Vector3(0.5, 0.42, 0.4)), orange, Vector3(0, 0.55, 0)))
	body.add_child(_part(_box(Vector3(0.52, 0.08, 0.42)), dark, Vector3(0, 0.36, 0)))
	body.add_child(_part(_box(Vector3(0.38, 0.26, 0.32)), grey, Vector3(0, 0.93, 0)))
	body.add_child(_part(_box(Vector3(0.28, 0.09, 0.03)), _mat(Color("4fe0ff"), 2.5), Vector3(0, 0.95, -0.165), "Eye"))
	body.add_child(_part(_cyl(0.015, 0.24), dark, Vector3(0.1, 1.18, 0)))
	var bulb := SphereMesh.new()
	bulb.radius = 0.05
	bulb.height = 0.1
	body.add_child(_part(bulb, _mat(Color("ff5a4a"), 1.5), Vector3(0.1, 1.32, 0)))
	for sx in [-1.0, 1.0]:
		var w := _part(_cyl(0.17, 0.1), dark, Vector3(0.31 * sx, 0.17, 0))
		w.rotation.z = PI / 2
		n.add_child(w)
	# armen med hackan svänger när lärlingen arbetar
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0.31, 0.62, 0)
	arm.add_child(_part(_box(Vector3(0.08, 0.08, 0.42)), grey, Vector3(0, 0, -0.2)))
	arm.add_child(_part(_box(Vector3(0.06, 0.3, 0.06)), dark, Vector3(0, 0, -0.42)))
	body.add_child(arm)
	return n

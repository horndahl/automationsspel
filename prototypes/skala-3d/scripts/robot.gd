extends RefCounted
## Lärlingens kropp, byggd av enkla former. Framåt är -Z, som för gubben.
## Tvåbent med stort huvud, ett kameraöga på var sida, näbbplatta, tunn ledad hals, liten rund bål,
## färgade höftskydd och fötter, och två armar. Fyra färgställningar som väljs efter lärlingens nummer.

const LOOKS := [
	{"main": Color("8fd6e0"), "a": Color("f26a2e"), "b": Color("f6b21a")}, # turkos, orange, gul
	{"main": Color("72767d"), "a": Color("f4cf3a"), "b": Color("8f6fd0")}, # grå, gul, lila
	{"main": Color("ece6da"), "a": Color("f2622e"), "b": Color("f5a31a")}, # gräddvit, orange, bärnsten
	{"main": Color("b9a3dc"), "a": Color("f4d43a"), "b": Color("6fc7d6")}, # lila, gul, turkos
]

static func _mat(col: Color, glow := 0.0, rough := 0.65) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 16
	return c

static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c

static func _node(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n

static func build(variant := 0) -> Node3D:
	var look: Dictionary = LOOKS[posmod(variant, LOOKS.size())]
	var main := _mat(look.main)
	var acc := _mat(look.a)
	var acc2 := _mat(look.b)
	var dark := _mat(Color("1d1f24"), 0.0, 0.5)
	var steel := _mat(Color("b9bcc2"), 0.0, 0.4)
	var n := Node3D.new()

	# ben: pivoten sitter i höften, så att de kan svänga när lärlingen går
	_part(n, _box(0.3, 0.1, 0.16), dark, Vector3(0, 0.5, 0))
	for sx in [-1.0, 1.0]:
		var leg := _node(n, "LegL" if sx < 0 else "LegR", Vector3(0.13 * sx, 0.5, 0))
		_part(leg, _cyl(0.055, 0.1), steel, Vector3(0.02 * sx, 0, 0), Vector3(0, 0, PI / 2))
		_part(leg, _box(0.09, 0.2, 0.1), dark, Vector3(0, -0.1, 0.02), Vector3(-0.25, 0, 0))
		_part(leg, _box(0.05, 0.25, 0.27), main, Vector3(0.085 * sx, -0.08, 0.03), Vector3(-0.5, 0, 0)) # höftskydd
		_part(leg, _box(0.09, 0.22, 0.09), dark, Vector3(0, -0.29, -0.01), Vector3(0.2, 0, 0))
		_part(leg, _box(0.18, 0.09, 0.28), acc, Vector3(0, -0.41, -0.05))
		_part(leg, _box(0.2, 0.05, 0.32), acc2, Vector3(0, -0.475, -0.05)) # sula

	var body := _node(n, "Body", Vector3.ZERO)
	# bål: liten och rund
	_part(body, _cap(0.165, 0.48), main, Vector3(0, 0.67, 0), Vector3(0, 0, PI / 2))
	_part(body, _box(0.2, 0.06, 0.2), dark, Vector3(0, 0.56, 0))
	# hals: tre mörka leder som lutar lätt framåt
	for i in 3:
		_part(body, _box(0.085, 0.09, 0.085), dark, Vector3(0, 0.8 + i * 0.1, -0.02 - i * 0.025))
		_part(body, _cyl(0.03, 0.1), steel, Vector3(0, 0.85 + i * 0.1, -0.03 - i * 0.025), Vector3(0, 0, PI / 2))

	# huvud: en lång rundad huva med ett kameraöga på var sida och en näbbplatta under
	var head := _node(body, "Head", Vector3(0, 1.16, -0.1))
	_part(head, _cap(0.21, 0.6), main, Vector3(0, 0.06, 0), Vector3(PI / 2, 0, 0))
	_part(head, _box(0.38, 0.24, 0.36), steel, Vector3(0, -0.01, -0.06)) # den grå sidan under huvan
	_part(head, _box(0.41, 0.05, 0.54), acc, Vector3(0, -0.14, -0.12)) # näbbplatta
	_part(head, _box(0.36, 0.035, 0.44), acc2, Vector3(0, -0.205, -0.15), Vector3(-0.12, 0, 0)) # underkäke
	for sx in [-1.0, 1.0]:
		_part(head, _cyl(0.105, 0.05), acc2, Vector3(0.195 * sx, 0.02, -0.09), Vector3(0, 0, PI / 2)) # ögonring
		_part(head, _cyl(0.062, 0.07), dark, Vector3(0.2 * sx, 0.02, -0.09), Vector3(0, 0, PI / 2)) # lins
		_part(head, _cyl(0.018, 0.085), _mat(Color("7fe6ff"), 3.0), Vector3(0.2 * sx, 0.04, -0.11), Vector3(0, 0, PI / 2))
		_part(head, _cyl(0.014, 0.02), dark, Vector3(0.192 * sx, -0.04, 0.05), Vector3(0, 0, PI / 2))

	# armar: vänster hänger, höger håller hackan och svänger när lärlingen arbetar
	var arm_l := _node(body, "ArmL", Vector3(-0.29, 0.72, 0))
	_part(arm_l, _cyl(0.045, 0.06), steel, Vector3.ZERO, Vector3(0, 0, PI / 2))
	_part(arm_l, _box(0.06, 0.2, 0.07), dark, Vector3(-0.02, -0.11, 0))
	_part(arm_l, _box(0.07, 0.16, 0.08), main, Vector3(-0.02, -0.28, -0.02), Vector3(0.25, 0, 0))
	_part(arm_l, _box(0.08, 0.05, 0.1), acc, Vector3(-0.02, -0.37, -0.05))
	var arm := _node(body, "Arm", Vector3(0.29, 0.72, 0))
	_part(arm, _cyl(0.045, 0.06), steel, Vector3.ZERO, Vector3(0, 0, PI / 2))
	_part(arm, _box(0.06, 0.07, 0.2), dark, Vector3(0.02, 0, -0.11))
	_part(arm, _box(0.07, 0.08, 0.18), main, Vector3(0.02, 0, -0.28))
	_part(arm, _box(0.08, 0.1, 0.05), acc, Vector3(0.02, 0, -0.38)) # hand
	_part(arm, _cyl(0.018, 0.36), steel, Vector3(0.02, 0.08, -0.38)) # hackans skaft
	_part(arm, _box(0.05, 0.05, 0.26), dark, Vector3(0.02, 0.26, -0.38)) # hackans huvud
	return n

extends RefCounted
## Modeller som byggs av enkla former i stället för att läsas från en fil: kristallen, optikgrenens varor,
## slipverket, solpanelen och matarens tratt. Framåt (utgången) är -Z, som för de andra modellerna.

static func _mat(col: Color, glow := 0.0, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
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

static func _cyl(r_top: float, r_bot: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func _ball(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 16
	s.rings = 8
	return s

## En spetsig kristall som står på `pos` och lutar `tilt`.
static func _crystal(parent: Node3D, mat: Material, pos: Vector3, r: float, h: float, tilt: Vector3) -> void:
	var piv := Node3D.new()
	piv.position = pos
	piv.rotation = tilt
	parent.add_child(piv)
	_part(piv, _cyl(r, r * 0.8, h * 0.62, 6), mat, Vector3(0, h * 0.31, 0))
	_part(piv, _cyl(0.0, r, h * 0.38, 6), mat, Vector3(0, h * 0.81, 0))

const NAMES := ["ore_kristall", "item_kristall", "item_lins", "item_laser", "item_navigator", "slipverk", "power_sol", "funnel"]

static func has(name: String) -> bool:
	return name in NAMES

static func build(name: String) -> Node3D:
	var n := Node3D.new()
	var violet := _mat(Color("b47cff"), 0.55, 0.25)
	var violet2 := _mat(Color("8a5cf0"), 0.4, 0.25)
	var dark := _mat(Color("23262d"), 0.0, 0.55)
	var steel := _mat(Color("aeb4bf"), 0.0, 0.4, 0.3)
	var yellow := _mat(Color("f4b21a"))
	var glass := _mat(Color("9fe8ff"), 0.5, 0.1)
	match name:
		"ore_kristall":
			_part(n, _cyl(0.3, 0.4, 0.12, 7), _mat(Color("5d5868")), Vector3(0, 0.06, 0))
			_crystal(n, violet, Vector3(0, 0.08, 0), 0.11, 0.62, Vector3(0.08, 0, -0.06))
			_crystal(n, violet2, Vector3(0.2, 0.06, 0.06), 0.085, 0.42, Vector3(0.1, 0.5, -0.5))
			_crystal(n, violet, Vector3(-0.2, 0.06, -0.04), 0.08, 0.38, Vector3(-0.15, 0, 0.5))
			_crystal(n, violet2, Vector3(0.02, 0.06, 0.22), 0.07, 0.3, Vector3(0.55, 0, 0.1))
			_crystal(n, violet, Vector3(-0.05, 0.06, -0.22), 0.065, 0.28, Vector3(-0.55, 0, -0.1))
		"item_kristall":
			_crystal(n, violet, Vector3(0.03, 0.02, 0), 0.075, 0.3, Vector3(0, 0, -0.25))
			_crystal(n, violet2, Vector3(-0.07, 0.02, 0.03), 0.055, 0.2, Vector3(0.2, 0, 0.45))
		"item_lins":
			_part(n, _cyl(0.15, 0.15, 0.06, 20), dark, Vector3(0, 0.1, 0))
			_part(n, _ball(0.125, 0.13), glass, Vector3(0, 0.11, 0))
		"item_laser":
			_part(n, _box(0.16, 0.14, 0.26), dark, Vector3(0, 0.09, 0.03))
			_part(n, _cyl(0.05, 0.05, 0.16, 12), steel, Vector3(0, 0.09, -0.16), Vector3(PI / 2, 0, 0))
			_part(n, _cyl(0.035, 0.035, 0.04, 12), _mat(Color("ff4f7a"), 3.0), Vector3(0, 0.09, -0.25), Vector3(PI / 2, 0, 0))
			_part(n, _box(0.17, 0.03, 0.08), _mat(Color("ff4f7a")), Vector3(0, 0.17, 0.06))
		"item_navigator":
			_part(n, _box(0.26, 0.12, 0.26), _mat(Color("ffd24a"), 0.0, 0.35, 0.5), Vector3(0, 0.07, 0))
			_part(n, _cyl(0.1, 0.11, 0.04, 16), dark, Vector3(0, 0.15, 0))
			_part(n, _ball(0.085, 0.12), glass, Vector3(0, 0.17, 0))
			for sx in [-1.0, 1.0]:
				_part(n, _box(0.03, 0.05, 0.2), dark, Vector3(0.13 * sx, 0.05, 0))
		"slipverk":
			# en ruta bred, två djup. Kristallen går in bak (+Z), linsen kommer ut fram (-Z).
			_part(n, _box(0.9, 0.16, 1.9), dark, Vector3(0, 0.08, 0))
			_part(n, _box(0.78, 0.5, 1.0), steel, Vector3(0, 0.41, 0.35))
			_part(n, _box(0.82, 0.08, 1.04), yellow, Vector3(0, 0.7, 0.35))
			# tratten för kristall
			_part(n, _cyl(0.34, 0.16, 0.34, 4), violet2, Vector3(0, 0.9, 0.5), Vector3(0, PI / 4, 0))
			# slipskivan, stående tvärs över bandet
			var wheel := Node3D.new()
			wheel.name = "Wheel"
			wheel.position = Vector3(0, 0.62, -0.42)
			n.add_child(wheel)
			_part(wheel, _cyl(0.4, 0.4, 0.12, 20), _mat(Color("d9dde4"), 0.0, 0.9), Vector3.ZERO, Vector3(0, 0, PI / 2))
			_part(wheel, _cyl(0.1, 0.1, 0.2, 12), dark, Vector3.ZERO, Vector3(0, 0, PI / 2))
			for sx in [-1.0, 1.0]:
				_part(n, _box(0.08, 0.6, 0.2), dark, Vector3(0.2 * sx, 0.44, -0.42))
			_part(n, _box(0.5, 0.06, 0.34), glass, Vector3(0, 0.2, -0.76))
			_part(n, _box(0.6, 0.3, 0.06), yellow, Vector3(0, 0.3, -0.93))
		"power_sol":
			_part(n, _box(1.5, 0.12, 1.5), dark, Vector3(0, 0.06, 0))
			_part(n, _cyl(0.09, 0.11, 0.9, 10), steel, Vector3(0, 0.55, 0.1))
			var panel := Node3D.new()
			panel.position = Vector3(0, 1.05, 0)
			panel.rotation = Vector3(0.5, 0, 0)
			n.add_child(panel)
			_part(panel, _box(1.84, 0.07, 1.5), steel, Vector3.ZERO)
			var cell := _mat(Color("1d3f8f"), 0.15, 0.15, 0.4)
			for ix in 4:
				for iz in 3:
					_part(panel, _box(0.4, 0.03, 0.42), cell, Vector3(-0.675 + ix * 0.45, 0.045, -0.47 + iz * 0.47))
			_part(n, _box(0.3, 0.3, 0.3), yellow, Vector3(0.5, 0.27, 0.5))
		"funnel":
			_part(n, _cyl(0.42, 0.2, 0.36, 4), violet2, Vector3(0, 0.78, 0), Vector3(0, PI / 4, 0))
			_part(n, _box(0.62, 0.05, 0.62), yellow, Vector3(0, 0.97, 0))
	return n

## Alla delar i en modell som ett enda nät, med en yta per material (för MultiMesh).
static func merged(n: Node3D) -> ArrayMesh:
	var tools := {}
	var order := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != n:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
			order.append(mat)
		tools[mat].append_from(mi.mesh, 0, xf)
	var out := ArrayMesh.new()
	for mat in order:
		tools[mat].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out

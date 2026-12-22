extends RefCounted
## Lärlingens kropp, byggd av enkla former. Framåt är -Z, som för gubben.
## En liten rund robot i gräddvitt med färgade detaljer: stort huvud med en svart skärm som visar ansiktet,
## ett runt öra med lysande ring på var sida, en antenn med en kula, ett hjärta på bröstet, tjocka underben
## och stora fötter. Nummer ger en beständig stil, sysslan styr redskapet i handen.
##
## Noder: Rig (hoppar) → LegL/LegR → Knee, och Body (lutar) → Head → Ant/Face/Sweat, ArmL, ArmR → Tool, Box.

const Models = preload("res://scripts/models.gd")
const LOOKS := [
	{"a": Color("f28a1e"), "b": Color("b4521a"), "pace": 10.2, "face": "happy"},
	{"a": Color("3fb6c8"), "b": Color("1f6f80"), "pace": 9.7, "face": "curious"},
	{"a": Color("efc02e"), "b": Color("a8791a"), "pace": 9.15, "face": "idle"},
	{"a": Color("a580e0"), "b": Color("63439c"), "pace": 10.85, "face": "grin"},
]
const CREAM := Color("d9cdb7")
const FACE_W := 128
const FACE_H := 80

static var _rb_cache := {}
static var _faces := {}
static var _heart: Texture2D = null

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

static func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m

static func _node(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n

static func _steps(hh: float, r: float, seg: int) -> Array:
	var out := []
	for k in seg + 1:
		out.append(-hh + r * k / seg)
	for k in seg + 1:
		out.append(hh - r + r * k / seg)
	return out

## En låda med rundade kanter. r är kantens radie.
static func _rbox(x: float, y: float, z: float, r := 0.04) -> Mesh:
	var key := "%.3f|%.3f|%.3f|%.3f" % [x, y, z, r]
	if _rb_cache.has(key):
		return _rb_cache[key]
	var h := Vector3(x, y, z) * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)))
	var inner := h - Vector3.ONE * r
	# Håll silhuetten rund men lägg få trianglar på små sulor och spännen.
	var segments := 3 if r >= 0.06 else 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var us := _steps(h[u], r, segments)
		var vs := _steps(h[v], r, segments)
		for sgn in [-1.0, 1.0]:
			for i in us.size() - 1:
				for j in vs.size() - 1:
					var ps: Array[Vector3] = []
					var ns: Array[Vector3] = []
					for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
						var p := Vector3.ZERO
						p[axis] = h[axis] * sgn
						p[u] = us[i + d[0]]
						p[v] = vs[j + d[1]]
						var c := p.clamp(-inner, inner)
						var nrm := (p - c).normalized()
						ps.append(c + nrm * r)
						ns.append(nrm)
					var fn := (ps[1] - ps[0]).cross(ps[2] - ps[0])
					if fn.length_squared() < 1e-12:
						continue
					# framsidan har hörnen medurs
					var order := [0, 2, 1, 0, 3, 2] if fn.dot(ns[0] + ns[1] + ns[2]) > 0.0 else [0, 1, 2, 0, 2, 3]
					for k in order:
						st.set_normal(ns[k])
						st.add_vertex(ps[k])
	st.index()
	var mesh := st.commit()
	_rb_cache[key] = mesh
	return mesh

# --- ansiktet: små bilder som ritas en gång ---

static func _paint(img: Image, col: Color, x0: float, y0: float, x1: float, y1: float, sdf: Callable) -> void:
	for y in range(maxi(0, int(y0)), mini(img.get_height(), int(y1) + 1)):
		for x in range(maxi(0, int(x0)), mini(img.get_width(), int(x1) + 1)):
			var a := clampf(0.5 - float(sdf.call(Vector2(x + 0.5, y + 0.5))), 0.0, 1.0)
			if a > 0.0:
				var c := col
				c.a = a
				img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

static func _seg(img: Image, col: Color, a: Vector2, b: Vector2, th: float) -> void:
	var f := func(p: Vector2) -> float:
		var ab := b - a
		var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return (p - a - ab * u).length() - th * 0.5
	_paint(img, col, minf(a.x, b.x) - th, minf(a.y, b.y) - th, maxf(a.x, b.x) + th, maxf(a.y, b.y) + th, f)

static func _disc(img: Image, col: Color, c: Vector2, r: float) -> void:
	_paint(img, col, c.x - r - 1, c.y - r - 1, c.x + r + 1, c.y + r + 1, func(p: Vector2) -> float: return (p - c).length() - r)

## En halv ring. up = bågen står uppåt (glada ögon, ledsen mun), annars nedåt (leende).
static func _arc(img: Image, col: Color, c: Vector2, r: float, th: float, up: bool) -> void:
	var f := func(p: Vector2) -> float:
		var q := p - c
		if not up:
			q.y = -q.y
		if q.y <= 0.0:
			return absf(q.length() - r) - th * 0.5
		return minf((q - Vector2(r, 0)).length(), (q - Vector2(-r, 0)).length()) - th * 0.5
	_paint(img, col, c.x - r - th, c.y - r - th, c.x + r + th, c.y + r + th, f)

static func _face(mood: String) -> Texture2D:
	if _faces.has(mood):
		return _faces[mood]
	var img := Image.create(FACE_W, FACE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var eye := Color("ffd24d")
	var red := Color("ff6a5c")
	var pink := Color("ff9a8f")
	match mood:
		"happy":
			for ex in [40.0, 88.0]:
				_arc(img, eye, Vector2(ex, 38), 11.0, 5.5, true)
			# öppen mun med tunga
			var mc := Vector2(64, 49)
			var mouth := func(p: Vector2) -> float: return maxf((p - mc).length() - 12.0, mc.y - p.y)
			_paint(img, red, 50, 47, 78, 63, mouth)
			_paint(img, pink, 50, 47, 78, 63, func(p: Vector2) -> float: return maxf((p - Vector2(64, 64)).length() - 8.5, float(mouth.call(p))))
			for bx in [14.0, 20.0, 26.0]:
				_seg(img, pink, Vector2(bx, 58), Vector2(bx + 3, 52), 2.4)
				_seg(img, pink, Vector2(FACE_W - bx, 58), Vector2(FACE_W - bx - 3, 52), 2.4)
		"curious":
			_disc(img, eye, Vector2(40, 37), 9.5)
			_disc(img, eye, Vector2(88, 37), 7.5)
			_seg(img, eye, Vector2(31, 21), Vector2(46, 17), 3.8)
			_arc(img, red, Vector2(64, 50), 8.0, 4.0, false)
		"grin":
			for ex in [40.0, 88.0]:
				_arc(img, eye, Vector2(ex, 37), 10.0, 6.0, true)
			_arc(img, red, Vector2(64, 46), 13.0, 5.0, false)
		"wink":
			_disc(img, eye, Vector2(40, 35), 9.0)
			_arc(img, eye, Vector2(89, 39), 10.0, 5.5, true)
			_arc(img, red, Vector2(64, 46), 12.0, 5.0, false)
		"watch":
			for ex in [40.0, 88.0]:
				_disc(img, eye, Vector2(ex, 34), 10.0)
				_disc(img, Color.WHITE, Vector2(ex - 3.0, 30), 3.8)
			_disc(img, red, Vector2(64, 54), 5.0)
		"blink":
			for ex in [40.0, 88.0]:
				_seg(img, eye, Vector2(ex - 8, 39), Vector2(ex + 8, 39), 4.5)
			_arc(img, red, Vector2(64, 50), 8.0, 3.6, false)
		"sad":
			for ex in [40.0, 88.0]:
				_disc(img, eye, Vector2(ex, 40), 6.0)
			_seg(img, eye, Vector2(31, 28), Vector2(47, 23), 3.4)
			_seg(img, eye, Vector2(97, 28), Vector2(81, 23), 3.4)
			_arc(img, red, Vector2(64, 63), 8.0, 3.6, true)
		_:
			for ex in [40.0, 88.0]:
				_disc(img, eye, Vector2(ex, 38), 8.0)
			_arc(img, red, Vector2(64, 50), 8.0, 3.6, false)
	_faces[mood] = ImageTexture.create_from_image(img)
	return _faces[mood]

static func _heart_tex() -> Texture2D:
	if _heart != null:
		return _heart
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color("58e6f2")
	_disc(img, col, Vector2(10.5, 12), 6.6)
	_disc(img, col, Vector2(21.5, 12), 6.6)
	var tip := Vector2(16, 28)
	var tri := func(p: Vector2) -> float:
		var d := 13.5 - p.y # över linjen genom bågarnas mitt
		for e in [[Vector2(4.6, 14.5), tip], [tip, Vector2(27.4, 14.5)]]:
			var ab: Vector2 = e[1] - e[0]
			var nrm := Vector2(-ab.y, ab.x).normalized()
			d = maxf(d, (p - e[0]).dot(nrm))
		return d
	_paint(img, col, 3, 12, 29, 29, tri)
	_heart = ImageTexture.create_from_image(img)
	return _heart

static func _decal(tex: Texture2D, glow := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = Color(glow, glow, glow)
	return m

static func _quad(w: float, h: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	return q

# Varje led behöver en egen transform, men inte ett ritanrop per
# skruv och sula. Dela fasta delar mellan lärlingar i samma färg.
static var _limbs := {}

static func _combine(joint: Node3D, key: String) -> void:
	var batch := Models.PaintedMesh.new() if not _limbs.has(key) else null
	for part in joint.get_children():
		if part is MeshInstance3D and part.material_override != null and part.material_override.albedo_texture == null:
			# Behåll även rundade ytor som delar färg med en cylinder eller knapp.
			if batch != null:
				var arrays: Array = part.mesh.get_mesh_arrays() if part.mesh is PrimitiveMesh else part.mesh.surface_get_arrays(0)
				batch.append(arrays, part.material_override, part.transform)
			part.free()
	if batch != null:
		_limbs[key] = Models.painted(batch)
	var combined := MeshInstance3D.new()
	combined.name = "Shell"
	combined.mesh = _limbs[key]
	joint.add_child(combined)

## Färgen och silhuetten följer lärlingens nummer, även i listan och på månen.
static func style(variant: int) -> int:
	return posmod(variant, LOOKS.size())

static func _helmet(head: Node3D, kind: int, paint: Material, trim: Material, rubber: Material) -> void:
	var ivory := _mat(Color("ffe7bb"))
	var brass := _mat(Color("e5a152"), 0.0, 0.36)
	var front := Vector3(PI / 2.0, 0, 0)
	match kind:
		0: # Gruvlampa, bred skärm och reflexband.
			_part(head, _rbox(0.696, 0.16, 0.47, 0.079), paint, Vector3(0, 0.412, 0.002))
			_part(head, _rbox(0.72, 0.042, 0.55, 0.02), trim, Vector3(0, 0.373, -0.024))
			_part(head, _box(0.083, 0.025, 0.365), ivory, Vector3(0, 0.49, -0.018))
			_part(head, _cyl(0.094, 0.1), rubber, Vector3(0, 0.451, -0.232), front)
			_part(head, _cyl(0.078, 0.034), brass, Vector3(0, 0.451, -0.29), front)
			_part(head, _cyl(0.057, 0.02), _mat(Color("ffecb6"), 1.4), Vector3(0, 0.451, -0.306), front)
		1: # Uppfällda svetsglasögon med mässingsringar och mörkt blått glas.
			_part(head, _rbox(0.66, 0.082, 0.425, 0.04), trim, Vector3(0, 0.343, 0))
			_part(head, _rbox(0.56, 0.104, 0.38, 0.05), paint, Vector3(0, 0.414, 0))
			_part(head, _box(0.22, 0.055, 0.05), rubber, Vector3(0, 0.423, -0.181))
			for side in [-1, 1]:
				var pos := Vector3(side * 0.133, 0.429, -0.162)
				var axis := Vector3(0, 0.56, -0.83)
				var tilt := Vector3(-0.98, 0, 0)
				_part(head, _cyl(0.112, 0.112), rubber, pos, tilt)
				_part(head, _cyl(0.099, 0.048), brass, pos + axis * 0.06, tilt)
				_part(head, _cyl(0.076, 0.02), _mat(Color("154057"), 0.0, 0.13), pos + axis * 0.08, tilt)
				_part(head, _cyl(0.024, 0.014), ivory, pos + axis * 0.09 + Vector3(0.021, 0.024, 0.016), tilt)
		2: # Grov bygghjälm med tre åsar och mörkt brätte.
			_part(head, _rbox(0.73, 0.052, 0.535, 0.026), rubber, Vector3(0, 0.365, -0.008))
			_part(head, _rbox(0.68, 0.187, 0.435, 0.09), paint, Vector3(0, 0.428, 0))
			for i in [-1, 0, 1]:
				_part(head, _rbox(0.065, 0.08, 0.418, 0.032), trim if i != 0 else ivory, Vector3(i * 0.118, 0.506, 0))
		_: # Sned verkstadsmössa med kort skärm, kantband och tygknapp.
			_part(head, _rbox(0.656, 0.08, 0.43, 0.04), trim, Vector3(0, 0.355, 0))
			_part(head, _rbox(0.482, 0.034, 0.215, 0.016), trim, Vector3(0.076, 0.376, -0.206), Vector3(0, -0.18, 0))
			_part(head, _rbox(0.685, 0.142, 0.46, 0.071), paint, Vector3(0.04, 0.422, 0.006), Vector3(0, 0, -0.115))
			_part(head, _cyl(0.056, 0.045), brass, Vector3(0.04, 0.492, 0.01))
			for i in 2:
				_part(head, _box(0.032, 0.018, 0.31), ivory, Vector3(0.156 + i * 0.057, 0.482 - i * 0.0065, 0))

static func _head(body: Node3D, kind: int) -> Node3D:
	var look: Dictionary = LOOKS[kind]
	var main := _mat(CREAM, 0.0, 0.7)
	var acc := _mat(look.a, 0.0, 0.55)
	var acc2 := _mat(look.b, 0.0, 0.7)
	var dark := _mat(Color("3a3b42"), 0.0, 0.5)
	var black := _mat(Color("0d0e12"), 0.0, 0.15)
	var cyan := _mat(Color("58e6f2"), 2.2)
	# huvud: en rundad låda med en svart skärm, ett öra på var sida och en antenn
	var head := _node(body, "Head", Vector3(0, 0.52, 0))
	_part(head, _rbox(0.64, 0.42, 0.4, 0.12), main, Vector3(0, 0.2, 0))
	_part(head, _rbox(0.53, 0.32, 0.04, 0.018), black, Vector3(0, 0.2, -0.19))
	var face := _part(head, _quad(0.47, 0.47 * FACE_H / FACE_W), _decal(_face("idle"), 1.5), Vector3(0, 0.2, -0.2125), Vector3(0, PI, 0))
	face.name = "Face"
	for sx in [-1.0, 1.0]:
		_part(head, _cyl(0.125, 0.07), acc, Vector3(0.33 * sx, 0.18, 0.02), Vector3(0, 0, PI / 2))
		_part(head, _cyl(0.09, 0.085), dark, Vector3(0.335 * sx, 0.18, 0.02), Vector3(0, 0, PI / 2))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.045
		ring.outer_radius = 0.07
		ring.rings = 20
		ring.ring_segments = 8
		_part(head, ring, cyan, Vector3(0.372 * sx, 0.18, 0.02), Vector3(0, 0, PI / 2))
	_helmet(head, kind, acc, acc2, dark)
	var ant := _node(head, "Ant", Vector3(-0.203, [0.484, 0.453, 0.512, 0.51][kind], 0.08))
	_part(ant, _cyl(0.032, 0.03), dark, Vector3(0, 0.01, 0))
	_part(ant, _cyl(0.014, 0.085), dark, Vector3(0, 0.06, 0))
	_part(ant, _cyl(0.014, 0.085), dark, Vector3(-0.012, 0.135, 0), Vector3(0, 0, 0.3))
	_part(ant, _cyl(0.014, 0.085), dark, Vector3(-0.045, 0.2, 0), Vector3(0, 0, 0.6))
	_part(ant, _ball(0.055), _mat(Color("ffc21f"), 0.9), Vector3(-0.085, 0.25, 0))
	# svettdroppar som stänker när den bär
	var sweat := _node(head, "Sweat", Vector3(0.36, 0.4, -0.08))
	sweat.visible = false
	var drop_mat := _mat(Color("8fd8ff"), 0.5, 0.3)
	for i in 3:
		var d := _part(sweat, _ball(0.04), drop_mat, Vector3.ZERO)
		d.name = "D%d" % i
	_combine(head, "head" + str(kind))
	_combine(ant, "antenna")
	return head

static func portrait(kind: int) -> Node3D:
	var root := Node3D.new()
	var head := _head(root, kind)
	head.rotation = Vector3(0.28, 0, [0.07, -0.12, 0, 0.14][kind])
	head.get_node("Face").material_override.albedo_texture = _face(LOOKS[kind].face)
	return root

## Bara ett redskap åt gången. Bygg dess nät första gången någon tar fram det.
static func _tool(job: String) -> Mesh:
	if _limbs.has(job):
		return _limbs[job]
	var tool := Node3D.new()
	var steel := _mat(Color("a9c2ce"), 0.0, 0.38)
	var ink := _mat(Color("1d3447"))
	var orange := _mat(Color("ff7820"))
	var front := Vector3(PI / 2.0, 0, 0)
	_part(tool, _cyl(0.028, 0.49), _mat(Color("bc733c")), Vector3(0, 0, -0.172), front)
	_part(tool, _cyl(0.032, 0.055), orange, Vector3(0, 0, -0.083), front)
	match job:
		"build": # kort klubba
			_part(tool, _box(0.13, 0.206, 0.132), ink, Vector3(0, 0, -0.38))
			_part(tool, _box(0.134, 0.07, 0.14), orange, Vector3(0, 0, -0.38))
			for side in [-1, 1]:
				_part(tool, _cyl(0.083, 0.048), steel, Vector3(0, 0.118 * side, -0.38))
		"chop": # röd yxa med utsvängd egg
			_part(tool, _box(0.086, 0.18, 0.142), _mat(Color("ca4321")), Vector3(0, -0.024, -0.37))
			_part(tool, _box(0.061, 0.061, 0.211), steel, Vector3(0, -0.141, -0.358))
			_part(tool, _box(0.09, 0.036, 0.1), ink, Vector3(0, 0.064, -0.38))
		"tend": # grön handkratta
			_part(tool, _box(0.264, 0.055, 0.061), _mat(Color("77aa48")), Vector3(0, 0, -0.393))
			for i in 4:
				_part(tool, _box(0.029, 0.125, 0.033), steel, Vector3(-0.102 + i * 0.068, -0.061, -0.39), Vector3(-0.21, 0, 0))
		_: # böjd bergshacka
			_part(tool, _box(0.085, 0.15, 0.084), ink, Vector3(0, 0, -0.4))
			for side in [-1, 1]:
				_part(tool, _box(0.055, 0.165, 0.066), steel, Vector3(0, 0.14 * side, -0.369), Vector3(0.39 * side, 0, 0))
	var mesh := Models.one_surface(Models.Shapes.merged(tool))
	tool.free()
	_limbs[job] = mesh
	return mesh

static func build(variant := 0) -> Node3D:
	var kind := style(variant)
	var look: Dictionary = LOOKS[kind]
	var main := _mat(CREAM, 0.0, 0.7)
	var acc := _mat(look.a, 0.0, 0.55)
	var acc2 := _mat(look.b, 0.0, 0.7)
	var dark := _mat(Color("3a3b42"), 0.0, 0.5)
	var black := _mat(Color("0d0e12"), 0.0, 0.15)
	var n := Node3D.new()
	n.set_meta("style", kind)
	var rig := _node(n, "Rig", Vector3.ZERO)

	# ben: höften svänger och knät viker sig, så att foten lyfts när lärlingen går
	for sx in [-1.0, 1.0]:
		var leg := _node(rig, "LegL" if sx < 0 else "LegR", Vector3(0.12 * sx, 0.5, 0))
		_part(leg, _ball(0.065), dark, Vector3.ZERO)
		_part(leg, _cyl(0.045, 0.2), dark, Vector3(0, -0.1, 0))
		var knee := _node(leg, "Knee", Vector3(0, -0.2, 0))
		_part(knee, _cyl(0.06, 0.11), dark, Vector3.ZERO, Vector3(0, 0, PI / 2))
		_part(knee, _rbox(0.17, 0.24, 0.18, 0.05), main, Vector3(0, -0.13, 0))
		_part(knee, _rbox(0.18, 0.05, 0.19, 0.02), acc, Vector3(0, -0.05, 0))
		_part(knee, _rbox(0.2, 0.12, 0.34, 0.055), main, Vector3(0, -0.245, -0.06)) # fot
		_part(knee, _rbox(0.205, 0.1, 0.13, 0.045), acc, Vector3(0, -0.24, -0.175)) # tåhätta
		_part(knee, _rbox(0.22, 0.05, 0.37, 0.02), acc2, Vector3(0, -0.285, -0.06)) # sula

	# bålen lutar runt höften
	var body := _node(rig, "Body", Vector3(0, 0.5, 0))
	_part(body, _rbox(0.3, 0.13, 0.2, 0.05), main, Vector3(0, 0.04, 0))
	_part(body, _cyl(0.09, 0.08), dark, Vector3(0, 0.13, 0))
	_part(body, _rbox(0.38, 0.3, 0.26, 0.09), main, Vector3(0, 0.3, 0))
	_part(body, _rbox(0.22, 0.2, 0.08, 0.03), acc, Vector3(0, 0.3, 0.14)) # ryggpanel
	_part(body, _rbox(0.14, 0.12, 0.02, 0.008), black, Vector3(0.08, 0.33, -0.125)) # bröstruta
	_part(body, _quad(0.09, 0.09), _decal(_heart_tex(), 1.6), Vector3(0.08, 0.33, -0.137), Vector3(0, PI, 0))
	_part(body, _cyl(0.05, 0.08), dark, Vector3(0, 0.48, 0))

	_head(body, kind)

	# armar: de hänger rakt ned och svänger runt axeln
	for sx in [-1.0, 1.0]:
		var arm := _node(body, "ArmL" if sx < 0 else "ArmR", Vector3(0.25 * sx, 0.38, 0))
		_part(arm, _ball(0.075), acc, Vector3.ZERO)
		_part(arm, _cyl(0.04, 0.16), dark, Vector3(0.03 * sx, -0.1, 0))
		_part(arm, _rbox(0.11, 0.2, 0.12, 0.045), main, Vector3(0.03 * sx, -0.26, 0))
		_part(arm, _rbox(0.115, 0.04, 0.125, 0.015), acc, Vector3(0.03 * sx, -0.18, 0))
		_part(arm, _rbox(0.1, 0.09, 0.11, 0.04), dark, Vector3(0.03 * sx, -0.39, 0)) # hand
		if sx > 0:
			var tool := MeshInstance3D.new()
			tool.name = "Tool"
			tool.position = Vector3(0.03, -0.39, 0)
			tool.visible = false
			arm.add_child(tool)

	# kartongen i famnen, med en etikett i lastens färg
	var box := _node(body, "Box", Vector3(0, 0.26, -0.37))
	box.visible = false
	var card := _mat(Color("c9995a"), 0.0, 0.9)
	var tape := _mat(Color("ead9ad"), 0.0, 0.6)
	_part(box, _rbox(0.44, 0.32, 0.34, 0.015), card, Vector3.ZERO)
	_part(box, _box(0.445, 0.006, 0.012), _mat(Color("93683a")), Vector3(0, 0.161, 0)) # skarven mellan flikarna
	_part(box, _box(0.1, 0.006, 0.345), tape, Vector3(0, 0.162, 0))
	for sz in [-1.0, 1.0]:
		_part(box, _box(0.1, 0.1, 0.006), tape, Vector3(0, 0.112, 0.171 * sz))
	_combine(box, "carton")
	var label := _mat(Color.WHITE, 0.0, 0.6)
	box.set_meta("label", label)
	_part(box, _box(0.13, 0.1, 0.006), label, Vector3(-0.12, -0.05, -0.171))
	var sample := MeshInstance3D.new()
	sample.name = "Sample"
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.add_child(sample)
	var paint := str(kind)
	# Skärm, hjärta, lådans etikett och dropparna har egna material eller rörelser.
	for path in ["LegL", "LegR", "LegL/Knee", "LegR/Knee", "Body", "Body/ArmL", "Body/ArmR"]:
		_combine(rig.get_node(path), paint + path)
	return n

## Visa samma vara som på banden. Anpassa modellen först när innehållet ändras.
static func _parcel(box: Node3D, p: Dictionary) -> void:
	var cargo: String = p.get("cargo", "")
	var label: StandardMaterial3D = box.get_meta("label")
	label.albedo_color = p.get("item", Color.WHITE)
	if cargo == box.get_meta("cargo", ""):
		return
	box.set_meta("cargo", cargo)
	var sample: MeshInstance3D = box.get_node("Sample")
	var key := "item_" + cargo
	sample.visible = cargo != "" and Models.has(key)
	if sample.visible:
		sample.mesh = Models.one_surface(Models.cargo_mesh(key))
		var bounds := sample.mesh.get_aabb()
		var scale := minf(0.315 / bounds.size.x, minf(0.25 / bounds.size.z, 0.144 / bounds.size.y))
		sample.scale = Vector3.ONE * scale
		sample.position = Vector3(0, 0.166 + bounds.size.y * scale * 0.5, -0.02) - bounds.get_center() * scale

## Gesterna är korta svar på val och undervisning. Arbetet tar alltid över direkt.
static func _greeting(n: Node3D, t: float, selected: bool, free: bool) -> float:
	if selected != n.get_meta("selected", false):
		n.set_meta("selected", selected)
		if selected and free:
			n.set_meta("greet", t)
	if not selected or not free:
		return 0.0
	var u := clampf((t - float(n.get_meta("greet", t - 2.0))) / 1.35, 0.0, 1.0)
	return smoothstep(0.0, 0.17, u) * (1.0 - smoothstep(0.73, 1.0, u))

## Sätter lärlingens ställning för den här bildrutan.
static func animate(n: Node3D, t: float, dt: float, p: Dictionary) -> void:
	var walk: bool = p.get("walk", false)
	var work: bool = p.get("work", false)
	var hold: bool = p.get("carry", false) and not work # kartongen i famnen
	var rig: Node3D = n.get_node("Rig")
	var body: Node3D = rig.get_node("Body")
	var head: Node3D = body.get_node("Head")
	var k := minf(1.0, dt * 14.0)
	var kind: int = n.get_meta("style")
	var ph: float = t * LOOKS[kind].pace
	var s1 := sin(ph)
	var free: bool = not (walk or work or hold) and p.get("mood", "idle") == "idle"
	var watch: bool = p.get("watch", false) and not work
	var greet := _greeting(n, t, p.get("selected", false), free and not watch)
	var swing := sin(t * 8.5)
	var handover: bool = hold and p.get("job", "") in ["feed", "coal"]
	# En liten nick när sista varan faktiskt har lämnat famnen. Ingen paus i sysslan.
	var box: Node3D = body.get_node("Box")
	if box.visible and not p.get("carry", false) and p.get("job", "") in ["feed", "coal"]:
		n.set_meta("delivered", t)
	var nod := 0.0
	if not (hold or work or watch) and n.has_meta("delivered"):
		var since := t - float(n.get_meta("delivered"))
		if since < 0.48:
			nod = sin(since * PI / 0.48)
		else:
			n.remove_meta("delivered")

	# ett litet hopp i varje steg
	rig.position.y = lerpf(rig.position.y, absf(s1) * (0.075 if hold else 0.05) if walk else (greet * 0.135 * absf(s1) if kind == 3 else 0.0), k)
	var i := 0
	for name in ["LegL", "LegR"]:
		var leg: Node3D = rig.get_node(name)
		var lp := ph + PI * i
		leg.rotation.x = lerpf(leg.rotation.x, sin(lp) * 0.75 if walk else 0.0, k)
		var knee: Node3D = leg.get_node("Knee")
		knee.rotation.x = lerpf(knee.rotation.x, -maxf(0.0, cos(lp + 0.5)) * 1.15 if walk else 0.0, k)
		i += 1

	# med last lutar den sig bakåt, annars lite framåt i farten
	var lean := 0.0
	if hold:
		lean = -0.12 if handover else (0.2 if walk else 0.1)
	elif work:
		lean = -0.23 + swing * 0.16
	elif walk:
		lean = -0.08
	body.rotation.x = lerpf(body.rotation.x, lean, k)
	body.rotation.z = lerpf(body.rotation.z, s1 * 0.06 if walk else 0.0, k)
	body.position.y = 0.5 + (0.0 if walk else sin(t * 2.2) * 0.008)

	var hx := 0.0
	var hy := 0.0
	var hz := 0.0
	if work:
		hx = -0.18 + swing * 0.1
	elif watch:
		hx = 0.27 + 0.08 * sin(t * 4.0)
		hz = 0.15
	elif hold:
		hz = 0.13 + (s1 * 0.05 if walk else 0.0)
		hx = 0.05
	elif walk:
		hz = s1 * 0.05
	else:
		hy = sin(t * 0.9) * 0.46 * (1.0 - greet)
		hx = 0.105 + greet * 0.28
		hz = sin(t * 0.7) * 0.06
		match kind:
			1: hz += 0.135 * sin(t * 1.9) + greet * 0.26
			2: hx += 0.21 * swing * greet
			3: hz -= 0.13 + greet * 0.1
	if p.get("mood") == "sad":
		hz = 0.17
		hy = sin(t * 1.63) * 0.29
		hx = 0.21
	else:
		hx -= nod * 0.32
	head.rotation.x = lerpf(head.rotation.x, hx, k)
	head.rotation.y = lerpf(head.rotation.y, hy, k)
	head.rotation.z = lerpf(head.rotation.z, hz, k)

	# armar: runt kartongen, i takt med benen, eller med ett redskap
	var al := 0.0
	var ar := 0.0
	var splay := 0.1
	if hold:
		al = (1.44 if handover else 1.2) + (sin(ph * 2.0) * 0.04 if walk else 0.0)
		ar = al
		splay = 0.0
	elif work:
		ar = 1.17 + swing * 0.76
		al = 0.35
	elif walk:
		al = -s1 * 0.55
		ar = s1 * 0.55
	var arm_l: Node3D = body.get_node("ArmL")
	var arm_r: Node3D = body.get_node("ArmR")
	arm_l.rotation.x = lerpf(arm_l.rotation.x, al, k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, ar, k)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, -splay, k)
	var wave := 0.0
	if greet > 0.0 and kind in [0, 3]:
		wave = greet * (2.12 + sin(t * 14.0) * 0.37)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, splay + wave, k)
	var tool: MeshInstance3D = arm_r.get_node("Tool")
	tool.visible = work
	if work:
		var job: String = p.get("job", "mine")
		if tool.get_meta("job", "") != job:
			tool.mesh = _tool(job)
			tool.set_meta("job", job)
		tool.rotation.x = -0.65 + swing * 0.11

	box.visible = hold
	if hold:
		box.position.y = 0.26 + (sin(ph * 2.0 + 0.6) * 0.012 if walk else 0.0)
		box.position.z = -0.37 - (0.048 if handover else 0.0)
		_parcel(box, p)

	# antennen svajar efter i stegen
	var ant: Node3D = head.get_node("Ant")
	ant.rotation.x = lerpf(ant.rotation.x, sin(ph * 2.0 - 0.9) * 0.28 if walk else sin(t * 1.7) * 0.05, k)
	ant.rotation.z = lerpf(ant.rotation.z, sin(ph - 0.6) * 0.18 if walk else (sin(t * 9.0 - 0.6) * 0.15 if work else 0.0), k)

	var sweat: Node3D = head.get_node("Sweat")
	sweat.visible = hold and walk
	if sweat.visible:
		for j in 3:
			var u := fposmod(t * 1.4 + j * 0.37, 1.0)
			var d: Node3D = sweat.get_node("D%d" % j)
			d.position = Vector3(0.05 + 0.1 * u + 0.03 * j, 0.06 * j + 0.16 * u - 0.3 * u * u, 0.03 * j)
			d.scale = Vector3(0.8, 1.3, 0.8) * (1.0 - u)

	# ansiktet: blinkar ibland när den är lugn
	var mood: String = p.get("mood", "idle")
	if watch and mood != "sad":
		mood = "watch"
	elif greet > 0.2:
		mood = "wink" if kind in [0, 3] else "happy"
	elif nod > 0.0 and mood != "sad":
		mood = "grin"
	elif mood == "idle" and fposmod(t, 3.7) < 0.13:
		mood = "blink"
	elif mood == "idle":
		mood = LOOKS[kind].face
	var fm: StandardMaterial3D = head.get_node("Face").material_override
	var tex := _face(mood)
	if fm.albedo_texture != tex:
		fm.albedo_texture = tex

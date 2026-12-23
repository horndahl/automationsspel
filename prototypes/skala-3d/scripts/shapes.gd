extends RefCounted
## Modeller som byggs av enkla former i stället för att läsas från en fil: kristallen, optikgrenens varor,
## slipverket, solpanelen och matarens tratt. Framåt (utgången) är -Z, som för de andra modellerna.

const B = preload("res://scripts/sim/balance.gd")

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

# ---------- ytor med struktur ----------
# Brus som läggs över färgen och som små ojämnheter i ytan, så att sten ser kornig ut, bark fårad och löv fläckiga.
# Bilden läggs på från tre håll (triplanar), så modellerna behöver ingen egen kartläggning.

static var _tex_cache := {}

## [färgbrus, ojämnheter, skala] för "rock" (sten), "bark" eller "leaf" (löv och barr).
static func _surface(kind: String) -> Array:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var fn := FastNoiseLite.new()
	fn.seed = kind.hash() % 1000
	var scale := Vector3(1.6, 1.6, 1.6)
	var dark := 0.62
	var bump := 5.0
	match kind:
		"bark":
			# utdraget på höjden: fåror längs stammen
			fn.noise_type = FastNoiseLite.TYPE_SIMPLEX
			fn.frequency = 0.05
			fn.fractal_octaves = 3
			scale = Vector3(7.0, 0.9, 7.0)
			dark = 0.5
			bump = 7.0
		"leaf":
			# små celler: bladverk och barr
			fn.noise_type = FastNoiseLite.TYPE_CELLULAR
			fn.frequency = 0.09
			fn.fractal_octaves = 2
			scale = Vector3(3.2, 3.2, 3.2)
			dark = 0.42
			bump = 9.0
		_:
			fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			fn.frequency = 0.035
			fn.fractal_octaves = 4
			scale = Vector3(2.0, 2.0, 2.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(dark, dark, dark))
	ramp.set_color(1, Color.WHITE)
	var col := NoiseTexture2D.new()
	col.width = 256
	col.height = 256
	col.seamless = true
	col.generate_mipmaps = true
	col.noise = fn
	col.color_ramp = ramp
	var nrm := NoiseTexture2D.new()
	nrm.width = 256
	nrm.height = 256
	nrm.seamless = true
	nrm.generate_mipmaps = true
	nrm.noise = fn
	nrm.as_normal_map = true
	nrm.bump_strength = bump
	_tex_cache[kind] = [col, nrm, scale]
	return _tex_cache[kind]

## Ett material med struktur. Färgen görs lite ljusare, eftersom bruset mörkar ner den.
static func _matx(col: Color, kind: String, rough := 0.9, glow := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := _mat(Color(minf(col.r * 1.22, 1.0), minf(col.g * 1.22, 1.0), minf(col.b * 1.22, 1.0)), glow, rough, metal)
	var s := _surface(kind)
	m.albedo_texture = s[0]
	m.normal_enabled = true
	m.normal_texture = s[1]
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = s[2]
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

static func _flat_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for pt in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.add_vertex(pt)

## Fasade hörn och valfri avsmalning mot ovansidan på lackerade plåtdelar.
static func chamfer(n: Node3D, mat: Material, w: float, d: float, z: float, low: float, high: float, bevel: float, taper := 0.0) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, chamfer_arrays(w, d, z, low, high, bevel, taper))
	_part(n, mesh, mat, Vector3.ZERO)

static func chamfer_arrays(w: float, d: float, z: float, low: float, high: float, bevel: float, taper := 0.0) -> Array:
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
		_flat_face(st, rings[0][i], rings[0][j], rings[1][j], rings[1][i])
	for i in [1, 3, 5]:
		_flat_face(st, rings[1][0], rings[1][i], rings[1][i+1], rings[1][i+2])
		_flat_face(st, rings[0][0], rings[0][i+2], rings[0][i+1], rings[0][i])
	# Indexera även de fasade delarna så de kan slås ihop med lådor av samma material.
	st.index()
	return st.commit_to_arrays()

## `caps` false hoppar över lock och botten: de syns ändå inte på stammar, grenar, grankransar och kristaller.
static func _cyl(r_top: float, r_bot: float, h: float, seg := 16, caps := true) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.cap_top = caps
	c.cap_bottom = caps
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 0 # sidorna är plana, så inga extra ringar behövs
	return c

# En tunn cylindervägg försvinner sedd rakt framifrån och halva ringen
# blir osynlig från sidan. Ventilratt och fläktkåpa har en rund profil.
static func _rim(radius: float, thickness: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = radius - thickness
	m.outer_radius = radius + thickness
	m.rings = 16
	m.ring_segments = 6
	return m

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
	_part(piv, _cyl(r, r * 0.8, h * 0.62, 6, false), mat, Vector3(0, h * 0.31, 0))
	_part(piv, _cyl(0.0, r, h * 0.38, 6, false), mat, Vector3(0, h * 0.81, 0))

## Ett stenblock eller en lövklunga: en boll av små plana ytor där hörnen är indragna eller utskjutna.
## `size` är halva måtten. Samma `seed` ger samma form. Stora block delas finare (80 ytor), små får 20.
static func _rock_mesh(seed: int, size: Vector3, detail := -1, rough := 0.2) -> ArrayMesh:
	if detail < 0:
		detail = 1 if maxf(size.x, maxf(size.y, size.z)) >= 0.16 else 0
	var g := (1.0 + sqrt(5.0)) / 2.0
	var pts := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	for i in pts.size():
		pts[i] = pts[i].normalized()
	var faces := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	for d in detail:
		# varje triangel blir fyra: nya hörn mitt på kanterna, utskjutna till klotet
		var mid := {}
		var next := []
		for f in range(0, faces.size(), 3):
			var tri := [faces[f], faces[f + 1], faces[f + 2]]
			var m := []
			for e in 3:
				var i0: int = tri[e]
				var i1: int = tri[(e + 1) % 3]
				var key := Vector2i(mini(i0, i1), maxi(i0, i1))
				if not mid.has(key):
					mid[key] = pts.size()
					pts.append(((pts[i0] + pts[i1]) * 0.5).normalized())
				m.append(mid[key])
			next.append_array([tri[0], m[0], m[2], tri[1], m[1], m[0], tri[2], m[2], m[1], m[0], m[1], m[2]])
		faces = next
	# ojämnheten följer hörnets riktning, så att grannytor delar hörn och blocket hänger ihop
	var out := []
	var sd := float(seed)
	for p in pts:
		var q: Vector3 = p
		var k := 0.5 * sin(q.x * 3.1 + sd * 1.7) * sin(q.y * 2.7 + sd * 0.9) + 0.3 * sin(q.z * 5.3 + sd * 2.3) + 0.2 * sin((q.x + q.y) * 7.9 + sd * 3.1)
		out.append(q * (0.92 + rough * k) * size)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in range(0, faces.size(), 3):
		var a: Vector3 = out[faces[f]]
		var b: Vector3 = out[faces[f + 2]]
		var c: Vector3 = out[faces[f + 1]]
		var n := (c - a).cross(b - a).normalized()
		if n.dot(a + b + c) < 0.0:
			n = -n
			var tmp := b
			b = c
			c = tmp
		for v in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

## En grankrans: en kjol av grenar där varannan spets sticker ut och hänger lite, så att kanten blir taggig.
static func _skirt_mesh(r: float, h: float, points: int, seed: int) -> ArrayMesh:
	var top := Vector3(0, h, 0)
	var rim := []
	for i in points * 2:
		var a := PI * i / points + 0.2 * sin(seed * 1.3 + i * 2.1)
		var tip: bool = i % 2 == 0
		var rr := r * (1.0 + 0.12 * sin(seed + i * 1.9)) if tip else r * 0.58
		rim.append(Vector3(cos(a) * rr, -0.1 * h if tip else 0.16 * h, sin(a) * rr))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		# samma ordning som i _rock_mesh: normalen är (tredje - första) × (andra - första), och den ska peka uppåt
		var v2 := a
		var v3 := b
		var n := (v3 - top).cross(v2 - top).normalized()
		if n.y < 0.0:
			n = -n
			v2 = b
			v3 = a
		for v in [top, v2, v3]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

static func _rock(parent: Node3D, mat: Material, pos: Vector3, size: Vector3, seed: int, rot := Vector3.ZERO, detail := -1, rough := 0.2) -> void:
	_part(parent, _rock_mesh(seed, size, detail, rough), mat, pos, rot)

## En gren eller stam från `a` till `b`.
static func _limb(parent: Node3D, mat: Material, a: Vector3, b: Vector3, r0: float, r1: float, seg := 5) -> void:
	var d := b - a
	var piv := Node3D.new()
	piv.position = a
	if absf(d.normalized().dot(Vector3.UP)) < 0.999:
		piv.quaternion = Quaternion(Vector3.UP, d.normalized())
	parent.add_child(piv)
	_part(piv, _cyl(r1, r0, d.length(), seg, false), mat, Vector3(0, d.length() / 2.0, 0))

## Rötter som breder ut sig från stammens fot.
static func _roots(n: Node3D, mat: Material, r: float, count: int, seed: int) -> void:
	for i in count:
		var a := TAU * i / count + 0.5 * sin(seed + i * 1.7)
		_limb(n, mat, Vector3(cos(a) * r * 0.5, r * 1.1, sin(a) * r * 0.5), Vector3(cos(a) * r * 2.6, -0.02, sin(a) * r * 2.6), r * 0.55, r * 0.18, 4)

## En lövkrona: flera mindre klungor runt en mitt, i ett par gröna, så att kronan inte blir en enda klump.
static func _crown(n: Node3D, mats: Array, c: Vector3, r: float, count: int, seed: int, flat := 0.8) -> void:
	# mitten och varannan klunga är fint delade och taggiga som bladverk; de andra är enklare och sitter bakom
	_rock(n, mats[0], c, Vector3(r * 0.6, r * 0.5 * flat, r * 0.58), seed, Vector3.ZERO, 1, 0.42)
	for i in count:
		var a := TAU * i / count + 0.6 * sin(seed * 0.7 + i * 2.3)
		var up := 0.34 * sin(seed + i * 1.9)
		var rr := r * (0.34 + 0.1 * sin(seed * 1.1 + i * 3.1))
		_rock(n, mats[(i + 1) % mats.size()], c + Vector3(cos(a) * r * 0.56, r * up * flat, sin(a) * r * 0.56), Vector3(rr, rr * flat * 0.85, rr), seed + 1 + i,
			Vector3(0, a, 0), 1 if i % 2 == 0 else 0, 0.42)

## Träd, buskar, stubbar, timmer och stenar. Träden är ungefär två rutor höga här; skogen skalar dem större
## och dungarna mindre. Ytorna har struktur: fårad bark, fläckigt bladverk och kornig sten.
static func _plant_model(n: Node3D, name: String) -> void:
	var bark := _matx(Color("6b4a32"), "bark", 0.95)
	var bark_red := _matx(Color("a5683f"), "bark", 0.9)
	var wood := _mat(Color("d9b98a"), 0.0, 0.85)
	var g_dark := _matx(Color("214938"), "leaf")
	var g_mid := _matx(Color("306747"), "leaf")
	var g_top := _matx(Color("588850"), "leaf")
	var g_blue := _matx(Color("2a5752"), "leaf")
	var leaf := _matx(Color("558337"), "leaf", 0.85)
	var leaf2 := _matx(Color("7ba63c"), "leaf", 0.85)
	var leaf_y := _matx(Color("b1bc48"), "leaf", 0.85)
	match name:
		"trad_gran_a", "trad_gran_b":
			# gran: många grenkransar med taggig kant som blir smalare uppåt, mörkare längst ner
			var b := name.ends_with("_b")
			var tiers := 8 if b else 7
			var wide := 0.5 if b else 0.66
			var mats := [g_blue, g_dark, g_blue, g_mid, g_dark, g_mid, g_top, g_top] if b else [g_dark, g_mid, g_dark, g_mid, g_dark, g_top, g_top]
			_limb(n, bark, Vector3.ZERO, Vector3(0.01, 0.75, 0), 0.11, 0.07, 6)
			_roots(n, bark, 0.06, 4, 3)
			var y := 0.36
			for i in tiers:
				var k := float(i) / (tiers - 1)
				var r := lerpf(wide, 0.13, pow(k, 0.85))
				var h := lerpf(0.5, 0.36, k)
				_part(n, _skirt_mesh(r, h, 6 if i < tiers - 2 else 5, i + (11 if b else 0)), mats[i], Vector3(0.015 * sin(i * 2.1), y, 0.015 * cos(i * 1.7)), Vector3(0, i * 0.7, 0))
				y += h * (0.56 if b else 0.52)
		"trad_tall":
			# tall: hög, rödbrun stam som kröker lite, med kronan högt upp och ett par torra grenstumpar
			_limb(n, bark_red, Vector3(0, 0, 0), Vector3(0.07, 0.9, -0.02), 0.115, 0.085, 6)
			_limb(n, bark_red, Vector3(0.07, 0.88, -0.02), Vector3(0.03, 1.7, 0.03), 0.085, 0.05, 6)
			_roots(n, bark_red, 0.065, 4, 5)
			_limb(n, bark_red, Vector3(0.06, 0.95, 0), Vector3(0.34, 1.14, 0.1), 0.03, 0.012, 4)
			_limb(n, bark_red, Vector3(0.05, 1.2, 0), Vector3(-0.26, 1.42, -0.12), 0.03, 0.012, 4)
			_limb(n, bark_red, Vector3(0.04, 1.45, 0.02), Vector3(0.3, 1.75, -0.2), 0.035, 0.015, 4)
			_crown(n, [g_dark, g_mid, g_top], Vector3(0.04, 1.86, 0.0), 0.62, 4, 51, 0.55)
			_rock(n, g_top, Vector3(0.02, 2.14, 0.02), Vector3(0.26, 0.15, 0.24), 57)
		"trad_torr":
			# en torrfura: grå stam med kala grenar
			var grey := _matx(Color("8b8780"), "bark", 0.95)
			_limb(n, grey, Vector3(0, 0, 0), Vector3(-0.03, 0.8, 0.03), 0.1, 0.065, 6)
			_limb(n, grey, Vector3(-0.03, 0.78, 0.03), Vector3(-0.06, 1.55, 0.02), 0.065, 0.02, 5)
			_roots(n, grey, 0.055, 3, 9)
			_limb(n, grey, Vector3(-0.02, 0.7, 0.02), Vector3(0.36, 1.05, 0.1), 0.035, 0.01, 4)
			_limb(n, grey, Vector3(0.2, 0.9, 0.06), Vector3(0.3, 1.25, -0.08), 0.015, 0.006, 3)
			_limb(n, grey, Vector3(-0.03, 0.95, 0.03), Vector3(-0.4, 1.3, -0.08), 0.03, 0.01, 4)
			_limb(n, grey, Vector3(-0.04, 1.2, 0.03), Vector3(0.14, 1.55, -0.26), 0.025, 0.008, 4)
			_rock(n, grey, Vector3(0.14, 0.05, 0.12), Vector3(0.09, 0.05, 0.08), 55)
		"trad_bjork_a", "trad_bjork_b":
			# björk: vit stam med svarta märken och en ljus, luftig krona av många små klungor
			var b := name.ends_with("_b")
			var white := _matx(Color("ebe8de"), "bark", 0.8)
			var mark := _mat(Color("2a2a2c"), 0.0, 0.9)
			var tops := [Vector3(0.05, 1.45, 0.0)] if not b else [Vector3(-0.2, 1.35, 0.05), Vector3(0.24, 1.2, -0.06)]
			_roots(n, white, 0.045, 3, 13)
			for ti in tops.size():
				var top: Vector3 = tops[ti]
				var knee := top * 0.5 + Vector3(0.04 * (1 - ti * 2), 0, 0.03)
				_limb(n, white, Vector3(0, 0, 0), knee, 0.085 if not b else 0.065, 0.06 if not b else 0.048, 6)
				_limb(n, white, knee, top, 0.06 if not b else 0.048, 0.03, 6)
				for i in 5:
					var k := 0.14 + i * 0.17
					var p: Vector3 = knee * (k / 0.5) if k < 0.5 else knee.lerp(top, (k - 0.5) / 0.5)
					var ang := i * 1.9 + ti
					_part(n, _box(0.07 - k * 0.03, 0.022, 0.02), mark, p + Vector3(cos(ang), 0, sin(ang)) * (0.078 - k * 0.04), Vector3(0, -ang + PI / 2, 0))
				_limb(n, white, top * 0.8, top + Vector3(0.3, 0.1, 0.12), 0.02, 0.008, 3)
				_limb(n, white, top * 0.72, top + Vector3(-0.28, 0.06, -0.14), 0.02, 0.008, 3)
				# Ljus topp, hängande grenar och skuggblad längre ner på stammen.
				var radius := 0.66 if not b else 0.54
				_crown(n, [leaf, leaf2, leaf_y if ti == 0 else leaf, leaf2], top + Vector3(0, 0.22, 0), radius, 4 if not b else 3, 60 + ti * 7 + (20 if b else 0), 1.07)
				_rock(n, leaf_y if ti == 0 else leaf2, top + Vector3(0.06, 0.58, 0), Vector3(0.29, 0.235, 0.26), 74 + ti, Vector3.ZERO, 0, 0.32)
				for k in (0 if b else 3):
					var off := Vector3.RIGHT.rotated(Vector3.UP, 2.094 * k + ti) * radius * 0.55
					_rock(n, leaf if k != ti else leaf2, top + off - Vector3.UP * 0.07, Vector3(0.22, 0.25, 0.19), 76 + k, Vector3.ZERO, 0, 0.38)
		"trad_lov":
			# ett brett lövträd: grov stam som delar sig, och en stor krona i tre gröna
			var oak := _matx(Color("54402f"), "bark", 0.95)
			var c1 := _matx(Color("4a9440"), "leaf")
			var c2 := _matx(Color("5eaa49"), "leaf")
			var c3 := _matx(Color("3d8139"), "leaf")
			_limb(n, oak, Vector3(0, 0, 0), Vector3(0.02, 0.8, 0), 0.17, 0.12, 7)
			_roots(n, oak, 0.1, 5, 17)
			_limb(n, oak, Vector3(0.02, 0.75, 0), Vector3(0.4, 1.3, 0.1), 0.09, 0.04)
			_limb(n, oak, Vector3(0.02, 0.75, 0), Vector3(-0.36, 1.25, -0.16), 0.09, 0.04)
			_limb(n, oak, Vector3(0.02, 0.78, 0), Vector3(0.0, 1.4, 0.32), 0.07, 0.03)
			_crown(n, [c1, c2, c3, c2], Vector3(0.0, 1.58, 0.04), 0.86, 6, 71, 0.72)
			_rock(n, c2, Vector3(-0.06, 1.98, -0.04), Vector3(0.34, 0.2, 0.32), 79)
		"vaxt_buske", "vaxt_barbuske":
			var berry := name == "vaxt_barbuske"
			var ga := _matx(Color("3f8a3c"), "leaf")
			var gb := _matx(Color("57a544"), "leaf")
			_crown(n, [ga, gb, ga], Vector3(0, 0.2, 0), 0.4, 3, 81 + int(berry), 0.9)
			_limb(n, _matx(Color("5a4330"), "bark"), Vector3(0, 0, 0), Vector3(0.02, 0.14, 0.0), 0.03, 0.02, 4)
			if berry:
				# röda bär som sticker fram ur bladverket
				var red := _mat(Color("d8344a"), 0.25, 0.4)
				for i in 7:
					var a := i * 0.9 + 0.3
					var rr := 0.34 if i % 2 == 0 else 0.24
					_rock(n, red, Vector3(cos(a) * rr, 0.2 + 0.16 * sin(i * 1.7), sin(a) * rr * 0.95), Vector3(0.032, 0.032, 0.032), 90 + i)
		"vaxt_stubbe":
			# en stubbe med årsringar, rötter och ett par flugsvampar
			_part(n, _cyl(0.19, 0.25, 0.26, 9, false), bark, Vector3(0, 0.13, 0))
			_part(n, _cyl(0.19, 0.19, 0.02, 9), wood, Vector3(0, 0.265, 0))
			_part(n, _cyl(0.12, 0.12, 0.022, 9), _mat(Color("c9a673"), 0.0, 0.85), Vector3(0.01, 0.268, 0.01))
			_part(n, _cyl(0.05, 0.05, 0.024, 7), _mat(Color("b08d5c"), 0.0, 0.85), Vector3(0.015, 0.27, 0.012))
			_roots(n, bark, 0.11, 5, 23)
			var stem := _mat(Color("f1ead8"), 0.0, 0.8)
			var cap := _mat(Color("d83a2c"), 0.0, 0.5)
			for m in [[Vector3(0.3, 0, 0.14), 1.0], [Vector3(0.36, 0, -0.02), 0.7], [Vector3(-0.26, 0, 0.2), 0.55]]:
				var p: Vector3 = m[0]
				var sc: float = m[1]
				_part(n, _cyl(0.018 * sc, 0.024 * sc, 0.11 * sc, 5, false), stem, p + Vector3(0, 0.055 * sc, 0))
				_part(n, _cyl(0.012 * sc, 0.075 * sc, 0.05 * sc, 7, false), cap, p + Vector3(0, 0.13 * sc, 0))
			_rock(n, _matx(Color("4f8a3e"), "leaf"), Vector3(-0.12, 0.27, -0.1), Vector3(0.08, 0.025, 0.07), 29)
		"vaxt_timmer":
			# en liten trave timmer: tre stockar med ljusa ändar och årsringar
			for l in [[Vector3(0, 0.11, -0.12), 0.0], [Vector3(0, 0.11, 0.12), 0.06], [Vector3(0.02, 0.3, 0.0), -0.05]]:
				var p: Vector3 = l[0]
				var yaw: float = l[1]
				var piv := Node3D.new()
				piv.position = p
				piv.rotation = Vector3(0, yaw, PI / 2)
				n.add_child(piv)
				_part(piv, _cyl(0.11, 0.11, 0.86, 8, false), bark, Vector3.ZERO)
				_part(piv, _cyl(0.1, 0.1, 0.875, 8), wood, Vector3.ZERO)
				_part(piv, _cyl(0.055, 0.055, 0.885, 7), _mat(Color("c19c68"), 0.0, 0.85), Vector3.ZERO)
			_rock(n, bark, Vector3(0.3, 0.03, 0.3), Vector3(0.07, 0.03, 0.05), 97)
		"sten_a", "sten_b":
			# ett flyttblock med småsten runt om och mossa på ovansidan
			var b := name.ends_with("_b")
			var s1 := _matx(Color("a59d91"), "rock")
			var s2 := _matx(Color("817c7a"), "rock")
			var moss := _matx(Color("687833"), "leaf")
			# Lav på ett lågt, kluvet block. Malm har i stället blanka kristaller.
			var lichen := _matx(Color("a4aa77"), "rock")
			_rock(n, lichen, Vector3(-0.15, 0.29 if b else 0.38, 0.12), Vector3(0.104, 0.052, 0.095), 112, Vector3.ZERO, 0)
			_rock(n, s2, Vector3(-0.19, 0.068, 0.09), Vector3(0.24, 0.129, 0.235), 113)
			if b:
				_rock(n, s2, Vector3(-0.1, 0.16, 0.0), Vector3(0.3, 0.22, 0.26), 101, Vector3(0, 0.5, 0.1))
				_rock(n, s1, Vector3(0.22, 0.12, 0.12), Vector3(0.2, 0.16, 0.2), 102)
				_rock(n, moss, Vector3(-0.12, 0.33, -0.02), Vector3(0.16, 0.04, 0.14), 103)
				_rock(n, s1, Vector3(0.05, 0.05, -0.3), Vector3(0.09, 0.06, 0.08), 104)
			else:
				_rock(n, s1, Vector3(0, 0.2, 0), Vector3(0.38, 0.28, 0.33), 105, Vector3(0.1, 0.2, 0))
				_rock(n, moss, Vector3(0.05, 0.42, -0.04), Vector3(0.2, 0.05, 0.17), 106)
				_rock(n, s2, Vector3(-0.34, 0.08, 0.2), Vector3(0.13, 0.1, 0.12), 107)
				_rock(n, s2, Vector3(0.32, 0.06, -0.2), Vector3(0.1, 0.07, 0.09), 108)
				_rock(n, s1, Vector3(0.2, 0.04, 0.32), Vector3(0.06, 0.04, 0.06), 109)

## Malmrutans sten, i två varianter per sort (a och b). Den står på en ruta och är upp till en ruta bred.
static func _ore(n: Node3D, kind: String, b: bool) -> void:
	var s := 40 if b else 0 # varianten b har andra former
	var sx := -1.0 if b else 1.0
	match kind:
		"bauxit":
			# Järnröd, skiktad lera med ljusa brottytor och små rundade korn.
			var base := _matx(Color("68383a"), "rock")
			var clay := _matx(Color("ad4830" if b else "b14d32"), "rock")
			var rust := _matx(Color("d16a38" if b else "cc5932"), "rock")
			var vein := _mat(Color("e5b68d"), 0.0, 0.8)
			var tilt := Vector3(0.13, sx * 0.2, sx * 0.19)
			_rock(n, base, Vector3(0, 0.13, 0), Vector3(0.4, 0.22, 0.33), 68 + s, tilt, 1)
			_rock(n, clay, Vector3(-sx * 0.05, 0.27, -0.02), Vector3(0.32, 0.19, 0.28), 70 + s, tilt, 1)
			_rock(n, vein, Vector3(-sx * 0.074, 0.35 if b else 0.32, -0.04), Vector3(0.25, 0.027, 0.235), 71 + s, tilt, 0)
			_rock(n, rust, Vector3(-sx * 0.09, 0.40 if b else 0.36, -0.035), Vector3(0.24, 0.135 if b else 0.097, 0.208), 72 + s, tilt, 0)
			for i in 8:
				var a := i * 2.4 + (0.25 if b else 0.0)
				var r := 0.075 + 0.024 * sin(a)
				var edge := 0.39 if i % 2 == 0 else 0.25
				_rock(n, vein if i == 3 else (rust if i % 3 == 0 else clay), Vector3(cos(a) * edge, 0.055 if i % 2 == 0 else 0.24, sin(a) * edge), Vector3(r, r, r), 75 + i + s)
		"litium":
			# Ljus gångbergart med en solfjäder av prismor, igenkännbar också på avstånd.
			var slate := _matx(Color("456565"), "rock")
			var salt := _matx(Color("c4dacc"), "rock")
			var mint := _mat(Color("46e4ba"), 0.13, 0.27, 0.18)
			var jade := _mat(Color("13a28f"), 0.03, 0.36, 0.12)
			_rock(n, slate, Vector3(0, 0.1, 0), Vector3(0.38, 0.19, 0.35), 84 + s)
			_rock(n, salt, Vector3(0.04 * sx, 0.17, 0.02), Vector3(0.31, 0.2, 0.31), 85 + s)
			for i in 5:
				var a := i * 2.4
				var f := i * 0.052
				_crystal(n, mint if i % 2 == 0 else jade, Vector3(f * cos(a), 0.14, f * sin(a)), 0.106 - f * 0.18, 0.59 - f, Vector3(sin(a) * 3 * f, a, -sx * (0.14 + cos(a) * 3 * f)))
				_rock(n, salt if i % 2 == 0 else jade, Vector3(cos(a) * 0.345, 0.06, sin(a) * 0.36), Vector3(0.1, 0.095, 0.08), 92 + s + i)
		"metall":
			# grå berggrund med blanka järnklumpar som sticker fram
			var stone := _matx(Color("6c6e74"), "rock", 0.9)
			var stone2 := _matx(Color("585a61"), "rock", 0.9)
			var iron := _mat(Color("cfd6e0"), 0.0, 0.22, 0.9)
			var rust := _matx(Color("9a5b3c"), "rock", 0.8)
			_rock(n, stone, Vector3(0.02 * sx, 0.17, 0.0), Vector3(0.34, 0.26, 0.3), 1 + s, Vector3(0, 0.6 * sx, 0))
			_rock(n, stone2, Vector3(-0.27 * sx, 0.1, 0.2), Vector3(0.17, 0.14, 0.16), 2 + s)
			_rock(n, stone2, Vector3(0.3 * sx, 0.08, -0.2), Vector3(0.13, 0.11, 0.14), 3 + s)
			_rock(n, iron, Vector3(0.1 * sx, 0.36, 0.06), Vector3(0.13, 0.1, 0.12), 4 + s, Vector3(0.3, 0, 0.2))
			_rock(n, iron, Vector3(-0.13 * sx, 0.27, -0.12), Vector3(0.1, 0.09, 0.1), 5 + s)
			_rock(n, iron, Vector3(0.24 * sx, 0.2, 0.18), Vector3(0.08, 0.07, 0.08), 6 + s)
			_rock(n, rust, Vector3(-0.02, 0.3, 0.2 * sx), Vector3(0.09, 0.05, 0.08), 7 + s)
			_rock(n, stone, Vector3(0.05, 0.04, 0.36 * sx), Vector3(0.07, 0.05, 0.07), 8 + s)
			# små blänk av järn i stenen och på marken
			for i in 5:
				var a := i * 1.3 + (0.6 if b else 0.0)
				_rock(n, iron, Vector3(cos(a) * 0.26, 0.12 + 0.1 * sin(i * 2.1), sin(a) * 0.24), Vector3(0.035, 0.03, 0.035), 110 + i + s)
		"koppar":
			# brun sten med rödgula kopparklumpar och ärgad, grön hinna
			var stone := _matx(Color("6e5a4c"), "rock", 0.9)
			var stone2 := _matx(Color("5a483d"), "rock", 0.9)
			var copper := _mat(Color("e58a42"), 0.0, 0.28, 0.85)
			var patina := _matx(Color("3fae93"), "rock", 0.75)
			_rock(n, stone, Vector3(-0.03 * sx, 0.16, 0.02), Vector3(0.33, 0.24, 0.31), 11 + s, Vector3(0, 1.1 * sx, 0))
			_rock(n, stone2, Vector3(0.28 * sx, 0.09, 0.22), Vector3(0.16, 0.13, 0.15), 12 + s)
			_rock(n, stone2, Vector3(-0.3 * sx, 0.07, -0.18), Vector3(0.12, 0.1, 0.13), 13 + s)
			_rock(n, copper, Vector3(0.12 * sx, 0.32, -0.08), Vector3(0.14, 0.1, 0.12), 14 + s, Vector3(0.2, 0.4, 0))
			_rock(n, copper, Vector3(-0.15 * sx, 0.28, 0.12), Vector3(0.1, 0.09, 0.1), 15 + s)
			_rock(n, copper, Vector3(0.3 * sx, 0.2, 0.14), Vector3(0.07, 0.06, 0.07), 16 + s)
			_rock(n, patina, Vector3(-0.05 * sx, 0.36, -0.02), Vector3(0.12, 0.035, 0.1), 17 + s)
			_rock(n, patina, Vector3(0.2 * sx, 0.14, -0.26), Vector3(0.08, 0.03, 0.07), 18 + s)
			_rock(n, copper, Vector3(-0.08, 0.04, 0.37 * sx), Vector3(0.06, 0.045, 0.06), 19 + s)
			for i in 5:
				var a := i * 1.25 + (0.5 if b else 0.0)
				_rock(n, copper if i % 2 == 0 else patina, Vector3(cos(a) * 0.27, 0.1 + 0.12 * sin(i * 1.9), sin(a) * 0.25), Vector3(0.04, 0.03, 0.035), 120 + i + s)
		"kisel":
			# ljus kvarts med blåa, svagt lysande kiselskärvor
			var stone := _matx(Color("8d93a0"), "rock", 0.85)
			var quartz := _matx(Color("e4e9f2"), "rock", 0.3)
			var blue := _mat(Color("7f95ff"), 0.35, 0.2)
			var blue2 := _mat(Color("5a74e8"), 0.25, 0.2)
			_rock(n, stone, Vector3(0.0, 0.13, 0.03 * sx), Vector3(0.33, 0.2, 0.3), 21 + s, Vector3(0, 0.3 * sx, 0))
			_rock(n, stone, Vector3(-0.28 * sx, 0.08, -0.2), Vector3(0.14, 0.11, 0.14), 22 + s)
			_rock(n, quartz, Vector3(0.26 * sx, 0.1, 0.22), Vector3(0.11, 0.1, 0.1), 23 + s)
			_rock(n, quartz, Vector3(-0.2 * sx, 0.24, 0.14), Vector3(0.08, 0.07, 0.08), 24 + s)
			_crystal(n, blue, Vector3(0.04 * sx, 0.2, -0.02), 0.085, 0.4, Vector3(0.15, 0, -0.2 * sx))
			_crystal(n, blue2, Vector3(0.18 * sx, 0.16, -0.12), 0.06, 0.28, Vector3(-0.3, 0, -0.55 * sx))
			_crystal(n, blue, Vector3(-0.12 * sx, 0.18, -0.14), 0.055, 0.26, Vector3(-0.4, 0, 0.45 * sx))
			_crystal(n, blue2, Vector3(0.0, 0.16, 0.2), 0.05, 0.22, Vector3(0.6, 0, 0.1 * sx))
			_crystal(n, blue, Vector3(-0.24 * sx, 0.1, 0.02), 0.035, 0.16, Vector3(0.1, 0, 0.8 * sx))
			_crystal(n, blue2, Vector3(0.3 * sx, 0.08, 0.06), 0.03, 0.14, Vector3(-0.2, 0, -0.9 * sx))
			_crystal(n, blue, Vector3(0.1 * sx, 0.06, 0.34), 0.028, 0.12, Vector3(0.8, 0, 0.0))
		"is":
			# kantiga isblock, blåvita och halvblanka, i en driva av snö
			var snow := _mat(Color("b9c2cc"), 0.0, 0.9)
			var ice := _mat(Color("5fb4dc"), 0.0, 0.15, 0.1)
			var ice2 := _mat(Color("8fd0ec"), 0.0, 0.2, 0.1)
			_part(n, _cyl(0.38, 0.46, 0.06, 9), snow, Vector3(0, 0.03, 0))
			_crystal(n, ice, Vector3(-0.02 * sx, 0.05, 0.0), 0.2, 0.5, Vector3(0.08, 0.3 * sx, -0.1))
			_crystal(n, ice2, Vector3(0.24 * sx, 0.05, 0.14), 0.13, 0.34, Vector3(0.15, 0.6, -0.4))
			_crystal(n, ice, Vector3(-0.24 * sx, 0.05, -0.12), 0.12, 0.3, Vector3(-0.2, 0.2, 0.45))
			_crystal(n, ice2, Vector3(0.04, 0.05, 0.28 * sx), 0.09, 0.22, Vector3(0.5, 0, 0.1))
			_crystal(n, ice, Vector3(-0.1, 0.05, -0.28 * sx), 0.08, 0.2, Vector3(-0.5, 0, -0.1))
			_rock(n, snow, Vector3(0.3 * sx, 0.07, -0.22), Vector3(0.12, 0.07, 0.11), 141 + s)
			_rock(n, snow, Vector3(-0.3 * sx, 0.06, 0.24), Vector3(0.1, 0.06, 0.1), 142 + s)
		"kol":
			# svarta, blanka kolstycken i en hög, på en bädd av kolstybb
			var dust := _matx(Color("1b1c20"), "rock", 0.95)
			var coal := _matx(Color("17181c"), "rock", 0.32)
			var coal2 := _matx(Color("2a2b31"), "rock", 0.45)
			_part(n, _cyl(0.4, 0.46, 0.05, 9), dust, Vector3(0, 0.025, 0))
			_rock(n, coal, Vector3(0.0, 0.16, 0.0), Vector3(0.28, 0.2, 0.25), 31 + s, Vector3(0.2, 0.7 * sx, 0))
			_rock(n, coal2, Vector3(0.24 * sx, 0.11, 0.16), Vector3(0.16, 0.13, 0.15), 32 + s, Vector3(0, 0.4, 0.3))
			_rock(n, coal, Vector3(-0.24 * sx, 0.1, -0.14), Vector3(0.15, 0.12, 0.16), 33 + s)
			_rock(n, coal2, Vector3(-0.1 * sx, 0.32, 0.06), Vector3(0.13, 0.1, 0.12), 34 + s, Vector3(0.4, 0, 0.2))
			_rock(n, coal, Vector3(0.12 * sx, 0.3, -0.12), Vector3(0.1, 0.09, 0.1), 35 + s)
			_rock(n, coal, Vector3(0.05, 0.06, 0.34 * sx), Vector3(0.08, 0.06, 0.08), 36 + s)
			_rock(n, coal2, Vector3(-0.3, 0.05, 0.22 * sx), Vector3(0.06, 0.05, 0.06), 37 + s)
			# blanka brottytor som fångar ljuset
			var shine := _mat(Color("3a3c46"), 0.0, 0.12, 0.3)
			for i in 4:
				var a := i * 1.6 + (0.7 if b else 0.0)
				_rock(n, shine, Vector3(cos(a) * 0.2, 0.2 + 0.1 * sin(i * 2.3), sin(a) * 0.18), Vector3(0.05, 0.035, 0.045), 130 + i + s)
		"kristall":
			# en klunga violetta kristaller på en mörk stenfot, med småskärvor runt om
			var foot := _matx(Color("5d5868"), "rock", 0.85)
			var violet := _mat(Color("b47cff"), 0.55, 0.25)
			var violet2 := _mat(Color("8a5cf0"), 0.4, 0.25)
			var pale := _mat(Color("e3ccff"), 0.7, 0.2)
			_rock(n, foot, Vector3(0, 0.07, 0), Vector3(0.36, 0.1, 0.33), 41 + s, Vector3(0, 0.5 * sx, 0))
			_rock(n, foot, Vector3(0.28 * sx, 0.06, -0.22), Vector3(0.1, 0.07, 0.1), 42 + s)
			if b:
				_crystal(n, violet2, Vector3(-0.05, 0.08, 0.02), 0.13, 0.78, Vector3(-0.06, 0, 0.1))
				_crystal(n, violet, Vector3(0.17, 0.07, 0.1), 0.09, 0.5, Vector3(0.2, 0.4, -0.45))
				_crystal(n, pale, Vector3(-0.22, 0.07, -0.1), 0.07, 0.36, Vector3(-0.3, 0, 0.55))
				_crystal(n, violet, Vector3(0.05, 0.07, -0.24), 0.075, 0.34, Vector3(-0.6, 0, -0.15))
				_crystal(n, violet2, Vector3(-0.12, 0.07, 0.25), 0.06, 0.27, Vector3(0.6, 0, 0.3))
				_crystal(n, pale, Vector3(0.27, 0.06, -0.08), 0.045, 0.2, Vector3(-0.2, 0, -0.75))
			else:
				_crystal(n, violet, Vector3(0, 0.08, 0), 0.11, 0.62, Vector3(0.08, 0, -0.06))
				_crystal(n, violet2, Vector3(0.2, 0.06, 0.06), 0.085, 0.42, Vector3(0.1, 0.5, -0.5))
				_crystal(n, violet, Vector3(-0.2, 0.06, -0.04), 0.08, 0.38, Vector3(-0.15, 0, 0.5))
				_crystal(n, violet2, Vector3(0.02, 0.06, 0.22), 0.07, 0.3, Vector3(0.55, 0, 0.1))
				_crystal(n, pale, Vector3(-0.05, 0.06, -0.22), 0.065, 0.28, Vector3(-0.55, 0, -0.1))
				_crystal(n, pale, Vector3(-0.27, 0.06, 0.18), 0.04, 0.18, Vector3(0.3, 0, 0.7))

const NAMES := ["central", "raffinaderi", "laddare", "power_batteribank", "item_is", "item_manlandare", "slutmontering", "item_ved", "ore_kristall", "item_kristall", "item_lins", "item_laser", "item_navigator", "slipverk", "power_sol", "power_vedpanna", "funnel",
	"item_savskott", "item_savbark", "item_harts", "plantskola", "odling", "savtrad",
	"ror", "rorbro", "tank", "pump", "post", "extraktor", "destillator", "power_biokraft",
	"smaltare", "fraktionator", "spjalkare", "ventil", "tappverk", "item_drivcell", "skordare"]

static func has(name: String) -> bool:
	return name in NAMES or name in CARGO or name.begins_with("malm_") or name in PLANTS

const PLANTS := ["trad_gran_a", "trad_gran_b", "trad_tall", "trad_torr", "trad_bjork_a", "trad_bjork_b", "trad_lov",
	"vaxt_buske", "vaxt_barbuske", "vaxt_stubbe", "vaxt_timmer", "sten_a", "sten_b"]

# ---------- vätskespårets byggnader ----------
# Rör, tankar och maskiner byggs av många små delar. De fasta delarna slås ihop till ett nät per material
# (_bake), och varje form byggs bara en gång och kopieras sedan, så att detaljerna inte kostar ritanrop.

const FLUID_SHAPES := ["ror", "rorbro", "tank", "pump", "post", "extraktor", "destillator", "smaltare",
	"fraktionator", "spjalkare", "ventil", "tappverk", "power_biokraft", "skordare", "raffinaderi", "laddare", "power_batteribank"]
# Återanvänd både nät och material. Rörliga delar får egen transform i varje kopia.
const WORKSHOP_SHAPES := ["slutmontering", "slipverk", "plantskola", "power_sol", "funnel", "odling", "power_vedpanna"]
static var _templates := {}

## Mallarna hör inte till något träd, så de frias för hand när spelet stängs.
static func free_templates() -> void:
	for t in _templates.values():
		t.free()
	_templates.clear()

## Slår ihop delarna som inte rör sig till ett nät per material. Delar med eget namn (Fluid, Tank) lämnas,
## och grupperna (Spin, Glow) slås ihop var för sig.
static func _bake(root: Node3D) -> void:
	var groups: Array = [root]
	for c in root.get_children():
		if c is Node3D and not (c is MeshInstance3D):
			groups.append(c)
	for g in groups:
		var tools := {}
		var order := []
		for mi in g.get_children():
			if not (mi is MeshInstance3D) or str(mi.name) in ["Fluid", "Tank", "Soil", "Glow"]:
				continue
			var mat: Material = mi.material_override
			if not tools.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
				order.append(mat)
			tools[mat].append_from(mi.mesh, 0, mi.transform)
			g.remove_child(mi)
			mi.free()
		for mat in order:
			var m := MeshInstance3D.new()
			m.mesh = tools[mat].commit()
			m.material_override = mat
			g.add_child(m)

## Små bultar i en ring. `axis` är ringens axel: 0 x, 1 y, 2 z.
static func _bolts(n: Node3D, mat: Material, c: Vector3, r: float, count: int, s := 0.05, axis := 1) -> void:
	for i in count:
		var a := TAU * i / count
		var off := Vector3(cos(a) * r, 0, sin(a) * r)
		if axis == 0:
			off = Vector3(0, cos(a) * r, sin(a) * r)
		elif axis == 2:
			off = Vector3(cos(a) * r, sin(a) * r, 0)
		_part(n, _box(s, s, s), mat, c + off)

## Sockeln som en maskin står på: en mörk platta, en ljusare däcksplåt och fyra fötter.
static func _plinth(n: Node3D, dark: Material, deck: Material, w: float, d: float) -> void:
	_part(n, _box(w, 0.14, d), dark, Vector3(0, 0.07, 0))
	_part(n, _box(w - 0.14, 0.08, d - 0.14), deck, Vector3(0, 0.18, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_part(n, _box(0.14, 0.05, 0.14), dark, Vector3(float(sx) * (w / 2.0 - 0.17), 0.245, float(sz) * (d / 2.0 - 0.17)))

## En stege som står på `base` och vetter åt `yaw`.
static func _ladder(n: Node3D, mat: Material, base: Vector3, h: float, yaw: float) -> void:
	var bx := Basis(Vector3.UP, yaw)
	for sx in [-0.09, 0.09]:
		_part(n, _box(0.025, h, 0.025), mat, base + bx * Vector3(float(sx), h / 2.0, 0))
	var k := int(h / 0.18)
	for i in k:
		_part(n, _box(0.18, 0.022, 0.022), mat, base + bx * Vector3(0, 0.12 + 0.18 * i, 0), Vector3(0, yaw, 0))

## En mätare med vit tavla och röd visare, som vetter åt `yaw`.
static func _gauge(n: Node3D, dark: Material, face: Material, red: Material, pos: Vector3, yaw: float, r := 0.1) -> void:
	var f := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	_part(n, _cyl(r, r, 0.05, 12), dark, pos, Vector3(PI / 2, yaw, 0))
	_part(n, _cyl(r * 0.8, r * 0.8, 0.05, 12), face, pos + f * 0.006, Vector3(PI / 2, yaw, 0))
	_part(n, _box(r * 0.14, r * 0.7, 0.012), red, pos + f * 0.032 + Vector3(0, r * 0.2, 0), Vector3(0, yaw, 0.5))

## Varningsränder mellan två punkter: gult och mörkt om vartannat.
static func _stripes(n: Node3D, yellow: Material, dark: Material, a: Vector3, b: Vector3, count: int, h := 0.05, t := 0.05) -> void:
	var d := b - a
	var along_x: bool = absf(d.x) > absf(d.z)
	var len := d.length() / count
	for i in count:
		var c := a + d * ((i + 0.5) / count)
		_part(n, _box(len if along_x else t, h, t if along_x else len), yellow if i % 2 == 0 else dark, c)

## En fläns: en krage med bultar runt ett rör längs axeln `axis`.
static func _flange(n: Node3D, mat: Material, bolt: Material, c: Vector3, r: float, axis := 1) -> void:
	var rot := Vector3.ZERO
	if axis == 0:
		rot = Vector3(0, 0, PI / 2)
	elif axis == 2:
		rot = Vector3(PI / 2, 0, 0)
	_part(n, _cyl(r, r, 0.06, 12), mat, c, rot)
	_bolts(n, bolt, c, r * 0.8, 6, 0.04, axis)

# En öppen växel på bandets nivå. Stommen och vridbordet delas av alla
# exemplar, även i verktygsikoner och när man förhandsgranskar ett bygge.
static var _junction_meshes := {}

static func _junction_frame(sorter: bool) -> ArrayMesh:
	var n := Node3D.new()
	var steel := _mat(Color("60788b"), 0.0, 0.46, 0.45)
	var dark := _mat(Color("263544"), 0.0, 0.48, 0.3)
	var tread := _mat(Color("161e29"))
	var trim := _mat(Color("ffae25" if sorter else "22bacd"), 0.12, 0.4, 0.25)
	var white := _mat(Color("e5f4f9"), 0.14, 0.38, 0.18)
	_part(n, _box(0.98, 0.1, 0.98), dark, Vector3(0, 0.067, 0))
	_part(n, _box(1, 0.04, 1), steel, Vector3(0, 0.128, 0))
	_part(n, _box(0.97, 0.025, 0.97), tread, Vector3(0, 0.16, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var p := Vector3(0.405 * x, 0, 0.405 * z)
			_part(n, _box(0.19, 0.115, 0.19), steel, p + Vector3.UP * 0.17)
			_part(n, _box(0.16, 0.055, 0.16), trim, p + Vector3.UP * 0.25)
			_part(n, _cyl(0.04, 0.04, 0.018, 8), dark, p + Vector3.UP * 0.28)
			_part(n, _cyl(0.021, 0.021, 0.02, 6), white, p + Vector3.UP * 0.287)
	for d in 4:
		if sorter and d == 1:
			continue
		var yaw := -d * PI / 2.0
		var arm := Node3D.new()
		n.add_child(arm)
		arm.rotation.y = yaw
		for x in [-1, 1]:
			_part(arm, _box(0.037, 0.027, 0.165), steel, Vector3(0.26 * x, 0.163, -0.417))
			var a := 1.0 if d == 2 else -1.0
			_part(arm, _box(0.187, 0.012, 0.047), white if d == 2 or (sorter and d == 0) else trim,
				Vector3(0.074 * x, 0.175, -0.408), Vector3(0, a * x * 0.57, 0))
	_part(n, _cyl(0.332, 0.339, 0.017, 36), trim, Vector3(0, 0.168, 0))
	if sorter:
		# På den stängda sidan sitter en infälld hållare för filterprovet.
		_part(n, _box(0.15, 0.14, 0.68), steel, Vector3(0.425, 0.225, 0))
		_part(n, _box(0.194, 0.048, 0.51), trim, Vector3(0.394, 0.31, 0))
		_part(n, _box(0.177, 0.02, 0.37), dark, Vector3(0.394, 0.335, 0))
		for z in [-1, 1]:
			_part(n, _box(0.11, 0.012, 0.025), white, Vector3(0.395, 0.34, z * 0.213))
	var out := merged(n)
	n.free()
	return out

static func _turntable() -> ArrayMesh:
	var n := Node3D.new()
	var metal := _mat(Color("849cae"), 0.0, 0.44, 0.55)
	var black := _mat(Color("192634"))
	_part(n, _cyl(0.304, 0.308, 0.015, 36), black, Vector3(0, 0.17, 0))
	for i in range(-2, 3):
		var width := 0.46 - 0.046 * i * i
		_part(n, _cyl(0.026, 0.026, width, 8), metal, Vector3(0, 0.156, i * 0.087), Vector3(0, 0, PI / 2))
	_part(n, _box(0.158, 0.012, 0.039), _mat(Color("82ffba"), 0.5), Vector3(0, 0.176, -0.254))
	var out := merged(n)
	n.free()
	return out

static func junction(sorter: bool) -> Node3D:
	if not _junction_meshes.has(sorter):
		_junction_meshes[sorter] = _junction_frame(sorter)
	if not _junction_meshes.has("turntable"):
		_junction_meshes.turntable = _turntable()
		_junction_meshes.stop = _box(0.44, 0.045, 0.054)
		_junction_meshes.alert = _mat(Color("ff4a26"), 0.65)
	var n := Node3D.new()
	_part(n, _junction_meshes[sorter], null, Vector3.ZERO).name = "Frame"
	_part(n, _junction_meshes.turntable, null, Vector3.ZERO).name = "Turntable"
	var gate := _part(n, _junction_meshes.stop, _junction_meshes.alert, Vector3(0, 0.208, 0.35))
	gate.name = "Stop"
	gate.hide()
	return n

## Rördelarna delar geometri. Maskens fyra bitar anger norr, öster, söder och väster.
## Stålet slås ihop till ett nät. Synglaset får nätets vätskefärg i grid_view.
const PIPE_Y := 0.30
const SPAN_X_Y := 1.28
const SPAN_Z_Y := 1.68
const PIPE_DIR := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
static var _fittings := {}

## Svep en cirkel längs en plan kurva, eller bara den övre sektorn för synglaset.
static func _tube(points: Array, axis: Vector3, glass := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 5 if glass else 16
	var arc := 0.62 if glass else PI
	for i in points.size():
		var tangent: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized()
		var side := tangent.cross(axis)
		for j in sides + 1:
			var a := lerpf(-arc, arc, float(j) / sides)
			var normal := axis * cos(a) + side * sin(a)
			st.set_normal(normal)
			st.add_vertex(points[i] + normal * (0.145 if glass else 0.14))
			if i > 0 and j > 0:
				var k := i * (sides + 1) + j
				for v in [k - sides - 2, k - 1, k, k - sides - 2, k, k - sides - 1]:
					st.add_index(v)
	return st.commit()

## Samma synglas över bron som på markröret. Slå ihop det med pelarens
## vätskeband så att båda byter färg tillsammans utan fler ritanrop.
static func span_glass(lens: MeshInstance3D, mask: int) -> void:
	var key := "span_glass_%d" % mask
	if not _fittings.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(lens.mesh, 0, lens.transform)
		for d in 4:
			if mask & (1 << d):
				var top := Vector3.UP * (SPAN_X_Y if d % 2 else SPAN_Z_Y)
				var path := [top + 0.4 * PIPE_DIR[d], top + 1.6 * PIPE_DIR[d]]
				st.append_from(_tube(path, Vector3.UP, true), 0, Transform3D.IDENTITY)
		_fittings[key] = st.commit()
	lens.transform = Transform3D.IDENTITY
	lens.mesh = _fittings[key]

static func pipe(mask: int) -> Node3D:
	if not _fittings.has(mask):
		var body := Node3D.new()
		var glass := Node3D.new()
		var enamel := _mat(Color("8da4b6"), 0.0, 0.36, 0.42)
		var trim := _mat(Color("b7c8ce"), 0.0, 0.34, 0.45)
		var dark := _mat(Color("263342"), 0.0, 0.48, 0.25)
		var lens := _mat(Color("38aed4"), 0.12, 0.24)
		var mid := Vector3.UP * PIPE_Y
		var dirs := []
		for i in 4:
			if mask & (1 << i):
				dirs.append(PIPE_DIR[i])
		var paths := []
		var foot := Vector3.ZERO
		if dirs.size() == 2:
			var a: Vector3 = dirs[0]
			var b: Vector3 = dirs[1]
			var path := [mid + a * 0.5]
			if a != -b:
				# Kvartscirkel med raka ändar vinkelrätt mot rutgränsen.
				for i in 11:
					var f := i * PI / 20
					path.append(mid + 0.34 * (a * (1.0 - sin(f)) + b * (1.0 - cos(f))))
				foot = (a + b) * 0.1
			path.append(mid + b * 0.5)
			paths.append(path)
		else:
			# Avslut, T-stycken och korsningar har ett inspektionslock.
			for d in dirs:
				paths.append([mid, mid + d * 0.5])
			_part(body, _cyl(0.19, 0.18, 0.28), enamel, mid)
			_part(body, _cyl(0.2, 0.2, 0.055), dark, mid + Vector3.UP * 0.15)
			_part(body, _cyl(0.17, 0.17, 0.04), trim, mid + Vector3.UP * 0.185)
			_part(glass, _cyl(0.13, 0.13, 0.025), lens, mid + Vector3.UP * 0.205)
		for path in paths:
			_part(body, _tube(path, Vector3.UP), enamel, Vector3.ZERO)
			_part(glass, _tube(path, Vector3.UP, true), lens, Vector3.ZERO)
		_part(body, _cyl(0.13, 0.18, 0.19, 8), dark, foot + Vector3.UP * 0.095)
		_part(body, _cyl(0.21, 0.23, 0.055, 8), enamel, foot + Vector3.UP * 0.035)
		for d in dirs:
			var r := Vector3(PI / 2, 0, 0) if d.x == 0 else Vector3(0, 0, PI / 2)
			_part(body, _cyl(0.177, 0.177, 0.055), dark, mid + d * 0.473, r)
			_part(body, _cyl(0.166, 0.166, 0.033), trim, mid + d * 0.432, r)
		_fittings[mask] = [merged(body), merged(glass)]
		body.free()
		glass.free()
	var root := Node3D.new()
	_part(root, _fittings[mask][0], null, Vector3.ZERO)
	_part(root, _fittings[mask][1], null, Vector3.ZERO).name = "Fluid"
	return root

## Verktyg på bordsskivan utanför byggramen. Ritningen återger bänkens
## två små maskiner och sammansättningen till höger. En modell per sida.
static func _drafting_kit(n: Node3D, plan: bool, dark: Material, steel: Material, light: Material, gold: Material) -> void:
	if plan:
		var paper := _mat(Color("aea58a"))
		var blue := _mat(Color("224366"))
		var line := _mat(Color("7296aa"))
		_part(n, _box(3.47, 0.045, 2.43), paper, Vector3(0.048, 0.031, -0.02), Vector3(0, -0.11, 0))
		_part(n, _box(3.48, 0.027, 2.4), blue, Vector3(0, 0.074, 0))
		# Titelfält, måttlinjer och kanter.
		for s in [-1, 1]:
			_part(n, _box(3.24, 0.013, 0.024), line, Vector3(0, 0.093, s * 1.08))
			_part(n, _box(0.024, 0.013, 2.13), line, Vector3(s * 1.61, 0.093, 0))
		for i in 3:
			_part(n, _box(0.51, 0.016, 0.031), line, Vector3(1.19, 0.094, 0.78 + i * 0.09))
		for s in [-1, 1]:
			_part(n, _box(0.91, 0.02, 0.08), line, Vector3(-0.174, 0.098, s * 0.412))
		for rect in [Rect2(-1.35, -0.75, 0.72, 0.62), Rect2(-1.35, 0.1, 0.72, 0.62), Rect2(0.27, -0.76, 1.06, 1.28)]:
			var c: Vector2 = rect.get_center()
			for s in [-1, 1]:
				_part(n, _box(rect.size.x, 0.017, 0.037), line, Vector3(c.x, 0.102, c.y + s * rect.size.y / 2))
				_part(n, _box(0.037, 0.017, rect.size.y), line, Vector3(c.x + s * rect.size.x / 2, 0.102, c.y))
		for x in [-1.17, 1.19]:
			_part(n, _box(0.45, 0.014, 0.23), paper, Vector3(x, 0.125, -1.17), Vector3(0, x * 0.19, 0))
		# Sexkantsmuttrar som tyngder på arket.
		for at in [Vector3(-1.32, 0.10, 0.91), Vector3(-0.82, 0.10, 0.88), Vector3(-1.09, 0.0, 1.63)]:
			_part(n, _cyl(0.185, 0.20, 0.146, 6), steel, at + Vector3.UP * 0.081)
			_part(n, _cyl(0.095, 0.095, 0.02, 10), dark, at + Vector3.UP * 0.154)
	else:
		# Vinkelhake med markeringar var femte streck och en vässad penna.
		_part(n, _box(0.48, 0.095, 4.12), steel, Vector3(0, 0.055, 0))
		_part(n, _box(1.79, 0.17, 0.315), dark, Vector3(0.614, 0.09, -2.13))
		_part(n, _box(1.76, 0.06, 0.06), steel, Vector3(0.614, 0.17, -2.24))
		for i in 26:
			var length := 0.26 if i % 5 == 0 else 0.12
			_part(n, _box(length, 0.02, 0.026), dark, Vector3(0.212 - 0.5 * length, 0.111, -1.83 + i * 0.15))
		_part(n, _cyl(0.075, 0.075, 0.023, 10), dark, Vector3(0, 0.11, 1.89))
		var pencil := Node3D.new()
		n.add_child(pencil)
		pencil.position = Vector3(0.94, 0.13, 0.313)
		pencil.rotation = Vector3(PI / 2, 0.24, 0)
		_part(pencil, _cyl(0.105, 0.105, 3.02, 6), gold, Vector3.ZERO)
		_part(pencil, _cyl(0.106, 0.025, 0.37, 6), _mat(Color("cc945a")), Vector3.DOWN * 1.692)
		_part(pencil, _cyl(0.04, 0.01, 0.122, 6), dark, Vector3.DOWN * 1.879)
		_part(pencil, _cyl(0.107, 0.107, 0.21, 10), light, Vector3.UP * 1.46)
		_part(pencil, _cyl(0.093, 0.096, 0.173, 10), _mat(Color("bd5944")), Vector3.UP * 1.64)

## Infälld arbetsyta. De yttre plattorna sitter parvis eftersom två kantceller
## delar på en port i den förseglade containern. Hela bordet blir ett enda nät.
static func bench_board(fr: Vector2i) -> ArrayMesh:
	var n := Node3D.new()
	var base := _mat(Color("172637"), 0, 0.6, 0.15)
	var steel := _mat(Color("56697a"), 0, 0.48, 0.26)
	var rim := _mat(Color("334456"), 0, 0.5, 0.13)
	var trim := _mat(Color("e6a237"), 0, 0.46, 0.12)
	var plate := [_mat(Color("8198a5")), _mat(Color("788e9d"))]
	var lane := [_mat(Color("394c60")), _mat(Color("495c6e"))]
	var centre := Vector3(fr.x / 2.0, 0, fr.y / 2.0)
	_part(n, _box(fr.x + 2.78, 0.26, fr.y + 2.78), base, centre + Vector3.DOWN * 0.28)
	_part(n, _box(fr.x + 2.76, 0.08, fr.y + 2.76), steel, centre + Vector3.DOWN * 0.16)
	_part(n, _box(fr.x + 2.67, 0.12, fr.y + 2.67), rim, centre + Vector3.DOWN * 0.075)
	_part(n, _box(fr.x + 2.10, 0.03, fr.y + 2.10), base, centre + Vector3.DOWN * 0.021)
	var tile := _box(0.978, 0.025, 0.978)
	for x in fr.x:
		for y in fr.y:
			_part(n, tile, plate[(x + y) % 2], Vector3(x + 0.5, -0.003, y + 0.5))
	for side in 4:
		var rail := Node3D.new()
		n.add_child(rail)
		var count := fr.x if side % 2 == 0 else fr.y
		var depth := fr.y if side % 2 == 0 else fr.x
		rail.rotation.y = -side * PI / 2
		rail.position = centre + rail.basis * Vector3(-count / 2.0, 0, -depth / 2.0)
		_part(rail, _box(count + 0.05, 0.04, 0.07), steel, Vector3(count / 2.0, 0, -1.19))
		for i in range(0, count, 2):
			var w := mini(2, count - i)
			var x := i + w * 0.5
			_part(rail, _box(w - 0.08, 0.036, 0.93), lane[(i / 2) % 2], Vector3(x, 0, -0.51))
			_part(rail, _box(0.32, 0.018, 0.055), trim, Vector3(x, 0.03, -0.9))
			for s in [-1, 1]:
				_part(rail, _cyl(0.046, 0.055, 0.031, 6), base, Vector3(x + s * (0.5 * w - 0.17), 0.028, -0.82))
			for j in w:
				_part(rail, _box(0.063, 0.018, 0.20), steel, Vector3(i + j + 0.5, 0.03, -0.184))
		# Hörnbeslag med tvåfasad skruv.
		_part(rail, _box(0.90, 0.045, 0.90), base, Vector3(-0.53, 0.01, -0.53))
		_part(rail, _cyl(0.22, 0.26, 0.08, 8), steel, Vector3(-0.53, 0.07, -0.53))
		_part(rail, _cyl(0.1, 0.1, 0.018, 6), base, Vector3(-0.53, 0.11, -0.53))
		_part(rail, _box(1.34, 0.052, 0.12), trim, Vector3(-0.56, 0.016, -1.18))
		_part(rail, _box(0.12, 0.052, 1.17), trim, Vector3(-1.17, 0.016, -0.56))
	var out := merged(n)
	n.free()
	return out

## Golvdetaljer går att bygga över. Samma nät som stommen i garaget.
static func garage_floor(n: Node3D, at: Vector3, entry: Vector3, width: float) -> void:
	var steel := _mat(Color("758798"), 0.0, 0.59, 0.35)
	var rubber := _mat(Color("253444"), 0.0, 0.94)
	var ribs := _mat(Color("3d5060"), 0.0, 0.81)
	var shadow := _mat(Color("101d2b"))
	var paint := _mat(Color("efad42"), 0, 0.83)
	var white := _mat(Color("cdd2c6"), 0, 0.8)
	# Ribbad arbetsmatta under pallen, innanför spelarens startplats.
	var mat := at + Vector3(0, 0, 2.37)
	_part(n, _box(4.62, 0.024, 1.28), rubber, mat + Vector3.UP * 0.012)
	for i in 7:
		_part(n, _box(4.13, 0.017, 0.084), ribs, mat + Vector3(0, 0.028, (i - 3) * 0.15))
	for side in [-1, 1]:
		_part(n, _box(0.06, 0.015, 1.05), paint, mat + Vector3(side * 2.18, 0.028, 0))
		for z in [-2.27, 3.25]:
			var corner := at + Vector3(side * 2.76, 0.012, z)
			_part(n, _box(0.82, 0.018, 0.085), paint, corner - Vector3.RIGHT * side * 0.368)
			_part(n, _box(0.085, 0.018, 0.66), paint, corner - Vector3.BACK * signf(z) * 0.38)
		# Infällda avvattningsgaller vid infarten.
		var drain := entry + Vector3(side * (width * 0.5 - 2.06), 0.012, -0.57)
		_part(n, _box(2.46, 0.022, 0.39), steel, drain)
		_part(n, _box(2.27, 0.02, 0.31), shadow, drain + Vector3.UP * 0.017)
		for j in 17:
			_part(n, _box(0.055, 0.021, 0.31), steel, drain + Vector3((j - 8) * 0.13, 0.032, 0))
		for x in [-1.17, 1.17]:
			_part(n, _cyl(0.039, 0.039, 0.02, 6), rubber, drain + Vector3(x, 0.016, 0))
		for j in 3:
			_part(n, _box(0.57, 0.019, 0.068), white, entry + Vector3(side * (3.5 + j), 0.011, -1.22))

## Skruvstycke, verktygslåda och anteckningsblock följer startbänken.
## Sitter på trämodellen, aldrig på uppfinnarverkstadens provbord.
static func _bench_tools(n: Node3D, dark: Material, steel: Material, light: Material, gold: Material) -> void:
	var ink := _mat(Color("142e49"))
	var red := _mat(Color("b42e24"))
	var paper := _mat(Color("e5cf93"))
	# Slitplåtar runt de två främre hörnen och beslag på benen.
	for s in [-1, 1]:
		var x: float = s * 2.1
		_part(n, _box(0.26, 0.105, 0.26), dark, Vector3(x, 0.057, 1.5))
		_part(n, _box(0.41, 0.18, 0.1), dark, Vector3(x, 0.95, 1.681))
		_part(n, _box(0.094, 0.18, 0.34), dark, Vector3(2.27 * s, 0.95, 1.51))
		for dx in [-0.12, 0.12]:
			_part(n, _cyl(0.035, 0.035, 0.045, 6), steel, Vector3(x + dx, 0.95, 1.73), Vector3(PI / 2, 0, 0))
		_part(n, _box(0.059, 0.078, 0.066), light, Vector3(-1.5 + 0.19 * s, 1.21, 1.05))
		_part(n, _box(0.49, 0.038, 0.053), light, Vector3(1.7, 1.386, 1.2 + 0.087 * s))
	_part(n, _cyl(0.023, 0.023, 0.4, 8), steel, Vector3(1.7, 1.2, 1.735), Vector3(0, 0, 1.16))
	_part(n, _box(0.56, 0.06, 0.28), red, Vector3(-1.5, 1.309, 0.9))
	_part(n, _box(0.28, 0.046, 0.076), dark, Vector3(-1.5, 1.35, 0.9))
	# Metallist och mejselställ bakom verktygen.
	_part(n, _box(3.49, 0.07, 0.107), dark, Vector3(-0.4, 1.955, -1.66))
	for sx in [-2.08, 1.28]:
		_part(n, _box(0.071, 0.86, 0.091), steel, Vector3(sx, 1.5, -1.65))
	for j in 6:
		_part(n, _box(0.105, 0.28, 0.052), gold if j % 2 == 0 else red, Vector3(-0.07 + 0.143 * j, 1.27, -1.59))
	_part(n, _box(0.95, 0.09, 0.11), dark, Vector3(0.29, 1.25, -1.535))
	var pad := Node3D.new()
	pad.position = Vector3(0.7, 1.05, 0.6)
	pad.rotation.y = deg_to_rad(14)
	n.add_child(pad)
	_part(pad, _box(0.87, 0.013, 0.568), paper, Vector3.ZERO)
	_part(pad, _box(0.05, 0.02, 0.57), dark, Vector3(-0.385, 0.01, 0))
	for j in 4:
		var w := 0.35 if j == 3 else 0.54
		_part(pad, _box(w, 0.016, 0.03), ink, Vector3(-0.26 + w / 2, 0.014, -0.164 + j * 0.11))
	_part(pad, _box(0.083, 0.019, 0.083), red, Vector3(0.303, 0.014, 0.166))
	# En rulle koppartråd på bänken.
	var reel := Vector3(1.43, 1.19, -0.37)
	_part(n, _cyl(0.165, 0.165, 0.23, 16), _mat(Color("c76729"), 0, 0.37, 0.46), reel)
	for h in [-0.12, 0.12]:
		_part(n, _cyl(0.204, 0.204, 0.045, 16), dark, reel + Vector3.UP * h)
	_part(n, _cyl(0.088, 0.088, 0.055, 12), steel, reel + Vector3.UP * 0.136)
	_part(n, _cyl(0.046, 0.046, 0.06, 10), ink, reel + Vector3.UP * 0.14)

## Takaggregaten sitter i skalets egna koordinater. Kylpaketet ansluter
## till containerns befintliga kopparrör, hallens går över två takfall.
static func _cooling(n: Node3D, hall: bool, dark: Material, steel: Material, light: Material, gold: Material) -> void:
	var black := _mat(Color("0b1621"))
	var copper := _mat(Color("bc622c"), 0.0, 0.48, 0.36)
	if hall:
		# Bärbalk, gemensam stam och flexibla skarvar över takrännan.
		_part(n, _box(0.5, 0.33, 1.42), dark, Vector3(-2.39, 4.29, -0.82))
		_part(n, _box(0.39, 0.042, 1.36), steel, Vector3(-2.39, 4.47, -0.82))
		for s in [-1, 1]:
			_part(n, _cyl(0.079, 0.079, 1.26, 8), copper, Vector3(-2.39 + 0.11 * s, 4.551, -0.82), Vector3(PI / 2, 0, 0))
			for z in [-1.25, -0.39]:
				_part(n, _cyl(0.1, 0.1, 0.099, 8), dark, Vector3(-2.39 + 0.11 * s, 4.551, z), Vector3(PI / 2, 0, 0))
	else:
		# Galler bakom gångbryggan och en returledning med klamrar.
		_part(n, _box(1.46, 0.19, 0.91), dark, Vector3(-1.22, 2.4, -0.99))
		_part(n, _box(1.36, 0.081, 0.79), steel, Vector3(-1.22, 2.51, -0.99))
		_part(n, _box(1.22, 0.052, 0.65), black, Vector3(-1.22, 2.55, -0.99))
		for i in 7:
			_part(n, _box(0.081, 0.063, 0.66), dark, Vector3(-1.73 + i * 0.17, 2.59, -0.99), Vector3(0, 0, 0.27))
		_part(n, _cyl(0.046, 0.046, 1.18, 8), copper, Vector3(0.08, 2.434, -1.16), Vector3(0, 0, PI / 2))
		for x in [-0.37, 0.5]:
			_part(n, _box(0.067, 0.17, 0.43), steel, Vector3(x, 2.405, -1.04))
		# Lyfthandtag och varselfärg vid inspektionsluckan.
		_part(n, _box(1.03, 0.055, 0.54), dark, Vector3(-0.15, 2.364, 1.22))
		for x in [-0.42, 0.12]:
			_part(n, _box(0.13, 0.032, 0.25), gold, Vector3(x, 2.401, 1.22), Vector3(0, -0.36, 0))
		_part(n, _box(0.32, 0.055, 0.061), steel, Vector3(-0.15, 2.413, 1.22))
	for axis in (HALL_FANS if hall else BOX_FANS):
		if hall:
			_part(n, _box(1.18, 0.57, 1.17), dark, axis + Vector3.DOWN * 0.49)
			_part(n, _box(1.16, 0.16, 1.15), steel, axis + Vector3.DOWN * 0.147)
			_part(n, _box(1.11, 0.09, 1.11), light, axis + Vector3.DOWN * 0.081)
		var r := 0.499 if hall else 0.254
		_part(n, _cyl(r, r, 0.053, 16), dark, axis + Vector3.DOWN * 0.04)
		_part(n, _cyl(r * 0.89, r * 0.89, 0.022, 16), black, axis + Vector3.DOWN * 0.014)

const BOX_FANS := [Vector3(0.94, 2.76, -0.92), Vector3(1.56, 2.76, -0.92)]
const HALL_FANS := [Vector3(-2.39, 4.63, 0.30), Vector3(-2.39, 4.63, -1.94)]

## Gemensam lastlucka för bänken och förseglade kopior. Framåt är -Z.
## Pil, huv och inlopp delas av alla portar med samma vara och riktning.
static func cargo_gate(item, outgoing: bool) -> MeshInstance3D:
	var key := "gate:%s:%s" % [item, outgoing]
	if not _fittings.has(key):
		var n := Node3D.new()
		var dark := _mat(Color("1d2b3b"), 0.0, 0.5, 0.3)
		var steel := _mat(Color("91a6b8"), 0.0, 0.42, 0.4)
		var color := B.item_color(item)
		if color.get_luminance() < 0.32:
			color = color.lightened(0.35)
		var mark := _mat(color, 0.54 if outgoing else 0.36)
		# Bandytan går in under huven. Rullarna möter den i mynningen.
		_part(n, _box(0.94, 0.79, 0.34), dark, Vector3(0, 0.405, 0.136))
		_part(n, _box(0.78, 0.41, 0.04), _mat(Color("070e17")), Vector3(0, 0.36, -0.067))
		_part(n, _box(0.95, 0.145, 0.588), dark, Vector3(0, 0.719, -0.16))
		_part(n, _box(0.91, 0.066, 0.08), mark, Vector3(0, 0.636, -0.416))
		var sense := -1 if outgoing else 1
		for side in [-1, 1]:
			_part(n, _box(0.089, 0.6, 0.27), steel, Vector3(side * 0.421, 0.32, -0.124))
			_part(n, _box(0.063, 0.036, 0.46), steel, Vector3(side * 0.408, 0.8, -0.191))
			_part(n, _box(0.37, 0.033, 0.127), mark, Vector3(side * 0.123, 0.804, -0.216), Vector3(0, side * sense * 0.65, 0))
		for j in 2:
			_part(n, _cyl(0.045, 0.045, 0.73, 8), steel, Vector3(0, 0.153, -0.133 - j * 0.115), Vector3(0, 0, PI / 2))
		_fittings[key] = merged(n)
		n.free()
	var gate := MeshInstance3D.new()
	gate.mesh = _fittings[key]
	return gate

## Byggnadsstutsen sitter i sockeln, med packning vid rutkanten. Bron börjar och
## slutar i tornens lock. Olika höjd per axel ger fri passage även när två broar korsas.
static func fitting(kind: String) -> MeshInstance3D:
	if not _fittings.has(kind):
		var n := Node3D.new()
		var dark := _mat(Color("24303e"), 0.0, 0.5, 0.3)
		var steel := _mat(Color("91a6b8"), 0.0, 0.36, 0.4)
		var light := _mat(Color("cddae0"), 0.0, 0.32, 0.35)
		var gold := _mat(Color("e69b35"), 0.0, 0.38, 0.25)
		var ax := Vector3(PI / 2, 0, 0)
		var mid := Vector3.UP * PIPE_Y
		match kind:
			"socket", "tank":
				if kind == "socket":
					_part(n, _box(0.46, 0.34, 0.33), dark, Vector3(0, 0.29, 0.29))
					_part(n, _box(0.4, 0.055, 0.29), steel, Vector3(0, 0.48, 0.29))
				_part(n, _cyl(0.14, 0.14, 0.48), steel, mid + Vector3.BACK * 0.24, ax)
				_part(n, _cyl(0.2, 0.2, 0.072), dark, mid + Vector3.BACK * 0.07, ax)
				_part(n, _cyl(0.18, 0.18, 0.036), gold, mid + Vector3.BACK * 0.016, ax)
				_part(n, _cyl(0.16, 0.16, 0.05), light, mid + Vector3.BACK * 0.14, ax)
				_bolts(n, light, mid + Vector3.BACK * 0.035, 0.18, 8, 0.034, 2)
			"arm":
				_part(n, _cyl(0.14, 0.14, 0.5), steel, mid + Vector3.FORWARD * 0.25, ax)
				_part(n, _cyl(0.177, 0.177, 0.06), dark, mid + Vector3.FORWARD * 0.47, ax)
			"span_x", "span_z":
				var h := SPAN_X_Y if kind == "span_x" else SPAN_Z_Y
				var path := [Vector3(0, 0.94, 0)]
				for i in 9:
					var a := i * PI / 16
					path.append(Vector3(0, h - 0.26 + 0.26 * sin(a), -0.26 + 0.26 * cos(a)))
				for i in range(8, -1, -1):
					path.append(Vector3(0, path[i + 1].y, -2.0 - path[i + 1].z))
				path.append(Vector3(0, 0.94, -2.0))
				_part(n, _tube(path, Vector3.RIGHT), steel, Vector3.ZERO)
				for z in [-0.4, -1.6]:
					_part(n, _cyl(0.186, 0.186, 0.14), dark, Vector3(0, h, z), ax)
					_part(n, _cyl(0.19, 0.19, 0.07), gold, Vector3(0, h, z), ax)
			"terminal":
				_part(n, _box(0.21, 0.16, 0.21), dark, Vector3(0, 0.06, 0))
				_part(n, _cyl(0.05, 0.07, 0.22, 10), steel, Vector3(0, 0.22, 0))
				for y in [0.17, 0.24]:
					_part(n, _cyl(0.08, 0.095, 0.045, 10), light, Vector3(0, y, 0))
				_part(n, _cyl(0.056, 0.056, 0.055, 10), gold, Vector3(0, 0.33, 0))
			"workshop":
				_invention_bench(n, dark, steel, light, gold)
			"plan_sheet", "square":
				_drafting_kit(n, kind == "plan_sheet", dark, steel, light, gold)
			"box_cooler", "hall_cooler":
				_cooling(n, kind == "hall_cooler", dark, steel, light, gold)
			"fan":
				for i in 5:
					var a := i * TAU / 5.0
					_part(n, _box(0.145, 0.023, 0.068), steel, Vector3(0.125, 0.021, 0).rotated(Vector3.UP, a), Vector3(0, a + 0.42, -0.13))
				_part(n, _cyl(0.059, 0.071, 0.07, 8), gold, Vector3.UP * 0.035)
				_part(n, _cyl(0.032, 0.032, 0.027, 6), light, Vector3.UP * 0.07)
			"bench_tools":
				_bench_tools(n, dark, steel, light, gold)
			"marker":
				_part(n, _box(0.79, 0.063, 0.54), dark, Vector3.ZERO)
				var mint := _mat(Color("52f3b2"), 0.37, 0.32)
				for sx in [-1, 1]:
					_part(n, _box(0.351, 0.027, 0.122), mint, Vector3(0.129 * sx, 0.04, -0.01), Vector3(0, -0.61 * sx, 0))
					for sz in [-1, 1]:
						_part(n, _box(0.043, 0.032, 0.043), light, Vector3(sx * 0.339, 0.035, sz * 0.211))
			"store_in", "store_out", "hub_in", "store_high", "hub_high", "hub_a", "hub_b":
				_loading_bay(n, kind, dark, steel, light)
			"belt":
				# Kort lastsluss: ett mörkt hål i väggen, ledare vid sidorna och överliggare.
				_part(n, _box(0.89, 0.51, 0.28), dark, Vector3(0, 0.27, 0.08))
				_part(n, _box(0.73, 0.32, 0.02), _mat(Color("0b121d")), Vector3(0, 0.32, -0.067))
				_part(n, _box(0.78, 0.05, 0.23), steel, Vector3(0, 0.14, -0.1))
				for side in [-0.41, 0.41]:
					_part(n, _box(0.08, 0.51, 0.16), steel, Vector3(side, 0.28, -0.06))
				_part(n, _box(0.94, 0.09, 0.29), dark, Vector3(0, 0.55, -0.01))
				_part(n, _box(0.86, 0.04, 0.03), gold, Vector3(0, 0.55, -0.155))
		_fittings[kind] = merged(n)
		n.free()
	var m := MeshInstance3D.new()
	m.mesh = _fittings[kind]
	return m

## Slangen går från pumpens bottenplatta över stranden och under vattenytan.
static func intake(offset: Vector2) -> MeshInstance3D:
	if not _fittings.has(offset):
		var n := Node3D.new()
		var rubber := _mat(Color("263340"))
		var brass := _mat(Color("e5a944"), 0.0, 0.3, 0.36)
		var axis := Vector3(offset.x, 0, offset.y).normalized()
		var len := offset.length()
		var path := [axis * 0.56 + Vector3.UP * 0.3, axis * (len - 0.34) + Vector3.UP * 0.3]
		for i in 9:
			var a := i * PI / 16
			path.append(axis * (len - 0.24 + 0.24 * sin(a)) + Vector3.UP * (0.06 + 0.24 * cos(a)))
		path.append(axis * len + Vector3.DOWN * 0.15)
		_part(n, _tube(path, axis.cross(Vector3.UP)), rubber, Vector3.ZERO)
		for r in [len - 0.46, len - 0.35]:
			var band := _part(n, _cyl(0.16, 0.16, 0.045), brass, axis * r + Vector3.UP * 0.3)
			band.quaternion = Quaternion(Vector3.UP, axis)
		_part(n, _cyl(0.18, 0.18, 0.09), brass, axis * len + Vector3.UP * 0.075)
		_fittings[offset] = merged(n)
		n.free()
	var m := MeshInstance3D.new()
	m.mesh = _fittings[offset]
	return m

## Inmatningstratt, omrörare, tryckkärl och vattenledning på gemensamt fundament.
static func _refinery(n: Node3D, dark: Material, deck: Material, steel: Material, lite: Material, yellow: Material, red: Material, copper: Material, glass: Material) -> void:
	var oxide := _mat(Color("da512d"), 0.0, 0.48, 0.18)
	_plinth(n, dark, deck, 2.93, 2.93)
	_part(n, _box(2.62, 0.53, 2.66), dark, Vector3(0, 0.47, 0))
	_part(n, _box(2.73, 0.1, 2.72), steel, Vector3(0, 0.77, 0))
	for x in [-1.22, 1.22]:
		for z in [-1.2, 1.2]:
			_part(n, _box(0.19, 0.59, 0.19), oxide, Vector3(x, 0.48, z))
	for z in [-1.36, 1.36]:
		_stripes(n, yellow, dark, Vector3(-1.26, 0.78, z), Vector3(1.26, 0.78, z), 21, 0.09)
	# Den öppna rostfärgade tratten.
	var silo := Vector3(-0.66, 0, -0.46)
	_part(n, _cyl(0.58, 0.28, 0.57, 14), oxide, silo + Vector3.UP * 1.09)
	_part(n, _cyl(0.58, 0.58, 0.62, 14), oxide, silo + Vector3.UP * 1.68)
	for y in [1.37, 1.98]:
		_part(n, _cyl(0.62, 0.62, 0.08, 14), dark, silo + Vector3.UP * y)
		_part(n, _cyl(0.602, 0.602, 0.038, 14), lite, silo + Vector3.UP * (y - 0.06))
	_bolts(n, steel, silo + Vector3.UP * 2.025, 0.562, 12, 0.043)
	var rock_red := _mat(Color("b53f26"), 0.0, 0.87)
	var rock_tan := _mat(Color("e38443"), 0.0, 0.87)
	for i in 9:
		var a := i * 2.4
		var r := 0.36 if i != 0 else 0.0
		_rock(n, rock_red if i % 2 == 0 else rock_tan, silo + Vector3(r * cos(a), 2.01, r * sin(a)), Vector3(0.153, 0.121, 0.146), 12 + i)
	_ladder(n, lite, Vector3(-1.24, 0.23, 0.21), 1.83, -0.6)
	# Borstad aluminium, manometer och klämringar.
	var vat := Vector3(0.7, 0, -0.52)
	_part(n, _cyl(0.49, 0.49, 1.36, 18), lite, vat + Vector3.UP * 1.48)
	_part(n, _cyl(0.29, 0.49, 0.16, 18), steel, vat + Vector3.UP * 2.24)
	for y in [0.98, 1.86, 2.15]:
		_part(n, _cyl(0.52, 0.52, 0.067, 18), deck, vat + Vector3.UP * y)
	_part(n, _cyl(0.5, 0.5, 0.14, 18), oxide, vat + Vector3.UP * 1.99)
	_flange(n, dark, steel, vat + Vector3.UP * 2.34, 0.28)
	_part(n, _cyl(0.093, 0.093, 0.35, 10), copper, vat + Vector3.UP * 2.5)
	_part(n, _cyl(0.092, 0.092, 0.93, 10), copper, Vector3(0.24, 2.67, -0.52), Vector3(0, 0, PI / 2))
	_part(n, _cyl(0.09, 0.09, 1.24, 10), copper, Vector3(-0.22, 2.05, -0.52))
	for x in [-0.22, 0.7]:
		_part(n, _ball(0.095, 0.19), copper, Vector3(x, 2.67, -0.52))
		_flange(n, deck, lite, Vector3(x, 2.47, -0.52), 0.155)
	_gauge(n, dark, lite, red, Vector3(0.7, 1.58, -0.014), 0, 0.134)
	# Omröraren rör sig bara under produktion.
	var drum := Vector3(-0.17, 0, 0.71)
	_part(n, _cyl(0.555, 0.55, 0.56, 16), steel, drum + Vector3.UP * 1.08)
	_flange(n, deck, lite, drum + Vector3.UP * 1.37, 0.59)
	_part(n, _cyl(0.414, 0.414, 0.024, 16), glass, drum + Vector3.UP * 1.41)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position = drum + Vector3.UP * 1.45
	n.add_child(spin)
	for j in 3:
		_part(spin, _box(0.81, 0.054, 0.066), dark, Vector3.ZERO, Vector3(0, j * PI / 3, 0))
	_part(spin, _cyl(0.12, 0.14, 0.093, 8), yellow, Vector3(0, 0.043, 0))
	_part(n, _box(0.58, 0.36, 0.63), deck, Vector3(0.99, 1.0, 0.7))
	for j in 5:
		_part(n, _box(0.043, 0.202, 0.04), steel, Vector3(0.78 + j * 0.077, 1, 1.02))
	_part(n, _box(0.38, 0.46, 0.49), oxide, Vector3(-1.01, 1.05, 0.88))
	_part(n, _box(0.31, 0.18, 0.05), dark, Vector3(-1.01, 1.11, 1.14))
	_part(n, _box(0.22, 0.055, 0.02), glass, Vector3(-1.01, 1.13, 1.17))

## Laddaren har en öppen docka och kylfläkt. Banken har tre högre celler och en driftslampa.
static func _battery_station(n: Node3D, charger: bool, dark: Material, deck: Material, lite: Material, yellow: Material, copper: Material) -> void:
	var enamel := _mat(Color("248e9f" if charger else "35ae83"), 0.0, 0.37, 0.23)
	var light := _mat(Color("66fbc7"), 0.64, 0.25)
	_plinth(n, dark, deck, 1.95, 1.95)
	_part(n, _box(1.72, 0.51, 1.72), deck, Vector3(0, 0.455, 0))
	_part(n, _box(1.79, 0.08, 1.79), enamel, Vector3(0, 0.72, 0))
	for x in [-0.8, 0.8]:
		_part(n, _box(0.13, 0.55, 1.45), dark, Vector3(x, 0.48, -0.04))
		_part(n, _box(0.126, 0.48, 0.12), yellow, Vector3(x, 0.47, 0.804))
	for z in [-0.86, 0.86]:
		_stripes(n, yellow, dark, Vector3(-0.68, 0.695, z), Vector3(0.68, 0.695, z), 11, 0.075)
	var hood := Vector3(0, 0, -0.166)
	_part(n, _box(1.59, 0.18, 1.19), dark, hood + Vector3.UP * 0.84)
	if charger:
		for x in [-0.563, 0.563]:
			_part(n, _box(0.393, 0.55, 1.135), lite, Vector3(x, 1.08, -0.165))
			_part(n, _box(0.409, 0.071, 1.151), enamel, Vector3(x, 1.314, -0.165))
			for j in 7:
				_part(n, _box(0.263, 0.028, 0.049), dark, Vector3(x, 1.366, -0.571 + j * 0.13))
			_part(n, _box(0.053, 0.23, 0.042), copper, Vector3(x - signf(x) * 0.102, 1.13, 0.413))
		_part(n, _cyl(0.338, 0.338, 0.081, 14), deck, hood + Vector3.UP * 0.97)
		var rotor := Node3D.new()
		rotor.name = "Spin"
		rotor.position = hood + Vector3.UP * 1.038
		n.add_child(rotor)
		for j in 6:
			var a := j * PI / 3
			_part(rotor, _box(0.23, 0.033, 0.09), lite, Vector3(0.183 * cos(a), 0, -0.183 * sin(a)), Vector3(0.21, a, 0))
		_part(rotor, _cyl(0.085, 0.085, 0.055, 8), yellow, Vector3.UP * 0.016)
	else:
		for j in 3:
			var x := 0.492 * (j - 1)
			_part(n, _box(0.44, 0.69, 0.99), enamel, Vector3(x, 1.226, -0.16))
			_part(n, _box(0.46, 0.169, 1.02), lite, Vector3(x, 1.34, -0.16))
			_part(n, _box(0.457, 0.09, 1.02), dark, Vector3(x, 1.582, -0.16))
			for z in [-0.442, 0.12]:
				_part(n, _cyl(0.086, 0.093, 0.105, 10), copper, Vector3(x, 1.67, z))
		for z in [-0.442, 0.12]:
			_part(n, _box(1.07, 0.036, 0.092), yellow, Vector3(0, 1.725, z))
	_part(n, _box(1.11, 0.292, 0.282), lite, Vector3(-0.175, 0.905, 0.646))
	_part(n, _box(0.94, 0.173, 0.29), dark, Vector3(-0.175, 0.948, 0.653))
	var leds := Node3D.new()
	leds.name = "Glow"
	n.add_child(leds)
	for j in 5:
		_part(leds, _box(0.123, 0.091, 0.136), light, Vector3(-0.498 + 0.161 * j, 1.026, 0.75))

static func _fluid_model(n: Node3D, name: String) -> void:
	var dark := _mat(Color("23262d"), 0.0, 0.55)
	var deck := _mat(Color("3b414c"), 0.0, 0.7)
	var steel := _mat(Color("aeb4bf"), 0.0, 0.4, 0.3)
	var lite := _mat(Color("d6dbe3"), 0.0, 0.35, 0.3)
	var yellow := _mat(Color("f4b21a"))
	var red := _mat(Color("d8433a"), 0.0, 0.5)
	var white := _mat(Color("f2f2ee"), 0.1, 0.6)
	var copper := _mat(Color("c9793a"), 0.0, 0.35, 0.6)
	var brass := _mat(Color("d8b04a"), 0.0, 0.35, 0.5)
	var ember := _mat(Color("ff7a2a"), 2.2, 0.3)
	var glass := _mat(Color("9fe8ff"), 0.5, 0.1)
	var shell := _mat(Color("cfefff"), 0.1, 0.05)
	shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell.albedo_color.a = 0.28
	match name:
		"raffinaderi":
			_refinery(n, dark, deck, steel, lite, yellow, red, copper, glass)
		"laddare", "power_batteribank":
			_battery_station(n, name == "laddare", dark, deck, lite, yellow, copper)
		"rorbro":
			_part(n, _cyl(0.3, 0.34, 0.1, 12), dark, Vector3(0, 0.05, 0))
			_part(n, _cyl(0.22, 0.25, 0.82, 12), yellow, Vector3(0, 0.5, 0))
			for y in [0.19, 0.43, 0.78]:
				_part(n, _cyl(0.25, 0.25, 0.06, 12), dark, Vector3(0, float(y), 0))
			_part(n, _cyl(0.28, 0.28, 0.07, 12), steel, Vector3(0, 0.93, 0))
			_bolts(n, dark, Vector3(0, 0.97, 0), 0.22, 6, 0.04)
			_part(n, _cyl(0.25, 0.25, 0.18, 14), glass, Vector3(0, 0.62, 0)).name = "Fluid"
		"tank":
			# två gånger två rutor: en glascylinder där vätskan syns stiga och sjunka
			_part(n, _cyl(0.94, 0.98, 0.14, 24), dark, Vector3(0, 0.07, 0))
			_part(n, _cyl(0.84, 0.9, 0.11, 24), steel, Vector3(0, 0.195, 0))
			_bolts(n, dark, Vector3(0, 0.16, 0), 0.9, 12, 0.05)
			var tfl := _part(n, _cyl(0.72, 0.72, 1.4, 24), glass, Vector3(0, 0.95, 0))
			tfl.name = "Fluid"
			_part(n, _cyl(0.8, 0.8, 1.5, 24), shell, Vector3(0, 0.95, 0))
			for y in [0.72, 1.2]:
				_part(n, _cyl(0.815, 0.815, 0.05, 24, false), steel, Vector3(0, float(y), 0))
			_part(n, _cyl(0.86, 0.86, 0.1, 24), steel, Vector3(0, 1.74, 0))
			_part(n, _ball(0.8, 0.44), lite, Vector3(0, 1.79, 0))
			_part(n, _cyl(0.2, 0.22, 0.1, 12), dark, Vector3(0, 2.03, 0))
			_part(n, _cyl(0.24, 0.24, 0.03, 12), steel, Vector3(0, 2.09, 0))
			_bolts(n, dark, Vector3(0, 1.8, 0), 0.82, 12, 0.045)
			for i in 6:
				var ta := TAU * (i + 0.5) / 6.0
				_part(n, _box(0.06, 1.56, 0.06), steel, Vector3(cos(ta) * 0.83, 0.97, sin(ta) * 0.83), Vector3(0, -ta, 0))
			_ladder(n, dark, Vector3(0, 0.25, 0.87), 1.6, 0.0)
			# nivåstreck vid stegen och en mätare
			for i in 5:
				_part(n, _box(0.07, 0.015, 0.02), white, Vector3(0.2, 0.45 + 0.28 * i, 0.82))
			_gauge(n, dark, white, red, Vector3(-0.3, 0.5, 0.86), 0.0)
		"pump":
			_plinth(n, dark, deck, 1.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-0.83, 0.235, 0.86), Vector3(0.83, 0.235, 0.86), 10)
			# motorn: en liggande gul cylinder med kylflänsar, på två fötter
			_part(n, _cyl(0.34, 0.34, 0.86, 16), yellow, Vector3(-0.36, 0.66, -0.1), Vector3(0, 0, PI / 2))
			for i in 6:
				_part(n, _cyl(0.38, 0.38, 0.035, 16), dark, Vector3(-0.7 + 0.12 * i, 0.66, -0.1), Vector3(0, 0, PI / 2))
			_part(n, _cyl(0.24, 0.3, 0.1, 16), dark, Vector3(-0.84, 0.66, -0.1), Vector3(0, 0, PI / 2))
			for sx in [-0.62, -0.1]:
				_part(n, _box(0.12, 0.2, 0.7), dark, Vector3(float(sx), 0.32, -0.1))
			_part(n, _box(0.3, 0.2, 0.24), steel, Vector3(-0.36, 1.06, -0.1))
			# pumphuset: en snäcka med stigrör upp till synglaset
			_part(n, _cyl(0.4, 0.4, 0.26, 18), steel, Vector3(0.28, 0.66, -0.1), Vector3(0, 0, PI / 2))
			_flange(n, dark, lite, Vector3(0.43, 0.66, -0.1), 0.3, 0)
			_limb(n, steel, Vector3(0.28, 0.98, -0.1), Vector3(0.62, 0.7, 0.5), 0.09, 0.09, 8)
			_part(n, _cyl(0.17, 0.2, 0.46, 12), steel, Vector3(0.62, 0.47, 0.5))
			_flange(n, dark, lite, Vector3(0.62, 0.72, 0.5), 0.22)
			var pfl := _part(n, _ball(0.27, 0.54), glass, Vector3(0.62, 0.98, 0.5))
			pfl.name = "Fluid"
			_part(n, _cyl(0.1, 0.1, 0.06, 10), steel, Vector3(0.62, 1.26, 0.5))
			# manöverlåda med mätare och lampor
			_part(n, _box(0.4, 0.5, 0.16), steel, Vector3(-0.55, 0.5, 0.62))
			_part(n, _box(0.44, 0.04, 0.2), dark, Vector3(-0.55, 0.77, 0.62))
			_gauge(n, dark, white, red, Vector3(-0.63, 0.58, 0.71), 0.0, 0.08)
			_part(n, _box(0.06, 0.06, 0.03), _mat(Color("5dff8a"), 1.5, 0.3), Vector3(-0.44, 0.62, 0.71))
			_part(n, _box(0.06, 0.06, 0.03), red, Vector3(-0.44, 0.5, 0.71))
			var wheel := Node3D.new()
			wheel.name = "Spin"
			wheel.position = Vector3(-0.36, 1.2, -0.1)
			n.add_child(wheel)
			_part(wheel, _cyl(0.1, 0.1, 0.1, 10), dark, Vector3.ZERO)
			for i in 4:
				_part(wheel, _box(0.34, 0.02, 0.12), steel, Vector3(cos(i * PI / 2) * 0.2, 0.03, sin(i * PI / 2) * 0.2), Vector3(0.3, -i * PI / 2, 0))
			_part(n, _rim(0.4, 0.028), dark, Vector3(-0.36, 1.2, -0.1))
		"post":
			_part(n, _cyl(0.22, 0.3, 0.12, 12), dark, Vector3(0, 0.06, 0))
			_part(n, _cyl(0.15, 0.18, 0.1, 12), steel, Vector3(0, 0.17, 0))
			_part(n, _cyl(0.065, 0.065, 1.3, 10), steel, Vector3(0, 0.8, 0))
			var pofl := _part(n, _cyl(0.12, 0.12, 0.3, 12), glass, Vector3(0, 0.62, 0))
			pofl.name = "Fluid"
			for y in [0.45, 0.79]:
				_part(n, _cyl(0.14, 0.14, 0.04, 12), dark, Vector3(0, float(y), 0))
			_part(n, _cyl(0.09, 0.09, 0.03, 10), red, Vector3(0.12, 1.0, 0), Vector3(0, 0, PI / 2))
			_part(n, _cyl(0.02, 0.02, 0.1, 6), dark, Vector3(0.07, 1.0, 0), Vector3(0, 0, PI / 2))
			# spridaren: ett kors med fyra munstycken under en blå hatt
			var blue := _mat(Color("4aa8e8"), 0.2, 0.3)
			_part(n, _box(0.72, 0.04, 0.05), steel, Vector3(0, 1.4, 0))
			_part(n, _box(0.05, 0.04, 0.72), steel, Vector3(0, 1.4, 0))
			for i in 4:
				_part(n, _cyl(0.05, 0.025, 0.08, 8), blue, Vector3(cos(i * PI / 2) * 0.34, 1.35, sin(i * PI / 2) * 0.34))
			_part(n, _cyl(0.06, 0.28, 0.1, 14), blue, Vector3(0, 1.5, 0))
			_part(n, _ball(0.06, 0.1), steel, Vector3(0, 1.57, 0))
		"extraktor":
			# en tratt för bark upptill, en press i en ram och ett glasrör där saven syns
			_plinth(n, dark, deck, 1.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-0.83, 0.235, 0.86), Vector3(0.83, 0.235, 0.86), 10)
			_part(n, _box(1.24, 0.86, 1.24), steel, Vector3(0, 0.67, 0))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_part(n, _box(0.13, 1.36, 0.13), dark, Vector3(float(sx) * 0.66, 0.9, float(sz) * 0.66))
			for sz in [-0.66, 0.66]:
				_part(n, _box(1.45, 0.1, 0.13), dark, Vector3(0, 1.53, float(sz)))
			for sx in [-0.66, 0.66]:
				_part(n, _box(0.13, 0.1, 1.45), dark, Vector3(float(sx), 1.53, 0))
			# presskolven syns i en glugg, med galler och en panel
			_part(n, _box(0.7, 0.4, 0.04), dark, Vector3(0, 0.74, 0.63))
			for i in 5:
				_part(n, _box(0.03, 0.4, 0.05), lite, Vector3(-0.28 + 0.14 * i, 0.74, 0.64))
			_part(n, _box(0.5, 0.2, 0.05), lite, Vector3(-0.2, 0.36, 0.63))
			_gauge(n, dark, white, red, Vector3(0.36, 0.38, 0.64), 0.0, 0.09)
			for i in 4:
				_part(n, _box(0.04, 0.5, 0.26), dark, Vector3(-0.63, 0.7, -0.42 + 0.28 * i))
			_part(n, _cyl(0.78, 0.36, 0.56, 4), yellow, Vector3(0, 1.5, 0), Vector3(0, PI / 4, 0))
			_part(n, _cyl(0.83, 0.8, 0.07, 4), dark, Vector3(0, 1.8, 0), Vector3(0, PI / 4, 0))
			# Bark under skruven. Ljusare flisor gör rörelsen tydlig från ovan.
			_part(n, _box(0.976, 0.04, 0.976), _mat(Color("79452c")), Vector3(0, 1.824, 0))
			for j in 8:
				var a := j * PI / 4 + 0.26
				_part(n, _box(0.19, 0.031, 0.082), brass if j % 3 else copper, Vector3(cos(a) * 0.369, 1.852, sin(a) * 0.369), Vector3(0, a * 2.0, 0))
			_part(n, _box(0.81, 0.37, 0.047), deck, Vector3(0, 0.72, -0.622))
			for side in [-1, 1]:
				_part(n, _box(0.086, 0.286, 0.036), yellow, Vector3(side * 0.285, 0.72, -0.652))
			_part(n, _cyl(0.36, 0.3, 0.14, 4), dark, Vector3(0, 1.16, 0), Vector3(0, PI / 4, 0))
			# savröret i hörnet, med lock, botten och ett rör in från pressen
			var efl := _part(n, _cyl(0.15, 0.15, 1.0, 12), glass, Vector3(0.74, 0.8, -0.74))
			efl.name = "Fluid"
			_part(n, _cyl(0.19, 0.19, 0.08, 12), dark, Vector3(0.74, 0.28, -0.74))
			_part(n, _cyl(0.19, 0.19, 0.08, 12), dark, Vector3(0.74, 1.32, -0.74))
			_limb(n, copper, Vector3(0.6, 0.45, -0.3), Vector3(0.74, 0.4, -0.6), 0.05, 0.05, 6)
			var screw := Node3D.new()
			screw.name = "Spin"
			screw.position = Vector3(0, 1.907, 0)
			n.add_child(screw)
			_part(screw, _cyl(0.08, 0.08, 0.5, 8), steel, Vector3(0, -0.2, 0))
			_part(screw, _box(0.9, 0.06, 0.14), lite, Vector3.ZERO)
			_part(screw, _box(0.14, 0.06, 0.9), dark, Vector3.ZERO)
			_part(screw, _cyl(0.12, 0.12, 0.1, 10), red, Vector3(0, 0.05, 0))
		"destillator":
			# en kopparpanna med eldstad och en hög kolonn, med en svanhals emellan
			_plinth(n, dark, deck, 1.8, 1.8)
			_part(n, _cyl(0.6, 0.66, 0.3, 16), dark, Vector3(-0.32, 0.37, -0.2))
			_part(n, _box(0.36, 0.14, 0.06), ember, Vector3(-0.32, 0.36, 0.44))
			_part(n, _box(0.44, 0.22, 0.05), dark, Vector3(-0.32, 0.36, 0.42))
			_part(n, _cyl(0.5, 0.6, 0.8, 16), copper, Vector3(-0.32, 0.92, -0.2))
			_part(n, _ball(0.5, 0.62), copper, Vector3(-0.32, 1.32, -0.2))
			for y in [0.62, 1.22]:
				_part(n, _cyl(0.62 if y < 1.0 else 0.53, 0.62 if y < 1.0 else 0.53, 0.06, 16, false), steel, Vector3(-0.32, float(y), -0.2))
				_bolts(n, dark, Vector3(-0.32, float(y), -0.2), 0.63 if y < 1.0 else 0.54, 10, 0.04)
			_part(n, _cyl(0.12, 0.16, 0.2, 10), copper, Vector3(-0.32, 1.68, -0.2))
			_gauge(n, dark, white, red, Vector3(-0.32, 1.0, 0.36), 0.0)
			# svanhalsen
			_limb(n, copper, Vector3(-0.32, 1.76, -0.2), Vector3(-0.1, 2.2, 0.0), 0.07, 0.07, 8)
			_limb(n, copper, Vector3(-0.1, 2.2, 0.0), Vector3(0.36, 2.26, 0.3), 0.07, 0.07, 8)
			_limb(n, copper, Vector3(0.36, 2.26, 0.3), Vector3(0.5, 2.1, 0.4), 0.07, 0.07, 8)
			# kolonnen: flänsar, kylslinga, en liten plattform och en stege
			_part(n, _cyl(0.3, 0.34, 0.16, 14), dark, Vector3(0.5, 0.32, 0.4))
			_part(n, _cyl(0.22, 0.22, 1.9, 14), steel, Vector3(0.5, 1.3, 0.4))
			for y in [0.7, 1.55, 2.2]:
				_flange(n, lite, dark, Vector3(0.5, float(y), 0.4), 0.28)
			for i in 4:
				_part(n, _cyl(0.27, 0.27, 0.035, 14, false), copper, Vector3(0.5, 1.68 + 0.1 * i, 0.4))
			var dfl := _part(n, _cyl(0.25, 0.25, 0.5, 14), glass, Vector3(0.5, 1.12, 0.4))
			dfl.name = "Fluid"
			_part(n, _cyl(0.1, 0.24, 0.16, 14), steel, Vector3(0.5, 2.33, 0.4))
			_ladder(n, dark, Vector3(0.78, 0.24, 0.4), 1.3, PI / 2)
			var dspin := Node3D.new()
			dspin.name = "Spin"
			dspin.position = Vector3(0.5, 2.46, 0.4)
			n.add_child(dspin)
			_part(dspin, _cyl(0.03, 0.03, 0.12, 6), dark, Vector3.ZERO)
			_part(dspin, _box(0.5, 0.05, 0.1), dark, Vector3(0, 0.06, 0))
			_part(dspin, _box(0.1, 0.05, 0.5), red, Vector3(0, 0.06, 0))
		"smaltare":
			# en öppen gryta på en eldstad, där is blir vatten
			_plinth(n, dark, deck, 1.8, 1.8)
			_part(n, _cyl(0.8, 0.86, 0.34, 18), dark, Vector3(0, 0.39, 0))
			for i in 5:
				_part(n, _box(0.1, 0.2, 0.06), ember, Vector3(-0.3 + 0.15 * i, 0.38, 0.83))
			_part(n, _box(0.86, 0.05, 0.08), steel, Vector3(0, 0.52, 0.84))
			_part(n, _box(0.86, 0.05, 0.08), steel, Vector3(0, 0.26, 0.84))
			_part(n, _cyl(0.84, 0.72, 0.66, 18), steel, Vector3(0, 0.89, 0))
			_part(n, _cyl(0.9, 0.9, 0.07, 18), lite, Vector3(0, 1.2, 0))
			_part(n, _cyl(0.775, 0.775, 0.024, 18), deck, Vector3(0, 1.236, 0))
			_part(n, _cyl(0.875, 0.875, 0.05, 18, false), dark, Vector3(0, 0.78, 0))
			_bolts(n, dark, Vector3(0, 1.0, 0), 0.82, 12, 0.05)
			for sx in [-1.0, 1.0]:
				_part(n, _cyl(0.1, 0.1, 0.2, 10), dark, Vector3(float(sx) * 0.92, 0.95, 0), Vector3(0, 0, PI / 2))
				_part(n, _box(0.1, 0.7, 0.26), dark, Vector3(float(sx) * 0.98, 0.58, 0))
			var sfl := _part(n, _cyl(0.746, 0.746, 0.022, 18), glass, Vector3(0, 1.256, 0))
			sfl.name = "Fluid"
			var ice := _mat(Color("d6f4ff"), 0.3, 0.15)
			_part(n, _box(0.3, 0.22, 0.26), ice, Vector3(0.2, 1.302, -0.15), Vector3(0.2, 0.5, 0.1))
			_part(n, _box(0.2, 0.18, 0.22), ice, Vector3(-0.3, 1.298, 0.2), Vector3(0.1, 1.2, 0.3))
			_part(n, _box(0.16, 0.14, 0.14), ice, Vector3(-0.1, 1.285, -0.4), Vector3(0.4, 0.2, 0.2))
			# rökrör baktill
			_part(n, _cyl(0.09, 0.11, 1.5, 10), dark, Vector3(-0.66, 1.0, -0.66))
			_part(n, _cyl(0.17, 0.09, 0.1, 10), dark, Vector3(-0.66, 1.8, -0.66))
		"fraktionator":
			# tre gånger två rutor: en liggande panna och tre kolonner i fallande höjd, en för varje vätska som kommer ut
			_plinth(n, dark, deck, 2.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-1.33, 0.235, 0.86), Vector3(1.33, 0.235, 0.86), 14)
			# pannan med eldstad under
			_part(n, _box(2.2, 0.26, 0.6), dark, Vector3(0, 0.37, 0.45))
			for i in 7:
				_part(n, _box(0.12, 0.14, 0.05), ember, Vector3(-0.72 + 0.24 * i, 0.37, 0.76))
			_part(n, _cyl(0.36, 0.36, 2.1, 16), copper, Vector3(0, 0.86, 0.45), Vector3(0, 0, PI / 2))
			for sx in [-1.0, 1.0]:
				_part(n, _ball(0.36, 0.4), copper, Vector3(float(sx) * 1.05, 0.86, 0.45), Vector3(0, 0, PI / 2))
			for i in 4:
				_part(n, _cyl(0.38, 0.38, 0.06, 16, false), steel, Vector3(-0.78 + 0.52 * i, 0.86, 0.45), Vector3(0, 0, PI / 2))
			_gauge(n, dark, white, red, Vector3(-0.52, 0.9, 0.82), 0.0)
			_gauge(n, dark, white, red, Vector3(0.0, 0.9, 0.82), 0.0)
			var fcols := [Color("9a4a22"), Color("3fc46a"), Color("b9f25a")]
			for i in 3:
				var fh: float = 2.6 - 0.6 * i
				var fx: float = -0.9 + 0.9 * i
				_part(n, _cyl(0.34, 0.38, 0.16, 14), dark, Vector3(fx, 0.32, -0.35))
				_part(n, _cyl(0.27, 0.27, fh, 14), steel, Vector3(fx, 0.24 + fh / 2.0, -0.35))
				var k := int(fh / 0.6)
				for j in k:
					_flange(n, lite, dark, Vector3(fx, 0.75 + 0.6 * j, -0.35), 0.32)
				_part(n, _cyl(0.3, 0.3, 0.18, 14), _mat(fcols[i], 0.6, 0.3), Vector3(fx, 0.24 + fh - 0.3, -0.35))
				_part(n, _ball(0.27, 0.3), lite, Vector3(fx, 0.24 + fh, -0.35))
				_part(n, _cyl(0.05, 0.05, 0.16, 8), dark, Vector3(fx, 0.44 + fh, -0.35))
				# ångröret från pannan
				_limb(n, copper, Vector3(fx, 1.18, 0.45), Vector3(fx, 1.4, 0.1), 0.07, 0.07, 8)
				_limb(n, copper, Vector3(fx, 1.4, 0.1), Vector3(fx, 1.2, -0.14), 0.07, 0.07, 8)
			# gångbrygga mellan kolonnerna med räcke, och en stege upp
			_part(n, _box(2.3, 0.04, 0.3), dark, Vector3(0, 1.5, -0.02))
			for i in 6:
				_part(n, _box(0.025, 0.3, 0.025), yellow, Vector3(-1.1 + 0.44 * i, 1.67, 0.12))
			_part(n, _box(2.3, 0.03, 0.03), yellow, Vector3(0, 1.82, 0.12))
			_ladder(n, dark, Vector3(1.22, 0.24, -0.02), 1.3, PI / 2)
			var ffl := _part(n, _ball(0.24, 0.48), glass, Vector3(1.18, 0.62, 0.62))
			ffl.name = "Fluid"
			_part(n, _cyl(0.14, 0.18, 0.16, 10), dark, Vector3(1.18, 0.32, 0.62))
			var fspin := Node3D.new()
			fspin.name = "Spin"
			fspin.position = Vector3(-0.9, 3.12, -0.35)
			n.add_child(fspin)
			_part(fspin, _box(0.6, 0.05, 0.1), dark, Vector3.ZERO)
			_part(fspin, _box(0.1, 0.05, 0.6), red, Vector3.ZERO)
		"spjalkare":
			# ett tryckklot på fyra ben med en gul ring: här slås en vätska sönder till en annan
			_plinth(n, dark, deck, 1.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-0.83, 0.235, 0.86), Vector3(0.83, 0.235, 0.86), 10)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_limb(n, dark, Vector3(float(sx) * 0.7, 0.22, float(sz) * 0.7), Vector3(float(sx) * 0.42, 0.8, float(sz) * 0.42), 0.07, 0.06, 6)
			_part(n, _ball(0.7, 1.3), steel, Vector3(0, 1.0, 0))
			_part(n, _cyl(0.73, 0.73, 0.14, 18, false), yellow, Vector3(0, 1.0, 0))
			_bolts(n, dark, Vector3(0, 1.0, 0), 0.74, 14, 0.05)
			_part(n, _cyl(0.5, 0.36, 0.1, 16, false), ember, Vector3(0, 0.5, 0))
			_part(n, _cyl(0.2, 0.3, 0.2, 12), steel, Vector3(0, 1.68, 0))
			_flange(n, lite, dark, Vector3(0, 1.8, 0), 0.26)
			# rörslingan på sidan, mätare och ett synglas
			_limb(n, copper, Vector3(-0.62, 0.8, 0.2), Vector3(-0.86, 1.1, 0.2), 0.05, 0.05, 6)
			_limb(n, copper, Vector3(-0.86, 1.1, 0.2), Vector3(-0.86, 1.4, -0.1), 0.05, 0.05, 6)
			_limb(n, copper, Vector3(-0.86, 1.4, -0.1), Vector3(-0.5, 1.5, -0.2), 0.05, 0.05, 6)
			_gauge(n, dark, white, red, Vector3(0, 1.0, 0.72), 0.0, 0.12)
			var cfl := _part(n, _cyl(0.17, 0.17, 0.6, 12), glass, Vector3(0.72, 0.6, -0.72))
			cfl.name = "Fluid"
			_part(n, _cyl(0.2, 0.2, 0.07, 12), dark, Vector3(0.72, 0.28, -0.72))
			_part(n, _cyl(0.2, 0.2, 0.07, 12), dark, Vector3(0.72, 0.92, -0.72))
			_limb(n, steel, Vector3(0.72, 0.95, -0.72), Vector3(0.45, 1.1, -0.45), 0.05, 0.05, 6)
			var cspin := Node3D.new()
			cspin.name = "Spin"
			cspin.position = Vector3(0, 1.92, 0)
			n.add_child(cspin)
			_part(cspin, _cyl(0.03, 0.03, 0.16, 6), dark, Vector3(0, -0.04, 0))
			_part(cspin, _rim(0.3, 0.031), red, Vector3.ZERO)
			_part(cspin, _box(0.6, 0.035, 0.05), red, Vector3.ZERO)
			_part(cspin, _box(0.05, 0.035, 0.6), red, Vector3.ZERO)
		"ventil":
			# ett rörstycke med flänsar, ventilhus, ratt och en pil som visar åt vilket håll vätskan släpps (mot -Z)
			_part(n, _cyl(0.12, 0.12, 1.0, 12), steel, Vector3(0, 0.3, 0), Vector3(PI / 2, 0, 0))
			for sz in [-0.44, 0.44]:
				_flange(n, dark, lite, Vector3(0, 0.3, float(sz)), 0.18, 2)
			_part(n, _cyl(0.05, 0.08, 0.14, 8), steel, Vector3(0, 0.07, 0))
			_part(n, _cyl(0.21, 0.21, 0.4, 12), yellow, Vector3(0, 0.3, 0), Vector3(PI / 2, 0, 0))
			_part(n, _cyl(0.14, 0.18, 0.16, 12), yellow, Vector3(0, 0.52, 0))
			_part(n, _cyl(0.17, 0.17, 0.04, 12), dark, Vector3(0, 0.6, 0))
			_bolts(n, lite, Vector3(0, 0.62, 0), 0.13, 6, 0.035)
			_part(n, _box(0.07, 0.03, 0.26), white, Vector3(0, 0.64, 0.06))
			_part(n, _cyl(0.0, 0.14, 0.18, 3), white, Vector3(0, 0.64, -0.16), Vector3(-PI / 2, 0, 0))
			_part(n, _cyl(0.025, 0.025, 0.14, 6), dark, Vector3(0.26, 0.3, 0), Vector3(0, 0, PI / 2))
			var vspin := Node3D.new()
			vspin.name = "Spin"
			vspin.position = Vector3(0.34, 0.3, 0)
			n.add_child(vspin)
			_part(vspin, _rim(0.17, 0.024), red, Vector3.ZERO, Vector3(0, 0, PI / 2))
			_part(vspin, _box(0.03, 0.32, 0.04), red, Vector3.ZERO)
			_part(vspin, _box(0.03, 0.04, 0.32), red, Vector3.ZERO)
			_part(vspin, _cyl(0.047, 0.047, 0.06, 6), lite, Vector3.ZERO, Vector3(0, 0, PI / 2))
		"skordare":
			# en mast med en svängarm som bär en gripklo med sågklinga, en tratt för skott och en korg för barken
			var leaf := _mat(Color("6fcf4f"), 0.0, 0.8)
			var barkm := _mat(Color("e0a23c"), 0.0, 0.8)
			_plinth(n, dark, deck, 1.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-0.83, 0.235, 0.86), Vector3(0.83, 0.235, 0.86), 10)
			_part(n, _cyl(0.4, 0.46, 0.3, 14), dark, Vector3(0, 0.37, 0))
			_part(n, _cyl(0.3, 0.34, 0.5, 14), yellow, Vector3(0, 0.77, 0))
			_flange(n, lite, dark, Vector3(0, 1.04, 0), 0.36)
			_part(n, _cyl(0.14, 0.16, 0.9, 12), steel, Vector3(0, 1.5, 0))
			_gauge(n, dark, white, red, Vector3(0, 0.8, 0.33), 0.0, 0.09)
			# barkkorgen: galler med bark i
			_part(n, _box(0.6, 0.06, 0.6), dark, Vector3(0.52, 0.28, -0.52))
			for i in 4:
				var ca := i * PI / 2
				_part(n, _box(0.6, 0.36, 0.03), steel, Vector3(0.52 + sin(ca) * 0.29, 0.47, -0.52 + cos(ca) * 0.29), Vector3(0, ca, 0))
			for i in 4:
				_part(n, _box(0.22, 0.07, 0.12), barkm, Vector3(0.44 + 0.07 * i, 0.36 + 0.06 * i, -0.6 + 0.06 * i), Vector3(0, 0.6 * i, 0.1))
			# skottratten
			_part(n, _cyl(0.3, 0.14, 0.34, 4), yellow, Vector3(-0.52, 0.62, -0.52), Vector3(0, PI / 4, 0))
			_part(n, _cyl(0.33, 0.31, 0.05, 4), dark, Vector3(-0.52, 0.8, -0.52), Vector3(0, PI / 4, 0))
			_part(n, _box(0.2, 0.26, 0.2), steel, Vector3(-0.52, 0.36, -0.52))
			for i in 3:
				_part(n, _ball(0.07, 0.12), leaf, Vector3(-0.58 + 0.07 * i, 0.84, -0.5 - 0.04 * i))
			var harm := Node3D.new()
			harm.name = "Spin"
			harm.position = Vector3(0, 1.98, 0)
			n.add_child(harm)
			_part(harm, _cyl(0.2, 0.2, 0.14, 12), dark, Vector3.ZERO)
			_part(harm, _box(1.5, 0.1, 0.14), yellow, Vector3(0.5, 0.02, 0))
			_part(harm, _box(0.3, 0.2, 0.22), dark, Vector3(-0.36, 0.02, 0))
			_part(harm, _box(0.115, 0.34, 0.125), dark, Vector3(0.03, 0.194, 0))
			_part(harm, _box(1.134, 0.055, 0.074), steel, Vector3(0.59, 0.2, 0), Vector3(0, 0, -0.241))
			_stripes(harm, yellow, dark, Vector3(0.12, 0.078, 0), Vector3(0.944, 0.078, 0), 9, 0.018, 0.142)
			_part(harm, _cyl(0.05, 0.05, 0.5, 8), steel, Vector3(1.2, -0.25, 0))
			_part(harm, _cyl(0.2, 0.2, 0.03, 14), lite, Vector3(1.2, -0.5, 0))
			_part(harm, _cyl(0.06, 0.06, 0.06, 8), red, Vector3(1.2, -0.5, 0))
			for sz in [-0.1, 0.1]:
				_part(harm, _box(0.04, 0.22, 0.04), dark, Vector3(1.2, -0.38, float(sz)), Vector3(0.3 * signf(float(sz)), 0, 0))
		"tappverk":
			# en fyllstation: kärlen står på en vridskiva under en arm med slang, och en glaskupa visar drivmedlet
			_plinth(n, dark, deck, 1.8, 1.8)
			_stripes(n, yellow, dark, Vector3(-0.83, 0.235, 0.86), Vector3(0.83, 0.235, 0.86), 10)
			_part(n, _box(0.5, 1.4, 0.5), steel, Vector3(-0.55, 0.94, -0.55))
			_part(n, _box(0.56, 0.08, 0.56), dark, Vector3(-0.55, 0.28, -0.55))
			_part(n, _box(0.56, 0.06, 0.56), dark, Vector3(-0.55, 1.66, -0.55))
			_part(n, _box(0.34, 0.5, 0.03), dark, Vector3(-0.55, 1.1, -0.29))
			_gauge(n, dark, white, red, Vector3(-0.55, 1.22, -0.28), 0.0, 0.09)
			_part(n, _box(0.06, 0.06, 0.03), _mat(Color("5dff8a"), 1.5, 0.3), Vector3(-0.63, 0.98, -0.27))
			_part(n, _box(0.06, 0.06, 0.03), red, Vector3(-0.47, 0.98, -0.27))
			for i in 3:
				_part(n, _box(0.03, 0.3, 0.3), dark, Vector3(-0.29, 0.6 + 0.0 * i, -0.67 + 0.12 * i))
			_part(n, _cyl(0.26, 0.28, 0.08, 14), dark, Vector3(-0.55, 1.73, -0.55))
			var bfl := _part(n, _ball(0.24, 0.48), _mat(Color("3fc46a"), 0.8, 0.15), Vector3(-0.55, 1.95, -0.55))
			bfl.name = "Tank"
			# armen med slang och munstycke över skivan
			_part(n, _box(1.15, 0.14, 0.2), yellow, Vector3(0.0, 1.5, -0.55))
			_part(n, _box(0.2, 0.14, 0.75), yellow, Vector3(0.45, 1.5, -0.2))
			_limb(n, dark, Vector3(0.45, 1.44, 0.1), Vector3(0.5, 1.1, 0.24), 0.045, 0.045, 6)
			_limb(n, dark, Vector3(0.5, 1.1, 0.24), Vector3(0.42, 0.86, 0.2), 0.045, 0.045, 6)
			_part(n, _cyl(0.07, 0.03, 0.16, 8), steel, Vector3(0.42, 0.78, 0.2))
			# vridskivan med tre kärl
			_part(n, _cyl(0.56, 0.6, 0.06, 18), dark, Vector3(0.35, 0.27, 0.2))
			_part(n, _cyl(0.5, 0.5, 0.05, 18), steel, Vector3(0.35, 0.32, 0.2))
			for i in 3:
				var vp := Vector3(0.35 + 0.28 * cos(i * 2.1), 0.0, 0.2 + 0.28 * sin(i * 2.1))
				_part(n, _cyl(0.11, 0.11, 0.26, 10), brass, vp + Vector3(0, 0.48, 0))
				_part(n, _ball(0.11, 0.1), brass, vp + Vector3(0, 0.61, 0))
				_part(n, _cyl(0.035, 0.035, 0.07, 6), dark, vp + Vector3(0, 0.68, 0))
				_part(n, _cyl(0.115, 0.115, 0.04, 10, false), _mat(Color("3fc46a"), 1.0, 0.2), vp + Vector3(0, 0.46, 0))
			var bspin := Node3D.new()
			bspin.name = "Spin"
			bspin.position = Vector3(0.35, 0.36, 0.2)
			n.add_child(bspin)
			_part(bspin, _box(0.9, 0.025, 0.05), dark, Vector3.ZERO)
			_part(bspin, _box(0.05, 0.025, 0.9), dark, Vector3.ZERO)
		"power_biokraft":
			# en motor med svänghjul, kylare och två avgasrör; Glow lyser grönt när den går
			var green := _mat(Color("2f7d4a"), 0.0, 0.5)
			_plinth(n, dark, deck, 1.8, 1.8)
			_part(n, _box(1.3, 0.7, 0.9), green, Vector3(0.05, 0.6, 0.2))
			_part(n, _box(1.36, 0.08, 0.96), dark, Vector3(0.05, 0.28, 0.2))
			for i in 6:
				_part(n, _box(0.12, 0.2, 0.84), dark, Vector3(-0.47 + 0.21 * i, 1.03, 0.2))
			_part(n, _box(1.24, 0.12, 0.5), steel, Vector3(0.05, 1.18, 0.2))
			_bolts(n, dark, Vector3(0.05, 1.25, 0.2), 0.2, 6, 0.05)
			# kylaren framtill, med lameller
			_part(n, _box(0.12, 0.6, 0.8), dark, Vector3(0.78, 0.62, 0.2))
			for i in 6:
				_part(n, _box(0.03, 0.56, 0.05), lite, Vector3(0.85, 0.62, -0.13 + 0.13 * i))
			# svänghjulet på andra gaveln, bakom ett skydd
			_part(n, _cyl(0.36, 0.36, 0.12, 18), yellow, Vector3(-0.7, 0.62, 0.2), Vector3(0, 0, PI / 2))
			_part(n, _cyl(0.14, 0.14, 0.16, 10), dark, Vector3(-0.7, 0.62, 0.2), Vector3(0, 0, PI / 2))
			_part(n, _cyl(0.4, 0.4, 0.05, 18, false), dark, Vector3(-0.78, 0.62, 0.2), Vector3(0, 0, PI / 2))
			# avgasrören med krage och hatt
			for sx in [-0.4, 0.5]:
				_part(n, _cyl(0.09, 0.11, 1.2, 10), steel, Vector3(float(sx), 1.25, -0.5))
				_part(n, _cyl(0.13, 0.13, 0.08, 10), dark, Vector3(float(sx), 1.0, -0.5))
				_part(n, _cyl(0.16, 0.09, 0.1, 10), dark, Vector3(float(sx), 1.9, -0.5))
				_limb(n, steel, Vector3(float(sx), 0.75, -0.2), Vector3(float(sx), 0.75, -0.5), 0.09, 0.1, 8)
			# bränslekärlet och röret in
			_part(n, _cyl(0.26, 0.26, 0.6, 14), yellow, Vector3(0.05, 0.55, -0.6), Vector3(0, 0, PI / 2))
			for sx in [-0.26, 0.36]:
				_part(n, _cyl(0.28, 0.28, 0.05, 14, false), dark, Vector3(float(sx), 0.55, -0.6), Vector3(0, 0, PI / 2))
			_limb(n, copper, Vector3(0.05, 0.8, -0.6), Vector3(0.05, 0.95, -0.2), 0.04, 0.04, 6)
			_gauge(n, dark, white, red, Vector3(-0.3, 0.7, 0.66), 0.0)
			var bglow := Node3D.new()
			bglow.name = "Glow"
			n.add_child(bglow)
			_part(bglow, _box(0.8, 0.1, 0.05), _mat(Color("5dff8a"), 2.5, 0.3), Vector3(0.2, 0.75, 0.66))

## Samma detaljer används på banden, i receptboken och i ryggsäcken.
## Inga texturer på små varor. Då kan färg, glans och ljus ritas med en yta per sort.
const CARGO := ["item_metall", "item_koppar", "item_kisel", "item_plat", "item_trad", "item_wafer",
	"item_motor", "item_ram", "item_kretskort", "item_sensor", "item_servo", "item_sondmodul",
	"item_kol", "item_folie", "item_grafit", "item_kolfiber", "item_stal", "item_tryckkarl",
	"item_bauxit", "item_litium", "item_aluminium", "item_batteri", "item_laddat", "item_kraftmodul"]

static func _cargo(n: Node3D, name: String) -> void:
	var dark := _mat(Color("202937"), 0.0, 0.55, 0.22)
	var rim := _mat(Color("66768d"), 0.0, 0.42, 0.35)
	var metal := _mat(Color("c3d2e1"), 0.0, 0.34, 0.5)
	var enamel := _mat(Color("e5eef5"), 0.0, 0.42, 0.14)
	var brass := _mat(Color("f0ae3e"), 0.0, 0.35, 0.48)
	var copper := _mat(Color("e17d3d"), 0.0, 0.28, 0.42)
	var teal := _mat(Color("23bda8"), 0.04, 0.4)
	var lamp := _mat(Color("65e9ff"), 0.52, 0.18)
	var along_x := Vector3(0, 0, PI / 2)
	match name:
		"item_metall", "item_koppar", "item_kol", "item_bauxit":
			var ore := metal
			var accent := enamel
			var stone := rim
			if name == "item_koppar":
				ore = copper
				stone = _mat(Color("8e4834"))
				accent = teal
			elif name == "item_kol":
				ore = _mat(Color("1d222b"), 0.0, 0.3)
				stone = _mat(Color("0b0e16"))
				accent = _mat(Color("46546b"), 0.0, 0.29)
			elif name == "item_bauxit":
				stone = _mat(Color("892e26"))
				ore = _mat(Color("e75128"))
				accent = _mat(Color("ffbb75"))
			_rock(n, stone, Vector3(0, 0.073, 0), Vector3(0.155, 0.09, 0.133), 20)
			_rock(n, ore, Vector3(0.018, 0.133, 0), Vector3(0.13, 0.096, 0.11), 24, Vector3(0.1, 0, -0.3))
			_rock(n, ore, Vector3(-0.09, 0.09, 0.04), Vector3(0.075, 0.066, 0.08), 75)
			_rock(n, accent, Vector3(-0.043, 0.162, 0.064), Vector3(0.051, 0.036, 0.049), 31)
			_rock(n, accent, Vector3(0.078, 0.073, 0.105), Vector3(0.036, 0.03, 0.04), 52)
		"item_kisel", "item_litium":
			var green := name == "item_litium"
			var tip := _mat(Color("53edbc" if green else "91acff"), 0.1, 0.2)
			var base := _mat(Color("189e8e" if green else "5267cc"), 0.05, 0.35)
			_rock(n, enamel if green else rim, Vector3(0, 0.05, 0), Vector3(0.14, 0.065, 0.12), 74)
			_crystal(n, tip, Vector3(0, 0.052, 0), 0.07, 0.256, Vector3(-0.13, 0.2, 0.14))
			_crystal(n, base, Vector3(-0.042, 0.04, 0.03), 0.047, 0.179, Vector3(0.1, 0, 0.59))
			_crystal(n, tip, Vector3(0.05, 0.04, 0.02), 0.05, 0.188, Vector3(0.3, 0, -0.43))
		"item_aluminium", "item_plat", "item_grafit":
			if name == "item_aluminium":
				# Tre korta gjuttackor med fasad överkant.
				for i in 3:
					var z := (i - 0.5) * 0.117 if i < 2 else 0.0
					var y := 0.041 if i < 2 else 0.123
					_part(n, _box(0.32, 0.054, 0.112), metal, Vector3(0, y - 0.014, z))
					_part(n, _box(0.295, 0.028, 0.09), enamel, Vector3(0, y + 0.027, z))
				for side in [-1, 1]:
					_part(n, _box(0.026, 0.168, 0.106), teal, Vector3(0.09 * side, 0.084, 0))
			elif name == "item_plat":
				for i in 4:
					_part(n, _box(0.28, 0.024, 0.255), metal, Vector3(0, 0.012 + 0.032 * i, 0))
				for x in [-0.091, 0.091]:
					_part(n, _box(0.022, 0.13, 0.261), rim, Vector3(x, 0.063, 0))
				_part(n, _box(0.068, 0.006, 0.04), enamel, Vector3(-0.019, 0.124, 0.07))
			else:
				for i in 3:
					_part(n, _cyl(0.137, 0.145, 0.056, 6), dark, Vector3(0, 0.03 + 0.061 * i, 0))
					_part(n, _cyl(0.135, 0.135, 0.009, 6), rim, Vector3(0, 0.059 + 0.061 * i, 0))
				_part(n, _box(0.051, 0.196, 0.26), metal, Vector3(0.02, 0.097, 0))
		"item_trad", "item_kolfiber":
			var wire := name == "item_trad"
			var reel := copper if wire else dark
			var thread := _mat(Color("ffae61") if wire else Color("4a5b71"), 0.0, 0.37, 0.35)
			var edge := dark if wire else rim
			for i in 7:
				_part(n, _cyl(0.098, 0.105, 0.036, 10), reel, Vector3(0.036 * (i - 3), 0.125, 0), along_x)
				if i % 2 == 0:
					_part(n, _cyl(0.106, 0.106, 0.011, 10), thread, Vector3(0.036 * (i - 3), 0.125, 0), along_x)
			for side in [-1, 1]:
				_part(n, _cyl(0.126, 0.126, 0.023, 12), edge, Vector3(0.132 * side, 0.125, 0), along_x)
				_part(n, _cyl(0.062, 0.062, 0.012, 10), brass if wire else teal, Vector3(0.148 * side, 0.125, 0), along_x)
				_part(n, _cyl(0.032, 0.032, 0.014, 8), dark, Vector3(0.152 * side, 0.125, 0), along_x)
		"item_folie":
			_part(n, _box(0.27, 0.012, 0.23), copper, Vector3(0, 0.006, 0.04))
			_part(n, _cyl(0.078, 0.078, 0.27, 12), copper, Vector3(0, 0.078, -0.064), along_x)
			for side in [-1, 1]:
				_part(n, _cyl(0.057, 0.057, 0.01, 12), brass, Vector3(0.136 * side, 0.078, -0.064), along_x)
				_part(n, _cyl(0.032, 0.032, 0.01, 12), dark, Vector3(0.143 * side, 0.078, -0.064), along_x)
		"item_stal":
			var blue := _mat(Color("7f9ec4"), 0.0, 0.32, 0.42)
			_part(n, _box(0.31, 0.17, 0.033), blue, Vector3(0, 0.1, 0))
			for y in [0.016, 0.184]:
				_part(n, _box(0.32, 0.032, 0.17), metal, Vector3(0, y, 0))
				for x in [-0.1, 0.1]:
					_part(n, _box(0.032, 0.037, 0.177), rim, Vector3(x, y, 0))
		"item_wafer":
			_part(n, _cyl(0.155, 0.155, 0.026, 20), metal, Vector3(0, 0.013, 0))
			_part(n, _cyl(0.147, 0.147, 0.011, 20), _mat(Color("6388e4"), 0.1, 0.13, 0.3), Vector3(0, 0.031, 0))
			for i in range(-2, 3):
				var r := 0.274 - 0.023 * i * i
				_part(n, _box(0.005, 0.003, r), lamp, Vector3(i * 0.052, 0.038, 0))
				_part(n, _box(r, 0.003, 0.005), lamp, Vector3(0, 0.038, i * 0.052))
		"item_motor", "item_tryckkarl":
			var motor := name == "item_motor"
			var coat := _mat(Color("36b67b"), 0.0, 0.46, 0.2) if motor else brass
			_part(n, _cyl(0.103, 0.103, 0.212, 12), coat, Vector3(0, 0.11, 0), along_x)
			for side in [-1, 1]:
				var x := 0.098 * float(side)
				if motor:
					_part(n, _cyl(0.087, 0.087, 0.035, 10), rim, Vector3(x * 1.18, 0.11, 0), along_x)
					_part(n, _box(0.046, 0.036, 0.194), dark, Vector3(x * 0.78, 0.018, 0))
				else:
					_part(n, _cyl(0.066, 0.102, 0.05, 12), brass, Vector3(x * 1.3, 0.11, 0), Vector3(0, 0, -side * PI / 2))
				_part(n, _cyl(0.108, 0.108, 0.018, 12), dark, Vector3(x * 0.72, 0.11, 0), along_x)
			_part(n, _cyl(0.031, 0.031, 0.075, 8), metal, Vector3(-0.15, 0.11, 0), along_x)
			if motor:
				for i in 4:
					_part(n, _box(0.115, 0.021, 0.012), teal, Vector3(0, 0.209 - 0.006 * (i - 1.5) ** 2, 0.035 * (i - 1.5)))
			else:
				_part(n, _cyl(0.026, 0.026, 0.042, 8), dark, Vector3(0, 0.226, 0))
				_part(n, _box(0.086, 0.02, 0.034), _mat(Color("ee593d")), Vector3(0, 0.249, 0))
		"item_ram":
			for side in [-1, 1]:
				_part(n, _box(0.29, 0.054, 0.044), metal, Vector3(0, 0.027, 0.117 * side))
				_part(n, _box(0.044, 0.054, 0.19), rim, Vector3(0.123 * side, 0.027, 0))
				for end in [-1, 1]:
					_part(n, _box(0.068, 0.014, 0.068), brass, Vector3(0.11 * side, 0.059, 0.105 * end))
					_part(n, _cyl(0.014, 0.014, 0.016, 6), dark, Vector3(0.11 * side, 0.06, 0.105 * end))
		"item_kretskort":
			_part(n, _box(0.302, 0.028, 0.242), _mat(Color("22a467")), Vector3(0, 0.014, 0))
			for i in 5:
				_part(n, _box(0.017, 0.014, 0.163), metal, Vector3(i * 0.024 - 0.025, 0.032, -0.02))
				_part(n, _box(0.027, 0.014, 0.041), brass, Vector3(i * 0.047 - 0.078, 0.03, 0.102))
			_part(n, _box(0.133, 0.036, 0.112), dark, Vector3(0.02, 0.05, -0.02))
			_part(n, _box(0.063, 0.008, 0.044), rim, Vector3(0.02, 0.071, -0.02))
			for i in 3:
				_part(n, _box(0.032, 0.028, 0.027), lamp if i == 0 else dark, Vector3(-0.1, 0.04, 0.029 - i * 0.05))
		"item_sensor":
			_part(n, _cyl(0.14, 0.144, 0.072, 12), dark, Vector3(0, 0.036, 0))
			_part(n, _cyl(0.121, 0.13, 0.02, 12), metal, Vector3(0, 0.08, 0))
			_part(n, _ball(0.103, 0.193), _mat(Color("d357bb"), 0.23, 0.16), Vector3(0, 0.092, 0))
			_bolts(n, brass, Vector3(0, 0.093, 0), 0.112, 6, 0.017)
		"item_servo":
			_part(n, _box(0.23, 0.128, 0.153), brass, Vector3(0, 0.087, 0))
			for y in [0.015, 0.164]:
				_part(n, _box(0.244, 0.03, 0.166), dark, Vector3(0, y, 0))
			_part(n, _cyl(0.049, 0.049, 0.045, 10), metal, Vector3(-0.047, 0.2, 0))
			_part(n, _box(0.183, 0.021, 0.046), enamel, Vector3(0.022, 0.23, 0))
			_part(n, _box(0.09, 0.049, 0.009), enamel, Vector3(-0.035, 0.092, 0.078))
		"item_sondmodul":
			_part(n, _cyl(0.094, 0.094, 0.194, 10), enamel, Vector3(0, 0.124, 0))
			_part(n, _cyl(0.029, 0.099, 0.081, 10), _mat(Color("ec5347")), Vector3(0, 0.261, 0))
			for y in [0.034, 0.2]:
				_part(n, _cyl(0.098, 0.098, 0.022, 10), dark, Vector3(0, y, 0))
			_part(n, _cyl(0.035, 0.035, 0.063, 8), lamp, Vector3(0, 0.125, 0.076), Vector3(PI / 2, 0, 0))
			for side in [-1, 1]:
				_part(n, _box(0.049, 0.118, 0.106), rim, Vector3(0.11 * side, 0.104, 0))
		"item_kraftmodul":
			# Avskärmat effektsteg med orange bärskenor och tre kylflänsar.
			var orange := _mat(Color("ff891e"), 0.06, 0.3)
			_part(n, _box(0.304, 0.17, 0.235), dark, Vector3(0, 0.10, 0))
			for side in [-1, 1]:
				_part(n, _box(0.066, 0.21, 0.265), orange, Vector3(side * 0.113, 0.11, 0))
				_part(n, _box(0.044, 0.03, 0.14), enamel, Vector3(side * 0.113, 0.222, 0))
				_part(n, _box(0.108, 0.05, 0.016), lamp, Vector3(0, 0.125, side * 0.12))
				for term in [-1, 1]:
					_part(n, _cyl(0.019, 0.019, 0.02, 6), metal, Vector3(side * 0.113, 0.219, 0.1 * term))
			for i in 3:
				_part(n, _box(0.125, 0.052, 0.031), lamp if i == 1 else metal, Vector3(0, 0.197, (i - 1) * 0.061))
		"item_batteri", "item_laddat":
			var full := name == "item_laddat"
			var casing := _mat(B.item_color("laddat"), 0.0, 0.82) if full else brass
			var status := _mat(Color("99ba6b"), 0.08, 0.7) if full else brass
			_part(n, _box(0.26, 0.163, 0.155), dark, Vector3(0, 0.093, 0))
			for y in [0.018, 0.18]:
				_part(n, _box(0.274, 0.034, 0.169), casing, Vector3(0, y, 0))
			for side in [-1, 1]:
				_part(n, _cyl(0.028, 0.028, 0.038, 8), metal if side < 0 else copper, Vector3(side * 0.08, 0.216, 0))
				for i in 3:
					_part(n, _box(0.048, 0.085, 0.012), status if full or i == 0 else rim, Vector3(0.062 * (i - 1), 0.102, 0.079 * side))

## Uppfinnarverkstad på arbetsbänkens fem gånger fyra rutor.
## Bänken bakas en gång. Modellen på vridbordet och mätaren är separata.
static func _invention_bench(n: Node3D, dark: Material, steel: Material, light: Material, gold: Material) -> void:
	var ink := _mat(Color("0b192c"))
	var enamel := _mat(Color("236190"), 0.0, 0.38, 0.38)
	var wood := _mat(Color("bc7946"))
	var mint := _mat(Color("40efd8"), 0.55)
	var ice := _mat(Color("a2edff"), 0.48)
	var orange := _mat(Color("f78b32"), 0.13)
	var lamp := _mat(Color("fff3bc"), 1.1)
	# Verktygsskåp, skyddslist och träskiva. Håll sockeln fri för bandluckorna.
	_part(n, _box(4.78, 0.16, 3.78), dark, Vector3(0, 0.1, 0))
	_part(n, _box(4.72, 0.9, 3.72), enamel, Vector3(0, 0.61, 0))
	for side in [-1, 1]:
		for z in [-1.76, 1.76]:
			_part(n, _box(0.18, 0.92, 0.24), dark, Vector3(side * 2.32, 0.59, z))
		for j in 3:
			var y := 0.32 + j * 0.24
			_part(n, _box(1.81, 0.21, 0.06), dark, Vector3(side * 1.13, y, 1.88))
			_part(n, _box(0.46, 0.054, 0.05), steel, Vector3(side * 1.13, y + 0.02, 1.92))
	_part(n, _box(4.94, 0.12, 3.95), dark, Vector3(0, 1.02, 0))
	_part(n, _box(4.98, 0.065, 3.97), gold, Vector3(0, 1.095, 0))
	for j in 6:
		_part(n, _box(4.88, 0.1, 0.642), wood, Vector3(0, 1.16, (j - 2.5) * 0.65))
	# Bakstycke med två skärmar, kopplingsschema och en arbetslampa.
	_part(n, _box(4.65, 1.08, 0.14), dark, Vector3(0, 1.71, -1.78))
	for side in [-1, 1]:
		_part(n, _box(0.16, 1.18, 0.28), orange, Vector3(side * 2.28, 1.76, -1.78))
		_part(n, _box(1.88, 0.82, 0.07), ink, Vector3(side * 1.05, 1.71, -1.68))
		_part(n, _box(1.74, 0.71, 0.04), enamel, Vector3(side * 1.05, 1.71, -1.63))
		for j in 8:
			var x: float = side * (0.36 + j * 0.19)
			var h: float = [0.18, 0.36, 0.26, 0.47, 0.35, 0.21, 0.4, 0.5][j]
			if side > 0:
				_part(n, _box(0.1, h, 0.02), mint if j < 6 else gold, Vector3(x, 1.44 + h * 0.5, -1.6))
			else:
				_part(n, _box(0.12, 0.12, 0.02), ice, Vector3(x, 1.46 + h, -1.6))
				_part(n, _box(0.028, h, 0.02), mint, Vector3(x, 1.46 + h * 0.5, -1.6))
	_part(n, _box(4.62, 0.125, 0.37), light, Vector3(0, 2.27, -1.72))
	_part(n, _box(4.24, 0.057, 0.05), lamp, Vector3(0, 2.24, -1.52))
	# Vridbord på blå skärmatta med graderad ring och infälld förloppsmätare.
	_part(n, _box(2.52, 0.035, 2.54), enamel, Vector3(0, 1.23, -0.07))
	for i in 11:
		_part(n, _box(0.009, 0.008, 2.48), steel, Vector3((i - 5) * 0.24, 1.25, -0.07))
		_part(n, _box(2.46, 0.008, 0.009), steel, Vector3(0, 1.25, (i - 5) * 0.24 - 0.07))
	_part(n, _cyl(1.08, 1.13, 0.18, 40), dark, Vector3(0, 1.34, 0))
	_part(n, _cyl(0.94, 0.97, 0.06, 40), mint, Vector3(0, 1.44, 0))
	_part(n, _cyl(0.87, 0.87, 0.056, 40), ink, Vector3(0, 1.47, 0))
	for i in 28:
		var a := i * TAU / 28
		_part(n, _box(0.042, 0.016, 0.087), gold if i % 7 == 0 else steel, Basis(Vector3.UP, a) * Vector3(0, 1.43, 1.02), Vector3(0, a, 0))
	_part(n, _box(2.78, 0.1, 0.46), dark, Vector3(0, 1.255, 1.56))
	_part(n, _box(2.46, 0.03, 0.23), ink, Vector3(0, 1.31, 1.56))
	# Tre provkolvar, ett ställ med provrör och en skruvad sockel.
	_part(n, _box(0.96, 0.08, 1.21), dark, Vector3(-1.85, 1.25, -0.67))
	for i in 3:
		var p := Vector3(-1.86 + (i - 1) * 0.208, 1.29, -1.02 + i * 0.36)
		_part(n, _cyl(0.16, 0.22, 0.24, 12), [orange, mint, enamel][i], p + Vector3.UP * 0.12)
		_part(n, _cyl(0.075, 0.16, 0.14, 12), ice, p + Vector3.UP * 0.31)
		_part(n, _cyl(0.075, 0.075, 0.19, 12), light, p + Vector3.UP * 0.47)
		_part(n, _cyl(0.102, 0.102, 0.06, 12), steel, p + Vector3.UP * 0.55)
		_part(n, _cyl(0.065, 0.065, 0.024, 12), ink, p + Vector3.UP * 0.58)
	for y in [1.25, 1.54]:
		_part(n, _box(0.92, 0.055, 0.28), steel, Vector3(-1.84, y, 0.44))
	for i in 5:
		var x := -2.2 + i * 0.18
		_part(n, _cyl(0.066, 0.066, 0.48, 10), [mint, orange, ice][i % 3], Vector3(x, 1.48, 0.44))
		_part(n, _cyl(0.071, 0.071, 0.064, 10), dark, Vector3(x, 1.72, 0.44))
	# Ledad inspektionslampa. Ljuskäglan pekar mot vridbordet.
	var base := Vector3(1.93, 1.34, -0.85)
	_part(n, _cyl(0.32, 0.39, 0.15), dark, base)
	_bolts(n, steel, base + Vector3.UP * 0.08, 0.26, 6, 0.045)
	var elbow := Vector3(2.1, 2.29, -0.52)
	var head := Vector3(1.38, 2.54, 0.12)
	_limb(n, orange, base, elbow, 0.09, 0.09, 8)
	_limb(n, dark, elbow, head, 0.07, 0.07, 8)
	_part(n, _ball(0.15, 0.3), steel, elbow)
	_part(n, _cyl(0.14, 0.31, 0.34), gold, head, Vector3(0, 0, -0.46))
	_part(n, _cyl(0.29, 0.28, 0.06), lamp, head + Vector3(-0.08, -0.16, 0), Vector3(0, 0, -0.46))
	# Anteckningsblock, penna och instrument med visare och rattar.
	_part(n, _box(0.68, 0.048, 0.81), light, Vector3(-1.91, 1.24, 1.31), Vector3(0, -0.18, 0))
	_part(n, _box(0.08, 0.07, 0.68), orange, Vector3(-1.88, 1.3, 1.34), Vector3(0, 0.44, 0))
	_part(n, _box(0.88, 0.35, 1.24), dark, Vector3(1.86, 1.39, 0.85))
	var dial := Vector3(1.86, 1.57, 0.74)
	_part(n, _cyl(0.31, 0.31, 0.09, 20), steel, dial)
	_part(n, _cyl(0.26, 0.26, 0.02, 20), light, dial + Vector3.UP * 0.05)
	_part(n, _box(0.037, 0.018, 0.23), orange, dial + Vector3(0.07, 0.07, -0.07), Vector3(0, -0.8, 0))
	_part(n, _cyl(0.055, 0.055, 0.066), ink, dial + Vector3.UP * 0.074)
	for i in 4:
		_part(n, _cyl(0.07, 0.07, 0.095), [mint, steel, steel, orange][i], Vector3(1.56 + i * 0.2, 1.6, 1.28))

## Rutkanten är z = 0. Bandet kommer från -Z, in mot väggen.
## En port delar ett enda nät med alla likadana portar, även i förhandsvisningen.
static func _loading_bay(n: Node3D, kind: String, dark: Material, steel: Material, light: Material) -> void:
	var hub := kind.begins_with("hub")
	var raised := kind.ends_with("high")
	var incoming := raised or kind.ends_with("in")
	var deck := 0.65 if raised else 0.18
	var cap := 1.28 if hub and incoming else (0.96 if hub else 0.70)
	if raised and not hub:
		cap = 1.15
	var paint := _mat(Color("197bd6"), 0.1, 0.32, 0.26)
	if not incoming:
		paint = _mat(Color("18ccbe") if kind == "hub_a" else Color("ffa422"), 0.1)
	var recess := _mat(Color("081525"))
	var lamp := _mat(Color("b2edff") if incoming else Color("fff1ba"), 0.6)
	# De båda ordinarie utgångarna har redan portar och rullar i fasaden.
	if incoming or not hub:
		var h := cap - deck - 0.085
		# Vägglivet ligger innanför rutkanten. Dra karmen in i huset.
		var depth := 0.19 if hub else 0.09
		_part(n, _box(0.86, h, depth + 0.105), recess, Vector3(0, deck + h / 2.0, (depth - 0.105) / 2.0))
		_part(n, _box(0.878, 0.116, depth + 0.01), dark, Vector3(0, cap - 0.071, depth / 2.0))
		# En delvis upprullad jalusi lämnar fri höjd ovanför lasten.
		var slats := maxi(0, floori((h - 0.40) / 0.087))
		for j in slats:
			_part(n, _box(0.697, 0.076, 0.035), steel, Vector3(0, cap - 0.175 - j * 0.087, -0.117))
		if slats > 0:
			_part(n, _box(0.69, 0.036, 0.055), paint, Vector3(0, cap - 0.145 - slats * 0.087, -0.13))
		_part(n, _box(0.87, 0.12, 0.29), dark, Vector3(0, deck - 0.081, -0.12))
		for j in 3:
			_part(n, _cyl(0.027, 0.027, 0.68, 10), steel, Vector3(0, deck - 0.018, -0.13 - j * 0.06), Vector3(0, 0, PI / 2))
		for side in [-1.0, 1.0]:
			var x: float = side * 0.395
			_part(n, _box(0.083, cap - 0.10, depth + 0.23), dark, Vector3(x, cap / 2.0, (depth - 0.23) / 2.0))
			_part(n, _box(0.064, h, 0.044), steel, Vector3(x, deck + h / 2.0, -0.234))
			_part(n, _box(0.092, 0.098, 0.248), paint, Vector3(x, deck + 0.04, -0.154))
			_part(n, _box(0.027, 0.12, 0.025), lamp, Vector3(x, cap - 0.19, -0.262))
		if raised:
			_part(n, _box(0.77, deck - 0.14, 0.15), dark, Vector3(0, (deck - 0.14) * 0.5, -0.069))
	# En utskjutande kåpa förblir läsbar uppifrån. Pilen följer godset.
	var lip := -0.196
	_part(n, _box(0.924, 0.12, 0.394), dark, Vector3(0, cap - 0.069, lip))
	_part(n, _box(0.899, 0.065, 0.437), paint, Vector3(0, cap - 0.012, lip + 0.03))
	_part(n, _box(0.86, 0.055, 0.031), paint, Vector3(0, cap - 0.054, lip - 0.195))
	var ink := _mat(Color("e5faff"), 0.47) if incoming else recess
	for side in [-1.0, 1.0]:
		var yaw: float = side * (0.54 if incoming else -0.54)
		_part(n, _box(0.303, 0.022, 0.095), ink, Vector3(side * 0.113, cap + 0.03, lip), Vector3(0, yaw, 0))
		_part(n, _box(0.102, 0.034, 0.018), lamp, Vector3(side * 0.338, cap - 0.055, lip - 0.215))
		_part(n, _box(0.044, 0.016, 0.224), light, Vector3(side * 0.396, cap + 0.023, lip))

## Lastportarna vetter mot -Z. De två färgerna följer A och B i panelen.
static func _warehouse(n: Node3D) -> void:
	var steel := _mat(Color("a3bacc"), 0.0, 0.43, 0.46)
	var navy := _mat(Color("264462"), 0.0, 0.55, 0.28)
	var dark := _mat(Color("132438"), 0.0, 0.56, 0.20)
	var white := _mat(Color("edf2ec"), 0.0, 0.40, 0.22)
	var gold := _mat(Color("ffa422"), 0.08)
	var teal := _mat(Color("18ccbe"), 0.18)
	var glass := _mat(Color("85ddff"), 0.32, 0.18)
	var lamp := _mat(Color("fff6ca"), 0.88)
	_plinth(n, dark, steel, 1.94, 1.94)
	_part(n, _box(1.76, 1.01, 1.54), navy, Vector3(0, 0.72, 0.10))
	_part(n, _box(1.87, 0.14, 1.86), white, Vector3(0, 1.21, 0))
	_part(n, _box(1.92, 0.055, 1.88), dark, Vector3(0, 1.305, 0))
	_part(n, _box(1.79, 0.052, 1.74), steel, Vector3(0, 1.35, 0))
	for sign_x in [-1, 1]:
		var sx := float(sign_x)
		var x := sx * 0.5
		var paint := teal if sx < 0 else gold
		# Ribbad fasad med ljusinsläpp och stötfångare.
		for idx in 11:
			_part(n, _box(0.026, 0.45, 0.033), steel, Vector3(sx * 0.886, 0.65, -0.57 + idx * 0.137))
		_part(n, _box(0.052, 0.14, 1.51), glass, Vector3(sx * 0.882, 1.005, 0.1))
		for z in [-0.70, 0.05, 0.81]:
			_part(n, _box(0.105, 1.01, 0.095), white, Vector3(sx * 0.885, 0.713, z))
			_part(n, _box(0.14, 0.27, 0.14), gold, Vector3(sx * 0.885, 0.31, z))
		# Lastport, rullar och färgmarkerad skärm.
		_part(n, _box(0.80, 0.81, 0.067), dark, Vector3(x, 0.605, -0.701))
		for edge in [-0.39, 0.39]:
			_part(n, _box(0.080, 0.71, 0.24), steel, Vector3(x + edge, 0.56, -0.795))
			_part(n, _box(0.093, 0.28, 0.24), dark, Vector3(x + edge, 0.342, -0.798))
		for j in 4:
			_part(n, _cyl(0.037, 0.037, 0.69, 10), steel, Vector3(x, 0.24, -0.758 - j * 0.068), Vector3(0, 0, PI * 0.5))
		_part(n, _box(0.93, 0.14, 0.38), paint, Vector3(x, 0.915, -0.83))
		for edge in [-0.334, 0.334]:
			_part(n, _box(0.13, 0.046, 0.042), lamp, Vector3(x + edge, 0.92, -1.019))
		# Två takfönster, ventilationsgaller och vita sarger.
		_part(n, _box(0.55, 0.068, 0.93), dark, Vector3(x, 1.39, 0.21))
		for j in 4:
			_part(n, _box(0.46, 0.04, 0.138), glass, Vector3(x, 1.43, -0.136 + j * 0.176))
		_part(n, _box(0.57, 0.082, 0.082), paint, Vector3(x, 1.435, 0.60))
		_part(n, _box(0.067, 0.116, 1.78), white, Vector3(sx * 0.883, 1.40, 0))
		_part(n, _box(0.32, 0.085, 0.23), navy, Vector3(x, 1.41, -0.49))
		for j in 4:
			_part(n, _box(0.27, 0.026, 0.018), steel, Vector3(x, 1.457, -0.57 + j * 0.05))
		_part(n, _box(0.74, 0.48, 0.082), dark, Vector3(x, 0.49, 0.897))
		for j in 4:
			_part(n, _box(0.66, 0.061, 0.032), steel, Vector3(x, 0.49 + j * 0.09, 0.944))
		_part(n, _box(0.74, 0.058, 0.106), gold, Vector3(x, 0.84, 0.924))
	_part(n, _box(1.82, 0.09, 0.16), dark, Vector3(0, 1.403, -0.77))
	_ladder(n, white, Vector3(0, 0.21, 0.926), 1.19, 0.0)

static func build(name: String) -> Node3D:
	if name == "ror":
		return pipe(10) # rak sektion i verktygsraden
	if _templates.has(name):
		return _templates[name].duplicate()
	if name in FLUID_SHAPES or name in WORKSHOP_SHAPES:
		var template := Node3D.new()
		if name in FLUID_SHAPES:
			_fluid_model(template, name)
		else:
			_build(template, name)
		_bake(template)
		_templates[name] = template
		return template.duplicate()
	return _build(Node3D.new(), name)

static func _build(n: Node3D, name: String) -> Node3D:
	var violet := _mat(Color("b47cff"), 0.55, 0.25)
	var violet2 := _mat(Color("8a5cf0"), 0.4, 0.25)
	var dark := _mat(Color("23262d"), 0.0, 0.55)
	var steel := _mat(Color("aeb4bf"), 0.0, 0.4, 0.3)
	var yellow := _mat(Color("f4b21a"))
	var glass := _mat(Color("9fe8ff"), 0.5, 0.1)
	if name in CARGO:
		_cargo(n, name)
		return n
	if name in PLANTS:
		_plant_model(n, name)
		return n
	if name.begins_with("malm_"):
		# malm_<sort>_<a|b>
		var parts := name.split("_")
		_ore(n, parts[1], parts[2] == "b")
		return n
	match name:
		"central":
			# Vid ändrad bandanslutning behövs bara de nya portarna.
			if not _fittings.has("central"):
				var body := Node3D.new()
				_warehouse(body)
				_fittings["central"] = merged(body)
				body.free()
			_part(n, _fittings["central"], null, Vector3.ZERO)
		"item_is":
			var frozen := _mat(Color("65bde6"), 0.09, 0.18, 0.14)
			var frost := _mat(Color("dcf6fc"), 0.08, 0.27)
			_rock(n, frozen, Vector3(0, 0.086, 0), Vector3(0.158, 0.133, 0.135), 19, Vector3.ZERO, 1, 0.11)
			_rock(n, frost, Vector3(0, 0.177, -0.01), Vector3(0.121, 0.054, 0.097), 108)
			_rock(n, glass, Vector3(-0.09, 0.055, 0.097), Vector3(0.074, 0.086, 0.077), 105)
			_rock(n, frost, Vector3(0.065, 0.049, 0.115), Vector3(0.045, 0.048, 0.044), 416)
		"item_manlandare":
			# en liten landare: kapsel på fyra ben, med en guldfärgad kjol
			var hull := _mat(Color("e8e2d0"), 0.0, 0.5, 0.3)
			var gold := _mat(Color("d9a93a"), 0.0, 0.35, 0.8)
			_part(n, _cyl(0.1, 0.13, 0.09, 8), gold, Vector3(0, 0.13, 0))
			_part(n, _cyl(0.06, 0.1, 0.1, 8), hull, Vector3(0, 0.225, 0))
			_part(n, _ball(0.06, 0.07), hull, Vector3(0, 0.275, 0))
			_part(n, _cyl(0.097, 0.105, 0.022, 8), dark, Vector3(0, 0.18, 0))
			for j in 4:
				var a := j * PI * 0.5
				_part(n, _box(0.06, 0.034, 0.018), _mat(Color("317eae"), 0.12, 0.1), Vector3(sin(a) * 0.076, 0.23, cos(a) * 0.076), Vector3(-0.35, a, 0))
			for a in 4:
				var ang := PI / 4 + a * PI / 2
				var d := Vector3(cos(ang), 0, sin(ang))
				_part(n, _cyl(0.012, 0.012, 0.17, 5), dark, d * 0.13 + Vector3(0, 0.075, 0), Vector3(-d.z * 0.5, 0, d.x * 0.5))
				_part(n, _cyl(0.03, 0.03, 0.012, 8), dark, d * 0.17 + Vector3(0, 0.008, 0))
		"slutmontering":
			# fyra rutor i fyrkant: en monteringsplatta med en landare under en travers. Det färdiga går ut fram (-Z).
			var deck := _mat(Color("3a3f48"), 0.0, 0.8)
			var hull2 := _mat(Color("e8e2d0"), 0.0, 0.5, 0.3)
			var gold2 := _mat(Color("d9a93a"), 0.0, 0.35, 0.8)
			_part(n, _box(3.9, 0.18, 3.9), dark, Vector3(0, 0.09, 0))
			_part(n, _box(3.5, 0.06, 3.5), deck, Vector3(0, 0.21, 0))
			# gula kantmarkeringar
			for sx in [-1.0, 1.0]:
				_part(n, _box(0.1, 0.02, 3.5), yellow, Vector3(1.7 * sx, 0.245, 0))
				_part(n, _box(3.5, 0.02, 0.1), yellow, Vector3(0, 0.245, 1.7 * sx))
			# fyra pelare och en ram överst
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_part(n, _box(0.22, 2.9, 0.22), steel, Vector3(1.6 * sx, 1.65, 1.6 * sz))
				_part(n, _box(0.2, 0.2, 3.42), steel, Vector3(1.6 * sx, 3.0, 0))
				_part(n, _box(3.42, 0.2, 0.2), steel, Vector3(0, 3.0, 1.6 * sx))
			# Bultade hörn, ledstänger och arbetsbelysning.
			_ladder(n, yellow, Vector3(-1.59, 0.235, 1.74), 2.85, 0)
			for sx in [-1, 1]:
				_stripes(n, yellow, dark, Vector3(-1.53, 3.11, 1.6 * sx), Vector3(1.53, 3.11, 1.6 * sx), 19, 0.035, 0.13)
				for sz in [-1, 1]:
					_part(n, _box(0.33, 0.41, 0.33), dark, Vector3(sx * 1.6, 0.445, sz * 1.6))
					_part(n, _box(0.32, 0.09, 0.32), yellow, Vector3(sx * 1.6, 2.86, sz * 1.6))
					_part(n, _box(0.21, 0.04, 0.21), glass, Vector3(sx * 1.6, 3.125, sz * 1.6))
			# Traversens vagnar löper längs de två takbalkarna.
			for side in [-1, 1]:
				_part(n, _box(0.105, 0.06, 3.08), dark, Vector3(1.6 * side, 2.882, 0))
			var spin := Node3D.new()
			spin.name = "Spin"
			spin.position = Vector3(0, 2.86, 0)
			n.add_child(spin)
			_part(spin, _box(3.2, 0.14, 0.2), yellow, Vector3.ZERO)
			for side in [-1, 1]:
				_part(spin, _box(0.263, 0.17, 0.425), dark, Vector3(1.58 * side, -0.07, 0))
				_part(spin, _box(0.147, 0.089, 0.28), yellow, Vector3(1.721 * side, -0.06, 0))
			_stripes(spin, dark, yellow, Vector3(-1.25, 0.083, 0), Vector3(-0.49, 0.083, 0), 7, 0.032, 0.17)
			_part(spin, _box(0.34, 0.2, 0.34), dark, Vector3(0.9, -0.12, 0))
			_part(spin, _cyl(0.02, 0.02, 0.7, 5), dark, Vector3(0.9, -0.55, 0))
			_part(spin, _box(0.16, 0.1, 0.16), steel, Vector3(0.9, -0.92, 0))
			# landaren på plattan
			_part(n, _cyl(0.62, 0.8, 0.5, 8), gold2, Vector3(0, 0.95, 0))
			_part(n, _cyl(0.36, 0.6, 0.55, 8), hull2, Vector3(0, 1.47, 0))
			_part(n, _ball(0.36, 0.4), hull2, Vector3(0, 1.74, 0))
			_part(n, _cyl(0.58, 0.625, 0.085, 8), dark, Vector3(0, 1.235, 0))
			_part(n, _cyl(0.275, 0.33, 0.11, 12), steel, Vector3(0, 1.919, 0))
			for j in 8:
				var yaw := j * PI / 4.0
				var ring := Basis(Vector3.UP, yaw)
				_part(n, _box(0.315, 0.19, 0.05), dark, ring * Vector3(0, 1.485, -0.468), Vector3(-0.41, yaw, 0))
				_part(n, _box(0.237, 0.113, 0.038), glass, ring * Vector3(0, 1.49, -0.491), Vector3(-0.41, yaw, 0))
			for a in 4:
				var ang2 := PI / 4 + a * PI / 2
				var d2 := Vector3(cos(ang2), 0, sin(ang2))
				_part(n, _cyl(0.05, 0.05, 0.95, 6), steel, d2 * 0.82 + Vector3(0, 0.6, 0), Vector3(-d2.z * 0.55, 0, d2.x * 0.55))
				_part(n, _cyl(0.17, 0.17, 0.05, 10), dark, d2 * 1.08 + Vector3(0, 0.265, 0))
			# styrskåp i ett hörn och utlastningen fram
			_part(n, _box(0.5, 0.9, 0.36), steel, Vector3(-1.2, 0.69, 1.25))
			_part(n, _box(0.36, 0.22, 0.04), glass, Vector3(-1.2, 0.9, 1.06))
			_part(n, _box(0.9, 0.3, 0.3), yellow, Vector3(-1.5, 0.39, -1.82))
		"item_ved":
			# två vedträn med bark på ena sidan och ljust kluvet trä
			var vbark := _mat(Color("6b4a32"), 0.0, 0.95)
			var vwood := _mat(Color("d9b98a"), 0.0, 0.85)
			for l in [[Vector3(-0.05, 0.07, 0.0), 0.25], [Vector3(0.07, 0.07, 0.02), -0.2], [Vector3(0.0, 0.17, 0.01), 0.05]]:
				var piv := Node3D.new()
				piv.position = l[0]
				piv.rotation = Vector3(PI / 2, l[1], 0)
				n.add_child(piv)
				_part(piv, _cyl(0.055, 0.055, 0.3, 6, false), vbark, Vector3.ZERO)
				_part(piv, _cyl(0.05, 0.05, 0.305, 6), vwood, Vector3.ZERO)
				_part(piv, _cyl(0.029, 0.029, 0.308, 6), _mat(Color("ac7343")), Vector3.ZERO)
				_part(piv, _cyl(0.017, 0.017, 0.31, 6), vwood, Vector3.ZERO)
				_part(piv, _cyl(0.057, 0.057, 0.025, 6), steel, Vector3(0, -0.02, 0))
		"ore_kristall":
			_part(n, _cyl(0.3, 0.4, 0.12, 7), _mat(Color("5d5868")), Vector3(0, 0.06, 0))
			_crystal(n, violet, Vector3(0, 0.08, 0), 0.11, 0.62, Vector3(0.08, 0, -0.06))
			_crystal(n, violet2, Vector3(0.2, 0.06, 0.06), 0.085, 0.42, Vector3(0.1, 0.5, -0.5))
			_crystal(n, violet, Vector3(-0.2, 0.06, -0.04), 0.08, 0.38, Vector3(-0.15, 0, 0.5))
			_crystal(n, violet2, Vector3(0.02, 0.06, 0.22), 0.07, 0.3, Vector3(0.55, 0, 0.1))
			_crystal(n, violet, Vector3(-0.05, 0.06, -0.22), 0.065, 0.28, Vector3(-0.55, 0, -0.1))
		"item_kristall":
			_rock(n, _mat(Color("594070")), Vector3(0, 0.035, 0), Vector3(0.117, 0.062, 0.092), 91)
			_crystal(n, _mat(Color("f3bbff"), 0.18), Vector3(0.023, 0.023, 0.058), 0.042, 0.143, Vector3(0.31, 0, -0.5))
			_crystal(n, violet, Vector3(0.03, 0.02, 0), 0.075, 0.3, Vector3(0, 0, -0.25))
			_crystal(n, violet2, Vector3(-0.07, 0.02, 0.03), 0.055, 0.2, Vector3(0.2, 0, 0.45))
		"item_lins":
			_part(n, _cyl(0.153, 0.153, 0.017, 20), steel, Vector3(0, 0.108, 0))
			_bolts(n, yellow, Vector3(0, 0.134, 0), 0.137, 6, 0.014)
			_part(n, _cyl(0.15, 0.15, 0.06, 20), dark, Vector3(0, 0.1, 0))
			_part(n, _ball(0.125, 0.13), glass, Vector3(0, 0.11, 0))
		"item_laser":
			for i in 4:
				_part(n, _box(0.168, 0.106, 0.016), steel, Vector3(0, 0.114, -0.078 + 0.023 * i))
			_part(n, _box(0.09, 0.037, 0.016), _mat(Color("ec3d71"), 0.6), Vector3(0, 0.096, 0.159))
			_part(n, _box(0.16, 0.14, 0.26), dark, Vector3(0, 0.09, 0.03))
			_part(n, _cyl(0.05, 0.05, 0.16, 12), steel, Vector3(0, 0.09, -0.16), Vector3(PI / 2, 0, 0))
			_part(n, _cyl(0.035, 0.035, 0.04, 12), _mat(Color("ff4f7a"), 3.0), Vector3(0, 0.09, -0.25), Vector3(PI / 2, 0, 0))
			_part(n, _box(0.17, 0.03, 0.08), _mat(Color("ff4f7a")), Vector3(0, 0.17, 0.06))
		"item_navigator":
			_bolts(n, steel, Vector3(0, 0.162, 0), 0.099, 8, 0.018)
			_part(n, _box(0.168, 0.067, 0.014), dark, Vector3(0, 0.078, 0.131))
			_part(n, _box(0.124, 0.024, 0.012), glass, Vector3(-0.005, 0.083, 0.14))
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
			_part(n, _box(0.52, 0.04, 0.52), dark, Vector3(0, 1.061, 0.5))
			_part(n, _box(0.414, 0.02, 0.414), violet2, Vector3(0, 1.089, 0.5))
			for j in range(-1, 2):
				_crystal(n, violet, Vector3(j * 0.115, 1.084, 0.5), 0.082, 0.205 - absi(j) * 0.06, Vector3(0.19, 0, j * -0.39))
			_gauge(n, dark, steel, yellow, Vector3(-0.2, 0.51, 0.865), 0, 0.105)
			for i in 4:
				_part(n, _box(0.044, 0.245, 0.035), dark, Vector3(0.035 + i * 0.078, 0.46, 0.86))
			# slipskivan, stående tvärs över bandet
			var wheel := Node3D.new()
			wheel.name = "Spin"
			wheel.position = Vector3(0, 0.62, -0.42)
			n.add_child(wheel)
			_part(wheel, _cyl(0.4, 0.4, 0.12, 20), _mat(Color("d9dde4"), 0.0, 0.9), Vector3.ZERO, Vector3(0, 0, PI / 2))
			_part(wheel, _cyl(0.105, 0.105, 0.38, 12), dark, Vector3.ZERO, Vector3(0, 0, PI / 2))
			for side in [-1, 1]:
				_bolts(wheel, steel, Vector3(side * 0.07, 0, 0), 0.175, 6, 0.042, 0)
				_part(n, _cyl(0.081, 0.081, 0.051, 10), yellow, Vector3(side * 0.25, 0.62, -0.42), Vector3(0, 0, PI / 2))
				for i in 4:
					_part(n, _box(0.025, 0.238, 0.053), dark, Vector3(side * 0.39, 0.46, 0.202 + i * 0.12))
			# Slipdammskåpa över skivans övre båge.
			for k in range(-2, 3):
				var a := k * 0.362
				_part(n, _box(0.24, 0.053, 0.164), yellow, Vector3(0, 0.62 + cos(a) * 0.45, -0.42 + sin(a) * 0.45), Vector3(a, 0, 0))
			for sx in [-1.0, 1.0]:
				_part(n, _box(0.08, 0.6, 0.2), dark, Vector3(0.2 * sx, 0.44, -0.42))
			_part(n, _box(0.5, 0.06, 0.34), glass, Vector3(0, 0.2, -0.76))
			_part(n, _box(0.6, 0.3, 0.06), yellow, Vector3(0, 0.3, -0.93))
		"power_vedpanna":
			# en murad eldstad med en liggande panna, skorsten och en vedtrave. Luckan (Glow) lyser när det eldas.
			var brick := _matx(Color("8a4a38"), "rock", 0.9)
			var copper := _mat(Color("b8683a"), 0.0, 0.35, 0.7)
			var soot := _mat(Color("2a2c31"), 0.0, 0.7)
			_part(n, _box(1.7, 0.1, 1.7), dark, Vector3(0, 0.05, 0))
			_part(n, _box(1.1, 0.7, 1.0), brick, Vector3(-0.2, 0.45, 0.1))
			_part(n, _box(1.16, 0.08, 1.06), soot, Vector3(-0.2, 0.84, 0.1))
			# pannan ovanpå eldstaden
			_part(n, _cyl(0.4, 0.4, 1.05, 14), copper, Vector3(-0.2, 1.22, 0.1), Vector3(0, 0, PI / 2))
			for sx in [-1.0, 1.0]:
				_part(n, _ball(0.4, 0.34), copper, Vector3(-0.2 + 0.52 * sx, 1.22, 0.1))
			for bx in [-0.5, -0.2, 0.1]:
				_part(n, _cyl(0.415, 0.415, 0.05, 14), steel, Vector3(bx, 1.22, 0.1), Vector3(0, 0, PI / 2))
			_gauge(n, dark, steel, yellow, Vector3(-0.19, 1.24, 0.497), 0, 0.127)
			_part(n, _cyl(0.17, 0.17, 0.075, 12), steel, Vector3(-0.3, 1.82, -0.3))
			_part(n, _cyl(0.12, 0.12, 0.025, 10), dark, Vector3(-0.3, 2.721, -0.3))
			# skorstenen
			_part(n, _cyl(0.13, 0.16, 1.5, 10), soot, Vector3(-0.3, 1.95, -0.3))
			_part(n, _cyl(0.19, 0.19, 0.08, 10), steel, Vector3(-0.3, 2.68, -0.3))
			# luckan med glöd bakom
			_part(n, _box(0.5, 0.42, 0.06), soot, Vector3(-0.1, 0.4, 0.62))
			var glow := _part(n, _box(0.36, 0.26, 0.04), _mat(Color("ff8a2a"), 3.0), Vector3(-0.1, 0.4, 0.655))
			glow.name = "Glow"
			glow.visible = false
			# en liten ångmaskin med svänghjul och kopplingslåda
			_part(n, _box(0.34, 0.5, 0.4), steel, Vector3(0.6, 0.35, -0.55))
			_part(n, _cyl(0.24, 0.24, 0.07, 14), yellow, Vector3(0.8, 0.5, -0.55), Vector3(0, 0, PI / 2))
			_part(n, _cyl(0.04, 0.04, 0.63, 8), copper, Vector3(0.61, 0.966, -0.55))
			_part(n, _cyl(0.04, 0.04, 0.52, 8), copper, Vector3(0.61, 1.245, -0.316), Vector3(PI / 2, 0, 0))
			_part(n, _cyl(0.073, 0.073, 0.69, 10), dark, Vector3(0.537, 0.5, -0.55), Vector3(0, 0, PI / 2))
			_bolts(n, dark, Vector3(0.84, 0.5, -0.55), 0.159, 6, 0.037, 0)
			# vedtraven
			var vbark2 := _mat(Color("6b4a32"), 0.0, 0.95)
			var vwood2 := _mat(Color("d9b98a"), 0.0, 0.85)
			for l in [[-0.12, 0.17], [0.0, 0.17], [0.12, 0.17], [-0.06, 0.28], [0.06, 0.28], [0.0, 0.39]]:
				var lp := Vector3(0.62, l[1], 0.35 + l[0] * 1.0)
				_part(n, _cyl(0.06, 0.06, 0.5, 6, false), vbark2, lp, Vector3(0, 0, PI / 2))
				_part(n, _cyl(0.054, 0.054, 0.505, 6), vwood2, lp, Vector3(0, 0, PI / 2))
		"power_sol":
			_part(n, _box(1.5, 0.12, 1.5), dark, Vector3(0, 0.06, 0))
			_part(n, _cyl(0.09, 0.11, 0.9, 10), steel, Vector3(0, 0.55, 0.1))
			_part(n, _cyl(0.24, 0.26, 0.091, 12), steel, Vector3(0, 0.16, 0.1))
			_bolts(n, dark, Vector3(0, 0.21, 0.1), 0.184, 6, 0.045)
			for side in [-1, 1]:
				_part(n, _box(0.067, 0.79, 0.07), steel, Vector3(0.31 * side, 0.744, 0.054), Vector3(0, 0, -1.02 * side))
			var panel := Node3D.new()
			panel.position = Vector3(0, 1.05, 0)
			panel.rotation = Vector3(0.5, 0, 0)
			n.add_child(panel)
			_part(panel, _box(1.84, 0.07, 1.5), steel, Vector3.ZERO)
			var cell := _mat(Color("1d3f8f"), 0.15, 0.15, 0.4)
			for ix in 4:
				for iz in 3:
					_part(panel, _box(0.4, 0.03, 0.42), cell, Vector3(-0.675 + ix * 0.45, 0.045, -0.47 + iz * 0.47))
			var bus := _mat(Color("7699ca"), 0.05, 0.35, 0.32)
			for i in 8:
				_part(panel, _box(0.012, 0.008, 1.36), bus, Vector3(-0.7875 + i * 0.225, 0.063, 0))
			for z in [-0.684, 0.684]:
				_part(panel, _box(1.72, 0.053, 0.046), dark, Vector3(0, -0.057, z))
			_part(n, _box(0.3, 0.3, 0.3), yellow, Vector3(0.5, 0.27, 0.5))
			_part(n, _box(0.31, 0.043, 0.308), steel, Vector3(0.5, 0.431, 0.5))
			_part(n, _box(0.145, 0.073, 0.02), dark, Vector3(0.5, 0.335, 0.65))
			_part(n, _box(0.089, 0.023, 0.012), glass, Vector3(0.5, 0.337, 0.663))
			_flange(n, steel, dark, Vector3(0, 0.156, 0.1), 0.204)
		"item_savskott":
			# ett skott med rotklump och två blad
			var sgreen := _mat(Color("68bd36"), 0.0, 0.87)
			_part(n, _cyl(0.071, 0.051, 0.06, 9), _mat(Color("b45434")), Vector3(0, 0.036, 0))
			_part(n, _cyl(0.078, 0.078, 0.017, 9), _mat(Color("ed9b69")), Vector3(0, 0.067, 0))
			_part(n, _ball(0.05, 0.043), _mat(Color("b4de56")), Vector3(0.03, 0.173, 0.012), Vector3(0, 0, 0.2))
			_part(n, _ball(0.07, 0.1), _mat(Color("5a4030"), 0.0, 0.95), Vector3(0, 0.05, 0))
			_limb(n, _mat(Color("7a9a4a")), Vector3(0, 0.08, 0), Vector3(0.01, 0.24, 0), 0.02, 0.012)
			_part(n, _ball(0.07, 0.05), sgreen, Vector3(0.06, 0.25, 0), Vector3(0, 0, 0.5))
			_part(n, _ball(0.06, 0.045), sgreen, Vector3(-0.05, 0.21, 0.02), Vector3(0, 0, -0.6))
		"item_savbark":
			# två böjda barkflak med bärnstensgul sav på insidan
			var bbark := _mat(Color("7a5230"), 0.0, 0.95)
			var bsap := _mat(Color("e9a23a"), 0.25, 0.3)
			for l in [[Vector3(-0.04, 0.05, 0.0), 0.3], [Vector3(0.05, 0.1, 0.02), -0.25]]:
				_part(n, _box(0.12, 0.035, 0.26), bbark, l[0], Vector3(0, l[1], 0.15))
				_part(n, _box(0.09, 0.012, 0.22), bsap, l[0] + Vector3(0, 0.022, 0), Vector3(0, l[1], 0.15))
				for j in 3:
					_part(n, _ball(0.02 - 0.003 * j, 0.027), _mat(Color("ffcc67"), 0.21, 0.15), l[0] + Basis(Vector3.UP, l[1]) * Vector3(0.022 * (j - 1), 0.031, (j - 1) * 0.062))
		"item_drivcell":
			for y in [0.024, 0.066, 0.15, 0.206]:
				_part(n, _cyl(0.092, 0.092, 0.014, 10), dark, Vector3(0, y, 0))
			_part(n, _box(0.1, 0.021, 0.046), steel, Vector3(0, 0.3, 0))
			# ett litet tryckkärl med grön fyllning och en svart ventil
			_part(n, _cyl(0.085, 0.085, 0.2, 10), _mat(Color("d8b04a"), 0.0, 0.35, 0.5), Vector3(0, 0.11, 0))
			_part(n, _cyl(0.09, 0.09, 0.07, 10), _mat(Color("3fc46a"), 1.2, 0.2), Vector3(0, 0.11, 0))
			_part(n, _ball(0.085, 0.08), _mat(Color("d8b04a"), 0.0, 0.35, 0.5), Vector3(0, 0.21, 0))
			_part(n, _cyl(0.03, 0.03, 0.06, 6), dark, Vector3(0, 0.27, 0))
		"item_harts":
			# Bärnstensfärgat harts med ljusa brottytor.
			var resin := _mat(Color("ef9020"), 0.11, 0.19)
			_rock(n, resin, Vector3(0.02, 0.082, 0), Vector3(0.144, 0.104, 0.114), 31)
			_rock(n, _mat(Color("ffd24b"), 0.23, 0.17), Vector3(0.029, 0.147, -0.016), Vector3(0.11, 0.064, 0.082), 94)
			_rock(n, _mat(Color("c66113"), 0.09, 0.22), Vector3(-0.09, 0.042, 0.07), Vector3(0.093, 0.049, 0.065), 54)
		"savtrad":
			# ett lågt savträd: bärnstensfärgad bark och ljus krona. Dropparna (Ripe) syns när trädet är moget.
			var sbark := _matx(Color("b0702c"), "bark", 0.85)
			var l1 := _matx(Color("8fcf52"), "leaf")
			var l2 := _matx(Color("b5dc5a"), "leaf")
			_limb(n, sbark, Vector3(0, 0, 0), Vector3(0.02, 0.75, 0), 0.11, 0.07, 7)
			_limb(n, sbark, Vector3(0.02, 0.6, 0), Vector3(0.26, 0.98, 0.08), 0.05, 0.03)
			_limb(n, sbark, Vector3(0.02, 0.6, 0), Vector3(-0.24, 0.95, -0.1), 0.05, 0.03)
			_crown(n, [l1, l2, l1], Vector3(0.0, 1.15, 0.0), 0.56, 5, 23, 0.8)
			var ripe := Node3D.new()
			ripe.name = "Ripe"
			n.add_child(ripe)
			var drop := _mat(Color("ffb52e"), 1.2, 0.2)
			for dpos in [Vector3(0.12, 0.5, 0.0), Vector3(-0.1, 0.38, 0.05), Vector3(0.0, 0.62, -0.11), Vector3(0.02, 0.28, 0.1)]:
				_part(ripe, _ball(0.05, 0.12), drop, dpos)
		"odling":
			# tre gånger tre rutor: en låg träram med jord i. Jordens färg (Soil) följer bördigheten.
			var plank := _matx(Color("8a6a44"), "bark", 0.9)
			for sx in [-1.0, 1.0]:
				_part(n, _box(0.14, 0.3, 2.9), plank, Vector3(1.38 * sx, 0.15, 0))
				_part(n, _box(2.9, 0.3, 0.14), plank, Vector3(0, 0.15, 1.38 * sx))
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					_part(n, _box(0.2, 0.42, 0.2), _mat(Color("5d452c"), 0.0, 0.9), Vector3(1.38 * cx, 0.21, 1.38 * cz))
					_part(n, _box(0.211, 0.084, 0.211), dark, Vector3(1.38 * cx, 0.404, 1.38 * cz))
					_part(n, _cyl(0.044, 0.044, 0.033, 6), steel, Vector3(1.38 * cx, 0.451, 1.38 * cz))
			# Fyra planteringsplatser. Droppslang och munstycken lämnar jorden fri att byta färg.
			for axis in 2:
				var angle := Vector3(0, axis * PI / 2, 0)
				_part(n, _box(2.68, 0.064, 0.081), dark, Vector3(0, 0.234, 0), angle)
				for s in [-1, 1]:
					_part(n, _box(0.1, 0.106, 0.114), steel, Basis.from_euler(angle) * Vector3(0.7 * s, 0.241, 0), angle)
					_part(n, _box(0.196, 0.297, 0.159), dark, Basis.from_euler(angle) * Vector3(0, 0.169, 1.38 * s), angle)
			_part(n, _cyl(0.124, 0.124, 0.087, 10), steel, Vector3(0, 0.273, 0))
			_part(n, _cyl(0.076, 0.076, 0.048, 10), yellow, Vector3(0, 0.324, 0))
			var soil := _part(n, _box(2.66, 0.2, 2.66), _mat(Color("3a2a1c"), 0.0, 1.0), Vector3(0, 0.12, 0))
			soil.name = "Soil"
		"plantskola":
			# en ruta bred, två djup: en låda med lock av glas där skott drivs upp. Bark in bak (+Z), skott ut fram (-Z).
			var pgreen := _matx(Color("6fcf4f"), "leaf")
			_part(n, _box(0.9, 0.16, 1.9), dark, Vector3(0, 0.08, 0))
			_part(n, _box(0.8, 0.34, 1.5), _matx(Color("8a6a44"), "bark", 0.9), Vector3(0, 0.33, 0.1))
			_part(n, _box(0.7, 0.06, 1.4), _mat(Color("3a2a1c"), 0.0, 1.0), Vector3(0, 0.51, 0.1))
			var bright := _mat(Color("a2ed65"))
			var leaf := _ball(0.097, 0.069)
			leaf.radial_segments = 7
			leaf.rings = 3
			for i in 4:
				var sprout := Vector3(0.135 * (1 if i % 2 == 0 else -1), 0.546, -0.39 + 0.321 * i)
				_part(n, _cyl(0.016, 0.02, 0.149, 6), pgreen, sprout + Vector3.UP * 0.068)
				for d in [-1, 1]:
					_part(n, leaf, bright if d > 0 else pgreen, sprout + Vector3(0.074 * d, 0.161, 0), Vector3(0, 0, d * 0.46))
			var lid := _mat(Color("9fe8ff"), 0.15, 0.1)
			lid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lid.albedo_color.a = 0.21
			_part(n, _box(0.84, 0.36, 1.54), lid, Vector3(0, 0.7, 0.1))
			# Taket är genomskinligt. Behåll smala spröjsar så att skotten syns uppifrån.
			for x in [-0.415, 0.415]:
				_part(n, _box(0.052, 0.049, 1.57), steel, Vector3(x, 0.889, 0.1))
				for z in [-0.654, 0.1, 0.854]:
					_part(n, _box(0.05, 0.414, 0.051), steel, Vector3(x, 0.697, z))
			for z in [-0.654, 0.1, 0.854]:
				_part(n, _box(0.852, 0.047, 0.05), steel, Vector3(0, 0.889, z))
			_part(n, _box(0.66, 0.085, 0.055), dark, Vector3(0, 0.47, 0.868))
			_part(n, _box(0.155, 0.033, 0.026), glass, Vector3(-0.18, 0.47, 0.904))
			_part(n, _box(0.6, 0.3, 0.06), yellow, Vector3(0, 0.3, -0.93))
		"funnel":
			# Trattens hals går ner i luckan och sidostöden vilar på träkanten.
			_part(n, _box(0.281, 0.406, 0.281), dark, Vector3(0, 0.43, 0))
			_part(n, _box(0.335, 0.088, 0.335), steel, Vector3(0, 0.582, 0))
			for s in [-1, 1]:
				_part(n, _box(0.063, 0.724, 0.093), steel, Vector3(0.352 * s, 0.582, 0), Vector3(0, 0, s * 0.17))
				_part(n, _box(0.093, 0.062, 0.216), dark, Vector3(0.394 * s, 0.271, 0))
			_part(n, _cyl(0.42, 0.2, 0.36, 4), violet2, Vector3(0, 0.78, 0), Vector3(0, PI / 4, 0))
			_part(n, _box(0.62, 0.05, 0.62), yellow, Vector3(0, 0.97, 0))
			_part(n, _box(0.5, 0.028, 0.5), dark, Vector3(0, 0.999, 0))
			for x in [-0.273, 0.273]:
				for z in [-0.273, 0.273]:
					_part(n, _box(0.047, 0.03, 0.047), steel, Vector3(x, 1.0, z))
			_stripes(n, yellow, dark, Vector3(-0.29, 0.971, 0.312), Vector3(0.29, 0.971, 0.312), 9, 0.056, 0.02)
	return n

## Som merged(), men med förenklade versioner för långt håll (LOD), som motorn väljer efter storleken på skärmen.
static func merged_lod(n: Node3D) -> ArrayMesh:
	var src := merged(n)
	var im := ImporterMesh.new()
	for si in src.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(src, si)
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, src.surface_get_material(si))
	im.generate_lods(60.0, 60.0, [])
	return im.get_mesh()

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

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
	var g_dark := _matx(Color("2c6338"), "leaf")
	var g_mid := _matx(Color("38793f"), "leaf")
	var g_top := _matx(Color("4f9650"), "leaf")
	var g_blue := _matx(Color("2f6b58"), "leaf")
	var leaf := _matx(Color("6fb646"), "leaf", 0.85)
	var leaf2 := _matx(Color("8ecb52"), "leaf", 0.85)
	var leaf_y := _matx(Color("c3cf55"), "leaf", 0.85)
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
				_crown(n, [leaf, leaf2, leaf_y if ti == 0 else leaf, leaf2], top + Vector3(0, 0.26, 0), 0.5 if not b else 0.42, 4 if not b else 3, 60 + ti * 7 + (20 if b else 0), 0.95)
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
			var s1 := _matx(Color("8a8780"), "rock")
			var s2 := _matx(Color("75726c"), "rock")
			var moss := _matx(Color("5c8a3e"), "leaf")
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

const NAMES := ["item_is", "item_manlandare", "slutmontering", "item_ved", "ore_kristall", "item_kristall", "item_lins", "item_laser", "item_navigator", "slipverk", "power_sol", "power_vedpanna", "funnel",
	"item_savskott", "item_savbark", "item_harts", "plantskola", "odling", "savtrad",
	"ror", "rorbro", "tank", "pump", "post", "extraktor", "destillator", "power_biokraft",
	"smaltare", "fraktionator", "spjalkare", "ventil", "tappverk", "item_drivcell", "skordare"]

static func has(name: String) -> bool:
	return name in NAMES or name.begins_with("malm_") or name in PLANTS

const PLANTS := ["trad_gran_a", "trad_gran_b", "trad_tall", "trad_torr", "trad_bjork_a", "trad_bjork_b", "trad_lov",
	"vaxt_buske", "vaxt_barbuske", "vaxt_stubbe", "vaxt_timmer", "sten_a", "sten_b"]

# ---------- vätskespårets byggnader ----------
# Rör, tankar och maskiner byggs av många små delar. De fasta delarna slås ihop till ett nät per material
# (_bake), och varje form byggs bara en gång och kopieras sedan, så att detaljerna inte kostar ritanrop.

const FLUID_SHAPES := ["ror", "rorbro", "tank", "pump", "post", "extraktor", "destillator", "smaltare",
	"fraktionator", "spjalkare", "ventil", "tappverk", "power_biokraft", "skordare"]
static var _fluid_tpl := {}

static func _fluid_build(name: String) -> Node3D:
	if not _fluid_tpl.has(name):
		var t := Node3D.new()
		_fluid_model(t, name)
		_bake(t)
		_fluid_tpl[name] = t
	return _fluid_tpl[name].duplicate()

## Mallarna hör inte till något träd, så de frias för hand när spelet stängs.
static func free_templates() -> void:
	for k in _fluid_tpl:
		_fluid_tpl[k].free()
	_fluid_tpl = {}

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
			if not (mi is MeshInstance3D) or str(mi.name) in ["Fluid", "Tank"]:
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

## Infälld arbetsyta. De yttre plattorna sitter parvis eftersom två kantceller
## delar på en port i den förseglade containern. Hela bordet blir ett enda nät.
static func bench_board(fr: Vector2i) -> ArrayMesh:
	var n := Node3D.new()
	var base := _mat(Color("172637"), 0, 0.6, 0.15)
	var steel := _mat(Color("56697a"), 0, 0.48, 0.26)
	var rim := _mat(Color("334456"), 0, 0.5, 0.13)
	var trim := _mat(Color("e6a237"), 0, 0.46, 0.12)
	var plate := [_mat(Color("91a5b4")), _mat(Color("889cac"))]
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
			_part(rail, _box(0.32, 0.018, 0.055), trim, Vector3(x, 0.02, -0.9))
			for j in w:
				_part(rail, _box(0.055, 0.018, 0.14), steel, Vector3(i + j + 0.5, 0.02, -0.16))
		# Hörnbeslag med tvåfasad skruv.
		_part(rail, _box(0.90, 0.045, 0.90), base, Vector3(-0.53, 0.01, -0.53))
		_part(rail, _cyl(0.22, 0.26, 0.08, 8), steel, Vector3(-0.53, 0.07, -0.53))
		_part(rail, _cyl(0.1, 0.1, 0.018, 6), base, Vector3(-0.53, 0.11, -0.53))
		_part(rail, _box(1.34, 0.052, 0.12), trim, Vector3(-0.56, 0.016, -1.18))
		_part(rail, _box(0.12, 0.052, 1.17), trim, Vector3(-1.17, 0.016, -0.56))
	var out := merged(n)
	n.free()
	return out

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
			_part(n, _cyl(0.4, 0.4, 0.04, 16, false), dark, Vector3(-0.36, 1.2, -0.1))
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
			_part(n, _cyl(0.36, 0.3, 0.14, 4), dark, Vector3(0, 1.16, 0), Vector3(0, PI / 4, 0))
			# savröret i hörnet, med lock, botten och ett rör in från pressen
			var efl := _part(n, _cyl(0.15, 0.15, 1.0, 12), glass, Vector3(0.74, 0.8, -0.74))
			efl.name = "Fluid"
			_part(n, _cyl(0.19, 0.19, 0.08, 12), dark, Vector3(0.74, 0.28, -0.74))
			_part(n, _cyl(0.19, 0.19, 0.08, 12), dark, Vector3(0.74, 1.32, -0.74))
			_limb(n, copper, Vector3(0.6, 0.45, -0.3), Vector3(0.74, 0.4, -0.6), 0.05, 0.05, 6)
			var screw := Node3D.new()
			screw.name = "Spin"
			screw.position = Vector3(0, 1.86, 0)
			n.add_child(screw)
			_part(screw, _cyl(0.08, 0.08, 0.5, 8), steel, Vector3(0, -0.2, 0))
			_part(screw, _box(0.9, 0.06, 0.14), dark, Vector3.ZERO)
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
			_part(n, _cyl(0.9, 0.9, 0.07, 18, false), lite, Vector3(0, 1.2, 0))
			_part(n, _cyl(0.875, 0.875, 0.05, 18, false), dark, Vector3(0, 0.78, 0))
			_bolts(n, dark, Vector3(0, 1.0, 0), 0.82, 12, 0.05)
			for sx in [-1.0, 1.0]:
				_part(n, _cyl(0.1, 0.1, 0.2, 10), dark, Vector3(float(sx) * 0.92, 0.95, 0), Vector3(0, 0, PI / 2))
				_part(n, _box(0.1, 0.7, 0.26), dark, Vector3(float(sx) * 0.98, 0.58, 0))
			var sfl := _part(n, _cyl(0.76, 0.76, 0.08, 18), glass, Vector3(0, 1.14, 0))
			sfl.name = "Fluid"
			var ice := _mat(Color("d6f4ff"), 0.3, 0.15)
			_part(n, _box(0.3, 0.22, 0.26), ice, Vector3(0.2, 1.2, -0.15), Vector3(0.2, 0.5, 0.1))
			_part(n, _box(0.2, 0.18, 0.22), ice, Vector3(-0.3, 1.19, 0.2), Vector3(0.1, 1.2, 0.3))
			_part(n, _box(0.16, 0.14, 0.14), ice, Vector3(-0.1, 1.18, -0.4), Vector3(0.4, 0.2, 0.2))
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
			_part(cspin, _cyl(0.3, 0.3, 0.04, 14, false), red, Vector3.ZERO)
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
			_part(vspin, _cyl(0.17, 0.17, 0.035, 12, false), red, Vector3.ZERO, Vector3(0, 0, PI / 2))
			_part(vspin, _box(0.03, 0.32, 0.04), red, Vector3.ZERO)
			_part(vspin, _box(0.03, 0.04, 0.32), red, Vector3.ZERO)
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
			_limb(harm, steel, Vector3(0.3, 0.1, 0), Vector3(1.0, 0.3, 0), 0.03, 0.03, 6)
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

static func build(name: String) -> Node3D:
	if name == "ror":
		return pipe(10) # rak sektion i verktygsraden
	if name in FLUID_SHAPES:
		return _fluid_build(name)
	var n := Node3D.new()
	var violet := _mat(Color("b47cff"), 0.55, 0.25)
	var violet2 := _mat(Color("8a5cf0"), 0.4, 0.25)
	var dark := _mat(Color("23262d"), 0.0, 0.55)
	var steel := _mat(Color("aeb4bf"), 0.0, 0.4, 0.3)
	var yellow := _mat(Color("f4b21a"))
	var glass := _mat(Color("9fe8ff"), 0.5, 0.1)
	if name in PLANTS:
		_plant_model(n, name)
		return n
	if name.begins_with("malm_"):
		# malm_<sort>_<a|b>
		var parts := name.split("_")
		_ore(n, parts[1], parts[2] == "b")
		return n
	match name:
		"item_is":
			# ett isblock med en skärva bredvid
			var iceb := _mat(Color("6fbfe4"), 0.0, 0.15, 0.1)
			_part(n, _box(0.2, 0.16, 0.18), iceb, Vector3(0, 0.09, 0), Vector3(0, 0.3, 0))
			_part(n, _box(0.09, 0.07, 0.08), _mat(Color("9fd8f0"), 0.0, 0.2, 0.1), Vector3(0.1, 0.045, 0.1), Vector3(0, 0.9, 0))
		"item_manlandare":
			# en liten landare: kapsel på fyra ben, med en guldfärgad kjol
			var hull := _mat(Color("e8e2d0"), 0.0, 0.5, 0.3)
			var gold := _mat(Color("d9a93a"), 0.0, 0.35, 0.8)
			_part(n, _cyl(0.1, 0.13, 0.09, 8), gold, Vector3(0, 0.13, 0))
			_part(n, _cyl(0.06, 0.1, 0.1, 8), hull, Vector3(0, 0.225, 0))
			_part(n, _ball(0.06, 0.07), hull, Vector3(0, 0.275, 0))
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
			# traversen med lyftblock: snurrar långsamt när maskinen går (Spin)
			var spin := Node3D.new()
			spin.name = "Spin"
			spin.position = Vector3(0, 2.86, 0)
			n.add_child(spin)
			_part(spin, _box(3.2, 0.14, 0.2), yellow, Vector3.ZERO)
			_part(spin, _box(0.34, 0.2, 0.34), dark, Vector3(0.9, -0.12, 0))
			_part(spin, _cyl(0.02, 0.02, 0.7, 5), dark, Vector3(0.9, -0.55, 0))
			_part(spin, _box(0.16, 0.1, 0.16), steel, Vector3(0.9, -0.92, 0))
			# landaren på plattan
			_part(n, _cyl(0.62, 0.8, 0.5, 8), gold2, Vector3(0, 0.95, 0))
			_part(n, _cyl(0.36, 0.6, 0.55, 8), hull2, Vector3(0, 1.47, 0))
			_part(n, _ball(0.36, 0.4), hull2, Vector3(0, 1.74, 0))
			_part(n, _box(0.2, 0.16, 0.05), glass, Vector3(0, 1.55, -0.47))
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
			_part(n, _cyl(0.04, 0.04, 0.7, 8), copper, Vector3(0.45, 1.0, -0.3), Vector3(0.6, 0, -0.6))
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
		"item_savskott":
			# ett skott med rotklump och två blad
			var sgreen := _matx(Color("6fcf4f"), "leaf")
			_part(n, _ball(0.07, 0.1), _mat(Color("5a4030"), 0.0, 0.95), Vector3(0, 0.05, 0))
			_limb(n, _mat(Color("7a9a4a")), Vector3(0, 0.08, 0), Vector3(0.01, 0.24, 0), 0.02, 0.012)
			_part(n, _ball(0.07, 0.05), sgreen, Vector3(0.06, 0.25, 0), Vector3(0, 0, 0.5))
			_part(n, _ball(0.06, 0.045), sgreen, Vector3(-0.05, 0.21, 0.02), Vector3(0, 0, -0.6))
		"item_savbark":
			# två böjda barkflak med bärnstensgul sav på insidan
			var bbark := _matx(Color("7a5230"), "bark", 0.95)
			var bsap := _mat(Color("e9a23a"), 0.25, 0.3)
			for l in [[Vector3(-0.04, 0.05, 0.0), 0.3], [Vector3(0.05, 0.1, 0.02), -0.25]]:
				_part(n, _box(0.12, 0.035, 0.26), bbark, l[0], Vector3(0, l[1], 0.15))
				_part(n, _box(0.09, 0.012, 0.22), bsap, l[0] + Vector3(0, 0.022, 0), Vector3(0, l[1], 0.15))
		"item_drivcell":
			# ett litet tryckkärl med grön fyllning och en svart ventil
			_part(n, _cyl(0.085, 0.085, 0.2, 10), _mat(Color("d8b04a"), 0.0, 0.35, 0.5), Vector3(0, 0.11, 0))
			_part(n, _cyl(0.09, 0.09, 0.07, 10), _mat(Color("3fc46a"), 1.2, 0.2), Vector3(0, 0.11, 0))
			_part(n, _ball(0.085, 0.08), _mat(Color("d8b04a"), 0.0, 0.35, 0.5), Vector3(0, 0.21, 0))
			_part(n, _cyl(0.03, 0.03, 0.06, 6), dark, Vector3(0, 0.27, 0))
		"item_harts":
			# en gjuten klump harts, halvt genomskinlig
			_part(n, _box(0.2, 0.11, 0.15), _mat(Color("f2b233"), 0.45, 0.15), Vector3(0, 0.06, 0), Vector3(0, 0.3, 0))
			_part(n, _ball(0.05, 0.06), _mat(Color("ffd36a"), 0.6, 0.1), Vector3(0.05, 0.13, 0.02))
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
			var soil := _part(n, _box(2.66, 0.2, 2.66), _mat(Color("3a2a1c"), 0.0, 1.0), Vector3(0, 0.12, 0))
			soil.name = "Soil"
		"plantskola":
			# en ruta bred, två djup: en låda med lock av glas där skott drivs upp. Bark in bak (+Z), skott ut fram (-Z).
			var pgreen := _matx(Color("6fcf4f"), "leaf")
			_part(n, _box(0.9, 0.16, 1.9), dark, Vector3(0, 0.08, 0))
			_part(n, _box(0.8, 0.34, 1.5), _matx(Color("8a6a44"), "bark", 0.9), Vector3(0, 0.33, 0.1))
			_part(n, _box(0.7, 0.06, 1.4), _mat(Color("3a2a1c"), 0.0, 1.0), Vector3(0, 0.51, 0.1))
			for i in 4:
				_part(n, _ball(0.09, 0.14), pgreen, Vector3(0.16 * (1 if i % 2 == 0 else -1), 0.6, -0.35 + 0.3 * i))
			var lid := _mat(Color("9fe8ff"), 0.15, 0.1)
			lid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lid.albedo_color.a = 0.35
			_part(n, _box(0.84, 0.36, 1.54), lid, Vector3(0, 0.7, 0.1))
			_part(n, _box(0.88, 0.05, 1.58), steel, Vector3(0, 0.9, 0.1))
			_part(n, _box(0.6, 0.3, 0.06), yellow, Vector3(0, 0.3, -0.93))
		"funnel":
			_part(n, _cyl(0.42, 0.2, 0.36, 4), violet2, Vector3(0, 0.78, 0), Vector3(0, PI / 4, 0))
			_part(n, _box(0.62, 0.05, 0.62), yellow, Vector3(0, 0.97, 0))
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

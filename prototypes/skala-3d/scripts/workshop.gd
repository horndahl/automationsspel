extends RefCounted
## Samma emalj, skalor och lås som på de förseglade lådorna.
## Bara fasta delar. Hjul, gods, verktyg och driftlampor rör sig fritt.
const Case = preload("res://scripts/factory_case.gd")
const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")

static var _cache := {}

static func model(key: String) -> Node3D:
	var root := Models.inst(key)
	match key:
		"press", "dragverk", "montering", "ugn", "smaltverk", "drill", "slipverk", "plantskola", "slutmontering", "workbench", "dock", "car", "truck":
			fit(root, key)
	return root

static func fit(root: Node3D, key: String) -> void:
	if not _cache.has(key):
		var n := Case.Parts.new()
		match key:
			"garage": _garage(n)
			"car", "truck", "box", "van", "moped", "pack", "carrier": _vehicle(n, key)
			"dock", "workshop", "workbench": _bench(n, key)
			_: _machine(n, key)
		_cache[key] = Models.painted(n.batch)
	var fitting := MeshInstance3D.new()
	fitting.name = "Fittings"
	fitting.mesh = _cache[key]
	fitting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fitting)

## En fast nyckel med öppet gap, mörkt gummigrepp och ringände.
## Ovansidan är +Y, skaftet ligger längs X. Återkommer som märke på skåpen.
static func _spanner(n: Case.Parts, at: Vector3, angle: float, size: float) -> void:
	var tool := n.group(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), at))
	var steel := S._mat(Case.IVORY, 0.06, 0.36, 0.4)
	var ink := S._mat(Case.INK)
	var paint := S._mat(Case.ORANGE)
	tool.box(Vector3(0.69, 0.047, 0.11), steel, Vector3.ZERO)
	tool.pin(0.125, 0.125, 0.063, 10, steel, Vector3(-0.355, 0, 0))
	tool.pin(0.066, 0.066, 0.015, 6, ink, Vector3(-0.355, 0.034, 0))
	tool.box(Vector3(0.32, 0.056, 0.124), paint, Vector3(-0.015, 0, 0))
	tool.pin(0.133, 0.133, 0.066, 8, steel, Vector3(0.328, 0, 0))
	for side in [-1, 1]:
		tool.box(Vector3(0.163, 0.063, 0.089), steel, Vector3(0.436, 0, side * 0.106))
	tool.box(Vector3(0.112, 0.076, 0.12), ink, Vector3(0.422, 0, 0))

static func _badge(n: Case.Parts, pos: Vector3, size: float) -> void:
	var face := n.group(Transform3D(Basis.from_scale(Vector3.ONE * size), pos))
	face.bevel(S._mat(Case.INK), 1.24, 1.24, 0, -0.024, 0.02, 0.28)
	face.bevel(S._mat(Case.IVORY), 1.2, 1.2, 0, 0.018, 0.043, 0.26)
	face.bevel(S._mat(Case.ENAMEL), 1.12, 1.12, 0, 0.041, 0.059, 0.235)
	_spanner(face, Vector3(0, 0.084, 0), 0.72, 1.03)

## Slädens nollpunkt, skala och lås följer maskinen även på ritbordet.
static func _machine(n: Case.Parts, key: String) -> void:
	var enamel := S._mat(Case.ENAMEL, 0.0, 0.44, 0.32)
	var ink := S._mat(Case.INK)
	var copper := S._mat(Color("e3833b"), 0.04, 0.38, 0.38)
	var steel := S._mat(Case.IVORY, 0.03, 0.39, 0.34)
	match key:
		"drill":
			# Slitsar i motorhuven och en inställningsskala bredvid spindeln.
			n.bevel(enamel, 0.54, 0.424, 0.38, 2.035, 2.082, 0.046)
			for i in 4:
				n.box(Vector3(0.324, 0.024, 0.042), ink, Vector3(0, 2.088, 0.244 + 0.09 * i))
			Case._ruler(n, 1.04, Vector3(0, 1.615, -0.597), 0, 0.147, 0.08)
			Case._latch(n, Vector3(-0.661, 1.581, -0.61), 0, 0.67)
			Case._latch(n, Vector3(0.65, 1.571, -0.358), PI / 2, 0.52)
		"montering":
			# Det rörliga gripdonet går fritt över gradskivan.
			for side in [-1, 1]:
				Case._ruler(n, 1.02, Vector3(0.1, 0.65, -0.1 + side * 0.571), 0, 0.134, 0.074)
				Case._latch(n, Vector3(0.71, 0.636, -0.1 + side * 0.566), -PI / 2.0, 0.421)
			n.pin(0.177, 0.177, 0.052, 12, enamel, Vector3(-0.72, 1.398, 0.72))
			n.pin(0.112, 0.119, 0.038, 6, copper, Vector3(-0.72, 1.441, 0.72))
			n.pin(0.052, 0.052, 0.023, 6, ink, Vector3(-0.72, 1.465, 0.72))
		"press":
			Case._ruler(n, 0.689, Vector3(0, 1.265, -0.282), 0, 0.083, 0.053)
			Case._latch(n, Vector3(-0.277, 1.263, 0.09), PI, 0.477)
			n.pin(0.123, 0.127, 0.064, 12, copper, Vector3(0, 1.563, -0.05))
			n.pin(0.07, 0.07, 0.057, 6, steel, Vector3(0, 1.605, -0.05))
		"dragverk":
			# Två lagerbockar på ömse sidor om kopparspolen.
			for side in [-1, 1]:
				Case._latch(n, Vector3(side * 0.333, 0.739, -0.2), -side * PI / 2, 0.358)
			Case._ruler(n, 0.42, Vector3(-0.06, 0.758, 0.339), PI, 0.081, 0.052)
		"ugn":
			Case._ruler(n, 0.724, Vector3(0, 1.211, -0.549), 0, 0.099, 0.06)
			for side in [-1, 1]:
				Case._latch(n, Vector3(side * 0.349, 1.18, 0.175), -side * PI / 2, 0.464)
			n.pin(0.155, 0.155, 0.085, 12, copper, Vector3(0.2, 1.692, 0.62))
		"smaltverk":
			# Kopparband runt degeln, under den glödande öppningen.
			for y in [0.61, 1.097]:
				n.pin(0.722, 0.722, 0.069, 16, copper, Vector3(0, y, 0.1))
			for side in [-1, 1]:
				Case._latch(n, Vector3(side * 0.683, 1.287, 0.1), -side * PI / 2, 0.508)
		"slipverk":
			Case._ruler(n, 0.668, Vector3(0, 0.781, -0.087), 0, 0.1, 0.054)
			Case._latch(n, Vector3(-0.32, 0.761, 0.223), PI / 2, 0.392)
		"plantskola":
			Case._ruler(n, 1.46, Vector3(-0.392, 0.956, 0.1), PI / 2, 0.09, 0.08)
			for x in [-0.32, 0.32]:
				Case._latch(n, Vector3(x, 0.919, -0.637), 0, 0.428)
		"slutmontering":
			for side in [-1, 1]:
				Case._ruler(n, 2.983, Vector3(side * 1.771, 0.289, 0), side * PI / 2, 0.154, 0.119)
				Case._latch(n, Vector3(side * 1.73, 0.265, -1.735), 0, 0.885)

static func _vehicle(n: Case.Parts, key: String) -> void:
	var ink := S._mat(Case.INK)
	var paint := S._mat(Case.ENAMEL, 0.02, 0.44, 0.24)
	var ivory := S._mat(Case.IVORY)
	if key in ["truck", "box"]:
		# Skåpet blir en stor verktygslåda. Behåll läsbara hyttfärger.
		var big := key == "box"
		var w := 2.094 if big else 1.898
		var d := 3.532 if big else 2.526
		var y := 2.893 if big else 2.384
		var z := 0.924 if big else 0.75
		_badge(n, Vector3(0, y + 0.003, z), w * 0.438)
		for side in [-1, 1]:
			var rail := n.group(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(0, y, z + side * (d * 0.5 - 0.39))))
			rail.box(Vector3(0.18, 0.054, w), ink, Vector3.ZERO)
			rail.box(Vector3(0.123, 0.035, w), paint, Vector3.UP * 0.04)
			for sx in [-1, 1]:
				rail.box(Vector3(0.164, 0.479, 0.049), ink, Vector3(0, -0.212, sx * w * 0.5))
				rail.box(Vector3(0.09, 0.162, 0.051), ivory, Vector3(0, -0.347, sx * (w * 0.5 + 0.008)))
				Case._latch(rail, Vector3(0, 0.049, sx * (w * 0.5 - 0.081)), PI if sx > 0 else 0.0, 0.68)
		return
	if key == "car":
		# Spännen på motorhuven. Håll flak och förarplats helt fria.
		for side in [-1, 1]:
			n.box(Vector3(0.087, 0.022, 0.666), ivory, Vector3(side * 0.325, 0.772, -0.885))
			Case._latch(n, Vector3(side * 0.325, 0.783, -1.139), 0, 0.442)
		_badge(n, Vector3(0, 0.84, -0.86), 0.272)
		return
	# Samma surrningsbeslag på de öppna flaken, i höjd med respektive lämkant.
	var bed: Vector4
	match key:
		"moped": bed = Vector4(0.555, 0.909, -0.58, 0.34)
		"pack": bed = Vector4(0.747, 1.45, 0.704, 0.49)
		"carrier": bed = Vector4(0.51, 0.873, 0.23, 0.461)
		_: bed = Vector4(0.718, 1.131, 0.69, 0.509)
	var width := 0.416 if key == "pack" else 0.329
	for side in [-1, 1]:
		for end in [-1, 1]:
			Case._latch(n, Vector3(side * bed.x, bed.y, bed.z + end * bed.w), -side * PI / 2.0, width)

static func _bench(n: Case.Parts, key: String) -> void:
	if key == "dock":
		var enamel := S._mat(Case.ENAMEL)
		# Dubbelfalsad plåt på lastkajen. Fri sikt över alla bandmynningar.
		for side in [-1, 1]:
			n.box(Vector3(0.115, 0.075, 4.41), enamel, Vector3(0.3 + side * 1.258, 3.064, 0))
			for z in [-2.049, 2.049]:
				Case._latch(n, Vector3(0.3 + side * 1.208, 3.061, z), -side * PI / 2, 0.832)
		_badge(n, Vector3(0.3, 3.065, 0), 1.26)
	else:
		var lab := key == "workshop"
		var pos := Vector3(0, 1.235, 1.906) if lab else Vector3(0, 1.069, 1.641)
		Case._ruler(n, 4.3 if lab else 3.95, pos, PI, 0.127, 0.09)
		for side in [-1, 1]:
			Case._latch(n, pos + Vector3(side * (2.301 if lab else 2.12), 0, -0.034), PI, 0.775)

## Lokalt origo är mittstolpen i garagets bakvägg. Verktygen hänger på
## befintlig plåt så att båda genomgångarna och golvet förblir fria.
static func _garage(n: Case.Parts) -> void:
	var ink := S._mat(Case.INK)
	var paint := S._mat(Case.ENAMEL)
	var orange := S._mat(Case.ORANGE)
	var chrome := S._mat(Color("b2c7cb"), 0.0, 0.34, 0.39)
	var lamp := S._mat(Color("ffdfa2"), 0.86)
	Case._ruler(n, 13.41, Vector3(0, 3.18, 0.16), 0, 0.253, 0.125)
	for side in [-1, 1]:
		# Verktygstavla i det breda väggfältet. Verktygen lutar lite utåt.
		var at := Vector3(side * 1.0, 1.265, 0.283)
		var rack := n.group(Transform3D(Basis(Vector3.RIGHT, 1.12), at))
		rack.bevel(ink, 1.533, 1.32, 0, -0.164, -0.003, 0.065)
		rack.bevel(paint, 1.436, 1.235, 0, -0.012, 0.034, 0.044)
		rack.box(Vector3(1.471, 0.124, 0.08), orange, Vector3(0, 0.04, -0.56))
		for i in 5:
			for j in 4:
				rack.tick(Vector2(0.048, 0.048), ink, Vector3((i - 2) * 0.274, 0.045, (j - 1.5) * 0.241))
		if side < 0:
			for i in 3:
				_spanner(rack, Vector3((i - 1) * 0.445, 0.086, i * -0.065), PI / 2, 0.946 - i * 0.137)
		else:
			# Klubban och mejslarna hänger i arbetsordning.
			rack.box(Vector3(0.119, 0.106, 0.762), orange, Vector3(-0.299, 0.089, 0.068))
			rack.box(Vector3(0.527, 0.187, 0.235), chrome, Vector3(-0.301, 0.111, -0.274))
			rack.box(Vector3(0.25, 0.2, 0.25), ink, Vector3(-0.294, 0.111, -0.274))
			for i in 2:
				var x := 0.205 + 0.252 * i
				rack.box(Vector3(0.047, 0.052, 0.656), chrome, Vector3(x, 0.089, -0.016))
				rack.box(Vector3(0.131, 0.111, 0.41), orange if i == 0 else lamp, Vector3(x, 0.113, 0.213))
		var x: float = side * 6.042
		# Lamphus och infästning vid portarnas utsida.
		n.bevel(ink, 1.429, 0.62, 0.268, 2.69, 2.982, 0.122, 0.036, x)
		n.box(Vector3(1.185, 0.11, 0.332), lamp, Vector3(x, 2.729, 0.448))
		for dx in [-0.523, 0.523]:
			Case._latch(n, Vector3(x + dx, 3.158, -0.105), 0, 0.857)
		# Verkstadens märke på sidofälten, över ventilationsgallren.
		var mount := n.group(Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(x, 1.914, 0.251)))
		mount.box(Vector3(0.822, 0.121, 1.164), ink, Vector3(0, -0.073, 0))
		_badge(mount, Vector3.ZERO, 0.964)

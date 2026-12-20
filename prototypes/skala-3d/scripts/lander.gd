extends Node3D
## Norrskens landare. Samma modell i världen och i lastvyn. Ett fast nät
## för platta och farkost, ett MultiMesh per lastslag med ett exemplar per enhet.
const B = preload("res://scripts/sim/balance.gd")
const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const SITE := Vector3(62.5, 0.02, 8.0)
const BAYS := [Color("68c6ff"), Color("51e791"), Color("ffa039")]
static var hull: Mesh
static var ship_mesh: Mesh
var bins := {}
var last_step := -1

# En sparad landning kan öppnas innan någon lastvy eller platta har visats.
static func flight_mesh() -> Mesh:
	if ship_mesh == null:
		hull = _build()
	return ship_mesh

func _init() -> void:
	if hull == null:
		hull = _build()
	var frame := MeshInstance3D.new()
	frame.mesh = hull
	add_child(frame)
	var lane := 0
	for it in B.EXPEDITION:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.one_surface(Models.cargo_mesh("item_" + it))
		var cols := int(B.EXPEDITION[it]) / 2
		mm.instance_count = cols * 2 * B.LOAD_MINUTES
		mm.visible_instance_count = 0
		# Fem rader med två lager. Fyll bakifrån för att även en halv last ska synas.
		var size := mm.mesh.get_aabb()
		var sc := minf(0.56 / size.size.x, 0.34 / size.size.z)
		var dy := sc * size.size.y
		for i in mm.instance_count:
			var cell := Vector3((lane - 1) * 3.48 + ((i % cols + 0.5) / cols - 0.5) * 2.92,
				0.36 + dy * (i / (cols * B.LOAD_MINUTES)), 1.94 + (i / cols % B.LOAD_MINUTES) * 0.38)
			var pos := cell - (size.get_center() - Vector3.UP * size.size.y * 0.5) * sc
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos))
		var cargo := MultiMeshInstance3D.new()
		cargo.multimesh = mm
		add_child(cargo)
		bins[it] = mm
		lane += 1

func sync(s) -> bool:
	var t: int = s.loading_ticks()
	if t == last_step:
		return false
	var changed := last_step < 0
	last_step = t
	for it in bins:
		var n: int = s.aboard(it)
		if bins[it].visible_instance_count != n:
			bins[it].visible_instance_count = n
			changed = true
	return changed

static func _build() -> Mesh:
	var deck := Node3D.new()
	var ink := S._mat(Color("142031"), 0.0, 0.48, 0.34)
	var slate := S._mat(Color("455974"), 0.0, 0.53, 0.42)
	var steel := S._mat(Color("9bacbf"), 0.0, 0.26, 0.59)
	var frost := S._mat(Color("ecf2f7"), 0.0, 0.34, 0.24)
	var foil := S._mat(Color("ea9a27"), 0.0, 0.34, 0.6)
	var gold := S._mat(Color("ffb837"), 0.0, 0.45, 0.18)
	var glass := S._mat(Color("145073"), 0.19, 0.16, 0.35)
	var blue := S._mat(Color("16418d"), 0.08, 0.32, 0.35)
	var glow := S._mat(Color("74f8ff"), 1.1)
	var beacon := S._mat(Color("ff6542"), 0.67)
	S._plinth(deck, ink, slate, 11.1, 8.25)
	for side in [-1, 1]:
		var x: float = 5.34 * side
		S._stripes(deck, gold, ink, Vector3(x, 0.23, -3.81), Vector3(x, 0.23, 3.81), 31, 0.035, 0.19)
		S._part(deck, S._box(0.05, 0.05, 7.72), frost, Vector3(5.15 * side, 0.23, 0))
		for z in [-3.6, -1.32, 1.0, 3.6]:
			S._part(deck, S._box(0.15, 0.09, 0.24), glow, Vector3(x, 0.27, z))
		for i in 3:
			S._part(deck, S._box(0.92, 0.05, 1.43), ink, Vector3(4.44 * side, 0.24, -2.94 + 1.55 * i))
			for j in 9:
				S._part(deck, S._box(0.80, 0.05, 0.066), slate, Vector3(4.44 * side, 0.266, -3.56 + 1.55 * i + 0.154 * j))
	for i in 3:
		var x := (i - 1) * 3.48
		var tint := S._mat(BAYS[i], 0.28)
		S._part(deck, S._box(3.21, 0.14, 2.15), ink, Vector3(x, 0.29, 2.7))
		S._part(deck, S._box(3.16, 0.16, 0.1), tint, Vector3(x, 0.4, 3.79))
		for side in [-1, 1]:
			S._part(deck, S._box(0.088, 0.16, 2.22), steel, Vector3(x + side * 1.569, 0.39, 2.7))
			for edge in [1.71, 3.72]:
				S._part(deck, S._box(0.16, 0.56, 0.17), tint, Vector3(x + side * 1.55, 0.59, edge))
				S._part(deck, S._box(0.16, 0.062, 0.17), frost, Vector3(x + side * 1.55, 0.89, edge))
		for j in 4:
			S._part(deck, S._box(2.94, 0.01, 0.026), slate, Vector3(x, 0.36, 2.13 + 0.38 * j))
	var ship := Node3D.new()
	deck.add_child(ship)
	ship.position = Vector3(0, 0.22, -1.13)
	# Landningsställ med teleskopben, förankrade i en åttakantig motorring.
	for p in [[2.74, 0.08, ink], [2.65, 0.10, frost], [2.59, 0.12, slate], [2.24, 0.14, ink]]:
		S._part(ship, S._cyl(p[0], p[0], p[1], 32), p[2], Vector3(0, p[1] / 2.0, 0))
	for j in 4:
		var a := PI * 0.25 + j * PI * 0.5
		var axis := Vector3(cos(a), 0, sin(a))
		var cross := Vector3(-axis.z, 0, axis.x)
		var foot := axis * 2.69 + Vector3.UP * 0.27
		var head := axis * 1.52 + Vector3.UP * 1.83
		S._part(ship, S._cyl(0.27, 0.38, 0.16, 10), ink, foot - Vector3.UP * 0.11)
		S._part(ship, S._cyl(0.18, 0.31, 0.13, 10), gold, foot)
		S._limb(ship, steel, foot, head, 0.094, 0.10, 10)
		S._limb(ship, frost, foot.lerp(head, 0.49), head, 0.146, 0.15, 10)
		S._limb(ship, ink, foot.lerp(head, 0.41), foot.lerp(head, 0.52), 0.156, 0.156, 10)
		for s in [-1, 1]:
			S._limb(ship, steel, foot.lerp(head, 0.18), axis * 1.32 + cross * 0.7 * s + Vector3.UP, 0.051, 0.07, 8)
		S._part(ship, S._ball(0.21, 0.42), ink, head)
	for ring in [[0.38, 0.75, 0.63, 0.52, ink], [1.06, 1.55, 0.38, 1.04, steel],
			[1.68, 1.66, 0.19, 1.24, ink], [1.58, 1.64, 0.89, 1.74, foil],
			[1.66, 1.66, 0.13, 2.19, gold], [1.59, 1.61, 0.17, 2.33, ink],
			[1.37, 1.46, 0.34, 2.55, frost], [1.15, 1.36, 0.86, 3.13, ink],
			[0.92, 1.17, 0.61, 3.84, frost], [0.98, 0.98, 0.14, 4.12, gold],
			[0.70, 0.83, 0.21, 4.29, slate], [0.57, 0.61, 0.08, 4.42, frost]]:
		S._part(ship, S._cyl(ring[0], ring[1], ring[2], 12), ring[4], Vector3(0, ring[3], 0))
	S._bolts(ship, steel, Vector3(0, 4.485, 0), 0.46, 10, 0.076)
	for j in 12:
		var wall := Node3D.new()
		ship.add_child(wall)
		wall.rotation.y = TAU * (j + 0.5) / 12
		S._part(wall, S._box(0.74, 0.65, 0.09), gold if j % 3 == 0 else foil, Vector3(0, 1.75, 1.58))
		S._part(wall, S._box(0.07, 0.84, 0.1), ink, Vector3(-0.385, 1.75, 1.58))
		if j % 3 == 1:
			S._part(wall, S._box(0.52, 0.5, 0.16), slate, Vector3(0, 1.75, 1.63))
			for i in 4:
				S._part(wall, S._box(0.4, 0.035, 0.04), steel, Vector3(0, 1.57 + 0.115 * i, 1.72))
		var pane := Node3D.new()
		wall.add_child(pane)
		pane.position = Vector3(0, 3.12, 1.22)
		pane.rotation.x = -0.236
		S._part(pane, S._box(0.56, 0.59, 0.09), glass if j % 3 != 1 else frost, Vector3.ZERO)
		S._part(pane, S._box(0.46, 0.052, 0.04), glow if j % 3 != 1 else gold, Vector3(0, 0.194, 0.052))
	# Solvingar på svängleder, sändare och en riktantenn på taket.
	for side in [-1, 1]:
		S._part(ship, S._box(2.2, 0.16, 0.18), steel, Vector3(2.01 * side, 2.49, 0))
		S._part(ship, S._cyl(0.19, 0.19, 0.56, 10), gold, Vector3(1.92 * side, 2.48, 0), Vector3(PI / 2, 0, 0))
		var wing := Node3D.new()
		wing.position = Vector3(3.43 * side, 2.5, 0)
		wing.rotation.x = 0.39
		ship.add_child(wing)
		S._part(wing, S._box(2.66, 0.14, 2.0), steel, Vector3.ZERO)
		for i in 5:
			for j in 4:
				S._part(wing, S._box(0.464, 0.065, 0.415), blue, Vector3(0.502 * (i - 2), 0.096, 0.46 * (j - 1.5)))
		S._part(wing, S._box(0.095, 0.14, 2.02), gold, Vector3(side * 1.29, 0.052, 0))
		S._part(ship, S._cyl(0.05, 0.07, 1.29, 8), steel, Vector3(side * 0.79, 4.27, -0.42))
		S._part(ship, S._ball(0.09, 0.18), beacon, Vector3(side * 0.79, 4.96, -0.42))
	var dish := Node3D.new()
	ship.add_child(dish)
	dish.position = Vector3(0.79, 4.84, -0.42)
	dish.rotation = Vector3(0.59, 0.23, -0.72)
	S._part(dish, S._cyl(0.52, 0.17, 0.23, 16), frost, Vector3.ZERO)
	S._part(dish, S._cyl(0.045, 0.04, 0.4, 8), ink, Vector3(0, 0.27, 0))
	S._part(dish, S._ball(0.081, 0.162), gold, Vector3(0, 0.48, 0))
	ship_mesh = Models.one_surface(S.merged(ship))
	var mesh := Models.one_surface(S.merged(deck))
	deck.free()
	return mesh

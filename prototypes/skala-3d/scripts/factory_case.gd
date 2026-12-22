extends RefCounted
## Verktygslådans beslag och produktmärke. Ett lock i standardmått från
## modellen, men insidan följer den förseglade ritningens verkliga rutnät.

const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const Grid = preload("res://scripts/sim/grid.gd")

const IVORY := Color("ead5ae")
const ORANGE := Color("ff771b")
const ENAMEL := Color("234761")
const INK := Color("122637")
const BOX_TOP := 2.36
const HALL_TOP := 4.0

static var _lids := {}

## Fäst kabeln vid beslaget närmast strömkällan. Måtten är redan vridna
## i världen. När skalet lyfts sitter kabeln kvar på bottenplattans hörn.
static func wire_contact(unit: Dictionary, source: Vector3, hall: bool, opened: bool) -> Vector3:
	var centre := Vector3(unit.x + unit.w * 0.5, 0, unit.y + unit.h * 0.5)
	var dx := 1.0 if source.x >= centre.x else -1.0
	var dz := 1.0 if source.z >= centre.z else -1.0
	if opened:
		return centre + Vector3(dx * (unit.w * 0.5 - 0.069), 0.55, dz * (unit.h * 0.5 - 0.069))
	var inset := 0.473 if hall else 0.463
	return centre + Vector3(dx * unit.w * inset, HALL_TOP + 0.19 if hall else BOX_TOP + 0.13, dz * unit.h * inset)

## Bygg mätskalor, golv och hörn direkt i samma nät. Alla kopior av en
## grundform delar sina punkter. Inga tillfälliga noder eller GPU-läsningar
## per mätstreck och golvskruv när man trycker I eller förseglar en hall.
class Parts:
	static var cube := BoxMesh.new().get_mesh_arrays()
	static var plane := PlaneMesh.new().get_mesh_arrays()
	static var pins := {}
	var batch: Models.PaintedMesh
	var xf: Transform3D

	func _init(surface := Models.PaintedMesh.new(), pose := Transform3D.IDENTITY) -> void:
		batch = surface
		xf = pose

	func group(local: Transform3D) -> Parts:
		return Parts.new(batch, xf * local)

	func box(size: Vector3, mat: Material, pos: Vector3) -> void:
		batch.append(cube, mat, xf * Transform3D(Basis.from_scale(size), pos))

	func tick(size: Vector2, mat: Material, pos: Vector3) -> void:
		# Godots standardplan är två enheter per sida.
		var scale := Vector3(size.x * 0.5, 1, size.y * 0.5)
		batch.append(plane, mat, xf * Transform3D(Basis.from_scale(scale), pos))

	func pin(r1: float, r2: float, h: float, seg: int, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
		var key := Vector4(r1, r2, h, seg)
		if not pins.has(key):
			pins[key] = S._cyl(r1, r2, h, seg).get_mesh_arrays()
		batch.append(pins[key], mat, xf * Transform3D(Basis.from_euler(rot), pos))

	func bevel(mat: Material, w: float, d: float, z: float, low: float, high: float, cut: float, taper := 0.0, x := 0.0) -> void:
		batch.append(S.chamfer_arrays(w, d, z, low, high, cut, taper), mat, xf.translated_local(Vector3.RIGHT * x))

## Låsets axel och de två öronen syns även när locket är avtaget.
static func _latch(n: Parts, at: Vector3, yaw: float, size: float) -> void:
	var block := n.group(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at))
	var orange := S._mat(ORANGE, 0.06, 0.36, 0.15)
	var gold := S._mat(Color("ffae3c"), 0.04, 0.37, 0.2)
	var steel := S._mat(Color("d3c7ac"), 0.0, 0.41, 0.45)
	var rust := S._mat(Color("9e3918"), 0.0, 0.49, 0.2)
	block.bevel(rust, 0.44, 0.39, 0, -0.19, 0.075, 0.073)
	block.bevel(orange, 0.46, 0.4, 0, -0.125, 0.10, 0.069, 0.018)
	for x in [-0.149, 0.149]:
		block.bevel(orange, 0.108, 0.32, 0, 0.095, 0.154, 0.018, 0.011, x)
		block.pin(0.029, 0.029, 0.016, 6, steel, Vector3(x, 0.161, -0.092))
	block.bevel(gold, 0.154, 0.35, 0.003, 0.096, 0.152, 0.022)
	block.box(Vector3(0.145, 0.19, 0.044), orange, Vector3(0, -0.018, -0.2))
	block.pin(0.043, 0.043, 0.235, 8, steel, Vector3(0, -0.111, -0.219), Vector3(0, 0, PI / 2))

## Graderingen tar vid innanför hörnlåsen och löper längs ritbordets rutnät.
static func _ruler(n: Parts, along: float, at: Vector3, yaw: float, width: float, step: float) -> void:
	var rail := n.group(Transform3D(Basis(Vector3.UP, yaw), at))
	var rim := S._mat(IVORY, 0.03, 0.5, 0.18)
	var ink := S._mat(Color("756148"))
	rail.box(Vector3(along, width * 0.72, width), rim, Vector3.DOWN * width * 0.36)
	# Tryck på linjalen. Bara ovansidan syns, två trianglar per streck.
	var tick := Vector2(width * 0.096, width * 0.34)
	var major := Vector2(width * 0.14, width * 0.64)
	var limit := floori((along * 0.5 - width) / step)
	for i in range(-limit, limit + 1):
		var big := i % 4 == 0
		rail.tick(major if big else tick, ink, Vector3(i * step, 0.009, width * (0.09 if big else 0.25)))

static func bench_rim(frame: Vector2i) -> Mesh:
	var parts := Parts.new()
	var centre := Vector3(frame.x * 0.5, 0.1, frame.y * 0.5)
	for side in 4:
		var len_side := frame.x if side % 2 == 0 else frame.y
		var deep := frame.y if side % 2 == 0 else frame.x
		var angle := -side * PI / 2
		var axis := Basis(Vector3.UP, angle)
		_ruler(parts, len_side + 1.81, centre + axis * Vector3(0, 0, -deep * 0.5 - 1.2), angle, 0.23, 0.25)
		_latch(parts, centre + axis * Vector3(-len_side * 0.5 - 1.09, 0, -deep * 0.5 - 1.09), angle, 1.36)
	return Models.painted(parts.batch)

## Märket ligger mellan kylaren och handtaget. På hallen följer det mittentakets lutning.
static func _plate(hall: bool) -> Transform3D:
	if hall:
		return Transform3D(Basis(Vector3.RIGHT, -atan(0.6 / 2.1)).scaled(Vector3.ONE * 1.35), Vector3(0, 4.23, 0))
	return Transform3D(Basis.IDENTITY, Vector3(-0.49, 2.374, 0.148))

static func icon(hall: bool) -> Node3D:
	return body(hall, [], Vector2i(10, 8) if hall else Vector2i(5, 4))

static func _lid(hall: bool, marked: bool) -> Mesh:
	var key := Vector2i(int(hall), int(marked))
	if _lids.has(key):
		return _lids[key]
	var n := Parts.new()
	var w := 10.0 if hall else 5.0
	var h := 8.0 if hall else 4.0
	var top := HALL_TOP if hall else BOX_TOP
	var unit := 1.46 if hall else 1.0
	for side in 4:
		var span := w if side % 2 == 0 else h
		var depth := h if side % 2 == 0 else w
		var angle := -side * PI / 2
		var axis := Basis(Vector3.UP, angle)
		var start := Vector3(0, top, -depth * 0.5 + 0.109 * unit)
		_ruler(n, span - 0.658 * unit, axis * start, angle, 0.202 * unit, 0.125 * unit)
		_latch(n, axis * Vector3(-span * 0.5 + 0.192 * unit, top, -depth * 0.5 + 0.144 * unit), angle, unit)
	if marked:
		_mount_plate(n, hall)
	_lids[key] = Models.painted(n.batch)
	return _lids[key]

static func _mount_plate(n: Parts, hall: bool) -> void:
	var plate := n.group(_plate(hall))
	var dark := S._mat(INK, 0.0, 0.55, 0.23)
	var rim := S._mat(IVORY, 0.03, 0.48, 0.32)
	var face := S._mat(Color("1d3b4e"), 0.09, 0.6, 0.14)
	plate.bevel(dark, 2.3, 1.37, 0, -0.079, 0.058, 0.155)
	plate.bevel(rim, 2.27, 1.335, 0, 0.054, 0.104, 0.14, 0.012)
	plate.bevel(face, 2.157, 1.225, 0, 0.1, 0.119, 0.113)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			plate.pin(0.032, 0.042, 0.026, 6, rim, Vector3(sx * 0.945, 0.129, sz * 0.49))

static func body(hall: bool, outputs: Array, box: Vector2i) -> Node3D:
	var model := Models.inst("hall" if hall else "container")
	# Ritbord, placeringsmodell och färdig byggnad har samma grundmått.
	model.scale = Vector3(box.x / 10.0, 1, box.y / 8.0) if hall else Vector3(box.x / 5.0, 1, box.y / 4.0)
	var products := []
	for row in outputs:
		if row.item not in products and Models.has("item_" + str(row.item)):
			products.append(row.item)
			if products.size() == 3:
				break
	var lid := S._part(model, _lid(hall, not products.is_empty()), null, Vector3.ZERO)
	lid.name = "Lid"
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in products.size():
		var item: String = products[i]
		var mesh := Models.one_surface(Models.cargo_mesh("item_" + item))
		var sample := S._part(lid, mesh, null, Vector3.ZERO)
		sample.name = "Badge_" + item
		sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Samma form som varan på bandet, i låg relief. Centrera även föremål
		# vars origo ligger vid ena änden, till exempel motorns axel.
		var rot := Basis(Vector3.RIGHT, -0.62) * Basis(Vector3.UP, -0.32)
		var bounds := Transform3D(rot, Vector3.ZERO) * mesh.get_aabb()
		var slot := 1.94 / products.size()
		# Taket sträcks med lådans mått, men märket ska behålla sina proportioner.
		var aspect := float(box.x) * 0.8 / box.y
		var scale := minf((slot - 0.075) * aspect / bounds.size.x, 1.14 / bounds.size.z)
		var ratio := Vector3(scale / aspect, 0.205 / bounds.size.y, scale)
		var centre := Vector3((i - (products.size() - 1) * 0.5) * slot, 0.196, 0)
		sample.transform = _plate(hall) * Transform3D(rot.scaled(ratio), centre - bounds.get_center() * ratio)
	return model

## Start och slut längs varje sida, medurs från nordvästra hörnet.
## Vrid hela resultatet med lådan en gång. Grupper om två inre rutor
## delar redan en yttre port, även när ritningens mått är udda.
static func wall_spans(design: Dictionary) -> Array:
	var box := Grid.box_size(design.frame)
	var used := {}
	for row in design.card.inputs + design.card.outputs:
		used[row.port] = true
	var gaps := [{}, {}, {}, {}]
	for p in Grid.box_ports(design.frame, design.ports, 0):
		if not used.has(p.id):
			continue
		var cell: int = [p.cx, p.cy, box.x - 1 - p.cx, box.y - 1 - p.cy][p.outward]
		gaps[p.outward][cell] = true
	var ranges := []
	for side in 4:
		var length := box.x if side % 2 == 0 else box.y
		var start := 0
		for i in length + 1:
			if i == length or gaps[side].has(i):
				if i > start:
					ranges.append(Vector3i(side, start, i))
				start = i + 1
	return ranges

## Samma grundplatta som på ritbordet i halv skala. De låga väggarna
## har riktiga öppningar vid lastluckorna. Ett nät per öppnad kopia.
static func tray(design: Dictionary) -> Mesh:
	var box := Grid.box_size(design.frame)
	var n := Parts.new()
	var dark := S._mat(INK)
	var paint := S._mat(ENAMEL, 0.02, 0.48, 0.21)
	var trim := S._mat(Color("c3a97a"), 0.06, 0.52, 0.27)
	var stripe := S._mat(ORANGE, 0.08)
	var bulb := S._mat(Color("ffcc78"), 1.65)
	var tile_mat := [S._mat(Color("62747b"), 0.04, 0.65, 0.14), S._mat(Color("6b7b7f"), 0.04, 0.63, 0.14)]
	n.box(Vector3(box.x, 0.14, box.y), dark, Vector3.UP * 0.07)
	n.box(Vector3(box.x - 0.14, 0.08, box.y - 0.14), paint, Vector3.UP * 0.18)
	var tile := Vector3(0.98, 0.014, 0.98)
	var bolt := Vector3(0.044, 0.012, 0.044)
	for z in box.y:
		for x in box.x:
			var middle := Vector3(x + 0.5 - box.x * 0.5, 0.222, z + 0.5 - box.y * 0.5)
			n.box(tile, tile_mat[(z + x) % 2], middle)
			for sign in [-1, 1]:
				n.box(bolt, dark, middle + Vector3(0.406 * sign, 0.009, 0.406 * sign))
	var corners := [0, 0, 0, 0]
	for span in wall_spans(design):
		var side: int = span.x
		var count := box.x if side % 2 == 0 else box.y
		var depth := box.y if side % 2 == 0 else box.x
		if span.y == 0:
			corners[side] += 1
		if span.z == count:
			corners[(side + 1) % 4] += 1
		var axis := Basis(Vector3.UP, -side * PI / 2)
		var rail := n.group(Transform3D(axis, axis * Vector3((span.y + span.z - count) * 0.5, 0, -depth * 0.5 + 0.038)))
		var width: float = span.z - span.y - 0.025
		rail.box(Vector3(width, 0.414, 0.107), paint, Vector3(0, 0.39, 0))
		rail.box(Vector3(width, 0.046, 0.124), stripe, Vector3(0, 0.29, -0.003))
		rail.box(Vector3(width, 0.22, 0.049), trim, Vector3(0, 0.428, 0.042))
		_ruler(rail, width, Vector3(0, 0.654, 0), 0.0, 0.15, 0.125)
		# Infällda arbetslampor på insidan och ventiler i den blå plåten utåt.
		var slots := maxi(1, roundi(width / 2.4))
		for j in slots:
			var x := width * ((j + 0.5) / slots - 0.5)
			rail.box(Vector3(0.46, 0.153, 0.07), dark, Vector3(x, 0.491, 0.068))
			rail.box(Vector3(0.35, 0.078, 0.042), bulb, Vector3(x, 0.498, 0.107))
			for k in 3:
				rail.box(Vector3(0.37, 0.028, 0.024), dark, Vector3(x, 0.355 + k * 0.057, -0.053))
	for side in 4:
		var cx := -1 if side == 0 or side == 3 else 1
		var cz := -1 if side < 2 else 1
		var base := Vector3(cx * (box.x * 0.5 - 0.069), 0, cz * (box.y * 0.5 - 0.069))
		# Smalt fäste även intill en port. Själva låset kräver två väggar.
		n.box(Vector3(0.134, 0.41, 0.134), trim, base + Vector3.UP * 0.393)
		if corners[side] == 2:
			_latch(n, base + Vector3.UP * 0.647, -side * PI / 2, 0.72)
	return Models.painted(n.batch)

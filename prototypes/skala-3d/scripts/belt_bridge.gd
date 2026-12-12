extends RefCounted
## Bandbron använder den öst-västliga banan över den nord-sydliga.
## Samma profil styr räcken, bandyta, last och byggpilar.
const Grid = preload("res://scripts/sim/grid.gd")
const Shapes = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const FLOOR_Y := 0.18
const DECK_Y := 0.65 # plats för ett stående tryckkärl under däcket
const THICKNESS := 0.04
const HIGH_IN := 1
const HIGH_OUT := 2
const SECTIONS := 16
static var _meshes := {}
static var _deck: BoxMesh

static func inlet(rot: int, shape: int) -> int:
	return (rot - shape + 4) % 4

static func _beside(g, e: Dictionary, d: int):
	return g.at(e.x + Grid.DX[d], e.y + Grid.DY[d])

## -1 för vanliga band, 0 för en anslutning vid marken och positiva
## värden för ramper. Med broar i båda ändar blir hela bandet upphöjt.
static func track(g, e: Dictionary, shape: int) -> int:
	var flags := 0
	var input := inlet(e.rot, shape)
	var prev = _beside(g, e, Grid.opposite(input))
	var next = _beside(g, e, e.rot)
	var from_bridge: bool = prev != null and prev.kind == "bridge"
	var to_bridge: bool = next != null and next.kind == "bridge"
	if not from_bridge and not to_bridge:
		return -1
	if from_bridge and input % 2:
		flags |= HIGH_IN
	if to_bridge and e.rot % 2:
		flags |= HIGH_OUT
	return flags

## En vara kan redan ha gjort sitt första steg samma tick som den bytte ruta.
## Fördela då rörelsen över de återstående stegen så att skarven blir sömlös.
static func early(g, e: Dictionary, dir: int) -> bool:
	var prev = _beside(g, e, Grid.opposite(dir))
	return prev != null and prev.id < e.id

static func progress(prog: int, fraction: float, steps: float, advanced: bool) -> float:
	var offset := 1.0 if advanced and steps > 1.0 else 0.0
	return clampf((prog + fraction - offset) / (steps - offset), 0.0, 1.0)

## Följ anslutande band även om spelaren har dragit linjen västerut eller söderut.
static func direction(g, e: Dictionary, axis: int) -> int:
	for d in [axis, axis + 2]:
		var source = _beside(g, e, Grid.opposite(d))
		if source != null and source.kind == "belt" and source.rot == d:
			return d
		if source != null and source.kind in ["splitter", "sorter"] and Grid.junction_output(source, d):
			return d
	for d in [axis, axis + 2]:
		var target = _beside(g, e, d)
		if target != null and target.kind == "belt" and target.rot != Grid.opposite(d):
			return d
		if target != null and target.kind in ["splitter", "sorter"] and target.rot == d:
			return d
	return axis

## När det saknas ett helt band mellan växeln och bron får den sista
## halvrutan vara ramp. Lämna utrymme för sidotrafik vid vridbordet.
static func junction_arms(g, e: Dictionary) -> int:
	var mask := 0
	for d in [1, 3]:
		if d != Grid.opposite(e.rot) and not Grid.junction_output(e, d):
			continue
		var part = _beside(g, e, d)
		if part != null and part.kind == "bridge":
			mask |= 1 << d
	return mask

static func half_pose(rising: bool, t: float) -> Transform3D:
	var h := (DECK_Y - FLOOR_Y) * (1 if rising else -1)
	var y := (FLOOR_Y if rising else DECK_Y) + h * smoothstep(0.0, 1.0, t)
	var slope := h * 12.0 * t * (1.0 - t)
	return Transform3D(Basis(Vector3.RIGHT, atan(slope)), Vector3(0, y, (0.5 - t) * 0.5))

static func half_ramp(rising: bool, mat: Material) -> Node3D:
	var key := Vector2i(2, int(rising))
	if not _meshes.has(key):
		var path: Array[Transform3D] = []
		for i in SECTIONS + 1:
			path.append(half_pose(rising, float(i) / SECTIONS))
		var edge := path.slice(7) if rising else path.slice(0, SECTIONS - 6)
		var rail := Node3D.new()
		var trim := Shapes._mat(Color("ffbd28"), 0.0, 0.4, 0.2)
		var steel := Shapes._mat(Color("60788b"), 0.0, 0.5, 0.38)
		for side in [-1, 1]:
			Shapes._part(rail, _strip(edge, side * 0.335, 0.065, 0.02, 0.1), steel, Vector3.ZERO)
			Shapes._part(rail, _strip(edge, side * 0.335, 0.04, 0.05, 0.035), trim, Vector3.ZERO)
		_meshes[key] = [Models.one_surface(Shapes.merged(rail)), _strip(path, 0.0, 0.61, 0.0, THICKNESS)]
		rail.free()
	var n := Node3D.new()
	Shapes._part(n, _meshes[key][0], null, Vector3.ZERO)
	Shapes._part(n, _meshes[key][1], mat, Vector3.ZERO)
	return n

static func bridge_model(lower: int, upper: int, mat: Material) -> Node3D:
	var n := Models.inst("bridge")
	var frame: MeshInstance3D = n.find_child("Frame", true, false)
	frame.transform = frame.transform.scaled(Vector3(1, DECK_Y / 0.58, 1))
	# Båda ytorna har nu samma lokala framåtriktning (-Z) som bandets shader.
	if _deck == null:
		_deck = Shapes._box(0.8, THICKNESS, 1.0)
	for i in 2:
		var surface: MeshInstance3D = n.find_child("Under" if i == 0 else "Surface", true, false)
		surface.mesh = _deck
		surface.position = Vector3.UP * ((FLOOR_Y if i == 0 else DECK_Y) - THICKNESS / 2.0)
		surface.rotation.y = -(lower if i == 0 else upper) * PI / 2.0
		surface.material_override = mat
	return n

## Lokalt går ett rakt band från +Z till -Z. Böjar följer en kvartscirkel
## med samma tangenter som de vanliga banden. Lutningen är noll i ändarna.
static func pose(shape: int, flags: int, t: float) -> Transform3D:
	var start := DECK_Y if flags & HIGH_IN else FLOOR_Y
	var finish := DECK_Y if flags & HIGH_OUT else FLOOR_Y
	var height := lerpf(start, finish, t * t * (3.0 - 2.0 * t))
	var slope := (finish - start) * 6.0 * t * (1.0 - t)
	var pos := Vector3(0, height, 0.5 - t)
	var yaw := 0.0
	if shape != 0:
		var a := t * PI / 2.0
		pos = Vector3(shape * 0.5 * (1.0 - sin(a)), height, 0.5 * (cos(a) - 1.0))
		yaw = shape * (PI / 2.0 - a)
		slope /= PI / 4.0
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, atan(slope)), pos)

## Extrudera en rektangulär profil längs bandet. Varje yta har egna
## normaler vid kanterna. Delarna byggs en gång per böj och höjdpar.
static func _strip(path: Array[Transform3D], x: float, width: float, top: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := PackedVector3Array()
	for tx in path:
		var middle := tx.origin + tx.basis.x * x + Vector3.UP * top
		var side := tx.basis.x * (width * 0.5)
		var down := Vector3.DOWN * depth
		var row := PackedVector3Array([middle - side, middle + side, middle + side + down, middle - side + down])
		if not prev.is_empty():
			for j in 4:
				var k := (j + 1) % 4
				st.set_normal((prev[k] - prev[j]).cross(row[j] - prev[j]).normalized())
				for pt in [prev[j], row[j], row[k], prev[j], row[k], prev[k]]:
					st.add_vertex(pt)
		prev = row
	st.index()
	return st.commit()

static func _build_meshes(shape: int, flags: int) -> Array:
	var path: Array[Transform3D] = []
	for i in SECTIONS + 1:
		path.append(pose(shape, flags, float(i) / SECTIONS))
	var frame := Node3D.new()
	var steel := Shapes._mat(Color("8a919c"), 0.0, 0.45, 0.7)
	var iron := Shapes._mat(Color("2c3949"), 0.0, 0.52, 0.36)
	var gold := Shapes._mat(Color("e0b32e"), 0.0, 0.5, 0.2)
	var cap := Shapes._mat(Color("bccdd6"), 0.0, 0.37, 0.4)
	# Samma profil och material som det raka bandet i blender/models_v4.py.
	for side in [-1, 1]:
		Shapes._part(frame, _strip(path, 0.45 * side, 0.099, 0.02, 0.17), steel, Vector3.ZERO)
		Shapes._part(frame, _strip(path, 0.47 * side, 0.03, 0.07, 0.05), gold, Vector3.ZERO)
		Shapes._part(frame, _strip(path, 0.45 * side, 0.072, -0.15, 0.03), iron, Vector3.ZERO)
	for i in [3, 8, 13]:
		var tx: Transform3D = path[i]
		var ax := tx.basis.x
		var hub := tx.origin - Vector3.UP * 0.065
		var roller := Shapes._part(frame, Shapes._cyl(0.044, 0.044, 0.84, 10), iron, hub)
		roller.basis = Basis(Quaternion(Vector3.UP, ax))
		for side in [-1, 1]:
			var bolt := Shapes._part(frame, Shapes._cyl(0.023, 0.023, 0.018, 8), cap, hub + side * ax * 0.498)
			bolt.basis = roller.basis
			if i != 8 and tx.origin.y > 0.285:
				var h := tx.origin.y - 0.12
				var post: Vector3 = tx.origin + ax * side * 0.44
				post.y = h * 0.5
				Shapes._part(frame, Shapes._box(0.08, h, 0.085), steel, post)
				Shapes._part(frame, Shapes._box(0.11, 0.055, 0.14), iron, Vector3(post.x, 0.0275, post.z))
	var fixed := Models.one_surface(Shapes.merged(frame))
	frame.free()
	return [fixed, _strip(path, 0.0, 0.8, 0.0, THICKNESS)]

static func ramp_model(shape: int, flags: int, mat: Material) -> Node3D:
	var key := Vector2i(shape, flags)
	if not _meshes.has(key):
		_meshes[key] = _build_meshes(shape, flags)
	var pair: Array = _meshes[key]
	var n := Node3D.new()
	var frame := Shapes._part(n, pair[0], null, Vector3.ZERO)
	frame.name = "Frame"
	var surface := Shapes._part(n, pair[1], mat, Vector3.ZERO)
	surface.name = "Surface"
	return n

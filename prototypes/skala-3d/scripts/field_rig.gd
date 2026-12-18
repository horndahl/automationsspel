extends Node3D
## Laboratoriet bärs av ett räcke över lasten. Provborren löper utanför
## hjulen på höger sida och sänks enbart när stödbenen är nere.
const B = preload("res://scripts/sim/balance.gd")
const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const Field = preload("res://scripts/sim/fieldwork.gd")
static var meshes := {}
var drill: Node3D
var legs: Node3D
var rack: Node3D
var height: float

static func sync(parent: Node3D, s, key, box: bool) -> void:
	if parent == null:
		return
	var mount = parent.get_node_or_null("FieldRig")
	if not Field.mounted(s, key):
		if mount != null:
			parent.remove_child(mount)
			mount.queue_free()
		return
	if mount == null:
		mount = new()
		mount.name = "FieldRig"
		mount._setup(box)
		parent.add_child(mount)
	mount._pose(s)

func _piece(key: String, build: Callable) -> MeshInstance3D:
	if not meshes.has(key):
		var parts := Node3D.new()
		build.call(parts)
		meshes[key] = Models.one_surface(S.merged(parts))
		parts.free()
	var part := MeshInstance3D.new()
	part.mesh = meshes[key]
	add_child(part)
	return part

func _setup(box: bool) -> void:
	height = 2.88 if box else 1.37
	position = Vector3(0, height, 0.96 if box else B.TRAILER_L - 0.25)
	var steel := S._mat(Color("415264"))
	var dark := S._mat(Color("182838"))
	var light := S._mat(Color("f0f3e7"))
	var orange := S._mat(Color("ff9119"))
	var glass := S._mat(Color("78ccf3"), 0.44)
	var copper := S._mat(Color("dc5b33"))
	var red := S._mat(Color("ffbd39"), 1.8)
	_piece("box" if box else "bed", func(n):
		if not box:
			for x in [-0.84, 0.84]:
				for z in [-0.83, 0.83]:
					S._part(n, S._box(0.09, 0.73, 0.09), steel, Vector3(x, -0.36, z))
		S._part(n, S._box(1.81, 0.12, 1.94), dark, Vector3(0, 0.06, 0))
		S._part(n, S._box(1.69, 0.42, 1.83), orange, Vector3(0, 0.32, 0))
		S._part(n, S._box(1.74, 0.13, 1.89), light, Vector3(0, 0.57, 0))
		S._part(n, S._box(1.51, 0.06, 0.79), steel, Vector3(0, 0.65, 0.41))
		S._part(n, S._box(1.05, 0.12, 0.64), dark, Vector3(-0.15, 0.67, -0.46))
		for i in 5:
			S._part(n, S._box(0.078, 0.04, 0.45), glass, Vector3(-0.52 + i * 0.18, 0.74, -0.46))
		for x in [-0.68, 0.68]:
			S._part(n, S._box(0.14, 0.44, 1.85), steel, Vector3(x, 0.33, 0))
		for z in [-0.57, 0.57]:
			S._part(n, S._box(1.74, 0.17, 0.45), dark, Vector3(0, 0.35, z))
			S._part(n, S._box(1.77, 0.062, 0.3), light, Vector3(0, 0.35, z))
		S._part(n, S._cyl(0.13, 0.15, 0.16, 10), dark, Vector3(0.58, 0.71, -0.58))
		S._part(n, S._cyl(0.085, 0.11, 0.17, 10), red, Vector3(0.58, 0.87, -0.58))
		S._part(n, S._box(0.53, 0.25, 0.44), steel, Vector3(1, 0.33, 0.02))
		S._part(n, S._cyl(0.23, 0.23, 0.94, 12), orange, Vector3(1.32, 0.48, 0))
		for y in [0.06, 0.26, 0.82, 0.98]:
			S._part(n, S._cyl(0.246, 0.246, 0.089, 12), dark, Vector3(1.32, y, 0))
		S._part(n, S._cyl(0.13, 0.13, 0.13, 12), light, Vector3(1.32, 1.05, 0)))
	drill = _piece("bit", func(n):
		S._part(n, S._cyl(0.092, 0.092, 1, 10), light, Vector3(0, -0.5, 0))
		for i in 5:
			S._part(n, S._cyl(0.145, 0.113, 0.07, 10), steel, Vector3(0, -0.46 - 0.11 * i, 0), Vector3(0, 0, 0.19)))
	drill.position.x = 1.32
	legs = _piece("supports", func(n):
		for x in [-1.22, 1.22]:
			S._part(n, S._box(0.55, 0.06, 0.17), steel, Vector3(x * 0.83, 0.11, 0.78))
			S._part(n, S._cyl(0.074, 0.074, 1, 8), steel, Vector3(x, -0.42, 0.78))
			S._part(n, S._cyl(0.13, 0.21, 0.1, 8), orange, Vector3(x, -0.95, 0.78)))
	rack = _piece("cores", func(n):
		for i in 5:
			var x := -0.55 + i * 0.275
			S._part(n, S._cyl(0.098, 0.098, 0.61, 10), copper, Vector3(x, 0.79, 0.41), Vector3(PI / 2, 0, 0))
			for z in [0.14, 0.68]:
				S._part(n, S._cyl(0.106, 0.106, 0.08, 10), light, Vector3(x, 0.79, z), Vector3(PI / 2, 0, 0)))

func _pose(s) -> void:
	var sampling: bool = s.fieldwork.stage == "sampling"
	var lower := 0.0
	if sampling:
		var t: float = float(s.tick_n - s.fieldwork.start) / (Field.PERIOD * Field.SAMPLES)
		lower = smoothstep(0.0, 0.12, minf(t, 1.0 - t))
		drill.rotation.y = t * TAU * 12.0
	drill.scale.y = lerpf(0.55, height + 0.06, lower)
	legs.visible = sampling
	legs.scale.y = lerpf(0.12, height, minf(1.0, lower * 2.0))
	rack.visible = s.fieldwork.samples > 0

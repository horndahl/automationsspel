extends RefCounted
## Bäraren: en lastrobot på fyra hjul, i samma familj som lärlingen. Gräddvit kropp, orange flak,
## ett huvud med skärm fram och lasten som lådor på flaket. Fram är -Z.
## Noder: Rig (gungar) → Head → Face/Ant, W0..W3 (hjulen), Crates (lasten).

const Robot = preload("res://scripts/robot.gd")
const ORANGE := Color("e2792c")
const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Shapes = preload("res://scripts/shapes.gd")
static var _deck: Mesh

## Förstärkningar och halkskydd hör till flaket. En delad yta för alla bärare.
static func _truck_deck() -> Mesh:
	if _deck != null:
		return _deck
	var details := Node3D.new()
	var steel := Shapes._mat(Color("afbece"), 0.0, 0.4, 0.36)
	var deck := Shapes._mat(Color("465362"), 0.0, 0.68, 0.21)
	var dark := Shapes._mat(Color("19212a"), 0.0, 0.72)
	var lamp := Shapes._mat(Color("fe5031"), 0.45, 0.2)
	var yellow := Shapes._mat(Color("f9bb37"))
	for i in 4:
		var x := 0.48 * (i % 2 - 0.5)
		var z := 0.22 + 0.56 * (i / 2 - 0.5)
		Shapes._part(details, Shapes._box(0.436, 0.018, 0.51), deck, Vector3(x, 0.676, z))
		for j in 4:
			Shapes._part(details, Shapes._box(0.31, 0.012, 0.03), dark, Vector3(x, 0.69, z + 0.101 * (j - 1.5)))
	for sx in [-1, 1]:
		Shapes._part(details, Shapes._box(0.083, 0.053, 1.18), steel, Vector3(0.512 * sx, 0.84, 0.23))
		for j in 3:
			Shapes._part(details, Shapes._box(0.09, 0.221, 0.068), dark, Vector3(0.511 * sx, 0.758, -0.302 + 0.53 * j))
			Shapes._part(details, Shapes._box(0.062, 0.023, 0.047), yellow, Vector3(0.511 * sx, 0.876, -0.302 + 0.53 * j))
		Shapes._part(details, Shapes._box(0.163, 0.071, 0.034), lamp, Vector3(0.39 * sx, 0.49, 0.85))
		Shapes._part(details, Shapes._box(0.09, 0.13, 0.21), dark, Vector3(0.415 * sx, 0.663, -0.638))
	Shapes._stripes(details, yellow, dark, Vector3(-0.49, 0.848, 0.821), Vector3(0.49, 0.848, 0.821), 11, 0.049, 0.08)
	_deck = Models.one_surface(Shapes.merged(details))
	details.free()
	return _deck

static func build() -> Node3D:
	var main := Robot._mat(Robot.CREAM, 0.0, 0.7)
	var acc := Robot._mat(ORANGE, 0.0, 0.55)
	var dark := Robot._mat(Color("3a3b42"), 0.0, 0.5)
	var black := Robot._mat(Color("0d0e12"), 0.0, 0.15)
	var n := Node3D.new()
	var rig := Robot._node(n, "Rig", Vector3.ZERO)
	Workshop.fit(rig, "carrier")
	# chassit och flaket
	Robot._part(rig, Robot._rbox(1.0, 0.3, 1.7, 0.1), main, Vector3(0, 0.45, 0))
	Robot._part(rig, Robot._rbox(1.04, 0.08, 1.74, 0.03), acc, Vector3(0, 0.33, 0))
	Robot._part(rig, Robot._rbox(1.08, 0.07, 1.22, 0.025), acc, Vector3(0, 0.635, 0.22)) # flaket
	for sx in [-1.0, 1.0]:
		Robot._part(rig, Robot._rbox(0.06, 0.2, 1.22, 0.02), dark, Vector3(0.51 * sx, 0.74, 0.22))
	Robot._part(rig, Robot._rbox(1.08, 0.2, 0.06, 0.02), dark, Vector3(0, 0.74, 0.83))
	Robot._part(rig, Robot._rbox(1.08, 0.3, 0.06, 0.02), dark, Vector3(0, 0.79, -0.39)) # väggen mot huvudet
	var deck := MeshInstance3D.new()
	deck.mesh = _truck_deck()
	rig.add_child(deck)
	# hjulen
	var i := 0
	for sz in [-0.55, 0.55]:
		for sx in [-1.0, 1.0]:
			var w := Robot._node(n, "W%d" % i, Vector3(0.56 * sx, 0.24, sz))
			Robot._part(w, Robot._cyl(0.24, 0.2), black, Vector3.ZERO, Vector3(0, 0, PI / 2))
			Robot._part(w, Robot._cyl(0.11, 0.22), acc, Vector3.ZERO, Vector3(0, 0, PI / 2))
			Robot._part(w, Robot._box(0.23, 0.05, 0.3), dark, Vector3.ZERO) # en eker, så att snurret syns
			Robot._combine(w, "carrier_wheel")
			i += 1
	# huvudet längst fram, med samma ansikte som lärlingen
	var head := Robot._node(rig, "Head", Vector3(0, 0.6, -0.62))
	Robot._part(head, Robot._rbox(0.7, 0.44, 0.4, 0.12), main, Vector3(0, 0.22, 0))
	Robot._part(head, Robot._rbox(0.58, 0.34, 0.04, 0.018), black, Vector3(0, 0.22, -0.19))
	var face := Robot._part(head, Robot._quad(0.5, 0.5 * Robot.FACE_H / Robot.FACE_W), Robot._decal(Robot._face("idle"), 1.5), Vector3(0, 0.22, -0.2125), Vector3(0, PI, 0))
	face.name = "Face"
	Robot._part(head, Robot._rbox(0.736, 0.093, 0.474, 0.045), acc, Vector3(0, 0.442, -0.02))
	Robot._part(head, Robot._box(0.116, 0.022, 0.415), main, Vector3(-0.141, 0.49, -0.022))
	var ant := Robot._node(head, "Ant", Vector3(0.22, 0.48, 0.05))
	Robot._part(ant, Robot._cyl(0.016, 0.3), dark, Vector3(0, 0.15, 0))
	Robot._part(ant, Robot._ball(0.06), Robot._mat(Color("ffc21f"), 0.9), Vector3(0, 0.32, 0))
	for sx in [-1.0, 1.0]:
		Robot._part(rig, Robot._ball(0.055), Robot._mat(Color("fff0c0"), 1.6), Vector3(0.36 * sx, 0.47, -0.86)) # lyktor
	Robot._node(rig, "Crates", Vector3(0, 0.67, 0.22))
	Robot._combine(ant, "carrier_antenna")
	Robot._combine(head, "carrier_head")
	Robot._combine(rig, "carrier_deck")
	return n

## Lådorna på flaket: en per bunt, höjden efter hur full bunten är. `stacks` är [[vara, antal], …].
static func set_load(n: Node3D, stacks: Array, colors: Array, stack_size: int) -> void:
	var cr: Node3D = n.get_node("Rig/Crates")
	for c in cr.get_children():
		c.queue_free()
	for i in mini(stacks.size(), 4):
		var hgt: float = 0.2 + 0.36 * float(stacks[i][1]) / stack_size
		var px: float = -0.24 + 0.48 * (i % 2)
		var pz: float = -0.28 + 0.56 * (i / 2)
		Robot._part(cr, Robot._rbox(0.42, hgt, 0.48, 0.03), Robot._mat(colors[i].darkened(0.15), 0.0, 0.8), Vector3(px, hgt / 2.0, pz))
		Robot._part(cr, Robot._box(0.393, 0.026, 0.44), Robot._mat(Color("293448")), Vector3(px, hgt, pz))
		# En synlig vara överst på varje bunt, med samma geometri som på bandet.
		var cargo := MeshInstance3D.new()
		cargo.mesh = Models.one_surface(Models.cargo_mesh("item_" + str(stacks[i][0])))
		cargo.position = Vector3(px, hgt + 0.013, pz)
		cr.add_child(cargo)

## p: speed (rutor i sekunden just nu), busy (lastar eller lossar), mood ("idle", "happy", "sad").
static func animate(n: Node3D, t: float, dt: float, p: Dictionary) -> void:
	var rig: Node3D = n.get_node("Rig")
	var speed: float = p.get("speed", 0.0)
	var busy: bool = p.get("busy", false)
	for i in 4:
		n.get_node("W%d" % i).rotate_object_local(Vector3.RIGHT, -speed * dt / 0.24)
	var roll: float = clampf(speed / 7.0, 0.0, 1.0)
	rig.position.y = 0.012 * sin(t * 17.0) * roll + (0.02 * absf(sin(t * 6.0)) if busy else 0.0)
	rig.rotation.x = lerpf(rig.rotation.x, -0.03 * roll, minf(1.0, dt * 6.0))
	var head: Node3D = rig.get_node("Head")
	head.rotation.y = 0.5 * sin(t * 2.4) if busy else lerpf(head.rotation.y, 0.0, minf(1.0, dt * 8.0)) # tittar bakåt mot lasten
	head.get_node("Ant").rotation.x = 0.2 * roll + 0.08 * sin(t * 9.0) * roll
	var mood: String = p.get("mood", "idle")
	if mood == "idle" and fposmod(t, 4.3) < 0.13:
		mood = "blink"
	var fm: StandardMaterial3D = head.get_node("Face").material_override
	var tex := Robot._face(mood)
	if fm.albedo_texture != tex:
		fm.albedo_texture = tex

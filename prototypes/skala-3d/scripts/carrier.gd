extends RefCounted
## Bäraren: en lastrobot på fyra hjul, i samma familj som lärlingen. Gräddvit kropp, orange flak,
## ett huvud med skärm fram och lasten som lådor på flaket. Fram är -Z.
## Noder: Rig (gungar) → Head → Face/Ant, W0..W3 (hjulen), Crates (lasten).

const Robot = preload("res://scripts/robot.gd")
const ORANGE := Color("e2792c")

static func build() -> Node3D:
	var main := Robot._mat(Robot.CREAM, 0.0, 0.7)
	var acc := Robot._mat(ORANGE, 0.0, 0.55)
	var dark := Robot._mat(Color("3a3b42"), 0.0, 0.5)
	var black := Robot._mat(Color("0d0e12"), 0.0, 0.15)
	var n := Node3D.new()
	var rig := Robot._node(n, "Rig", Vector3.ZERO)
	# chassit och flaket
	Robot._part(rig, Robot._rbox(1.0, 0.3, 1.7, 0.1), main, Vector3(0, 0.45, 0))
	Robot._part(rig, Robot._rbox(1.04, 0.08, 1.74, 0.03), acc, Vector3(0, 0.33, 0))
	Robot._part(rig, Robot._rbox(1.08, 0.07, 1.22, 0.025), acc, Vector3(0, 0.635, 0.22)) # flaket
	for sx in [-1.0, 1.0]:
		Robot._part(rig, Robot._rbox(0.06, 0.2, 1.22, 0.02), dark, Vector3(0.51 * sx, 0.74, 0.22))
	Robot._part(rig, Robot._rbox(1.08, 0.2, 0.06, 0.02), dark, Vector3(0, 0.74, 0.83))
	Robot._part(rig, Robot._rbox(1.08, 0.3, 0.06, 0.02), dark, Vector3(0, 0.79, -0.39)) # väggen mot huvudet
	# hjulen
	var i := 0
	for sz in [-0.55, 0.55]:
		for sx in [-1.0, 1.0]:
			var w := Robot._node(n, "W%d" % i, Vector3(0.56 * sx, 0.24, sz))
			Robot._part(w, Robot._cyl(0.24, 0.2), black, Vector3.ZERO, Vector3(0, 0, PI / 2))
			Robot._part(w, Robot._cyl(0.11, 0.22), acc, Vector3.ZERO, Vector3(0, 0, PI / 2))
			Robot._part(w, Robot._box(0.23, 0.05, 0.3), dark, Vector3.ZERO) # en eker, så att snurret syns
			i += 1
	# huvudet längst fram, med samma ansikte som lärlingen
	var head := Robot._node(rig, "Head", Vector3(0, 0.6, -0.62))
	Robot._part(head, Robot._rbox(0.7, 0.44, 0.4, 0.12), main, Vector3(0, 0.22, 0))
	Robot._part(head, Robot._rbox(0.58, 0.34, 0.04, 0.018), black, Vector3(0, 0.22, -0.19))
	var face := Robot._part(head, Robot._quad(0.5, 0.5 * Robot.FACE_H / Robot.FACE_W), Robot._decal(Robot._face("idle"), 1.5), Vector3(0, 0.22, -0.2125), Vector3(0, PI, 0))
	face.name = "Face"
	var ant := Robot._node(head, "Ant", Vector3(0.22, 0.44, 0.05))
	Robot._part(ant, Robot._cyl(0.016, 0.3), dark, Vector3(0, 0.15, 0))
	Robot._part(ant, Robot._ball(0.06), Robot._mat(Color("ffc21f"), 0.9), Vector3(0, 0.32, 0))
	for sx in [-1.0, 1.0]:
		Robot._part(rig, Robot._ball(0.055), Robot._mat(Color("fff0c0"), 1.6), Vector3(0.36 * sx, 0.47, -0.86)) # lyktor
	Robot._node(rig, "Crates", Vector3(0, 0.67, 0.22))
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
		Robot._part(cr, Robot._rbox(0.42, hgt, 0.48, 0.03), Robot._mat(colors[i], 0.0, 0.8), Vector3(px, hgt / 2.0, pz))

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

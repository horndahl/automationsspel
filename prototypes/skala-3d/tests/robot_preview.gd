extends SceneTree
## Ritar arbetslaget i olika lägen på en rad. Används när utseendet eller rörelserna ändras.
## Kör: godot --path . -s res://tests/robot_preview.gd -- --out=fil.png [--t=0.4] [--yaw=25]

const Robot = preload("res://scripts/robot.gd")
const B = preload("res://scripts/sim/balance.gd")

const POSES := [
	{"selected": true},
	{"watch": true},
	{"walk": true, "carry": true, "mood": "happy", "item": "koppar"},
	{"work": true, "job": "build", "mood": "happy"},
	{"work": true, "job": "mine", "mood": "happy"},
	{"mood": "sad"},
]

var bots := []
var frame := 0
var out := "robot_preview.png"
var t0 := 0.4

func _initialize() -> void:
	var yaw := 25.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--t="):
			t0 = float(a.substr(4))
		elif a.begins_with("--yaw="):
			yaw = float(a.substr(6))
	var world := Node3D.new()
	get_root().add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fc27a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("9fc27a")
	ground.material_override = gm
	world.add_child(ground)
	for i in POSES.size():
		var n: Node3D = Robot.build(i)
		n.position = Vector3((i - (POSES.size() - 1) / 2.0) * 1.5, 0, 0)
		n.rotation_degrees.y = 180.0 + yaw
		world.add_child(n)
		bots.append(n)
	var cam := Camera3D.new()
	cam.fov = 24
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.6, 10.5), Vector3(0, 0.8, 0))

func _process(_dt: float) -> bool:
	frame += 1
	for i in bots.size():
		var p: Dictionary = POSES[i].duplicate()
		if p.has("item"):
			p.cargo = p.item
			p.item = B.item_color(p.item)
		Robot.animate(bots[i], 0.0 if frame == 1 else t0, 1.0, p)
	if frame == 12:
		get_root().get_texture().get_image().save_png(out)
		print("bild: ", out)
		return true
	return false

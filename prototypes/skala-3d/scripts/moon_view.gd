extends TextureRect
## En liten insynsvy över verkliga maskiner, byggen och band. Ingenting
## simuleras av kameran. När sidan är dold begär den inga bildrutor.
const B = preload("res://scripts/sim/balance.gd")
const S = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const GridView = preload("res://scripts/grid_view.gd")
const Robot = preload("res://scripts/robot.gd")
const Lander = preload("res://scripts/lander.gd")
const Moon = preload("res://scripts/sim/moon.gd")
# Stjärnhimlen ligger bakom terrängen. Jorden följer samma belysning
# hela vägen ner, oavsett hur filmens bildförhållande ändras.
const SKY := """
shader_type canvas_item;
uniform float aspect_ratio = 1.5;
float hash(vec2 p) { return fract(sin(dot(p,vec2(57.13,113.07)))*4381.77); }
float noise(vec2 p) {
	vec2 i=floor(p), u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
void fragment() {
	vec2 uv=UV;
	vec2 aspect=vec2(aspect_ratio,1.);
	vec2 s=uv*aspect*47.;
	float star=hash(floor(s));
	vec2 point=fract(s)-vec2(hash(floor(s)+3.),hash(floor(s)+5.));
	vec3 c=mix(vec3(.015,.033,.077),vec3(.09,.17,.27),smoothstep(.0,.56,uv.y));
	c+=vec3(.82,.93,1.)*step(.89,star)*(1.-smoothstep(.02,.13,length(point)))*star;
	vec2 p=(uv-vec2(.784,.114))*aspect/.077;
	float d=length(p);
	c+=vec3(.05,.35,.74)*exp(-max(0.,d-1.)*5.);
	if(d<1.){
		vec3 n=vec3(p,sqrt(1.-d*d));
		vec2 q=(p+vec2(n.z*.45,-n.z*.35))*3.6;
		float h=noise(q)+.37*noise(q*3.1)+.14*noise(q*7.);
		float clouds=noise(vec2(q.x*.6,q.y*2.7)+h)+.43*noise(q*7.);
		vec3 sphere=mix(vec3(.03,.31,.72),vec3(.18,.62,.55),smoothstep(.70,.77,h));
		sphere=mix(sphere,vec3(.93,.98,1.),smoothstep(.76,1.08,clouds));
		sphere*=.15+.97*smoothstep(-.05,.48,dot(n,normalize(vec3(-.72,-.52,.38))));
		c=mix(sphere,vec3(.56,.91,1.),pow(d,10.)*.92);
	}
	COLOR=vec4(c,1.);
}
"""
var sky: ColorRect
var flight: Moon
var view: SubViewport
var cam: Camera3D
var grid: GridView
var bot: Node3D
var ship: MeshInstance3D
var pad: MeshInstance3D
var outlines := {}
var marks: Node3D
var ending := 0.0
var focus: Vector3
var center: Vector3
var extent := 0.0
var last_tick := -1
var main

func setup(owner_main) -> void:
	main = owner_main
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	sky = ColorRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SKY
	var mat := ShaderMaterial.new()
	mat.shader = shader
	sky.material = mat
	get_parent().add_child(sky)
	get_parent().move_child(sky, 0)
	sky.hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view = SubViewport.new()
	view.size = Vector2i(992, 624)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	texture = view.get_texture()
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("081422")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9ddff")
	env.ambient_light_energy = 0.65
	cam.environment = env
	for front in [true, false]:
		var light := DirectionalLight3D.new()
		view.add_child(light)
		light.rotation_degrees = Vector3(-42, -50, 0) if front else Vector3(-24, 150, 0)
		light.light_energy = 1.18 if front else 0.58
		light.light_color = Color("fff3db") if front else Color("94d9ff")
		light.shadow_enabled = front
		light.directional_shadow_max_distance = 56
	pad = MeshInstance3D.new()
	view.add_child(pad)
	ship = MeshInstance3D.new()
	ship.mesh = Lander.flight_mesh()
	view.add_child(ship)
	visibility_changed.connect(func(): last_tick = -1)

func show_flight(f: Moon) -> void:
	flight = f
	last_tick = -1
	if grid == null:
		grid = GridView.new()
		grid.small_stage = true
		grid.hide_port_names = true
	grid.setup(f.sim.world, f.sim, true)
	if not grid.is_inside_tree():
		view.add_child(grid)
	grid.sync()
	var p := f.plan
	var line: Dictionary = p.parts.front()
	var z0 := mini(line.y, -2)
	var z1 := maxi(line.y + line.h, 2) + int(p.pitch)
	center = Vector3(0.5 * (p.end.x + 1) - 2.5, 0.45, 0.5 * (z0 + z1) + 0.45)
	extent = maxf((p.end.x + 8) / 1.53, 0.79 * (z1 - z0) + 4.2)
	focus = center
	cam.size = extent
	ship.position = Vector3(-3.2, 0.0, p.pitch * 0.48)
	ship.rotation.y = -0.18
	ship.scale = Vector3.ONE * 0.78
	if bot != null:
		bot.queue_free()
		marks.queue_free()
	bot = Robot.build(int(p.pilot) - 1)
	view.add_child(bot)
	bot.position = _position()
	bot.rotation.y = -2.7
	outlines.clear()
	marks = Node3D.new()
	view.add_child(marks)
	for site in f.sim.sites:
		var frame := Node3D.new()
		marks.add_child(frame)
		frame.position = Vector3(site.x + 0.5 * site.w, 0.03, site.y + 0.5 * site.h)
		var stripe := S._mat(Color("66f5da"), 0.53)
		for side in [-1, 1]:
			S._part(frame, S._box(site.w - 0.11, 0.05, 0.069), stripe, Vector3(0, 0, (site.h - 0.15) * 0.5 * side))
			S._part(frame, S._box(0.069, 0.05, site.h - 0.11), stripe, Vector3((site.w - 0.15) * 0.5 * side, 0, 0))
			if site.t.kind == "copy":
				for edge in [-1, 1]:
					S._part(frame, S._box(0.1, 0.7, 0.1), stripe, Vector3((site.w - 0.15) * 0.5 * side, 0.34, (site.h - 0.15) * 0.5 * edge))
		outlines[site.id] = frame
	_ground(z0, z1)
	_process(0.016)

func _ground(z0: int, z1: int) -> void:
	var p := flight.plan
	var n := Node3D.new()
	var dark := S._mat(Color("152433"))
	var deck := S._mat(Color("384e64"))
	var edge := S._mat(Color("7f98ae"), 0.05)
	var width := float(p.end.x) + 1.8
	var mid: float = 0.5 * (p.end.x + 1)
	var dust := S._mat(Color("757d92"))
	var cliff := S._mat(Color("565e74"))
	# Klipporna har oindexerade trianglar. Slå ihop dem separat från
	# markens indexerade boxar och cylindrar.
	var basalt := S._mat(Color("49556e"))
	var ridge := S._mat(Color("8793a7"))
	S._part(n, S._box(64, 0.8, 41), dust, Vector3(4, -0.71, z0 + 20.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	for i in 156:
		var x := rng.randf_range(-15, mid + 19)
		var z := z0 - 0.15 if i < 50 else rng.randf_range(z0, z1 + 6)
		if i >= 50 and x > -0.8 and x < width + 0.3 and z < z1 + 0.75:
			continue
		var r := rng.randf_range(0.38, 1.18) if i < 50 else rng.randf_range(0.09, 0.44)
		S._rock(n, ridge if i % 2 else basalt, Vector3(x, -0.33, z), Vector3(r * 1.7, r, r), i + 56, Vector3.ZERO, 0, 0.37)
	for c in [Vector3(-3.2, -0.32, z1 - 1), Vector3(width + 2.2, -0.32, 1.9), Vector3(mid, -0.32, z1 + 2.6)]:
		S._part(n, S._cyl(1.48, 1.85, 0.29, 13), dust, c)
		S._part(n, S._cyl(1.22, 1.26, 0.08, 13), cliff, c + Vector3.UP * 0.13)
	S._part(n, S._cyl(2.35, 2.63, 0.34, 12), deck, Vector3(ship.position.x, -0.17, ship.position.z))
	# Framkanten bär även lärlingen som måste kunna stå söder om bygget.
	var height := float(z1 - z0) + 1.55
	S._part(n, S._box(width, 0.32, height), deck, Vector3(mid, -0.19, (z1 + z0) * 0.5 + 0.41))
	for row in [0, p.pitch]:
		var tint := S._mat(Color("62edcd" if row else "ffb453"), 0.3)
		var line: Dictionary = p.parts[0]
		var y0: int = mini(line.y, -2) + row
		var y1: int = maxi(line.y + line.h, 2) + row
		var z := (y0 + y1) * 0.5
		S._part(n, S._box(width - 0.45, 0.032, y1 - y0 + 0.24), dark, Vector3(mid, -0.017, z))
		for k in range(0, int(width)):
			S._part(n, S._box(0.94, 0.015, y1 - y0 + 0.12), deck, Vector3(k + 0.5, -0.009, z))
		for side in [-1, 1]:
			S._part(n, S._box(0.11, 0.057, y1 - y0 + 0.25), tint, Vector3(mid + side * (width - 0.24) * 0.5, 0, z))
			for j in [y0, y1]:
				S._part(n, S._box(1.62, 0.061, 0.1), tint, Vector3(mid + side * (width - 1.8) * 0.5, 0, j + 0.19 * signi(j - row)))
		for i in 6:
			S._part(n, S._box(0.17, 0.023, 0.09), edge, Vector3(mid + (i - 2.5) * 0.55, 0, y1 + 0.16))
	pad.mesh = S.merged(n)
	n.free()

func _position() -> Vector3:
	var r: Dictionary = flight.sim.robots.front()
	return Vector3(r.x, 0, r.y)

func _process(dt: float) -> void:
	if flight == null or not is_visible_in_tree():
		return
	if size.x < 4 or size.y < 4:
		return
	var ratio := size.x / size.y
	var pixels := mini(1920, roundi(size.x))
	var target := Vector2i(pixels, roundi(pixels / ratio))
	if view.size != target:
		view.size = target
		sky.material.set_shader_parameter("aspect_ratio", ratio)
		last_tick = -1
	var f := flight
	var active: bool = f.running() and not main.halted()
	var dest := _position()
	# Låt landningen, bygget och plåtleveranserna styra kameran.
	var line: Vector3 = Vector3((f.plan.end.x + 1) * 0.5, 0.1, 0.7)
	var copy := line + Vector3(0, 0, f.plan.pitch)
	var wide := maxf(extent, (f.plan.end.x + 10.4) / ratio)
	# Lärlingen bygger banden innan all plåt är klar. Håll båda linjerna
	# i bild från landningen och lämna den nedersta femtedelen åt texten.
	var part: Dictionary = f.plan.parts[0]
	var size_goal := maxf(extent, (f.plan.end.x + 3.0) / ratio)
	var aim := center + Vector3(2.5, 0, size_goal * 0.10)
	var approach := float(f.approach) / Moon.DESCENT
	ship.position.y = approach * approach * 6.0
	if approach > 0.0:
		aim = aim.lerp(ship.position + Vector3.UP * 1.7, smoothstep(0.0, 0.65, approach))
		size_goal = lerpf(size_goal, 8.5, smoothstep(0.0, 0.6, approach))
	elif f.built > 0:
		# Lärlingen stannar på plattformen intill sitt färdiga bygge.
		dest = Vector3(part.x + part.w - 0.5, 0, f.plan.pitch + part.y + part.h + 0.64)
		aim = copy.lerp(Vector3(f.plan.end.x - 0.3, 0.3, f.plan.pitch + f.plan.end.y + 0.5), 0.36)
		# Lämna nederkanten fri för undertext och de tio plåtarna.
		aim.z = maxf(aim.z, dest.z - 2.2)
		size_goal = maxf(9.4, (f.plan.end.x + 2.0) / ratio)
	elif f.plates(0) >= f.plan.cost:
		# Håll fokus på bygget när lärlingen hämtar sista bunten.
		aim = aim.lerp(copy, 0.58)
		aim.z = maxf(aim.z, f.plan.pitch + part.y + part.h - size_goal * 0.24)
		size_goal = maxf(size_goal * 0.84, (f.plan.end.x + 2.0) / ratio)
	if ending > 0:
		var frame := maxf(wide, (f.plan.end.x + 10.0) / (ratio * 0.524))
		var right := Vector3(21, 0, -4.4).normalized()
		aim = aim.lerp(center - right * frame * ratio * 0.211, ending)
		size_goal = lerpf(size_goal, frame, ending)
	if not active and last_tick == f.sim.tick_n and focus.distance_to(aim) < 0.012 and absf(cam.size - size_goal) < 0.012:
		return
	var weight := 1.0 if last_tick < 0 else 1.0 - exp(-dt * 3.25)
	focus = focus.lerp(aim, weight)
	cam.size = lerpf(cam.size, size_goal, weight)
	cam.position = focus + Vector3(4.4, 25, 21)
	cam.look_at(focus)
	if last_tick != f.sim.tick_n:
		grid.sync()
		for id in outlines:
			outlines[id].visible = f.sim.sites.any(func(q): return q.id == id)
		last_tick = f.sim.tick_n
	var frac: float = main.anim_frac if active else 0.0
	grid.animate(dt if active else 0.0, frac)
	var r: Dictionary = f.sim.robots[0]
	var move := dest - bot.position
	if f.built > 0 and move.length() <= 0.02:
		bot.rotation.y = lerp_angle(bot.rotation.y, -2.95, minf(dt * 6.0, 1.0))
	elif move.length() > 0.02:
		bot.rotation.y = lerp_angle(bot.rotation.y, atan2(-move.x, -move.z), minf(dt * 16.0, 1.0))
	bot.position = bot.position.lerp(dest, 1.0 - exp(-dt * (4 if f.built else 20))) if active else dest
	Robot.animate(bot, (f.sim.tick_n + frac) / B.TPS, dt, {"walk": move.length() > 0.04, "work": r.state == "build",
		"job": "build", "carry": int(r.carry.get("plat", 0)) > 0, "cargo": "plat", "item": B.item_color("plat")})
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

extends RefCounted
## Fordonens fasta detaljer byggs och slås ihop en gång per modell.
## Hjul, rotorer och last är separata delar som kan röra sig i världen.
const S = preload("res://scripts/shapes.gd")
const Truck = preload("res://scripts/box_truck.gd")
const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
const B = preload("res://scripts/sim/balance.gd")
const PackVan = preload("res://scripts/sim/pack_van.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
static var cache := {}
var orange := S._mat(Color("ff711b"),0,0.42,0.13)
var dark := S._mat(Color("253245"))
var ink := S._mat(Color("101923"))
var chrome := S._mat(Color("99aec2"),0,0.32,0.65)
var white := S._mat(Color("fff3dc"))
var amber := S._mat(Color("ffb01c"),0.65)
var light := S._mat(Color("fff6b0"),1.1)
var cyan := S._mat(Color("35f2fc"),0.95)
var red := S._mat(Color("ff3531"),0.8)

func _box(n,mat,w,h,d,x,y,z,rot := Vector3.ZERO) -> void:
	S._part(n,S._box(w,h,d),mat,Vector3(x,y,z),rot)

func _ball(n,mat,r,x,y,z) -> void:
	S._part(n,S._ball(r,r*2),mat,Vector3(x,y,z))

func _bar(n,mat,a: Vector3,b: Vector3,r: float) -> void:
	S._limb(n,mat,a,b,r,r,8)

func _tire(n) -> void:
	for entry in [[0.32,0.18,ink],[0.215,0.19,chrome],[0.175,0.205,dark],[0.095,0.22,chrome],[0.052,0.232,orange]]:
		S._part(n,S._cyl(entry[0],entry[0],entry[1],20),entry[2],Vector3.ZERO,Vector3(0,0,PI/2))
	for i in 16:
		var a := i*TAU/16
		_box(n,dark,0.17,0.02,0.064,0,0.318*cos(a),0.318*sin(a),Vector3(a,0,0))
		if i%2 == 0:
			_box(n,chrome,0.22,0.036,0.036,0,0.135*cos(a),0.135*sin(a))

func _driver(n: Node3D, y: float, z: float, bike: bool, cap: Material) -> void:
	var bot := Node3D.new()
	n.add_child(bot)
	bot.position = Vector3(0,y,z)
	_box(bot,dark,0.48,0.14,0.42,0,-0.05,0.05)
	_box(bot,orange,0.42,0.32,0.33,0,0.18,0.0)
	_box(bot,white,0.35,0.26,0.345,0,0.22,0.0)
	_box(bot,ink,0.21,0.16,0.04,0,0.25,-0.179)
	_box(bot,cyan,0.083,0.083,0.02,0,0.25,-0.21,Vector3(0,0,PI/4))
	# Matt hjälm med ett mörkt ansikte och två böjda ljusögon.
	S.chamfer(bot,white,0.76,0.57,-0.02,0.415,0.915,0.115,0.026)
	_box(bot,orange,0.631,0.444,0.065,0,0.665,-0.282)
	_box(bot,ink,0.59,0.39,0.055,0,0.666,-0.299)
	# Förarens skärm och reflexband syns genom panoramataket.
	S.chamfer(bot,cap,0.798,0.617,-0.032,0.869,0.986,0.097,0.045)
	S.chamfer(bot,ink,0.622,0.207,-0.28,0.855,0.895,0.048)
	_box(bot,white,0.108,0.022,0.513,-0.146,0.988,-0.038)
	_bar(bot,dark,Vector3(0,0.972,0),Vector3(0.13,1.10,0.045),0.018)
	_ball(bot,amber,0.056,0.13,1.10,0.045)
	for side in [-1.0,1.0]:
		for part in [[0.37,0.15,orange],[0.405,0.115,dark],[0.422,0.087,cyan],[0.436,0.064,dark]]:
			S._part(bot,S._cyl(part[1],part[1],0.04),part[2],Vector3(side*part[0],0.63,0),Vector3(0,0,PI/2))
		for j in 2:
			var x: float = side*0.135
			_bar(bot,amber,Vector3(x+(j-1)*0.065,0.70+j*0.062,-0.337),Vector3(x+j*0.065,0.762-j*0.062,-0.337),0.019)
		_box(bot,red,0.055,0.023,0.019,side*0.194,0.618,-0.338)
		_bar(bot,amber,Vector3(side*0.061,0.618,-0.336),Vector3(0,0.568,-0.336),0.016)
		var a := Vector3(0.255*side,0.3,0)
		var b := Vector3(0.36*side,0.14,-0.18)
		var c := Vector3(0.27*side,0.217,-0.418)
		_bar(bot,white,a,b,0.084)
		_bar(bot,white,b,c,0.073)
		_ball(bot,orange,0.105,a.x,a.y,a.z)
		_ball(bot,dark,0.08,b.x,b.y,b.z)
		_ball(bot,orange,0.084,c.x,c.y,c.z)
		_box(bot,ink,0.114,0.103,0.096,c.x,c.y+0.013,c.z-0.041)
		if bike:
			_bar(bot,dark,Vector3(0.14*side,0,0),Vector3(0.24*side,-0.06,-0.28),0.094)
			_box(bot,white,0.165,0.287,0.165,0.234*side,-0.205,-0.28)
			_box(bot,orange,0.185,0.103,0.246,0.234*side,-0.337,-0.33)
	_bar(bot,ink,Vector3(-0.385,0.21,-0.42),Vector3(0.385,0.21,-0.42),0.031)
	_bar(bot,chrome,Vector3(0,0.22,-0.42),Vector3(0,-0.14,-0.52),0.045)

func _road(n: Node3D, bike: bool, pack := false) -> void:
	var paint := S._mat(Color("238667"),0,0.42,0.13) if pack else orange
	var w := 1.14 if bike else 1.48
	var z := -0.58 if bike else 0.69
	var d := 0.97 if bike else 1.31
	var y := 0.51 if bike else 0.73
	var nose := -1.12 if bike else -1.55
	_box(n,dark,0.29 if bike else 1.15,0.18,2.02 if bike else 2.92,0,0.405,0)
	_box(n,chrome,w+0.06,0.09,d+0.04,0,y-0.07,z)
	_box(n,ink,w,0.08,d,0,y,z)
	# Fälgar och flak med lås, reflexer och en ram för paketen.
	for side in [-1.0,1.0]:
		var x: float = side*w*0.485
		_box(n,paint,0.078,0.36,d,x,y+0.18,z)
		_box(n,chrome,0.09,0.048,d+0.06,x,y+0.37,z)
		for j in [-1,1]:
			_box(n,dark,0.10,0.4,0.046,x,y+0.17,z+j*(d*0.5-0.085))
			_box(n,white,0.024,0.22,0.069,x+side*0.047,y+0.2,z+j*0.087,Vector3(0.55,0,0))
		_box(n,paint,w,0.36,0.052,0,y+0.185,z+side*d*0.5)
		_box(n,ink,0.259,0.22,0.12,side*w*0.338,y+0.165,nose)
		_box(n,light,0.19,0.146,0.132,side*w*0.338,y+0.165,nose-0.014)
		_box(n,red,0.188,0.084,0.042,side*w*0.32,y-0.077,z+d/2+0.027)
	_box(n,chrome,w+0.09,0.095,0.11,0,0.355,nose)
	if bike:
		_box(n,paint,0.43,0.19,0.62,0,0.576,0.696)
		_box(n,dark,0.41,0.108,0.455,0,0.724,0.651)
		for side in [-1,1]:
			_bar(n,chrome,Vector3(0.16*side,0.324,0.855),Vector3(0.16*side,0.58,0.43),0.032)
		_driver(n,0.79,0.653,true,paint)
	else:
		S.chamfer(n,paint,1.53,1.49,-0.77,0.51,0.963,0.088,0.032)
		_box(n,dark,1.33,0.09,1.13,0,0.974,-0.63)
		_driver(n,1.025,-0.619,false,paint)
		_box(n,white,1.51,0.96,0.078,0,1.404,-0.076)
		# Öppet panoramatak så att föraren syns även i den vanliga kameravinkeln.
		S.chamfer(n,white,1.57,0.31,-0.144,1.97,2.068,0.07)
		S.chamfer(n,paint,1.53,0.29,-0.144,2.065,2.138,0.06,0.03)
		_box(n,paint,1.51,0.074,0.112,0,2.03,-1.27)
		_box(n,ink,0.68,0.39,0.08,0,0.656,-1.511)
		for h in [0.55,0.65,0.75]:
			_box(n,chrome,0.619,0.024,0.04,0,h,-1.561)
		for k in [-1.0,1.0]:
			_bar(n,white,Vector3(k*0.69,0.91,-1.369),Vector3(k*0.675,1.989,-1.24),0.066)
			_box(n,white,0.117,0.09,1.26,k*0.672,2.022,-0.68)
			_bar(n,paint,Vector3(k*0.672,2.103,-1.275),Vector3(k*0.672,2.103,-0.13),0.058)
			_box(n,dark,0.257,0.153,0.165,k*0.493,2.113,-1.259)
			_box(n,light,0.19,0.092,0.054,k*0.493,2.113,-1.36)
			_box(n,dark,0.136,0.265,0.098,k*0.847,1.345,-1.316)
			_box(n,chrome,0.21,0.033,0.03,k*0.771,1.289,-1.31)
			_box(n,white,0.070,0.376,1.23,k*0.711,1.079,-0.706)
			_box(n,dark,0.038,0.05,0.171,k*0.754,1.148,-0.311)
			_box(n,white,0.062,0.086,0.131,k*0.732,0.65,-0.286)
			_box(n,paint,0.15,0.117,0.184,k*0.31,0.407,-1.597)
			for axle in [-0.907,0.881]:
				_box(n,dark,0.29,0.074,0.711,k*0.717,0.689,axle)
		if pack:
			# Egen takbåge, varningsljus och högre låsbara flaklämmar.
			_box(n,dark,1.52,0.11,0.19,0,2.185,-0.146)
			for k in [-1,1]:
				_box(n,amber,0.28,0.113,0.149,k*0.534,2.291,-0.146)
				_box(n,white,0.10,0.039,0.19,k*0.534,2.361,-0.146)
				_box(n,paint,0.17,0.74,1.23,k*0.742,1.065,0.704)
				_box(n,white,0.184,0.065,1.251,k*0.742,1.41,0.704)
				_box(n,ink,0.183,0.36,0.62,k*0.748,1.071,0.706)
				for j in [-1,1]:
					_box(n,amber,0.19,0.247,0.057,k*0.751,1.08,0.706+j*0.115)
			_box(n,paint,1.51,0.49,0.08,0,1.181,1.349)
			_box(n,white,1.56,0.063,0.082,0,1.408,1.35)
			_box(n,ink,0.37,0.13,0.04,0,1.268,1.403)
			_box(n,amber,0.24,0.05,0.046,0,1.269,1.413)

func _drone(n: Node3D) -> void:
	S.chamfer(n,orange,0.84,1.08,0,0.79,1.045,0.115,0.045)
	S.chamfer(n,white,0.78,1.015,0,1.04,1.161,0.115,0.06)
	_box(n,ink,0.51,0.138,0.085,0,0.95,-0.551)
	_box(n,dark,0.475,0.037,0.524,0,1.165,0.04)
	_box(n,orange,0.48,0.103,0.389,0,0.741,0)
	for i in 4:
		_box(n,cyan if i == 0 else chrome,0.356,0.024,0.049,0,1.186,-0.115+i*0.102)
	for k in [-1,1]:
		_box(n,cyan,0.111,0.071,0.07,k*0.136,0.98,-0.59)
		_bar(n,dark,Vector3(k*0.48,0.08,-0.54),Vector3(k*0.48,0.08,0.54),0.041)
		for j in [-1,1]:
			var p := Vector3(k*0.78,1.015,j*0.741)
			_bar(n,chrome,Vector3(0,0.97,0),p,0.08)
			_bar(n,dark,Vector3(k*0.48,0.08,j*0.34),Vector3(k*0.3,0.84,j*0.33),0.038)
			S._part(n,S._cyl(0.135,0.11,0.228,12),dark,p)
			S._part(n,S._cyl(0.126,0.126,0.062,12),cyan if j == -1 else red,p-Vector3.UP*0.09)
			# Ringskydden sitter på tre stag under varje rotor.
			for i in 3:
				var yaw := i*TAU/3
				_bar(n,chrome,p-Vector3.UP*0.064,p+Vector3(cos(yaw)*0.46,0.13,sin(yaw)*0.46),0.019)
			for i in 16:
				var a := i*TAU/16
				var b := (i+1)*TAU/16
				_bar(n,orange,p+Vector3(cos(a)*0.46,0.13,sin(a)*0.46),p+Vector3(cos(b)*0.46,0.13,sin(b)*0.46),0.025)

func _parcels(n: Node3D, kind: String, row: int) -> void:
	var kraft := S._mat(Color("dc9d58"))
	var tape := S._mat(Color("ffe49d"))
	var leaf := S._mat(Color("59b235"))
	var bike := kind == "moped"
	var air := kind == "air"
	var x := 0.0 if air else (-0.217 if row == 0 else 0.244)
	var z := 0.0 if air else (-0.565 if bike else 0.71)
	var y := 0.228 if air else (0.541 if bike else 0.779)
	var d := 0.7 if air else (0.76 if bike else 1.07)
	var h := 0.46 if air else (0.683 if row == 0 else 0.428)
	var w := 0.65 if air else 0.44
	_box(n,kraft,w,h,d,x,y+h/2,z)
	_box(n,tape,0.086,h+0.006,d+0.01,x,y+h/2,z)
	_box(n,white,0.14,0.109,0.02,x+0.094,y+h*0.756,z-d/2)
	_box(n,amber,w+0.012,h+0.015,0.048,x,y+h/2,z+0.145)
	if row == 1 and not air:
		_box(n,dark,0.365,0.153,0.3,x,y+h+0.068,z-0.155)
		_box(n,chrome,0.381,0.032,0.31,x,y+h+0.122,z-0.155)
		S._part(n,S._cyl(0.105,0.073,0.172),orange,Vector3(x,y+h+0.087,z+0.172))
		for k in [-1,0,1]:
			_bar(n,leaf,Vector3(x,y+h+0.155,z+0.17),Vector3(x+0.121*k,y+h+0.357-absf(k)*0.067,z+0.199),0.042)

# Plattan är alltid i samma höjd. Stöden går till just det här lagrets tak.
const PAD_Y := 2.34
const SKID_Y := 0.039
const DECK_Y := 0.105

func _dock(n: Node3D, hub: bool) -> void:
	var reach := 0.638 if hub else 0.381
	var low := (1.356 if hub else 0.641) - PAD_Y
	_box(n,dark,1.54,0.18,1.54,0,0,0)
	for k in [-1,1]:
		_box(n,cyan,1.43,0.034,0.086,0,0.113,k*0.659)
		_box(n,cyan,0.086,0.034,1.43,k*0.659,0.113,0)
		_box(n,white,0.12,0.034,0.784,k*0.281,0.1,0)
		_box(n,chrome,0.045,0.06,1.34,k*0.77,-0.01,0)
		for j in [-1,1]:
			var x: float = k * reach
			var z: float = j * reach
			_box(n,dark,0.086,-low,0.086,x,low/2.0,z)
			_box(n,chrome,0.127,0.134,0.127,x,low+0.067,z)
			_box(n,orange,0.11,0.108,0.11,x,-0.207,z)
			_box(n,amber,0.083,0.044,0.083,k*0.718,0.109,j*0.718)
			_bar(n,chrome,Vector3(x,-0.375,z),Vector3(x-0.276*k,-0.075,z),0.032)
	_box(n,white,0.51,0.034,0.119,0,0.1,0)

func mesh(key: String) -> Mesh:
	if not cache.has(key):
		var n := Node3D.new()
		match key:
			"moped","van","pack": _road(n,key == "moped", key == "pack")
			"air": _drone(n)
			"wheel": _tire(n)
			"blade":
				_box(n,ink,0.814,0.028,0.068,0,0,0)
				_ball(n,white,0.065,0,0,0)
			"dock", "dock_hub": _dock(n, key == "dock_hub")
			_: _parcels(n,key.left(-1),int(key.right(1)))
		cache[key] = Models.one_surface(S.merged(n))
		n.free()
	return cache[key]

func _add(root, key: String, pos := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh(key)
	part.position = pos
	root.add_child(part)
	return part

func preview(kind: String) -> Node3D:
	var holder := Node3D.new()
	var n: Node3D = _build(holder,{"kind":kind,"pos":Vector2.ZERO,"dir":0.0}).n
	holder.remove_child(n)
	holder.free()
	n.get_node("Tag").free()
	return n

func _build(parent, v: Dictionary) -> Dictionary:
	var n := Truck.build() if v.kind == "box" else Node3D.new()
	var entry := {"n":n,"kind":v.kind,"wheels":[],"rotors":[],"packages":[]}
	if v.kind == "box":
		entry.wheels = Truck.WHEELS.map(func(k): return n.find_child(k,true,false))
	else:
		_add(n,v.kind)
		entry.packages.append(_add(n,v.kind+"0"))
		if v.kind == "air":
			for k in [-1,1]:
				for j in [-1,1]:
					entry.rotors.append(_add(n,"blade",Vector3(k*0.78,1.152,j*0.741)))
		else:
			Workshop.fit(n, v.kind)
			entry.packages.append(_add(n,v.kind+"1"))
			var bike: bool = v.kind == "moped"
			for k in [-1,1]:
				entry.wheels.append(_add(n,"wheel",Vector3(k*(0.552 if bike else 0.753),0.32,-0.629 if bike else -0.91)))
				if not bike:
					entry.wheels.append(_add(n,"wheel",Vector3(k*0.753,0.32,0.881)))
			if bike:
				entry.wheels.append(_add(n,"wheel",Vector3(0,0.32,0.855)))
	if v.kind == "pack":
		n.scale = Vector3(0.78,0.86,0.78)
		entry.owner = v.get("owner", 0)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.position = Vector3(0,{"box":3.55,"van":2.76,"pack":2.96,"moped":2.3,"air":1.81}[v.kind],0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size = true
	tag.pixel_size = 0.00052
	tag.font_size = 26
	tag.outline_size = 12
	tag.no_depth_test = true
	n.add_child(tag)
	entry.tag = tag
	n.position = Vector3(v.pos.x,0,v.pos.y)
	n.rotation.y = v.dir
	parent.add_child(n)
	return entry

static func flight_height(v: Dictionary) -> float:
	if v.kind != "air":
		return 0.0
	var leg: PackedVector2Array = v.legs[maxi(0,v.index)].path
	var altitude := clampf(minf(v.pos.distance_to(leg[0]),v.pos.distance_to(leg[-1]))/5.0,0.0,1.0)
	return lerpf(PAD_Y + DECK_Y - SKID_Y,8.5,altitude)

var nodes := {}
var docks := {} # Lagrets id -> platta, delad även om flera drönare har samma hem

func update(main, dt: float) -> void:
	var s = main.s
	if s.couriers.is_empty() and s.pack_vans.is_empty() and nodes.is_empty() and docks.is_empty():
		return
	var active := {}
	for id in nodes.keys():
		var v = s.pack_vans.get(nodes[id].owner) if id is String else D.vehicle(s,id)
		if v == null or nodes[id].kind != v.kind:
			nodes[id].n.queue_free()
			nodes.erase(id)
	var vehicles: Array = s.couriers
	if not s.pack_vans.is_empty():
		vehicles = vehicles + s.pack_vans.values()
	for v in vehicles:
		var pack: bool = v.kind == "pack"
		var key = "pack:" + var_to_str(v.owner) if pack else v.id
		if not nodes.has(key):
			nodes[key] = _build(main,v)
			if v.kind != "air":
				main.crew_lamp(nodes[key].n, 2.81 if v.kind == "box" else (1.16 if v.kind == "moped" else 1.48))
		var en: Dictionary = nodes[key]
		var n: Node3D = en.n
		var height := flight_height(v)
		if v.kind == "air":
			var home = D.depot(s,v.home)
			if home != null:
				active[v.home] = true
				var mount: Node3D = main.world_view.nodes.get(v.home)
				if mount and (not is_instance_valid(docks.get(v.home)) or docks[v.home].get_parent() != mount):
					var pad := _add(mount,"dock_hub" if home.has("hub") else "dock",Vector3.UP*PAD_Y)
					docks[v.home] = pad
					mount.get_node("Count").no_depth_test = true
			if v.to != 0:
				for i in en.rotors.size():
					en.rotors[i].rotate_y(dt * (35.0 if i == 0 or i == 3 else -35.0))
		var goal := Vector3(v.pos.x,height,v.pos.y)
		var prev := n.position
		var fac := minf(1.0,dt*15.0)
		n.position = prev.lerp(goal,fac) if prev.distance_squared_to(goal)<16.0 else goal
		n.rotation.y = lerp_angle(n.rotation.y,v.dir,fac)
		var spin := prev.distance_to(n.position)/(Truck.RADIUS if v.kind == "box" else 0.32)
		if spin > 0.001:
			for wheel in en.wheels:
				wheel.rotate_object_local(Vector3.RIGHT,spin if wheel.name.ends_with("L") else -spin)
		var qty := 0
		for it in v.carry:
			qty += int(v.carry[it])
		for i in en.packages.size():
			en.packages[i].visible = qty > i*B.STACK
		var tag: Label3D = en.tag
		tag.visible = main.zoom < 1.3 or (main.issue_focus.has("pack") if pack else main.issue_focus.get("courier",-1) == v.id)
		if tag.visible:
			var txt := B.t("Supply van") + " · " + PackVan.state_text(v) if pack else "%s %d · %s" % [D.label(v.kind),v.id,D.state_text(v)]
			if qty:
				txt += " · %d" % qty
			if tag.text != txt:
				tag.text = txt
			tag.modulate = Color("ff946b") if v.state in ["blocked","lost","battery","full"] else Color.WHITE
	if active.size() < docks.size():
		for id in docks.keys():
			if active.has(id):
				continue
			var pad = docks[id]
			if is_instance_valid(pad):
				pad.get_parent().get_node("Count").no_depth_test = false
				pad.queue_free()
			docks.erase(id)

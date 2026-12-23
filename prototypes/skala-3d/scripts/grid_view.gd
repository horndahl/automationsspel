extends Node3D
## Ritar ett rutnät i 3D: entiteter som modeller, varor som MultiMesh, bandböjar och riktningspilar.
## Används för världen, för bänkens insida och för insyn i containrar (skalad till 0,5).

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")
const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Shapes = preload("res://scripts/shapes.gd")
const FactoryCase = preload("res://scripts/factory_case.gd")
const Bridge = preload("res://scripts/belt_bridge.gd")
const JunctionPath = preload("res://scripts/junction_path.gd")

const DX := [0, 1, 0, -1]
const DY := [-1, 0, 1, 0]

var grid: Grid
var ctx # Game (för containrarnas versioner)
var is_world := false
var _workshop := false
var hide_ports := false # insyn: luckor och förråd ritas inte
var playback := false # insynens varurörelser är en modell, inte driftdata
var show_arrows := false
var hide_recipes := false
var hide_port_names := false
var small_stage := false # fast, avgränsad spelplan i expeditionsfönstret
var game # Game, för containrarnas kort och etiketter

var nodes := {} # id -> Node3D
var shapes := {} # id -> böj (-1, 0, 1)
var built_rev := -1
var items_mm: MultiMeshInstance3D # reserv (färgade lådor) om en varumodell saknas
var item_mms := {} # vara -> MultiMeshInstance3D med varans egen modell
var fx := {} # id -> {"node": GPUParticles/CPUParticles3D, ...}
var arrows_mm: MultiMeshInstance3D
var lamp_mats := {}
var smoke := {} # id -> rök ur skorsten eller avgasrör
var belt_mats := {}
var _belt_phase := -1.0
var _passes := {} # mottagarens id (negativt för brons övre spår) -> JunctionPath
var _deliveries: Array[JunctionPath] = [] # direkt till byggnad, utan mottagande band
var _turns := {}

func setup(g, c, world := false) -> void:
	if grid != null:
		grid.junction_entered.disconnect(_arrive)
		grid.junction_exited.disconnect(_depart)
	for mark in _prototype_marks.values():
		mark.root.queue_free()
	_prototype_marks.clear()
	_passes.clear()
	_deliveries.clear()
	_turns.clear()
	grid = g
	grid.junction_entered.connect(_arrive)
	grid.junction_exited.connect(_depart)
	ctx = c
	game = c
	is_world = world
	built_rev = -1
	_c_rev = -2
	_c_ent = {}
	for id in nodes:
		nodes[id].queue_free()
	nodes.clear()
	shapes.clear()
	# Samma id i nästa fabrik kan vara en helt annan maskintyp.
	fx.clear()
	smoke.clear()
	lamp_mats.clear()
	ring_mats.clear()

func _arrive(part: Dictionary) -> void:
	var prev = grid.at(part.x - DX[part.rot], part.y - DY[part.rot])
	var high: bool = part.rot % 2 == 1 and prev != null and prev.kind == "bridge"
	_passes[part.id] = JunctionPath.new(part, grid.transport_tick(), false, high)

func junction_waiting(part: Dictionary) -> bool:
	if part.item == null:
		return false
	var path: JunctionPath = _passes.get(part.id)
	return path == null or grid.transport_tick() - path.tick >= 2

func _depart(part: Dictionary, dir: int) -> void:
	var now: int = grid.transport_tick()
	if nodes.has(part.id):
		var table: Node3D = nodes[part.id].get_node("Turntable")
		_turns[part.id] = [now, table.rotation.y, rot_y(dir - part.rot)]
	var path: JunctionPath = _passes.get(part.id)
	if path == null: # en vara som redan stod i kö när vyn öppnades
		path = JunctionPath.new(part, now, true)
	_passes.erase(part.id)
	var dest: Dictionary = grid.at(part.x + DX[dir], part.y + DY[dir])
	var high: bool = dest.kind == "bridge" and dir % 2 == 1
	path.leave(dir, Bridge.DECK_Y if high else Bridge.FLOOR_Y, now)
	match dest.kind:
		"belt", "bridge":
			_passes[-dest.id if high else dest.id] = path
		"sorter", "splitter":
			# offer() har redan anmält nästa inlopp. Fortsätt samma spår.
			path.enter(dest)
			_passes[dest.id] = path
		_:
			# Håll listan kort även när en annan vy är öppen länge.
			while not _deliveries.is_empty() and _deliveries[0].tick + Grid.belt_step < now:
				_deliveries.pop_front()
			_deliveries.append(path)

func _ready() -> void:
	# En öppen container har ett känt, litet antal möjliga laster, även
	# med två spår per bro. Reservera inte en hel värld per varuslag.
	var places: int = grid.entities.size() * 2 + 32 if small_stage else (grid.entities.size() * 2 + 8 if hide_ports and grid != null else 0)
	for mode in [0, 1, -1]:
		var m := ShaderMaterial.new()
		m.shader = Models.BELT_SHADER
		m.set_shader_parameter("mode", mode)
		belt_mats[mode] = m
	items_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Models.cargo_mesh("item")
	mm.instance_count = places if places > 0 else 3000
	mm.visible_instance_count = 0
	items_mm.multimesh = mm
	var im := StandardMaterial3D.new()
	im.vertex_color_use_as_albedo = true
	im.roughness = 0.45
	im.metallic = 0.3
	items_mm.material_override = im
	add_child(items_mm)
	for it in B.ITEMS:
		var name: String = "item_" + it
		if not Models.has(name):
			continue
		var imm := MultiMeshInstance3D.new()
		var m2 := MultiMesh.new()
		m2.transform_format = MultiMesh.TRANSFORM_3D
		m2.mesh = Models.one_surface(Models.cargo_mesh(name))
		m2.instance_count = places if places > 0 else 1500
		m2.visible_instance_count = 0
		imm.multimesh = m2
		add_child(imm)
		item_mms[it] = imm
	arrows_mm = MultiMeshInstance3D.new()
	var am := MultiMesh.new()
	am.transform_format = MultiMesh.TRANSFORM_3D
	am.use_colors = true
	am.mesh = Models.mesh_of("arrow")
	am.instance_count = places if places > 0 else 3000
	am.visible_instance_count = 0
	arrows_mm.multimesh = am
	var amat := StandardMaterial3D.new()
	amat.vertex_color_use_as_albedo = true
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.no_depth_test = false
	arrows_mm.material_override = amat
	arrows_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrows_mm)

## Borrens utkast: en ränna med en grön pil mot rutan där malmen kommer ut. Syns alltid, inte bara i byggläget.
## Läggs som barn till borrens modell, som redan är vriden efter rot.
static func drill_spout(rot: int, far := false) -> Node3D:
	var oc := Grid.machine_output_cell({"x": 0, "y": 0, "w": 2, "h": 2, "rot": rot, "far_outlet": far})
	var off := Vector3(oc.x + 0.5 - 1.0, 0, oc.y + 0.5 - 1.0) # från borrens mitt till utrutans mitt
	var local := Basis(Vector3.UP, -rot_y(rot)) * off # framåt är -Z i modellen
	var n := Node3D.new()
	n.name = "Spout"
	n.position = Vector3(local.x, 0, 0)
	# Använd samma port och kantskydd som på mottagande maskiner.
	var gate := Shapes.fitting("belt")
	gate.position = Vector3(0, 0, -1.0)
	n.add_child(gate)
	# Den mindre takpilen får en mörk botten och täcker inte motorn eller grannborren.
	var marker := Shapes.fitting("marker")
	marker.position = Vector3(-local.x * 0.18, 1.575, -0.545)
	n.add_child(marker)
	return n

static func cell_center(x: float, y: float) -> Vector3:
	return Vector3(x + 0.5, 0, y + 0.5)

static func rot_y(r: int) -> float:
	return -r * PI / 2

# ---------- synk ----------

func sync() -> void:
	if grid == null:
		return
	# Försegling byter modell även om spelaren inte bygger något i världen.
	if is_world and ctx != null and _workshop != ctx.research_open():
		_workshop = ctx.research_open()
		var wb = grid.at(B.WORKBENCH_POS.x, B.WORKBENCH_POS.y)
		if wb != null and wb.kind == "workbench" and built_rev >= 0:
			_sync_one(wb)
	if built_rev == grid.rev:
		return
	var ch = grid.changes_since(built_rev)
	var patch: bool = not _blocks.is_empty() and _c_rev == built_rev and grid.entities.size() >= 700
	built_rev = grid.rev
	if ch != null:
		# bara byggen och rivningar sedan sist: rita om det som står på och intill de rutorna.
		# Ett band kan byta böj när grannen ändras, därav en ruta extra åt varje håll.
		var idx: Dictionary = grid.index()
		var todo := {}
		for c in ch:
			var gone: int = c[5]
			if gone >= 0:
				if patch:
					_uncache(gone, c[1], c[2])
				_passes.erase(gone)
				_passes.erase(-gone)
				_turns.erase(gone)
			if gone >= 0 and nodes.has(gone):
				nodes[gone].queue_free()
				nodes.erase(gone)
				shapes.erase(gone)
			# Även den bortre bropelaren kan äga spannet som ska till eller bort.
			if c[3] == 1 and c[4] == 1:
				for d in 4:
					var far = idx.get(Vector2i(c[1] + DX[d] * 2, c[2] + DY[d] * 2))
					if far != null and far.get("vt") == "rorbro":
						todo[far.id] = far
			for y in range(c[2] - 1, c[2] + c[4] + 1):
				for x in range(c[1] - 1, c[1] + c[3] + 1):
					var e = idx.get(Vector2i(x, y), null)
					if e == null:
						continue
					todo[e.id] = e
					if e.kind == "bridge":
						# En ändring i ena änden av bron kan öppna en port i den andra.
						var step := Vector2i(x - clampi(x, c[1], c[1] + c[3] - 1), y - clampi(y, c[2], c[2] + c[4] - 1))
						if step.length_squared() == 1:
							var end = idx.get(_bridge_end(grid, Vector2i(x, y), step) + step)
							if end != null and (end.kind == "workbench" or (end.kind == "sink" and end.role == "depot")):
								todo[end.id] = end
		for id in todo:
			# En ersatt granne kan ha en annan tur i simuleringen även om
			# modell och riktning är desamma. Räkna då om överlämningen.
			if patch:
				_uncache(id, todo[id].x, todo[id].y)
			_c_ent.erase(id)
			_sync_one(todo[id])
		if patch:
			_ensure_cache(todo.values())
		return
	var alive := {}
	for e in grid.entities:
		alive[e.id] = true
	for id in _passes.keys():
		if not alive.has(absi(id)):
			_passes.erase(id)
	for id in nodes.keys():
		if not alive.has(id):
			_turns.erase(id)
			nodes[id].queue_free()
			nodes.erase(id)
			shapes.erase(id)
	for e in grid.entities:
		_sync_one(e)

func _sync_one(e: Dictionary) -> void:
	if hide_ports and e.kind in ["source", "sink"]:
		return # de yttre portarna sitter kvar på lådan
	var shape := 0
	var track := -1
	if e.kind == "belt":
		shape = grid.belt_shape(e, ctx)
		track = Bridge.track(grid, e, shape)
	elif e.kind in ["splitter", "sorter"]:
		track = Bridge.junction_arms(grid, e)
	var key := _key(e, shape)
	if track >= 0:
		key += "|r%d" % track
	elif e.kind == "bridge":
		key += "|%d:%d" % [Bridge.direction(grid, e, 0), Bridge.direction(grid, e, 1)]
	var links: Array = grid.fluid_links(e) if Grid.has_pipe_port(e) else []
	var gates := belt_gates(grid, e, ctx)
	for port in links + gates:
		key += "|%d:%s:%s" % [port.dir, port.at, port.get("fitting", port.get("span", false))]
	if nodes.has(e.id) and nodes[e.id].get_meta("key") == key:
		return
	if nodes.has(e.id):
		_turns.erase(e.id)
		nodes[e.id].queue_free()
	var n := _make(e, shape, links, track)
	mount_gates(n, e, gates)
	Models.one(n) # ett ritanrop per del i stället för ett per material: banden är tusentals
	n.set_meta("key", key)
	nodes[e.id] = n
	shapes[e.id] = shape
	add_child(n)

func _key(e: Dictionary, shape: int) -> String:
	match e.kind:
		"workbench": return "workshop" if _workshop else "workbench"
		"belt": return "belt:%d:%d" % [e.rot, shape]
		"instance": return "inst:%s:%d:%d:%d:%d" % [e.module_id, e.version, e.rot, e.w, e.h]
		"machine": return "mach:%s:%d:%s:%d" % [e.mtype, e.rot, str(e.recipe), int(e.get("far_outlet", false))]
		"drill": return "drill:%d:%d" % [e.rot, int(e.get("far_outlet", false))]
		"sorter": return "sort:%d:%s" % [e.rot, e.filter]
		"source": return "src:%s:%d:%s" % [e.role, e.rot, e.item]
		"sink": return "sink:%s:%d:%d" % [e.role, e.rot, e.get("hub", 0)]
		"vatska": return "fluid:%s:%d" % [e.vt, e.rot]
		"power": return "power:%s:%d" % [e.ptype, e.rot]
	return "%s:%d" % [e.kind, e.rot]

func _label(text: String, pos: Vector3, size := 40, px := 0.006) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.pixel_size = px
	l.font_size = size
	l.outline_size = 8
	if is_world:
		# i världen är skylten lika stor på skärmen hur långt bort kameran än är: annars går den inte att läsa
		l.fixed_size = true
		l.pixel_size = maxf(px * SIGN_PX, 0.0125 / size) # de minsta skyltarna får inte bli för små att läsa
		l.outline_size = 12
		l.outline_modulate = Color(0.04, 0.05, 0.07)
	elif not hide_ports:
		l.fixed_size = true
		l.pixel_size = 0.016 / size
		l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	return l

static func _local_contact(e: Dictionary, point: Vector2) -> Vector3:
	return Vector3(point.x - e.x - e.w * 0.5, 0, point.y - e.y - e.h * 0.5)

static func _mount(n: Node3D, kind: String, pos: Vector3, dir: int) -> void:
	var m := Shapes.fitting(kind)
	m.position = n.basis.inverse() * pos
	m.rotation.y = rot_y(dir) - n.rotation.y
	n.add_child(m)

static func mount_gates(n: Node3D, e: Dictionary, gates: Array) -> void:
	var count := 0
	var occupied := 0
	for gate in gates:
		_mount(n, gate.get("fitting", "belt"), _local_contact(e, gate.at), gate.dir)
		if not gate.get("inlet", false):
			continue
		count += 1
		if gate.dir == e.rot:
			occupied |= 1 << gate.lane
			var label := n.get_node_or_null("Lane%d" % gate.lane)
			if label != null:
				label.visible = false
	if count:
		n.set_meta("inlets", Vector2i(count, occupied))

## Antal blå ingångar och vilka främre portar som för tillfället tar emot.
## Läs av samma anslutningar som modellen, även när lagret är fullt.
static func inlets(n: Node3D) -> Vector2i:
	return n.get_meta("inlets", Vector2i.ZERO) if n != null else Vector2i.ZERO

static func _bridge_end(g, c: Vector2i, step: Vector2i) -> Vector2i:
	var next = g.at(c.x + step.x, c.y + step.y)
	while next != null and next.kind == "bridge":
		c += step
		next = g.at(c.x + step.x, c.y + step.y)
	return c

## Slussar där ett band faktiskt leder in i eller ut ur en byggnad.
static func belt_gates(g, e: Dictionary, context = null) -> Array:
	var workshop: bool = e.kind == "workbench" and context != null and context.research_open()
	var takes: bool = workshop or e.kind in ["machine", "sink"] or (e.kind == "power" and e.ptype in B.BURNERS)
	var gives: bool = e.kind == "machine" or (e.kind == "sink" and e.role == "depot")
	if e.get("ptype") == "batteribank":
		takes = true
		gives = true
	if e.kind == "vatska":
		var rc := Grid.fluid_recipe(e)
		takes = not rc.get("solid", {}).is_empty()
		gives = not rc.get("items", {}).is_empty()
	if not takes and not gives:
		return []
	var storage: bool = e.kind == "sink" and e.role == "depot"
	var gates := []
	for d in 4:
		var step := Vector2i(DX[d], DY[d])
		var start := Vector2i(e.x, e.y) + Vector2i(e.w if d == 1 else (-1 if d == 3 else 0), e.h if d == 2 else (-1 if d == 0 else 0))
		for i in range(e.w if d % 2 == 0 else e.h):
			var c := start + Vector2i(i, 0) if d % 2 == 0 else start + Vector2i(0, i)
			var o = g.at(c.x, c.y)
			if o == null:
				continue
			var junction: bool = o.kind in ["splitter", "sorter"]
			var bridge: bool = (storage or workshop) and o.kind == "bridge"
			if o.kind != "belt" and not junction and not bridge:
				continue
			var feeds: bool = gives and o.rot == d and (not junction or e.kind == "machine")
			if e.kind == "machine":
				feeds = feeds and Grid.machine_output_cell(e) == c
			elif storage:
				feeds = feeds and e.rot == d and o.kind == "belt"
			var into := Grid.opposite(d)
			var accepts: bool = Grid.junction_output(o, into) if junction else o.rot == into
			if bridge:
				var last := _bridge_end(g, c, step)
				var source = g.at(last.x + step.x, last.y + step.y)
				accepts = g._feeds(source, last, into, context)
			if not feeds and not (takes and accepts):
				continue
			var gate := {"at": Vector2(c) + Vector2(0.5, 0.5) - Vector2(step) * 0.5, "dir": d}
			if workshop:
				gate.fitting = "store_high" if bridge and d % 2 else "store_in"
			elif storage:
				gate.inlet = accepts
				gate.lane = 1 if e.has("hub") and c == Grid.hub_exit(e, 1) else 0
				if accepts:
					gate.fitting = ("hub" if e.has("hub") else "store") + ("_high" if bridge and d % 2 else "_in")
				else:
					gate.fitting = ("hub_a" if gate.lane == 0 else "hub_b") if e.has("hub") else "store_out"
			gates.append(gate)
	return gates

## Rören har sin form redan i spökbilden. En båge ritas bara en gång per par.
const TERMINALS := {
	"raffinaderi": Vector3(1.12, 1.18, 0.66), "laddare": Vector3(0.69, 0.76, 0.58),
	"pump": Vector3(-0.54, 0.78, 0.61), "extraktor": Vector3(0.67, 1.57, 0.65),
	"destillator": Vector3(-0.72, 0.40, 0.11), "fraktionator": Vector3(1.02, 1.52, -0.06),
	"tappverk": Vector3(0.39, 1.56, -0.54), "skordare": Vector3(0.68, 0.65, -0.7),
	"smaltare": Vector3(0.91, 1.01, 0), "spjalkare": Vector3(0.50, 0.99, -0.50),
	"power_biokraft": Vector3(0.56, 1.23, 0.10)
}

static func pipe_model(e: Dictionary, links: Array, preview := false) -> Node3D:
	var vt: String = e.get("vt", "power_biokraft")
	if vt == "ror":
		var mask := 0
		for link in links:
			mask |= 1 << link.dir
		return Shapes.pipe(mask)
	var n := Models.inst(vt)
	if TERMINALS.has(vt):
		_mount(n, "terminal", TERMINALS[vt], 0)
	# Maskinens elanslutning följer modellen. Rörnät och sugslang
	# sitter kvar på sina platser i världen.
	if vt != "rorbro":
		n.rotation.y = rot_y(e.rot)
	if vt == "pump":
		var intake := Game.pump_intake(e)
		if intake != Vector2.ZERO:
			var hose := Shapes.intake(intake)
			hose.rotation.y = -n.rotation.y
			n.add_child(hose)
	if vt == "ventil":
		return n
	var spans := 0
	for link in links:
		var d: int = link.dir
		if link.span:
			if preview or d in [1, 2]:
				spans |= 1 << d
				_mount(n, "span_x" if d % 2 else "span_z", Vector3.ZERO, d)
		elif e.w == 1:
			_mount(n, "arm", Vector3.ZERO, d)
		else:
			_mount(n, "tank" if vt == "tank" else "socket", _local_contact(e, link.at), d)
	if spans:
		Shapes.span_glass(n.get_node("Fluid"), spans)
	return n

# Lokala fästen på maskinens hölje. Världens bredd och höjd byter
# plats vid rotation men lampan följer samma del av maskinen.
const MACHINE_LAMPS := {
	"press": Vector3(0.26, 1.31, 0.11), "dragverk": Vector3(0.21, 0.774, 0.20),
	"ugn": Vector3(-0.25, 1.21, -0.37), "smaltverk": Vector3(-0.299, 0.71, 0.88),
	"slipverk": Vector3(0.293, 0.783, 0.083), "plantskola": Vector3(0.335, 0.95, 0.849),
	"montering": Vector3(-0.24, 1.105, 0.86), "slutmontering": Vector3(1.6, 3.151, 1.6)
}
static var _lens: SphereMesh

static func machine_lamp(kind: String, mat: Material) -> MeshInstance3D:
	if _lens == null:
		_lens = Shapes._ball(0.08, 0.16)
		_lens.radial_segments = 10
		_lens.rings = 5
	var lamp := MeshInstance3D.new()
	lamp.mesh = _lens
	lamp.material_override = mat
	lamp.position = MACHINE_LAMPS[kind]
	lamp.name = "StatusLamp"
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lamp

func _make(e: Dictionary, shape: int, links: Array, track := -1) -> Node3D:
	var n: Node3D
	var center := Vector3(e.x + e.w / 2.0, 0, e.y + e.h / 2.0)
	match e.kind:
		"belt":
			if track > 0 or shape != 0:
				n = Bridge.ramp_model(shape, maxi(track, 0), belt_mats[shape])
			else:
				n = Models.inst("belt")
				var s: MeshInstance3D = n.find_child("Surface", true, false)
				if s:
					s.material_override = belt_mats[shape]
			if track >= 0:
				n.set_meta("track", track)
			n.rotation.y = rot_y(e.rot)
		"bridge":
			n = Bridge.bridge_model(Bridge.direction(grid, e, 0), Bridge.direction(grid, e, 1), belt_mats[0])
		"splitter", "sorter":
			n = Models.inst(e.kind)
			n.rotation.y = rot_y(e.rot)
			for d in [1, 3]:
				if not (track & (1 << d)):
					continue
				var rising: bool = d != Grid.opposite(e.rot)
				var ramp := Bridge.half_ramp(rising, belt_mats[0])
				ramp.name = "Ramp%d" % d
				ramp.position = n.basis.inverse() * Vector3(DX[d] * 0.25, 0, 0)
				ramp.rotation.y = rot_y((d if rising else e.rot) - e.rot)
				n.add_child(ramp)
			if e.kind == "sorter":
				var key: String = "item_" + e.filter
				var mesh := Models.cargo_mesh(key if Models.has(key) else "item")
				var sample := Shapes._part(n, mesh, null, Vector3(0.394, 0.346, 0))
				sample.scale = Vector3.ONE * (0.17 / mesh.get_aabb().size[mesh.get_aabb().size.max_axis_index()])
				sample.name = "Filter"
		"machine":
			n = Workshop.model(e.mtype)
			n.rotation.y = rot_y(e.rot)
			var lm := StandardMaterial3D.new()
			lm.emission_enabled = true
			n.add_child(machine_lamp(e.mtype, lm))
			lamp_mats[e.id] = lm
			# skylt ovanför maskinen: vad som går in och vad som kommer ut
			var big: bool = e.mtype == "montering" or e.mtype == "smaltverk" or e.mtype == "slutmontering"
			# varning när det färdiga inte kommer ut (visas av animate)
			var warn := _label("", Vector3(0, 1.6 if big else 1.2, 0), 46)
			warn.name = "Warn"
			warn.modulate = Color("ffd75a")
			warn.no_depth_test = true
			warn.visible = false
			n.add_child(warn)
			if e.recipe == null:
				n.add_child(_label(B.t("choose recipe"), Vector3(0, 1.9, 0), 40))
			elif big or e.recipe != B.MACHINES[e.mtype].fixed:
				if Models.icons != null:
					var board := Sprite3D.new()
					board.name = "RecipeBoard"
					board.texture = Models.icons.recipe_board(e.recipe)
					board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					board.shaded = false
					board.pixel_size = 0.0062 if big else 0.0046
					if not hide_ports:
						board.fixed_size = true
						board.pixel_size = 0.00042 if big else 0.00036
					board.position = Vector3(0, 3.59 if e.mtype == "slutmontering" else (2.4 if big else 1.85), 0)
					n.add_child(board)
				else:
					n.add_child(_label(B.recipe_name(e.recipe), Vector3(0, 1.9 if big else 1.6, 0), 40 if big else 34))
			# placera modellen i fotytans mitt (modellen är byggd för rot 0)
		"source":
			n = Models.inst("matare" if e.role == "feeder" else "hatch")
			n.rotation.y = rot_y(e.rot)
			var fill: MeshInstance3D = n.find_child("Fill", true, false)
			if fill:
				var m := StandardMaterial3D.new()
				m.albedo_color = B.item_color(e.item)
				fill.material_override = m
			var l := _label("", Vector3(0, 1.29 if e.role == "feeder" else 0.7, 0), 36)
			if e.role == "hatch" and not is_world and not hide_ports:
				l.position = Vector3(0, 1.06, 0.71)
				l.no_depth_test = true # locket får inte skära av antalet när bordet vrids
			l.name = "Count"
			n.add_child(l)
			if not is_world and not hide_ports and e.role != "hatch" and Models.icons != null:
				# När hallen är utzoomad ryms en varuikon på varje lucka.
				var chip := Sprite3D.new()
				chip.name = "Product"
				chip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				chip.texture = Models.icons.item_icon(e.item)
				chip.fixed_size = true
				chip.pixel_size = 0.00017
				chip.position = Vector3(0, 0.85, 0)
				chip.no_depth_test = true
				chip.visible = false
				n.add_child(chip)
		"sink":
			if is_world and e.role != "depot":
				n = Workshop.model("dock")
				n.add_child(_label(B.t("Loading dock · Norrsken Rymdteknik"), Vector3(0.2, 3.42, 0), 44))
			else:
				n = Models.inst("central" if e.has("hub") else "store")
				n.rotation.y = rot_y(e.rot) if e.role == "depot" else 0.0
				var sl := _label(B.t("Storage") if e.role == "depot" else (B.t("Stores") if e.role == "store" else B.t("Test")), Vector3(0, 1.0, 0), 36)
				if e.role == "store" and not is_world and not hide_ports:
					sl.position += Vector3(DX[e.rot], 0, DY[e.rot]) * 0.68
					sl.no_depth_test = true
				sl.name = "Count"
				n.add_child(sl)
				if e.has("hub"):
					sl.position.y = 1.75
					var fill := Shapes._part(n, Shapes._box(1.70, 0.026, 0.088), Shapes._mat(Color("31ebb9"), 0.35), Vector3(0, 1.458, -0.77))
					fill.name = "Level"
					for lane in 2:
						var mark := _label("AB"[lane], Vector3(lane - 0.5, 1.04, -0.98), 29)
						mark.name = "Lane%d" % lane
						mark.fixed_size = false
						mark.pixel_size = 0.007
						mark.visibility_range_end = 24.0
						n.add_child(mark)
		"drill":
			n = Workshop.model("drill")
			n.rotation.y = rot_y(e.rot)
			n.add_child(drill_spout(e.rot, e.get("far_outlet", false)))
			if is_world:
				# på håll syns inte om borren går: då lyser en list runt foten, som runt containerns tak
				var dring := MeshInstance3D.new()
				dring.mesh = _ring_mesh(e.w - 0.3, e.h - 0.3, 0.17)
				dring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# listen sitter runt borrens överkant: vid marken skyms den av borren själv
				var top := 1.2
				var body := Models.find_mesh(n)
				if body != null:
					top = (body.transform * body.get_aabb()).end.y
				dring.position = Vector3(0, top - 0.05, 0)
				dring.name = "Ring"
				dring.visible = false
				n.add_child(dring)
		"power":
			n = pipe_model(e, links) if e.ptype == "biokraft" else Models.inst("power_" + e.ptype)
			if e.ptype == "batteribank":
				_mount(n, "terminal", TERMINALS.laddare, 0)
			n.rotation.y = rot_y(e.rot)
		"odling":
			n = Models.inst("odling")
			n.rotation.y = rot_y(e.rot)
			for i in B.BED_PLOTS:
				var tr: Node3D = Models.inst("savtrad")
				tr.name = "Tree%d" % i
				tr.position = Vector3(-0.7 if i % 2 == 0 else 0.7, 0.2, -0.7 if i < 2 else 0.7)
				tr.rotation.y = i * 1.7
				tr.visible = false
				n.add_child(tr)
			var soil: MeshInstance3D = n.get_node_or_null("Soil")
			if soil:
				soil.material_override = soil.material_override.duplicate()
		"vatska":
			n = pipe_model(e, links)
			var fln: MeshInstance3D = n.get_node_or_null("Fluid")
			if fln:
				var fm := StandardMaterial3D.new()
				fm.emission_enabled = true
				fm.emission_energy_multiplier = 0.16
				fm.roughness = 0.32
				fln.material_override = fm
		"rela":
			n = Models.inst("rela")
			n.rotation.y = rot_y(e.rot)
			var rlamp: MeshInstance3D = n.find_child("Lamp", true, false)
			if rlamp:
				var rm := StandardMaterial3D.new()
				rm.emission_enabled = true
				rm.emission_energy_multiplier = 3.2
				lamp_mats[e.id] = rm
				rlamp.material_override = rm
		"workbench":
			if _workshop:
				n = Node3D.new()
				n.add_child(Shapes.fitting("workshop"))
				Workshop.fit(n, "workshop")
				var lug := Shapes.fitting("terminal")
				lug.position = GARAGE_LUG
				n.add_child(lug)
			else:
				n = Workshop.model("workbench")
				n.add_child(Shapes.fitting("bench_tools"))
				n.add_child(_label(B.t("Workbench (E)"), Vector3(0, 2.68, -0.55), 40))
		"instance":
			n = _make_container(e)
		_:
			n = Node3D.new()
	_add_fx(e, n)
	n.position = center
	return n

# Cacha en enda mjuk profil för ånga, rök och damm. Gnistor förblir skarpa.
static var _plume: GradientTexture2D

static func plume() -> GradientTexture2D:
	if _plume == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.32, 0.73, 1.0])
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.83), Color(1, 1, 1, 0.23), Color(1, 1, 1, 0)])
		_plume = GradientTexture2D.new()
		_plume.width = 32
		_plume.height = 32
		_plume.gradient = ramp
		_plume.fill = GradientTexture2D.FILL_RADIAL
		_plume.fill_from = Vector2(0.5, 0.5)
		_plume.fill_to = Vector2(1.0, 0.5)
	return _plume

func _particles(col: Color, amount: int, life: float, vel: Vector2, grav: float, size: float, spread := 40.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3(0, 1, 0)
	p.spread = spread
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, grav, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if col.a < 1.0:
		m.albedo_texture = plume()
		q.size *= 1.45
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, sqrt(col.a)))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _add_fx(e: Dictionary, n: Node3D) -> void:
	match e.kind:
		"drill":
			var p := _particles(Color(0.55, 0.5, 0.42, 0.6), 10, 1.2, Vector2(0.3, 0.9), 0.2, 2.5, 70)
			p.position = Vector3(0, 0.15, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.5
			n.add_child(p)
			fx[e.id] = p
			var ex := _particles(Color(0.35, 0.35, 0.38, 0.45), 8, 1.6, Vector2(0.5, 0.9), 0.3, 2.2, 14)
			ex.position = Vector3(-0.5, 2.25, 0.5)
			n.add_child(ex)
			smoke[e.id] = ex
		"machine":
			if e.mtype == "montering":
				var p := _particles(Color(1.0, 0.8, 0.35, 1.0), 12, 0.35, Vector2(1.5, 3.0), -9.0, 0.5, 80)
				p.position = Vector3(0.15, 0.75, 0)
				n.add_child(p)
				fx[e.id] = p
			elif e.mtype == "ugn" or e.mtype == "smaltverk":
				var l := OmniLight3D.new()
				l.light_color = Color("ff8a3a")
				l.omni_range = 2.2
				l.light_energy = 0.0
				l.position = Vector3(0, 0.7, -1.0)
				n.add_child(l)
				fx[e.id] = l
				var sm := _particles(Color(0.8, 0.8, 0.84, 0.5), 16, 2.6, Vector2(0.5, 0.9), 0.3, 3.4, 12)
				sm.position = Vector3(0.2, 2.0, 0.62) if e.mtype == "ugn" else Vector3(-0.66, 2.15, 0.7)
				n.add_child(sm)
				smoke[e.id] = sm
			elif e.mtype == "press":
				var p := _particles(Color(0.85, 0.85, 0.9, 0.5), 6, 0.5, Vector2(0.5, 1.2), -2.0, 1.0, 90)
				p.position = Vector3(0, 0.45, 0)
				n.add_child(p)
				fx[e.id] = p
		"power":
			if e.ptype == "kolkraft":
				var sm := _particles(Color(0.3, 0.3, 0.32, 0.6), 18, 3.0, Vector2(0.6, 1.1), 0.35, 4.0, 12)
				sm.position = Vector3(-0.55, 3.85, -0.5)
				n.add_child(sm)
				smoke[e.id] = sm
				var l := OmniLight3D.new()
				l.light_color = Color("ff8a3a")
				l.omni_range = 2.4
				l.light_energy = 0.0
				l.position = Vector3(-0.35, 0.5, 0.75)
				n.add_child(l)
				fx[e.id] = l
			elif e.ptype == "vedpanna":
				var sm := _particles(Color(0.78, 0.78, 0.8, 0.5), 12, 2.6, Vector2(0.4, 0.8), 0.3, 3.0, 12)
				sm.position = Vector3(-0.3, 2.75, -0.3)
				n.add_child(sm)
				smoke[e.id] = sm
				var l := OmniLight3D.new()
				l.light_color = Color("ff9a3a")
				l.omni_range = 2.6
				l.light_energy = 0.0
				l.position = Vector3(-0.1, 0.45, 0.85)
				n.add_child(l)
				fx[e.id] = l
		"instance":
			var p := _particles(Color(0.89, 0.93, 1.0, 0.36), 10, 2.5, Vector2(0.5, 0.85), 0.28, 4.6, 17)
			var v = ctx.get_version(e.module_id, e.version)
			var box: Vector2i = Grid.box_size(v.frame) if v != null else Vector2i(5, 4)
			var hall: bool = v != null and int(v.get("level", 1)) >= 2
			p.position = Vector3(box.x * 0.24, 4.88 if hall else 2.84, box.y * (0.125 if hall else 0.12))
			n.get_node("Inner").add_child(p)
			fx[e.id] = p

func _update_fx(e: Dictionary) -> void:
	var sm = smoke.get(e.id)
	if sm != null and is_instance_valid(sm):
		sm.emitting = moving and ((e.util > 0.3) if e.kind == "drill" else (e.get("lit", false) if e.kind == "power" else e.get("status", "") == "work"))
	var f = fx.get(e.id)
	if f == null or not is_instance_valid(f):
		return
	match e.kind:
		"drill":
			f.emitting = e.util > 0.3
		"power":
			f.light_energy = (1.8 + 0.5 * sin(Time.get_ticks_msec() / 70.0)) if e.get("lit", false) else 0.0
		"machine":
			var working: bool = moving and e.status == "work"
			if f is OmniLight3D:
				f.light_energy = (1.6 + 0.5 * sin(Time.get_ticks_msec() / 70.0)) if working else 0.0
			else:
				f.emitting = working
		"instance":
			f.emitting = moving and e.flow.status == "work" and not grid.meters.has(e.id)

const SIGN_PX := 0.06 # skyltar i världen: storlek på skärmen i förhållande till förr
const RING_OUT := 0.10 # så långt sticker listen ut utanför väggarna
const FAR_ZOOM := 1.9 # från den zoomen räknas bilden som utzoomad
const COUNT_FRAMES := 5 # fördela stora samtidiga ändringar av lagerskyltar
var far_view := false # sätts av main: kameran är långt bort

const GARAGE_LUG := Vector3(2.16, 2.33, -1.72)
const RING_W := 0.18 # listens bredd
static var _roof_rings := {} # samma takmått delar geometri, färgen är per kopia
var ring_mats := {} # id -> listens material

var _drill_mats := {} # läge -> material som alla borrar i det läget delar

## En tömd borr går inte att starta med mer el.
static func drill_status(e: Dictionary) -> String:
	if e.get("empty", false):
		return "empty"
	if e.get("pw", 1.0) <= 0.0:
		return "noel"
	if int(e.out) >= 2:
		return "block"
	return "work"

func _drill_mat(st: String) -> StandardMaterial3D:
	if not _drill_mats.has(st):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = lamp_color(st, false, 0.0)
		_drill_mats[st] = m
	return _drill_mats[st]

## En ram av fyra lister runt en yta på w × h rutor, som ett enda nät.
static func _ring_mesh(w: float, h: float, rw := RING_W) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ow := w + RING_OUT
	var oh := h + RING_OUT
	for side in 4:
		var bm := BoxMesh.new()
		var along := side < 2
		bm.size = Vector3(ow, 0.14, rw) if along else Vector3(rw, 0.14, oh - 2.0 * rw)
		var pos := Vector3(0, 0, (oh - rw) / 2.0 * (1.0 if side == 0 else -1.0)) if along else Vector3((ow - rw) / 2.0 * (1.0 if side == 2 else -1.0), 0, 0)
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY, pos))
	return st.commit()

## Lampans färg för en container. Utan el blinkar den gult: mörkgrått syns inte på håll.
static func lamp_color(st: String, flash: bool, now: float) -> Color:
	if flash:
		return Color("8fd8ff")
	if st == "noel":
		return Color("ffe14a") if fmod(now, 1.0) < 0.5 else Color("3a3d44")
	return _status_color(st)

func _make_container(e: Dictionary) -> Node3D:
	var root := Node3D.new()
	var v = ctx.get_version(e.module_id, e.version)
	var box: Vector2i = Grid.box_size(v.frame) if v != null else Vector2i(5, 4)
	var hall: bool = v != null and int(v.get("level", 1)) >= 2
	var body := FactoryCase.body(hall, v.card.outputs if v != null else [], box)
	body.name = "Body"
	# Låt skalan ärvas av hela aggregatet. Då träffar axlarna rätt
	# även på långsmala, roterade kopior. Dela näten mellan byggnaderna.
	if is_world:
		var cooler := Shapes.fitting("hall_cooler" if hall else "box_cooler")
		cooler.name = "Cooling"
		cooler.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(cooler)
		for axis in (Shapes.HALL_FANS if hall else Shapes.BOX_FANS):
			var fan := Shapes.fitting("fan")
			fan.position = axis
			fan.scale = Vector3.ONE * (2.0 if hall else 1.0)
			fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cooler.add_child(fan)
	var inner := Node3D.new()
	inner.name = "Inner"
	inner.rotation.y = rot_y(e.rot)
	inner.add_child(body)
	root.add_child(inner)
	var lamp: MeshInstance3D = body.find_child("Lamp", true, false)
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.84
	m.roughness = 0.7
	lamp_mats[e.id] = m
	if lamp:
		lamp.material_override = m
	# på håll är lampan för liten för att synas: då lyser en list runt takkanten i samma färg
	var ring := MeshInstance3D.new()
	var ring_key := Vector3i(box.x, box.y, int(hall))
	if not _roof_rings.has(ring_key):
		_roof_rings[ring_key] = _ring_mesh(box.x, box.y, 0.27 if hall else 0.21)
	ring.mesh = _roof_rings[ring_key]
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # ren färg: med ljus och glöd blir rött till blekrosa
	ring_mats[e.id] = rmat
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = FactoryCase.HALL_TOP if hall else FactoryCase.BOX_TOP
	ring.name = "Ring"
	ring.visible = far_view
	inner.add_child(ring)
	var mdef = ctx.get_module(e.module_id)
	var lbl := _label("%s v%d" % [B.tname(mdef.name) if mdef else "?", e.version], Vector3(0, 5.86 if hall else 3.92, 0), 64 if hall else 44)
	lbl.name = "Label"
	root.add_child(lbl)
	# portmarkeringar i världskoordinater relativt containerns mitt
	if v != null:
		for p in Grid.box_ports(v.frame, v.ports, e.rot):
			var used := false
			var item = p.item
			for f in (v.card.inputs if p.dir == "in" else v.card.outputs):
				if f.port == p.id:
					used = true
					item = f.item
			if not used:
				continue
			var c := Vector3(p.cx + 0.5 - e.w / 2.0, 0, p.cy + 0.5 - e.h / 2.0)
			var out := Vector3(DX[p.outward], 0, DY[p.outward])
			var gate := Shapes.cargo_gate(item, p.dir == "out")
			gate.position = c + out * 0.5
			gate.rotation.y = rot_y(p.outward)
			root.add_child(gate)
			var pl: Node3D
			if is_world and Models.icons != null:
				# En hög hall skymmer lätt portarna på andra sidan. Håll skylten inom bandets bredd.
				var chip := Sprite3D.new()
				chip.texture = Models.icons.port_board(item, p.dir)
				chip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				chip.no_depth_test = true
				chip.pixel_size = 0.75 / chip.texture.get_width()
				chip.position = c + out * 0.65 + Vector3.UP * 1.52
				pl = chip
			else:
				pl = _label("%s %s" % [B.item_name(item), B.t(p.dir)], c + out * 1.1 + Vector3(0, 0.9, 0), 32, 0.005)
			pl.add_to_group("near_sign") # portskyltarna visas bara på nära håll
			pl.visible = not far_view
			root.add_child(pl)
	return root

# ---------- animering ----------

# ---------- det som räknas ut en gång per ändring av rutnätet ----------
# Förr gick varje bild igenom alla entiteter och letade upp sina delar i modellerna. Med ett par tusen band
# tog det mer tid än hela simuleringen. Nu byggs tre listor när rutnätet ändras, och bilden går bara igenom dem.

var view_rect := Rect2() # rutorna som syns just nu (sätts av main för världen). Tom = rita alla varor.
var _c_rev := -2
var _c_grid = null
var _anim: Array = [] # [entitet, nod, delar, markyta, har effekter] för det som rör sig eller lyser
const BRIDGE_TRACK := 2 # anslutning på övre eller undre nivån, skilt från rakt (0) och böjar (±1)
var _belts: Array = [] # [entitet, form, x, y, geometri …, slutläge, går till kaj, tog steg vid överlämningen]
var _others: Array = [] # broar, delare och sorterare
var _c_ent := {} # id -> [nod, bandpost, är bro/delare/sorterare, animeringspost]

## Dela stora fabriker i 8 × 8 rutor. Vid en kamerarörelse återanvänds
## listorna tills en ny grupp av rutor kommer in i bild.
var _blocks := {}
var _visible_blocks := Rect2i()
var _near_block := Vector2i()
var _visible_belts := []
var _visible_parts := []
var _visible_anim := []

## Ett nytt bygge ändrar formen även på intilliggande band och broar.
## Ta bort just dessa poster ur sina block innan de räknas om.
func _uncache(id: int, x: int, y: int) -> void:
	_c_ent.erase(id)
	var key := Vector2i(x >> 3, y >> 3)
	var block = _blocks.get(key)
	if block == null:
		return
	for kind in 3:
		var records: Array = block[kind]
		for i in records.size():
			var e: Dictionary = records[i] if kind == 1 else records[i][0]
			if e.id == id:
				records.remove_at(i)
				break
	if block[0].is_empty() and block[1].is_empty() and block[2].is_empty():
		_blocks.erase(key)

func _visible_records() -> void:
	if _blocks.is_empty():
		_visible_belts = _belts
		_visible_parts = _others
		_visible_anim = _anim
		_visible_blocks = Rect2i()
		return
	if not view_rect.has_area():
		_visible_belts = []
		_visible_parts = []
		_visible_anim = []
		_visible_blocks = Rect2i()
		for block in _blocks.values():
			_visible_belts.append_array(block[0])
			_visible_parts.append_array(block[1])
			_visible_anim.append_array(block[2])
		return
	var box := view_rect.grow(4.0)
	var first := Vector2i(floori(box.position.x - 12) >> 3, floori(box.position.y - 12) >> 3)
	var last := Vector2i(ceili(box.end.x) >> 3, ceili(box.end.y) >> 3)
	var rect := Rect2i(first, last - first + Vector2i.ONE)
	var near := Vector2i(floori(box.position.x) >> 3, floori(box.position.y) >> 3)
	if rect == _visible_blocks and near == _near_block:
		return
	_near_block = near
	_visible_blocks = rect
	_visible_belts = []
	_visible_parts = []
	_visible_anim = []
	# Tolv rutor extra behövs bara för hallar som sträcker sig in i bilden.
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var data = _blocks.get(Vector2i(x, y))
			if data != null:
				if x >= near.x and y >= near.y:
					_visible_belts.append_array(data[0])
					_visible_parts.append_array(data[1])
				_visible_anim.append_array(data[2])

func _ensure_cache(changed = null) -> void:
	if _c_rev == built_rev and is_same(_c_grid, grid):
		return
	_c_rev = built_rev
	_c_grid = grid
	_visible_blocks = Rect2i()
	_arrows_key = ""
	var old := {}
	if changed == null:
		changed = grid.entities
		old = _c_ent
		_c_ent = {}
		_blocks = {}
		_anim = []
		_belts = []
		_others = []
	var lists := [_belts, _others, _anim]
	var large: bool = is_world and grid.entities.size() >= 700
	for e in changed:
		if large:
			var key := Vector2i(int(e.x) >> 3, int(e.y) >> 3)
			if not _blocks.has(key):
				_blocks[key] = [[], [], []]
			lists = _blocks[key]
		var node = nodes.get(e.id)
		var was = old.get(e.id, null)
		if was != null and is_same(was[0], node):
			# noden står kvar sedan sist, så det som räknades ut för den gäller fortfarande
			_c_ent[e.id] = was
			if was[1] != null:
				lists[0].append(was[1])
			if was[2]:
				lists[1].append(e)
			if was[3] != null:
				lists[2].append(was[3])
			continue
		var rec := [node, null, false, null]
		_c_ent[e.id] = rec
		match e.kind:
			"belt":
				var r: int = e.rot
				var shape: int = shapes.get(e.id, 0)
				var c := cell_center(e.x, e.y) + Vector3(0, Bridge.FLOOR_Y, 0)
				var dout := Vector3(DX[r], 0, DY[r])
				var track: int = node.get_meta("track", -1) if node != null else -1
				if track >= 0:
					rec[1] = [e, BRIDGE_TRACK, int(e.x), int(e.y), node.transform, shape, track]
				elif shape == 0:
					rec[1] = [e, 0, int(e.x), int(e.y), c, dout, Basis(Vector3.UP, rot_y(r))]
				else:
					var din: int = (r + 3) % 4 if shape == 1 else (r + 1) % 4
					var dinv := Vector3(DX[din], 0, DY[din])
					rec[1] = [e, shape, int(e.x), int(e.y), c - dinv * 0.5 + dout * 0.5, dout, dinv, rot_y(din), rot_y(r)]
				# Även böjar och ramper slutar mitt på kanten, vågrätt i
				# utgående riktning. Kön kan då använda samma läge varje bild.
				var end_pos := c + dout * 0.5
				if track >= 0 and track & Bridge.HIGH_OUT:
					end_pos.y = Bridge.DECK_Y
				rec[1].append(Transform3D(Basis(Vector3.UP, rot_y(r)), end_pos))
				rec[1].append(_to_dock(e, r))
				rec[1].append(Bridge.early(grid, e, Bridge.inlet(r, shape)))
				lists[0].append(rec[1])
			"bridge", "splitter", "sorter":
				rec[2] = true
				if e.kind == "bridge":
					var early := 0
					for d in 4:
						if Bridge.early(grid, e, d):
							early |= 1 << d
					rec.append(early)
				else:
					rec.append(node.get_node("Turntable"))
					rec.append(node.get_node("Stop"))
				lists[1].append(e)
		var n: Node3D = node
		if n == null:
			continue
		var p := {}
		match e.kind:
			"drill":
				p["head"] = n.find_child("Head", true, false)
				p["ring"] = n.get_node_or_null("Ring")
			"power":
				if e.ptype == "vind":
					p["rotor"] = n.find_child("Rotor", true, false)
				elif e.ptype in B.BURNERS or e.ptype in ["biokraft", "batteribank"]:
					p["glow"] = n.find_child("Glow", true, false)
			"odling":
				p["trees"] = []
				for i in B.BED_PLOTS:
					p["trees"].append(n.get_node("Tree%d" % i))
				var sn: MeshInstance3D = n.get_node_or_null("Soil")
				p["soil"] = sn.material_override if sn else null
			"vatska":
				p["fluid"] = n.get_node_or_null("Fluid")
				p["spin"] = n.get_node_or_null("Spin")
				p["pipe"] = e.vt == "ror" or e.vt == "rorbro"
				if e.vt == "laddare":
					p["glow"] = n.get_node_or_null("Glow")
			"rela":
				p["dish"] = n.find_child("Dish", true, false)
			"machine":
				p["spin"] = n.find_child("Spin", true, false)
				p["warn"] = n.get_node_or_null("Warn")
				p["recipe_board"] = n.get_node_or_null("RecipeBoard")
				if e.mtype == "smaltverk" or e.mtype == "ugn":
					p["glow"] = n.find_child("Glow", true, false)
				if e.mtype == "press":
					p["ram"] = n.find_child("Ram", true, false)
			"sink":
				if e.role == "depot":
					p["count"] = n.get_node_or_null("Count")
					if e.has("hub"):
						p["level"] = n.get_node("Level")
						p["slots"] = -1
					if n.has_node("Terminal"):
						p["item"] = "reset"
			"source":
				p["fill"] = n.find_child("Fill", true, false)
				p["count"] = n.get_node_or_null("Count")
				p["chip"] = n.get_node_or_null("Product")
			"instance":
				p["label"] = n.get_node_or_null("Label")
				p["inner"] = n.get_node_or_null("Inner")
				p["ring"] = n.get_node_or_null("Inner/Ring")
				p["cooling"] = n.get_node_or_null("Inner/Body/Cooling")
				if p.cooling:
					p["fans"] = p.cooling.get_children()
				p["near"] = n.get_children().filter(func(c): return c.is_in_group("near_sign"))
		var effects := smoke.has(e.id) or fx.has(e.id)
		if p.is_empty() and not effects:
			continue # band, elstolpar och andra delar utan animation
		rec[3] = [e, n, p, Rect2(e.x, e.y, e.get("w", 1), e.get("h", 1)), effects]
		lists[2].append(rec[3])

## Varningssymbolerna ritas i ett gemensamt 2D-lager ovanför fabriken.
var alert_mode := "symbol"
const ALERT_MODES := ["symbol", "text", "av"]

func set_alert_mode(m: String) -> void:
	alert_mode = m if m in ALERT_MODES else "symbol"

static func alert_label(mode: String, what: String) -> String:
	return what.left(1).to_upper() + what.substr(1) if mode == "text" else ""

static func trouble_color(kind: String) -> Color:
	return Color("ffb347") if kind == "starve" else Color("ff5a4a")

var moving := true

## Fästram och signallampor runt varuprovet på taket. Samma geometri
## delas mellan alla terminaler för en vara, även efter filterbyte.
static var _terminals := {}

static func terminal_mesh(item: String) -> Mesh:
	if _terminals.has(item):
		return _terminals[item]
	var top := FactoryCase.Parts.new()
	var dark := Shapes._mat(Color("14212c"))
	var brushed := Shapes._mat(Color("95afc0"), 0.0, 0.43, 0.34)
	var tint := Shapes._mat(B.item_color(item), 0.3)
	var white := Shapes._mat(Color("eefbff"), 0.46)
	top.box(Vector3(0.9, 0.12, 0.86), dark, Vector3(0, 0.62, 0))
	top.box(Vector3(0.68, 0.046, 0.60), brushed, Vector3(0, 0.688, 0))
	top.box(Vector3(0.58, 0.03, 0.50), dark, Vector3(0, 0.718, 0))
	for side in [-1, 1]:
		top.box(Vector3(0.075, 0.088, 0.82), tint, Vector3(0.401 * side, 0.705, 0))
		top.box(Vector3(0.60, 0.055, 0.065), tint, Vector3(0, 0.646, 0.424 * side))
		for edge in [-1, 1]:
			top.box(Vector3(0.10, 0.13, 0.117), brushed, Vector3(0.396 * side, 0.696, 0.354 * edge))
			top.box(Vector3(0.07, 0.024, 0.069), white, Vector3(0.396 * side, 0.77, 0.354 * edge))
	_terminals[item] = Models.painted(top.batch)
	return _terminals[item]

func _terminal(e: Dictionary, node: Node3D, p: Dictionary) -> void:
	var it: String = e.get("terminal", {}).get("item", "")
	if p.get("item", "") == it:
		return
	p.item = it
	p["count_seen"] = -1
	if p.count:
		if e.has("hub"):
			p.count.position.y = 1.75 if it.is_empty() else 2.26
		else:
			p.count.position.y = 1.0 if it.is_empty() else 1.38
	var roof := node.get_node_or_null("Terminal") as MeshInstance3D
	if it.is_empty():
		if roof != null:
			roof.hide()
		return
	if roof == null:
		roof = MeshInstance3D.new()
		roof.name = "Terminal"
		node.add_child(roof)
		var sample := MeshInstance3D.new()
		sample.position = Vector3(0, 0.735, 0)
		sample.scale = Vector3.ONE * 1.55
		roof.add_child(sample)
	roof.position.y = 0.85 if e.has("hub") else 0.0
	roof.mesh = terminal_mesh(it)
	roof.get_child(0).mesh = Models.one_surface(Models.cargo_mesh("item_" + it))
	roof.show()

## Monteringsarmens led finns i hörnet och traversen på två raka skenor.
## Fas per instans så rörelsen fortsätter där den stannade efter ett stopp.
static func move_tool(tool: Node3D, kind: String, dt: float, state: Dictionary) -> void:
	match kind:
		"montering", "slutmontering":
			var phase := fposmod(float(state.get("phase", 0.0)) + dt * 2.5, TAU)
			state.phase = phase
			if kind == "montering":
				tool.rotation.y = (1.0 - cos(phase)) * PI / 8.0
			else:
				tool.position.z = sin(phase) * 1.14
		"slipverk":
			tool.rotate_object_local(Vector3.RIGHT, dt * 8.0)
		_:
			tool.rotate_object_local(Vector3.UP, dt * 8.0)

# Märken hör till provet. Behåll de vanliga modellerna och deras statiska
# geometri även när spelaren monterar en prototyp på en borr som redan kör.
var _prototype_marks := {}

static var _mark_meshes := {}

static func _mark_mesh(drill: bool) -> Mesh:
	if _mark_meshes.has(drill):
		return _mark_meshes[drill]
	var root := Node3D.new()
	var side := 0.91 if drill else 0.44
	var top := 1.53 if drill else 0.89
	var width := 0.17 if drill else 0.105
	var post := Shapes._mat(Color("28364a"))
	var orange := Shapes._mat(Color("ff7812"), 0.48)
	var stripe := Shapes._mat(Color("fff7e3"), 0.32)
	for x in [-side, side]:
		for z in [-side, side]:
			var p := Vector3(x, 0, z)
			Shapes._part(root, Shapes._box(width, top, width), post, p + Vector3.UP * top * 0.5)
			for i in 3:
				Shapes._part(root, Shapes._box(width * 1.12, width, width * 1.12), stripe if i == 1 else orange, p + Vector3.UP * (top - width * i))
	_mark_meshes[drill] = Shapes.merged(root)
	root.free()
	return _mark_meshes[drill]

func _new_mark(e: Dictionary) -> Dictionary:
	var large: bool = e.kind in ["drill", "vatska"]
	var root := MeshInstance3D.new()
	root.mesh = _mark_mesh(large)
	if e.kind == "vatska":
		root.scale = Vector3(1.54, 1.24, 1.54)
	root.position = Vector3(e.x + e.w * 0.5, 0, e.y + e.h * 0.5)
	var label := _label("", Vector3(0, 2.95 if large else 1.64, 0), 39)
	label.no_depth_test = true
	label.modulate = Color("ffcd82")
	label.visibility_range_end = 48.0
	root.add_child(label)
	add_child(root)
	return {"root":root, "label":label, "progress":-1, "unit":e.id}

func _update_prototypes() -> void:
	if not _prototype_marks.is_empty():
		for id in _prototype_marks.keys():
			var mark = _prototype_marks[id]
			if not ctx.trials.has(id) or ctx.trials[id].unit != mark.unit:
				mark.root.queue_free()
				_prototype_marks.erase(id)
	for id in ctx.trials:
		var trial = ctx.trials[id]
		if trial.unit < 0:
			continue
		if not _prototype_marks.has(id):
			var e = grid.find_id(trial.unit)
			if e == null:
				continue
			_prototype_marks[id] = _new_mark(e)
		var mark = _prototype_marks[id]
		if mark.progress != trial.progress:
			mark.label.text = B.t("Prototype") + " · " + Game.Trial.progress(id, trial)
			mark.progress = trial.progress

func animate(dt: float, frac: float) -> void:
	if grid == null:
		return
	_ensure_cache()
	_visible_records()
	if is_world and ctx is Game and (not ctx.trials.is_empty() or not _prototype_marks.is_empty()):
		_update_prototypes()
	var now := Time.get_ticks_msec() / 1000.0
	# Låt även den vanliga fabriken följa simuleringsklockan. Varorna
	# behåller sin plats på bandet vid paus, snabbspolning och snabbare band.
	var ticks := float(grid.transport_tick() + 1) + frac
	if hide_ports or small_stage:
		now = ticks / B.TPS
	var phase := fposmod(ticks / Grid.belt_step * 3.0, 1.0)
	if phase != _belt_phase:
		_belt_phase = phase
		for mat in belt_mats.values():
			mat.set_shader_parameter("drive", phase)
	# På håll är en vara ett par bildpunkter och rör sig mindre än en bildpunkt per bild. Då turas maskinerna
	# och varorna om, varannan bild var: det syns inte, och en stor fabrik kostar hälften så mycket att rita.
	if _drill_mats.has("noel"):
		_drill_mats["noel"].albedo_color = Color("ff7965") if far_view else lamp_color("noel", false, now)
	_lod_k += 1
	var lod: bool = far_view and is_world
	if lod and _lod_k % 2 == 1:
		_lod_dt = dt
		_update_items(frac, 2)
		_update_arrows()
		return
	if lod:
		dt += _lod_dt
	# det som ligger utanför bilden animeras inte: i en stor fabrik syns bara en liten del åt gången
	var acull := is_world and view_rect.size.x > 0.0
	var box := view_rect.grow(3.0)
	var spread_counts := acull and _visible_anim.size() >= 100 and not lod
	for a: Array in _visible_anim:
		if acull and not box.intersects(a[3], true):
			continue
		var e: Dictionary = a[0]
		var p: Dictionary = a[2]
		if a[4]:
			_update_fx(e)
		match e.kind:
			"drill":
				var head: Node3D = p.head
				if head and (e.util != 0.0 or head.position.y != 0.0):
					head.rotation.y += dt * 6.0 * e.util
					head.position.y = 0.05 * sin(now * 11.0) * e.util
				var dring: MeshInstance3D = p.get("ring")
				if dring:
					var show_ring: bool = far_view or (alert_mode != "av" and e.get("empty", false))
					if dring.visible != show_ring:
						dring.visible = show_ring
					if show_ring:
						var dst := drill_status(e)
						if p.get("st") != dst:
							p["st"] = dst
							dring.material_override = _drill_mat(dst)
			"power":
				if e.ptype == "vind":
					var rotor: Node3D = p.get("rotor")
					if rotor:
						rotor.rotate_object_local(Vector3(0, 0, 1), dt * (0.65 + 0.045 * game.wind.output(e)))
				elif e.ptype in B.BURNERS or e.ptype in ["biokraft", "batteribank"]:
					var glow: Node3D = p.get("glow")
					if glow:
						glow.visible = e.get("lit", false)
			"odling":
				var trees: Array = p.get("trees", [])
				for i in trees.size():
					var g: int = int(e.plots[i])
					trees[i].visible = g >= 0
					if g >= 0:
						trees[i].scale = Vector3.ONE * (0.18 + 0.82 * float(g) / B.GROW_TICKS)
						trees[i].get_node("Ripe").visible = g >= B.GROW_TICKS
				var som: StandardMaterial3D = p.get("soil")
				if som:
					som.albedo_color = Color("9a8f78").lerp(Color("3a2a1c"), float(e.fert) / B.FERT_MAX)
			"vatska":
				# Ett rör visar bara vätskesorten. Tanken behöver däremot
				# fortsätta animera sin nivå även när sorten är oförändrad.
				if p.pipe and p.get("fk") == e.get("fk", ""):
					continue
				var fd: Dictionary = B.FLUID_PARTS[e.vt]
				var fnode: MeshInstance3D = p.get("fluid")
				if fnode:
					# rör och tankar visar vätskan de är märkta med; maskiner visar det de gör medan de arbetar
					var fk: String = str(e.get("fk", ""))
					if fd.get("machine", false):
						var fouts: Dictionary = Grid.fluid_recipe(e).outs
						fk = str(fouts.keys()[0]) if e.get("st", "") == "work" and not fouts.is_empty() else ""
					elif e.vt == "pump":
						fk = "vatten" if e.get("st", "") == "work" else fk
					fnode.visible = fk != "" and (e.vt != "tank" or int(e.fl) > 0)
					if fk != "" and p.get("fk") != fk:
						var fcol: Color = B.FLUIDS[fk].color
						fnode.material_override.albedo_color = fcol.darkened(0.17)
						fnode.material_override.emission = fcol
					if e.vt == "tank" and fnode.visible:
						var lvl: float = clampf(float(e.fl) / float(fd.cap), 0.02, 1.0)
						fnode.scale.y = lerpf(fnode.scale.y, lvl, minf(1.0, dt * 3.0)) if p.get("fk") == fk else lvl
						fnode.position.y = 0.25 + 0.7 * fnode.scale.y
					p["fk"] = fk
				if p.has("glow"):
					p.glow.visible = e.get("st", "") == "work"
				var fsp: Node3D = p.get("spin")
				if fsp and e.get("st", "") == "work":
					fsp.rotate_object_local(Vector3.RIGHT if e.vt == "ventil" else Vector3.UP, dt * 5.0)
			"rela":
				var on: bool = ctx == null or ctx.relay_online(e)
				var dish: Node3D = p.get("dish")
				if dish and on:
					dish.rotate_object_local(Vector3.UP, dt * 0.65)
				var rlm: StandardMaterial3D = lamp_mats.get(e.id)
				if rlm:
					var col := Color("4ce8ff") if on else Color("ff7965")
					if p.get("col") != col:
						p["col"] = col
						rlm.albedo_color = col
						rlm.emission = col
			"machine":
				var spin: Node3D = p.spin
				var working: bool = moving and e.status == "work"
				if spin and working:
					move_tool(spin, e.mtype, dt, p)
				if p.get("glow"):
					p.glow.visible = working
				if e.mtype == "press":
					var ram: Node3D = p.get("ram")
					if ram:
						ram.position.y = (0.75 - 0.25 * abs(sin(now * 5.0))) if working else 0.75
				var lm: StandardMaterial3D = lamp_mats.get(e.id)
				if lm:
					var col := _status_color(e.status if moving else "idle")
					if p.get("col") != col:
						p["col"] = col
						lm.albedo_color = col
						lm.emission = col
				var board: Sprite3D = p.get("recipe_board")
				if board:
					board.visible = not hide_recipes
				var warn: Label3D = p.get("warn")
				if warn:
					var txt := stuck_text(e)
					warn.visible = txt != ""
					if txt != "" and warn.text != txt:
						warn.text = txt
			"sink":
				if e.role == "depot":
					if e.has("terminal") or p.has("item"):
						_terminal(e, a[1], p)
					var dl: Label3D = p.get("count")
					if e.has("hub"):
						var slots := Grid.inv_slots(e)
						if slots != p.slots:
							p.slots = slots
							var ratio := float(slots) / B.HUB_SLOTS
							p.level.visible = slots > 0
							p.level.scale.x = maxf(ratio, 0.001)
							p.level.position.x = 0.85 * (ratio - 1.0)
						dl.visible = not far_view
						var title := Grid.hub_title(e) + "  ·  %d/%d" % [slots, B.HUB_SLOTS]
						if dl.text != title:
							dl.text = title
						continue
					if not dl:
						continue
					if dl.visible != (not small_stage and not lod):
						dl.visible = not small_stage and not lod
					if not dl.visible:
						continue
					# Label3D bygger om textens geometri när saldot ändras. Visa
					# nytillkomna skyltar direkt, men sprid resten över några bilder.
					if spread_counts:
						var seen: bool = p.get("count_seen", -1) == _lod_k - 1
						p["count_seen"] = _lod_k
						if seen and (_lod_k + int(e.id)) % COUNT_FRAMES != 0:
							continue
					var dt_txt: String
					if e.has("terminal"):
						dt_txt = str(int(e.get("inv", {}).get(e.terminal.item, 0)))
						if e.terminal.goal > 0:
							dt_txt += " / %d" % e.terminal.goal
					else:
						dt_txt = str(Grid.inv_total(e)) if is_world else B.t("Storage %d") % Grid.inv_total(e)
					if dl.text != dt_txt:
						dl.text = dt_txt
			"source":
				var fill: Node3D = p.fill
				var cnt: Label3D = p.count
				var chip: Sprite3D = p.chip
				if chip:
					cnt.visible = not far_view
					chip.visible = far_view
				if e.role == "hatch" or e.role == "feeder":
					if e.role == "hatch" and ctx != null:
						var known: bool = ctx.item_catalog().has(e.item)
						if fill:
							fill.visible = known
						if not known:
							if cnt:
								cnt.text = "?"
							continue
					var f: float = clampf(float(e.stock) / max(1, e.cap), 0.0, 1.0)
					if fill:
						fill.scale = Vector3(1, max(0.05, f), 1)
					if cnt:
						cnt.text = "%s %d" % [B.item_name(e.item), int(e.stock)]
				else:
					if fill:
						fill.scale = Vector3(1, 1, 1)
					if cnt:
						cnt.text = "%s ∞" % B.item_name(e.item)
			"instance":
				var m: StandardMaterial3D = lamp_mats.get(e.id)
				var st: String = e.flow.status
				# En delad matning kan stå still mellan två leveranser trots att
				# hallen går för fullt. Visa bara aktivitet i den återskapade vyn.
				if playback and (not moving or st != "work"):
					st = "idle"
				var col := Color("ff7965") if far_view and st == "noel" else lamp_color(st, e.flash > 0 and not far_view, now)
				var opened: bool = grid.meters.has(e.id)
				var cooling: Node3D = p.cooling
				if cooling:
					if cooling.visible == far_view:
						cooling.visible = not far_view
					if not far_view and not opened and moving and st == "work":
						for fan in p.fans:
							fan.rotation.y += dt * 3.8
				if p.inner.visible == opened:
					p.inner.visible = not opened
				var ring: Node3D = p.get("ring")
				if ring and ring.visible != far_view:
					ring.visible = far_view
				var show_names: bool = not (far_view or hide_port_names or hide_ports or opened)
				if p.get("names") != show_names:
					p.names = show_names
					for ns in p.near:
						ns.visible = show_names
				var col_new: bool = p.get("col") != col
				p["col"] = col
				if m and col_new:
					m.albedo_color = col.darkened(0.38)
					m.emission = col
				if far_view:
					var rmat: StandardMaterial3D = ring_mats.get(e.id)
					if rmat and (col_new or not p.get("ringed", false)):
						rmat.albedo_color = col
				p["ringed"] = far_view
				var lbl: Label3D = p.label
				# skyltens text sätts ihop några gånger i sekunden, inte i varje bild
				if lbl and lbl.visible != (not small_stage and not lod and not opened):
					lbl.visible = not small_stage and not lod and not opened
				if lbl and not playback and not lod and (_lod_k + int(e.id)) % 6 == 0:
					var mdef = ctx.get_module(e.module_id)
					var txt := "%s v%d" % [B.tname(mdef.name) if mdef else "?", e.version]
					if is_world and (e.pending != null or e.stale):
						var info: Dictionary = ctx.upgrade_status(e)
						var note := B.t("Queued")
						if info.state == "blocked":
							note = B.t("No room")
						elif info.state == "retry":
							note = B.t("Ready to retry")
						elif info.state == "material":
							note = B.missing_short(info.missing)
						txt += " → v%d · %s" % [info.target, note]
					elif not is_world:
						txt += " · " + {"work": B.t("working"), "starve": B.t("waiting for %s") % B.item_name(e.flow.reason).to_lower() if e.flow.reason in B.ITEMS else B.t("Starting…"), "block": B.t("output full"), "noel": B.t("no power")}.get(st, st)
					if lbl.text != txt:
						lbl.text = txt
				var body: Node3D = p.inner
				if body and (e.flash > 0 or body.scale != Vector3.ONE):
					var s := 1.0 + 0.06 * sin(e.flash * 0.5) if e.flash > 0 else 1.0
					body.scale = Vector3(s, s, s)
	if not lod:
		_update_items(frac, 0)
	_update_arrows()

## Varför det färdiga inte lämnar maskinen, eller "" om allt går som det ska.
func stuck_text(e: Dictionary) -> String:
	if e.kind != "machine" or e.status != "block" or grid == null:
		return ""
	# bara där felet sitter: maskinerna bakom en full maskin är också fulla, men de har ett band ut
	var oc := Grid.machine_output_cell(e)
	if grid.at(oc.x, oc.y) != null:
		return ""
	var txt := B.t("No belt at the green arrow")
	if ctx != null and ctx.phase == "bench":
		txt += B.t("\nClick to take the %d finished") % int(e.out)
	return txt

static func _status_color(st: String) -> Color:
	match st:
		"work": return Color("5cff98")
		"starve": return Color("ffb347")
		"block": return Color("ff5a4a")
		"empty": return Color("ff6654")
		"noel": return Color("3a3d44")
	return Color("8a8f99")

var _counts := {}
var _slots := {} # vara -> [dess MultiMesh, hur många som får plats, hur många som lagts ut i den här bilden]
var _lod_k := 0
var _lod_dt := 0.0

## Samma mottagare kan få sin nästa vara från ett annat håll. Matcha
## ankomststeget också, så att den inte ärver föregående varas sväng.
func _active_path(key: int, item: String, now: int, prog: int) -> JunctionPath:
	var path: JunctionPath = _passes.get(key)
	if path != null and (path.item != item or now - path.tick > prog or prog >= Grid.belt_step):
		_passes.erase(key)
		return null
	return path

## Sikta på lasten även där den ligger högt på bron eller precis i skarven
## mot nästa ruta. Kontrollera bara rutorna under pekaren, aldrig hela bandet.
func pickup_cell(ground: Vector3, ray: Vector3, frac: float):
	var slope := ray / ray.y
	var low := ground + slope * Bridge.FLOOR_Y
	var high := ground + slope * (Bridge.DECK_Y + 0.1)
	var radius := 0.22
	var best := radius * radius
	var found = null
	var idx: Dictionary = grid.index()
	# Med sned kamera kan markrutan ligga bakom taket. Använd samma träff
	# för snabbvyn och vänsterklick, även när det går ett band bakom lagret.
	if is_world:
		for roof in [1.37, 0.70]:
			var p := ground + slope * float(roof)
			var cell := Vector2i(floori(p.x), floori(p.z))
			var depot = idx.get(cell)
			if depot != null and depot.kind == "sink" and depot.role == "depot" and depot.has("hub") == (roof > 1.0):
				return cell
	for y in range(floori(minf(low.z, high.z) - radius), floori(maxf(low.z, high.z) + radius) + 1):
		for x in range(floori(minf(low.x, high.x) - radius), floori(maxf(low.x, high.x) + radius) + 1):
			var cell := Vector2i(x, y)
			var e = idx.get(cell)
			if e == null or (e.kind != "belt" and e.kind != "bridge"):
				continue
			var lane := Grid.pickup_lane(e)
			if Grid.belt_item(e, lane) == "":
				continue
			var pos := cargo_position(e, lane, frac) + Vector3.UP * 0.08
			var dist := pos.distance_squared_to(ground + slope * pos.y)
			if dist < best:
				best = dist
				found = cell
	if found == null:
		var deck := ground + slope * Bridge.DECK_Y
		var cell := Vector2i(floori(deck.x), floori(deck.z))
		var e = idx.get(cell)
		if e != null and e.kind == "bridge":
			return cell
	return found

func _to_dock(e: Dictionary, dir: int) -> bool:
	return is_world and B.DELIVERY.has_point(Vector2i(e.x + DX[dir], e.y + DY[dir]))

## Håll kön synlig framför luckan. Samma punkt gäller när spelaren
## siktar på en väntande vara för att plocka upp den.
func _dock_progress(t: float, item: String) -> float:
	if t > 0.5 and game.dock_blocks(grid.at(B.DELIVERY.position.x, B.DELIVERY.position.y), item):
		return 0.5
	return t

func cargo_position(e: Dictionary, lane: int, frac: float) -> Vector3:
	var center := cell_center(e.x, e.y)
	if lane >= 0:
		var cargo = e.lanes[lane]
		var t := Bridge.progress(cargo.prog, frac, Grid.belt_step, Bridge.early(grid, e, cargo.dir))
		if _to_dock(e, cargo.dir):
			t = _dock_progress(t, cargo.item)
		var height := Bridge.DECK_Y if lane == 1 else Bridge.FLOOR_Y
		return center + Vector3(DX[cargo.dir], 0, DY[cargo.dir]) * (t - 0.5) + Vector3.UP * height
	var shape: int = shapes.get(e.id, 0)
	var early := Bridge.early(grid, e, Bridge.inlet(e.rot, shape))
	var t := Bridge.progress(grid.belt_prog(e), frac, Grid.belt_step, early)
	if _to_dock(e, e.rot):
		t = _dock_progress(t, e.item)
	var flags := maxi(0, Bridge.track(grid, e, shape))
	return center + Bridge.pose(shape, flags, t).origin.rotated(Vector3.UP, rot_y(e.rot))

## Kamerans utsnitt på marken är en trapets. Vid sned vy kan den
## omslutande rektangeln innehålla flera gånger fler band än vad som syns.
## Klipp därför varje rad en gång före arbetet med enskilda varor.
var ground_corners := PackedVector2Array()
var _row_left := PackedInt32Array()
var _row_right := PackedInt32Array()

func _clip_rows(x0: int, x1: int, y0: int, y1: int, padding: float) -> void:
	var n := y1 - y0 + 1
	_row_left.resize(n)
	_row_right.resize(n)
	_row_left.fill(x0)
	_row_right.fill(x1)
	# Hörnen löper från övre vänster medurs. Ta med höjdskillnader vid
	# ramper, halva bandrutan och kamerans rörelse fram till nästa bild.
	for i in 4:
		var a := ground_corners[i]
		var edge := ground_corners[(i + 1) % 4] - a
		var normal := Vector2(-edge.y, edge.x).normalized()
		var base := a.dot(normal) - padding - 0.5 * (normal.x + normal.y)
		if normal.x > 0.0001:
			for k in n:
				_row_left[k] = maxi(_row_left[k], ceili((base - normal.y * (y0 + k)) / normal.x))
		elif normal.x < -0.0001:
			for k in n:
				_row_right[k] = mini(_row_right[k], floori((base - normal.y * (y0 + k)) / normal.x))
		else:
			for k in n:
				if normal.y * (y0 + k) < base:
					_row_right[k] = x0 - 1

func _update_items(frac: float, margin := 0) -> void:
	var mm := items_mm.multimesh
	_counts = {}
	if _slots.size() != item_mms.size():
		_slots = {}
		for it in item_mms:
			_slots[it] = [item_mms[it].multimesh, item_mms[it].multimesh.instance_count, 0]
	var slots := _slots
	for sl0 in slots.values():
		sl0[2] = 0
	var n := 0
	var cap := mm.instance_count - 4
	var bs: float = Grid.belt_step
	var now: int = grid.transport_tick()
	var has_passes := not _passes.is_empty()
	# varor utanför bilden ritas inte: i en stor fabrik syns bara en del av banden åt gången.
	# `margin` är rutor utanför bilden som tas med när varorna inte läggs ut i varje bild.
	var cull := view_rect.size.x > 0.0
	var x0 := floori(view_rect.position.x) - margin
	var y0 := floori(view_rect.position.y) - margin
	var x1 := ceili(view_rect.end.x) + margin
	var y1 := ceili(view_rect.end.y) + margin
	var clip := cull and ground_corners.size() == 4 and _visible_belts.size() > 200
	if clip:
		_clip_rows(x0, x1, y0, y1, 3.0 + margin)
	for b: Array in _visible_belts:
		if cull:
			var y: int = b[3]
			if y < y0 or y > y1:
				continue
			var x: int = b[2]
			if clip:
				if x < _row_left[y - y0] or x > _row_right[y - y0]:
					continue
			elif x < x0 or x > x1:
				continue
		var e: Dictionary = b[0]
		var item = e.item
		if item == null:
			continue
		if n >= cap:
			break
		# Ett fullt band har redan nått sitt slutläge. Ett köande föremål
		# framför kajen kan däremot stoppas halvvägs om ordern har ändrats.
		if e.prog >= bs and not b[-2]:
			if has_passes:
				_passes.erase(e.id)
			_put(mm, item, b[-3])
			n += 1
			continue
		var prog: int = grid.belt_prog(e)
		var t := Bridge.progress(prog, frac, bs, b[-1])
		if b[-2]:
			t = _dock_progress(t, item)
		var tr: Transform3D
		if has_passes and _passes.has(e.id):
			var path := _active_path(e.id, item, now, prog)
			if path != null:
				t = path.belt_progress(Bridge.progress(prog, frac, bs, prog > now - path.tick))
				if t < 0:
					_put(mm, item, path.pose(path.length + t))
					n += 1
					continue
				# Ett band med flera inlopp är rakt, men den här varan kan
				# komma från sidan. Följ just den infarten fram till utloppet.
				var shape: int = shapes[e.id]
				if path.direction != Bridge.inlet(e.rot, shape):
					var bend: int = (e.rot - path.direction + 5) % 4 - 1
					var flags: int = (b[6] & Bridge.HIGH_OUT) if b[1] == BRIDGE_TRACK else 0
					_put(mm, item, nodes[e.id].transform * Bridge.pose(bend, flags, t))
					n += 1
					continue
		if b[1] == 0:
			tr = Transform3D(b[6], b[4] + b[5] * (t - 0.5))
		elif b[1] == BRIDGE_TRACK:
			tr = b[4] * Bridge.pose(b[5], b[6], t)
		else:
			var a := t * PI / 2
			tr = Transform3D(Basis(Vector3.UP, lerp_angle(b[7], b[8], t)), b[4] + 0.5 * (-b[5] * cos(a) + b[6] * sin(a)))
		var sl = slots.get(item)
		if sl == null:
			_put(mm, item, tr)
		else:
			var k: int = sl[2]
			if k < sl[1]:
				sl[0].set_instance_transform(k, tr)
				sl[2] = k + 1
		n += 1
	for e in _visible_parts:
		if n >= cap:
			break
		if cull and (e.x < x0 or e.x > x1 or e.y < y0 or e.y > y1):
			continue
		if e.kind == "bridge":
			for k in 2:
				var l = e.lanes[k]
				if l == null:
					continue
				var early: int = _c_ent[e.id][4]
				var t := Bridge.progress(l.prog, frac, bs, (early & (1 << l.dir)) != 0)
				if _to_dock(e, l.dir):
					t = _dock_progress(t, l.item)
				var key: int = e.id if k == 0 else -e.id
				var path := _active_path(key, l.item, now, l.prog)
				if path != null:
					t = path.belt_progress(t)
					if t < 0:
						_put(mm, l.item, path.pose(path.length + t))
						n += 1
						continue
				var h := Bridge.DECK_Y if k == 1 else Bridge.FLOOR_Y
				var pos := cell_center(e.x, e.y) + Vector3(DX[l.dir], 0, DY[l.dir]) * (t - 0.5)
				_set_item(mm, n, pos + Vector3(0, h, 0), l.item, rot_y(l.dir))
				n += 1
		else:
			var rec: Array = _c_ent[e.id]
			var turn = _turns.get(e.id)
			if turn != null:
				var t := clampf((now - turn[0] + frac) * 2.0 / bs, 0.0, 1.0)
				rec[4].rotation.y = lerp_angle(turn[1], turn[2], smoothstep(0.0, 1.0, t))
				if t >= 1.0:
					_turns.erase(e.id)
			var stop: Node3D = rec[5]
			var blocked := junction_waiting(e)
			if stop.visible != blocked:
				stop.visible = blocked
			if e.item == null:
				continue
			var path: JunctionPath = _passes.get(e.id)
			if path != null:
				_put(mm, e.item, path.pose(path.distance_at(now + frac)))
			else:
				_set_item(mm, n, cell_center(e.x, e.y) + Vector3.UP * Bridge.FLOOR_Y, e.item, rot_y(e.rot))
			n += 1
	for i in range(_deliveries.size() - 1, -1, -1):
		var path := _deliveries[i]
		var dist := path.distance_at(now + frac)
		if dist >= path.length:
			_deliveries.remove_at(i)
		elif n < cap:
			_put(mm, path.item, path.pose(dist))
			n += 1
	mm.visible_instance_count = _counts.get("_box", 0)
	for sl1 in slots.values():
		var batch: MultiMesh = sl1[0]
		if batch.visible_instance_count != sl1[2]:
			batch.visible_instance_count = sl1[2]

func _put(mm: MultiMesh, item: String, t: Transform3D) -> void:
	var sl = _slots.get(item)
	if sl != null:
		var k: int = sl[2]
		if k < sl[1]:
			sl[0].set_instance_transform(k, t)
			sl[2] = k + 1
		return
	var j: int = _counts.get("_box", 0)
	mm.set_instance_transform(j, t)
	mm.set_instance_color(j, B.item_color(item))
	_counts["_box"] = j + 1

func _set_item(mm: MultiMesh, _i: int, pos: Vector3, item: String, ang: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, ang), pos)
	var sl = _slots.get(item)
	if sl != null:
		var k: int = sl[2]
		if k < sl[1]:
			sl[0].set_instance_transform(k, t)
			sl[2] = k + 1
		return
	var j: int = _counts.get("_box", 0)
	mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, ang), pos))
	mm.set_instance_color(j, B.item_color(item))
	_counts["_box"] = j + 1

## Pilar i byggläget: band, delare, sorterare, maskiners och borrars utgång, luckor.
var _arrows_key := ""

## Pilarna står stilla, så de läggs ut på nytt bara när rutnätet eller byggläget ändras.
func _update_arrows() -> void:
	var am := arrows_mm.multimesh
	var key := "%d:%s:%s" % [built_rev, show_arrows, hide_ports]
	if key == _arrows_key:
		return
	_arrows_key = key
	# I byggläget ska en enda pil visa riktningen. Dämpa det rörliga
	# gummimönstret även i kurvor och på ramper bakom de fasta pilarna.
	for mat in belt_mats.values():
		mat.set_shader_parameter("guide", show_arrows)
	if not show_arrows:
		am.visible_instance_count = 0
		return
	var n := 0
	var cap := am.instance_count - 2
	for e in grid.entities:
		if n >= cap:
			break
		var pos: Vector3
		var r: int = e.rot
		var col := Color(1, 0.86, 0.3)
		match e.kind:
			"belt":
				col = Color(0.96, 0.52, 0.069, 1)
				var belt: Array = _c_ent[e.id][1]
				if belt[1] == BRIDGE_TRACK:
					var tx: Transform3D = belt[4] * Bridge.pose(belt[5], belt[6], 0.5)
					tx.origin += tx.basis.y * 0.07
					am.set_instance_transform(n, tx)
					am.set_instance_color(n, col)
					n += 1
					continue
				pos = cell_center(e.x, e.y) + Vector3(0, 0.24, 0)
			"splitter", "sorter":
				for d in 4:
					if not Grid.junction_output(e, d) or n >= cap:
						continue
					pos = cell_center(e.x, e.y) + Vector3(DX[d] * 0.4, 0.255, DY[d] * 0.4)
					col = B.item_color(e.filter).lightened(0.25) if e.kind == "sorter" and d != r else Color("84ffbe")
					am.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rot_y(d)).scaled(Vector3(0.65, 1, 0.65)), pos))
					am.set_instance_color(n, col)
					n += 1
				continue
			"machine", "drill":
				var oc := Grid.machine_output_cell(e)
				pos = cell_center(oc.x, oc.y) - Vector3(DX[r], 0, DY[r]) * 0.45 + Vector3(0, 0.35, 0)
				col = Color(0.4, 1, 0.6)
			"sink":
				if e.role != "depot":
					continue
				var receiving := inlets(nodes.get(e.id)).y
				if e.has("hub"):
					for lane in 2:
						if receiving & (1 << lane):
							continue
						var exit_cell := Grid.hub_exit(e, lane)
						pos = cell_center(exit_cell.x, exit_cell.y) - Vector3(DX[r], 0, DY[r]) * 0.28 + Vector3(0, 0.37, 0)
						am.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rot_y(r)), pos))
						am.set_instance_color(n, Color("28efd3") if lane == 0 else Color("ffac34"))
						n += 1
					continue
				if receiving:
					continue
				pos = cell_center(e.x, e.y) + Vector3(DX[r], 0, DY[r]) * 0.45 + Vector3(0, 0.35, 0)
				col = Color(0.4, 1, 0.6)
			"source":
				if hide_ports and e.role != "feeder":
					continue
				pos = cell_center(e.x, e.y) + Vector3(DX[r], 0, DY[r]) * 0.45 + Vector3(0, 0.35, 0)
				col = B.item_color(e.item).lightened(0.3)
			_:
				continue
		var size := 1.0 if e.kind == "belt" else 1.2
		am.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rot_y(r)).scaled(Vector3(size, 1, size)), pos))
		am.set_instance_color(n, col)
		n += 1
	am.visible_instance_count = n

func set_visible_ports(v: bool) -> void:
	hide_ports = not v
	for e in grid.entities:
		if (e.kind == "source" or e.kind == "sink") and nodes.has(e.id):
			nodes[e.id].visible = v

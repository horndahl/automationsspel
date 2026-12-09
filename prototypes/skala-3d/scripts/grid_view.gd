extends Node3D
## Ritar ett rutnät i 3D: entiteter som modeller, varor som MultiMesh, bandböjar och riktningspilar.
## Används för världen, för bänkens insida och för insyn i containrar (skalad till 0,5).

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")

const DX := [0, 1, 0, -1]
const DY := [-1, 0, 1, 0]

var grid # Grid
var ctx # Game (för containrarnas versioner)
var is_world := false
var hide_ports := false # insyn: luckor och förråd ritas inte
var show_arrows := false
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

func setup(g, c, world := false) -> void:
	grid = g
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

func _ready() -> void:
	for mode in [0, 1, -1]:
		var m := ShaderMaterial.new()
		m.shader = Models.BELT_SHADER
		m.set_shader_parameter("mode", mode)
		belt_mats[mode] = m
	items_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Models.mesh_of("item")
	mm.instance_count = 3000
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
		m2.mesh = Models.mesh_of(name)
		m2.instance_count = 1500
		m2.visible_instance_count = 0
		imm.multimesh = m2
		add_child(imm)
		item_mms[it] = imm
	arrows_mm = MultiMeshInstance3D.new()
	var am := MultiMesh.new()
	am.transform_format = MultiMesh.TRANSFORM_3D
	am.use_colors = true
	am.mesh = Models.mesh_of("arrow")
	am.instance_count = 3000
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
static func drill_spout(rot: int) -> Node3D:
	var oc := Grid.machine_output_cell({"x": 0, "y": 0, "w": 2, "h": 2, "rot": rot})
	var off := Vector3(oc.x + 0.5 - 1.0, 0, oc.y + 0.5 - 1.0) # från borrens mitt till utrutans mitt
	var local := Basis(Vector3.UP, -rot_y(rot)) * off # framåt är -Z i modellen
	var n := Node3D.new()
	n.name = "Spout"
	n.position = Vector3(local.x, 0, 0)
	# en mörk lucka med gul ram som sticker ut ur väggen där malmen kommer ut
	var chute := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.6, 0.42, 0.24)
	chute.mesh = cb
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("15171b")
	chute.material_override = cm
	chute.position = Vector3(0, 0.27, -0.97)
	n.add_child(chute)
	var frame_m := StandardMaterial3D.new()
	frame_m.albedo_color = Color(0.35, 1.0, 0.5)
	frame_m.emission_enabled = true
	frame_m.emission = Color(0.35, 1.0, 0.5)
	frame_m.emission_energy_multiplier = 0.6
	for part in [[Vector3(0.74, 0.08, 0.3), Vector3(0, 0.52, -0.97)], [Vector3(0.08, 0.5, 0.3), Vector3(-0.33, 0.27, -0.97)], [Vector3(0.08, 0.5, 0.3), Vector3(0.33, 0.27, -0.97)]]:
		var fr := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = part[0]
		fr.mesh = fb
		fr.material_override = frame_m
		fr.position = part[1]
		n.add_child(fr)
	# och en stor pil på taket, så att riktningen syns på håll och uppifrån
	var ar := Models.inst("arrow")
	Models.tint(ar, Color(0.35, 1.0, 0.5))
	ar.scale = Vector3(2.5, 1.5, 2.5)
	ar.position = Vector3(0, 1.55, -0.6)
	n.add_child(ar)
	return n

static func cell_center(x: float, y: float) -> Vector3:
	return Vector3(x + 0.5, 0, y + 0.5)

static func rot_y(r: int) -> float:
	return -r * PI / 2

# ---------- synk ----------

func sync() -> void:
	if grid == null:
		return
	if built_rev == grid.rev:
		return
	var ch = grid.changes_since(built_rev)
	built_rev = grid.rev
	if ch != null:
		# bara byggen och rivningar sedan sist: rita om det som står på och intill de rutorna.
		# Ett band kan byta böj när grannen ändras, därav en ruta extra åt varje håll.
		var idx: Dictionary = grid.index()
		var todo := {}
		for c in ch:
			var gone: int = c[5]
			if gone >= 0 and nodes.has(gone):
				nodes[gone].queue_free()
				nodes.erase(gone)
				shapes.erase(gone)
			for y in range(c[2] - 1, c[2] + c[4] + 1):
				for x in range(c[1] - 1, c[1] + c[3] + 1):
					var e = idx.get(Vector2i(x, y), null)
					if e != null:
						todo[e.id] = e
		for id in todo:
			_sync_one(todo[id])
		return
	var alive := {}
	for e in grid.entities:
		alive[e.id] = true
	for id in nodes.keys():
		if not alive.has(id):
			nodes[id].queue_free()
			nodes.erase(id)
			shapes.erase(id)
	for e in grid.entities:
		_sync_one(e)

func _sync_one(e: Dictionary) -> void:
	var shape := 0
	if e.kind == "belt":
		shape = grid.belt_shape(e, ctx)
	var key := _key(e, shape)
	if nodes.has(e.id) and nodes[e.id].get_meta("key") == key:
		return
	if nodes.has(e.id):
		nodes[e.id].queue_free()
	var n := _make(e, shape)
	Models.one(n) # ett ritanrop per del i stället för ett per material: banden är tusentals
	n.set_meta("key", key)
	nodes[e.id] = n
	shapes[e.id] = shape
	add_child(n)

func _key(e: Dictionary, shape: int) -> String:
	match e.kind:
		"belt": return "belt:%d:%d" % [e.rot, shape]
		"instance": return "inst:%s:%d:%d:%d:%d" % [e.module_id, e.version, e.rot, e.w, e.h]
		"machine": return "mach:%s:%d:%s" % [e.mtype, e.rot, str(e.recipe)]
		"sorter": return "sort:%d:%s" % [e.rot, e.filter]
		"source": return "src:%s:%d:%s" % [e.role, e.rot, e.item]
		"sink": return "sink:%s:%d" % [e.role, e.rot]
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
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	return l

func _make(e: Dictionary, shape: int) -> Node3D:
	var n: Node3D
	var center := Vector3(e.x + e.w / 2.0, 0, e.y + e.h / 2.0)
	match e.kind:
		"belt":
			n = Models.inst("belt" if shape == 0 else ("belt_curve_r" if shape == 1 else "belt_curve_l"))
			var s: MeshInstance3D = n.find_child("Surface", true, false)
			if s:
				s.material_override = belt_mats[shape]
			n.rotation.y = rot_y(e.rot)
		"bridge":
			n = Models.inst("bridge")
			for nm in ["Surface", "Under"]:
				var s: MeshInstance3D = n.find_child(nm, true, false)
				if s:
					s.material_override = belt_mats[0]
			var under: Node3D = n.find_child("Under", true, false)
			if under:
				under.rotation.y = PI / 2
		"splitter":
			n = Models.inst("splitter")
			n.rotation.y = rot_y(e.rot)
		"sorter":
			n = Models.inst("sorter")
			n.rotation.y = rot_y(e.rot)
			var f: MeshInstance3D = n.find_child("Filter", true, false)
			if f:
				var m := StandardMaterial3D.new()
				m.albedo_color = B.item_color(e.filter)
				m.emission_enabled = true
				m.emission = B.item_color(e.filter)
				m.emission_energy_multiplier = 0.6
				f.material_override = m
		"machine":
			n = Models.inst(e.mtype)
			n.rotation.y = rot_y(e.rot)
			var lamp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.08
			sm.height = 0.16
			lamp.mesh = sm
			var lm := StandardMaterial3D.new()
			lm.emission_enabled = true
			lamp.material_override = lm
			lamp.position = Vector3(0.3 * e.w / 1.0 - 0.15, 1.25 if e.mtype != "montering" else 1.55, 0.3 * e.h - 0.15)
			lamp.name = "StatusLamp"
			n.add_child(lamp)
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
					board.texture = Models.icons.recipe_board(e.recipe)
					board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					board.shaded = false
					board.pixel_size = 0.0062 if big else 0.0046
					board.position = Vector3(0, 2.4 if big else 1.85, 0)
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
			var l := _label("", Vector3(0, 0.7, 0), 36)
			l.name = "Count"
			n.add_child(l)
		"sink":
			if is_world and e.role != "depot":
				n = Models.inst("dock")
				n.add_child(_label(B.t("Loading dock · Norrsken Rymdteknik"), Vector3(0.2, 3.1, 0), 44))
			else:
				n = Models.inst("store")
				n.rotation.y = rot_y(e.rot) if e.role == "depot" else 0.0
				var sl := _label(B.t("Storage") if e.role == "depot" else (B.t("Stores") if e.role == "store" else B.t("Test")), Vector3(0, 1.0, 0), 36)
				sl.name = "Count"
				n.add_child(sl)
		"drill":
			n = Models.inst("drill")
			n.rotation.y = rot_y(e.rot)
			n.add_child(drill_spout(e.rot))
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
			n = Models.inst("power_" + e.ptype)
		"odling":
			n = Models.inst("odling")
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
			n = Models.inst(e.vt)
			if e.vt == "ventil":
				n.rotation.y = rot_y(e.rot)
			var fln: MeshInstance3D = n.get_node_or_null("Fluid")
			if fln:
				var fm := StandardMaterial3D.new()
				fm.roughness = 0.15
				fm.emission_enabled = true
				fm.emission_energy_multiplier = 0.5
				fln.material_override = fm
		"rela":
			n = Models.inst("rela")
			var rlamp: MeshInstance3D = n.find_child("Lamp", true, false)
			if rlamp:
				var rm := StandardMaterial3D.new()
				rm.emission_enabled = true
				rm.emission_energy_multiplier = 3.2
				lamp_mats[e.id] = rm
				rlamp.material_override = rm
		"workbench":
			n = Models.inst("workbench")
			n.add_child(_label(B.t("Workbench (E)"), Vector3(0, 2.4, 0), 40))
		"instance":
			n = _make_container(e)
		_:
			n = Node3D.new()
	_add_fx(e, n)
	n.position = center
	return n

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
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, col.a))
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
			var p := _particles(Color(0.92, 0.95, 1.0, 0.45), 8, 2.5, Vector2(0.4, 0.8), 0.3, 4.0, 15)
			var v = ctx.get_version(e.module_id, e.version)
			var box: Vector2i = Grid.box_size(v.frame) if v != null else Vector2i(5, 4)
			var hall: bool = v != null and int(v.get("level", 1)) >= 2
			p.position = Vector3(box.x * 0.24, 4.75 if hall else 2.55, box.y * 0.125)
			n.get_node("Inner").add_child(p)
			fx[e.id] = p

func _update_fx(e: Dictionary) -> void:
	var sm = smoke.get(e.id)
	if sm != null and is_instance_valid(sm):
		sm.emitting = (e.util > 0.3) if e.kind == "drill" else (e.get("lit", false) if e.kind == "power" else e.get("status", "") == "work")
	var f = fx.get(e.id)
	if f == null or not is_instance_valid(f):
		return
	match e.kind:
		"drill":
			f.emitting = e.util > 0.3
		"power":
			f.light_energy = (1.8 + 0.5 * sin(Time.get_ticks_msec() / 70.0)) if e.get("lit", false) else 0.0
		"machine":
			var working: bool = e.status == "work"
			if f is OmniLight3D:
				f.light_energy = (1.6 + 0.5 * sin(Time.get_ticks_msec() / 70.0)) if working else 0.0
			else:
				f.emitting = working
		"instance":
			f.emitting = e.flow.status == "work"

const SIGN_PX := 0.06 # skyltar i världen: storlek på skärmen i förhållande till förr
const RING_OUT := 0.16 # så långt sticker listen ut utanför väggarna
const FAR_ZOOM := 1.9 # från den zoomen räknas bilden som utzoomad
var far_view := false # sätts av main: kameran är långt bort

const ROOF_Y := 2.3 # takets höjd i containermodellen
const HALL_ROOF_Y := 3.92 # takkransens höjd i hallmodellen (nedanför sågtandstaket)
const RING_W := 0.3 # listens bredd
var ring_mats := {} # id -> listens material

var _drill_mats := {} # läge -> material som alla borrar i det läget delar

## Borrens läge, med samma ord som containerns: arbetar, väntar (fältet är tomt), fullt ut eller ingen el.
static func drill_status(e: Dictionary) -> String:
	if e.get("pw", 1.0) <= 0.0:
		return "noel"
	if e.get("empty", false):
		return "starve"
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
	var body := Models.inst("hall" if hall else "container")
	body.name = "Body"
	# hallen har en egen 10×8-modell; containern har 5×4 som grundmått
	body.scale = Vector3(box.x / 10.0, 1.0, box.y / 8.0) if hall else Vector3(box.x / 5.0, 1.0, box.y / 4.0)
	var inner := Node3D.new()
	inner.name = "Inner"
	inner.rotation.y = rot_y(e.rot)
	inner.add_child(body)
	root.add_child(inner)
	var lamp: MeshInstance3D = body.find_child("Lamp", true, false)
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission_energy_multiplier = 3.0
	lamp_mats[e.id] = m
	if lamp:
		lamp.material_override = m
	# på håll är lampan för liten för att synas: då lyser en list runt takkanten i samma färg
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh(box.x, box.y)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # ren färg: med ljus och glöd blir rött till blekrosa
	ring_mats[e.id] = rmat
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, (HALL_ROOF_Y if hall else ROOF_Y) - 0.1, 0)
	ring.name = "Ring"
	ring.visible = far_view
	inner.add_child(ring)
	var mdef = ctx.get_module(e.module_id)
	var lbl := _label("%s v%d" % [B.tname(mdef.name) if mdef else "?", e.version], Vector3(0, 4.65 if hall else 2.9, 0), 64 if hall else 44)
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
			var mk := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.18 if out.x != 0 else 0.7, 0.6, 0.7 if out.x != 0 else 0.18)
			mk.mesh = bm
			var mm := StandardMaterial3D.new()
			mm.albedo_color = B.item_color(item)
			mm.emission_enabled = true
			mm.emission = B.item_color(item)
			mm.emission_energy_multiplier = 0.8 if p.dir == "in" else 1.6
			mk.material_override = mm
			mk.position = c + out * 0.5 + Vector3(0, 0.45, 0)
			root.add_child(mk)
			var ar := Models.inst("arrow")
			ar.position = c + out * 0.85 + Vector3(0, 0.05, 0)
			var d: int = p.outward if p.dir == "out" else Grid.opposite(p.outward)
			ar.rotation.y = rot_y(d)
			Models.tint(ar, B.item_color(item))
			root.add_child(ar)
			var pl := _label("%s %s" % [B.item_name(item), B.t("in") if p.dir == "in" else B.t("out")], c + out * 1.1 + Vector3(0, 0.9, 0), 32, 0.005)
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
var _anim: Array = [] # [entitet, nod, delar] för det som rör sig eller lyser
var _belts: Array = [] # band: [entitet, böj, x, y, mitt/hörn, ut, bas | in, vinkel in, vinkel ut]
var _others: Array = [] # broar, delare och sorterare
var _c_ent := {} # id -> [nod, bandpost, är bro/delare/sorterare, animeringspost]

func _ensure_cache() -> void:
	if _c_rev == built_rev and is_same(_c_grid, grid):
		return
	_c_rev = built_rev
	_c_grid = grid
	_anim = []
	_belts = []
	_others = []
	_arrows_key = ""
	var old := _c_ent
	_c_ent = {}
	for e in grid.entities:
		var node = nodes.get(e.id)
		var was = old.get(e.id, null)
		if was != null and is_same(was[0], node):
			# noden står kvar sedan sist, så det som räknades ut för den gäller fortfarande
			_c_ent[e.id] = was
			if was[1] != null:
				_belts.append(was[1])
			if was[2]:
				_others.append(e)
			if was[3] != null:
				_anim.append(was[3])
			continue
		var rec := [node, null, false, null]
		_c_ent[e.id] = rec
		match e.kind:
			"belt":
				var r: int = e.rot
				var shape: int = shapes.get(e.id, 0)
				var c := cell_center(e.x, e.y) + Vector3(0, 0.18, 0)
				var dout := Vector3(DX[r], 0, DY[r])
				if shape == 0:
					rec[1] = [e, 0, int(e.x), int(e.y), c, dout, Basis(Vector3.UP, rot_y(r))]
				else:
					var din: int = (r + 3) % 4 if shape == 1 else (r + 1) % 4
					var dinv := Vector3(DX[din], 0, DY[din])
					rec[1] = [e, shape, int(e.x), int(e.y), c - dinv * 0.5 + dout * 0.5, dout, dinv, rot_y(din), rot_y(r)]
				_belts.append(rec[1])
			"bridge", "splitter", "sorter":
				rec[2] = true
				_others.append(e)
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
				elif e.ptype in B.BURNERS or e.ptype == "biokraft":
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
				p["arms"] = [n.get_node_or_null("Arm0"), n.get_node_or_null("Arm1"), n.get_node_or_null("Arm2"), n.get_node_or_null("Arm3")]
				p["rev"] = -1
			"rela":
				p["dish"] = n.find_child("Dish", true, false)
			"machine":
				p["spin"] = n.find_child("Spin", true, false)
				p["warn"] = n.get_node_or_null("Warn")
				if e.mtype == "press":
					p["ram"] = n.find_child("Ram", true, false)
			"sink":
				if e.role == "depot":
					p["count"] = n.get_node_or_null("Count")
			"source":
				p["fill"] = n.find_child("Fill", true, false)
				p["count"] = n.get_node_or_null("Count")
			"instance":
				p["label"] = n.get_node_or_null("Label")
				p["inner"] = n.get_node_or_null("Inner")
				p["ring"] = n.get_node_or_null("Inner/Ring")
				p["near"] = n.get_children().filter(func(c): return c.is_in_group("near_sign"))
			_:
				if not smoke.has(e.id) and not fx.has(e.id):
					continue # band och annat som står stilla
		rec[3] = [e, n, p]
		_anim.append(rec[3])

var _alerts := {} # id -> skylt över det som står still (bara i världen)
var _alert_t := 0.0
## Hur skyltarna visas: "symbol" (bara ett utropstecken), "text" (också vad som är fel) eller "av".
## Symbolen är förvald: text går in i varandra när mycket står still tätt ihop.
var alert_mode := "symbol"
const ALERT_MODES := ["symbol", "text", "av"]

func set_alert_mode(m: String) -> void:
	alert_mode = m if m in ALERT_MODES else "symbol"
	_alert_t = 0.0

static func alert_label(mode: String, what: String) -> String:
	return "!" if mode == "symbol" else "! " + what

static func trouble_color(kind: String) -> Color:
	return Color("ffb347") if kind == "starve" else Color("ff5a4a")

## Skyltar över det som står still. De är lika stora på skärmen hur långt bort kameran än är,
## så att felen syns också när man har zoomat ut.
func _update_alerts(dt: float) -> void:
	if not is_world or ctx == null:
		return
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
	for l in _alerts.values():
		l.modulate.a = pulse
	_alert_t -= dt
	if _alert_t > 0.0:
		return
	_alert_t = 0.5
	var seen := {}
	for t in (ctx.troubles() if alert_mode != "av" else []):
		seen[t.id] = true
		var l: Label3D = _alerts.get(t.id)
		if l == null:
			l = Label3D.new()
			l.fixed_size = true
			l.pixel_size = 0.00062
			l.font_size = 30
			l.outline_size = 10
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.render_priority = 5
			add_child(l)
			_alerts[t.id] = l
		l.text = alert_label(alert_mode, ctx.trouble_text(t))
		l.font_size = 46 if alert_mode == "symbol" else 30
		var col := trouble_color(t.kind)
		l.modulate = Color(col.r, col.g, col.b, pulse)
		l.position = Vector3(t.x, 3.4 if t.what == "instance" else (5.4 if t.what == "rela" else 2.4), t.y)
	for id in _alerts.keys():
		if not seen.has(id):
			_alerts[id].queue_free()
			_alerts.erase(id)

func animate(dt: float, frac: float) -> void:
	if grid == null:
		return
	_update_alerts(dt)
	_ensure_cache()
	var now := Time.get_ticks_msec() / 1000.0
	# På håll är en vara ett par bildpunkter och rör sig mindre än en bildpunkt per bild. Då turas maskinerna
	# och varorna om, varannan bild var: det syns inte, och en stor fabrik kostar hälften så mycket att rita.
	if _drill_mats.has("noel"):
		_drill_mats["noel"].albedo_color = lamp_color("noel", false, now) # blinkar, som containerns list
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
	var ax0 := view_rect.position.x - 3.0
	var ay0 := view_rect.position.y - 3.0
	var ax1 := view_rect.end.x + 3.0
	var ay1 := view_rect.end.y + 3.0
	for a in _anim:
		var e: Dictionary = a[0]
		if acull and (e.x > ax1 or e.y > ay1 or e.x + int(e.get("w", 1)) < ax0 or e.y + int(e.get("h", 1)) < ay0):
			continue
		var p: Dictionary = a[2]
		_update_fx(e)
		match e.kind:
			"drill":
				var head: Node3D = p.head
				if head:
					head.rotation.y += dt * 6.0 * e.util
					head.position.y = 0.05 * sin(now * 11.0) * e.util
				var dring: MeshInstance3D = p.get("ring")
				if dring:
					if dring.visible != far_view:
						dring.visible = far_view
					if far_view:
						var dst := drill_status(e)
						if p.get("st") != dst:
							p["st"] = dst
							dring.material_override = _drill_mat(dst)
			"power":
				if e.ptype == "vind":
					var rotor: Node3D = p.get("rotor")
					if rotor:
						rotor.rotate_object_local(Vector3(0, 0, 1), dt * (2.2 + hash(e.id) % 7 * 0.1))
				elif e.ptype in B.BURNERS or e.ptype == "biokraft":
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
					if fk != "":
						var fcol: Color = B.FLUIDS[fk].color
						fnode.material_override.albedo_color = fcol
						fnode.material_override.emission = fcol
						if e.vt == "tank":
							var lvl: float = clampf(float(e.fl) / float(fd.cap), 0.02, 1.0)
							fnode.scale.y = lerpf(fnode.scale.y, lvl, minf(1.0, dt * 3.0))
							fnode.position.y = 0.25 + 0.7 * fnode.scale.y
				var fsp: Node3D = p.get("spin")
				if fsp and e.get("st", "") == "work":
					fsp.rotation.y += dt * 5.0
				var arms: Array = p.get("arms", [])
				if not arms.is_empty() and arms[0] != null and p.rev != grid.rev:
					p.rev = grid.rev
					for i in 4:
						var ao = grid.at(e.x + DX[i], e.y + DY[i])
						arms[i].visible = ao != null and (ao.kind == "vatska" or (ao.kind == "power" and ao.ptype == "biokraft"))
			"rela":
				var on: bool = ctx == null or ctx.relay_online(e)
				var dish: Node3D = p.get("dish")
				if dish and on:
					dish.rotate_object_local(Vector3.UP, dt * 0.65)
				var rlm: StandardMaterial3D = lamp_mats.get(e.id)
				if rlm:
					var col := Color("4ce8ff") if on else lamp_color("noel", false, now)
					rlm.albedo_color = col
					rlm.emission = col
			"machine":
				var spin: Node3D = p.spin
				var working: bool = e.status == "work"
				if spin:
					if working:
						spin.rotate_object_local(Vector3.UP, dt * (2.5 if e.mtype == "montering" else 8.0))
				if e.mtype == "press":
					var ram: Node3D = p.get("ram")
					if ram:
						ram.position.y = (0.75 - 0.25 * abs(sin(now * 5.0))) if working else 0.75
				var lm: StandardMaterial3D = lamp_mats.get(e.id)
				if lm:
					var col := _status_color(e.status)
					lm.albedo_color = col
					lm.emission = col
				var warn: Label3D = p.get("warn")
				if warn:
					var txt := stuck_text(e)
					warn.visible = txt != ""
					if txt != "" and warn.text != txt:
						warn.text = txt
			"sink":
				if e.role == "depot":
					var dl: Label3D = p.get("count")
					if dl:
						dl.visible = not (far_view and is_world)
						if dl.visible:
							var dt_txt := B.t("Storage %d") % Grid.inv_total(e)
							if dl.text != dt_txt:
								dl.text = dt_txt
			"source":
				var fill: Node3D = p.fill
				var cnt: Label3D = p.count
				if e.role == "hatch" or e.role == "feeder":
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
				var col := lamp_color(st, e.flash > 0, now)
				var ring: Node3D = p.get("ring")
				if ring and ring.visible != far_view:
					ring.visible = far_view
					for ns in p.near:
						ns.visible = not far_view
				var col_new: bool = p.get("col") != col
				p["col"] = col
				if m and col_new:
					m.albedo_color = col
					m.emission = col
				if far_view:
					var rmat: StandardMaterial3D = ring_mats.get(e.id)
					if rmat and (col_new or not p.get("ringed", false)):
						rmat.albedo_color = col
				p["ringed"] = far_view
				var lbl: Label3D = p.label
				# skyltens text sätts ihop några gånger i sekunden, inte i varje bild
				if lbl and (_lod_k + int(e.id)) % 6 == 0:
					var mdef = ctx.get_module(e.module_id)
					var txt := "%s v%d" % [B.tname(mdef.name) if mdef else "?", e.version]
					if e.pending != null:
						txt += " → v%d (%s)" % [e.pending, B.t("waiting for material") if e.flow.reason == "väntar på material" else B.t("upgrading")]
					elif e.stale:
						txt += B.t(" · no room for the new version")
					else:
						txt += " · " + {"work": B.t("working"), "starve": B.t("waiting for ") + B.item_name(e.flow.reason).to_lower(), "block": B.t("output full"), "noel": B.t("no power")}.get(st, st)
					if far_view and is_world:
						txt = B.tname(mdef.name) if mdef else "?" # på håll bara namnet: listen runt taket visar läget
					if lbl.text != txt:
						lbl.text = txt
				var body: Node3D = p.inner
				if body:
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
		"noel": return Color("3a3d44")
	return Color("8a8f99")

var _counts := {}
var _slots := {} # vara -> [dess MultiMesh, hur många som får plats, hur många som lagts ut i den här bilden]
var _lod_k := 0
var _lod_dt := 0.0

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
	# varor utanför bilden ritas inte: i en stor fabrik syns bara en del av banden åt gången.
	# `margin` är rutor utanför bilden som tas med när varorna inte läggs ut i varje bild.
	var cull := view_rect.size.x > 0.0
	var x0 := floori(view_rect.position.x) - margin
	var y0 := floori(view_rect.position.y) - margin
	var x1 := ceili(view_rect.end.x) + margin
	var y1 := ceili(view_rect.end.y) + margin
	for b in _belts:
		var e: Dictionary = b[0]
		var item = e.item
		if item == null:
			continue
		if cull and (b[2] < x0 or b[2] > x1 or b[3] < y0 or b[3] > y1):
			continue
		if n >= cap:
			break
		var t: float = minf(grid.belt_prog(e) + frac, bs) / bs
		var tr: Transform3D
		if b[1] == 0:
			tr = Transform3D(b[6], b[4] + b[5] * (t - 0.5))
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
	for e in _others:
		if n >= cap:
			break
		if cull and (e.x < x0 or e.x > x1 or e.y < y0 or e.y > y1):
			continue
		if e.kind == "bridge":
			for k in 2:
				var l = e.lanes[k]
				if l == null:
					continue
				var t: float = minf(l.prog + frac, bs) / bs
				var h := 0.58 if k == 1 else 0.18
				var pos := cell_center(e.x, e.y) + Vector3(DX[l.dir], 0, DY[l.dir]) * (t - 0.5)
				_set_item(mm, n, pos + Vector3(0, h, 0), l.item, rot_y(l.dir))
				n += 1
		elif e.item != null:
			_set_item(mm, n, cell_center(e.x, e.y) + Vector3(0, 0.5, 0), e.item, 0.0)
			n += 1
	mm.visible_instance_count = _counts.get("_box", 0)
	for sl1 in slots.values():
		sl1[0].visible_instance_count = sl1[2]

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
				pos = cell_center(e.x, e.y) + Vector3(0, 0.24, 0)
				col = Color(1, 0.9, 0.35, 1)
			"splitter", "sorter":
				pos = cell_center(e.x, e.y) + Vector3(0, 0.55, 0)
			"machine", "drill":
				var oc := Grid.machine_output_cell(e)
				pos = cell_center(oc.x, oc.y) - Vector3(DX[r], 0, DY[r]) * 0.45 + Vector3(0, 0.35, 0)
				col = Color(0.4, 1, 0.6)
			"sink":
				if e.role != "depot":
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
		am.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rot_y(r)).scaled(Vector3(1.2, 1, 1.2)), pos))
		am.set_instance_color(n, col)
		n += 1
	am.visible_instance_count = n

func set_visible_ports(v: bool) -> void:
	hide_ports = not v
	for e in grid.entities:
		if (e.kind == "source" or e.kind == "sink") and nodes.has(e.id):
			nodes[e.id].visible = v

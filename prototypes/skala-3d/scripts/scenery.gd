extends Node3D
## Växtligheten på marken: gräs, blommor, buskar, småträd, stubbar, timmer och lösa stenar.
## Världen är för stor för att allt ska finnas på en gång, så marken är delad i bitar om CHUNK × CHUNK rutor.
## Bitarna runt det kameran ser byggs, och de som hamnat långt bort tas bort igen.
## Allt räknas fram ur rutans koordinater, så samma ruta ser likadan ut varje gång.
## Det som växer på en ruta göms när något byggs där, och gubben går rakt igenom det.

const B = preload("res://scripts/sim/balance.gd")
const Game = preload("res://scripts/sim/game.gd")
const Models = preload("res://scripts/models.gd")
const Meadow = preload("res://scripts/meadow.gd")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const ROCK_SHADER := preload("res://shaders/rock.gdshader")
const Shapes = preload("res://scripts/shapes.gd")

const CHUNK := 32
const EDGE := 6 # så långt utanför den byggbara världen växer gräset
const LOAD_MARGIN := 14.0 # rutor utanför bilden som byggs i förväg
const DROP_MARGIN := 80.0 # så långt utanför bilden får en bit ligga kvar
const BUDGET_USEC := 700 # bara montering av redan beräknade bitar under färd
const PREFETCH := 2

## Den gamla världen: där växer det som det alltid har gjort. Skogen och ängarna finns bara i de nya markerna.
const OLD := Rect2i(-104, -48, 160, 132)
const GRASS_A := Color("507443")
const GRASS_B := Color("94a354")
const ROCK_LOW := Color("756f70")
const ROCK_HIGH := Color("bcbcb1")
const MOSS := Color("637942")
const FLOWERS := [Color("ffcc47"), Color("f6f1dc"), Color("fbf6ed"), Color("ad94d7")]

var game # Game
var chunks := {} # Vector2i -> {"nodes": [...], "cells": {ruta: [[mm, index, transform]]}, "hidden": {ruta: [platser]}, "trees": {ruta: [mm, index, plats]}, "stumps": {ruta: nod}}
var _resync := false # efter ett nytt spel eller en laddning: stäm av vilka träd som är fällda
var _grass_mat: ShaderMaterial
var _meadow := {}
var _water_mat: ShaderMaterial
var _rock_mat: ShaderMaterial
var _rev := -1
var _grid = null
var _first := true
var _job = null # biten som monteras just nu
var _pending := {} # nyckel -> [arbetsnummer, bit]. Läs biten först när arbetet är klart.
var _ore := {} # kopia av malmfälten, oberoende av spelet som är laddat

func _ready() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = GRASS_SHADER
	# alla växtmodeller byggs vid start. Annars byggs de första gången de behövs, mitt under en färd, och det hackar.
	for nm in Shapes.PLANTS:
		Models.mesh_of(nm)
	for kind in ["grass", "flower", "reed"]:
		_meadow[kind] = Meadow.build(kind)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	# kornig sten på bergen, lagd på från tre håll i världens mått, och gräs längst ner (rock.gdshader)
	_rock_mat = ShaderMaterial.new()
	_rock_mat.shader = ROCK_SHADER
	_rock_mat.set_shader_parameter("rock_tex", Shapes._surface("rock")[0])

func bind_tracks(tracks) -> void:
	tracks.bind_material(_grass_mat)

## Ny värld (nytt spel, laddning, nätspel): bitarna står kvar, men det som är dolt räknas om.
func reset(g) -> void:
	game = g
	_ore = g.ore.duplicate()
	# Första anropet bygger ett gemensamt register. Gör det på huvudtråden.
	Game.keep_clear(0, 0)
	_rev = -1
	_grid = null
	_resync = true

static func noise(x: float, y: float, scale: float, seed: int) -> float:
	return Game.noise(x, y, scale, seed)

## Marken på rutan: "skog" (tät skog), "ang" (blomsteräng) eller "" (vanlig gräsmark).
## Den gamla världen är alltid vanlig gräsmark, och skogen tunnas ut mot dess kant.
static func biome(x: int, y: int) -> String:
	return Game.biome(x, y)

static func _bare(x: int, y: int, grow: int) -> bool:
	return B.GARAGE.grow(grow).has_point(Vector2i(x, y)) or (x >= 50 - grow and y >= 14 - grow and y < 22 + grow) or (x >= B.WORLD_X1 and y >= 22 and y < 26 + grow)

func _exit_tree() -> void:
	for task in _pending.values():
		WorkerThreadPool.wait_for_task_completion(task[0])
	_pending.clear()

func _in_range(cx: int, cy: int) -> bool:
	var x0 := cx * CHUNK
	var y0 := cy * CHUNK
	return x0 + CHUNK > B.WORLD_X0 - EDGE and x0 < B.WORLD_X1 + EDGE and y0 + CHUNK > B.WORLD_Y0 - EDGE and y0 < B.WORLD_Y1 + EDGE

## Kallas varje bild med rutorna kameran ser. En tom rektangel (bänken, ritbordet) ändrar ingenting.
func update(rect: Rect2, ahead := Vector2.ZERO) -> void:
	if game == null or rect.size.x <= 0.0:
		return
	if _resync:
		_resync = false
		for key in chunks:
			var k: Dictionary = chunks[key]
			for cc in k.trees:
				_apply_tree(k, cc)
	var want := rect.grow(LOAD_MARGIN)
	if ahead != Vector2.ZERO:
		want = want.merge(Rect2(want.position + ahead, want.size))
	var c0 := Vector2i(floori(want.position.x / CHUNK), floori(want.position.y / CHUNK))
	var c1 := Vector2i(floori(want.end.x / CHUNK), floori(want.end.y / CHUNK))
	var mid := rect.get_center() / CHUNK
	var todo := []
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cy)
			if not chunks.has(key) and _in_range(cx, cy) and (_job == null or _job.key != key):
				todo.append(key)
	if _first:
		# första gången byggs allt som syns på en gång
		for key in todo:
			_build(key)
		_first = false
	elif _job != null or not todo.is_empty() or not _pending.is_empty():
		_stream(todo, mid)
	var keep := rect.grow(DROP_MARGIN)
	for key in chunks.keys():
		if not keep.intersects(Rect2(key.x * CHUNK, key.y * CHUNK, CHUNK, CHUNK)):
			for node in chunks[key].nodes:
				node.queue_free()
			chunks.erase(key)
	_update_hidden()

## När kartan hoppar till en annan plats kan en gammal beräkning pågå.
## Låt den bli klar, men bygg inga noder om platsen har lämnats.
func _stream(todo: Array, mid: Vector2) -> void:
	for key in _pending.keys():
		if not todo.has(key) and WorkerThreadPool.is_task_completed(_pending[key][0]):
			WorkerThreadPool.wait_for_task_completion(_pending[key][0])
			_pending.erase(key)
	var center := mid - Vector2(0.5, 0.5)
	todo.sort_custom(func(a, b): return Vector2(a).distance_squared_to(center) < Vector2(b).distance_squared_to(center))
	for key in todo:
		if _pending.has(key):
			var task: Array = _pending[key]
			if _job == null and WorkerThreadPool.is_task_completed(task[0]):
				WorkerThreadPool.wait_for_task_completion(task[0])
				_job = task[1]
				_pending.erase(key)
		elif _pending.size() < PREFETCH:
			var chunk := _start(key)
			var id := WorkerThreadPool.add_task(_prepare.bind(chunk, _ore), false, "Skala landskap")
			_pending[key] = [id, chunk]
	var t0 := Time.get_ticks_usec()
	while _job != null and Time.get_ticks_usec() - t0 < BUDGET_USEC:
		if _step(_job):
			_job = null

## Bygger en hel bit på en gång.
func _build(key: Vector2i) -> void:
	var job := _start(key)
	_prepare(job, _ore)
	while not _step(job):
		pass

func _start(key: Vector2i) -> Dictionary:
	var x_lo := maxi(key.x * CHUNK, B.WORLD_X0 - EDGE)
	var x_hi := mini(key.x * CHUNK + CHUNK, B.WORLD_X1 + EDGE)
	var y_lo := maxi(key.y * CHUNK, B.WORLD_Y0 - EDGE)
	var y_hi := mini(key.y * CHUNK + CHUNK, B.WORLD_Y1 + EDGE)
	var area := Rect2i(x_lo, y_lo, x_hi - x_lo, y_hi - y_lo)
	return {"key": key, "area": area, "kinds": [], "bio": {}, "meshes": [],
		# Berget och växtligheten använder hörn. Strandnätet följer rutornas mittpunkter.
		"hill": PackedFloat32Array(), "lake": PackedFloat32Array(), "shore": PackedFloat32Array(),
		# bara bitarna vid garaget och lastkajen behöver fråga efter betongen
		"base": area.intersects(B.GARAGE.grow(2)) or area.intersects(Rect2i(48, 12, 100, 12)),
		"old": OLD.grow(10).encloses(area),
		"lists": {"grass": [], "flower": [], "reed": [], "bush": [], "tree": [], "birch": [], "stump": [], "logs": [], "rock": [], "tree_big": [], "birch_big": []},
		"ch": {"nodes": [], "cells": {}, "hidden": {}, "trees": {}, "stumps": {}}}

## Samma beräkning vid start och under färd. Arbetaren äger alla arrayer
## som skrivs här. Den läser aldrig scenträdet, material eller spelvärlden.
static func _prepare(job: Dictionary, ore: Dictionary) -> void:
	var area: Rect2i = job.area
	_rows(job, ore)
	if not job.old:
		_corner_row(job, area.end.y)
		_terrain_mesh(job, true)
		_terrain_mesh(job, false)
	for kind in job.lists:
		if not job.lists[kind].is_empty():
			job.kinds.append(kind)

## Bara huvudtråden skapar och monterar resurser. Stäm av de senaste
## byggena och fällningarna innan hela biten visas tillsammans.
func _step(job: Dictionary) -> bool:
	if not job.meshes.is_empty():
		var data: Array = job.meshes.pop_front()
		_mount_land(job, data[0], data[1])
		return false
	if not job.kinds.is_empty():
		_plant(job, job.kinds.pop_back())
		return false
	var ch: Dictionary = job.ch
	chunks[job.key] = ch
	# fällda träd först, så att det som sedan göms under byggnader sparas som det ska se ut
	for cc in ch.trees:
		if game.felled.has(cc):
			_apply_tree(ch, cc)
	var idx: Dictionary = game.world.index()
	for cc in ch.cells:
		if idx.has(cc):
			_set_hidden(ch, cc, true)
	for node in ch.nodes:
		node.visible = true
	return true

## Bergets och vattnets fält i hörnen på rad y (hörnet uppe till vänster på varje ruta, plus ett sist).
static func _corner_row(job: Dictionary, y: int) -> void:
	var area: Rect2i = job.area
	var hill: PackedFloat32Array = job.hill
	var lake: PackedFloat32Array = job.lake
	var shore: PackedFloat32Array = job.shore
	for x in range(area.position.x, area.end.x + 1):
		# Berget och sjön behöver bara mäta avståndet till malmfälten en gång per hörn.
		var clearance := Game.keep_clear(x, y)
		hill.append(Game.hill_field(x, y, clearance))
		# Växtplaceringen måste använda exakt samma hörnvärden som Game.plant_kind.
		var water := Game.lake_field(x, y, clearance)
		lake.append(water)
		# Sjön använder i stället samma provpunkter som terrängen och pumpen.
		# Långt från stranden är djupfärgen konstant och vi slipper ett extra brusprov.
		if absf(water) < 0.16:
			water = Game.lake_field(x + 0.5, y + 0.5)
			# Lite marginal för krusningarna i shadern även i mycket smala sund.
			water = maxf(water, 0.0025) if water > 0 else minf(water, -0.0025)
		shore.append(water)
	job.shore = shore
	job.hill = hill
	job.lake = lake

const SHORE_FIELD := -0.07 # så långt under noll i vattenfältet som nätet går: plats för strandremsan

## Berget eller vattnet i biten som ett nät. Bara rutor där fältet når över noll i något hörn får yta.
## Berget klipps längs linjen där fältet är noll, så att foten följer bergets form och inte rutorna,
## och hörnen får mjuka normaler ur höjderna runt om.
static func _terrain_mesh(job: Dictionary, is_hill: bool) -> void:
	var area: Rect2i = job.area
	var f: PackedFloat32Array = job.hill if is_hill else job.shore
	var w: int = area.size.x + 1
	# vattnets nät går en bit upp på land: där ritar det stranden (se water.gdshader)
	var edge: float = 0.0 if is_hill else SHORE_FIELD
	var hw: int = w + 2
	var any := false
	for v in f:
		if v > edge:
			any = true
			break
	if not any:
		return
	var hs := PackedFloat32Array()
	# Ta med grannarnas höjder så att normalerna stämmer över skarven.
	if is_hill:
		hs.resize(hw * (area.size.y + 3))
		for j in range(-1, area.size.y + 2):
			for i in range(-1, w + 1):
				var x: float = area.position.x + i
				var y: float = area.position.y + j
				var ff: float = f[j * w + i] if i >= 0 and i < w and j >= 0 and j <= area.size.y else Game.hill_field(x, y)
				hs[(j + 1) * hw + i + 1] = _rough(x, y, ff)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in area.size.y:
		for i in area.size.x:
			var k: int = j * w + i
			var f00: float = f[k]
			var f10: float = f[k + 1]
			var f01: float = f[k + w]
			var f11: float = f[k + w + 1]
			if f00 <= edge and f10 <= edge and f01 <= edge and f11 <= edge:
				continue
			var x: float = area.position.x + i
			var y: float = area.position.y + j
			if not is_hill:
				# Hörnen ligger över rutornas mitt. UV.y gör interpoleringen bilinjär
				# över hela fyrhörningen så att de två trianglarnas diagonal försvinner.
				var p00 := Vector3(x + 0.5, 0.035, y + 0.5)
				var p10 := p00 + Vector3.RIGHT
				var p01 := p00 + Vector3.BACK
				var p11 := p10 + Vector3.BACK
				var cross_term := f10 + f01 - f00 - f11
				verts.append(p00)
				verts.append(p10)
				verts.append(p11)
				verts.append(p00)
				verts.append(p11)
				verts.append(p01)
				for depth in [f00, f10, f11, f00, f11, f01]:
					uvs.append(Vector2(depth, cross_term))
					norms.append(Vector3.UP)
				continue
			# hörnen: [plats, normal, fält]
			var c00 := _hill_corner(hs, hw, i, j, x, y, f00)
			var c10 := _hill_corner(hs, hw, i + 1, j, x + 1, y, f10)
			var c01 := _hill_corner(hs, hw, i, j + 1, x, y + 1, f01)
			var c11 := _hill_corner(hs, hw, i + 1, j + 1, x + 1, y + 1, f11)
			for tri in [[c00, c10, c11], [c00, c11, c01]]:
				# klipp trekanten mot linjen där fältet är noll
				var poly := []
				for q in 3:
					var a: Array = tri[q]
					var b: Array = tri[(q + 1) % 3]
					if a[2] > 0.0:
						poly.append(a)
					if (a[2] > 0.0) != (b[2] > 0.0):
						var t: float = a[2] / (a[2] - b[2])
						var pp: Vector3 = (a[0] as Vector3).lerp(b[0], t)
						pp.y = 0.0
						poly.append([pp, ((a[1] as Vector3).lerp(b[1], t) + Vector3.UP * 0.6).normalized(), 0.0])
				for q in range(1, poly.size() - 1):
					for c in [poly[0], poly[q], poly[q + 1]]:
						var v: Vector3 = c[0]
						var n: Vector3 = c[1]
						verts.append(v)
						norms.append(n)
						uvs.append(Vector2(c[2], 0.0))
						cols.append(_rock_color(v, n))
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	if is_hill:
		arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	job.meshes.append([is_hill, arr])

func _mount_land(job: Dictionary, is_hill: bool, arr: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _rock_mat if is_hill else _water_mat
	if not is_hill:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	job.ch.nodes.append(mi)

## Ett hörn på berget: plats, mjuk normal (ur höjderna i grannhörnen) och fältet.
static func _hill_corner(hs: PackedFloat32Array, hw: int, i: int, j: int, x: float, y: float, f: float) -> Array:
	var k: int = (j + 1) * hw + i + 1
	var n := Vector3(hs[k - 1] - hs[k + 1], 2.0, hs[k - hw] - hs[k + hw]).normalized()
	return [Vector3(x, hs[k], y), n, f]

## Stenens ton i ett hörn (linjär färg, till rock.gdshader): ljusare högre upp, mossa på flacka hyllor.
static func _rock_color(v: Vector3, n: Vector3) -> Color:
	var col := ROCK_LOW.lerp(ROCK_HIGH, clampf((v.y - 2.5) / 6.0, 0.0, 1.0))
	var flat := clampf((n.y - 0.86) / 0.1, 0.0, 1.0)
	var moss := flat * clampf(Game.noise(v.x, v.z, 5.0, 112) * 2.2 - 0.5, 0.0, 1.0)
	return col.lerp(MOSS, 0.6 * moss).srgb_to_linear()

## Bergets höjd i ett hörn. Lite ojämnhet, i mjuka vågor, så att sluttningarna inte blir släta.
static func _rough(x: float, y: float, f: float) -> float:
	if f <= 0.0:
		return 0.0
	return Game.hill_height(f) * (0.84 + 0.2 * Game.noise(x, y, 2.6, 111) + 0.12 * Game.hash01(int(x), int(y), 111))

static func _rows(job: Dictionary, ore: Dictionary) -> void:
	var lists: Dictionary = job.lists
	var area: Rect2i = job.area
	var base: bool = job.base
	var old: bool = job.old
	var bios: Dictionary = job.bio
	for y in range(area.position.y, area.end.y):
		if not old:
			_corner_row(job, y)
		for x in range(area.position.x, area.end.x):
			var cc := Vector2i(x, y)
			if ore.has(cc) or (base and _bare(x, y, 1)):
				continue
			var reed := false
			if not old:
				# Vanliga landväxter undviker vatten, berg och branta sluttningar.
				var k: int = (y - area.position.y) * (area.size.x + 1) + x - area.position.x
				var hill: PackedFloat32Array = job.hill
				var lake: PackedFloat32Array = job.lake
				# Kaveldun i korta bestånd i vattnet. Använd samma djup som
				# strandnätet, så att ingen ny terrängfråga behövs i varje ruta.
				var depth: float = job.shore[k]
				if depth > 0.003 and depth < 0.019 and Game.hash01(x >> 2, y >> 2, 79) < 0.76 \
						and Game.hash01(x, y, 80) < 0.74 and Game.terrain_at(x, y) == "vatten":
					lists.reed.append(cc)
					reed = true
				if hill[k] > -0.012 or hill[k + 1] > -0.012 or lake[k] > -0.004 or lake[k + 1] > -0.004:
					continue
			var bio := ""
			if not old:
				# marken ändras långsamt: den räknas ut en gång per 4 × 4 rutor
				var bk := Vector2i(x >> 2, y >> 2)
				if bios.has(bk):
					bio = bios[bk]
				else:
					bio = biome(bk.x * 4 + 2, bk.y * 4 + 2)
					bios[bk] = bio
			var snowy: bool = not old and Game.snow(x + 0.5, y + 0.5) > 0.4 # i snön växer varken gräs eller blommor
			if not snowy and not reed:
				var patch := Game.hash01(x >> 2, y >> 2, 42)
				if Game.hash01(x, y, 41) < 0.08 + patch * 0.41:
					lists.grass.append(cc)
				var flowers := 0.19 if bio == "ang" else 0.027
				if Game.hash01(x, y, 78) < flowers * (3.4 if patch > 0.79 else 0.24):
					lists.flower.append(cc)
			if not B.in_world(x, y) or (base and _bare(x, y, 2)):
				continue
			var h := Game.hash01(x, y, 71)
			if bio == "skog":
				# tät skog med fullvuxna träd, och undervegetation emellan
				if h < 0.14:
					lists.tree_big.append(cc)
				elif h < Game.TREE_LIMIT:
					lists.birch_big.append(cc)
				elif h < 0.3:
					pass # gläntor mellan träden
				elif h < 0.38:
					lists.bush.append(cc)
				elif h < 0.4:
					lists.stump.append(cc)
				elif h < 0.415:
					lists.logs.append(cc)
				elif h < 0.43:
					lists.rock.append(cc)
				continue
			if h >= 0.108 and h <= 0.984:
				continue # det vanligaste: ingenting växer här
			if h > 0.984:
				lists.rock.append(cc)
				continue
			# tätare i dungar: ett långsamt brus avgör var det växer mycket
			var k := 1.0 + (2.6 if Game.hash01(floori(x / 9.0), floori(y / 9.0), 72) > 0.7 else 0.0)
			if h < 0.012 * k:
				lists.bush.append(cc)
			elif h < 0.019 * k:
				lists.tree.append(cc)
			elif h < 0.025 * k:
				lists.birch.append(cc)
			elif h < 0.028 * k:
				lists.stump.append(cc)
			elif h < 0.030 * k:
				lists.logs.append(cc)

## Modellerna för varje sorts växt: [andel upp till, modell]. Rutan avgör vilken variant som står där.
const VARIANTS := {
	"tree": [[0.42, "trad_gran_a"], [0.78, "trad_gran_b"], [0.95, "trad_tall"], [1.0, "trad_torr"]],
	"birch": [[0.45, "trad_bjork_a"], [0.75, "trad_bjork_b"], [1.0, "trad_lov"]],
	"bush": [[0.65, "vaxt_buske"], [1.0, "vaxt_barbuske"]],
	"stump": [[1.0, "vaxt_stubbe"]],
	"logs": [[1.0, "vaxt_timmer"]],
	"rock": [[0.5, "sten_a"], [1.0, "sten_b"]],
}

## Sätter ut en sorts växter i biten, en MultiMesh per variant.
func _plant(job: Dictionary, kind: String) -> void:
	var vars = VARIANTS.get(kind.trim_suffix("_big"), null)
	if vars == null:
		_plant_as(job, kind, kind, job.lists[kind])
		return
	var split := {}
	for cc in job.lists[kind]:
		var h := Game.hash01(cc.x, cc.y, 75)
		for v in vars:
			if h < v[0]:
				if not split.has(v[1]):
					split[v[1]] = []
				split[v[1]].append(cc)
				break
	for model in split:
		_plant_as(job, kind, model, split[model])

func _plant_as(job: Dictionary, kind: String, model: String, cells: Array) -> void:
	var ch: Dictionary = job.ch
	var grassy := _meadow.has(kind)
	var per := 1 if kind == "flower" or not grassy else 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = grassy
	mm.mesh = _meadow[kind] if grassy else Models.mesh_of(model)
	mm.instance_count = cells.size() * per
	var sc0 := 0.8
	var sc1 := 0.6
	if kind == "tree" or kind == "birch":
		sc0 = 0.56; sc1 = 0.36 # småträd nära fabriken, höga träd i skogen
	elif kind.ends_with("_big"):
		sc0 = 0.9; sc1 = 0.8
	elif kind == "rock":
		sc1 = 0.9
	var i := 0
	for cc in cells:
		var at: Array = ch.cells.get(cc, [])
		if at.is_empty():
			ch.cells[cc] = at
		for j in per:
			var t: Transform3D
			if grassy:
				var h1 := Game.hash01(cc.x * 3 + j, cc.y, 43)
				var h2 := Game.hash01(cc.x, cc.y * 3 + j, 44)
				t = Transform3D(Basis(Vector3.UP, h1 * TAU).scaled(Vector3.ONE * (0.76 + h2 * 0.52)), Vector3(cc.x + 0.18 + h1 * 0.64, 0, cc.y + 0.18 + h2 * 0.64))
				var tint := GRASS_A.lerp(GRASS_B, h2)
				if kind == "flower":
					tint = FLOWERS[int(Game.hash01(cc.x >> 2, cc.y >> 2, 91) * 4) % 4]
					tint.a = 0.0 # kronbladens färg, stjälken förblir grön
				mm.set_instance_color(i, tint.srgb_to_linear())
			else:
				var h1 := Game.hash01(cc.x, cc.y, 73)
				var h2 := Game.hash01(cc.x, cc.y, 74)
				var pos := Game.plant_offset(cc.x, cc.y, h1, h2)
				t = Transform3D(Basis(Vector3.UP, h1 * TAU).scaled(Vector3.ONE * (sc0 + h2 * sc1)), Vector3(pos.x, 0, pos.y))
			mm.set_instance_transform(i, t)
			if kind in Game.TREE_KINDS:
				ch.trees[cc] = [mm, i, t]
			# det som växer på rutan: MultiMesh och index, parvis. Platsen läses ur MultiMeshen när det ska gömmas.
			at.append(mm)
			at.append(i)
			i += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if grassy:
		mmi.material_override = _grass_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 85.0 # gräs och blommor ritas inte när kameran är långt bort
	mmi.visible = false
	add_child(mmi)
	ch.nodes.append(mmi)

# ---------- träd som huggs ----------

func _chunk_of(cc: Vector2i):
	return chunks.get(Vector2i(floori(float(cc.x) / CHUNK), floori(float(cc.y) / CHUNK)), null)

## Trädet på rutan står eller är fällt, efter vad spelet säger. Ett fällt träd lämnar en stubbe.
func _apply_tree(ch: Dictionary, cc: Vector2i) -> void:
	var tr: Array = ch.trees[cc]
	var down: bool = game.felled.has(cc)
	if down == ch.stumps.has(cc):
		return
	var base: Transform3D = tr[2]
	if down:
		tr[0].set_instance_transform(tr[1], base.scaled_local(Vector3.ZERO))
		var st := MeshInstance3D.new()
		st.mesh = Models.mesh_of("vaxt_stubbe")
		var sc := clampf(base.basis.get_scale().x * 0.75, 0.45, 1.1)
		st.transform = Transform3D(Basis(Vector3.UP, base.basis.get_euler().y).scaled(Vector3(sc, sc * 0.8, sc)), base.origin)
		add_child(st)
		ch.nodes.append(st)
		ch.stumps[cc] = st
	else:
		tr[0].set_instance_transform(tr[1], base)
		var st: Node = ch.stumps[cc]
		ch.nodes.erase(st)
		st.queue_free()
		ch.stumps.erase(cc)

## Ett yxhugg: trädet skakar till.
func shake_tree(cc: Vector2i) -> void:
	var ch = _chunk_of(cc)
	if ch == null or not ch.trees.has(cc) or ch.stumps.has(cc):
		return
	var tr: Array = ch.trees[cc]
	var mm: MultiMesh = tr[0]
	var i: int = tr[1]
	var base: Transform3D = tr[2]
	var axis := Vector3(1, 0, 0).rotated(Vector3.UP, Game.hash01(cc.x, cc.y, int(Time.get_ticks_msec()) % 97) * TAU)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		if not game.felled.has(cc):
			var a := sin(v * TAU * 2.5) * (1.0 - v) * 0.07
			mm.set_instance_transform(i, Transform3D(Basis(axis, a) * base.basis, base.origin)), 0.0, 1.0, 0.35)

## Trädet har fällts (eller vuxit upp igen): visa det. `from` är varifrån det höggs, så att det faller bort från gubben.
func tree_changed(cc: Vector2i, from = null) -> void:
	var ch = _chunk_of(cc)
	if ch == null or not ch.trees.has(cc):
		return
	var was_up: bool = not ch.stumps.has(cc)
	var tr: Array = ch.trees[cc]
	_apply_tree(ch, cc)
	if not (was_up and game.felled.has(cc)):
		if not game.felled.has(cc):
			# ett nytt träd skjuter upp ur stubben
			var mm: MultiMesh = tr[0]
			var gi: int = tr[1]
			var gb: Transform3D = tr[2]
			var tg := create_tween()
			tg.tween_method(func(v: float):
				if not game.felled.has(cc):
					mm.set_instance_transform(gi, gb.scaled_local(Vector3.ONE * v)), 0.05, 1.0, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	# en lös kopia av trädet välter och sjunker undan
	var base: Transform3D = tr[2]
	var dir := Vector3(1, 0, 0)
	if from != null:
		var d := Vector3(base.origin.x - from.x, 0, base.origin.z - from.y)
		if d.length() > 0.05:
			dir = d.normalized()
	var axis := Vector3.UP.cross(dir).normalized()
	var piv := Node3D.new()
	piv.position = base.origin
	var mi := MeshInstance3D.new()
	mi.mesh = tr[0].mesh
	mi.transform = Transform3D(base.basis, Vector3.ZERO)
	piv.add_child(mi)
	add_child(piv)
	var tw := create_tween()
	tw.tween_method(func(v: float): piv.basis = Basis(axis, v), 0.0, 1.48, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float): piv.basis = Basis(axis, v), 1.48, 1.4, 0.12)
	tw.tween_method(func(v: float): piv.basis = Basis(axis, v), 1.4, 1.5, 0.1)
	tw.tween_interval(0.5)
	tw.tween_property(piv, "position:y", -1.2, 0.9)
	tw.tween_callback(piv.queue_free)

func _set_hidden(ch: Dictionary, cc: Vector2i, hide: bool) -> void:
	if ch.hidden.has(cc) == hide:
		return
	var at: Array = ch.cells[cc]
	if hide:
		# platserna sparas, så att de kan ställas tillbaka när rutan blir fri
		var saved := []
		for i in range(0, at.size(), 2):
			var t: Transform3D = at[i].get_instance_transform(at[i + 1])
			saved.append(t)
			at[i].set_instance_transform(at[i + 1], t.scaled_local(Vector3.ZERO))
		ch.hidden[cc] = saved
	else:
		var saved: Array = ch.hidden[cc]
		for i in range(0, at.size(), 2):
			at[i].set_instance_transform(at[i + 1], saved[i / 2])
		ch.hidden.erase(cc)

func _touch_cell(cc: Vector2i, idx: Dictionary) -> void:
	var ch = chunks.get(Vector2i(floori(float(cc.x) / CHUNK), floori(float(cc.y) / CHUNK)), null)
	if ch != null and ch.cells.has(cc):
		_set_hidden(ch, cc, idx.has(cc))

## Göm det som växer under det som står i världen. Efter ett bygge eller en rivning rörs bara de rutorna.
func _update_hidden() -> void:
	var grid = game.world
	if is_same(_grid, grid) and _rev == grid.rev:
		return
	var ch = grid.changes_since(_rev) if is_same(_grid, grid) else null
	_grid = grid
	_rev = grid.rev
	var idx: Dictionary = grid.index()
	if ch != null:
		for c in ch:
			for y in range(c[2], c[2] + c[4]):
				for x in range(c[1], c[1] + c[3]):
					_touch_cell(Vector2i(x, y), idx)
		return
	for key in chunks:
		var k: Dictionary = chunks[key]
		for cc in k.cells:
			_set_hidden(k, cc, idx.has(cc))

## För tester och mätning: antal bitar och antal instanser som finns just nu.
func stats() -> Dictionary:
	var n := 0
	for key in chunks:
		for node in chunks[key].nodes:
			if node is MultiMeshInstance3D:
				n += node.multimesh.instance_count
	return {"chunks": chunks.size(), "instances": n}

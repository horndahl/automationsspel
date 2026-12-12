extends RefCounted
## Modeller från Blender-skriptet (models/*.glb) och delade material.

const BELT_SHADER := preload("res://shaders/belt.gdshader")
const Shapes = preload("res://scripts/shapes.gd")
const SCENES := {
	"player": preload("res://models/player.glb"),
	"drill": preload("res://models/drill.glb"),
	"belt": preload("res://models/belt.glb"),
	"belt_curve_r": preload("res://models/belt_curve_r.glb"),
	"belt_curve_l": preload("res://models/belt_curve_l.glb"),
	"bridge": preload("res://models/bridge.glb"),
	"container": preload("res://models/container.glb"),
	"hall": preload("res://models/hall.glb"),
	"workbench": preload("res://models/workbench.glb"),
	"dock": preload("res://models/dock.glb"),
	"ore_metall": preload("res://models/ore_metall.glb"),
	"ore_koppar": preload("res://models/ore_koppar.glb"),
	"ore_kisel": preload("res://models/ore_kisel.glb"),
	"rock": preload("res://models/rock.glb"),
	"tree": preload("res://models/tree.glb"),
	"item": preload("res://models/item.glb"),
	"arrow": preload("res://models/arrow.glb"),
	"press": preload("res://models/press.glb"),
	"dragverk": preload("res://models/dragverk.glb"),
	"ugn": preload("res://models/ugn.glb"),
	"montering": preload("res://models/montering.glb"),
	"splitter": preload("res://models/splitter.glb"),
	"sorter": preload("res://models/sorter.glb"),
	"hatch": preload("res://models/hatch.glb"),
	"store": preload("res://models/store.glb"),
	"item_metall": preload("res://models/item_metall.glb"),
	"item_koppar": preload("res://models/item_koppar.glb"),
	"item_kisel": preload("res://models/item_kisel.glb"),
	"item_plat": preload("res://models/item_plat.glb"),
	"item_trad": preload("res://models/item_trad.glb"),
	"item_wafer": preload("res://models/item_wafer.glb"),
	"item_motor": preload("res://models/item_motor.glb"),
	"item_ram": preload("res://models/item_ram.glb"),
	"item_kretskort": preload("res://models/item_kretskort.glb"),
	"item_sensor": preload("res://models/item_sensor.glb"),
	"item_servo": preload("res://models/item_servo.glb"),
	"item_sondmodul": preload("res://models/item_sondmodul.glb"),
	"ore_kol": preload("res://models/ore_kol.glb"),
	"smaltverk": preload("res://models/smaltverk.glb"),
	"item_kol": preload("res://models/item_kol.glb"),
	"item_folie": preload("res://models/item_folie.glb"),
	"item_grafit": preload("res://models/item_grafit.glb"),
	"item_kolfiber": preload("res://models/item_kolfiber.glb"),
	"item_stal": preload("res://models/item_stal.glb"),
	"item_tryckkarl": preload("res://models/item_tryckkarl.glb"),
	"birch": preload("res://models/birch.glb"),
	"bush": preload("res://models/bush.glb"),
	"stump": preload("res://models/stump.glb"),
	"logs": preload("res://models/logs.glb"),
	"crate": preload("res://models/crate.glb"),
	"barrel": preload("res://models/barrel.glb"),
	"pallet": preload("res://models/pallet.glb"),
	"lamp_post": preload("res://models/lamp_post.glb"),
	"fence": preload("res://models/fence.glb"),
	"shelf": preload("res://models/shelf.glb"),
	"forklift": preload("res://models/forklift.glb"),
	"car": preload("res://models/car.glb"),
	"power_pole": preload("res://models/power_pole.glb"),
	"power_vind": preload("res://models/power_vind.glb"),
	"power_kolkraft": preload("res://models/power_kolkraft.glb"),
	"rela": preload("res://models/rela.glb"),
	"pickaxe": preload("res://models/pickaxe.glb"),
	"cutter": preload("res://models/cutter.glb"),
	"truck": preload("res://models/truck.glb"),
	"launch_site": preload("res://models/launch_site.glb"),
	"rocket": preload("res://models/rocket.glb"),
	"dish": preload("res://models/dish.glb"),
	"turbine": preload("res://models/turbine.glb"),
	"grass": preload("res://models/grass.glb"),
	"flower": preload("res://models/flower.glb"),
}

## Ikonmodulen (scripts/icons.gd). Sätts av main.gd innan något ritas.
static var icons: Node

static var _mesh_cache := {}

## Sant om modellen finns, som fil eller som byggd form.
static func has(name: String) -> bool:
	return SCENES.has(name) or Shapes.has(name) or name == "matare"

static func inst(name: String) -> Node3D:
	if name == "splitter" or name == "sorter":
		return Shapes.junction(name == "sorter")
	if SCENES.has(name):
		return SCENES[name].instantiate()
	if name == "matare":
		# mataren är en lucka med en tratt på
		var m: Node3D = SCENES["hatch"].instantiate()
		m.add_child(Shapes.build("funnel"))
		return m
	return Shapes.build(name)

const ONE_SHADER := preload("res://shaders/one.gdshader")
static var _one_cache := {} # nätets id -> [det sammanslagna nätet, originalet (hålls vid liv)]
static var _one_mat: ShaderMaterial

## Ett nät med flera material blir ett nät med en yta: färg, strävhet, glans och eget ljus läggs i hörnen
## och ritas av one.gdshader. Det ser likadant ut men kostar ett ritanrop i stället för ett per material.
## Nät med bilder eller genomskinliga material lämnas som de är.
static func one_surface(mesh: Mesh) -> Mesh:
	if mesh == null or mesh.get_surface_count() < 2:
		return mesh
	var key := mesh.get_instance_id()
	if _one_cache.has(key):
		return _one_cache[key][0]
	_one_cache[key] = [mesh, mesh]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as BaseMaterial3D
		if mat == null or mat.albedo_texture != null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.normal_enabled:
			return mesh
		var a: Array = mesh.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_NORMAL] == null:
			return mesh
		var base := verts.size()
		verts.append_array(v)
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		var c: Color = mat.albedo_color
		c.a = clampf(mat.emission_energy_multiplier / 8.0, 0.0, 1.0) if mat.emission_enabled else 0.0
		var rm := Vector2(mat.roughness, mat.metallic)
		for k in v.size():
			colors.append(c)
			uv2.append(rm)
		if a[Mesh.ARRAY_INDEX] == null:
			for k in v.size():
				idx.append(base + k)
		else:
			for k in a[Mesh.ARRAY_INDEX]:
				idx.append(base + k)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _one_mat == null:
		_one_mat = ShaderMaterial.new()
		_one_mat.shader = ONE_SHADER
	out.surface_set_material(0, _one_mat)
	_one_cache[key] = [out, mesh]
	return out

## Slår ihop ytorna i alla nät i en modell (se one_surface).
static func one(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null and n.mesh.get_surface_count() > 1:
		n.mesh = one_surface(n.mesh)
	for c in n.get_children():
		one(c)

static func find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := find_mesh(c)
		if r:
			return r
	return null

## Första meshen i en modell (för MultiMesh).
static func mesh_of(name: String) -> Mesh:
	if _mesh_cache.has(name):
		return _mesh_cache[name]
	var n := inst(name)
	var m: Mesh
	if SCENES.has(name):
		m = find_mesh(n).mesh
	elif name in Shapes.PLANTS or name.begins_with("malm_"):
		m = Shapes.merged_lod(n) # träd och malm finns i tusental: enklare på avstånd
	else:
		m = Shapes.merged(n)
	n.free()
	_mesh_cache[name] = m
	return m

## Varorna har olika origo i modellfilerna. Flytta foten till noll en gång
## så att även en lutande motor står på bandet och ryms under bron.
static func cargo_mesh(name: String) -> Mesh:
	var key := "cargo/" + name
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var source := mesh_of(name)
	var lift := -source.get_aabb().position.y
	if is_zero_approx(lift):
		return source
	var adjusted := ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			vertices[j].y += lift
		arrays[Mesh.ARRAY_VERTEX] = vertices
		adjusted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		adjusted.surface_set_material(i, source.surface_get_material(i))
	_mesh_cache[key] = adjusted
	return adjusted

static func set_override(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m
	for c in n.get_children():
		set_override(c, m)

static func tint(n: Node, col: Color, unshaded := true) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	set_override(n, m)

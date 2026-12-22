extends Node
## Ikoner och receptskyltar. Fasta varor renderas en gång i en egen liten 3D-scen.
## Receptskyltarna är små 2D-bilder (vad som går in och vad som kommer ut) som ritas ovanför maskiner.

const B = preload("res://scripts/sim/balance.gd")
const FactoryCase = preload("res://scripts/factory_case.gd")
const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Robot = preload("res://scripts/robot.gd")
const BoxTruck = preload("res://scripts/box_truck.gd")
const Bridge = preload("res://scripts/belt_bridge.gd")

var _icons := {}
var _boards := {}

## Ikon för en vara.
func item_icon(it: String) -> Texture2D:
	var key := "item_" + it
	if B.FLUIDS.has(it):
		if not _icons.has(key):
			_icons[key] = _liquid(it)
		return _icons[key]
	return model_icon(key, key if Models.has(key) else "item", 35.0, 96)

## Vågor, barr, låga, hartskristall och grodd. Samma silhuett och rörfärg
## i listan som i storbilden, men ett eget märke även i gråskala.
const LIQUID_MARKS := {
	"vatten": '<path fill="none" stroke="#103f76" stroke-linecap="round" stroke-width="4" d="M20 35q3-4 8-1t8 0 8 0 M21 43q3-4 7-1t8 0 7 0"/>',
	"rasav": '<path d="M30 48v-5H19l8-9h-5l10-13 10 13h-5l8 9H34v5Z"/>',
	"biodrivmedel": '<path d="M32 49c-12 0-14-12-8-18 0 3 2 4 3 4-1-6 7-9 5-15 6 3 9 10 7 15l3-4c6 11-2 18-10 18Zm0-3c6 0 5-7 0-11-1 4-7 8 0 11Z" fill-rule="evenodd"/>',
	"tjarharts": '<path fill="#ffe59e" d="M32 24l12 7v12l-12 7-12-7V31Zm0 5-6 3 6 4 6-4Zm-8 7v5l6 4v-5Zm16 0-6 4v5l6-4Z" fill-rule="evenodd"/>',
	"naring": '<path d="M30 49v-7C21 42 18 37 18 31c9 0 13 3 14 9 0-10 5-14 14-14 0 9-4 14-12 15v8Z"/>',
}

static func _liquid(it: String) -> ImageTexture:
	var base: Color = B.FLUIDS[it].color
	var shade := base.lerp(Color("0b2037"), 0.46)
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
	<defs>
		<linearGradient id="glass" x1="0" y1="0" x2="0.35" y2="1">
			<stop stop-color="#%s"/><stop offset="0.6" stop-color="#%s"/><stop offset="1" stop-color="#%s"/>
		</linearGradient>
	</defs>
	<path d="M32 3C27 13 10 24 10 39a22 22 0 0 0 44 0C54 24 37 13 32 3Z" fill="url(#glass)" stroke="#%s" stroke-width="1.5" stroke-linejoin="round"/>
	<path d="M13 38C21 33 26 40 36 36S47 32 51 35C55 63 12 67 13 38Z" fill="#%s" opacity=".56"/>
	<path d="M14 43Q24 62 44 51C36 61 19 59 14 43Z" fill="#fff" opacity=".36"/>
	<path d="M18 29Q20 23 30 14Q24 25 21 29Q18 32 18 29Z" fill="#fff" opacity=".94"/>
	<circle cx="16" cy="34" r="1.8" fill="#fff" opacity=".86"/>
	<path d="M47 29Q54 40 46 48Q50 40 47 29Z" fill="#fff" opacity=".58"/>
	<g fill="#%s">%s</g></svg>""" % [base.lightened(0.65).to_html(false), base.to_html(false),
		shade.to_html(false), base.lightened(0.4).to_html(false), base.to_html(false),
		base.lerp(Color("081927"), 0.78).to_html(false), LIQUID_MARKS.get(it, "")]
	var img := Image.new()
	if img.load_svg_from_string(svg, 3.0) != OK:
		return null
	img.fix_alpha_edges()
	img.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func box_truck_icon() -> Texture2D:
	return model_icon("box_truck", "", 137.0, 96, BoxTruck.build)

## Ikon för ett verktyg i verktygsraden.
func tool_icon(t: Dictionary) -> Texture2D:
	match t.kind:
		"select": return model_icon("tool_select", "player", 150.0)
		"belt", "bridge": return model_icon("tool_" + t.kind, "", 30.0, 128, _belt_model.bind(t.kind == "bridge"))
		"splitter": return model_icon("tool_splitter", "splitter", 30.0)
		"sorter": return model_icon("tool_sorter", "sorter", 30.0)
		"drill": return model_icon("tool_drill", "drill", 35.0)
		"power": return model_icon("tool_power_" + t.ptype, "power_" + t.ptype, 35.0)
		"copy":
			var hall: bool = int(t.get("level", 1)) >= 2
			if not hall and t.has("module_id") and get_parent() != null and get_parent().get("s") != null:
				hall = get_parent().s.module_level(t.module_id) >= 2
			return model_icon("tool_hall" if hall else "tool_copy", "", 35.0, 128, FactoryCase.icon.bind(hall))
		"inport": return model_icon("tool_inport", "hatch", 200.0)
		"outport": return model_icon("tool_outport", "store", 200.0)
		"lager": return model_icon("tool_lager", "store", 200.0)
		"central": return model_icon("tool_central", "central", 155.0)
		"matare": return model_icon("tool_matare", "matare", 200.0)
		"rela": return model_icon("tool_rela", "rela", 35.0)
		"vatska": return model_icon("tool_vatska_" + t.vt, t.vt, 35.0)
		"odling": return model_icon("tool_odling", "", 35.0, 128, bed_model.bind([960, 500, 960, 120]))
		"robot": return robot_icon()
		"machine": return model_icon("tool_" + t.mtype, t.mtype, 150.0)
	return null

## En odlingsbädd med träd i, för ikonen. `plots` är hur långt varje träd har vuxit (-1: tom plats).
func bed_model(plots: Array) -> Node3D:
	var n: Node3D = Models.inst("odling")
	for i in plots.size():
		if int(plots[i]) < 0:
			continue
		var t: Node3D = Models.inst("savtrad")
		t.position = Vector3(-0.7 if i % 2 == 0 else 0.7, 0.2, -0.7 if i < 2 else 0.7)
		t.scale = Vector3.ONE * (0.18 + 0.82 * float(plots[i]) / B.GROW_TICKS)
		t.get_node("Ripe").visible = int(plots[i]) >= B.GROW_TICKS
		n.add_child(t)
	return n

## Visningsmodellen på verkstadens vridbord. Använd samma föremål som i trädet.
func workshop_model(spec: String) -> Node3D:
	var p := spec.split(":")
	var key: String = p[1]
	match p[0]:
		"item": key = "item_" + key
		"power": key = "power_" + key
		"tool":
			match key:
				"belt", "bridge": return _belt_model(key == "bridge")
				"odling": return bed_model([960, 500, 960, 120])
				"robot": return Robot.build()
				"lager": key = "store"
				"select": key = "player"
				"copy": return FactoryCase.icon(false)
	return Workshop.model(key if Models.has(key) else "item")

## Samma pilar och brohöjd som i världen. Stillbilden tas alltid vid samma fas.
func _belt_model(bridge: bool) -> Node3D:
	var mat := ShaderMaterial.new()
	mat.shader = Models.BELT_SHADER
	mat.set_shader_parameter("drive", 0.0)
	if bridge:
		return Bridge.bridge_model(0, 1, mat)
	var belt := Models.inst("belt")
	belt.find_child("Surface", true, false).material_override = mat
	return belt

## Lärlingen byggs av enkla former (scripts/robot.gd) och har ingen modellfil.
func robot_icon() -> Texture2D:
	return model_icon("tool_robot", "", 205.0, 128, Robot.build)

func portrait(id: int, px: int) -> TextureRect:
	var kind := Robot.style(id - 1)
	var icon := TextureRect.new()
	icon.texture = model_icon("apprentice_%d" % kind, "", 198.0, 96, Robot.portrait.bind(kind))
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

## Bygg även de sammansatta modellerna först efter uppslag i cachen. Annars blir
## en lös lärling och en bädd med fyra träd kvar i minnet vid varje verktygsbyte.
func model_icon(key: String, model: String, yaw := 35.0, px := 128, make_model := Callable()) -> Texture2D:
	if _icons.has(key):
		return _icons[key]
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var m: Node3D = make_model.call() if make_model.is_valid() else Workshop.model(model)
	m.rotation_degrees = Vector3(0, yaw, 0)
	vp.add_child(m)
	var aabb := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = mi.global_transform * mi.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var c := aabb.get_center()
	var r: float = max(0.05, aabb.size.length() * 0.5)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	# platta modeller (band) ses mer uppifrån
	var flat: bool = aabb.size.y < aabb.size.x * 0.35
	cam.look_at_from_position(c + Vector3(0, r * (2.4 if flat else 1.5), r * (1.9 if flat else 2.5)), c)
	# Passa in silhuetten i bildplanet, även på höga elstolpar och breda rullar.
	# Görs en gång per ikon, aldrig i spelets uppdateringsslinga.
	var bounds := AABB()
	first = true
	var view := cam.global_transform.affine_inverse()
	for mesh in m.find_children("*", "MeshInstance3D", true, false):
		var projected: AABB = (view * mesh.global_transform) * mesh.get_aabb()
		bounds = projected if first else bounds.merge(projected)
		first = false
	var center := bounds.get_center()
	cam.translate_object_local(Vector3(center.x, center.y, 0))
	cam.size = maxf(0.05, maxf(bounds.size.x, bounds.size.y)) * 1.11
	studio(vp)
	_icons[key] = vp.get_texture()
	return _icons[key]

## Samma belysning i verktygsraden och när lådan förseglas.
static func studio(vp: SubViewport) -> void:
	vp.msaa_3d = Viewport.MSAA_4X
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -32, 0)
	sun.light_energy = 1.36
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-26, 132, 0)
	rim.light_color = Color("bedcff")
	rim.light_energy = 0.87
	vp.add_child(rim)
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.environment.ambient_light_energy = 0.9
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.add_child(env)

## En rad med receptets insatsvaror och resultat: "1 [plåt] 3 [tråd] → [motor]". Läggs i ett HBox.
func recipe_row(rid: String, icon_px := 28, font_px := 15) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var r: Dictionary = B.RECIPES[rid]
	for it in r.inputs:
		row.add_child(_count(str(r.inputs[it]), font_px))
		row.add_child(_icon_rect(it, icon_px))
	row.add_child(_count(" → ", font_px))
	if int(r.count) > 1:
		row.add_child(_count(str(r.count), font_px))
	row.add_child(_icon_rect(r.output, icon_px))
	return row

func _count(text: String, font_px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(2, font_px / 5))
	return l

func _icon_rect(it: String, px: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = item_icon(it)
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.tooltip_text = B.item_name(it)
	return tr

## Receptskylt som bild, för en Sprite3D ovanför maskinen.
func recipe_board(rid: String) -> Texture2D:
	if _boards.has(rid):
		return _boards[rid]
	var r: Dictionary = B.RECIPES[rid]
	var size := Vector2i(104 * r.inputs.size() + (215 if int(r.count) > 1 else 180), 96)
	return _board(rid, size, recipe_row(rid, 64, 44))

## En kort skylt per vara och riktning, även när samma hall byggs många gånger.
func port_board(item: String, direction: String) -> Texture2D:
	var label := B.t(direction)
	var key := "port:" + item + ":" + label
	if _boards.has(key):
		return _boards[key]
	var row := HBoxContainer.new()
	row.add_child(_icon_rect(item, 68))
	var tag := _count(label, 49)
	tag.add_theme_color_override("font_color", Color("76e9ed") if direction == "in" else Color("ffc169"))
	row.add_child(tag)
	return _board(key, Vector2i(168 if label.length() > 2 else 144, 80), row, true)

func _board(key: String, size: Vector2i, row: HBoxContainer, compact := false) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.1, 0.93 if compact else 0.82)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 6 if compact else 16
	sb.content_margin_right = sb.content_margin_left
	sb.content_margin_top = 4 if compact else 8
	sb.content_margin_bottom = sb.content_margin_top
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bg.add_child(row)
	vp.add_child(bg)
	_boards[key] = vp.get_texture()
	# Nya varuikoner kan bli färdiga först i slutet av bildrutan.
	# Koppla direkt till vyn så att även en väntande anslutning försvinner med den.
	RenderingServer.frame_post_draw.connect(vp.set.bind("render_target_update_mode", SubViewport.UPDATE_ONCE), CONNECT_ONE_SHOT)
	return _boards[key]

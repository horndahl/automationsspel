extends Control
## En försegling i miniatyr. Visar den just godkända ritningen utan
## en egen simulering, utan fokus och utan att fördröja placeringen.

const GridView = preload("res://scripts/grid_view.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const FactoryCase = preload("res://scripts/factory_case.gd")
const Icons = preload("res://scripts/icons.gd")
const Models = preload("res://scripts/models.gd")
const B = preload("res://scripts/sim/balance.gd")

func _draw() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("102b43ed")
	sheet.border_color = Color("71a6bd")
	sheet.set_border_width_all(1)
	sheet.set_corner_radius_all(12)
	sheet.shadow_size = 8
	sheet.shadow_color = Color("07182988")
	draw_style_box(sheet, Rect2(Vector2.ZERO, size))
	var ink := Color("78bde12b")
	for x in range(18, int(size.x) - 8, 24):
		draw_line(Vector2(x, 10), Vector2(x, size.y - 42), ink)
	for y in range(16, int(size.y) - 40, 24):
		draw_line(Vector2(10, y), Vector2(size.x - 10, y), ink)
	draw_line(Vector2(12, size.y - 38), size - Vector2(12, 38), FactoryCase.ORANGE, 2.0)

func present(blueprint: Dictionary, game, space: Rect2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var design: Dictionary = blueprint.versions[-1]
	var vp := SubViewport.new()
	vp.size = Vector2i(444, 352)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.gui_disable_input = true
	add_child(vp)
	Icons.studio(vp)
	var stage := TextureRect.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.texture = vp.get_texture()
	stage.size = Vector2(vp.size) * clampf(minf(space.size.x / vp.size.x, (space.size.y - 38) / vp.size.y), 0.1, 1.0)
	add_child(stage)
	size = stage.size + Vector2(0, 38)
	pivot_offset = size * 0.5
	position = space.get_center() - pivot_offset
	var caption := Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.position = Vector2(12, stage.size.y)
	caption.size = Vector2(size.x - 24, 38)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.text = B.t("Sealed %s") % B.tname(blueprint.name) + "  ·  v%d" % blueprint.versions.size()
	add_child(caption)

	var box := Grid.box_size(design.frame)
	var hall: bool = int(design.get("level", 1)) >= 2
	var assembly := Node3D.new()
	vp.add_child(assembly)
	var tray := Models.Shapes._part(assembly, FactoryCase.tray(design), null, Vector3.ZERO)
	var line := GridView.new()
	line.setup(Grid.build_test_grid(design.frame, design.entities, design.ports), game, false)
	line.hide_ports = true
	line.hide_recipes = true
	line.small_stage = true
	line.scale = Vector3.ONE * 0.5
	line.position = Vector3(-design.frame.x * 0.25, 0.22, -design.frame.y * 0.25)
	tray.add_child(line)
	line.sync()
	line.animate(0, 0)

	var cover := FactoryCase.body(hall, design.card.outputs, box)
	assembly.add_child(cover)
	Models.one(cover)
	var lid := cover.get_node("Lid") as Node3D
	var height := 4.9 if hall else 2.8
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var focus := Vector3.UP * height * 0.46
	camera.look_at_from_position(focus + Vector3(0, 20, 15), focus)
	camera.size = maxf(box.y * 0.8 + height * 0.6 + box.x * 0.25, box.x + 0.28 * box.y) * 1.15
	assembly.rotation.y = -0.29
	cover.hide()
	modulate.a = 0.0
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 1.0, 0.095)
	motion.tween_property(assembly, "rotation:y", 0.23, 0.8)
	motion.tween_property(tray, "scale", Vector3.ONE, 0.35).from(Vector3.ONE * 1.14)
	# Höljet sluts runt linjen. Sist går hörnlåsen i ingrepp.
	motion.tween_callback(cover.show).set_delay(0.31)
	motion.tween_property(cover, "scale:y", 1.0, 0.23).from(0.03).set_delay(0.31)
	motion.tween_property(lid, "position:y", 0.0, 0.16).from(height * 0.17).set_delay(0.50).set_trans(Tween.TRANS_BACK)
	motion.tween_callback(tray.hide).set_delay(0.54)
	motion.tween_property(self, "position:y", space.end.y - pivot_offset.y, 0.28).set_delay(0.85).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "scale", Vector2.ONE * 0.27, 0.28).set_delay(0.85).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "modulate:a", 0.0, 0.15).set_delay(0.98)
	motion.chain().tween_callback(queue_free)

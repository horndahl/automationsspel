extends VBoxContainer
## En fristående provyta i receptboken. Bara provportar och riktiga maskiner.
## Inget Game, inga byggkommandon, inga leveranser, inget eget sparformat.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const GridView = preload("res://scripts/grid_view.gd")
const Demo = preload("res://scripts/demo.gd")
const Shapes = preload("res://scripts/shapes.gd")
const ORDER = B.ORDERS[3]
const MAX_LINES := 4
const FAST := 6
const FRAME := Vector2i(10, 4)
const PITCH := Vector2i(14, 8)

var lines := 1
var running := false
var started := false
var finished := false
var output := 0
var elapsed := 0
var _fraction := 0.0
var _sinks := []
var stage: GridView
var view: SubViewport
var camera: Camera3D
var picture: TextureRect
var _board: Mesh
var _target := Vector3.ZERO
var _extent := Vector2.ZERO
var _order_id: int
var test_speed := FAST
var run: Button
var more: Button
var less: Button
var back: Button
var _count: Label
var _result: Label
var _help: Label
var _progress: ProgressBar

func setup(ui, order_id: int, online: bool, leave: Callable) -> void:
	_order_id = order_id
	add_theme_constant_override("separation", 10)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	title.add_child(ui.Models.icons._icon_rect("motor", 40))
	var intro: VBoxContainer = ui._column(2)
	intro.add_child(ui._h(B.t("Sandbox · Motor line")))
	var safety: Label = ui._small(B.t("The shared factory keeps running. The test only uses test materials.") if online else B.t("Your factory is paused. The test uses no materials from your factory."))
	safety.modulate = Color("b8cedf")
	safety.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_child(safety)
	title.add_child(intro)
	back = ui._button(B.t("Back to recipe"), leave)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(back)
	add_child(title)

	var panel: PanelContainer = ui._panel(Color("0b1928"))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col: VBoxContainer = ui._column(6)
	var flow_row := HBoxContainer.new()
	flow_row.add_theme_constant_override("separation", 8)
	flow_row.add_child(ui._group_label(B.t("In")))
	for item in ["metall", "koppar"]:
		flow_row.add_child(ui.Models.icons._icon_rect(item, 28))
		flow_row.add_child(ui._h(B.item_name(item)))
	var recipe: HBoxContainer = ui.Models.icons.recipe_row("motor", 28, 16)
	recipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe.alignment = BoxContainer.ALIGNMENT_CENTER
	flow_row.add_child(recipe)
	flow_row.add_child(ui._group_label(B.t("Out")))
	flow_row.add_child(ui.Models.icons._icon_rect("motor", 28))
	_result = ui._h("")
	flow_row.add_child(_result)
	col.add_child(flow_row)
	picture = TextureRect.new()
	picture.custom_minimum_size = Vector2(560, 220)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(picture)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = B.TICKS_PER_MIN
	_progress.custom_minimum_size.y = 6
	_progress.add_theme_stylebox_override("fill", ui._flat(Color("9aca88"), Color.TRANSPARENT, 0, 0))
	_progress.add_theme_stylebox_override("background", ui._flat(Color("21394c"), Color.TRANSPARENT, 0, 0))
	col.add_child(_progress)
	_help = ui._h("")
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_help)
	panel.add_child(col)
	add_child(panel)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	less = ui._button("−", _place.bind(-1), B.t("Remove one line"))
	less.custom_minimum_size.x = 40
	controls.add_child(less)
	_count = ui._h("")
	controls.add_child(_count)
	more = ui._button(B.t("+ Add a line"), _place.bind(1))
	controls.add_child(more)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(gap)
	var speeds := ButtonGroup.new()
	for rate in [1, FAST]:
		var speed: Button = ui._button("×%d" % rate, func(): test_speed = rate, B.t("Test speed only"))
		speed.name = "Speed%d" % rate
		speed.toggle_mode = true
		speed.button_group = speeds
		speed.button_pressed = rate == test_speed
		speed.custom_minimum_size.x = 42
		controls.add_child(speed)
	run = ui._cta(B.t("Test line"), toggle, "", true)
	run.custom_minimum_size = Vector2(148, 40)
	controls.add_child(run)
	add_child(controls)
	_make_view()
	_place(0)

func _make_view() -> void:
	view = SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_2X
	picture.add_child(view)
	picture.texture = view.get_texture()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1928")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dae7ff")
	env.ambient_light_energy = 0.68
	camera.environment = env
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-54, -32, 0)
	light.light_energy = 1.15
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 42
	_board = Shapes.bench_board(FRAME)
	picture.resized.connect(_fit)

# Fäst skyltarna vid rätt lucka även när bordet byter storlek.
func _labels() -> void:
	for child in picture.get_children():
		if child != view:
			picture.remove_child(child)
			child.queue_free()
	for part in stage.grid.entities:
		if part.kind not in ["source", "sink", "machine"]:
			continue
		if part.kind == "machine" and lines > 1:
			continue
		var point := Vector3(part.x + part.w * 0.5, 0, part.y + part.h * 0.5)
		var name_tag := Label.new()
		if part.kind == "machine":
			name_tag.text = B.t(B.MACHINES[part.mtype].name)
			point.z = 4.65 if part.mtype == "dragverk" else -0.44
		else:
			var port: Label3D = stage.nodes[part.id].get_node("Count")
			port.layers = 0 # de läsbara namnen ovanpå bilden ersätter 3D-texten
			var entry: bool = part.kind == "source"
			name_tag.text = B.item_name(part.item) + " →" if entry else "→ " + B.item_name("motor")
			if lines == 1:
				point.x += -1.7 if entry else 1.7
				point.y = 0.33
			else:
				name_tag.text = B.t("In") if entry else B.t("Out")
				point.z -= 0.97
			name_tag.modulate = Color("acddff") if entry else Color("b3ed9e")
		name_tag.add_theme_font_size_override("font_size", 15 if lines == 1 else 12)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("0d1b2bed")
		plate.set_corner_radius_all(5)
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		name_tag.add_theme_stylebox_override("normal", plate)
		name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_tag.set_meta("point", point)
		picture.add_child(name_tag)

func _fit() -> void:
	if picture.size.y < 2 or picture.size.x < 2 or stage == null:
		return
	var ratio := picture.size.aspect()
	var w := mini(1680, ceili(picture.size.x))
	view.size = Vector2i(w, maxi(2, roundi(w / ratio)))
	camera.size = maxf(_extent.y * 0.84 + 0.9, _extent.x / ratio)
	camera.position = _target + Vector3(0, 24, 16)
	camera.look_at(_target)
	for label in picture.get_children():
		if label == view:
			continue
		var p := camera.unproject_position(label.get_meta("point")) * picture.size / Vector2(view.size)
		var box: Vector2 = label.get_combined_minimum_size()
		label.position = (p - box / 2.0).clamp(Vector2.ZERO, picture.size - box).round()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _place(delta: int) -> void:
	lines = clampi(lines + delta, 1, MAX_LINES)
	running = false
	started = false
	finished = false
	elapsed = 0
	output = 0
	_fraction = 0.0
	_sinks.clear()
	if stage != null:
		view.remove_child(stage)
		stage.queue_free()
	# Samma motorlinje som i demofabriken. Bara raderna med maskiner behövs.
	var line := Demo.motor_line()
	var grid := Grid.new()
	stage = GridView.new()
	stage.small_stage = true
	stage.hide_recipes = true
	var cols := 2 if lines > 2 else 1
	var rows := ceili(float(lines) / cols)
	for i in lines:
		var offset := Vector2i(i % cols, i / cols) * PITCH
		if lines == 3 and i == 2:
			offset.x += PITCH.x / 2
		var board := MeshInstance3D.new()
		board.mesh = _board
		board.position = Vector3(offset.x, 0, offset.y)
		stage.add_child(board)
		var sample := Grid.build_test_grid(FRAME, line.entities, line.ports)
		for part in sample.entities:
			part.erase("id")
			part.x += offset.x
			part.y += offset.y
			grid.add(part)
			if part.kind == "sink":
				_sinks.append(part)
	_extent = Vector2(17 if lines == 1 else cols * PITCH.x, rows * PITCH.y - 0.5)
	_target = Vector3((cols - 1) * PITCH.x + FRAME.x, 0.24, (rows - 1) * PITCH.y + FRAME.y) * 0.5
	stage.setup(grid, null)
	view.add_child(stage)
	stage.sync()
	stage.animate(0.0, 0.0)
	_labels()
	_fit()
	_count.text = B.t("1 line") if lines == 1 else B.t("%d lines") % lines
	less.disabled = lines == 1
	more.disabled = lines == MAX_LINES
	_refresh()

func toggle() -> void:
	if finished:
		_place(0)
	started = true
	running = not running
	_refresh()

func _refresh() -> void:
	run.text = B.t("Test again") if finished else B.t("Test line")
	if started and not finished:
		run.text = B.t("Pause") if running else B.t("Resume")
	_result.text = B.t("%d motors/min") % output if finished else B.t("Motors · %d") % output
	_progress.value = elapsed
	_help.modulate = Color("dceaf5")
	if finished:
		if _order_id == B.ORDERS[2].id:
			_help.text = B.t("Now try the same path to Stores at the workbench. Only real motors count there.")
		elif _order_id != ORDER.id:
			_help.text = B.t("Test complete. Try a different number of lines to compare output.")
		elif output >= ORDER.amount:
			_help.modulate = Color("afe199")
			_help.text = B.t("Fast enough! In your factory, supply the dock at %d/min for %d minutes.") % [ORDER.amount, ORDER.minutes]
		else:
			_help.text = B.t("The dock needs %d/min. Add a line and test again to see the difference.") % ORDER.amount
	elif not started:
		_help.text = B.t("The prototype is ready. Test it to see metal become plates and copper become wire.")
	elif not running:
		_help.text = B.t("Test paused. Resume to finish measuring.")
	elif output == 0:
		_help.text = B.t("Watch the belts. The assembler needs a plate and three wires to make a motor.")
	else:
		_help.text = B.t("Counting motors for one minute. Changing the number of lines resets the test.")
	set_process(running)

# Ett helt mätfönster från och med den första motorn. Inga antagna takter.
func _process(dt: float) -> void:
	if not running or not is_visible_in_tree():
		return
	_fraction += minf(dt, 0.1) * B.TPS * test_speed
	var before := output
	while _fraction >= 1.0:
		_fraction -= 1.0
		stage.grid.tick(null)
		output = 0
		for sink in _sinks:
			output += sink.counts.get("motor", 0)
		if output > 0:
			elapsed += 1
		if elapsed == B.TICKS_PER_MIN:
			finished = true
			running = false
			_fraction = 0.0
			break
	if before != output or finished:
		_refresh()
	_progress.value = elapsed
	stage.animate(dt * test_speed, _fraction)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

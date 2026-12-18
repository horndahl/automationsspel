extends PanelContainer
## Samma instruktioner vid ratten och i forskningsfönstret.
const B = preload("res://scripts/sim/balance.gd")
const Field = preload("res://scripts/sim/fieldwork.gd")
const AMBER := Color("ffbc61")
const GREEN := Color("a5db88")
const NAVY := Color("0d1d2c")
var title: Label
var distance: Label
var hint: Label
var action: Button
var meter: ProgressBar
var previous := []
var op := ""

func setup(hud) -> void:
	name = "FieldStation"
	add_theme_stylebox_override("panel", hud._flat(Color("172f40"), Color("486675"), 10, 8))
	var col: VBoxContainer = hud._column(6)
	add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var icon := TextureRect.new()
	icon.texture = hud.ui_icon("forskning")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(22, 22)
	icon.modulate = AMBER
	row.add_child(icon)
	title = hud._small("")
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(title)
	distance = hud._small("")
	distance.modulate = AMBER
	row.add_child(distance)
	meter = ProgressBar.new()
	meter.max_value = Field.SAMPLES
	meter.show_percentage = false
	meter.custom_minimum_size.y = 6
	meter.add_theme_stylebox_override("fill", hud._flat(AMBER, Color.TRANSPARENT, 0, 0))
	meter.add_theme_stylebox_override("background", hud._flat(NAVY, Color.TRANSPARENT, 0, 0))
	col.add_child(meter)
	hint = hud._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color("c2d6e5")
	col.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	col.add_child(buttons)
	action = hud._cta("", func(): _act(hud), "", true)
	action.size_flags_horizontal = SIZE_EXPAND_FILL
	action.name = "FieldAction"
	buttons.add_child(action)
	var map: Button = hud._top(B.t("Map"), "karta", func():
		hud.map_item = ""
		hud.map_vehicle = 0
		hud.map_panel.ore = ""
		hud.map_focus = null
		hud.show_map(true)
		hud.map_zoom = false, B.t("Show the survey destination (M)"))
	buttons.add_child(map)
	refresh(hud)

func _act(hud) -> void:
	if op == "restart":
		hud.ask(B.t("Replace the other vehicle's station? Its cores will be lost and you will need to sample again."), B.t("Start over"), func(): hud.main.act("field_action", ["restart"]))
	elif not op.is_empty():
		hud.main.act("field_action", [op])

func refresh(hud) -> void:
	var s = hud.main.s
	if not Field.active(s):
		visible = false
		return
	var f: Dictionary = s.fieldwork
	op = Field.action(s)
	var d := ceili(s.player.distance_to(Field.target(s)))
	var key := [f.stage, f.samples, op, d, s.in_car, s.car_no, f.get("bed")]
	if key == previous:
		return
	previous = key
	var ready := not op.is_empty() and op != "restart"
	title.text = Field.short_text(s)
	distance.text = B.t("At destination") if ready or f.stage == "sampling" and Field.mounted(s, s._current_bed_key()) else B.t("%d tiles") % d
	distance.modulate = GREEN if ready else AMBER
	match op:
		"sample": hint.text = B.t("Stabilizers will hold the truck still for %d seconds while the drill runs.") % (Field.PERIOD * Field.SAMPLES / B.TPS)
		"deliver": hint.text = B.t("The workshop will fit the sample rack to your test refinery. Bauxite on board · %d") % f.ore
		_: hint.text = Field.guidance(s)
	meter.visible = f.stage == "sampling"
	meter.value = f.samples
	action.visible = not op.is_empty()
	match op:
		"pickup": action.text = B.t("Mount station")
		"sample": action.text = B.t("Drill %d cores") % Field.SAMPLES
		"deliver": action.text = B.t("Deliver cores")
		"restart": action.text = B.t("Replace station")

## Uppdraget visar bara målområdet i dimman. Undersökt mark får en grön bock.
static func draw_marker(c: Control, point: Vector2, radius: float, rect: Rect2, surveyed: bool, small: bool) -> void:
	if not rect.has_point(point):
		if not small or surveyed:
			return
		var vec := point - rect.get_center()
		var dir := vec.normalized()
		var margin := rect.size * 0.5 - Vector2(16, 29)
		var pos := rect.get_center() + dir * minf(margin.x / maxf(absf(dir.x), 0.001), margin.y / maxf(absf(dir.y), 0.001))
		c.draw_circle(pos, 10, NAVY, true, -1, true)
		c.draw_colored_polygon(PackedVector2Array([pos + dir * 8, pos - dir * 5 + dir.orthogonal() * 5, pos - dir * 3, pos - dir * 5 - dir.orthogonal() * 5]), AMBER)
		return
	var r := maxf(radius, 12.0 if small else 17.0)
	var color := GREEN if surveyed else AMBER
	c.draw_arc(point, r, 0, TAU, 48, NAVY, 5, true)
	c.draw_arc(point, r, 0, TAU, 48, color, 2.4, true)
	var badge := point + Vector2(0.7, -0.7) * r
	c.draw_circle(badge, 9.0, NAVY, true, -1, true)
	if surveyed:
		c.draw_polyline(PackedVector2Array([badge + Vector2(-4, 0), badge + Vector2(-1, 3), badge + Vector2(5, -4)]), color, 2.2, true)
	else:
		c.draw_circle(badge, 4, color, true, -1, true)

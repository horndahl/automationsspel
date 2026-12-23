extends PanelContainer
## En kort bekräftelse i meddelanderaden. Tar varken fokus eller musklick.
const B = preload("res://scripts/sim/balance.gd")
const Models = preload("res://scripts/models.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")
const Graph = preload("res://scripts/supply_graph.gd")

static func describe(s, event: Dictionary) -> Dictionary:
	var title: String
	var detail: String
	var tool := "copy"
	var product := ""
	var blueprint = s.get_module(event.data.module if event.kind == "seal" else event.get("module", ""))
	var line := B.tname(blueprint.name) if blueprint != null else B.t("Container")
	match event.kind:
		"seal":
			title = B.t("Your first factory in a box")
			detail = B.t("Your line is in the library. The first copy is free.")
			if blueprint != null and not blueprint.versions[0].card.outputs.is_empty():
				product = blueprint.versions[0].card.outputs[0].item
		"first_motor":
			title = B.t("Your factory made a motor")
			detail = B.t("The first motor has left %s. The line can run on its own.") % line
			product = "motor"
		"first_board":
			product = "kretskort"
			title = B.t("Your first circuit board")
			detail = B.t("%s made a circuit board. Keep the line for sensors and servos.") % line
			# Spåra en enda gång, när utporten lämnar ifrån sig det första kortet.
			var unit = s.world.find_id(event.id)
			if unit != null:
				for b in Graph.trace(s, unit).branches:
					if not b.input:
						continue
					for id in b.ends:
						var other = s.world.find_id(id)
						if other != null and other.kind == "instance":
							title = B.t("Your lines work together")
							detail = B.t("%s → %s  ·  The first circuit board is out!") % [B.tname(s.get_module(other.module_id).name), line]
							return {"title":title, "detail":detail, "tool":tool, "product":product, "kind":event.kind}
		"first_chore":
			tool = "robot"
			title = B.t("Apprentice %d learned the chore") % event.robot
			var step: Dictionary = event.steps[0]
			product = step.get("it", "ved" if step.k == "chop" else "")
			detail = B.t("Repeats") + "  ·  " + " → ".join(event.steps.slice(0, 2).map(s.step_text))
			if event.steps.size() > 2:
				detail += "  …"
		"first_wave":
			title = B.t("One change, several copies")
			detail = B.t("Multiple copies of %s now use version %d.") % [line, event.version]
			# Vid första ändringen kommer båda kopiorna från v1. Jämför samma vara
			# och ange provkörd kapacitet, även när matningen just nu står still.
			if blueprint != null and event.version == 2:
				var before: Array = blueprint.versions[0].card.outputs
				var after: Array = blueprint.versions[1].card.outputs
				if before.size() == 1 and after.size() == 1 and before[0].item == after[0].item:
					product = after[0].item
					var old := MotorPlan.pace(before[0].rate)
					var now := MotorPlan.pace(after[0].rate)
					if old != now:
						detail = B.t("%s v2 · Capacity per copy  %s → %s/min") % [line, old, now]
		_:
			return {}
	return {"title":title, "detail":detail, "tool":tool, "product":product, "kind":event.kind}

func setup(hud, note: Dictionary, width: float) -> void:
	name = "WorkshopNote"
	size_flags_horizontal = SIZE_SHRINK_CENTER
	custom_minimum_size.x = minf(width, 458.0)
	var plate: StyleBoxFlat = hud._flat(Color("102435fa"), Color("547185"), 12, 9)
	plate.set_corner_radius_all(10)
	plate.shadow_size = 5
	plate.shadow_color = Color("06152268")
	add_theme_stylebox_override("panel", plate)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var stamp := Control.new()
	stamp.custom_minimum_size = Vector2(56, 48)
	stamp.size_flags_vertical = SIZE_SHRINK_CENTER
	var model: Texture2D = Models.icons.tool_icon({"kind":note.tool})
	var product: Texture2D = hud.item_icon(note.product) if note.product != "" else null
	stamp.draw.connect(_stamp.bind(stamp, model, product))
	row.add_child(stamp)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	var title: Label = hud._h(note.title)
	title.add_theme_color_override("font_color", Color("ffcd84"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title)
	var body: Label = hud._small(note.detail)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color("dce9ef"))
	text.add_child(body)
	var check := Control.new()
	check.custom_minimum_size = Vector2(26, 26)
	check.size_flags_vertical = SIZE_SHRINK_CENTER
	check.draw.connect(_check.bind(check))
	row.add_child(check)
	for c in [self, row, stamp, text, title, body, check]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	check.pivot_offset = Vector2(13, 13)
	check.scale = Vector2.ZERO
	check.create_tween().tween_property(check, "scale", Vector2.ONE, 0.3).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _stamp(c: Control, model: Texture2D, product: Texture2D) -> void:
	var brass := Color("f6ae57")
	c.draw_rect(Rect2(1, 2, 52, 44), Color("1e3849"))
	for x in range(5, 52, 5):
		c.draw_line(Vector2(x, 2), Vector2(x, 7 if x % 20 == 5 else 4), Color("93b3bf"))
	for corner in [Vector2(1, 2), Vector2(53, 46)]:
		var sign_x := 1 if corner.x == 1 else -1
		c.draw_polyline([corner + Vector2(0, 10 * sign_x), corner, corner + Vector2(11 * sign_x, 0)], brass, 2, true)
	if model != null:
		c.draw_texture_rect(model, Rect2(4, 3, 43, 43), false)
	if product != null:
		c.draw_circle(Vector2(43, 35), 13, Color("0d1d2c"), true, -1, true)
		c.draw_texture_rect(product, Rect2(32, 24, 22, 22), false)

func _check(c: Control) -> void:
	c.draw_circle(Vector2(13, 13), 12, Color("b4de92"), true, -1, true)
	c.draw_polyline([Vector2(6, 13), Vector2(11, 18), Vector2(20, 8)], Color("163630"), 2.8, true)

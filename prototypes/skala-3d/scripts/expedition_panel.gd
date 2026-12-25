extends PanelContainer
## Kajens tre mottagningsköer och den verkliga lasten. Gemensam fönsterram
## med produktion och bibliotek. Förhandsvisningen ritas bara när lasten ändras.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Lander = preload("res://scripts/lander.gd")
const Freight = preload("res://scripts/sim/freight.gd")
const Report = preload("res://scripts/production_report.gd")
const Industry = preload("res://scripts/sim/industry.gd")
const TEXT := Color("eaf4ff")
const MUTED := Color("aac6da")
const STEEL := Color("304b64")
const MINT := Color("57e3c2")
const AMBER := Color("ffb64f")
var hud
var rows := {}
var preview: SubViewport
var model: Lander
var timeline: ProgressBar
var clock: Label
var title: Label
var hint: Label
var action: Button
var next_orders: Button
var stop: Button
var stock_id := -1
var stock_item := ""
var location: Button
const FinalePanel = preload("res://scripts/finale_panel.gd")
var body: HBoxContainer
var finale: FinalePanel
var _stamp := []

static func _text(caption: String, size_px := 15, col := TEXT, expand := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", col)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

static func _row(separation := 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	return row

static func _bar(maximum: int, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.max_value = maximum
	for part in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color if part == "fill" else Color("0a1725")
		style.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part, style)
	return bar

static func elapsed(ticks: int) -> String:
	return duration(ticks / B.TPS * B.TPS)

static func duration(ticks: int) -> String:
	var seconds := ceili(ticks / float(B.TPS))
	return "%d:%02d" % [seconds / 60, seconds % 60]

static func time_left(s) -> String:
	return B.t("%s left") % duration(B.LOAD_TICKS - s.loading_ticks())

func setup(view) -> void:
	hud = view
	body = _row(16)
	add_child(body)
	var left: VBoxContainer = hud._column(12)
	left.custom_minimum_size.x = 393
	body.add_child(left)
	var frame: PanelContainer = hud._surface(Color("0c1e30"), 1, 1, STEEL)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	var stage := Control.new()
	stage.custom_minimum_size.y = 246
	stage.clip_contents = true
	stage.draw.connect(func(): _blueprint(stage))
	stage.resized.connect(stage.queue_redraw)
	frame.add_child(stage)
	_preview(stage)
	var caption := _text("NORRSKEN   /   01", 13, MUTED)
	caption.position = Vector2(16, 11)
	stage.add_child(caption)
	var foot: PanelContainer = hud._surface(Color("1d3448"), 16, 14, STEEL)
	left.add_child(foot)
	var status: VBoxContainer = hud._column(10)
	foot.add_child(status)
	var state := _row()
	title = _text("", 20, TEXT, true)
	state.add_child(title)
	clock = _text("", 16)
	state.add_child(clock)
	status.add_child(state)
	timeline = _bar(B.LOAD_TICKS, MINT)
	status.add_child(timeline)
	hint = _text("", 15, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.y = 47
	status.add_child(hint)
	var buttons := _row(8)
	status.add_child(buttons)
	action = hud._cta("", _act, "", true)
	buttons.add_child(action)
	stop = hud._cta(B.t("Show stop"), _investigate)
	buttons.add_child(stop)
	next_orders = hud._top(B.t("Preview orders") + "  ·  F4", "flode", hud.show_industry.bind(true), B.t("Industry era"))
	buttons.add_child(next_orders)
	location = hud._cta(B.t("View lander"), show_pad)
	buttons.add_child(location)
	var right: VBoxContainer = hud._column(10)
	right.size_flags_stretch_ratio = 0.52
	right.custom_minimum_size.x = 416
	body.add_child(right)
	var heading := _row()
	heading.add_child(hud._group_label(B.t("Received at the dock")))
	heading.add_child(_text("", 14, MUTED, true))
	heading.add_child(_text(B.t("Last 60 s"), 14, MUTED))
	right.add_child(heading)
	for it in B.EXPEDITION:
		_bay(right, it, Lander.BAYS[rows.size()])

func _blueprint(area: Control) -> void:
	var sz := area.size
	var center := sz * 0.5
	var steps := ceili(maxf(sz.x, sz.y) / 64.0)
	for i in range(-steps, steps + 1):
		var dx := i * 32.0
		area.draw_line(Vector2(center.x + dx, 0), Vector2(center.x + dx, sz.y), Color("173147"))
		area.draw_line(Vector2(0, center.y + dx), Vector2(sz.x, center.y + dx), Color("173147"))
	for r in [0.35, 0.43]:
		area.draw_arc(center, minf(sz.x, sz.y) * r, 0, TAU, 120, Color("29516a"), 1.0, true)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p: Vector2 = center + (center - Vector2(10, 10)) * corner
		area.draw_line(p, p - Vector2(14 * corner.x, 0), Color("58819d"), 2)
		area.draw_line(p, p - Vector2(0, 14 * corner.y), Color("58819d"), 2)

func _preview(stage: Control) -> void:
	preview = SubViewport.new()
	preview.size = Vector2i(1056, 768)
	preview.own_world_3d = true
	preview.transparent_bg = true
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	preview.msaa_3d = Viewport.MSAA_2X
	stage.add_child(preview)
	model = Lander.new()
	preview.add_child(model)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.1
	preview.add_child(cam)
	cam.position = Vector3(6, 15.8, 24)
	cam.look_at(Vector3(0, 1.92, 0))
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dbeaff")
	env.ambient_light_energy = 0.56
	cam.environment = env
	for front in [true, false]:
		var light := DirectionalLight3D.new()
		preview.add_child(light)
		light.rotation_degrees = Vector3(-48, -32, 0) if front else Vector3(-24, 142, 0)
		light.light_energy = 1.09 if front else 0.72
		light.light_color = Color("fff5df") if front else Color("9cd7ff")
		light.shadow_enabled = front
		light.directional_shadow_max_distance = 42
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture = preview.get_texture()
	stage.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _bay(parent: Control, it: String, color: Color) -> void:
	var shell := PanelContainer.new()
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(shell)
	var box: VBoxContainer = hud._column(6)
	shell.add_child(box)
	var header := _row()
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = hud.item_icon(it)
	header.add_child(icon)
	header.add_child(_text(B.item_name(it), 18, TEXT, true))
	var count := _text("", 19, color)
	header.add_child(count)
	box.add_child(header)
	var bar := _bar(hud.main.s.payload_goal(it), color)
	box.add_child(bar)
	var mid := _row()
	var buffer := _text("", 14, MUTED, true)
	mid.add_child(buffer)
	var rate := _text("", 14)
	rate.mouse_filter = Control.MOUSE_FILTER_PASS
	mid.add_child(rate)
	box.add_child(mid)
	var detail := _text("", 14, MUTED)
	detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(detail)
	var tools := _row(6)
	tools.add_child(hud._top(B.t("Production"), "produktion", func(): production(it)))
	var recipe: Button = hud._top(B.t("Recipes"), "recept", _recipe.bind(it))
	tools.add_child(recipe)
	var carrier: Button = hud._top(B.t("Follow cargo"), "bil", func(): _follow(it))
	tools.add_child(carrier)
	box.add_child(tools)
	rows[it] = {"box": shell, "count": count, "bar": bar, "buffer": buffer, "rate": rate, "follow": carrier, "detail": detail, "recipe":recipe,
		"normal": hud._flat(Color("192f43"), STEEL, 14, 10), "alert": hud._flat(Color("322d2b"), Color("d69445"), 14, 10)}

## Filmen är ett eget lager i samma fönster, framför navigeringen.
func hide_finale() -> void:
	if finale != null:
		finale.hide()
		hud.frame.show()

func refresh() -> void:
	var s = hud.main.s
	if not s.expedition_open():
		hud.close_window()
		return
	if s.loaded() and (s.flight != null or not s.first_landing.is_empty()):
		if finale == null:
			finale = FinalePanel.new()
			hud.shade.add_child(finale)
			finale.setup(self)
		hud.frame.hide()
		finale.show()
		finale.refresh()
		return
	hide_finale()
	if preview == null:
		setup(hud)
	var key := [s.get_instance_id(), s.tick_n / 4, s.world.rev, s.order_idx, s.ice_idx, s.item_stamp()]
	if _stamp == key:
		return
	_stamp = key
	if model.sync(s):
		preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	var waiting: String = s.waiting_for()
	var frost = s.current_ice_order()
	for it in rows:
		var r: Dictionary = rows[it]
		if it == "drivcell":
			r.recipe.text = B.t("Fuel line") if s.has_unlock("vatska") else B.t("Cultivation")
		elif it == "kraftmodul":
			r.recipe.text = B.t("Charging line")
		elif it == "is":
			r.recipe.text = B.t("Frostviken") if frost != null and frost.item == it else B.t("Recipes")
		var need: int = s.payload_goal(it)
		var aboard: int = s.aboard(it)
		var total: int = s.received(it)
		var blocked: bool = total < need and s.reserve_ticks(it) == 0
		var sty: StyleBoxFlat = r.alert if blocked else r.normal
		if not is_same(r.box.get_theme_stylebox("panel"), sty):
			r.box.add_theme_stylebox_override("panel", sty)
		r.count.text = "%d / %d" % [total, need]
		r.bar.value = total
		var carrier = Freight.carrier_for(s, it)
		r.follow.visible = carrier != null
		var buffer := B.t("%d on board · %d queued") % [aboard, total - aboard]
		if total == need:
			var extra: float = s.flow_rate(it)
			r.rate.text = B.t("Delivered  %.0f/min") % extra if extra > 0 else B.t("Target met")
			if frost != null and frost.item == it:
				r.detail.text = hud.FrostPlan.progress(s, frost)
			elif it == "drivcell" and frost != null:
				r.detail.text = B.t("Frostviken is still taking ice.")
			else:
				r.detail.text = B.t("Extra goods stay on the belt.")
			r.rate.tooltip_text = r.detail.text
		else:
			r.rate.text = "%d / %d %s" % [s.arrival_rate(it), B.EXPEDITION[it], B.t("per min")]
			r.rate.tooltip_text = B.t("Received for the expedition in the last minute, compared with the loading rate.")
			var status := B.t("%d needed") % (need - total) if blocked else B.t("%s reserve") % duration(s.reserve_ticks(it))
			buffer += " · " + status
			if carrier == null and frost != null and frost.item == it:
				r.detail.text = hud.FrostPlan.priority(s, it)
			else:
				r.detail.text = _supply_text(s, it, carrier)
		r.buffer.text = buffer
		r.buffer.add_theme_color_override("font_color", AMBER if blocked else MUTED)
		r.detail.tooltip_text = r.detail.text
		r.detail.mouse_filter = Control.MOUSE_FILTER_PASS
		r.rate.add_theme_color_override("font_color", AMBER if blocked else MINT)
	clock.text = time_left(s)
	timeline.value = s.loading_ticks()
	location.show()
	title.add_theme_color_override("font_color", AMBER if waiting != "" else MINT)
	stock_id = -1
	stock_item = ""
	action.visible = waiting != ""
	next_orders.visible = waiting.is_empty() and Industry.book_available(s)
	if waiting != "":
		title.text = B.t("Loading paused")
		var wrong: Dictionary = hud.advisor._wrong_cargo(s, waiting)
		if not wrong.is_empty():
			stop.hide()
			hint.text = wrong.text
			action.text = B.t(wrong.action)
			return
		var source := Report.stalled_source(s, waiting)
		var shortage: int = s.payload_goal(waiting) - s.received(waiting)
		var stock := _available_stock(s, waiting, shortage)
		if not stock.is_empty():
			stock_id = stock.depot.id
			stock_item = waiting
			stop.visible = not source.is_empty()
			action.text = B.t("Show storage")
			hint.text = B.t("%s  ·  %d still needed\n%d available at storage (%d, %d).") % [
				B.item_name(waiting), shortage, stock.spare, stock.depot.x, stock.depot.y]
			return
		hint.text = B.t("The lander needs %s at the dock. Check the last belt and the delivery route.") % B.item_name(waiting).to_lower()
		action.text = B.t("Production")
		if not source.is_empty():
			action.text = B.t("Show stop")
			if source.kind == "instance" and source.flow.status == "starve":
				hint.text = B.t("%s  ·  Waiting for %s.") % [B.item_name(waiting), B.item_name(source.flow.reason).to_lower()]
				var gap: Dictionary = s.world.input_gap(source, source.flow.reason, s)
				if not gap.is_empty():
					hint.text += " " + B.t("Belt missing at %d, %d.") % [gap.cell.x, gap.cell.y]
		elif Freight.carrier_for(s, waiting) != null:
			action.text = B.t("Follow cargo")
	else:
		var first: String = s.limiting_cargo()
		if first.is_empty():
			title.text = B.t("All cargo received")
			hint.text = B.t("The dock has everything it needs. The lander launches automatically once all cargo is on board.")
		else:
			title.text = B.t("Loading lander")
			hint.text = B.t("%s · Without new deliveries the queue lasts %s. Still needed for launch · %d.") % [
				B.item_name(first), duration(s.reserve_ticks(first)), s.payload_goal(first) - s.received(first)]
	stop.hide()

# Sök bara när fönstret är öppet och lastningen står still. Välj närmaste
# lager som täcker hela bristen, annars det som kan avvara mest.
static func _available_stock(s, it: String, shortage: int) -> Dictionary:
	var dock := Vector2(B.DELIVERY.get_center())
	var best := {}
	var amount := 0
	var distance := INF
	for depot in s.depots_with(it):
		var spare: int = s.haul_spare(depot, it)
		if spare <= 0:
			continue
		var useful := mini(shortage, spare)
		var d := dock.distance_squared_to(Grid.storage_center(depot))
		if useful > amount or (useful == amount and d < distance):
			best = {"depot": depot, "spare": spare}
			amount = useful
			distance = d
	return best

func _act() -> void:
	if stock_id < 0:
		_investigate()
		return
	var s = hud.main.s
	var depot = s.world.find_id(stock_id)
	if depot != null and s.waiting_for() == stock_item and s.haul_spare(depot, stock_item) > 0:
		hud.show_freight_stop(Vector2i(depot.x, depot.y))
	else:
		_stamp.clear()
		refresh()

func _recipe(it: String) -> void:
	var s = hud.main.s
	if it == "drivcell" and not s.has_unlock("vatska"):
		if s.has_unlock("odling"):
			hud.show_book(true, "savskott")
		else:
			hud._focus_research("odling")
		return
	hud.show_book(true, it)

func _supply_text(s, it: String, carrier) -> String:
	if carrier != null:
		var state: String = hud.main.carrier_status(carrier)
		if carrier.state == "go":
			var next := Freight.arrival(s, carrier)
			if not next.is_empty() and next.st.k == "unload" and carrier.carry.get(it, 0) > 0:
				state = B.t("%d on board  ·  next stop in %d s") % [carrier.carry[it], ceili(next.ticks / float(B.TPS))]
		return Freight.vehicle_name(carrier) + "  ·  " + state
	if it == "kraftmodul":
		if not s.has_unlock("batteri"):
			return B.t("Research Battery logistics to build chargers.")
		return B.t("Two chargers + two assemblers · %d kW · %d/min") % [hud.ChargePlan.POWER, 60 / B.RECIPES.kraftmodul.seconds]
	if it == "drivcell":
		var available: int = hud.FuelPlan.in_storage(s)
		if available:
			return B.t("%d available in storage. Send to the dock.") % available
		if not s.has_unlock("vatska"):
			return B.t("Grow bark for resin, then research Liquids.") if s.has_unlock("odling") else B.t("Cut a small tree to unlock Cultivation research.")
	return B.t("Supply by belt from the ice field.") if it == "is" else B.t("Run a belt from a bottling plant.")

func _investigate() -> void:
	var s = hud.main.s
	if s.loaded():
		refresh()
		return
	var it: String = s.waiting_for()
	if it.is_empty():
		return
	var wrong: Dictionary = hud.advisor._wrong_cargo(s, it)
	if not wrong.is_empty():
		_focus()
		hud.main.focus_issue(wrong.focus)
		return
	var source := Report.stalled_source(s, it)
	if not source.is_empty():
		show_stop(source)
	elif Freight.carrier_for(s, it) != null:
		_follow(it)
	else:
		production(it)

func _follow(it: String) -> void:
	var c = Freight.carrier_for(hud.main.s, it)
	if c != null:
		hud.main.follow_carrier(c.id)

func production(it: String) -> void:
	hud.show_production(true)
	var panel = hud.production_panel
	panel.filter = 0
	panel.search.text = ""
	panel.selected = it
	panel._render()
	if panel._rows.has(it):
		panel._scroll.ensure_control_visible.call_deferred(panel._rows[it].button)

func _focus() -> void:
	hud.close_window()
	hud.end_flow()
	var main = hud.main
	if main.view == "bench":
		main._leave_bench()
	main.set_tool({"kind": "select"})
	main.selected_id = -1
	main.selected_robot = -1
	main.selected_carrier = -1

func show_stop(source: Dictionary) -> void:
	_focus()
	var missing: bool = source.kind == "instance" and source.flow.status == "starve"
	hud.main.selected_id = source.id
	hud.main.focus_issue({"kind": "starve" if missing else "input", "id": source.id, "x": source.x + 0.5 * source.w,
		"y": source.y + 0.5 * source.h, "item": source.flow.reason if missing else ""})

func show_pad() -> void:
	_focus()
	hud.main.focus_issue({"kind": "expedition", "id": "pad", "x": Lander.SITE.x, "y": Lander.SITE.z})

extends PanelContainer
## Kartan har ett eget mittfält. Bilpark, reläer och lager kan växa
## utan att flytta på kartan när någon lossar en ny vara.
const B = preload("res://scripts/sim/balance.gd")
const Game = preload("res://scripts/sim/game.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")

var hud
var hub_id := 0
var hubs := {}
var hub_marks := {}
var hub_list: VBoxContainer
var hub_tab: Button
var hub_title: Label
var stock_title: Label
var stock: GridContainer
var stock_buttons := {}
var stock_info: Label
var stock_side: PanelContainer
var fleet_side: PanelContainer
var garage: VBoxContainer
var vehicles := {}
var fleet_title: Label
var buy: Button
var buy_box: Button
var pack_button: Button
var pack_row := {}
var fit: Button
var no_vehicles: Label
var board: Button
var resources := {}
var ore := ""
var coverage: Label
var meter: ProgressBar
var field_hint: Label
var bearing_button: Button
var marks := {}
var aspect := AspectRatioContainer.new()
var clip := Control.new()
var power := preload("res://scripts/power_map.gd").new()
var power_btn: Button
var _power_hint: Label
var _ordinary := []
var detail := preload("res://scripts/map_detail.gd").new()
var marks_layer := Control.new()
var car_icon: Texture2D
var player_icon: Texture2D
var _focus_style: StyleBoxFlat
var _normal_style: StyleBoxFlat
var _faded := Color("a6c1d3")
var _board_no := 0
var _box_unlocked := false

func _row(gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row

func _side(width: int) -> PanelContainer:
	var panel: PanelContainer = hud._surface(Color("102234"), 9, 10, Color("2a4257"))
	panel.custom_minimum_size.x = width
	return panel

# Endast den lokala spelarens riktmärke. En kartmarkering ger varken
# räckvidd eller utforskning. Den försvinner vid ankomst eller Esc.
var destination := {}
var _compass := Control.new()
var _heading := Vector2.ZERO
var _distance := 0
var _searching := false
var _badge: StyleBoxFlat

# De tre långresorna beskrivs redan i uppdragen. Ge en grov
# sökriktning först när spelaren själv valt den tillgängliga varan.
func _search_deposit() -> void:
	var s = hud.main.s
	if not bearing_button.visible or ore not in s.item_catalog():
		return
	var nearest := {}
	var best := INF
	for field in hud._deposits(s):
		if field.item == ore:
			var d: float = s.player.distance_squared_to(field.at)
			if d < best:
				best = d
				nearest = field
	if not nearest.is_empty():
		guide_to(nearest.at, ore)

func guide_to(point: Vector2, item := "") -> void:
	var main = hud.main
	hud.show_map(false)
	hud.end_flow()
	main.stop_watch()
	main.stop_remote()
	if main.view == "bench":
		main.toggle_bench()
	destination = {"at": point, "item": item}
	update_guide()

func clear_guide() -> void:
	destination = {}
	_compass.hide()

func update_guide() -> void:
	if destination.is_empty():
		return
	var main = hud.main
	var s = main.s
	var delta: Vector2 = destination.at - s.player
	var arrived: bool = s.near_workbench() if destination.item == "" else delta.length() <= 3.5
	if main.view != "floor" or arrived or (s.mining != null and s.ore.get(s.mining.cell) == destination.item):
		clear_guide()
		return
	_compass.visible = not (hud.window_visible() or hud.menu_visible() or main.is_remote() or main.watch_robot >= 0 or not main.issue_focus.is_empty() or hud.flow_id >= 0)
	if not _compass.visible:
		return
	# Kameran lutar. Projicera en kort sträcka vid spelaren så att även
	# mål bakom kameran pekar rätt efter en vridning.
	var here: Vector3 = main._player_pos()
	_searching = destination.item != "" and not s.exploration.known(destination.at)
	var dir := delta.normalized()
	if _searching:
		dir = Vector2.from_angle(snappedf(dir.angle(), PI / 4.0))
	var start: Vector2 = main.camera.unproject_position(here)
	var end: Vector2 = main.camera.unproject_position(here + Vector3(dir.x, 0, dir.y))
	_heading = start.direction_to(end)
	_distance = ceili(delta.length())
	_compass.position = Vector2(hud.root.size.x * 0.5, 96).round()
	_compass.queue_redraw()

func _draw_guide() -> void:
	if destination.is_empty():
		return
	var label := B.item_name(destination.item) if destination.item != "" else B.t("Workbench")
	if _searching:
		label += "  ·  " + B.t("Approximate direction")
	else:
		label += "  ·  " + (B.t("1 tile") if _distance == 1 else B.t("%d tiles") % _distance)
	var font: Font = hud.root.get_theme_default_font()
	var width := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 108
	var x := -roundf(width * 0.5)
	_compass.draw_style_box(_badge, Rect2(x, -19, width, 38))
	var center := Vector2(x + 21, 0)
	_compass.draw_circle(center, 13, Color("091421"), true, -1, true)
	var side := _heading.orthogonal()
	_compass.draw_colored_polygon(PackedVector2Array([center + _heading * 10, center - _heading * 7 + side * 7, center - _heading * 4, center - _heading * 7 - side * 7]), Color("ffb64f"))
	var icon: Texture2D = hud.item_icon(destination.item) if destination.item != "" else hud.ui_icon("karta")
	_compass.draw_texture_rect(icon, Rect2(x + 40, -12, 24, 24), false)
	_compass.draw_string(font, Vector2(x + 68, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	_compass.draw_string(font, Vector2(x + width - 31, 5), "Esc", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _faded)

func setup(owner_hud) -> void:
	hud = owner_hud
	_badge = hud._flat(Color("102333f5"), Color("95703d"), 0, 0)
	_compass.mouse_filter = MOUSE_FILTER_IGNORE
	_compass.draw.connect(_draw_guide)
	_compass.hide()
	hud.root.add_child(_compass)
	var v: VBoxContainer = hud._column(8)
	add_child(v)
	var top := _row()
	v.add_child(top)
	var progress: VBoxContainer = hud._column(3)
	progress.size_flags_horizontal = SIZE_SHRINK_BEGIN
	progress.custom_minimum_size.x = 143
	progress.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(progress)
	_ordinary.append(progress)
	coverage = hud._small("")
	coverage.add_theme_color_override("font_color", Color("65e6d3"))
	coverage.mouse_filter = MOUSE_FILTER_STOP
	coverage.tooltip_text = B.t("Walk or drive to explore. Buildings reveal their surroundings. Powered field relays map their whole range. Explored areas stay visible.")
	progress.add_child(coverage)
	meter = ProgressBar.new()
	meter.custom_minimum_size.y = 5
	meter.show_percentage = false
	meter.step = 0.01
	meter.mouse_filter = MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background", hud._flat(Color("30495e"), Color.TRANSPARENT, 0, 0))
	meter.add_theme_stylebox_override("fill", hud._flat(Color("40dcc2"), Color.TRANSPARENT, 0, 0))
	progress.add_child(meter)
	var links := ScrollContainer.new()
	links.size_flags_horizontal = SIZE_EXPAND_FILL
	links.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	links.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	links.custom_minimum_size.y = 36
	links.size_flags_vertical = SIZE_SHRINK_CENTER
	var info := _row(8)
	links.add_child(info)
	field_hint = hud._small("")
	field_hint.add_theme_color_override("font_color", _faded)
	info.add_child(field_hint)
	bearing_button = hud._top(B.t("Show direction"), "karta", _search_deposit, B.t("Follow the compass to explore. Distance appears when you discover the deposit."))
	bearing_button.hide()
	info.add_child(bearing_button)
	hud.map_relays_box = _row(5)
	info.add_child(hud.map_relays_box)
	top.add_child(links)
	_ordinary.append(links)
	_power_hint = hud._small(B.t("Select a grid or a machine. Drag to pan and scroll to zoom."))
	_power_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_power_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_power_hint.hide()
	top.add_child(_power_hint)
	power_btn = hud._top(B.t("Power grids"), "bolt", func(): set_power(not power.visible))
	power_btn.toggle_mode = true
	power_btn.custom_minimum_size.x = 100 if B.lang == "sv" else 132
	top.add_child(power_btn)
	hud.map_lines = hud._top(B.t("Transport"), "bil", func(): hud.show_lines(), B.t("Show lines, cargo and arrivals"))
	top.add_child(hud.map_lines)
	hud.map_zoom_btn = hud._top(B.t("Zoom in"), "sok", func():
		if power.visible:
			power.toggle_zoom()
			return
		hud.map_zoom = not hud.map_zoom
		hud.map_vehicle = 0
		hub_id = 0
		hud.map_focus = null
		hud.map_t = 0.0, B.t("The scroll wheel also zooms, in on the spot you point at"))
	top.add_child(hud.map_zoom_btn)
	var middle := _row(10)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(middle)
	_ordinary.append(middle)
	v.add_child(power)
	power.setup(hud)
	power.hide()
	hidden.connect(func(): set_power(false))
	stock_side = _side(174)
	middle.add_child(stock_side)
	var left: VBoxContainer = hud._column(6)
	stock_side.add_child(left)
	hub_title = hud._group_label(B.t("Warehouses"))
	left.add_child(hub_title)
	hub_tab = hud._button(B.t("Show all storages"), func(): focus_hub(0))
	hub_tab.add_theme_font_size_override("font_size", 13)
	left.add_child(hub_tab)
	var hub_scroll := ScrollContainer.new()
	hub_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(hub_scroll)
	hub_list = hud._column(3)
	hub_scroll.add_child(hub_list)
	stock_title = hud._group_label(B.t("In storage"))
	stock_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(stock_title)
	var sc: ScrollContainer = hud._scroll()
	left.add_child(sc)
	stock = GridContainer.new()
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	stock.add_theme_constant_override("h_separation", 6)
	stock.add_theme_constant_override("v_separation", 3)
	sc.add_child(stock)
	stock_info = hud._small("")
	stock_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stock_info.add_theme_color_override("font_color", _faded)
	stock_info.visible = false
	left.add_child(stock_info)
	var frame: PanelContainer = hud._surface(Color("0b1927"), 1, 1, Color("30495e"))
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(frame)
	# Själva kartbilden begränsar alla ritlager, även i en bred eller hög ram.
	aspect.custom_minimum_size = Vector2(260, 182)
	aspect.ratio = float(B.WORLD_W) / B.WORLD_H
	frame.add_child(aspect)
	clip.clip_contents = true
	aspect.add_child(clip)
	var canvas := TextureRect.new()
	hud.map_rect = canvas
	canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	canvas.stretch_mode = TextureRect.STRETCH_SCALE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.mouse_filter = MOUSE_FILTER_STOP
	canvas.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	canvas.gui_input.connect(hud._on_map_input)
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	marks_layer.mouse_filter = MOUSE_FILTER_IGNORE
	marks_layer.draw.connect(hud._draw_map_icons)
	for layer in [canvas, detail, marks_layer]:
		clip.add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fleet_side = _side(192)
	middle.add_child(fleet_side)
	var right: VBoxContainer = hud._column(7)
	fleet_side.add_child(right)
	fleet_title = hud._group_label(B.t("Vehicles"))
	right.add_child(fleet_title)
	no_vehicles = hud._small(B.t("Build your first vehicle here. Use G to get in or out."))
	no_vehicles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	no_vehicles.modulate = _faded
	right.add_child(no_vehicles)
	var park: ScrollContainer = hud._scroll()
	right.add_child(park)
	garage = hud._column(5)
	park.add_child(garage)
	board = hud._cta("", func():
		var auto = hud.main.s.auto_truck(_board_no)
		hud.close_window()
		if auto != null:
			hud.show_lines(auto.line)
		else:
			hud.main.switch_car(_board_no), "", true)
	right.add_child(board)
	fit = hud._button(B.t("Build flatbed"), func(): hud.request_flatbed(_board_no), B.t("Costs: %s") % Game.cost_text(B.TRUCK_COST))
	hud.payment_tip(fit, B.TRUCK_COST)
	fit.name = "FitFlatbed"
	fit.icon = hud.vehicle_icon({})
	fit.add_theme_constant_override("icon_max_width", 32)
	fit.add_theme_font_size_override("font_size", 14)
	right.add_child(fit)
	buy = hud._button(B.t("Build car"), hud.request_vehicle, B.t("Costs: %s") % Game.cost_text(B.CAR_COST))
	hud.payment_tip(buy, B.CAR_COST)
	buy.icon = hud.vehicle_icon(null)
	buy.add_theme_constant_override("icon_max_width", 28)
	buy.add_theme_font_size_override("font_size", 14)
	right.add_child(buy)
	buy_box = hud.box_truck_button()
	right.add_child(buy_box)
	pack_button = hud.pack_button()
	pack_button.text = B.t("Build supply van")
	pack_button.add_theme_font_size_override("font_size",14)
	right.add_child(pack_button)
	middle.resized.connect(_fit_sides)
	stock_side.visibility_changed.connect(_fit_sides)
	fleet_side.visibility_changed.connect(_fit_sides)
	_normal_style = hud._flat(Color("1a3045"), Color("294155"), 6, 6)
	_focus_style = hud._flat(Color("413425"), hud.ACCENT, 6, 6)
	car_icon = Models.icons.model_icon("map_car", "car", 145.0, 76)
	player_icon = Models.icons.tool_icon({"kind": "select"})
	_legend(v)

func set_power(on: bool) -> void:
	power_btn.set_pressed_no_signal(on)
	if on == power.visible:
		return
	for panel in _ordinary:
		panel.visible = not on
	hud.map_lines.visible = not on and hud.main.s.has_unlock("barare")
	_power_hint.visible = on
	power.visible = on
	if on:
		hud._map_base_ready(hud.main.s)
		power.refresh(true)
	else:
		power.clear()
	hud.map_t = 0.0

## Fördela bara ytan utanför den skalenliga kartan. Hela världen och
## närbilden har samma proportioner. Små fönster behåller en smal lista.
func _fit_sides() -> void:
	var middle: Control = stock_side.get_parent()
	var map_width := ceili(middle.size.y * float(B.WORLD_W) / B.WORLD_H)
	var spare := int(middle.size.x) - map_width
	var fleet_width := 222 if _box_unlocked else 192
	if fleet_side.visible:
		spare -= fleet_width + 10
	if stock_side.visible:
		var width := clampi(spare - 10, 174, 420)
		stock_side.custom_minimum_size.x = width
		stock.columns = 2 if width >= 344 else 1
		spare -= width + 10
	fleet_side.custom_minimum_size.x = fleet_width + clampi(spare, 0, 160)
	_fit_hubs()

func _fit_hubs() -> void:
	var rows := maxi(3, floori(stock_side.get_parent().size.y / 114.0))
	hub_list.get_parent().custom_minimum_size.y = mini(rows, hubs.size()) * 38

func update_exploration(s) -> void:
	var percent: float = s.exploration.fraction() * 100.0
	meter.value = percent
	bearing_button.visible = false
	var amount := "%.1f" % percent
	coverage.text = B.t("Explored %s%%") % (amount.replace(".", ",") if B.lang == "sv" else amount)
	if ore.is_empty() and Game.Field.active(s):
		field_hint.visible = true
		var goal := Game.Field.target(s)
		var label := B.t("Orange ring · Bauxite") if goal == Game.Field.SITE else B.t("Orange ring · Garage")
		field_hint.text = label + "  ·  " + B.t("%d tiles") % ceili(s.player.distance_to(goal))
		return
	field_hint.visible = ore != "" or s.relays().is_empty()
	if ore.is_empty():
		field_hint.text = B.t("Dark areas are unexplored. Walk or drive to reveal them.")
		return
	var count := 0
	var nearby := 0
	var region: Rect2i = hud.map_region(s)
	for field in hud.map_fields(s):
		if field.item == ore:
			count += 1
			if region.has_point(Vector2i(field.at.floor())):
				nearby += 1
	var hint := B.t("No known deposits yet")
	if count == 0 and ore in ["is", "bauxit", "litium"] and ore in s.item_catalog():
		bearing_button.visible = hud._deposits(s).any(func(f): return f.item == ore)
	if count > 0:
		hint = B.t("One known deposit") if count == 1 else B.t("%d known deposits") % count
		if nearby == 0:
			hint += "  ·  " + B.t("Zoom out")
		elif s.relays().is_empty():
			hint += "  ·  " + B.t("Click a deposit to get directions.")
	field_hint.text = B.item_name(ore) + "  ·  " + hint

func highlight_ore(item: String) -> void:
	ore = item
	bearing_button.hide()
	for key in resources:
		resources[key].set_pressed_no_signal(key == ore)
	hud.map_t = 0.0
	marks_layer.queue_redraw()

func _legend(parent: Control) -> void:
	var tray: PanelContainer = hud._surface(Color("0e2031"), 8, 6, Color("2a4155"))
	parent.add_child(tray)
	_ordinary.append(tray)
	var body: VBoxContainer = hud._column(6)
	tray.add_child(body)
	var minerals := HFlowContainer.new()
	minerals.alignment = FlowContainer.ALIGNMENT_CENTER
	minerals.add_theme_constant_override("h_separation", 6)
	body.add_child(minerals)
	for it in B.RAW:
		var item: String = it
		var b: Button = hud._button(B.item_name(it), func():
			highlight_ore("" if ore == item else item), B.t("Highlight known %s deposits. Click again to show all.") % B.item_name(it).to_lower())
		b.icon = hud.item_icon(it)
		b.toggle_mode = true
		b.custom_minimum_size.x = 94
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_constant_override("icon_max_width", 23)
		b.add_theme_constant_override("h_separation", 5)
		b.add_theme_stylebox_override("normal", hud._flat(Color("192f43"), Color.TRANSPARENT, 7, 3))
		minerals.add_child(b)
		resources[it] = b
	var features := HFlowContainer.new()
	features.alignment = FlowContainer.ALIGNMENT_CENTER
	features.add_theme_constant_override("h_separation", 10)
	body.add_child(features)
	_key(features, player_icon, B.t("You"))
	_key(features, car_icon, B.t("Car"))
	_key(features, Models.icons.model_icon("map_dock", "dock", 35.0, 72), B.t("Garage & dock"))
	_key(features, Models.icons.model_icon("map_tree", "tree", 35.0, 64), B.t("Forest"))
	_key(features, hud.ui_icon("mountain"), B.t("Mountain"), Color("b0b4bf"))
	_key(features, hud.ui_icon("lake"), B.t("Lake"), Color("6dc1ff"))
	_key(features, Models.icons.tool_icon({"kind": "copy"}), B.t("Containers"))
	_key(features, Models.icons.tool_icon({"kind": "drill"}), B.t("Drills"))
	_key(features, Models.icons.tool_icon({"kind": "rela"}), B.t("Field relay"), Color.WHITE, B.t("Click inside a relay circle to build there remotely."))
	_key(features, hud.ui_icon("halt"), B.t("Stopped"), Color("ff7967"), B.t("No power or empty deposit"))
	_key(features, hud.ui_icon("wait"), B.t("Waiting"), Color("ffb64f"), B.t("Waiting for input"))

func _key(line: Control, tex: Texture2D, caption: String, color := Color.WHITE, tip := "") -> void:
	var pair := _row(4)
	pair.mouse_filter = MOUSE_FILTER_STOP
	pair.tooltip_text = tip
	line.add_child(pair)
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = color
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	pair.add_child(icon)
	var label: Label = hud._small(caption)
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	pair.add_child(label)

func focus_hub(id: int) -> void:
	hub_id = 0 if hub_id == id else id
	var d = hud.main.s.world.find_id(hub_id) if hub_id > 0 else null
	hud.map_focus = Grid.storage_center(d) if d != null else null
	hud.map_vehicle = 0
	hud.map_zoom = d != null
	hud.map_item = ""
	hud.map_t = 0.0

func locations(s, item: String) -> Array:
	if hub_id == 0:
		return s.depots_with(item)
	var d = s.world.find_id(hub_id)
	return [d] if d != null and d.get("inv", {}).has(item) else []

func update_hubs(s):
	var found := {}
	var selected = null
	for d in s.depots():
		if not d.has("hub"):
			continue
		var id: int = d.id
		found[id] = true
		if id == hub_id:
			selected = d
		if not hubs.has(id):
			var b: Button = hud._button("", func(): focus_hub(id))
			b.icon = Models.icons.tool_icon({"kind":"central"})
			b.toggle_mode = true
			b.clip_text = true
			b.custom_minimum_size.y = 31
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_constant_override("icon_max_width", 23)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			hub_list.add_child(b)
			hubs[id] = b
		var btn: Button = hubs[id]
		var capacity := "%d/%d" % [Grid.inv_slots(d), B.HUB_SLOTS]
		btn.text = Grid.hub_title(d) if d.has("title") else "%d   ·   %s" % [d.hub, capacity]
		btn.set_pressed_no_signal(hub_id == id)
		btn.tooltip_text = Grid.hub_title(d) + "  ·  " + capacity + "  (%d, %d)\n" % [d.x, d.y] + B.t("Click to locate this warehouse and see only its stock.")
	for id in hubs.keys():
		if not found.has(id):
			hubs[id].queue_free()
			hubs.erase(id)
	if selected == null and hub_id != 0:
		focus_hub(0)
	hub_title.visible = not hubs.is_empty() and selected == null
	hub_tab.visible = selected != null
	hub_list.get_parent().visible = not hubs.is_empty()
	_fit_hubs()
	stock_title.text = B.t("In storage").to_upper() if selected == null else Grid.hub_title(selected).to_upper()
	if selected != null and selected.inv.is_empty():
		stock_title.text = B.t("Storage empty")
	return selected

func draw_hubs(at: Callable, inside: Rect2, dr: Rect2) -> void:
	hub_marks.clear()
	var map := marks_layer
	var s = hud.main.s
	if hud.map_item != "":
		return
	var player: Vector2 = at.call(s.player)
	var limit := dr.grow(-16)
	var occupied := marks.values()
	occupied.append(player)
	for d in s.depots():
		if not hubs.has(d.id) or not d.has("hub") or not inside.has_point(Grid.storage_center(d)):
			continue
		var origin: Vector2 = at.call(Grid.storage_center(d))
		var center := origin
		for j in 25:
			if j > 0:
				center = origin + Vector2.LEFT.rotated((j - 1) * TAU / 8.0) * (34 + ((j - 1) / 8) * 31)
			center = center.clamp(limit.position, limit.end)
			if occupied.all(func(p): return center.distance_to(p) >= 32):
				break
		occupied.append(center)
		hub_marks[d.id] = center
		var color: Color = hud.ACCENT if hub_id == d.id else Color("49e4c5")
		if origin.distance_to(center) > 5.0:
			map.draw_line(origin.lerp(center, 0.33), center, color, 1.5, true)
		map.draw_circle(center, 15.5, color)
		map.draw_circle(center, 14, Color("0d1926"))
		map.draw_texture_rect(hubs[d.id].icon, Rect2(center - Vector2(13, 9), Vector2(17, 18)), false)
		map.draw_string(ThemeDB.fallback_font, center + Vector2(2, 4), str(d.hub), HORIZONTAL_ALIGNMENT_CENTER, 11, 12, Color.WHITE)

func update_stock(s, totals: Dictionary) -> void:
	stock_side.visible = not totals.is_empty() or not hubs.is_empty()
	if stock_buttons.is_empty() and not totals.is_empty():
		for it in B.ITEMS:
			var item: String = it
			var b: Button = hud._button(B.item_name(item), func():
				hud.map_item = "" if hud.map_item == item else item
				hud.map_t = 0.0, B.t("Show on the map which storages have %s") % B.item_name(it).to_lower())
			b.icon = hud.item_icon(item)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.custom_minimum_size.y = 30
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_constant_override("icon_max_width", 20)
			b.add_theme_stylebox_override("normal", hud._flat(Color("192f43"), Color.TRANSPARENT, 5, 3))
			b.add_theme_stylebox_override("pressed", hud._flat(Color("423322"), hud.ACCENT, 5, 3))
			b.toggle_mode = true
			stock.add_child(b)
			stock_buttons[item] = b
	for it in stock_buttons:
		var btn: Button = stock_buttons[it]
		btn.visible = totals.has(it)
		if btn.visible:
			btn.text = "%s  %d" % [B.item_name(it), totals[it]]
			btn.tooltip_text = btn.text + "\n" + (B.t("Show on the map which storages have %s") % B.item_name(it).to_lower())
			btn.set_pressed_no_signal(hud.map_item == it)
	stock_info.visible = hud.map_item != ""
	if stock_info.visible:
		var places := []
		for d in locations(s, hud.map_item):
			var dir := Game.trouble_where([{"x": d.x + 0.5, "y": d.y + 0.5}], s.player)
			places.append("%d %s" % [d.inv[hud.map_item], dir if dir != "" else B.t("right here")])
		stock_info.text = B.t("%s in %d storages") % [B.item_name(hud.map_item), places.size()]
		stock_info.tooltip_text = "\n".join(places)

func _vehicle_row(no: int) -> Dictionary:
	var b: Button = hud._button("", hud.show_pack if no == 0 else hud.focus_vehicle.bind(no))
	b.custom_minimum_size.y = 60
	var col: VBoxContainer = hud._column(2)
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	var head := _row(5)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(head)
	var icon := TextureRect.new()
	icon.texture = car_icon
	icon.custom_minimum_size = Vector2(25, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var title: Label = hud._small("")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(title)
	var cargo: Label = hud._small("")
	cargo.mouse_filter = MOUSE_FILTER_IGNORE
	cargo.add_theme_color_override("font_color", hud.MINT)
	head.add_child(cargo)
	var status: Label = hud._small("")
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", _faded)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(status)
	garage.add_child(b)
	return {"btn": b, "title": title, "status": status, "cargo": cargo, "icon": icon}

func update_vehicles(s) -> void:
	var unlocked: bool = s.has_unlock("lastbil")
	var van = s.pack_van()
	var count: int = s.cars.size() + int(van != null)
	fleet_side.visible = count > 0 or s.has_unlock("bil") or unlocked
	no_vehicles.visible = count == 0
	if unlocked != _box_unlocked:
		_box_unlocked = unlocked
		_fit_sides()
	fleet_title.text = "%s   %d" % [B.t("Vehicles").to_upper(), count]
	for no in vehicles.keys():
		if no > s.cars.size():
			vehicles[no].btn.queue_free()
			vehicles.erase(no)
	for i in s.cars.size():
		var no: int = i + 1
		if not vehicles.has(no):
			vehicles[no] = _vehicle_row(no)
		var row: Dictionary = vehicles[no]
		var car: Dictionary = s.cars[i]
		var bed = s.vehicle_bed(no)
		var label: String = s.vehicle_name(no)
		row.icon.texture = hud.vehicle_icon(bed)
		row.title.text = label
		row.title.modulate = hud.ACCENT if no == hud.map_vehicle else Color.WHITE
		row.btn.add_theme_stylebox_override("normal", _focus_style if no == hud.map_vehicle else _normal_style)
		var distance := Game.trouble_where([car], s.player)
		if distance == "":
			distance = B.t("Nearby") if s.car_distance(no) <= Game.CAR_REACH else B.t("%d tiles away") % roundi(s.car_distance(no))
		row.status.text = B.t("Driving") if s.in_car and s.car_no == no else distance
		var auto = s.auto_truck(no)
		if auto != null:
			row.status.text = B.t("Line %d") % auto.line + " · " + hud.main.carrier_status(auto)
			bed = {"box": true, "inv": auto.carry}
		row.cargo.text = "%d/%d" % [Grid.inv_slots(bed), Game.cargo_slots(bed)] if bed != null else ""
		var tip := [B.t("Locate %s on the map") % label.to_lower(), "%d, %d" % [floori(car.x), floori(car.y)]]
		if bed != null:
			for it in bed.inv:
				tip.append("%d %s" % [bed.inv[it], B.item_name(it)])
		row.btn.tooltip_text = "\n".join(tip)
	_board_no = s.car_no if s.in_car or hud.map_vehicle == 0 else hud.map_vehicle
	var floor_view: bool = hud.main.view == "floor" and not hud.main.is_remote()
	var truck = s.auto_truck(_board_no) if _board_no > 0 else null
	board.visible = floor_view and _board_no > 0 and _board_no <= s.cars.size() and (truck != null or s.car_distance(_board_no) <= Game.CAR_REACH)
	if board.visible and truck != null:
		board.text = B.t("Line %d") % truck.line + "  ·  " + B.t("Transport")
	elif board.visible:
		var title: String = vehicles[_board_no].title.text
		board.text = (B.t("Get out of %s") if s.in_car else B.t("Get in %s")) % title.to_lower()
	fit.visible = board.visible and unlocked and s.vehicle_bed(_board_no) == null
	fit.disabled = hud.main.car_pending
	buy.visible = floor_view and not s.in_car and s.has_unlock("bil")
	buy.disabled = hud.main.car_pending
	buy_box.visible = buy.visible and unlocked
	buy_box.disabled = buy.disabled
	pack_button.visible = floor_view and s.has_unlock("barare") and van == null
	if van != null:
		if pack_row.is_empty():
			pack_row = _vehicle_row(0)
			pack_row.icon.texture = hud.pack_icon()
			pack_row.title.text = B.t("Supply van")
			pack_row.title.modulate = Game.PackVan.COLOR
			pack_row.btn.add_theme_stylebox_override("normal", _normal_style)
		garage.move_child(pack_row.btn,-1)
		pack_row.btn.show()
		pack_row.status.text = Game.PackVan.state_text(van)
		pack_row.cargo.text = "%d/%d" % [Grid.inv_slots({"inv":van.carry}),Game.PackVan.SLOTS]
		pack_row.btn.tooltip_text = B.t("Standing needs") + " · Q\n" + B.t("%d tiles away") % roundi(van.pos.distance_to(s.player))
	elif not pack_row.is_empty():
		pack_row.btn.hide()

func draw_vehicles(at: Callable, inside: Rect2, dr: Rect2) -> void:
	var map := marks_layer
	var s = hud.main.s
	marks.clear()
	var player: Vector2 = at.call(s.player)
	# Bilar på samma parkeringsplats får egna skyltar med linjer till rätt ruta.
	for i in s.cars.size():
		var c: Dictionary = s.cars[i]
		var world := Vector2(c.x, c.y)
		if not inside.has_point(world):
			continue
		var p: Vector2 = at.call(world)
		var center := p
		var no: int = i + 1
		var chosen: bool = hud.map_vehicle == no
		var bounds := dr.grow(-17.0)
		for j in 33:
			if j > 0:
				center = p + Vector2.UP.rotated((j - 1) * TAU / 8.0) * (31 + ((j - 1) / 8) * 29)
			center = center.clamp(bounds.position, bounds.end)
			if not s.in_car and center.distance_to(player) < 27.0:
				continue
			if marks.values().all(func(v): return center.distance_to(v) >= 29.0):
				break
		marks[no] = center
		var col: Color = Color.WHITE if s.in_car and s.car_no == no else hud.ACCENT
		if chosen:
			map.draw_circle(center, 18, Color("ffad3f75"))
		map.draw_line(p, center, Color("122133"), 4.0, true)
		map.draw_line(p, center, col, 2.0, true)
		map.draw_circle(p, 3.0, col)
		var box := Rect2(center - Vector2(14, 11), Vector2(28, 22))
		map.draw_style_box(_focus_style if chosen else _normal_style, box)
		var icon: Texture2D = hud.vehicle_icon(s.vehicle_bed(no))
		map.draw_texture_rect(icon, Rect2(center - Vector2(13, 9), Vector2(17, 18)), false)
		map.draw_string(ThemeDB.fallback_font, center + Vector2(1, 4), str(no), HORIZONTAL_ALIGNMENT_CENTER, 12, 12, col)
	if inside.has_point(s.player) and not s.in_car:
		map.draw_circle(player, 12, Color("f6f9ff"))
		map.draw_circle(player, 10.5, Color("132130"))
		map.draw_texture_rect(player_icon, Rect2(player - Vector2(10,10), Vector2(20,20)), false)

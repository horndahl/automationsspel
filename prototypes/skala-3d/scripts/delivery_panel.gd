extends HBoxContainer
## Samma översikt från toppraden, ett lager eller ett fordon. Knappval och kartläge
## ligger kvar medan saldon och fordonspositioner förändras.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Planner = preload("res://scripts/delivery_path.gd")
const GOLD := Color("ffb248")
const MINT := Color("41ebcd")
const BLUE := Color("a6c4d9")
const INK := Color("0d1d2e")
const WORLD := Rect2(Vector2(B.WORLD_X0,B.WORLD_Y0),Vector2(B.WORLD_W,B.WORLD_H))

var hud
var s
var home := 0
var dest := 0
var kind := "van"
var assign := 0
var editing := false
var recording := 0
var manifest_labels := []
var costs := {}
var via := PackedVector2Array()
var path := PackedVector2Array()
var worker: Thread
var planner := Planner.new()
var request := {}
var busy := false
var scene_key := 0
var controls: VBoxContainer
var body: VBoxContainer
var map: Control
var terrain: Texture2D
var stamp := []
var centre := Vector2.ZERO
var span := 92.0
var _fit_all := true
var hover := 0
var amounts := {}
var statuses := {}
var selected_vehicle := 0
var recalculate := {}
var status: Label
var start: Button
var hints: Label
var refresh_time := 0.0
var selector

func open_picker(other: bool) -> void:
	if selector != null:
		selector.search.grab_focus()
		selector.search.select_all()
		return
	if D.depot(s, home) == null:
		return
	selector = preload("res://scripts/depot_picker.gd").new()
	hud.distribution_panel.add_child(selector)
	selector.setup(self, other)

func close_picker() -> void:
	if selector != null:
		hud.distribution_panel.remove_child(selector)
		selector.queue_free()
		selector = null

func _storage_button(id: int, other: bool) -> Button:
	var caption := B.t("Choose storage from list") if id == 0 else D.title(D.depot(s, id))
	var button: Button = hud._top(caption, "sok", open_picker.bind(other), B.t("Compare requests and available stock") + "  ·  Ctrl+F")
	button.name = "OtherStorage" if other else "Home"
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_constant_override("h_separation", 10)
	button.add_theme_stylebox_override("normal", hud._flat(Color("20384d"), Color("466681"), 10, 6))
	return button

func setup(ui, id: int, link: bool) -> void:
	hud = ui
	s = hud.main.s
	add_theme_constant_override("separation", 14)
	size_flags_vertical = SIZE_EXPAND_FILL
	var left: VBoxContainer = hud._column(7)
	add_child(left)
	var tools := HBoxContainer.new()
	left.add_child(tools)
	var title: Label = hud._group_label(B.t("Supply areas"))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	tools.add_child(title)
	tools.add_child(hud._button(B.t("Fit all"), _fit))
	tools.add_child(hud._button("−", func(): _zoom(1.6)))
	tools.add_child(hud._button("+", func(): _zoom(0.625)))
	map = Control.new()
	map.name = "DeliveryMap"
	map.texture_filter = TEXTURE_FILTER_NEAREST
	map.clip_contents = true
	map.custom_minimum_size = Vector2(260, 214)
	map.resized.connect(func():
		if selected_vehicle != 0 and not _fit_all:
			refresh_route(selected_vehicle)
		elif _fit_all:
			_fit()
		else:
			map.queue_redraw())
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	map.mouse_force_pass_scroll_events = false
	map.draw.connect(_draw_map)
	map.gui_input.connect(_input_map)
	map.mouse_exited.connect(func():
		hover = 0
		map.queue_redraw())
	left.add_child(map)
	hints = _note("")
	left.add_child(hints)
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 12)
	for k in D.VEHICLES:
		var chip: Label = hud._small("● " + D.label(k))
		chip.add_theme_color_override("font_color", Color(D.VEHICLES[k].color))
		key.add_child(chip)
	left.add_child(key)
	controls = hud._column(8)
	controls.custom_minimum_size.x = 416
	controls.size_flags_stretch_ratio = 0.65
	add_child(controls)
	var scroll: ScrollContainer = hud._scroll(0, 260)
	body = hud._column(8)
	scroll.add_child(body)
	controls.add_child(scroll)
	home = id if D.depot(s, id) != null else (int(s.depots()[0].id) if not s.depots().is_empty() else 0)
	editing = link and home != 0
	_fit()
	_rebuild()

func _note(text: String, color := BLUE) -> Label:
	var l: Label = hud._small(text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	return l

func focus_vehicle(id: int) -> void:
	var v = D.vehicle(s, id)
	if v == null or editing:
		return
	selected_vehicle = id
	home = v.home
	body.get_parent().scroll_vertical = 0
	_rebuild()
	refresh_route(id)

func refresh_route(id: int) -> void:
	var v = D.vehicle(s, id)
	if v == null or editing:
		return
	_fit_all = false
	var bounds := Rect2(v.pos, Vector2.ZERO)
	for leg in v.legs:
		if v.to != 0 and v.index >= 0 and leg.id != v.legs[v.index].id:
			continue
		for point in leg.path:
			bounds = bounds.expand(point)
	if v.has("detour"):
		for point in D.Road.remaining(v):
			bounds = bounds.expand(point)
	centre = bounds.get_center()
	span = _fit_span(bounds.size)
	refresh_time = 0
	map.queue_redraw()

func _fit() -> void:
	_fit_all = true
	var a = D.depot(s, home)
	var box := WORLD
	if a != null:
		box = Rect2(Grid.storage_center(a), Vector2.ZERO)
		for e in s.depots():
			box = box.expand(Grid.storage_center(e))
	centre = box.get_center()
	span = _fit_span(box.size)
	map.queue_redraw()

func _fit_span(extent: Vector2) -> float:
	# Samma skala längs båda axlarna, med plats för lagrens namn.
	var aspect := map.size.x / maxf(1, map.size.y)
	return maxf(34.0, maxf(extent.x + 10, (extent.y + 10) * aspect) * 1.12)

func _zoom(factor: float, point = null) -> void:
	_fit_all = false
	var prev := span
	span = clampf(span * factor, 16, maxf(1050, _fit_span(WORLD.size)))
	if point != null:
		centre += (point - map.size * 0.5) * (prev - span) / map.size.x
	map.queue_redraw()

func _pixel(p: Vector2) -> Vector2:
	return (p - centre) * map.size.x / span + map.size * 0.5

func _near(p: Vector2) -> int:
	var best := 19.0
	var id := 0
	for e in s.depots():
		var d := _pixel(Grid.storage_center(e)).distance_to(p)
		if d < best:
			best = d
			id = e.id
	return id

func _input_map(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		if ev.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_fit_all = false
			centre = (centre - ev.relative * span / map.size.x).clamp(WORLD.position, WORLD.end)
			hover = 0
		else:
			hover = _near(ev.position)
		map.queue_redraw()
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	map.accept_event()
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(0.72 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.72, ev.position)
		hover = _near(ev.position)
	elif ev.button_index == MOUSE_BUTTON_LEFT:
		hover = 0
		map.queue_redraw()
		if not editing:
			for car in s.couriers:
				if _pixel(car.pos).distance_to(ev.position) < 10:
					focus_vehicle(car.id)
					return
		var id := _near(ev.position)
		if not editing and id > 0:
			_home(id)
		elif editing and id > 0 and id != home:
			_target(id)
		elif editing and dest != 0 and id == 0 and via.size() < 12:
			var p: Vector2 = centre + (ev.position - map.size * 0.5) * span / map.size.x
			if WORLD.has_point(p):
				recording = 0
				via.append(p.floor() + Vector2(0.5, 0.5))
				_plan()
				_rebuild()

func _docks(a: int, b: int, pts: PackedVector2Array, col: Color) -> void:
	if pts.is_empty():
		return
	for pair in [[a,pts[0]],[b,pts[-1]]]:
		var e = D.depot(s,pair[0])
		if e != null:
			var p := _pixel(pair[1])
			map.draw_dashed_line(p,_pixel(Grid.storage_center(e)),col,1.8,4.0)
			map.draw_circle(p,4.0,col)

func _route(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 2:
		return
	var line := PackedVector2Array()
	for p in pts:
		line.append(_pixel(p))
	map.draw_polyline(line, INK, 6, true)
	map.draw_polyline(line, col, 3, true)

func _tag(p: Vector2, text: String, col: Color, fs := 13) -> void:
	var font: Font = get_theme_default_font()
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(clampf(p.x - size.x / 2, 6, map.size.x - size.x - 6), p.y)
	map.draw_rect(Rect2(pos - Vector2(5, size.y-3), size + Vector2(10,4)), Color("0b1929ee"))
	map.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_map() -> void:
	map.draw_rect(Rect2(Vector2.ZERO, map.size), INK)
	if terrain:
		var region := Rect2(_pixel(WORLD.position), WORLD.size * map.size.x / span)
		map.draw_texture_rect(terrain, region, false, Color("a0bec6"))
		map.draw_texture_rect(hud.map_cover(s), region, false)
	for v in s.couriers:
		var col := Color(D.VEHICLES[v.kind].color)
		if selected_vehicle and v.id != selected_vehicle:
			col.a = 0.19
		elif v.home != home:
			col.a = 0.45
		var zone := PackedVector2Array()
		for leg in v.legs:
			zone.append(_pixel(leg.path[-1]))
		zone.append(_pixel(v.legs[0].path[0]))
		if zone.size() > 2:
			var hull := Geometry2D.convex_hull(zone)
			if hull.size() >= 4:
				hull.remove_at(hull.size()-1)
				map.draw_colored_polygon(hull, Color(col, 0.15))
		for leg in v.legs:
			_route(leg.path, col)
			_docks(v.home,leg.id,leg.path,col)
		if v.has("detour"):
			_route(D.Road.remaining(v), GOLD)
	_route(path, GOLD)
	_docks(home,dest,path,GOLD)
	for p in via:
		map.draw_circle(_pixel(p), 5, GOLD)
	for e in s.depots():
		var p := _pixel(Grid.storage_center(e))
		if not Rect2(Vector2.ZERO, map.size).grow(15).has_point(p):
			continue
		var chosen: bool = e.id in [home,dest]
		var col := GOLD if e.id == home else (MINT if e.id == dest else Color.WHITE)
		var r := 13 if e.has("hub") else 10
		if chosen or hover == e.id:
			map.draw_circle(p,r+4,col,false,2,true)
		map.draw_circle(p,r,INK)
		var dim := Vector2.ONE * (r*1.6)
		map.draw_texture_rect(hud.Models.icons.tool_icon({"kind":"central" if e.has("hub") else "lager"}), Rect2(p - dim/2,dim), false)
		if (chosen or e.has("hub")) and hover == 0:
			_tag(p + Vector2(0,-20 if p.y>42 else 34), D.title(e).left(27), col)
	for v in s.couriers:
		var p := _pixel(v.pos)
		var dir := Vector2(-sin(v.dir), -cos(v.dir))
		var side := dir.orthogonal()
		if selected_vehicle == v.id or v.state == "blocked":
			map.draw_circle(p, 12, Color("ff7764") if v.state == "blocked" else GOLD, false, 2.5, true)
		map.draw_circle(p, 8, INK)
		map.draw_colored_polygon(PackedVector2Array([p+dir*7,p-dir*5+side*5,p-dir*5-side*5]),Color(D.VEHICLES[v.kind].color))
func _home(id: int) -> void:
	selected_vehicle = 0
	home = id
	_exit_editor()

func _exit_editor() -> void:
	close_picker()
	editing = false
	assign = 0
	recording = 0
	dest = 0
	via.clear()
	path.clear()
	request = {}
	_rebuild()

func _target(id: int) -> void:
	recording = 0
	dest = id
	via.clear()
	_plan()
	_rebuild()

func _plan() -> void:
	var a = D.depot(s, home)
	var b = D.depot(s, dest)
	path.clear()
	request = {}
	if a != null and b != null:
		request = Planner.snapshot(s, a, b, kind, D.vehicle(s, assign), via)

func _process(dt: float) -> void:
	if not is_visible_in_tree() or hud.main.s != s:
		return
	if worker != null and not worker.is_alive():
		var result: PackedVector2Array = worker.wait_to_finish()
		worker = null
		if request.is_empty() and editing:
			path = result
			_preview()
	if worker == null and not request.is_empty():
		worker = Thread.new()
		if worker.start(planner.plan.bind(request)) != OK:
			worker = null
			path = planner.plan(request)
			_preview()
		request = {}
	refresh_time -= dt
	if refresh_time > 0:
		return
	refresh_time = 0.14
	if _key() != scene_key:
		_rebuild()
	if selector != null:
		return
	if hud._map_base_ready(s):
		var img: Image = hud._map_structures(s)
		var key := [img.get_instance_id(), s.world.rev]
		if key != stamp:
			stamp = key
			if terrain == null:
				terrain = ImageTexture.create_from_image(img)
			else:
				(terrain as ImageTexture).update(img)
	_update_values()
	map.queue_redraw()

func _exit_tree() -> void:
	if worker:
		worker.wait_to_finish()
		worker = null

func _key() -> int:
	var e = D.depot(s, home)
	return hash([s.item_stamp(), s.depots().map(func(d): return [d.id,d.get("title","")]),
		s.couriers.map(func(v): return [v.id,v.legs.size()]),
		[e.get("want",{}), e.get("urgent",[]), e.get("disabled_supply",[]), e.get("drop_filter","")] if e != null else null])

func _pick_menu(items: Array, current, cb: Callable) -> OptionButton:
	var menu: OptionButton = hud._options(items,current,cb)
	menu.size_flags_horizontal = SIZE_EXPAND_FILL
	menu.fit_to_longest_item = false
	menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return menu

func _rebuild() -> void:
	amounts.clear()
	manifest_labels.clear()
	costs.clear()
	statuses.clear()
	recalculate.clear()
	if selected_vehicle and D.vehicle(s, selected_vehicle) == null:
		selected_vehicle = 0
	start = null
	status = null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if controls.get_child_count() > 1:
		var old := controls.get_child(0)
		controls.remove_child(old)
		old.queue_free()
	scene_key = _key()
	if s.depots().is_empty():
		close_picker()
		body.add_child(_note(B.t("Build two storages to set up distribution.")))
		if not s.couriers.is_empty():
			_fleet()
		return
	if editing and ((dest != 0 and D.depot(s,dest) == null) or (assign != 0 and D.vehicle(s,assign) == null)):
		_exit_editor()
		return
	if D.depot(s,home) == null:
		home = s.depots()[0].id
		_exit_editor()
		return
	var head := HBoxContainer.new()
	controls.add_child(head)
	controls.move_child(head, 0)
	head.add_child(_storage_button(home, false))
	head.add_child(hud._button(B.t("Show"), func():
		var e = D.depot(s,home)
		if e != null:
			hud.show_freight_stop(Vector2i(e.x,e.y))))
	if editing:
		_editor()
	elif selected_vehicle:
		_fleet()
		_needs(D.depot(s,home))
	else:
		_needs(D.depot(s,home))
		_fleet()
	hints.text = B.t("Pick the other storage. Click open ground to add a waypoint.") if editing else B.t("Select a storage. Scroll to zoom and right-drag to pan.")
	_update_values()
	map.queue_redraw()

func _needs(e: Dictionary) -> void:
	var toolbar := HBoxContainer.new()
	var parts := [["", B.t("Add a need")]]
	for item in B.ITEMS:
		if s.item_catalog().has(item) and not e.get("want",{}).has(item):
			parts.append([item, B.item_name(item)])
	var add: OptionButton = hud.product_options(parts,"",1,func(it):
		if it != "":
			hud.main.act("lager_want",[e.x,e.y,it,B.STACK]))
	add.size_flags_horizontal = SIZE_EXPAND_FILL
	add.name = "AddNeed"
	toolbar.add_child(add)
	var link: Button = hud.transport_link_button(func(): _edit(0), true)
	link.name = "NewLink"
	toolbar.add_child(link)
	body.add_child(toolbar)
	var wants: Dictionary = e.get("want",{})
	if wants.is_empty():
		body.add_child(_note(B.t("Set the stock to keep here. Other storages only send their surplus.")))
	else:
		var table := GridContainer.new()
		table.columns = 6
		table.add_theme_constant_override("h_separation", 6)
		for heading in [B.t("Item"),B.t("Stock"),B.t("Target"),B.t("En route"),"",""]:
			table.add_child(hud._group_label(heading))
		for item in B.ITEMS:
			if not wants.has(item):
				continue
			var it: String = item
			var tag := HBoxContainer.new()
			tag.size_flags_horizontal = SIZE_EXPAND_FILL
			var icon := TextureRect.new()
			icon.texture = hud.item_icon(it)
			icon.custom_minimum_size = Vector2(18,18)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tag.add_child(icon)
			var name_label: Label = hud._small(B.item_name(it))
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_label.size_flags_horizontal = SIZE_EXPAND_FILL
			tag.tooltip_text = name_label.text
			tag.add_child(name_label)
			table.add_child(tag)
			var count: Label = hud._small("")
			table.add_child(count)
			var options: Array = hud.FreightPanel.stock_targets(e)
			if not options.has(wants[it]):
				options.append(wants[it])
				options.sort()
			var pick := _pick_menu(options.map(func(n): return [n,str(n)]),wants[it],func(n): hud.main.act("lager_want",[e.x,e.y,it,n]))
			pick.size_flags_horizontal = SIZE_FILL
			pick.custom_minimum_size.x = 78
			table.add_child(pick)
			var arriving: Label = hud._small("")
			arriving.mouse_filter = MOUSE_FILTER_PASS
			table.add_child(arriving)
			amounts[it] = [count,arriving]
			var urgent := D.priority(e,it)
			var prio: Button = hud._button("★" if urgent else "☆",func(): hud.main.act("supply_rule",[e.id,"urgent",it,not urgent]),B.t("Load this item first"))
			if urgent:
				prio.modulate = GOLD
			table.add_child(prio)
			table.add_child(hud._button("×",func(): hud.main.act("lager_want",[e.x,e.y,it,-1]),B.t("Remove the wish")))
		body.add_child(table)
	body.add_child(hud._group_label(B.t("Accept deliveries from")))
	var modes := HFlowContainer.new()
	for m in D.MODES:
		var k: String = m
		var on := D.enabled(e,k)
		var btn: Button = hud._button(("✓ " if on else "– ") + D.label(k),func(): hud.main.act("supply_rule",[e.id,"disabled_supply",k,on]))
		btn.add_theme_font_size_override("font_size",14)
		btn.name = "Supply_" + k
		btn.modulate = MINT if on else BLUE
		if k == "air" and not s.has_unlock("lastdronare"):
			btn.disabled = true
			btn.tooltip_text = B.t("Research Cargo drones first (F).")
		modes.add_child(btn)
	body.add_child(modes)
	body.add_child(hud.FreightPanel.apprentice_editor(hud, e))

func _edit(id: int) -> void:
	selected_vehicle = 0
	assign = id
	recording = 0
	editing = true
	var v = D.vehicle(s,id)
	kind = v.kind if v != null else "van"
	dest = 0
	via.clear()
	path.clear()
	_rebuild()
	body.get_parent().scroll_vertical = 0

func _fleet() -> void:
	body.add_child(hud._group_label(B.t("Vehicles here · %d/%d in the world") % [s.couriers.size(), D.MAX_FLEET]))
	var vehicles: Array = s.couriers.duplicate()
	var lead = D.vehicle(s, selected_vehicle)
	if lead != null:
		vehicles.erase(lead)
		vehicles.push_front(lead)
	for vehicle in vehicles:
		var v: Dictionary = vehicle
		if D.depot(s,v.home) != null and v.home != home and not v.legs.any(func(leg): return leg.id == home):
			continue
		var card: PanelContainer = hud._surface(INK,10,7, GOLD if v.id == selected_vehicle else hud.EDGE)
		var box: VBoxContainer = hud._column(4)
		card.add_child(box)
		body.add_child(card)
		var row := HBoxContainer.new()
		box.add_child(row)
		var title: Label = hud._small("%s %d" % [D.label(v.kind),v.id])
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.add_theme_color_override("font_color", Color(D.VEHICLES[v.kind].color))
		row.add_child(title)
		row.add_child(hud._button(B.t("Follow"),func(): hud.main.follow_courier(v.id)))
		if home == v.home:
			row.add_child(hud._button(B.t("+ Stop"),func(): _edit(v.id),B.t("Serve more storages from the same home")))
		elif D.depot(s,v.home) != null:
			row.add_child(hud._button(B.t("Home"),func(): _home(v.home)))
		var scrap: Button = hud._button("×",func(): hud.ask(B.t("Dismantle this vehicle? Materials and cargo return to your backpack."),B.t("Scrap"),func(): hud.main.act("distribution_remove",[v.id,0])), B.t("Scrap"))
		hud._danger(scrap)
		row.add_child(scrap)
		var info := _note("",Color.WHITE)
		statuses[v.id] = info
		box.add_child(info)
		if v.kind != "air":
			var button: Button = hud.reroute_button("courier", v.id)
			recalculate[v.id] = button
			box.add_child(button)
		var stops := HFlowContainer.new()
		stops.add_child(hud._small(D.title(D.depot(s,v.home)) + "  ↔ "))
		for leg in v.legs:
			var id: int = leg.id
			var b: Button = hud._button(D.title(D.depot(s,id)),func(): _home(id))
			b.disabled = D.depot(s,id) == null
			b.add_theme_font_size_override("font_size",13)
			stops.add_child(b)
			if v.legs.size() > 1 and v.home == home:
				stops.add_child(hud._button("−",func(): hud.main.act("distribution_remove",[v.id,id]),B.t("Remove this stop while at home")))
		box.add_child(stops)
	if statuses.is_empty():
		body.add_child(_note(B.t("Create a link to another storage. One vehicle can serve several stops and bring supplies back.")))

func _editor() -> void:
	var a = D.depot(s,home)
	var head := HBoxContainer.new()
	var label: Label = hud._h(B.t("Distribute by need"))
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(label)
	head.add_child(hud._button(B.t("Cancel"),_exit_editor))
	body.add_child(head)
	body.add_child(_storage_button(dest, true))
	var fleet_title := B.t("New vehicle") + "  ·  %d/%d" % [s.couriers.size(), D.MAX_FLEET] if assign == 0 else B.t("Add stop")
	body.add_child(hud._group_label(fleet_title))
	var grid := GridContainer.new()
	grid.columns = 2
	for m in D.VEHICLES:
		var k: String = m
		if assign != 0 and k != kind:
			continue
		var specs: Dictionary = D.VEHICLES[k]
		var b: Button = hud._button("%s · %d" % [D.label(k),specs.slots*B.STACK],func():
			kind = k
			if k == "air" and recording != 0:
				recording = 0
				via.clear()
			_plan()
			_rebuild())
		b.icon = hud.Models.icons.model_icon("supply_"+k,"",138.0,96,hud.main.deliveries.preview.bind(k))
		b.add_theme_constant_override("icon_max_width",32)
		b.name = "Type_" + k
		b.toggle_mode = true
		b.button_pressed = k == kind
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		b.custom_minimum_size.y = 46
		b.add_theme_stylebox_override("pressed", hud._flat(Color("614529"), GOLD))
		if k == "air" and not s.has_unlock("lastdronare"):
			b.disabled = true
			b.tooltip_text = B.t("Research Cargo drones first (F).")
		grid.add_child(b)
	body.add_child(grid)
	if assign == 0:
		var bill := HFlowContainer.new()
		bill.add_theme_constant_override("h_separation", 14)
		var heading: Label = hud._small(B.t("Available / cost"))
		heading.modulate = BLUE
		heading.size_flags_vertical = SIZE_SHRINK_CENTER
		bill.add_child(heading)
		for it in D.VEHICLES[kind].cost:
			var entry := HBoxContainer.new()
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(20, 20)
			icon.texture = hud.item_icon(it)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			entry.add_child(icon)
			entry.add_child(hud._small(B.item_name(it)))
			var count: Label = hud._small("")
			costs[it] = count
			entry.add_child(count)
			bill.add_child(entry)
		body.add_child(bill)
		body.add_child(_note(B.t("Uses your backpack, storage within reach and the truck bed while driving.")))
	if kind == "air":
		body.add_child(_note(B.t("The home dock swaps one charged battery for an empty one per 600 tiles. A charger refills the batteries.")))
	else:
		body.add_child(_note(B.t("The driver loads what each storage needs on both legs. A star puts an item first.")))
	var b = D.depot(s,dest)
	if b != null:
		if kind != "air":
			var routes := [[0,B.t("Suggested route")]]
			for line in s.lines:
				if not Planner.recorded(line,a,b).is_empty():
					routes.append([line.id,B.t("Use waypoints from line %d") % line.id])
			if routes.size() > 1:
				var recorded := _pick_menu(routes,recording,func(id):
					recording = id
					var line = s.line_by_id(id)
					via = Planner.recorded(line,a,b) if line != null else PackedVector2Array()
					_plan()
					_rebuild())
				recorded.name = "RecordedRoad"
				body.add_child(recorded)
		for pair in [[a,b],[b,a]]:
			var l := _note("")
			manifest_labels.append([l,pair[0],pair[1]])
			body.add_child(l)
	status = _note("",GOLD)
	body.add_child(status)
	var row := HBoxContainer.new()
	body.add_child(row)
	if not via.is_empty():
		row.add_child(hud._button(B.t("Undo waypoint"),func():
			recording = 0
			via.remove_at(via.size()-1)
			_plan()
			_rebuild()))
	start = hud._cta(B.t("Build and start") if assign == 0 else B.t("Add stop"), _start, "", true)
	start.name = "StartDelivery"
	start.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(start)
	_preview()

func _has_stop() -> bool:
	var v = D.vehicle(s,assign)
	return v == null or v.legs.size() >= D.MAX_STOPS or v.legs.any(func(leg): return leg.id == dest)

func _preview() -> void:
	if not is_instance_valid(start):
		return
	var can_start := false
	var cost: Dictionary = D.VEHICLES[kind].cost
	var full: bool = assign == 0 and s.couriers.size() >= D.MAX_FLEET
	var missing: Dictionary = s.payment_missing(cost) if assign == 0 else {}
	for it in costs:
		var count: Label = costs[it]
		count.text = "%d/%d" % [s.have(it), cost[it]]
		count.modulate = Color("ff987c") if missing.has(it) else Color("94d999")
	if busy:
		status.text = B.t("Starting…")
	elif full:
		status.text = B.t("All %d distribution vehicles are in use.") % D.MAX_FLEET
		status.text += " " + B.t("Use + Stop on an existing vehicle or dismantle one to free a slot.")
	elif dest == 0:
		status.text = B.t("Choose a second storage to see the route.")
	elif worker != null or not request.is_empty():
		status.text = B.t("Finding a route…")
	elif assign != 0 and _has_stop():
		status.text = B.t("Choose another stop or start a new vehicle.")
	elif path.is_empty() or not D.valid_path(kind,path):
		status.text = B.t("No clear route. Move a waypoint or try a smaller vehicle.")
	else:
		var length := 0.0
		for i in range(1,path.size()):
			length += path[i-1].distance_to(path[i])
		status.text = B.t("%d tiles each way · %d items per load") % [ceili(length),D.VEHICLES[kind].slots*B.STACK]
		can_start = missing.is_empty()
	if not missing.is_empty() and not busy and not full:
		status.text += "\n" + B.missing_text(missing)
	# Även en kort avstängning mitt i ett klick avbryter knapptrycket i Godot.
	start.disabled = not can_start
	start.tooltip_text = status.text if start.disabled else ""

func _start() -> void:
	if start.disabled or busy:
		return
	busy = true
	_preview()
	hud.main.act("distribution_link",[home,dest,kind,assign,path.duplicate()])

func result(ok: bool) -> void:
	busy = false
	if ok:
		_exit_editor()
	else:
		_preview()

func _update_values() -> void:
	if editing:
		for row in manifest_labels:
			var targets := []
			var dst: Dictionary = row[2]
			var cargo := D._manifest(s, row[1], dst, kind)
			for it in cargo:
				targets.append("%d %s" % [cargo[it], B.item_name(it)])
			var desc := ", ".join(targets) if targets.size() else B.t("No unmet needs with available stock")
			if not D.enabled(dst,kind):
				desc = B.t("This vehicle is disabled here")
			row[0].text = "→ " + D.title(dst) + "  ·  " + desc
		_preview()
		return
	var e = D.depot(s,home)
	if e == null:
		return
	for it in amounts:
		var hs: Dictionary = s.haul_status(e,it)
		var stock: int = e.get("inv",{}).get(it,0)
		var enough: bool = stock + hs.amount >= e.want[it]
		var tip := B.t("Target reached") if stock >= e.want[it] else (B.t("Booked for delivery") if enough else B.t("Still needed: %d") % (e.want[it]-stock-hs.amount))
		if hs.why == "filtered":
			tip += "\n" + B.t("The apprentice filter blocks this item.")
		for v in s.couriers:
			var n: int = v.carry.get(it,0) if v.to == home else 0
			if v.home == home:
				n += int(v.booking.get(it,0))
			if n > 0:
				tip += "\n%s %d · %d" % [D.label(v.kind),v.id,n]
		amounts[it][0].text = str(stock)
		amounts[it][1].text = str(hs.amount) if hs.amount > 0 else "–"
		amounts[it][1].modulate = MINT if enough else (GOLD if hs.amount else Color("ff8470"))
		amounts[it][1].tooltip_text = tip
	for v in s.couriers:
		if recalculate.has(v.id):
			recalculate[v.id].visible = v.to != 0 and v.state != "lost"
		if statuses.has(v.id):
			var parts := [D.state_text(v)]
			if v.to > 0:
				parts[0] += " → " + D.title(D.depot(s,v.to))
			for it in v.carry:
				parts.append("%d %s" % [v.carry[it],B.item_name(it)])
			if v.kind == "air":
				parts.append(B.t("Range %d tiles") % floori(v.power))
			parts.append(B.t("%d delivered") % v.delivered)
			if not v.booking.is_empty():
				parts.append(B.t("Booked for return") + " " + ", ".join(v.booking.keys().map(func(it): return "%d %s" % [v.booking[it], B.item_name(it)])))
			statuses[v.id].text = " · ".join(parts)

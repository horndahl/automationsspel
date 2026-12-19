extends HBoxContainer
## Kartans ellager läser de färdiga näten. Det tänder inga kraftverk och
## räknar aldrig egna förbindelser mellan byggnader som redan är på plats.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const DARK := -1
const GARAGE := -2
const NONE := -3
const INK := Color("0b1927")
const CORAL := Color("ff8269")
const PALETTE := [Color("83dfac"), Color("ffbe59"), Color("80bfff"), Color("e6a1ff"), Color("fff28a"), Color("84e2e8")]
const LEVELS := [32, 54, 90, 150, 280, B.WORLD_H]

var hud
var title: Label
var list: VBoxContainer
var advice: Label
var projection: Label
var location: Label
var jump: Button
var next: Button
var canvas := TextureRect.new()
var detail := preload("res://scripts/map_detail.gd").new()
var marks := Control.new()
var rows := {}
var members := {}
var selected := NONE
var target := -1
var region := Rect2i()
var _zoom := 1
var _center := Vector2.ZERO
var _start := Vector2.ZERO
var _dragging := false
var _moved := false
var _revision := []
var _terrain := []
var _preview_key := []
var _preview_text := ""

var contacts: Array[Dictionary] = []
var cables := {}
var near_miss := {}

## Nätets nummer kommer från simuleringen. Använd de faktiska stolparna
## även under paus, när en nybyggd stolpe ännu inte fått sitt nätnummer.
func preview(s, pos: Vector2i, size_cells: Vector2i) -> String:
	var stamp := [s.get_instance_id(), s.power_rev, s.world.power_rev, s.phase, pos, size_cells]
	if _preview_key == stamp:
		return _preview_text
	_preview_key = stamp
	contacts.clear()
	cables.clear()
	near_miss = {}
	var part := {"x":pos.x, "y":pos.y, "w":size_cells.x, "h":size_cells.y}
	var nodes: Array = s.power_nodes()
	var socket = s.garage_socket()
	if socket != null:
		nodes = nodes + [socket]
	var closest := 3
	var distances := {}
	var hits: Array[int] = []
	for node in nodes:
		var extra := Grid.gap(part, node) - B.POWER_WIRE
		if extra > 0:
			if extra < closest:
				closest = extra
				near_miss = node
			continue
		contacts.append(node)
		var grid: int = s.garage_net if node.kind == "workbench" else node.get("net", -1)
		# En ledning till närmaste kontakt i varje nät. Markera även övriga fästen.
		var dist := Vector2(pos * 2 + size_cells).distance_squared_to(Vector2(2 * node.x + node.w, 2 * node.y + node.h))
		if dist < distances.get(grid, INF):
			if grid >= 0 and not cables.has(grid):
				hits.append(grid + 1)
			distances[grid] = dist
			cables[grid] = node
	_preview_text = ""
	if not contacts.is_empty():
		near_miss = {}
	if hits.size() > 1:
		hits.sort()
		_preview_text = B.t("Joins grids %s") % ", ".join(hits.map(func(i): return str(i)))
	elif hits.size() == 1:
		_preview_text = B.t("Connects to grid %d") % hits[0]
	if s.reaches_garage(part):
		if _preview_text != "":
			_preview_text += "  ·  "
		_preview_text += B.t("Garage connection · %d kW") % B.GARAGE_KW
	elif not contacts.is_empty() and hits.is_empty():
		_preview_text = B.t("Within wire reach")
	elif not near_miss.is_empty():
		_preview_text = B.t("1 tile out of wire reach") if closest == 1 else B.t("%d tiles out of wire reach") % closest
	elif contacts.is_empty() and not nodes.is_empty():
		_preview_text = B.t("Separate grid")
	return _preview_text

## Ritning på skärmen håller både kabel och fästen läsbara även utzoomat.
func draw_preview(layer: Control, game) -> void:
	var start: Vector3 = game.ghost.position + game._wire_offset(game.tool).rotated(Vector3.UP, game.GridView.rot_y(game.rot))
	var cam: Camera3D = game.camera
	var a := cam.unproject_position(start)
	var ok := not contacts.is_empty()
	var color := Color("a6f491") if ok else Color("ffbf60")
	if ok:
		for node in cables.values():
			var end: Vector3 = game._wire_point(node)
			var sag := minf(0.55, start.distance_to(end) * 0.055)
			var path := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				path.append(cam.unproject_position(start.lerp(end, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)))
			layer.draw_polyline(path, INK, 5, true)
			layer.draw_polyline(path, color, 2.5, true)
		for node in contacts:
			_pin(layer, cam.unproject_position(game._wire_point(node)), color)
	else:
		var b := cam.unproject_position(game._wire_point(near_miss))
		layer.draw_dashed_line(a, b, INK, 5, 9)
		layer.draw_dashed_line(a, b, color, 2.5, 9)
		_pin(layer, b, color)
	_pin(layer, a, color)

func _pin(layer: Control, pt: Vector2, color: Color) -> void:
	layer.draw_circle(pt, 7, INK, true, -1, true)
	layer.draw_arc(pt, 5, 0, TAU, 20, color, 2.5, true)
	layer.draw_circle(pt, 1.8, Color.WHITE, true, -1, true)

func setup(ui) -> void:
	hud = ui
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var side: PanelContainer = hud._surface(Color("102234"), 10, 10, Color("2a4257"))
	side.custom_minimum_size.x = 282
	add_child(side)
	var column: VBoxContainer = hud._column(7)
	side.add_child(column)
	title = hud._group_label("")
	column.add_child(title)
	column.add_child(hud._top(B.t("Power overview") + "   F3", "produktion", func(): hud.show_power(true)))
	var sc: ScrollContainer = hud._scroll(0, 76)
	column.add_child(sc)
	list = hud._column(5)
	sc.add_child(list)
	projection = hud._small("")
	projection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(projection)
	var key := GridContainer.new()
	key.columns = 2
	key.add_theme_constant_override("h_separation", 12)
	column.add_child(key)
	for entry in [["ϟ", B.t("Power source")], ["■", B.t("Power pole")], ["○", B.t("Consumer")], ["×", B.t("Off grid")]]:
		var label: Label = hud._small("%s   %s" % entry)
		label.add_theme_color_override("font_color", CORAL if entry[0] == "×" else Color("b0c9d8"))
		key.add_child(label)
	column.add_child(HSeparator.new())
	advice = hud._small("")
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(advice)
	column.add_child(HSeparator.new())
	location = hud._small("")
	location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(location)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	jump = hud._cta(B.t("Show location"), _jump, "", true)
	jump.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(jump)
	next = hud._top("", "hoger", _next, B.t("Next location"))
	actions.add_child(next)
	var frame: PanelContainer = hud._surface(INK, 1, 1, Color("345168"))
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(frame)
	var clip := Control.new()
	clip.clip_contents = true
	clip.custom_minimum_size = Vector2(260, 182)
	frame.add_child(clip)
	clip.resized.connect(func():
		if is_visible_in_tree():
			_update_view())
	canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	canvas.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	canvas.gui_input.connect(_input_map)
	detail.infrastructure_only = true
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_grid)
	clip.add_child(canvas)
	for layer in [detail, marks]:
		canvas.add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func clear() -> void:
	_dragging = false
	selected = NONE
	target = -1
	members.clear()
	_revision.clear()

func _color(id: int) -> Color:
	if id == DARK:
		return CORAL
	if id == GARAGE:
		return Color("ffe28a")
	return PALETTE[id] if id < PALETTE.size() else Color.from_hsv(fposmod(id * 0.618, 1.0), 0.47, 1.0)

func _row(id: int) -> Dictionary:
	var btn: Button = hud._button("", func(): select_group(id))
	btn.toggle_mode = true
	btn.custom_minimum_size.y = 62
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", hud._flat(Color("192f43"), Color("30495e"), 5, 5))
	for state in ["pressed", "hover_pressed", "hover"]:
		btn.add_theme_stylebox_override(state, hud._flat(Color("263f54"), _color(id), 5, 5))
	list.add_child(btn)
	var content: VBoxContainer = hud._column(3)
	btn.add_child(content)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 9)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(line)
	var name_label: Label = hud._small("")
	name_label.add_theme_color_override("font_color", _color(id))
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name_label)
	var balance: Label = hud._small("")
	line.add_child(balance)
	var stats: Label = hud._small("")
	stats.add_theme_color_override("font_color", Color("bfd1de"))
	content.add_child(stats)
	return {"btn":btn, "name":name_label, "balance":balance, "stats":stats}

func _collect(s) -> int:
	members.clear()
	var pick := NONE
	var deficit := 0.0
	if not s.off_grid.is_empty():
		members[DARK] = s.off_grid.duplicate()
		pick = DARK
	var socket = s.garage_socket()
	if socket != null and s.garage_net < 0:
		members[GARAGE] = [socket]
	for i in s.power_nets.size():
		var net: Dictionary = s.power_nets[i]
		members[i] = net.nodes + net.cons
		if net.demand - net.supply > deficit:
			deficit = net.demand - net.supply
			pick = i
	# Följ samma byggnad även när två nät förenas och numren ändras.
	for id in members:
		for e in members[id]:
			if e.id == target:
				return id
	if pick == NONE and not members.is_empty():
		pick = members.keys()[0]
	return pick

func refresh(first := false) -> void:
	var s = hud.main.s
	var totals: Dictionary = s.power_summary()
	var stamp := [s.get_instance_id(), s.power_rev, s.world.power_rev]
	if first or stamp != _revision:
		_revision = stamp
		var pick := _collect(s)
		for id in rows:
			list.remove_child(rows[id].btn)
			rows[id].btn.queue_free()
		rows.clear()
		for id in members:
			rows[id] = _row(id)
		if pick == NONE:
			selected = NONE
			target = -1
			_center = s.player
		else:
			var keep := _by_id(pick, target)
			_choose(pick, keep if not keep.is_empty() else members[pick][0], first or keep.is_empty())
	if first and members.size() > 1:
		# Visa också nätet intill så att glappet mellan öarna går att se.
		var bounds := Rect2(_center, Vector2.ZERO)
		for group in members.values():
			for e in group:
				var p := Grid.storage_center(e)
				if p.distance_to(_center) <= 70:
					bounds = bounds.expand(p)
		if bounds.size.x <= 82 and bounds.size.y <= 74:
			_zoom = 2 if bounds.size.x >= 47 or bounds.size.y > 42 else 1
			_center = bounds.get_center()
	title.text = (B.t("Separate grids · %d") % s.power_nets.size()).to_upper()
	# Visa dagens effekt vid hopkoppling. Nya bränsleveranser eller vindlägen
	# kan ändra den, och frånkopplade maskiner ingår inte i nätens behov.
	var delta_all := int(totals.supply - totals.demand)
	projection.visible = s.power_nets.size() > 1 or (totals.dark > 0 and s.power_nets.size() == 1)
	if projection.visible:
		var label := B.t("If all grids were linked")
		if s.power_nets.size() == 1:
			delta_all -= int(totals.dark_kw)
			label = B.t("If all machines were connected")
		projection.text = label + "  ·  %+d kW" % delta_all
		projection.tooltip_text = B.t("Based on current supply. Linking grids does not connect machines outside them.") if s.power_nets.size() > 1 else B.t("Based on current supply.")
		projection.add_theme_color_override("font_color", CORAL if delta_all < 0 else PALETTE[0])
	for id in rows:
		var row: Dictionary = rows[id]
		row.btn.set_pressed_no_signal(selected == id)
		if id == DARK:
			row.name.text = "×  " + B.t("Without a connection")
			row.stats.text = B.t("%d machines · %d kW") % [totals.dark, totals.dark_kw]
		elif id == GARAGE:
			row.name.text = B.t("Workshop in the garage")
			row.stats.text = B.t("Connect for %d kW") % B.GARAGE_KW
		else:
			var net: Dictionary = s.power_nets[id]
			var delta := int(net.supply - net.demand)
			row.name.text = "●  " + (B.t("Grid %d · Garage") if id == s.garage_net else B.t("Grid %d")) % (id + 1)
			row.balance.text = "%+d kW" % delta if delta != 0 else (B.t("Balanced") if net.demand > 0 else B.t("No supply"))
			row.balance.tooltip_text = B.t("%d kW short") % -delta if delta < 0 else ""
			row.balance.add_theme_color_override("font_color", CORAL if delta < 0 else Color("c5dcdb"))
			row.stats.text = B.t("Demand %d  ·  Supply %d kW") % [net.demand, net.supply]
	_update_view()

func _by_id(id: int, wanted: int) -> Dictionary:
	for e in members.get(id, []):
		if e.id == wanted:
			return e
	return {}

func _choose(id: int, e: Dictionary, center: bool) -> void:
	selected = id
	target = e.id
	if center:
		_center = Grid.storage_center(e)
		_zoom = 1
		if id >= 0:
			var bounds := Rect2(_center, Vector2.ZERO)
			for other in members[id]:
				bounds = bounds.expand(Grid.storage_center(other))
			if bounds.size.x < 130 and bounds.size.y < 76:
				_center = bounds.get_center()
				if bounds.size.x > 60 or bounds.size.y > 42:
					_zoom = 2
	for number in rows:
		rows[number].btn.set_pressed_no_signal(number == selected)
	_scroll_to_selection.call_deferred()

func _scroll_to_selection() -> void:
	# Listan kan ha bytts ut eller stängts före nästa layoutpass.
	if is_visible_in_tree() and rows.has(selected):
		list.get_parent().ensure_control_visible(rows[selected].btn)

func select_group(id: int) -> void:
	if not members.has(id):
		return
	_choose(id, members[id][0], true)
	_update_view()

func _next() -> void:
	var parts: Array = members.get(selected, [])
	if parts.is_empty():
		return
	var i := parts.find_custom(func(e): return e.id == target)
	var e: Dictionary = parts[(i + 1) % parts.size()]
	_choose(selected, e, false)
	_center = Grid.storage_center(e)
	_zoom = 0
	_update_view()

func _jump() -> void:
	var e = hud.main.s.world.find_id(target)
	if e == null:
		return
	var point := Grid.storage_center(e)
	hud.close_window()
	hud.main.focus_issue({"id":e.id, "x":point.x, "y":point.y, "kind":e.kind})

func _describe(s) -> void:
	var e := _by_id(selected, target)
	next.disabled = members.get(selected, []).size() <= 1
	jump.disabled = e.is_empty()
	location.text = ""
	if not e.is_empty():
		var label: String
		match e.kind:
			"workbench": label = B.t("Workshop in the garage")
			"power": label = B.t(B.POWER[e.ptype].name)
			"drill": label = B.t("Drill") + " · " + B.item_name(e.item)
			"instance": label = B.tname(s.get_module(e.module_id).name)
			"rela": label = B.t("Field relay")
			"vatska": label = B.t(B.FLUID_PARTS[e.vt].name)
		location.text = "%s  ·  %d, %d" % [label, e.x, e.y]
		location.tooltip_text = location.text
	if selected == DARK:
		advice.text = B.t("Place a pole within %d tiles of the machine. Link it to a powered grid.") % B.POWER_REACH
	elif selected == GARAGE or selected == NONE:
		advice.text = B.t("Connect the workshop to a pole within %d tiles.") % B.POWER_WIRE
	elif s.power_nets.size() > 1:
		advice.text = B.t("Grids do not share power. Connect them with poles, leaving at most %d empty tiles between poles.") % B.POWER_WIRE
	elif s.power_nets[selected].demand > s.power_nets[selected].supply:
		advice.text = B.t("Add power to this grid or link it to the garage.") if s.garage_net < 0 else B.t("This grid needs %d more kW.") % ceili(s.power_nets[selected].demand - s.power_nets[selected].supply)
	else:
		advice.text = B.t("Each colour is a separate grid.")

func _area() -> Rect2i:
	var space: Vector2 = canvas.get_parent().size
	var h: int = LEVELS[_zoom]
	var w := maxi(1, roundi(h * space.x / maxf(1, space.y)))
	if _zoom == LEVELS.size() - 1:
		w = B.WORLD_W
	var span := Vector2i(mini(w, B.WORLD_W), h)
	var origin := Vector2i((_center - Vector2(span) * 0.5).round())
	return Rect2i(clampi(origin.x, B.WORLD_X0, B.WORLD_X1 - span.x), clampi(origin.y, B.WORLD_Y0, B.WORLD_Y1 - span.y), span.x, span.y)

func _update_view() -> void:
	var s = hud.main.s
	hud.map_zoom_btn.text = B.t("Zoom in") if _zoom == LEVELS.size() - 1 else B.t("Whole world")
	_describe(s)
	var space: Vector2 = canvas.get_parent().size
	if space.x < 4 or space.y < 4 or hud._map_base == null:
		return
	region = _area()
	var span := Vector2(region.size)
	canvas.size = (span * minf(space.x / span.x, space.y / span.y)).round()
	canvas.position = ((space - canvas.size) * 0.5).round()
	var stamp := [hud._map_base.get_instance_id(), region, s.exploration.revision]
	if stamp != _terrain:
		_terrain = stamp
		var crop := Rect2i(region.position - Vector2i(B.WORLD_X0, B.WORLD_Y0), region.size)
		var img: Image = hud._map_base.get_region(crop)
		s.exploration.cover(img, region.position)
		if canvas.texture != null and canvas.texture.get_size() == span:
			(canvas.texture as ImageTexture).update(img)
		else:
			canvas.texture = ImageTexture.create_from_image(img)
	detail.visible = _zoom <= 3
	if detail.visible:
		detail.update_plan(s, region, [s.world.rev])
	marks.queue_redraw()

func toggle_zoom() -> void:
	if _zoom == LEVELS.size() - 1:
		var e := _by_id(selected, target)
		_center = hud.main.s.player if e.is_empty() else Grid.storage_center(e)
		_zoom = 1
	else:
		_zoom = LEVELS.size() - 1
	_update_view()

func _at(point: Vector2) -> Vector2:
	return (point - Vector2(region.position)) * canvas.size / Vector2(region.size)

func _pick(p: Vector2) -> void:
	var best := 14.0
	var group := NONE
	var hit := {}
	for id in members:
		for e in members[id]:
			var dist := _at(Grid.storage_center(e)).distance_to(p)
			if dist < best:
				best = dist
				group = id
				hit = e
	if group == NONE:
		return
	_choose(group, hit, false)
	if _zoom > 1:
		_center = Grid.storage_center(hit)
		_zoom = 1
	_update_view()

func _input_map(ev: InputEvent) -> void:
	if region.size.x <= 0 or canvas.size.x < 1:
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_start = ev.position
				_dragging = true
				_moved = false
			elif _dragging:
				_dragging = false
				if not _moved:
					_pick(ev.position)
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var level := clampi(_zoom + (-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 0, LEVELS.size() - 1)
			if level == _zoom:
				return
			var uv: Vector2 = ev.position / canvas.size
			var anchor := Vector2(region.position) + uv * Vector2(region.size)
			_zoom = level
			_center = anchor - (uv - Vector2(0.5, 0.5)) * Vector2(_area().size)
			_update_view()
	elif ev is InputEventMouseMotion and _dragging:
		var offset: Vector2 = _start - ev.position
		_moved = _moved or offset.length() >= 4
		if _moved:
			var delta := (offset * Vector2(region.size) / canvas.size).round()
			if delta != Vector2.ZERO:
				_center = Vector2(region.get_center()) + delta
				_start -= delta * canvas.size / Vector2(region.size)
				_update_view()

func _draw_grid() -> void:
	if region.size.x <= 0 or not is_visible_in_tree() or members.is_empty():
		return
	var s = hud.main.s
	var view := Rect2(Vector2.ZERO, marks.size)
	var close := _zoom < 3
	marks.draw_rect(view, Color("08192585"))
	for wire in s.power_links:
		var i: int = wire[0].net
		var a := _at(Grid.storage_center(wire[0]))
		var b := _at(Grid.storage_center(wire[1]))
		if not view.grow(3).intersects(Rect2(a, b - a).abs().grow(1)):
			continue
		var width := 1.6 if wire[2] else (3.4 if close else 2.0)
		marks.draw_line(a, b, INK, width + 2, true)
		marks.draw_line(a, b, _color(i), width, true)
	var you := _at(s.player)
	if view.has_point(you):
		marks.draw_circle(you, 5, INK, true, -1, true)
		marks.draw_circle(you, 3.5, Color.WHITE, true, -1, true)
	var labels := []
	for id in members:
		var tint := _color(id)
		var crosses := PackedVector2Array()
		var first := true
		for e in members[id]:
			var p := _at(Grid.storage_center(e))
			if not view.grow(12).has_point(p):
				continue
			var source: bool = e.kind == "workbench" or (e.kind == "power" and e.ptype != "pole")
			var r := 3.0
			if close:
				r = 10.0 if source else (6.0 if id == DARK else 4.5)
			if target == e.id:
				marks.draw_arc(p, r + 4, 0, TAU, 28, Color.WHITE, 2.0, true)
			detail.dot(marks, p, r + 1.5, INK)
			if id == DARK:
				var d := Vector2.ONE * (r - 1)
				crosses.append(p - d)
				crosses.append(p + d)
				d.y = -d.y
				crosses.append(p - d)
				crosses.append(p + d)
			elif source:
				detail.dot(marks, p, r, tint)
				if close:
					marks.draw_texture_rect(hud.ui_icon("bolt"), Rect2(p - Vector2(9,9), Vector2(18,18)), false, INK)
			elif e.kind == "power":
				marks.draw_rect(Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2), tint)
			else:
				marks.draw_arc(p, r - 1, 0, TAU, 16, tint, 2.0, true)
			if first and id >= 0:
				first = false
				labels.append([id, p])
		if not crosses.is_empty():
			marks.draw_multiline(crosses, CORAL, 2.6, true)
	for tag in labels:
		var id: int = tag[0]
		var at: Vector2 = tag[1] + Vector2(0, -26)
		var caption := str(id + 1)
		var font := get_theme_default_font()
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var box := Rect2(at - Vector2(7 + width * 0.5, 10), Vector2(14 + width, 20))
		if view.encloses(box):
			marks.draw_rect(box.grow(1), _color(id))
			marks.draw_rect(box, INK)
			marks.draw_string(font, at + Vector2(-width * 0.5, 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _color(id))

extends Control
## Ett gemensamt ritlager för hela fabriken. Inga etiketter eller material per fel.
## Kameran flyttar markeringarna, medan simuleringen bestämmer innehållet.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")
const GridView = preload("res://scripts/grid_view.gd")
const MINT := Color("58e3bd")
const GOLD := Color("ffc162")
const CORAL := Color("ff826f")
const SLATE := Color("b4c6d6")

var main
var _camera: Transform3D
var _screen := Vector2.ZERO
var _timer := 0.0
var _key := []
var _markers := []
var _gaps := []
var _boxes := {}
var _used: Array[Rect2] = []
var _panels: Array[Rect2] = []
var _detail := {}
var _rev := -1
var _apprentice := -1
var _route_tick := -1
var _bench_gap := {}

func show_bench_gap(gap: Dictionary, item := "motor") -> void:
	_bench_gap = {"cell":gap.cell, "rot":gap.rot, "focus":true, "item":item, "turn":gap.get("turn", false), "path":[],
		"grid":main.s.bench.grid.get_instance_id(), "rev":main.s.bench.grid.rev}
	queue_redraw()

func guided_belt(cell: Vector2i) -> bool:
	return _bench_gap.has("focus") and cell == _bench_gap.cell and _bench_gap.rev == main.s.bench.grid.rev and _bench_gap.grid == main.s.bench.grid.get_instance_id()

func show_bench_port(port: Dictionary, wall: int) -> void:
	var grid = main.s.bench.grid
	_bench_gap = {"port":port.id, "cell":Vector2i(port.x, port.y), "wall":wall,
		"grid":grid.get_instance_id(), "rev":grid.rev}
	queue_redraw()

func refresh(dt: float) -> void:
	if not _bench_gap.is_empty():
		var grid = main.s.bench.grid
		var focused: bool = main.selected_id == _bench_gap.port and main.tool.kind == "select" if _bench_gap.has("port") else main.s.phase == "bench" and main.tool.kind == "belt"
		if main.view == "bench" and focused and grid.get_instance_id() == _bench_gap.grid and grid.rev == _bench_gap.rev:
			visible = not main.hud.window_visible() and not main.hud.menu_visible()
			modulate.a = 1.0
			if _screen != size or not _camera.is_equal_approx(main.camera.global_transform):
				_camera = main.camera.global_transform
				_screen = size
				queue_redraw()
			return
		_bench_gap.clear()
		queue_redraw()
	var mode: String = main.world_view.alert_mode
	var chosen: int = main.selected_robot if main.teach == null and main.chore_labels != "av" else -1
	var show_now: bool = main.view == "floor" and main.hud.flow_id < 0 and main.preview == null and not main.hud.window_visible() and not main.hud.menu_visible() and (mode != "av" or chosen >= 0)
	if not show_now:
		visible = false
		return
	if chosen != _apprentice or (chosen >= 0 and _route_tick != main.s.tick_n):
		_apprentice = chosen
		_route_tick = main.s.tick_n
		queue_redraw()
	var world = main.s.world
	var hover_id := -1
	var machine = null
	if main.tool.kind == "select":
		if main.hover != null:
			machine = world.at(main.hover.x, main.hover.y)
		if machine == null and main.selected_id >= 0:
			machine = world.find_id(main.selected_id)
		if machine != null and machine.kind in ["drill", "instance", "vatska", "machine"] and not main.insyn.has(machine.id):
			hover_id = int(machine.id)
	var focus_id = main.issue_focus.get("id", -1)
	var far_away: bool = main.world_view.far_view
	var key := [world.get_instance_id(), mode, far_away, focus_id, hover_id, main.insyn.size()]
	_timer -= dt
	var dirty: bool = not visible or key != _key or world.rev != _rev
	if not dirty and not far_away and _issues.size() > 32:
		var rect: Rect2 = main.world_view.view_rect
		dirty = rect.has_area() and not _marker_area.encloses(rect)
	if dirty or _timer <= 0.0:
		_timer = 0.16
		_rev = world.rev
		var hud = main.hud
		var panels: Array[Rect2] = []
		for ui in [hud.top_bar.get_parent(), hud.pack_label.get_parent().get_parent(), hud.right_col, hud.watch_btn,
				hud.mini_panel, hud.inspector_panel, hud.tools_panel]:
			if ui.visible:
				panels.append(ui.get_global_rect().grow(4))
		if panels != _panels:
			_panels = panels
			dirty = true
		var issues: Array = main.s.troubles() if main.s.phase == "floor" and mode != "av" else []
		var detail := _status(machine) if hover_id >= 0 else {}
		if dirty or not is_same(issues, _issues) or detail != _detail:
			_issues = issues
			_detail = detail
			_rebuild(mode, far_away, focus_id, hover_id)
			dirty = true
		_key = key
	if not visible:
		visible = true
		modulate.a = 0.5
	if modulate.a < 1.0:
		modulate.a = minf(1.0, modulate.a + dt * 5.0)
	if dirty or _screen != size or not _camera.is_equal_approx(main.camera.global_transform):
		_camera = main.camera.global_transform
		_screen = size
		queue_redraw()

var _issues := []
var _nearby := []
var _marker_area := Rect2()
var _marker_source := []

## Nära fabriken syns bara ett fåtal av alla stopp. Behåll dem i
## ursprunglig ordning och läs in nya när kameran når marginalen.
func _local_issues(rect: Rect2) -> Array:
	if _issues.size() <= 32 or not rect.has_area():
		return _issues
	if not is_same(_marker_source, _issues) or not _marker_area.encloses(rect):
		_marker_source = _issues
		_marker_area = rect.grow(10.0)
		_nearby.clear()
		for issue in _issues:
			if _marker_area.has_point(Vector2(issue.x, issue.y)):
				_nearby.append(issue)
	return _nearby

func _add_gap(id: int, item: String, focus: bool) -> void:
	var inst = main.s.world.find_id(id)
	if inst == null or inst.kind != "instance":
		return
	var gap: Dictionary = main.s.world.input_gap(inst, item, main.s)
	if not gap.is_empty():
		gap.focus = focus
		gap.item = item
		_gaps.append(gap)

func _rebuild(mode: String, far_away: bool, focus_id, hover_id: int) -> void:
	_markers.clear()
	_gaps.clear()
	if mode == "av":
		return
	var combined := {}
	var grouped := far_away and _issues.size() > 12
	var inspected := false
	# Översikten visar en saknad råvara direkt. Fabrikens vanliga varning
	# dröjer tills nyttjandegraden har sjunkit. Rita vald lucka även under den tiden.
	var selected_input: String = main.issue_focus.get("input", "")
	if selected_input != "":
		_add_gap(focus_id, selected_input, true)
	# På håll måste även dolda stopp ingå i gruppens antal.
	var candidates := _issues if grouped else _local_issues(main.world_view.view_rect)
	for t in candidates:
		# Bärare har sträng-id och byggnader har heltals-id.
		var focus: bool = is_same(t.id, focus_id) or is_same(t.id, hover_id)
		if t.kind == "starve" and (focus or (not far_away and _issues.size() <= 12)) and (not is_same(t.id, focus_id) or t.item != selected_input):
			_add_gap(t.id, t.item, focus)
		if main.insyn.has(t.id):
			continue
		inspected = inspected or is_same(t.id, hover_id)
		var group := ""
		if grouped and not focus:
			group = "%d/%d/%s/%s" % [floori(t.x / 16.0), floori(t.y / 12.0), t.kind, t.item]
			if combined.has(group):
				combined[group].count += 1
				continue
		var mark := {"pos": Vector3(t.x, 3.5 if t.what == "instance" else 2.45, t.y),
			"kind": t.kind, "item": t.item, "count": 1, "tone": GOLD if t.kind == "starve" else CORAL,
			"text": GridView.alert_label("text", Game.trouble_text(t)) if mode == "text" or focus or (t.kind == "empty" and not far_away) else ""}
		if not group.is_empty():
			combined[group] = mark
		if focus:
			_markers.push_front(mark)
		else:
			_markers.append(mark)
	if not inspected and not _detail.is_empty():
		_markers.push_front(_detail)

## Visa tillståndet direkt vid den maskin som undersöks, även vid korta stopp.
static func _status(e: Dictionary) -> Dictionary:
	var state := ""
	var missing := ""
	var util := -1.0
	match e.kind:
		"instance":
			state = e.flow.status
			util = e.flow.util
			if state == "starve":
				missing = e.flow.reason
		"drill":
			state = GridView.drill_status(e)
			if state == "empty":
				missing = e.item
			util = e.util
		"machine":
			state = e.status
			util = e.util
			missing = str(e.missing) if e.missing != null else ""
		"vatska":
			if e.vt != "pump" and not B.FLUID_PARTS[e.vt].get("machine", false):
				return {}
			state = e.get("st", "idle")
		_:
			return {}
	var tone := SLATE
	var caption := B.t("Standby")
	match state:
		"work":
			tone = MINT
			caption = B.t("Running")
			if util >= 0:
				caption += "  %d%%" % roundi(util * 100.0)
			elif e.kind == "vatska" and e.vt != "pump" and e.prog >= 0:
				var recipe := Grid.fluid_recipe(e)
				caption += "  %d / %d s" % [e.prog, recipe.seconds]
		"empty":
			tone = CORAL
			caption = Game.trouble_text({"kind":"empty", "item":missing})
		"starve", "wait":
			tone = GOLD
			caption = B.t("Waiting for %s") % B.item_name(missing).to_lower() if missing in B.ITEMS else GridView.alert_label("text", B.t("waiting"))
		"block", "full":
			tone = CORAL
			caption = B.t("Output full")
		"noel", "nopower":
			tone = CORAL
			caption = GridView.alert_label("text", B.t("no power"))
		"idle":
			if e.kind == "machine":
				caption = GridView.alert_label("text", B.t("no recipe"))
	return {"pos": Vector3(e.x + e.w * 0.5, 3.5 if e.kind == "instance" else 2.45, e.y + e.h * 0.5),
		"kind": state, "item": missing, "count": 1, "tone": tone, "text": caption}

func _draw() -> void:
	if main == null or not is_instance_valid(main.camera):
		return
	_used.clear()
	if not _bench_gap.is_empty():
		if _bench_gap.has("port"):
			_draw_port(_bench_gap)
		else:
			_draw_gap(_bench_gap)
		return
	if _apprentice >= 0:
		_draw_route(main.s.robot_by_id(_apprentice))
	for gap in _gaps:
		_draw_gap(gap)
	var rect: Rect2 = main.world_view.view_rect
	for m in _markers:
		if _used.size() >= 32:
			break
		if rect.has_area() and not rect.has_point(Vector2(m.pos.x, m.pos.z)):
			continue
		if main.camera.is_position_behind(m.pos):
			continue
		var at: Vector2 = main.camera.unproject_position(m.pos)
		if at.x < 0 or at.x > size.x or at.y < 0 or at.y > size.y:
			continue
		var label: String = m.text
		if m.count > 1:
			label += ("  " if label else "") + "×%d" % m.count
		var drawn := _used.size()
		_badge(at, m.kind, m.item, m.tone, label)
		if m.kind == "empty" and label != "" and _used.size() == drawn:
			_badge(at, m.kind, m.item, m.tone, "")

func _style(tone: Color) -> StyleBoxFlat:
	if not _boxes.has(tone):
		var box := StyleBoxFlat.new()
		box.bg_color = Color("101e2df7")
		box.border_color = tone
		box.set_border_width_all(2)
		box.set_corner_radius_all(10)
		box.shadow_size = 4
		box.shadow_color = Color(0.01, 0.05, 0.1, 0.38)
		box.shadow_offset = Vector2(0, 2)
		_boxes[tone] = box
	return _boxes[tone]

func _badge(at: Vector2, kind: String, item: String, tone: Color, caption: String) -> void:
	var font := get_theme_default_font()
	var width := 36.0 if caption.is_empty() else 44.0 + ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var r := Rect2((at - Vector2(width * 0.5, 40)).round(), Vector2(width, 32))
	if r.position.y < 0 or r.end.y > size.y:
		return
	r.position.x = clampf(r.position.x, 4, size.x - width - 4)
	# Flytta bara så långt att spetsen fortfarande pekar på rätt maskin.
	for panel in _panels:
		if panel.intersects(r.grow(2)):
			if panel.position.x > at.x + 14:
				r.position.x = panel.position.x - width - 3
			elif panel.end.x < at.x - 14:
				r.position.x = panel.end.x + 3
			else:
				return
	if r.position.x < 0 or r.end.x > size.x:
		return
	for panel in _panels:
		if panel.intersects(r):
			return
	for other in _used:
		if other.intersects(r):
			return
	_used.append(r.grow(3))
	var pin := Vector2(clampf(at.x, r.position.x + 10, r.end.x - 10), r.end.y - 1)
	draw_colored_polygon(PackedVector2Array([pin + Vector2(-6, 0), pin + Vector2(6, 0), pin + Vector2(0, 6)]), tone)
	draw_style_box(_style(tone), r)
	var c := r.position + Vector2(18, 16)
	if kind == "starve" and item in B.ITEMS:
		draw_texture_rect(main.hud.item_icon(item), Rect2(c - Vector2(13, 13), Vector2(26, 26)), false)
	elif kind == "noel" or kind == "nopower":
		draw_colored_polygon(PackedVector2Array([c + Vector2(2,-10), c + Vector2(-7,1), c + Vector2(-1,1), c + Vector2(-3,10), c + Vector2(7,-2), c + Vector2(1,-2)]), tone)
	elif kind == "empty":
		if item in B.ITEMS:
			draw_texture_rect(main.hud.item_icon(item), Rect2(c - Vector2(12, 12), Vector2(24, 24)), false)
		var bar := Vector2(9, -9)
		draw_line(c - bar, c + bar, Color("101e2d"), 5, true)
		draw_line(c - bar, c + bar, tone, 3, true)
	elif kind == "lost":
		draw_circle(c + Vector2(0, -4), 5, tone, false, 2, true)
		draw_line(c + Vector2(-4, 0), c + Vector2(0, 7), tone, 2, true)
		draw_line(c + Vector2(4, 0), c + Vector2(0, 7), tone, 2, true)
		draw_line(c - Vector2(8, -8), c + Vector2(8, -8), tone, 2, true)
	elif kind == "full" or kind == "block":
		for dx in [-3, 3]:
			draw_line(c + Vector2(dx, -6), c + Vector2(dx, 6), tone, 3, true)
	else:
		draw_circle(c, 5, tone, true, -1, true)
	if not caption.is_empty():
		draw_string(font, r.position + Vector2(34, 21), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f6f9ff"))

func _ground(tile: Vector2) -> Vector2:
	return main.camera.unproject_position(Vector3(tile.x, 0.26, tile.y))

## Följ den valda lärlingens verkliga väg. Den sista ringen visar arbetsrutan.
func _draw_route(r) -> void:
	if r == null or r.get("route") == null:
		return
	var route: Dictionary = r.route
	var at := _ground(Vector2(route.work) + Vector2(0.5, 0.5))
	var border := Color("10252fd9")
	if r.state == "no_path":
		draw_circle(at, 13.0, border, true, -1.0, true)
		draw_arc(at, 12.0, 0, TAU, 28, CORAL, 2.5, true)
		for i in [-1, 1]:
			var cross := Vector2(4, i * 4)
			draw_line(at - cross, at + cross, CORAL, 2.5, true)
		return
	var path := PackedVector2Array([_ground(Vector2(r.x, r.y))])
	for i in range(route.i, route.points.size()):
		var pt := _ground(route.points[i])
		if pt.distance_squared_to(path[-1]) > 1.0:
			path.append(pt)
	if path.size() > 1:
		draw_polyline(path, border, 5.5, true)
		draw_polyline(path, MINT, 2.5, true)
		for i in range(1, path.size(), 2):
			var d := path[i] - path[i - 1]
			if d.length() >= 18:
				var tip := path[i] - d * 0.38
				var tail := tip - d.normalized() * 6
				var side := d.orthogonal().normalized() * 4
				var arrow := PackedVector2Array([tail - side, tip, tail + side])
				draw_polyline(arrow, border, 6, true)
				draw_polyline(arrow, MINT, 3, true)
		draw_circle(path[-1], 5.5, border, true, -1.0, true)
		draw_circle(path[-1], 3.5, MINT, true, -1.0, true)
	if path.size() > 1:
		draw_arc(at, 12, 0, TAU, 28, border, 6, true)
		draw_arc(at, 12, 0, TAU, 28, MINT, 3, true)

func _draw_port(mark: Dictionary) -> void:
	var offset := Vector2(main.BENCH_ORIGIN.x, main.BENCH_ORIGIN.z) + Vector2(0.5, 0.5)
	var at := offset + Vector2(mark.cell)
	var radius := maxf(10, _ground(at).distance_to(_ground(at + Vector2(0.68, 0))))
	draw_arc(_ground(at), radius, 0, TAU, 40, Color("172331"), 6, true)
	draw_arc(_ground(at), radius, 0, TAU, 40, CORAL, 3, true)
	if mark.wall >= 0:
		var frame: Vector2i = main.s.bench.frame
		var last := Grid.edge_length(mark.wall, frame) - 1
		var a := _ground(offset + Vector2(Grid.bench_port_cell({"edge":mark.wall, "offset":0}, frame)))
		var b := _ground(offset + Vector2(Grid.bench_port_cell({"edge":mark.wall, "offset":last}, frame)))
		draw_line(a, b, Color("172331"), 7, true)
		draw_line(a, b, Color("a6d78e"), 4, true)

func _draw_gap(gap: Dictionary) -> void:
	var center := Vector2(gap.cell) + Vector2(0.5, 0.5)
	if gap.has("grid"):
		center += Vector2(main.BENCH_ORIGIN.x, main.BENCH_ORIGIN.z)
	if main.camera.is_position_behind(Vector3(center.x, 0.26, center.y)):
		return
	var pos := _ground(center)
	if not Rect2(Vector2.ZERO, size).grow(60).has_point(pos):
		return
	var border := PackedVector2Array()
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		border.append(_ground(center + d * 0.46))
	draw_colored_polygon(border.slice(0, 4), Color("ffae3444"))
	for i in 4:
		var mid := border[i]
		var bracket := PackedVector2Array([mid.lerp(border[(i + 3) % 4], 0.35), mid, mid.lerp(border[i + 1], 0.35)])
		draw_polyline(bracket, Color("30261cee"), 5, true)
		draw_polyline(bracket, GOLD, 2.5, true)
	var dir := Vector2(Grid.DX[gap.rot], Grid.DY[gap.rot])
	var arrow := PackedVector2Array()
	for p in [Vector2(-0.15, -0.22), Vector2(0.17, 0), Vector2(-0.15, 0.22)]:
		arrow.append(_ground(center + dir * p.x + dir.orthogonal() * p.y))
	draw_polyline(arrow, Color("30261c"), 6, true)
	draw_polyline(arrow, GOLD, 3, true)
	if gap.focus:
		for tile in gap.path:
			var dot := _ground(Vector2(tile) + Vector2(0.5, 0.5))
			draw_circle(dot, 4.0, Color("30261c"))
			draw_circle(dot, 2.5, GOLD)
		var lift := 82 if gap.has("grid") and pos.y > 168 else 30
		var label := B.t("Turn belt · %s") if gap.get("turn", false) else B.t("Missing belt · %s")
		_badge(pos - Vector2(0, lift), "starve", gap.item, GOLD, label % B.item_name(gap.item).to_lower())

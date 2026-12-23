extends Control
## En enda rityta för aktivt byggdrag eller vald försörjningskedja.
const Graph = preload("res://scripts/supply_graph.gd")
const Planner = preload("res://scripts/path_planner.gd")
const INPUT := Color("58e3bd")
const OUTPUT := Color("7ac9ff")
const WAIT := Color("ffbf58")
const ERROR := Color("ff7167")
const EDGE := Color("0d1a2cde")
var main
var graph := {}
var _key := []
var _plan := {}
var _view: Transform3D
var _screen := Vector2.ZERO
var _state := ""
var _unit = null
var _gap_tick := -1

func refresh(id: int) -> void:
	var planning: bool = main.drag != null and main.drag.kind == "plan" and main.hover != null
	var active: bool = planning or id >= 0
	if not active or main.preview != null or main.hud.window_visible() or main.hud.menu_visible():
		visible = false
		return
	var dirty := not visible
	visible = true
	if planning:
		if not is_same(_plan, main.drag.plan):
			_plan = main.drag.plan
			dirty = true
	else:
		if not _plan.is_empty():
			_plan = {}
			dirty = true
		var grid = main.s.world
		var key := [grid.get_instance_id(), grid.rev, grid.output_rev, id]
		if key != _key:
			_key = key
			_unit = grid.find_id(id)
			graph = Graph.trace(main.s, _unit) if _unit != null else {}
			_gap_tick = main.s.tick_n / 5
			dirty = true
		if _unit != null and _unit.kind == "instance":
			# Varor kan nå en lucka utan att något har byggts.
			if _gap_tick != main.s.tick_n / 5:
				_gap_tick = main.s.tick_n / 5
				for route in graph.branches:
					if route.input and route.open:
						var gap: Dictionary = grid.input_gap(_unit, route.item, main.s)
						if gap != route.gap:
							route.gap = gap
							dirty = true
			var state: String = _unit.flow.status + "|" + _unit.flow.reason
			if _state != state:
				_state = state
				dirty = true
	if dirty or _screen != size or not _view.is_equal_approx(main.camera.global_transform):
		_view = main.camera.global_transform
		_screen = size
		queue_redraw()

func _at(p: Vector2, height := 0.4) -> Vector2:
	return main.camera.unproject_position(main._view_origin() + Vector3(p.x, height, p.y))

func _cell(c: Vector2i) -> Vector2:
	return _at(Vector2(c) + Vector2(0.5, 0.5))

func _tile(at: Vector2, extent: Vector2, color: Color) -> void:
	var corners := PackedVector2Array([_at(at), _at(at + Vector2(extent.x, 0)), _at(at + extent), _at(at + Vector2(0, extent.y))])
	draw_colored_polygon(corners, Color(color, 0.22))
	corners.append(corners[0])
	draw_polyline(corners, EDGE, 4, true)
	draw_polyline(corners, color, 2, true)

func _arrow(c: Vector2, dir: Vector2, color: Color, r: float) -> void:
	var t := dir.orthogonal() * r
	var h := c - dir * r * 0.7
	var points := PackedVector2Array([h + t, c + dir * r * 0.65, h - t])
	draw_polyline(points, EDGE, 6, true)
	draw_polyline(points, color, 3, true)

func _joint(p: Vector2, tone: Color) -> void:
	draw_circle(p, 7, EDGE, true, -1, true)
	draw_circle(p, 5, tone, true, -1, true)
	draw_circle(p, 2, Color.WHITE, true, -1, true)

func _draw_plan() -> void:
	var color := INPUT if _plan.error == "" else ERROR
	var cells: Array = _plan.cells
	if cells.is_empty():
		_tile(Vector2(_plan.target) + Vector2(0.04, 0.04), Vector2(0.92, 0.92), ERROR)
		return
	var line := PackedVector2Array()
	for cell in cells:
		line.append(_cell(cell))
		_tile(Vector2(cell) + Vector2(0.05, 0.05), Vector2(0.9, 0.9), color)
	if line.size() > 1:
		draw_polyline(line, EDGE, 7, true)
		draw_polyline(line, color, 3, true)
	if main.tool.kind == "belt":
		for i in cells.size():
			var ahead: Vector2i = cells[i] + Planner.STEP[_plan.dirs[i]]
			_arrow(line[i], (_cell(ahead) - line[i]).normalized(), color, 7.0)
	else:
		_joint(line[0], color)
		_joint(line[-1], color)

func _draw() -> void:
	if not _plan.is_empty():
		_draw_plan()
		return
	if graph.is_empty() or _unit == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("06142252"))
	var region: Rect2 = main.world_view.view_rect.grow(2)
	for route in graph.branches:
		var waiting: bool = _unit.kind == "instance" and _unit.flow.status == "starve" and route.item == _unit.flow.reason
		var tone := WAIT if route.open or waiting else (INPUT if route.input else OUTPUT)
		var points: PackedVector2Array = route.lines
		var heights: PackedFloat32Array = route.get("heights", PackedFloat32Array())
		var strokes := PackedVector2Array()
		for i in range(0, points.size(), 2):
			if not region.has_point(points[i]):
				continue
			strokes.append(_at(points[i], 0.52 if heights.is_empty() else heights[i]))
			strokes.append(_at(points[i+1], 0.52 if heights.is_empty() else heights[i+1]))
		if strokes.size() > 0:
			draw_multiline(strokes, EDGE, 7, true)
			draw_multiline(strokes, tone, 3, true)
			if heights.is_empty():
				for i in range(0, strokes.size(), 4):
					var a := strokes[i]
					var b := strokes[i+1]
					_arrow(a.lerp(b, 0.52), (b - a).normalized(), tone, 5)
			_joint(strokes[1] if route.input else strokes[0], tone)
		if not route.gap.is_empty():
			var c: Vector2i = route.gap.cell
			draw_dashed_line(_cell(c), _cell(route.gap.path[-1]), WAIT, 3, 5)
			_tile(Vector2(c) + Vector2(0.03, 0.03), Vector2(0.94, 0.94), WAIT)
			_arrow(_cell(c), (_cell(route.gap.path[-1]) - _cell(c)).normalized(), WAIT, 5)
	var origin := Vector2(_unit.x, _unit.y)
	var bounds := Vector2(_unit.w, _unit.h)
	for dx in [0, 1]:
		for dy in [0, 1]:
			var p := origin + bounds * Vector2(dx, dy)
			var corner := PackedVector2Array([_at(p + Vector2(0.38 if dx == 0 else -0.38, 0)), _at(p), _at(p + Vector2(0, 0.38 if dy == 0 else -0.38))])
			draw_polyline(corner, EDGE, 5, true)
			draw_polyline(corner, Color("cfecff"), 2, true)

extends Control
## Jämför inflöde och åtgång i samma skala. Punktens x-värde är intervallets slut.
const B = preload("res://scripts/sim/balance.gd")
const Report = preload("res://scripts/production_report.gd")
const INK := Color("102233")
const MADE := Color("5be4c1")
const OUT := Color("ffb762")
const AXIS := Color("a3bccf")
var values := PackedVector2Array()
var elapsed := 0
var _cursor := -1
var _stride := 0

func _ready() -> void:
	custom_minimum_size = Vector2(240, 94)
	mouse_exited.connect(func(): _cursor = -1; queue_redraw())

func update_series(points: PackedVector2Array, seconds: int, step := 0) -> void:
	if elapsed != seconds or values != points or _stride != step:
		_stride = step
		values = points
		elapsed = seconds
		_cursor = mini(_cursor, values.size() - 1)
		queue_redraw()

func _area() -> Rect2:
	return Rect2(40, 14, size.x - 50, size.y - 44)

## Takt visas mitt i varje intervall. Totalens sista punkt är alltid nu,
## även när bara en del av det sista intervallet har passerat.
func _fraction(i: int) -> float:
	if _stride > 0:
		return minf(1.0, float(i * _stride) / elapsed)
	return (i + 0.5) / values.size()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and values.size() > 0:
		var area := _area()
		var fraction := clampf((ev.position.x - area.position.x) / area.size.x, 0.0, 1.0)
		var i := mini(floori(fraction * values.size()), values.size() - 1)
		if _stride > 0:
			i = roundi(fraction * elapsed / _stride)
			if fraction >= (_fraction(values.size() - 2) + 1.0) / 2.0:
				i = values.size() - 1
		if _cursor != i:
			_cursor = i
			queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var area := _area()
	var high := 1.0
	for v in values:
		high = maxf(high, maxf(v.x, v.y))
	var unit := pow(10.0, floorf(log(high) / log(10.0))) * 0.5
	high = ceilf(high / unit) * unit
	for i in 3:
		var y := area.end.y - i * area.size.y * 0.5
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color("354d60"), 1)
		draw_string(font, Vector2(0, y + 4), Report.compact(i * high * 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 34, 12, AXIS)
	if values.is_empty():
		return
	var ago := "−" + Report.duration(elapsed)
	draw_string(font, Vector2(area.position.x, size.y - 6), ago, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AXIS)
	draw_string(font, Vector2(0, size.y - 6), B.t("Now"), HORIZONTAL_ALIGNMENT_RIGHT, area.end.x, 12, AXIS)
	for side in 2:
		var color := MADE if side == 0 else OUT
		var line := PackedVector2Array()
		for i in values.size():
			var x := area.position.x + area.size.x * _fraction(i)
			line.append(Vector2(x, area.end.y - area.size.y * values[i][side] / high))
		if _stride == 0:
			line.insert(0, Vector2(area.position.x, line[0].y))
			line.append(Vector2(area.end.x, line[-1].y))
		if side == 0:
			var fill := line.duplicate()
			fill.append(area.end + Vector2.DOWN)
			fill.append(Vector2(area.position.x, area.end.y + 1))
			draw_colored_polygon(fill, Color(color, 0.09))
		draw_polyline(line, color, 2.5 if side == 0 else 1.8, true)
		for i in values.size():
			var p := line[i + 1] if _stride == 0 else line[i]
			if side == 0:
				draw_circle(p, 3.2, color, true, -1, true)
			else:
				draw_rect(Rect2(p - Vector2.ONE * 2, Vector2.ONE * 4), color)
	if _cursor < 0:
		return
	var pos := area.position.x + area.size.x * _fraction(_cursor)
	draw_line(Vector2(pos, area.position.y), Vector2(pos, area.end.y), AXIS, 1)
	var end := mini(elapsed, _cursor * _stride) if _stride > 0 else (_cursor + 1) * elapsed / values.size()
	var x0 := clampf(pos - 120, 0, size.x - 240)
	var rect := Rect2(x0, 0, 240, 26)
	draw_rect(rect, INK)
	draw_rect(rect, AXIS, false, 1)
	draw_string(font, rect.position + Vector2(6, 18), "−" + Report.duration(elapsed - end), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, AXIS)
	for i in 2:
		var amount := Report.number(values[_cursor][i])
		if amount.length() > 8:
			amount = Report.compact(values[_cursor][i])
		draw_string(font, rect.position + Vector2(99 + i * 70, 18), amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MADE if i == 0 else OUT)

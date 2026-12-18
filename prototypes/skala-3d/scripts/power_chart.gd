extends Control
## Stegkurvor. Behåll även korta avbrott och visa alla värden under pekaren.
const B = preload("res://scripts/sim/balance.gd")
const Report = preload("res://scripts/production_report.gd")
const COLORS := [Color("81dfa4"), Color("ffbf64"), Color("7db9ff")]
const AXIS := Color("aec6d9")
var trace := {}
var series := []
var _cursor := -1.0

func _ready() -> void:
	custom_minimum_size = Vector2(310, 120)
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_exited.connect(func(): _cursor = -1; queue_redraw())

func _area() -> Rect2:
	return Rect2(48, 14, size.x - 58, size.y - 44)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var area := _area()
		_cursor = clampf((ev.position.x - area.position.x) / area.size.x, 0, 1)
		queue_redraw()

func _draw() -> void:
	if trace.is_empty():
		return
	var area := _area()
	var font := get_theme_default_font()
	var values: PackedVector3Array = trace.points
	if values.is_empty():
		draw_string(font, Vector2(0, size.y / 2), B.t("Waiting for the first second of readings"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, AXIS)
		return
	var high := 10.0
	for v in values:
		for i in series:
			high = maxf(high, v[i])
	var scale := pow(10.0, floorf(log(high) / log(10.0)))
	var unit := maxf(10, scale / 5)
	high = ceilf(high * 1.08 / unit) * unit
	var lines := 4 if area.size.y >= 146 else 2
	for i in lines + 1:
		var y := area.end.y - i * area.size.y / lines
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color("2c4357"))
		draw_string(font, Vector2(0, y + 4), Report.compact(high * i / lines), HORIZONTAL_ALIGNMENT_RIGHT, 41, 12, AXIS)
	for i in 3:
		var ago: int = trace.span * (2 - i) / 2
		var text := "−" + Report.duration(ago) if ago else B.t("Now")
		if i == 1 and (trace.span < 4 or area.size.x < 330):
			continue
		var x := area.position.x + (area.size.x - 106) * i * 0.5
		draw_string(font, Vector2(x, size.y - 6), text, [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][i], 106, 12, AXIS)
	# De tre serierna kan sammanfalla. Bredare blå botten och glesa gula
	# punkter gör även överlappande kurvor läsbara.
	for id in [2, 0, 1]:
		if not id in series:
			continue
		var path := PackedVector2Array()
		var last := -1.0
		for i in values.size():
			var x: float = area.position.x + area.size.x * (i * trace.step) / trace.span
			var y := area.end.y - values[i][id] * area.size.y / high
			if y != last:
				if last >= 0 and (id == 1 or absf(values[i][id] - values[i-1][id]) > high * 0.045):
					path.append(Vector2(x, last))
				path.append(Vector2(x, y))
				last = y
		path.append(Vector2(area.end.x, last))
		var color: Color = COLORS[id]
		if id == 0:
			for i in range(1, path.size()):
				var a := path[i-1]
				if path[i].x > a.x:
					var height := area.end.y - maxf(path[i].y, a.y)
					draw_rect(Rect2(a.x, area.end.y - height, path[i].x - a.x, height), Color(color, 0.095))
		if id == 1:
			for i in range(1, path.size()):
				draw_dashed_line(path[i-1], path[i], color, 1.9, 6, true, true)
		else:
			draw_polyline(path, color, 5 if id == 2 and series.size() > 1 else 2.8, true)
	if _cursor < 0:
		return
	var ix := mini(values.size() - 1, floori(_cursor * trace.span / trace.step))
	var pos := area.position.x + _cursor * area.size.x
	draw_line(Vector2(pos, area.position.y), Vector2(pos, area.end.y), AXIS)
	var left := clampf(pos - 126, 0, size.x - 256)
	var popup := Rect2(left, 2, 256, 26)
	draw_rect(popup, Color("081929"))
	draw_rect(popup, Color("557087"), false)
	var delta := maxi(0, trace.span - (ix + 1) * trace.step)
	draw_string(font, Vector2(left+7,20), "−" + Report.duration(delta) if delta else B.t("Now"), HORIZONTAL_ALIGNMENT_LEFT, 96, 13, AXIS)
	for i in series.size():
		var id: int = series[i]
		var label := Report.number(snappedf(values[ix][id],0.1))
		draw_string(font, Vector2(left+92+i*53,20), label, HORIZONTAL_ALIGNMENT_RIGHT, 50, 13, COLORS[id])

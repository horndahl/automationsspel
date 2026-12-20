extends Control
## Kundernas vinjetter använder bara ledigt utrymme. Godot behåller
## ritkommandona tills kortet byter storlek, även om lagersaldot ändras.
var client: int
var _top := -30.0

func _init(slot: int) -> void:
	client = slot
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL

func _poly(coords: Array, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(points, color)

func _sky(top: Color, bottom: Color) -> void:
	var step := (200.0 - _top) / 96.0
	for i in 96:
		draw_rect(Rect2(-10, _top + i * step, 440, step + 0.6), top.lerp(bottom, i / 95.0))

func _stars() -> void:
	for i in 120:
		var p := Vector2(3 + (i * 137 + i * i) % 416, -110 + (17 + i * 29 + i * i * 3) % 228)
		draw_circle(p, 0.6 + (i % 5) * 0.18, Color("c5e1fc"), true, -1, true)

func _orbit(frame: Transform2D) -> void:
	_sky(Color("060f20"), Color("1e4a77"))
	_stars()
	var center := Vector2(285, 615)
	for band in [[517, "194373"], [510, "2676a3"], [505, "82e4ff"], [501, "3d98c4"], [492, "205683"]]:
		draw_circle(center, band[0], Color(band[1]), true, -1, true)
	_poly([42,195, 91,162, 162,137, 186,139, 158,155, 112,160, 143,166, 112,180, 77,179], Color("558fa8"))
	_poly([265,126, 332,129, 342,138, 373,137, 433,156, 432,186, 378,174, 315,145], Color("448da5"))
	_poly([188,159, 246,142, 286,145, 272,151, 294,154, 250,153, 223,160], Color("9bdaec"))
	_poly([294,177, 360,165, 431,176, 429,185, 344,172], Color("9bdaec"))
	_poly([0,202, 44,195, 159,205, 196,196, 248,193, 214,205, 100,217, 12,213], Color("3b7595"))
	_poly([266,209, 328,196, 420,207, 420,238, 364,229, 311,210], Color("4987a3"))
	# Stationens solvingar, tryckmoduler och parabol.
	draw_set_transform_matrix(frame * Transform2D(-0.22, Vector2(210, 78)))
	draw_rect(Rect2(-128,-5,256,11), Color("7394b6"))
	for x in [-111, -71, 37, 77]:
		draw_rect(Rect2(x-2,-44,38,88), Color("96bbeb"))
		draw_rect(Rect2(x,-42,34,84), Color("204882"))
		for j in 3:
			draw_line(Vector2(x+8*j+9,-42), Vector2(x+8*j+9,42), Color("487ac3"), 1.1)
		for j in 7:
			draw_line(Vector2(x,-31+j*10), Vector2(x+34,-31+j*10), Color("577fdc"), 1.1)
		draw_rect(Rect2(x,-4,34,8), Color("102b51"))
	for part in [[-17,-30,34,62], [-13,34,26,17], [-12,-51,24,18], [-33,-10,66,21]]:
		var rect := Rect2(part[0], part[1], part[2], part[3])
		draw_rect(rect, Color("99b2cb"))
		draw_rect(Rect2(rect.position, rect.size * Vector2(0.65, 1)), Color("e1edf5"))
		draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), Color("ffffff"))
	draw_rect(Rect2(-18,-28,36,6), Color("ffac48"))
	draw_rect(Rect2(-18,20,36,6), Color("ffac48"))
	draw_circle(Vector2.ZERO, 15, Color("3c6087"), true, -1, true)
	draw_circle(Vector2.ZERO, 10, Color("74d6f9"), true, -1, true)
	draw_line(Vector2(14,26),Vector2(36,51), Color("d0dae8"), 4)
	_poly([20,62, 22,49, 37,39, 50,40], Color("e5f1ff"))

func _pylon(x: float, y: float, k: float) -> void:
	var steel := Color("162c41")
	var base := Vector2(x,y)
	for side in [-1,1]:
		var dir := Vector2(side,1) * k
		draw_line(base + Vector2(19,0)*dir, base + Vector2(0,-126)*dir, steel, 4*k, true)
		for n in 4:
			draw_line(base + Vector2(17-n*3,-n*24)*dir, base + Vector2(-14+n*3,-n*24-24)*dir, steel, 2.8*k, true)
		for j in 2:
			var end := base + Vector2(34-j*10,-86-j*23)*dir
			draw_line(end,base + Vector2(0,-86-j*23)*dir, steel, 4*k)
			draw_line(end,base + Vector2(0,-101-j*23)*dir, steel, 3*k,true)
			draw_line(end,end + Vector2(0,6)*k,steel,4*k)
	draw_circle(base + Vector2(0,-125)*k, 2.5*k, Color("ff6c45"))

func _valley() -> void:
	_sky(Color("485b91"), Color("ffbb68"))
	draw_circle(Vector2(265,98), 41, Color("ffcf80"), true, -1, true)
	draw_circle(Vector2(265,98), 36, Color("fff0b0"), true, -1, true)
	_poly([0,72, 39,90, 83,81, 135,97, 158,85, 229,118, 302,100, 368,69, 420,96, 420,215, 0,215], Color("856079"))
	_poly([0,98, 79,119, 118,111, 215,149, 303,131, 357,104, 420,90, 420,215, 0,215], Color("4a4664"))
	_poly([0,118, 122,148, 237,161, 397,125, 420,121, 420,215, 0,215], Color("172e42"))
	for i in 39:
		var x := i * 11
		var y := 164 - absf(x - 229) * 0.18
		_poly([x-9,y+7, x,y-18-(i*13)%24, x+9,y+7], Color("172e42"))
	for j in 2:
		for side in [-1,1]:
			var a := Vector2(116,153) + Vector2(side*(34-10*j),-80-23*j)*1.03
			var b := Vector2(325,157) + Vector2(side*(34-10*j),-80-23*j)*0.68
			var path := PackedVector2Array()
			for i in 41:
				var t := i / 40.0
				path.append(a.lerp(b, t) + Vector2(0, 83*t*(1-t)))
			draw_polyline(path, Color("182e42"), 1.6, true)
			draw_line(Vector2(-1, a.y-22),a,Color("182e42"),1.6,true)
			draw_line(b, Vector2(430,b.y-23),Color("182e42"),1.6,true)
	_pylon(325, 157, 0.68)
	_pylon(116, 153, 1.03)
	_poly([0,162, 85,184, 189,191, 292,173, 420,161, 420,320, 0,320], Color("0d2032"))
	for i in 29:
		var x := i * 15
		var y := 202 - absf(x - 188) * 0.13
		_poly([x-14,y, x,y-15-(i*11)%24, x+14,y], Color("0d2032"))

func _arctic() -> void:
	_sky(Color("0b1c38"), Color("338897"))
	_stars()
	for j in 2:
		var ribbon := PackedVector2Array()
		for i in 107:
			ribbon.append(Vector2(i*4, 56 + 18*sin(i*0.075+j*2) + 10*sin(i*0.12)))
		var col := Color("78f5bd" if j == 0 else "93aedf")
		for h in 10:
			col.a = (10-h)*0.037
			draw_polyline(ribbon, col, 5.2)
			for i in ribbon.size():
				ribbon[i].y -= 5
	_poly([0,120, 47,57, 78,87, 136,43, 217,112, 265,81, 295,93, 371,51, 420,95, 420,182, 0,182], Color("93bede"))
	_poly([0,120, 47,57, 35,102, 70,88, 136,43, 110,88, 127,85, 158,120, 0,169], Color("47698e"))
	_poly([247,122, 371,51, 342,94, 363,87, 403,143], Color("4e7495"))
	_poly([0,108, 91,127, 146,115, 239,128, 420,104, 420,215, 0,215], Color("d9edf9"))
	_poly([0,128, 151,159, 311,142, 420,164, 420,225, 0,225], Color("8cbbd8"))
	_poly([104,166, 144,133, 327,129, 300,147], Color("5987aa"))
	_poly([0,175, 125,203, 289,188, 420,202, 420,280, 0,265], Color("cadeed"))
	_poly([0,203, 159,227, 321,209, 420,218, 420,280, 0,280], Color("98bdd9"))
	for x in [142,214,309]:
		draw_rect(Rect2(x,118,9,21), Color("294361"))
	draw_circle(Vector2(183,94), 33, Color("deedf8"),true,-1,true)
	draw_arc(Vector2(183,94),26,-1.3,0,12,Color("98b5ca"),7,true)
	draw_rect(Rect2(132,92,196,37), Color("223e57"))
	draw_rect(Rect2(134,94,191,28), Color("ec773d"))
	draw_rect(Rect2(134,94,191,5), Color("ffbb69"))
	for x in [141,164,187,210,270,293]:
		draw_rect(Rect2(x,102,18,14), Color("243950"))
		draw_rect(Rect2(x+2,104,14,9), Color("ffdf8a"))
	draw_rect(Rect2(237,99,23,30), Color("234761"))
	draw_rect(Rect2(240,101,17,28), Color("4681a3"))
	draw_line(Vector2(301,93), Vector2(301,41), Color("bccdde"),3)
	draw_line(Vector2(283,66), Vector2(319,66), Color("bccdde"),3)
	draw_circle(Vector2(301,41), 3, Color("ff883c"))

func _draw() -> void:
	if size.y < 60 or size.x < 1:
		return
	var k := size.x / 420.0
	var sy := minf(k, size.y / 116.0)
	var offset := (size.y - 180 * sy) * 0.54
	_top = minf(-30, -offset / sy - 1)
	draw_rect(Rect2(0, 0, size.x, size.y/2), [Color("060f20"), Color("485b91"), Color("0b1c38")][client])
	draw_rect(Rect2(0, size.y/2, size.x, size.y/2), [Color("205683"), Color("172e42"), Color("8cbbd8")][client])
	var frame := Transform2D(Vector2(k,0), Vector2(0,sy), Vector2(0,offset))
	draw_set_transform_matrix(frame)
	match client:
		0: _orbit(frame)
		1: _valley()
		2: _arctic()

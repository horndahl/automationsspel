extends RefCounted
## Tillfälligt slitage i spelvyn. Vi läser rörelsen från världen, aldrig från
## kameran eller från en ritad rutt. Ingen ny data i simulering eller sparfil.
const B = preload("res://scripts/sim/balance.gd")
const ORIGIN := Vector2(B.WORLD_X0, B.WORLD_Y0)
const SCALE := 6
const TILE := 48
const SIDE := TILE * SCALE
const SIZE := SIDE + 2 # en pixel överlapp för linjär filtrering över skarvarna
const COLS := (B.WORLD_W + TILE - 1) / TILE
const ROWS := (B.WORLD_H + TILE - 1) / TILE
const WIDTHS := {"van": 0.753, "pack": 0.753 * 0.78, "moped": 0.552, "box": 0.88}
const FADE := 15.0 # spelsekunder mellan två små steg mot grönt gräs
const INTERVAL := 1.0 / SCALE

class Patch:
	var pixels := PackedByteArray()
	var ink := PackedInt32Array()
	var dirty := false
	var due: float
	var cursor := 0

	func _init(now: float) -> void:
		pixels.resize(SIZE * SIZE)
		due = now + FADE

	# Sätt ett mjukt avtryck med centrum mellan pixlar. Upprepade passager
	# packar marken mer, oberoende av bildfrekvens.
	func dab(x: float, y: float, tire: bool) -> void:
		var r := 1.57 if tire else 2.45
		var strength := 67.0 if tire else 21.0
		for row in range(maxi(0, ceili(y - r)), mini(SIZE, floori(y + r) + 1)):
			var d := r * r - (row - y) * (row - y)
			for col in range(maxi(0, ceili(x - r)), mini(SIZE, floori(x + r) + 1)):
				var k := (d - (col - x) * (col - x)) / (r * r)
				if k <= 0.0:
					continue
				var i := row * SIZE + col
				var v := pixels[i]
				var more := mini(255, v + roundi(strength * k * k))
				if more > v:
					if v == 0:
						ink.append(i)
					pixels[i] = more
					dirty = true

	# Bara redan nötta pixlar behöver växa igen. Dela även en starkt
	# trafikerad yta över flera bildrutor.
	func fade(now: float) -> void:
		for j in mini(cursor + 1024, ink.size()) - cursor:
			var i := ink[cursor]
			pixels[i] = maxi(0, pixels[i] - 12)
			if pixels[i] == 0:
				ink[cursor] = ink[-1]
				ink.resize(ink.size() - 1)
			else:
				cursor += 1
		dirty = true
		if cursor == ink.size():
			cursor = 0
			due = now + FADE

var atlas: Texture2DArray
var patches := {} # lager i texturen -> Patch
var _last := {}
var _time := 0.0
var _flush := 0.0
var _tick := -1

func setup(mat: ShaderMaterial) -> void:
	var blank := Image.create(SIZE, SIZE, false, Image.FORMAT_R8)
	var layers: Array[Image] = []
	layers.resize(COLS * ROWS)
	layers.fill(blank)
	atlas = Texture2DArray.new()
	if atlas.create_from_images(layers) != OK:
		atlas = null
		return
	bind_material(mat)

func bind_material(mat: ShaderMaterial) -> void:
	if atlas != null:
		mat.set_shader_parameter("tracks", atlas)
		mat.set_shader_parameter("track_grid", Vector3(SCALE, SIDE, COLS))
		mat.set_shader_parameter("track_origin", ORIGIN)
		mat.set_shader_parameter("track_extent", Vector2(B.WORLD_W, B.WORLD_H))

func reset() -> void:
	var blank := Image.create(SIZE, SIZE, false, Image.FORMAT_R8)
	for id in patches:
		if atlas != null:
			atlas.update_layer(blank, id)
	patches.clear()
	_last.clear()
	_tick = -1
	_time = 0.0
	_flush = 0.0

func _dab(p: Vector2, tire: bool) -> void:
	var pt := (p - ORIGIN) * SCALE - Vector2.ONE * 0.5
	# I skarvar får båda sidor exakt samma prov, även vid fyra hörn.
	for y in range(maxi(0, floori((pt.y - 3.5) / SIDE)), mini(ROWS, floori((pt.y + 3.5) / SIDE) + 1)):
		for x in range(maxi(0, floori((pt.x - 3.5) / SIDE)), mini(COLS, floori((pt.x + 3.5) / SIDE) + 1)):
			var id := y * COLS + x
			if not patches.has(id):
				patches[id] = Patch.new(_time)
			var patch: Patch = patches[id]
			patch.dab(pt.x - x * SIDE + 1, pt.y - y * SIDE + 1, tire)

func _trace(next: Dictionary, key, p: Vector2, tire := false) -> void:
	var at: Vector2 = _last.get(key, p)
	var dist := p.distance_to(at)
	if dist > 4.0: # förflyttning vid exempelvis byte av bil
		next[key] = p
		return
	if dist >= INTERVAL:
		var step := (p - at) * (INTERVAL / dist)
		for j in floori(dist / INTERVAL):
			at += step
			_dab(at, tire)
	next[key] = at

# Följ hjulens lägen var för sig. Även när ett fordon vrider sig på
# stället får inner- och ytterhjul var sin sammanhängande båge.
func _roll(next: Dictionary, fleet: int, id: int, p: Vector2, angle: float, width: float, bike := false) -> void:
	var right := Vector2(cos(angle), -sin(angle))
	var side := right * width
	if bike:
		var back := -right.orthogonal()
		_trace(next, Vector3i(fleet, id, 0), p + back * 0.855, true)
		p -= back * 0.629
	_trace(next, Vector3i(fleet, id, -1), p - side, true)
	_trace(next, Vector3i(fleet, id, 1), p + side, true)

func sample(s) -> void:
	var next := {}
	if s.in_car:
		_roll(next, 1, s.car_no, s.player, s.car.dir, 0.88 if s.is_box(s.bed()) else 0.64)
	else:
		_trace(next, Vector2i.ZERO, s.player)
	for r in s.robots:
		_trace(next, Vector2i(2, r.id), Vector2(r.x, r.y))
	for c in s.carriers:
		var p := Vector2(c.x, c.y)
		if c.has("truck"):
			_roll(next, 3, c.id, p, c.dir, WIDTHS.box)
		else:
			# Bäraren saknar egen styrvinkel. Behåll riktningen under lastning.
			var key := Vector2i(3, c.id)
			var last: Vector3 = _last.get(key, Vector3(p.x, p.y, 0))
			var d := p - Vector2(last.x, last.y)
			var angle := atan2(-d.x, -d.y) if d.length_squared() > 0.0001 else last.z
			next[key] = Vector3(p.x, p.y, angle)
			if _last.has(key):
				_roll(next, 3, c.id, p, angle, 0.56)
	for v in s.couriers:
		if WIDTHS.has(v.kind):
			_roll(next, 4, v.id, v.pos, v.dir, WIDTHS[v.kind], v.kind == "moped")
	for owner in s.pack_vans:
		var v: Dictionary = s.pack_vans[owner]
		_roll(next, 5, hash(owner), v.pos, v.dir, WIDTHS.pack)
	_last = next

func update(s, dt: float, view: Rect2) -> void:
	if dt <= 0.0 or atlas == null:
		return
	_time += dt
	if s.tick_n != _tick:
		sample(s)
		_tick = s.tick_n
	# Högst en bit av återväxten per bild.
	for id in patches:
		var patch: Patch = patches[id]
		if patch.due <= _time and not patch.ink.is_empty():
			patch.fade(_time)
			break
	_flush -= dt
	if _flush > 0.0 or view.size.x <= 0.0:
		return
	_flush = 0.12
	var area := view.grow(2.0)
	for id in patches.keys():
		var patch: Patch = patches[id]
		if not patch.dirty:
			continue
		var corner := ORIGIN + Vector2(id % COLS, int(id) / COLS) * TILE
		if not area.intersects(Rect2(corner, Vector2.ONE * TILE)):
			continue
		atlas.update_layer(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, patch.pixels), id)
		patch.dirty = false
		if patch.ink.is_empty():
			patches.erase(id)

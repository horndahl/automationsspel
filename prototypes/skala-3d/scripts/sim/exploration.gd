extends RefCounted
## Spelarens bestående kartminne. En byte per 2×2 rutor, där noll är
## okänt. De tre första nivåerna tonar in kartan på insidan av gränsen.
const B = preload("res://scripts/sim/balance.gd")
const ORIGIN := Vector2i(B.WORLD_X0, B.WORLD_Y0)
const SIZE := Vector2i(B.WORLD_W, B.WORLD_H)
const WIDTH := B.WORLD_W / 2
const HEIGHT := B.WORLD_H / 2
const COUNT := WIDTH * HEIGHT
const SIGHT := 32
const DARK := Color("0d1e30")
const SHADES := [DARK, Color("122a40ce"), Color("12304585"), Color("11344a40"), Color.TRANSPARENT]

var revision := 0
var count := 0
var _cells := PackedByteArray()
var _visited := PackedByteArray()
var _world := 0
var _rev := -1
var _mask: Image
var _saved := PackedByteArray()
var _saved_rev := -1

func _init() -> void:
	_cells.resize(COUNT)
	_visited.resize(COUNT)

func known(point: Vector2) -> bool:
	var p := Vector2i(point.floor()) - ORIGIN
	return Rect2i(Vector2i.ZERO, SIZE).has_point(p) and _cells[(p.y / 2) * WIDTH + p.x / 2] > 0

func fits_near(center: Vector2, size: Vector2i) -> bool:
	var corner := (Vector2i(center.floor()) - ORIGIN - size / 2).clamp(Vector2i.ZERO, SIZE - size)
	var visible := Rect2i(corner / 2, size / 2)
	for i in COUNT:
		if _cells[i] and not visible.has_point(Vector2i(i % WIDTH, i / WIDTH)):
			return false
	return true

func fraction() -> float:
	return float(count) / COUNT

## Endast en ny mittpunkt eller större radie kräver en sökning. Täckningen
## ökar alltid, även när ett fordon vänder eller ett relä tappar ström.
func reveal(point: Vector2, radius := SIGHT) -> void:
	if not point.is_finite() or not Rect2(ORIGIN, SIZE).has_point(point):
		return
	var c := (Vector2i(point.floor()) - ORIGIN) / 2
	var index := c.y * WIDTH + c.x
	if _visited[index] >= radius:
		return
	_visited[index] = radius
	var r := radius / 2
	var changed := false
	var outer := r * r
	var inner := maxi(0, r - 3) ** 2
	for y in range(maxi(0, c.y - r), mini(HEIGHT, c.y + r + 1)):
		var dy := (y - c.y) * (y - c.y)
		var half := floori(sqrt(outer - dy))
		var row := y * WIDTH
		for x in range(maxi(0, c.x - half), mini(WIDTH, c.x + half + 1)):
			var i := row + x
			if _cells[i] == 4:
				continue
			var d2 := (x - c.x) * (x - c.x) + dy
			var level := 4 if d2 <= inner else clampi(r - ceili(sqrt(d2)) + 1, 1, 3)
			if _cells[i] >= level:
				continue
			if _cells[i] == 0:
				count += 1
			_cells[i] = level
			changed = true
			if _mask != null:
				_mask.fill_rect(Rect2i(x * 2, y * 2, 2, 2), SHADES[level])
	if changed:
		revision += 1

func _building(e: Dictionary) -> void:
	var center := Vector2(e.x + e.w * 0.5, e.y + e.h * 0.5)
	var radius := 14 + maxi(e.w, e.h)
	if e.kind in ["belt", "bridge", "splitter", "sorter"] or (e.kind == "vatska" and e.vt in ["ror", "rorbro"]):
		radius = 8
	reveal(center, radius)

## Vid vanlig utbyggnad räcker ändringsloggen. Kameran ingår aldrig i underlaget.
func update(s) -> void:
	reveal(B.PLAYER_START, 38)
	reveal(s.player)
	var world = s.world
	var id: int = world.get_instance_id()
	if _world != id or _rev != world.rev:
		var changes = world.changes_since(_rev) if _world == id else null
		if changes == null:
			for e in world.entities:
				_building(e)
		else:
			for change in changes:
				if change[5] == -1:
					var e = world.at(change[1], change[2])
					if e != null:
						_building(e)
		_world = id
		_rev = world.rev
	for e in s.relays():
		if s.relay_online(e):
			reveal(Vector2(e.x + e.w * 0.5, e.y + e.h * 0.5), int(B.RELAY_RADIUS) + 2)
	for car in s.cars:
		reveal(Vector2(car.x, car.y), 14)
	for robot in s.robots:
		reveal(Vector2(robot.x, robot.y), 10)
	for c in s.carriers:
		reveal(Vector2(c.x, c.y), 12)
	for v in s.couriers:
		reveal(v.pos, 12)

## Sparfilen innehåller bara kartminnet. Bild och besökta mittpunkter
## är lokala cacheminnen och påverkar inte nätets kontrollsumma.
func data() -> PackedByteArray:
	if _saved_rev != revision:
		_saved = _cells.compress(FileAccess.COMPRESSION_DEFLATE)
		_saved_rev = revision
	return _saved

func restore(s, bytes) -> void:
	if bytes is PackedByteArray and not bytes.is_empty():
		var known_cells: PackedByteArray = bytes.decompress(COUNT, FileAccess.COMPRESSION_DEFLATE)
		if known_cells.size() == COUNT:
			_cells = known_cells
			count = COUNT - _cells.count(0)
			revision += 1
	if count == 0:
		# Äldre sparningar har ingen gånghistorik. Bevara spår av gruvor,
		# avverkning och inspelade transporter även efter att byggen rivits.
		for trace in [s.ore_used, s.felled]:
			for tile in trace:
				if not known(Vector2(tile)):
					reveal(Vector2(tile), 16)
		for line in s.lines:
			for stop in line.route:
				reveal(stop.p, 12)
		for guest in s.crew.values():
			reveal(guest.get("pos", B.PLAYER_START))
	update(s)

## Mörkret är ogenomskinligt över okända rutor. Rutnätet ger orientering
## utan att avslöja en strand eller ett malmfält. Skapa bara bilden vid behov.
func mask() -> Image:
	if _mask == null:
		_mask = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		_mask.fill(DARK)
		for x in range(0, SIZE.x, 32):
			_mask.fill_rect(Rect2i(x, 0, 1, SIZE.y), Color("102538"))
		for y in range(0, SIZE.y, 32):
			_mask.fill_rect(Rect2i(0, y, SIZE.x, 1), Color("102538"))
			for x in range(0, SIZE.x, 32):
				_mask.fill_rect(Rect2i(x, y, 2, 2), Color("213a4d"))
		for i in COUNT:
			if _cells[i]:
				_mask.fill_rect(Rect2i((i % WIDTH) * 2, (i / WIDTH) * 2, 2, 2), SHADES[mini(4, _cells[i])])
	return _mask

func cover(img: Image, corner := ORIGIN) -> void:
	img.blend_rect(mask(), Rect2i(corner - ORIGIN, img.get_size()), Vector2i.ZERO)

extends RefCounted
## Gångvägar i fabriken. Vägvalen är en del av simuleringen, även efter laddning.
const B = preload("res://scripts/sim/balance.gd")
const HALF := Vector2(0.5, 0.5)
const SIDES := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const DIAGS := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
const NEED := [3, 6, 12, 9] # de två sidornas bitar för varje diagonal
const LOCAL_LIMIT := 96

static func clear_cell(s, c: Vector2i) -> bool:
	if not B.in_world(c.x, c.y) or s.terrain_at(c.x, c.y) != "" or (not s.lunar and B.garage_wall(c.x, c.y)):
		return false
	return not _solid(s, s.world.at(c.x, c.y))

static func _solid(s, e) -> bool:
	return e != null and (s.SOLID.has(e.kind) or e.kind == "source" or
		(e.kind == "vatska" and B.FLUID_PARTS[e.vt].get("machine", false)))

static func open_side(s, cell: Vector2i, size := Vector2i.ONE) -> bool:
	for y in size.y:
		if clear_cell(s, cell + Vector2i(size.x, y)) or clear_cell(s, cell + Vector2i(-1, y)):
			return true
	for x in size.x:
		if clear_cell(s, cell + Vector2i(x, size.y)) or clear_cell(s, cell + Vector2i(x, -1)):
			return true
	return false

## En visad ståplats går först. Nya byggnader saknas i rutnätet, så använd hela
## ritningens omkrets och låt sökningen välja en nåbar sida.
static func _ends(s, to: Vector2, work: Vector2i, site_size: Vector2i) -> Dictionary:
	var cell := Vector2i(to.floor())
	if site_size == Vector2i.ZERO and clear_cell(s, cell):
		var mid := Vector2(cell) + HALF
		return {cell: to.clamp(mid - HALF * 0.5, mid + HALF * 0.5)}
	var e = s.world.at(work.x, work.y)
	var box := Rect2i(work, site_size)
	if site_size == Vector2i.ZERO:
		box = Rect2i(work, Vector2i.ONE) if e == null else Rect2i(e.x, e.y, e.w, e.h)
	var ends := {}
	for d in SIDES:
		var side := Vector2i(0, 1) if d.x != 0 else Vector2i(1, 0)
		var base: Vector2i = box.position + (box.size * d if d.x + d.y > 0 else d)
		for i in box.size.x * side.x + box.size.y * side.y:
			var c: Vector2i = base + side * i
			if clear_cell(s, c):
				ends[c] = Vector2(c) + HALF
	return ends

## Långa uppdrag kan gå tvärs över världen. Dela ett söknät mellan
## lärlingarna i samma värld. Godot söker i C++ och hoppar över raka delar.
## Cache och köordning lagras aldrig i sparfilen. Endast den valda vägen sparas.
const WORLD := Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
var grid: AStarGrid2D
var _world := 0
var _rev := -1
var _failed := {}

func prepare(s) -> void:
	var id: int = s.world.get_instance_id()
	if _world == id and _rev == s.world.rev:
		return
	var changed = s.world.changes_since(_rev) if _world == id else null
	_world = id
	_rev = s.world.rev
	_failed.clear()
	if changed != null:
		for entry in changed:
			var area := Rect2i(entry[1], entry[2], entry[3], entry[4]).intersection(WORLD)
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					var c := Vector2i(x, y)
					grid.set_point_solid(c, not clear_cell(s, c))
		return
	if grid == null:
		grid = AStarGrid2D.new()
		grid.region = WORLD
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.jumping_enabled = true
		grid.update()
	else:
		grid.fill_solid_region(WORLD, false)
	var terrain: PackedByteArray = s.terrain
	if terrain.size() != WORLD.get_area():
		terrain = s.make_terrain()
	for kind in [1, 2]:
		var i := terrain.find(kind)
		while i >= 0:
			grid.set_point_solid(WORLD.position + Vector2i(i % B.WORLD_W, i / B.WORLD_W))
			i = terrain.find(kind, i + 1)
	if not s.lunar:
		for wall in B.GARAGE_WALLS:
			grid.fill_solid_region(wall)
	for e in s.world.entities:
		if _solid(s, e):
			grid.fill_solid_region(Rect2i(e.x, e.y, e.w, e.h))

func _long_path(s, start: Vector2i, ends: Dictionary) -> PackedVector2Array:
	var path := PackedVector2Array()
	if not WORLD.has_point(start):
		return path
	prepare(s)
	# Fasta mål och samma gångväg ger samma svar tills någon bygger eller river.
	# Behåll även misslyckade sökningar, så att en instängd lärling kan vänta billigt.
	var key := [start, ends.keys()]
	if _failed.has(key):
		return path
	# Om någon hunnit bygga på lärlingen måste den fortfarande kunna gå ut.
	var blocked := grid.is_point_solid(start)
	if blocked:
		grid.set_point_solid(start, false)
	var goals := ends.keys()
	while not goals.is_empty():
		var at := 0
		for i in range(1, goals.size()):
			if start.distance_squared_to(goals[i]) < start.distance_squared_to(goals[at]):
				at = i
		var goal: Vector2i = goals.pop_at(at)
		var points := grid.get_id_path(goal, start)
		if points.is_empty():
			continue
		# Hoppen beskriver sökningen. Lärlingen går och kontrollerar hörn ruta för ruta.
		var cell := start
		for i in range(points.size() - 2, -1, -1):
			var step := (points[i] - cell).sign()
			while cell != points[i]:
				cell += step
				path.append(Vector2(cell) + HALF)
		if path[-1] != ends[goal]:
			path.append(ends[goal])
		break
	if blocked:
		grid.set_point_solid(start)
	if path.is_empty():
		if _failed.size() >= 128:
			_failed.clear()
		_failed[key] = true
	return path

## Behåll det lokala vägvalet för korta uppdrag, även i små fabriker utan söknät.
static func _search(s, start: Vector2i, to: Vector2, work: Vector2i, site_size := Vector2i.ZERO) -> PackedVector2Array:
	var ends := _ends(s, to, work, site_size)
	var path := PackedVector2Array()
	if ends.is_empty():
		return path
	if ends.has(start):
		path.append(ends[start])
		return path
	if not open_side(s, start):
		return path
	if start.distance_squared_to(Vector2i(to.floor())) > 16 * 16:
		return s.walk_map._long_path(s, start, ends)
	# Sök baklänges från alla möjliga ståplatser. Ett inbyggt mål upptäcks
	# då utan att vi söker igenom hela fabriken utanför hindret.
	var open: Array[Vector3i] = []
	var cells: Array[Vector2i] = []
	var cost := {}
	for end in ends:
		open.append(Vector3i(0, 0, cells.size()))
		cells.append(end)
		cost[end] = 0
	var prev := {}
	var closed := {}
	var free := {start: true}
	while not open.is_empty():
		if closed.size() >= LOCAL_LIMIT:
			return s.walk_map._long_path(s, start, ends)
		var cell := cells[open.pop_back().z]
		if closed.has(cell):
			continue
		if cell == start:
			while not ends.has(cell):
				cell = prev[cell]
				path.append(Vector2(cell) + HALF)
			if path[-1] != ends[cell]:
				path.append(ends[cell])
			return path
		closed[cell] = true
		var mask := 0
		for i in 8:
			# Båda sidor om en diagonal måste vara öppna.
			if i >= 4 and (mask & NEED[i - 4]) != NEED[i - 4]:
				continue
			var n: Vector2i = cell + (SIDES[i] if i < 4 else DIAGS[i - 4])
			if not free.has(n):
				free[n] = clear_cell(s, n)
			if not free[n]:
				continue
			mask |= 1 << i
			var g: int = cost[cell] + (10 if i < 4 else 14)
			if closed.has(n) or g >= cost.get(n, 1000000):
				continue
			cost[n] = g
			prev[n] = cell
			var d := (start - n).abs()
			var h := 10 * maxi(d.x, d.y) + 4 * mini(d.x, d.y)
			var rank := Vector3i(-g - h, -h, cells.size())
			open.insert(open.bsearch(rank), rank)
			cells.append(n)
	return path

## En byggnad som tillkommer under gång kan även spärra hörnet på nästa diagonal.
static func _can_step(s, a: Vector2i, b: Vector2i) -> bool:
	return clear_cell(s, b) and (a.x == b.x or a.y == b.y or
		(clear_cell(s, Vector2i(a.x, b.y)) and clear_cell(s, Vector2i(b.x, a.y))))

static func walk(s, r: Dictionary, to: Vector2, work: Vector2i, speed: float, state: String, site_size := Vector2i.ZERO) -> bool:
	var here := Vector2(r.x, r.y)
	var route = r.get("route")
	if route != null and route.to == to and route.work == work:
		if route.get("retry", 0) > s.tick_n:
			r.state = "no_path"
			return false
		if route.i >= route.points.size() or not _can_step(s, Vector2i(here.floor()), Vector2i(route.points[route.i].floor())):
			route = null
	else:
		route = null
	if route == null:
		var points := _search(s, Vector2i(here.floor()), to, work, site_size)
		route = {"to": to, "work": work, "points": points, "i": 0}
		r["route"] = route
		if points.is_empty():
			r.prog = 0
			r.state = "no_path"
			route["retry"] = s.tick_n + B.TPS + int(r.id) % 5
			return false
	var goal: Vector2 = route.points[route.i]
	if here == goal:
		return true
	r.state = state
	r.prog = 0
	# Ta med resten av steget runt hörnet, även med uppgraderad gånghastighet.
	var dist := here.distance_to(goal)
	if dist > speed + 0.00001:
		here = here.move_toward(goal, speed)
	else:
		here = goal
		if route.i + 1 < route.points.size():
			route.i += 1
			var next: Vector2 = route.points[route.i]
			if speed > dist and _can_step(s, Vector2i(here.floor()), Vector2i(next.floor())):
				here = here.move_toward(next, speed - dist)
	r.x = here.x
	r.y = here.y
	return false

extends RefCounted
## Planering i kartfönstret. Tråden läser bara en kopia av hindren och den
## oföränderliga terrängen. Själva rutten skickas med nätkommandot.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Game = preload("res://scripts/sim/game.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const WORLD := Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
const HALF := Vector2(0.5, 0.5)

static func snapshot(s, a: Dictionary, b: Dictionary, kind: String, existing = null, via := PackedVector2Array()) -> Dictionary:
	var blocks := _obstacles(s) if kind != "air" else []
	return {"a":Grid.storage_center(a), "b":Grid.storage_center(b), "kind":kind,
		"via":via.duplicate(), "blocks":blocks, "start":existing.legs[0].path[0] if existing != null else Vector2.INF}

static func _obstacles(s) -> Array:
	var blocks: Array[Rect2i] = []
	if not s.lunar:
		blocks.append_array(B.GARAGE_WALLS)
	for e in s.world.entities:
		if Game.SOLID.has(e.kind) or e.kind == "source" or (e.kind == "vatska" and B.FLUID_PARTS[e.vt].get("machine", false)):
			blocks.append(Rect2i(e.x, e.y, e.get("w", 1), e.get("h", 1)))
	return blocks

## Använd vägvalen mellan de två inspelade stoppen i valfri riktning.
## Lastreglerna kommer fortfarande från lagren. Fordonets storlek avgör
## var det kan parkera vid respektive stopp.
static func recorded(line: Dictionary, a: Dictionary, b: Dictionary) -> PackedVector2Array:
	var ca := Vector2i(a.x,a.y)
	var cb := Vector2i(b.x,b.y)
	var from = null
	var points := PackedVector2Array()
	for st in line.route:
		if st.k == "go":
			if from != null and st.p.distance_to(Grid.storage_center(a)) > 5.2 and st.p.distance_to(Grid.storage_center(b)) > 5.2:
				points.append(st.p)
		elif st.c == ca or st.c == cb:
			if from != null and st.c != from:
				if from == cb:
					points.reverse()
				return points
			from = st.c
			points.clear()
	return PackedVector2Array()

var ground := {}

func _land(p: Vector2i) -> bool:
	if not ground.has(p):
		ground[p] = Game.terrain_at(p.x, p.y) == ""
	return ground[p]

func _docks(grid: AStarGrid2D, pos: Vector2, dest: Vector2, radius: int) -> Array:
	var choices := []
	for y in range(-5, 6):
		for x in range(-5, 6):
			var c := Vector2i(pos.floor()) + Vector2i(x, y)
			var p := Vector2(c) + HALF
			if pos.distance_to(p) > 5.2 or not grid.is_in_boundsv(c) or grid.is_point_solid(c):
				continue
			choices.append([c, p.distance_to(dest) + pos.distance_to(p) * 1.25])
	choices.sort_custom(func(a, b): return a[1] < b[1])
	var ends := []
	for pair in choices:
		var c: Vector2i = pair[0]
		var ok := true
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if not _land(c + Vector2i(x, y)):
					ok = false
					break
			if not ok:
				break
		if ok:
			ends.append(c)
			if ends.size() >= 8:
				break
	return ends

## Kontrollera först den föreslagna korridoren. Fyll kringliggande block där
## den träffar berg eller vatten så att nästa sökning kan ta vägen runt.
func _segment(grid: AStarGrid2D, a: Vector2i, b: Vector2i, r: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if a == b or not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return out
	for attempt in 48:
		if grid.is_point_solid(a) or grid.is_point_solid(b):
			break
		var ids := grid.get_id_path(a, b)
		if ids.is_empty():
			break
		var hit := false
		for c in ids:
			var bad := false
			for y in range(-r, r+1):
				for x in range(-r, r+1):
					if not _land(c + Vector2i(x,y)):
						bad = true
						break
				if bad:
					break
			if not bad:
				continue
			hit = true
			for y in range(-12,13):
				for x in range(-12,13):
					var p: Vector2i = c + Vector2i(x,y)
					if WORLD.has_point(p) and not _land(p):
						grid.fill_solid_region(Rect2i(p, Vector2i.ONE).grow(r))
			break
		if hit:
			continue
		for i in ids.size():
			if i > 0 and i+1 < ids.size() and ids[i]-ids[i-1] == ids[i+1]-ids[i]:
				continue
			out.append(Vector2(ids[i]) + HALF)
		break
	return out

func _grid_for(area: Rect2i, r: int, blocks: Array) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = area.intersection(WORLD.grow(-r))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for obstacle in blocks:
		grid.fill_solid_region(obstacle.grow(r))
	return grid

## Anslut utan hopp från den faktiska positionen. En skåplastbil som
## står tätt intill ett hus måste kunna backa rakt ut före första svängen.
func join_route(s, v: Dictionary, goal: Dictionary, kind: String) -> PackedVector2Array:
	var start := D.Road._pos(v)
	var radius: int = D.VEHICLES[kind].radius
	var mid := Rect2i(Vector2i(start.floor()), Vector2i.ONE).expand(Vector2i(goal.p.floor()))
	var blocks := _obstacles(s)
	for margin in [36, 136, 640]:
		var grid := _grid_for(mid.grow(margin), radius, blocks)
		var a = D.Road._anchor(s, grid, start, v.dir, kind == "box")
		var b = D.Road._anchor(s, grid, goal.p, goal.dir, v.has("truck"))
		if a == null or b == null:
			break
		var ca := Vector2i(a.floor())
		var cb := Vector2i(b.floor())
		var path := _segment(grid, ca, cb, radius)
		if ca == cb or not path.is_empty():
			# Behåll mittpunkterna på diagonaler och den exakta infartsvinkeln.
			path.insert(0, a)
			path.append(b)
			path.append(goal.p)
			return path
		if grid.region == WORLD.grow(-radius):
			break
	return PackedVector2Array()

func plan(job: Dictionary) -> PackedVector2Array:
	var path := PackedVector2Array()
	if job.kind == "air":
		path.append(job.a)
		path.append_array(job.via)
		path.append(job.b)
		return path
	var r: int = D.VEHICLES[job.kind].radius
	var mid: Rect2i = Rect2i(Vector2i(job.a.floor()), Vector2i.ONE).expand(Vector2i(job.b.floor()))
	for v in job.via:
		mid = mid.expand(Vector2i(v.floor()))
	for margin in [24, 136, 640]:
		var grid := _grid_for(mid.grow(margin), r, job.blocks)
		var starts := _docks(grid, job.a, job.b, r) if job.start == Vector2.INF else [Vector2i(job.start.floor())]
		var ends := _docks(grid, job.b, job.a, r)
		if starts.is_empty() or ends.is_empty():
			return path
		for i in maxi(starts.size(), ends.size()):
			var c: Vector2i = starts[i % starts.size()]
			var stops := []
			for p in job.via:
				stops.append(Vector2i(p.floor()))
			stops.append(ends[i % ends.size()])
			path.clear()
			for dest in stops:
				var part := _segment(grid, c, dest, r)
				if part.size() < 2:
					path.clear()
					break
				if path.size() > 0:
					part.remove_at(0)
				path.append_array(part)
				c = dest
			if not path.is_empty():
				return path
		if grid.region == WORLD.grow(-r):
			break
	return path

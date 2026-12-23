extends RefCounted
## Lokalt, läsbart utsnitt av nätet runt den valda byggnaden.
## Sparar bara rutornas positioner. Inget läggs till i simuleringen.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Shapes = preload("res://scripts/shapes.gd")
const STEP := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const MAX_LINKS := 600

static func battery_unit(e: Dictionary) -> bool:
	return e.get("vt") == "laddare" or e.get("ptype") == "batteribank"

static func supports(e) -> bool:
	return e != null and (e.kind == "instance" or Grid.has_pipe_port(e) or battery_unit(e))

static func center(e: Dictionary) -> Vector2:
	return Vector2(e.x + e.w * 0.5, e.y + e.h * 0.5)

static func _pt(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)

static func _send(grid, e: Dictionary, dest: Vector2i, d: int, item: String, s) -> bool:
	match e.kind:
		"sorter":
			return d == (Grid.left(e.rot) if e.filter == item else e.rot)
		"splitter":
			return d != Grid.opposite(e.rot)
		"power": return e.ptype == "batteribank" and item == "batteri"
		"vatska": return Grid.fluid_recipe(e).get("items", {}).has(item)
		"sink":
			# Precis som i lagrets utmatning krävs ett rakt band från framsidan.
			# Ett tomt lager är fortfarande anslutet. Saldot visas separat.
			if e.role != "depot" or e.rot != d:
				return false
			var belt = grid.at(dest.x, dest.y)
			if belt == null or belt.kind != "belt" or belt.rot != d:
				return false
			if not e.has("hub"):
				return Vector2i(e.x, e.y) + STEP[d] == dest
			for i in 2:
				if Grid.hub_exit(e, i) == dest:
					return e.lanes[i].item in ["", item]
			return false
		"drill", "source":
			return e.get("item") == item and grid._feeds(e, dest, d, s)
		"instance":
			var v = s.get_version(e.module_id, e.version)
			if v == null:
				return false
			for p in Grid.instance_ports(e, s):
				if p.dir == "out" and p.outward == d and Vector2i(p.ax, p.ay) + STEP[d] == dest:
					return v.card.outputs.any(func(o): return o.port == p.id and o.item == item)
			return false
	return grid._feeds(e, dest, d, s)

static func _accept(e: Dictionary, at: Vector2i, d: int, item: String, s) -> bool:
	match e.kind:
		"belt": return d != Grid.opposite(e.rot)
		"sorter", "splitter": return d == e.rot
		"bridge", "sink", "workbench": return true
		"machine": return e.recipe != null and B.RECIPES[e.recipe].inputs.has(item)
		"vatska": return B.FLUID_PARTS[e.vt].get("solid", {}).has(item)
		"power": return (e.ptype == "batteribank" and item == "laddat") or (e.ptype == "kolkraft" and item == "kol") or (e.ptype in B.BURNERS and item == "ved")
		"instance":
			for p in Grid.instance_ports(e, s):
				if p.dir == "in" and p.item == item and p.outward == Grid.opposite(d) and Vector2i(p.ax, p.ay) == at:
					return true
	return false

## Ett band kan ta emot från sidan. Broar leder rakt genom korsningen.
## En sorterare väljer endast grenen för aktuell vara.
static func _belts(s, e: Dictionary, p: Dictionary, item: String, graph: Dictionary) -> void:
	var incoming: bool = p.dir == "in"
	var branch := {"item": item, "input": incoming, "lines": PackedVector2Array(),
		"ends": [], "gap": {}, "port": p.id, "open": false}
	graph.branches.append(branch)
	var start := Vector2i(p.ax, p.ay)
	var queue := [[start, int(p.outward)]]
	var seen := {}
	var idx := 0
	while idx < queue.size() and graph.count < MAX_LINKS:
		var cell: Vector2i = queue[idx][0]
		var step: int = queue[idx][1]
		idx += 1
		var next: Vector2i = cell + STEP[step]
		var part = s.world.at(next.x, next.y)
		var d := Grid.opposite(step) if incoming else step
		var key := Vector3i(cell.x, cell.y, step)
		if seen.has(key):
			continue
		seen[key] = true
		if part == null:
			continue
		if incoming:
			if not _send(s.world, part, cell, d, item, s):
				continue
		elif not _accept(part, next, d, item, s):
			continue
		var a := _pt(cell)
		var b := _pt(next)
		# Sluta vid porten i väggen, även på en container med flera portar.
		if cell == start:
			a += Vector2(STEP[step]) * 0.43
		if part.w > 1 or part.h > 1:
			b -= Vector2(STEP[step]) * 0.43
		branch.lines.append(b if incoming else a)
		branch.lines.append(a if incoming else b)
		graph.count += 1
		graph.area = graph.area.expand(b)
		match part.kind:
			"bridge":
				queue.append([next, step])
			"belt", "splitter", "sorter":
				if incoming:
					if part.kind == "belt":
						for i in 4:
							if i != part.rot:
								queue.append([next, i])
					else:
						queue.append([next, Grid.opposite(part.rot)])
				elif part.kind == "splitter":
					for i in [part.rot, Grid.left(part.rot), Grid.right(part.rot)]:
						queue.append([next, i])
				else:
					queue.append([next, Grid.left(part.rot) if part.kind == "sorter" and part.filter == item else part.rot])
			_:
				if part.id != e.id:
					branch.ends.append(part.id)
	if graph.count >= MAX_LINKS:
		graph.truncated = true
	branch.open = branch.ends.is_empty() and not graph.truncated
	if incoming and branch.open and e.kind == "instance":
		branch.gap = s.world.input_gap(e, item, s)

static func _pipe_segment(branch: Dictionary, a: Vector2, ah: float, b: Vector2, bh: float) -> void:
	branch.lines.append(a)
	branch.lines.append(b)
	branch.heights.append(ah)
	branch.heights.append(bh)

static func _pipe_line(branch: Dictionary, part: Dictionary, link: Dictionary) -> void:
	var other: Dictionary = link.other
	var dir := Vector2(STEP[link.dir])
	var a: Vector2 = center(part) if part.w == 1 and part.h == 1 else link.at - dir * 0.14
	var b: Vector2 = center(other) if other.w == 1 and other.h == 1 else link.at + dir * 0.14
	var low := Shapes.PIPE_Y + 0.14
	if not link.span:
		_pipe_segment(branch, a, low, b, low)
		return
	var top := (Shapes.SPAN_X_Y if link.dir % 2 else Shapes.SPAN_Z_Y) + 0.14
	var bend := dir * 0.24
	_pipe_segment(branch, a, low, a, top - 0.24)
	_pipe_segment(branch, a, top - 0.24, a + bend, top)
	_pipe_segment(branch, a + bend, top, b - bend, top)
	_pipe_segment(branch, b - bend, top, b, top - 0.24)
	_pipe_segment(branch, b, top - 0.24, b, low)

static func _pipes(s, e: Dictionary, graph: Dictionary) -> void:
	var branch := {"item": "", "input": false, "lines": PackedVector2Array(), "heights": PackedFloat32Array(),
		"ends": [], "gap": {}, "port": "", "open": false}
	graph.branches.append(branch)
	var queue := [e]
	var seen := {e.id: true}
	var drawn := {}
	while not queue.is_empty() and graph.count < MAX_LINKS:
		var part: Dictionary = queue.pop_back()
		for link in s.world.fluid_links(part):
			var other: Dictionary = link.other
			var key := Vector2i(mini(part.id, other.id), maxi(part.id, other.id))
			if drawn.has(key):
				continue
			drawn[key] = true
			graph.count += 1
			_pipe_line(branch, part, link)
			graph.area = graph.area.expand(center(other))
			if seen.has(other.id):
				continue
			seen[other.id] = true
			if Grid.fluid_member(other):
				queue.append(other)
			else:
				branch.ends.append(other.id)
	graph.truncated = not queue.is_empty()
	branch.open = graph.count == 0

static func trace(s, e: Dictionary, output := "") -> Dictionary:
	var graph := {"count": 0, "branches": [], "truncated": false, "area": Rect2(Vector2(e.x, e.y), Vector2(e.w, e.h))}
	if e.kind == "instance":
		var v = s.get_version(e.module_id, e.version)
		if v != null:
			for p in Grid.instance_ports(e, s):
				for row in (v.card.inputs if p.dir == "in" else v.card.outputs):
					if row.port == p.id and (output == "" or (p.dir == "out" and row.item == output and row.rate > 0)):
						_belts(s, e, p, row.item, graph)
	elif Grid.has_pipe_port(e):
		_pipes(s, e, graph)
	if battery_unit(e) or e.get("vt") == "raffinaderi":
		# Dessa maskiner har fria kanter. Följ endast band som faktiskt möter höljet.
		var inputs: Array = ["laddat"] if e.kind == "power" else Grid.fluid_recipe(e).solid.keys()
		var outputs: Array = ["batteri"] if e.kind == "power" else Grid.fluid_recipe(e).items.keys()
		for d in 4:
			for i in (e.w if d % 2 == 0 else e.h):
				var edge := Vector2i(e.x + (i if d % 2 == 0 else (e.w - 1 if d == 1 else 0)),
					e.y + (i if d % 2 == 1 else (e.h - 1 if d == 2 else 0)))
				var next: Vector2i = edge + STEP[d]
				var part = s.world.at(next.x, next.y)
				if part == null or part.kind != "belt" or part.rot % 2 != d % 2:
					continue
				var outgoing: bool = part.rot == d
				var port := {"dir": "out" if outgoing else "in", "ax": edge.x, "ay": edge.y, "outward": d, "id": d * 4 + i}
				for item in (outputs if outgoing else inputs):
					_belts(s, e, port, item, graph)
	return graph

static func estimate(e: Dictionary, rate: float) -> float:
	return rate * clampf(e.flow.util, 0.0, 1.0) * clampf(e.get("pw", 1.0), 0.0, 1.0)

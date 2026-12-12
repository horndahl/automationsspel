extends RefCounted
## Läs enbart rutnätet under draget. Bygg först när spelaren släpper.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const STEP := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const LIMIT := 1600

static func supports(t: Dictionary) -> bool:
	return t.kind == "belt" or (t.kind == "vatska" and t.vt == "ror")

## En entydig ingång eller två band på rad. Behåll valt håll vid en korsning.
static func snap(s, view: String, cell: Vector2i, fallback: int) -> int:
	var grid = s.grid_of(view)
	if grid.at(cell.x, cell.y) != null:
		return fallback
	var candidates := []
	for d in 4:
		var to: Vector2i = cell + STEP[d]
		var part = grid.at(to.x, to.y)
		if part == null:
			continue
		if part.kind == "instance":
			for p in Grid.instance_ports(part, s):
				if p.dir == "in" and Vector2i(p.ax, p.ay) == to and p.outward == Grid.opposite(d):
					candidates.append(d)
		elif part.kind in ["belt", "splitter", "sorter"] and part.rot == d:
			var back: Vector2i = cell - STEP[d]
			if grid._feeds(grid.at(back.x, back.y), cell, d, s):
				candidates.append(d)
		elif part.kind == "sink":
			candidates.append(d)
	return candidates[0] if candidates.size() == 1 else fallback

static func _anchor(s, grid, cell: Vector2i, other: Vector2i, start: bool, pipe: bool, item: String) -> Dictionary:
	var e = grid.at(cell.x, cell.y)
	if e == null:
		return {"cell": cell, "dir": -1, "item": ""}
	if not pipe and e.kind in ["belt", "source", "drill", "machine"] and start:
		var output: String = e.item if e.kind in ["drill", "source"] and e.get("item") != null else ""
		return {"cell": Grid.machine_output_cell(e), "dir": e.rot, "item": output}
	if not pipe and e.kind == "instance":
		var best := {}
		var dist := INF
		for p in Grid.instance_ports(e, s):
			if p.dir != ("out" if start else "in") or (item != "" and p.item != null and p.item != item):
				continue
			var edge := Vector2i(p.ax, p.ay)
			var pos: Vector2i = edge + STEP[p.outward]
			var score := edge.distance_squared_to(cell) * 100.0 + pos.distance_to(other)
			if score < dist and grid.at(pos.x, pos.y) == null:
				best = {"cell": pos, "dir": p.outward if start else Grid.opposite(p.outward), "item": p.item if p.item != null else ""}
				dist = score
		return best
	var accept: bool = not start and e.kind in ["sink", "machine", "belt", "splitter", "sorter"]
	var output := ""
	if not pipe and start and e.kind == "vatska":
		var items: Dictionary = Grid.fluid_recipe(e).get("items", {})
		if items.size() == 1:
			output = items.keys()[0]
			accept = true
	elif not pipe and e.get("ptype") == "batteribank":
		accept = start or item in ["", "laddat"]
		output = "batteri" if start else ""
	elif not start and e.kind == "vatska":
		var solids: Dictionary = B.FLUID_PARTS[e.vt].get("solid", {})
		accept = not solids.is_empty() and (item == "" or item in solids)
	elif not start and e.kind == "power":
		accept = e.ptype in B.BURNERS and (item in ["", "ved"] or (item == "kol" and e.ptype == "kolkraft"))
	if not (Grid.has_pipe_port(e) if pipe else accept):
		return {}
	var choices := []
	for d in 4:
		if pipe and e.get("vt", "") == "ventil" and e.rot % 2 != d % 2:
			continue
		if not pipe and ((e.kind == "belt" and e.rot == d) or (e.kind in ["splitter", "sorter"] and e.rot != Grid.opposite(d))):
			continue
		for i in (e.w if d % 2 == 0 else e.h):
			var edge := Vector2i(e.x + (i if d % 2 == 0 else (e.w - 1 if d == 1 else 0)),
				e.y + (i if d % 2 == 1 else (e.h - 1 if d == 2 else 0)))
			var pos: Vector2i = edge + STEP[d]
			var score := pos.distance_to(other) + edge.distance_to(cell) * 0.1
			if grid.at(pos.x, pos.y) == null:
				choices.append({"cell": pos, "dir": d if start else Grid.opposite(d), "item": output, "score": score})
	if choices.is_empty():
		return {}
	choices.sort_custom(func(a, b): return a.score < b.score)
	var nearest: Dictionary = choices[0].duplicate()
	nearest.options = choices
	return nearest

static func _free(s, grid, view: String, pos: Vector2i) -> bool:
	if grid.at(pos.x, pos.y) != null:
		return false
	if view == "floor" and (not s.in_reach(pos.x, pos.y) or (not s.sites.is_empty() and s.site_at(pos.x, pos.y) != null)):
		return false
	return s.in_bounds(view, pos.x, pos.y, 1, 1)

## Kortaste lediga väg. Börja med raka steg. Passera aldrig genom en befintlig ledning.
static func _path(s, grid, view: String, a: Dictionary, b: Dictionary, pipe: bool) -> Array:
	# Börja vid alla lediga fästen. Den närmaste kanten kan ligga i en återvändsgränd.
	var queue := []
	var from := {}
	var seen := {}
	var goals := {}
	var last: Vector2i = b.cell
	for target in b.get("options", [b]):
		if _free(s, grid, view, target.cell):
			goals[target.cell] = target.dir
	if goals.is_empty():
		return []
	for src in a.get("options", [a]):
		if _free(s, grid, view, src.cell):
			queue.append(src.cell)
			from[src.cell] = src.cell
			seen[src.cell] = true
	var head := 0
	while head < queue.size() and head < LIMIT:
		var c: Vector2i = queue[head]
		head += 1
		if goals.has(c):
			b.dir = goals[c]
			var cells := [c]
			while c != from[c]:
				c = from[c]
				cells.push_front(c)
			return cells
		var forward := STEP.find(c - from[c])
		if forward < 0:
			forward = 1 if last.x > c.x else (3 if last.x < c.x else (2 if last.y > c.y else 0))
		for turn in [0, 1, 3, 2]:
			var d: int = (forward + turn) % 4
			var nxt: Vector2i = c + STEP[d]
			if seen.has(nxt):
				continue
			if not pipe and goals.get(nxt, -1) >= 0 and d == Grid.opposite(goals[nxt]):
				continue
			seen[nxt] = true
			if not _free(s, grid, view, nxt):
				continue
			from[nxt] = c
			queue.append(nxt)
	return []

static func plan(s, view: String, t: Dictionary, start: Vector2i, end: Vector2i, rot: int) -> Dictionary:
	var grid = s.grid_of(view)
	var pipe: bool = t.kind == "vatska"
	var result := {"cells": [], "dirs": [], "cost": {}, "target": end, "error": B.t("No clear route. Choose another endpoint.")}
	if view == "floor" and s.in_car:
		result.error = B.t("Get out of the car to build (G).")
		return result
	if not supports(t) or not s.tool_unlocked(t) or (pipe and view != "floor"):
		return result
	var a := _anchor(s, grid, start, end, true, pipe, "")
	if a.is_empty():
		return result
	var b := _anchor(s, grid, end, start, false, pipe, a.item)
	if b.is_empty():
		return result
	if view == "floor" and (not a.get("options", [a]).any(func(p): return s.in_reach(p.cell.x, p.cell.y)) or not b.get("options", [b]).any(func(p): return s.in_reach(p.cell.x, p.cell.y))):
		result.error = B.t("Too far away – go closer.")
		return result
	var cells := _path(s, grid, view, a, b, pipe)
	if cells.is_empty():
		return result
	result.cells = cells
	result.error = ""
	var liquid := ""
	for i in cells.size():
		var c: Vector2i = cells[i]
		var d: int = b.dir if b.dir >= 0 else rot
		if i + 1 < cells.size():
			d = STEP.find(cells[i + 1] - c)
		elif b.dir < 0 and not pipe:
			d = snap(s, view, c, STEP.find(c - cells[i - 1]) if i > 0 else (a.dir if a.dir >= 0 else rot))
		result.dirs.append(d)
		if pipe:
			var piece := Grid.make_fluid("ror", c.x, c.y, 0)
			piece.fk = liquid
			var error: String = s.prepare_fluid(piece, grid.fluid_links(piece))
			if error != "":
				result.error = error
			liquid = piece.fk
	if view == "floor" or s.phase == "bench":
		var unit: Dictionary = s.tool_cost(t)
		for it in unit:
			result.cost[it] = unit[it] * cells.size()
		if not s.can_pay(result.cost):
			result.error = B.t("The backpack doesn't have enough (%s).") % B.cost_label(result.cost)
	return result

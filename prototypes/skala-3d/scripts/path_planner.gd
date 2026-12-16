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
		elif part.kind == "sink" or (part.kind == "workbench" and s.research_open()):
			candidates.append(d)
	return candidates[0] if candidates.size() == 1 else fallback

## En ritning har samma anslutningar som den färdiga byggnaden. Läs bara dess geometri.
static func _planned_part(s, q: Dictionary) -> Dictionary:
	var e: Dictionary = q.t.duplicate()
	e.merge({"x": q.x, "y": q.y, "w": q.w, "h": q.h, "rot": q.rot})
	match e.kind:
		"lager", "central":
			e.kind = "sink"
		"matare":
			e.kind = "source"
			e.item = "kristall"
		"copy":
			var m = s.get_module(e.module_id)
			if m != null:
				e.kind = "instance"
				e.version = m.versions.size()
	return e

static func _anchor(s, grid, cell: Vector2i, other: Vector2i, start: bool, pipe: bool, item: String, pending: Dictionary) -> Dictionary:
	var e = grid.at(cell.x, cell.y)
	if e == null and pending.has(cell):
		e = _planned_part(s, pending[cell])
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
			if score < dist and grid.at(pos.x, pos.y) == null and not pending.has(pos):
				best = {"cell": pos, "dir": p.outward if start else Grid.opposite(p.outward), "item": p.item if p.item != null else ""}
				dist = score
		return best
	var accept: bool = not start and (e.kind in ["sink", "machine", "belt", "splitter", "sorter"] or (e.kind == "workbench" and s.research_open()))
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

static func _reachable(s, pos: Vector2i, sites: bool) -> bool:
	return s.can_reach_site(pos.x, pos.y) if sites else s.in_reach(pos.x, pos.y)

static func _free(s, grid, view: String, pos: Vector2i, taken: Dictionary, sites: bool) -> bool:
	if grid.at(pos.x, pos.y) != null or taken.has(pos):
		return false
	if view == "floor" and not _reachable(s, pos, sites):
		return false
	return s.in_bounds(view, pos.x, pos.y, 1, 1)

## Avståndet till rektangeln runt målen är en undre gräns för återstående steg.
static func _rank(c: Vector2i, box: Rect2i, steps: int, index: int) -> Vector3i:
	var d := (c - c.clamp(box.position, box.end - Vector2i.ONE)).abs()
	return Vector3i(-steps - d.x - d.y, -d.x - d.y, -index)

## A* mellan alla lediga fästen. Ett relä kan täcka längre drag än en breddsökning hinner med.
static func _path(s, grid, view: String, a: Dictionary, b: Dictionary, pipe: bool, taken: Dictionary, sites: bool) -> Array:
	var queue: Array[Vector3i] = []
	var points: Array[Vector2i] = []
	var from := {}
	var steps := {}
	var closed := {}
	var goals := {}
	var last: Vector2i = b.cell
	var box := Rect2i(last, Vector2i.ONE)
	for target in b.get("options", [b]):
		if _free(s, grid, view, target.cell, taken, sites):
			goals[target.cell] = target.dir
			box = box.merge(Rect2i(target.cell, Vector2i.ONE))
	if goals.is_empty():
		return []
	for src in a.get("options", [a]):
		if _free(s, grid, view, src.cell, taken, sites):
			var rank := _rank(src.cell, box, 0, points.size())
			queue.insert(queue.bsearch(rank), rank)
			points.append(src.cell)
			from[src.cell] = src.cell
			steps[src.cell] = 0
	while not queue.is_empty() and closed.size() < LIMIT:
		var c: Vector2i = points[-queue.pop_back().z]
		if closed.has(c):
			continue
		if goals.has(c):
			b.dir = goals[c]
			var cells := [c]
			while c != from[c]:
				c = from[c]
				cells.push_front(c)
			return cells
		closed[c] = true
		var forward := STEP.find(c - from[c])
		if forward < 0:
			forward = 1 if last.x > c.x else (3 if last.x < c.x else (2 if last.y > c.y else 0))
		for turn in [0, 1, 3, 2]:
			var d: int = (forward + turn) % 4
			var nxt: Vector2i = c + STEP[d]
			var cost: int = steps[c] + 1
			if closed.has(nxt) or cost >= steps.get(nxt, LIMIT + 1):
				continue
			if not pipe and goals.get(nxt, -1) >= 0 and d == Grid.opposite(goals[nxt]):
				continue
			if not _free(s, grid, view, nxt, taken, sites):
				closed[nxt] = true
				continue
			steps[nxt] = cost
			from[nxt] = c
			var rank := _rank(nxt, box, cost, points.size())
			queue.insert(queue.bsearch(rank), rank)
			points.append(nxt)
	return []

static func plan(s, view: String, t: Dictionary, start: Vector2i, end: Vector2i, rot: int, sites := false) -> Dictionary:
	var grid = s.grid_of(view)
	var pipe: bool = t.kind == "vatska"
	var result := {"sites": sites, "cells": [], "dirs": [], "cost": {}, "target": end, "error": B.t("No clear route. Choose another endpoint.")}
	if sites and (view != "floor" or not s.has_unlock("robot")):
		result.error = B.t("Research the Apprentice first (F): it is apprentices that build build sites.")
		return result
	if view == "floor" and s.in_car and not sites:
		result.error = B.t("Get out of the car to build (G).")
		return result
	if not supports(t) or not s.tool_unlocked(t) or (pipe and view != "floor"):
		return result
	var taken: Dictionary = s.site_cells() if view == "floor" else {}
	var pending := taken if sites else {}
	var a := _anchor(s, grid, start, end, true, pipe, "", pending)
	if a.is_empty():
		return result
	var b := _anchor(s, grid, end, start, false, pipe, a.item, pending)
	if b.is_empty():
		return result
	if view == "floor":
		for edge in [a, b]:
			if not edge.get("options", [edge]).any(func(p): return _reachable(s, p.cell, sites)):
				result.error = s.reach_error(edge.cell.x, edge.cell.y, 1, 1, sites)
				return result
	var cells := _path(s, grid, view, a, b, pipe, taken, sites)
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
		if sites and cells.size() > B.SITE_MAX - s.sites.size():
			result.error = B.t("The route needs %d build sites. Space left for %d.") % [cells.size(), B.SITE_MAX - s.sites.size()]
		elif not sites and not s.can_pay(result.cost):
			result.error = B.t("The backpack doesn't have enough (%s).") % B.cost_label(result.cost)
	return result

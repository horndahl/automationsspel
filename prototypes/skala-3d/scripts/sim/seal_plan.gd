extends RefCounted
## Ett isolerat prov av utkastet och de hallar som använder det. Varken
## bibliotek, lagersaldon eller kopior ändras innan spelaren godkänner.
const Grid = preload("res://scripts/sim/grid.gd")
const B = preload("res://scripts/sim/balance.gd")

var _versions := {}
var _level: int
var _step: int
var _locks: Dictionary
var _mutex := Mutex.new()
var _progress := 0.0
var _cancelled := false
var stamp: int
var mid
var version := 0
var next := {}
var removed := []
var halls := []
var error := ""
var blocked_feed := {}
var index := 0
var test := {}
var stalls := {}
var _assemblers := []

static func signature(s) -> int:
	var b = s.bench
	return hash([s.engineering.get("active", false), b.editing, b.frame, b.ports, s.bench_level(), Grid.clean_copy(b.grid.entities),
		s.library.map(func(m): return [m.id, m.versions.size()]), s.research_done, s.unlocks])

func _init(s) -> void:
	s.sync_locks()
	_step = Grid.belt_step
	_locks = Grid.locked.duplicate()
	_level = s.bench_level()
	stamp = signature(s)
	var b = s.bench
	mid = b.editing
	test = Grid.begin_measure(b.frame, Grid.clean_copy(b.grid.entities), b.ports.duplicate(true))
	if s.engineering.get("active", false):
		_assemblers = test.grid.entities.filter(func(e): return e.kind == "machine" and e.mtype == "montering")
	_copy_cards(s, test.entities)
	if mid == null:
		return
	version = s.get_module(mid).versions.size() + 1
	for h in s.library:
		var old: Dictionary = h.versions[-1]
		if old.entities.any(func(e): return e.kind == "instance" and e.module_id == mid):
			_copy_cards(s, old.entities)
			halls.append({"module_id": h.id, "prev": old.duplicate(true), "next": {}, "issue": ""})

func _copy_cards(s, entities: Array) -> void:
	for e in entities:
		if e.kind != "instance":
			continue
		if not _versions.has(e.module_id):
			_versions[e.module_id] = {}
		if not _versions[e.module_id].has(e.version):
			_versions[e.module_id][e.version] = s.get_version(e.module_id, e.version).duplicate(true)

## Under hallprovet syns den föreslagna versionen endast i provets egen vy.
func get_version(id: String, n: int):
	if id == mid and n == version:
		return next
	return _versions[id][n]

func progress() -> float:
	_mutex.lock()
	var value := _progress
	_mutex.unlock()
	return value

func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()

func run() -> void:
	while index <= halls.size() and error == "":
		if test.is_empty():
			var h: Dictionary = halls[index - 1]
			var g := Grid.new()
			for e in Grid.clean_copy(h.prev.entities):
				e.erase("id")
				g.add(e)
			if not bump(g, h.prev.frame, mid, version, next.frame):
				h.issue = "space"
				index += 1
				continue
			test = Grid.begin_measure(h.prev.frame, g.entities, h.prev.get("draft_ports", h.prev.ports).duplicate(true))
		test.grid.test_belt_step = _step
		test.grid.test_locks = _locks
		Grid.advance_measure(test, self, 64)
		# Ta stickprov efter uppvärmningen. Mät väntan i testkopian, aldrig i den levande fabriken.
		if not _assemblers.is_empty() and test.step > B.MEASURE_WARMUP:
			for m in _assemblers:
				var reason = m.missing if m.status == "starve" else m.status
				stalls[reason] = stalls.get(reason, 0) + 1
		if test.step == B.MEASURE_TICKS:
			var result := Grid.measured_card(test, self)
			var v := {"frame": test.frame, "entities": test.entities, "ports": test.ports,
				"card": result.card, "level": _level if index == 0 else 2}
			# En stillastående port ingår inte i receptet, men hör till spelarens ritning.
			if not result.unused.is_empty():
				v.draft_ports = test.ports
				v.ports = test.ports.filter(func(p): return not Grid.port_id(p) in result.unused)
			if index == 0:
				if v.card.outputs.is_empty():
					error = "The module produces nothing in the test run. It needs an out port that gets items."
					if not test.sinks.is_empty():
						blocked_feed = _wrong_inlet(test.grid)
						error = "Nothing reached an out port during the test. Check the machines and the belt directions."
				removed = result.unused
				next = v
			elif v.card.outputs.is_empty():
				halls[index - 1].issue = "ports"
			else:
				halls[index - 1].next = v
			test = {}
			index += 1
		_mutex.lock()
		_progress = (index + float(test.get("step", 0)) / B.MEASURE_TICKS) / (1 + halls.size())
		var stop := _cancelled
		_mutex.unlock()
		if stop:
			return

## En delare eller sorterare kan bara matas bakifrån. Peka bara ut en
## infart där en riktig vara har fastnat under själva förseglingsprovet.
static func _wrong_inlet(g: Grid) -> Dictionary:
	for e in g.entities:
		if e.kind != "belt" or e.item == null:
			continue
		var part = g.at(e.x + Grid.DX[e.rot], e.y + Grid.DY[e.rot])
		if part != null and part.kind in ["splitter", "sorter"] and part.rot != e.rot:
			return {"item":e.item, "kind":part.kind, "column":part.x + 1, "row":part.y + 1, "dir":e.rot}
	return {}

## Prova hela bytet på en kopia av hallen så att två växande lådor
## inte kan reservera samma ruta eller lämna ett halvt ändrat utkast.
static func bump(g: Grid, frame: Vector2i, id: String, n: int, target: Vector2i) -> bool:
	var b := Grid.box_size(target)
	for e in g.entities:
		if e.kind != "instance" or e.module_id != id:
			continue
		var sz := Grid.rotated_size(b.x, b.y, e.rot)
		if e.x + sz.x > frame.x or e.y + sz.y > frame.y or not g.is_free(e.x, e.y, sz.x, sz.y, e.id):
			return false
		e.version = n
		e.w = sz.x
		e.h = sz.y
		e.flow = Grid.empty_flow()
		g.touch()
	return true

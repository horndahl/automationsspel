extends RefCounted
## En förseglad plåtlinje bygger en kopia på månen med lokala råvaror.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const GOAL := 10
const DESCENT := 4 * B.TPS
const STALL := 60 * B.TPS
var plan: Dictionary
var sim
var approach := 0
var idle := 0
var built := 0
var stores := []

## Välj en fungerande kompakt linje från spelarens bibliotek. Landarens egen
## press finns också om spelaren har ersatt alla sina gamla plåtritningar.
static func manifest(s, backup := false) -> Dictionary:
	var pilot: int = s.robots[0].id if not s.robots.is_empty() else 1
	var best := {}
	if not backup:
		for m in s.library:
			var v: Dictionary = m.versions.back()
			var c: Dictionary = v.card
			if v.get("level", 1) != 1 or c.inputs.size() != 1 or c.outputs.size() != 1:
				continue
			if c.inputs[0].item != "metall" or c.outputs[0].item != "plat" or c.outputs[0].rate < 20:
				continue
			if c.cost.size() != 1 or not c.cost.has("plat") or c.cost.plat > 80:
				continue
			var config := _line(v, m.id, m.name, m.versions.size())
			if not config.is_empty() and (best.is_empty() or config.cost < best.cost):
				best = config
	if best.is_empty():
		var g := Grid.new()
		for x in 10:
			g.add(Grid.make_machine("press", x, 1, 1) if x == 1 else Grid.make_belt(x, 1, 1))
		var ports := [{"edge":3, "offset":1, "dir":"in", "item":"metall"}, {"edge":1, "offset":1, "dir":"out", "item":null}]
		var frame := Vector2i(10, 8)
		var v := {"level":1, "frame":frame, "ports":ports, "entities":g.entities, "card":Grid.measure(frame, g.entities, ports).card}
		best = _line(v, "lander", "Plate", 1)
		best.standard = v
	best.pilot = pilot
	best.onboard = s.robots.is_empty()
	best.research = s.research_done.duplicate()
	return best

## Vänd metallintaget åt vänster. Ett band på varje sida håller bilden samlad.
static func _line(v: Dictionary, mid: String, title: String, version: int) -> Dictionary:
	var rot := 0
	for p in Grid.box_ports(v.frame, v.ports, 0):
		if p.dir == "in":
			rot = (3 - int(p.outward)) % 4
	var src := -1
	var dst := -1
	for p in Grid.box_ports(v.frame, v.ports, rot):
		if p.dir == "in" and p.outward == 3:
			src = p.cy
		elif p.dir == "out" and p.outward == 1:
			dst = p.cy
	if src < 0 or dst < 0:
		return {}
	var size := Grid.box_size(v.frame)
	if rot % 2:
		size = Vector2i(size.y, size.x)
	var parts := [
		{"t":{"kind":"copy", "module_id":mid}, "rot":rot, "x":3, "y":-src, "w":size.x, "h":size.y},
		{"t":{"kind":"belt"}, "x":2, "y":0, "w":1, "h":1, "rot":1},
		{"t":{"kind":"belt"}, "x":3 + size.x, "y":dst - src, "w":1, "h":1, "rot":1},
	]
	return {"mid":mid, "name":title, "version":version, "parts":parts, "pitch":maxi(5, size.y + 2),
		"end":Vector2i(4 + size.x, dst - src), "cost":int(v.card.cost.plat) + 2 * int(B.LOGISTICS_COST.belt.plat)}

func setup(child, parent, config: Dictionary, saved := {}) -> void:
	plan = config
	sim = child
	approach = DESCENT
	sim.phase = "floor"
	sim.player = Vector2(-9999, -9999)
	sim.research_done = plan.research
	sim.lunar = true
	sim.unlocks = ["floor", "belt", "robot", "lager", "drill", "sol"]
	# Lås versionen även om spelaren sedan bygger om sin ritning på jorden.
	var versions: Array = [plan.standard] if plan.has("standard") else parent.get_module(plan.mid).versions.slice(0, plan.version)
	sim.library = [{"id": plan.mid, "name": plan.name, "versions": versions}]
	sim.world = Grid.new()
	for row in [0, plan.pitch]:
		var cell := Vector2i(0, row)
		sim.ore[cell] = "metall"
		sim.ore_cap[cell] = 1000
		if saved.is_empty():
			sim.world.add(Grid.make_drill(0, row, 1, "metall"))
			sim.world.add(Grid.make_power("sol", 1, row - 2))
			sim.world.add(Grid.make_sink(plan.end.x, plan.end.y + row, 1, "depot"))
	if saved.is_empty():
		for q in plan.parts:
			if q.t.kind == "copy":
				var v: Dictionary = versions.back()
				sim.world.add(Grid.make_instance(plan.mid, plan.version, q.x, q.y, q.rot, v.frame))
			else:
				sim.world.add(Grid.make_belt(q.x, q.y, q.rot))
			var site: Dictionary = q.duplicate(true)
			site.y += plan.pitch
			site.id = sim.sites.size() + 1
			site.by = 0
			sim.sites.append(site)
		sim.robots.append({"id": plan.pilot, "x": plan.end.x + 0.5, "y": plan.end.y + 1.8,
			"chore": "", "step": 0, "prog": 0, "n": 0, "tc": null, "state": "idle", "carry": {}})
	else:
		approach = saved.approach
		idle = saved.idle
		built = saved.built
		sim.tick_n = saved.tick
		sim.robots = saved.robots
		sim.sites = saved.sites
		sim.ore_used = saved.ore
		sim.world = Grid.from_data(saved.grid)
	for row in [0, plan.pitch]:
		stores.append(sim.world.at(plan.end.x, row + plan.end.y))
	if saved.is_empty():
		sim._tick_power()

func data() -> Dictionary:
	return {"plan": plan, "lunar": true, "approach": approach,
		"idle": idle, "built": built, "tick": sim.tick_n, "grid": sim.world.to_data(),
		"robots": sim.robots, "sites": sim.sites, "ore": sim.ore_used}

func plates(index: int) -> int:
	return int(stores[index].counts.get("plat", 0))

func finished() -> bool:
	return built > 0 and plates(1) >= GOAL

func stalled() -> bool:
	return idle >= STALL

func running() -> bool:
	return not finished() and not stalled()

## Bara den förseglade kopian är kopplad till det andra lagret. Väskan,
## fria kopior och jordens lager finns inte i den här världen.
func advance() -> void:
	if not running():
		return
	if approach > 0:
		approach -= 1
		return
	# Band- och borrhastighet är gemensamma optimeringar i Grid. Låt
	# utvecklingen på jorden fortsätta utan att ändra det provade bygget.
	var bs := Grid.belt_step
	var dt := Grid.drill_ticks
	Grid.belt_step = int(sim.fx("belt_step", B.BELT_STEP))
	Grid.drill_ticks = B.TICKS_PER_MIN / int(sim.fx("drill_rate", B.DRILL_RATE))
	# Klipp förbi väntan på byggplåt men ge lärlingen och de tio sista
	# leveranserna tid i bild. Inga varor eller arbetssteg hoppas över.
	var speed := clampi(ceili(float(plan.cost) / 5.0), 3, 12) if not built else 2
	if not built and plates(0) >= plan.cost:
		speed = 1
	for step in speed:
		var source := 0 if not sim.sites.is_empty() else 1
		var n := plates(source)
		var left: int = sim.sites.size()
		sim.tick_n += 1
		sim._tick_power()
		sim.world.tick(sim)
		sim._tick_robots()
		sim.events.clear()
		if built == 0 and sim.sites.is_empty():
			var base: Dictionary = plan.parts[0]
			var copy = sim.world.at(base.x, base.y + plan.pitch)
			if copy != null and copy.kind == "instance" and copy.module_id == plan.mid and copy.version == plan.version:
				built = sim.tick_n
		idle = 0 if left != sim.sites.size() or plates(source) != n else idle + 1
		if finished() or stalled():
			break
	Grid.belt_step = bs
	Grid.drill_ticks = dt

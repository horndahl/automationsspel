extends RefCounted
## Tio plåtar till. Provytan och månen använder samma två metallfält och samma
## regler. Enbart en förseglad version och lärlingens styrning följer med.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const GOAL := 10
const DESCENT := 4 * B.TPS
const STALL := 60 * B.TPS
var plan: Dictionary
var sim
var lunar := false
var paused := false
var speed := 4
var approach := 0
var idle := 0
var built := 0
var stores := []
var drills := []

## Autoanpassa ramen till två motstående uttag. En sparad mall får ange
## olika långa anslutningar, men inget extra gods eller andra byggnader.
static func layout(v: Dictionary) -> Dictionary:
	var c: Dictionary = v.card
	if v.get("level", 1) != 1 or c.inputs.size() != 1 or c.inputs[0].item != "metall":
		return {"error": B.t("Seal a container with a single metal input. Use a press on the drawing board (Tab)."),
			"port": _wrong_port(c.inputs, "metall") if v.get("level", 1) == 1 else ""}
	if c.outputs.size() != 1 or c.outputs[0].item != "plat":
		return {"error": B.t("Lead the press to one plate output and seal the design again."), "port": _wrong_port(c.outputs, "plat")}
	if c.cost.size() != 1 or int(c.cost.get("plat", 0)) <= 0:
		return {"error": B.t("The copy can only spend plates. Remove parts that cost other materials.")}
	var ports := Grid.box_ports(v.frame, v.ports, 0)
	var rot := 0
	var opposite := -1
	var outlet := ""
	for p in ports:
		if p.dir == "in":
			rot = (3 - int(p.outward)) % 4
			opposite = Grid.opposite(p.outward)
		else:
			outlet = p.id
	var src := -1
	var dst := -1
	for p in Grid.box_ports(v.frame, v.ports, rot):
		if p.dir == "in" and p.outward == 3:
			src = p.cy
		elif p.dir == "out" and p.outward == 1:
			dst = p.cy
	if src < 0 or dst < 0:
		return {"error": B.t("Move the plate output to the wall opposite the metal input. Seal again."),
			"port": outlet, "wall": opposite}
	var size := Grid.box_size(v.frame)
	if rot % 2:
		size = Vector2i(size.y, size.x)
	return {"size": size, "src": src, "dst": dst, "rot": rot}

## Behåll den första rätta porten och markera den som behöver ändras.
static func _wrong_port(flows: Array, item: String) -> String:
	for i in flows.size():
		if i > 0 or flows[i].item != item:
			return flows[i].get("port", "")
	return ""

static func _lengths(t: Dictionary, mid: String, l: Dictionary) -> Vector2i:
	var box = null
	var belts := {}
	for p in t.parts:
		if p.t.kind == "copy" and box == null and p.t.module_id == mid and p.rot == l.rot:
			box = p
		elif p.t.kind == "belt" and p.rot == 1:
			belts[Vector2i(p.x, p.y)] = true
		else:
			return Vector2i.ZERO
	if box == null:
		return Vector2i.ZERO
	var a := 0
	var b := 0
	while belts.erase(Vector2i(box.x - 1 - a, box.y + l.src)):
		a += 1
	while belts.erase(Vector2i(box.x + l.size.x + b, box.y + l.dst)):
		b += 1
	return Vector2i(a, b) if a in [1, 2, 3] and b in [1, 2, 3] and belts.is_empty() else Vector2i.ZERO

static func prepare(s, mid: String, version: int, pilot: int, stamp: String) -> Dictionary:
	if not s.expedition_open():
		return {"error": B.t("Complete the lander order to try the plate line.")}
	return preflight(s, mid, version, pilot, stamp)

## Samma validering i förhandsvisningen och hos värden. Bara prepare får
## starta ett jordprov. Här läser vi ritningen utan att boka last eller förare.
static func preflight(s, mid: String, version: int, pilot: int, stamp: String) -> Dictionary:
	var v = s.get_version(mid, version)
	if v == null or version != s.get_module(mid).versions.size():
		return {"error": B.t("Seal a plate line on the drawing board (Tab).")}
	var l := layout(v)
	if l.has("error"):
		return l
	var span: Vector2i = {"short": Vector2i.ONE, "long": Vector2i(3, 3)}.get(stamp, Vector2i.ZERO)
	if span == Vector2i.ZERO:
		var t = s.template_by_id(stamp)
		if t != null:
			span = _lengths(t, mid, l)
		if span == Vector2i.ZERO:
			return {"error": B.t("Use this container with 1–3 straight belts on each side pointing right, or choose Compact."), "field":"stamp"}
	if s.robot_by_id(pilot) == null:
		return {"error": B.t("Build an apprentice on Earth.") if s.has_unlock("robot") else B.t("Build an apprentice on Earth. Research Apprentice first (F)."), "field":"pilot"}
	var pitch := maxi(5, l.size.y + 2)
	var parts := [{"t": {"kind": "copy", "module_id": mid}, "rot": l.rot, "x": 2 + span.x, "y": -l.src, "w": l.size.x, "h": l.size.y}]
	for i in span.x + span.y:
		var out := i >= span.x
		parts.append({"t": {"kind": "belt"}, "x": 2 + i + (l.size.x if out else 0), "y": l.dst - l.src if out else 0, "w": 1, "h": 1, "rot": 1})
	return {"mid": mid, "version": version, "name": s.get_module(mid).name, "pilot": pilot, "stamp": stamp,
		"parts": parts, "pitch": pitch, "end": Vector2i(2 + span.x + l.size.x + span.y, l.dst - l.src),
		"cost": int(v.card.cost.plat) + (span.x + span.y) * int(B.LOGISTICS_COST.belt.plat),
		"research": s.research_done.duplicate()}

func setup(child, parent, config: Dictionary, launch := false, saved := {}) -> void:
	plan = config
	sim = child
	lunar = launch
	speed = 1 if launch else 4
	approach = DESCENT if launch else 0
	sim.phase = "floor"
	sim.player = Vector2(-9999, -9999)
	sim.research_done = plan.research
	sim.lunar = true
	sim.unlocks = ["floor", "belt", "robot", "lager", "drill", "sol"]
	# Lås versionen även om spelaren sedan bygger om sin ritning på jorden.
	var versions: Array = parent.get_module(plan.mid).versions.slice(0, plan.version)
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
		paused = saved.paused
		speed = saved.speed
		approach = saved.approach
		idle = saved.idle
		built = saved.built
		sim.tick_n = saved.tick
		sim.robots = saved.robots
		sim.sites = saved.sites
		sim.ore_used = saved.ore
		sim.world = Grid.from_data(saved.grid)
	for row in [0, plan.pitch]:
		drills.append(sim.world.at(0, row))
		stores.append(sim.world.at(plan.end.x, row + plan.end.y))
	if saved.is_empty():
		sim._tick_power()

func data() -> Dictionary:
	return {"plan": plan, "lunar": lunar, "paused": paused, "speed": speed, "approach": approach,
		"idle": idle, "built": built, "tick": sim.tick_n, "grid": sim.world.to_data(),
		"robots": sim.robots, "sites": sim.sites, "ore": sim.ore_used}

func plates(index: int) -> int:
	return int(stores[index].counts.get("plat", 0))

func finished() -> bool:
	return built > 0 and plates(1) >= GOAL

func supply_hint() -> String:
	return B.t("A needs metal") if not built else B.t("B needs metal")

func stalled() -> bool:
	return idle >= STALL

func running() -> bool:
	return not paused and not finished() and not stalled()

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

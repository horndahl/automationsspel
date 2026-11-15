extends RefCounted
## Spelets tillstånd och regler (port av src/sim/game.ts). Fungerar som kontext (ctx) åt rutnäten.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")

const SAVE_VERSION := 3
const SOLID := {"drill": true, "instance": true, "workbench": true, "sink": true}
const ACTIONS := {"build": 1, "remove": 1, "load": 1, "seal": 1, "reseal": 1, "copy_placed": 1, "copy_removed": 1,
	"port": 1, "frame": 1, "recipe": 1, "open_module": 1, "new_design": 1, "insyn": 1}

var tick_n := 0
var play_ms := 0.0
var phase := "bench" # bench | floor
var store := {}
var unlocks := ["belt"]
var order_idx := 0
var order_count := 0
var flow_hold := 0
var flow_buckets := {}
var flow_cur := {}
var bench := {} # frame, grid, ports, editing, name
var bench_hist := []
var world: Grid
var library := [] # {id, name, versions: [{frame, entities, ports, card}]}
var next_module_id := 1
var player := B.PLAYER_START
var mining = null # {cell, prog, count}
var mined_total := 0
var side_idx := 0 # Bergslagets beställningar
var side_count := 0
var side_hold := 0
var craft := {} # handförädling: recept -> antal kvar i kön
var craft_prog := 0
var ore := {}
var ore_cap := {} # ruta -> hur mycket malm rutan hade från början (räknas fram, sparas inte)
var ore_used := {} # ruta -> hur mycket som är taget
var research_done := []
var research_active := ""
var research_paid := {}
var free_copies := 0
var records := {"best_rate": 0.0, "min_area": null, "min_cost": null}
var log := []
var last_action_ms := 0.0
var messages := []
var events := [] # för grafik och ljud: {"kind": ...}

# ---------- uppstart ----------

static func new_game() -> Game:
	var s := Game.new()
	s.bench = {"frame": Vector2i(B.BENCH_W, B.BENCH_H), "grid": Grid.new(), "ports": B.DEFAULT_PORTS.duplicate(true), "editing": null, "name": ""}
	s.ore = gen_ore()
	s.ore_cap = gen_ore_cap()
	var g: Grid = s.bench.grid
	# startpaket: metallucka -> press -> Förråd är kopplat. Dragverket står okopplat.
	g.add(Grid.make_belt(0, 1, 1))
	g.add(Grid.make_belt(1, 1, 1))
	g.add(Grid.make_machine("press", 2, 1, 1))
	for x in range(3, 9):
		g.add(Grid.make_belt(x, 1, 1))
	g.add(Grid.make_belt(9, 1, 2))
	g.add(Grid.make_belt(9, 2, 2))
	g.add(Grid.make_belt(9, 3, 1))
	g.add(Grid.make_machine("dragverk", 2, 3, 1))
	s.sync_bench_ports()
	s.build_world()
	s.say(B.ORDERS[0].flavor)
	return s

func say(text: String) -> void:
	messages.append({"text": text, "tick": tick_n})
	if messages.size() > 6:
		messages.pop_front()
	events.append({"kind": "say", "text": text})

func log_event(type: String, data := {}) -> void:
	if ACTIONS.has(type):
		var gap := play_ms - last_action_ms
		if last_action_ms > 0 and gap > 120000:
			log.append({"t": tick_n, "ms": play_ms, "type": "idle", "data": {"seconds": int(gap / 1000)}})
		last_action_ms = play_ms
	log.append({"t": tick_n, "ms": play_ms, "type": type, "data": data})
	events.append({"kind": type, "data": data})

# ---------- kontext för rutnäten ----------

func get_module(id: String):
	for m in library:
		if m.id == id:
			return m
	return null

func get_version(id: String, version: int):
	var m = get_module(id)
	if m == null or version < 1 or version > m.versions.size():
		return null
	return m.versions[version - 1]

func has_unlock(u: String) -> bool:
	return u in unlocks

func on_deliver(sink: Dictionary, item: String) -> void:
	if sink.role != "store":
		return
	store[item] = store.get(item, 0) + 1
	var o = B.ORDERS[order_idx] if order_idx < B.ORDERS.size() else null
	if o != null and o.kind == "count" and o.item == item:
		order_count += 1
	var so = current_side_order()
	if so != null and so.kind == "count" and so.item == item:
		side_count += 1
	if phase == "floor":
		flow_cur[item] = flow_cur.get(item, 0) + 1

func workbench_accept(_wb: Dictionary, x: int, y: int, item: String, dir: int) -> bool:
	if phase != "bench":
		return false # efter förseglingen är bänken ett ritbord
	for p in workbench_ports():
		if p.dir != "in" or p.ax != x or p.ay != y or p.outward != Grid.opposite(dir) or p.item != item:
			continue
		for e in bench.grid.entities:
			if e.kind == "source" and e.port_id == p.id:
				if e.stock >= e.cap:
					return false
				e.stock += 1
				return true
		return false
	return false

# ---------- bänkens portar ----------

func sync_bench_ports() -> void:
	var g: Grid = bench.grid
	var old_stock := {}
	for e in g.entities.duplicate():
		if e.kind == "source" or e.kind == "sink":
			if e.kind == "source" and e.port_id != "":
				old_stock[e.port_id] = e.stock
			g.remove(e.id)
	var live := phase == "bench"
	for p in bench.ports:
		var c := Grid.bench_port_cell(p, bench.frame)
		var id := Grid.port_id(p)
		if p.dir == "in" and p.item != null:
			if live:
				g.add(Grid.make_source(c.x, c.y, Grid.opposite(p.edge), p.item, "hatch", 0, B.HATCH_CAP, old_stock.get(id, 0), id))
			else:
				g.add(Grid.make_source(c.x, c.y, Grid.opposite(p.edge), p.item, "test", 0, 0, 0, id))
		elif p.dir == "out":
			g.add(Grid.make_sink(c.x, c.y, p.edge, "store" if live else "trash", id))
	bench_hist = []

# ---------- världen ----------

static func hash01(x: int, y: int, k: int = 0) -> float:
	var h := (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0

static func gen_ore() -> Dictionary:
	var o := {}
	for p in B.ORE_PATCHES:
		var r: float = p.r
		for y in range(int(p.cy - r - 1), int(p.cy + r + 2)):
			for x in range(int(p.cx - r - 1), int(p.cx + r + 2)):
				var d := Vector2(x + 0.5 - p.cx, y + 0.5 - p.cy).length()
				if d < r - hash01(x, y, 3) * 1.1:
					o[Vector2i(x, y)] = p.item
	return o

## Hur mycket varje malmruta innehåller från början. Samma rutor som gen_ore, sista fältet vinner.
static func gen_ore_cap() -> Dictionary:
	var o := {}
	for p in B.ORE_PATCHES:
		var r: float = p.r
		for y in range(int(p.cy - r - 1), int(p.cy + r + 2)):
			for x in range(int(p.cx - r - 1), int(p.cx + r + 2)):
				var d := Vector2(x + 0.5 - p.cx, y + 0.5 - p.cy).length()
				if d < r - hash01(x, y, 3) * 1.1:
					o[Vector2i(x, y)] = int(p.get("rich", 150) * (0.75 + 0.5 * hash01(x, y, 5)))
	return o

func ore_left(x: int, y: int) -> int:
	var c := Vector2i(x, y)
	return maxi(0, int(ore_cap.get(c, 0)) - int(ore_used.get(c, 0)))

## Malmen i rutan, eller null om där aldrig fanns någon eller om den är slut.
func ore_at(x: int, y: int):
	if ore_left(x, y) <= 0:
		return null
	return ore.get(Vector2i(x, y), null)

func _take_ore(c: Vector2i) -> void:
	ore_used[c] = int(ore_used.get(c, 0)) + 1
	if ore_left(c.x, c.y) <= 0:
		events.append({"kind": "ore_out", "cell": c})

## Borren tar en malm ur rutorna under sig. Falskt när alla är tomma; då stannar borren.
func drill_take(e: Dictionary) -> bool:
	var spare: int = int(fx("spare", 0))
	e["n"] = int(e.get("n", 0)) + 1
	for dy in int(e.h):
		for dx in int(e.w):
			var c := Vector2i(e.x + dx, e.y + dy)
			if ore.get(c, null) == e.item and ore_left(c.x, c.y) > 0:
				if spare <= 0 or int(e.n) % spare != 0:
					_take_ore(c)
				return true
	e["empty"] = true
	events.append({"kind": "drill_empty", "id": e.id})
	say("En borr på %s har tömt sitt fält. Flytta den till ny malm." % B.item_name(e.item).to_lower())
	return false

# ---------- forskning ----------

## Värdet på en effekt från klar forskning. Senast klara projekt med nyckeln vinner.
func fx(key: String, default_value):
	var v = default_value
	for r in B.RESEARCH:
		if r.id in research_done and r.fx.has(key):
			v = r.fx[key]
	return v

func research_open() -> bool:
	return phase == "floor"

func research_state(id: String) -> String:
	if id in research_done:
		return "done"
	if research_active == id:
		return "active"
	var r = B.research_def(id)
	if r == null:
		return "locked"
	if r.has("needs") and not (r.needs in research_done):
		return "locked"
	return "open"

func start_research(id: String) -> String:
	if not research_open():
		return "Forskningen öppnar när du har förseglat din första container."
	var st := research_state(id)
	if st == "done":
		return ""
	if st == "locked":
		return "Forska fram %s först." % B.research_def(B.research_def(id).needs).name
	if research_active != id:
		research_active = id
		research_paid = {}
		log_event("research_start", {"id": id})
	return ""

func stop_research() -> void:
	# det som redan är betalt går tillbaka till ryggsäcken
	store = Grid.add_cost(store, research_paid)
	research_active = ""
	research_paid = {}

func research_progress() -> float:
	var r = B.research_def(research_active)
	if r == null:
		return 0.0
	var need := 0
	var paid := 0
	for it in r.cost:
		need += int(r.cost[it])
		paid += int(research_paid.get(it, 0))
	return float(paid) / maxf(1.0, need)

func _tick_research() -> void:
	var r = B.research_def(research_active)
	if r == null:
		return
	var done := true
	for it in r.cost:
		var left: int = int(r.cost[it]) - int(research_paid.get(it, 0))
		if left <= 0:
			continue
		var n: int = mini(left, mini(2, int(store.get(it, 0))))
		if n > 0:
			store[it] = int(store[it]) - n
			research_paid[it] = int(research_paid.get(it, 0)) + n
		if left - n > 0:
			done = false
	if done:
		research_done.append(r.id)
		research_active = ""
		research_paid = {}
		if r.fx.has("free_copies"):
			free_copies += int(r.fx.free_copies)
		log_event("research_done", {"id": r.id})
		events.append({"kind": "research_done", "id": r.id})
		say("Forskningen är klar: %s. %s" % [r.name, r.text])

func max_frame() -> Vector2i:
	return Vector2i(int(fx("frame_w", B.BENCH_W)), int(fx("frame_h", B.BENCH_H)))

func reach() -> float:
	return float(fx("reach", B.REACH))

func mine_ticks() -> int:
	return maxi(1, B.MINE_TICKS / int(fx("hand", 1)))

func build_world() -> void:
	world = Grid.new()
	world.add(Grid.make_workbench(B.WORKBENCH_POS.x, B.WORKBENCH_POS.y, 5, 4))
	var d := Grid.make_sink(B.DELIVERY.position.x, B.DELIVERY.position.y, 1, "store")
	d.w = B.DELIVERY.size.x
	d.h = B.DELIVERY.size.y
	world.add(d)

func workbench() -> Dictionary:
	for e in world.entities:
		if e.kind == "workbench":
			return e
	return {}

## Bänkens portar som de sitter på arbetsbänken i världen.
func workbench_ports() -> Array:
	var wb := workbench()
	var out := []
	for p in Grid.box_ports(bench.frame, bench.ports, 0):
		p.ax = wb.x + p.cx
		p.ay = wb.y + p.cy
		out.append(p)
	return out

# ---------- gubben ----------

func _blocked(p: Vector2) -> bool:
	var r := B.PLAYER_R
	if p.x - r < B.WORLD_X0 or p.y - r < B.WORLD_Y0 or p.x + r > B.WORLD_X1 or p.y + r > B.WORLD_Y1:
		return true
	for o in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var e = world.at(floori(p.x + o.x), floori(p.y + o.y))
		if e != null and SOLID.has(e.kind):
			return true
	return false

func move_player(dir: Vector2, dt: float) -> void:
	if dir == Vector2.ZERO:
		return
	var step := dir.normalized() * float(fx("speed", B.PLAYER_SPEED)) * dt
	if not _blocked(Vector2(player.x + step.x, player.y)):
		player.x += step.x
	if not _blocked(Vector2(player.x, player.y + step.y)):
		player.y += step.y

func in_reach(x: int, y: int, w := 1, h := 1) -> bool:
	return Vector2(x + w / 2.0, y + h / 2.0).distance_to(player) <= reach()

func covers_player(x: int, y: int, w: int, h: int) -> bool:
	var r := B.PLAYER_R
	return player.x + r > x and player.x - r < x + w and player.y + r > y and player.y - r < y + h

func near_workbench() -> bool:
	var wb := workbench()
	var cx := clampf(player.x, wb.x, wb.x + wb.w)
	var cy := clampf(player.y, wb.y, wb.y + wb.h)
	return Vector2(cx, cy).distance_to(player) <= 2.5

func set_mining(cell) -> String:
	if cell == null:
		mining = null
		return ""
	if ore_at(cell.x, cell.y) == null or world.at(cell.x, cell.y) != null:
		mining = null
		return ""
	if not in_reach(cell.x, cell.y):
		mining = null
		return "För långt bort – gå närmare."
	if mining == null or mining.cell != cell:
		mining = {"cell": cell, "prog": 0, "count": mining.count if mining != null else 0}
	return ""

func _tick_mining() -> void:
	if mining == null:
		return
	var c: Vector2i = mining.cell
	var it = ore_at(c.x, c.y)
	if it == null or not in_reach(c.x, c.y):
		mining = null
		return
	mining.prog += 1
	if mining.prog >= mine_ticks():
		mining.prog = 0
		mining.count += 1
		mined_total += 1
		_take_ore(c)
		store[it] = store.get(it, 0) + 1
		last_action_ms = play_ms
		events.append({"kind": "mined", "cell": c, "item": it})
		if mined_total % 10 == 1:
			log_event("mine", {"item": it, "total": mined_total})

## Handförädling: gör plåt eller tråd av malm i ryggsäcken, långsamt (samma tid som maskinen).
## Räknas inte till beställningarna – den finns så att man aldrig fastnar utan byggmaterial.
func queue_craft(recipe: String, n := 5) -> String:
	if not HAND_RECIPES.has(recipe):
		return ""
	var r: Dictionary = B.RECIPES[recipe]
	var raw: String = r.inputs.keys()[0]
	var have := int(store.get(raw, 0)) / int(r.inputs[raw]) - int(craft.get(recipe, 0))
	if have < 1:
		return "Ryggsäcken har för lite %s. Bryt malm först." % B.item_name(raw).to_lower()
	craft[recipe] = int(craft.get(recipe, 0)) + mini(n, have)
	return ""

const HAND_RECIPES := ["plat", "trad"]

func craft_ticks(recipe: String) -> int:
	return maxi(1, int(B.RECIPES[recipe].seconds * B.TPS) / int(fx("hand", 1)))

func _tick_craft() -> void:
	var rec := ""
	for k in HAND_RECIPES:
		if int(craft.get(k, 0)) > 0:
			rec = k
			break
	if rec == "":
		craft_prog = 0
		return
	var r: Dictionary = B.RECIPES[rec]
	var raw: String = r.inputs.keys()[0]
	if int(store.get(raw, 0)) < int(r.inputs[raw]):
		craft.erase(rec)
		craft_prog = 0
		return
	craft_prog += 1
	if craft_prog >= craft_ticks(rec):
		craft_prog = 0
		store[raw] = int(store[raw]) - int(r.inputs[raw])
		store[r.output] = int(store.get(r.output, 0)) + int(r.count)
		craft[rec] = int(craft[rec]) - 1
		if craft[rec] <= 0:
			craft.erase(rec)
		events.append({"kind": "crafted", "item": r.output})

## Lägg malm ur ryggsäcken i en lucka på bänken (bänkfasen).
func load_hatch(x: int, y: int) -> bool:
	if phase != "bench":
		return false
	var e = bench.grid.at(x, y)
	if e == null or e.kind != "source" or e.role != "hatch":
		return false
	var n: int = min(int(store.get(e.item, 0)), int(e.cap) - int(e.stock))
	if n > 0:
		store[e.item] = store.get(e.item, 0) - n
		e.stock += n
		log_event("load", {"item": e.item, "n": n})
	return true

# ---------- beställningar ----------

func flow_rate(item: String) -> float:
	var s := 0.0
	for v in flow_buckets.get(item, []):
		s += v
	return s

func current_order():
	return B.ORDERS[order_idx] if order_idx < B.ORDERS.size() else null

func _complete_order() -> void:
	var o: Dictionary = B.ORDERS[order_idx]
	for u in o.unlocks:
		if not (u in unlocks):
			unlocks.append(u)
	store = Grid.add_cost(store, o.reward)
	log_event("order_done", {"order": o.id})
	order_idx += 1
	order_count = 0
	flow_hold = 0
	var nxt = current_order()
	if "floor" in o.unlocks:
		say("Bänken räcker inte längre. Gå in i den (E) och tryck Försegla – det du byggt blir en container du kan ställa ut i världen.")
	elif nxt != null:
		say("Klart: %s. %s" % [o.text, nxt.flavor])
	if nxt == null:
		log_event("goal_reached")
		say("Norrsken Rymdteknik har fått sina sondmoduler. Spela vidare om du vill – rekorden räknas.")

## Bergslagets beställning just nu, eller null om kolet inte är hittat eller stegen är klar.
func current_side_order():
	if not has_unlock("kol") or side_idx >= B.SIDE_ORDERS.size():
		return null
	return B.SIDE_ORDERS[side_idx]

func _complete_side_order() -> void:
	var o: Dictionary = B.SIDE_ORDERS[side_idx]
	for u in o.unlocks:
		if not (u in unlocks):
			unlocks.append(u)
	store = Grid.add_cost(store, o.reward)
	log_event("order_done", {"order": "B%d" % o.id})
	side_idx += 1
	side_count = 0
	side_hold = 0
	var nxt = current_side_order()
	if nxt != null:
		say("Bergslaget: klart, %s. %s" % [o.text.to_lower(), nxt.flavor])
	else:
		say("Bergslaget är nöjda. Ritningen Tråd av folie är din: pressen gör folie av koppar, och dragverket drar 3 tråd av varje folie.")

func _tick_side_orders() -> void:
	# upptäckt: första kolet i ryggsäcken öppnar kolgrenen
	if not has_unlock("kol") and int(store.get("kol", 0)) > 0:
		unlocks.append_array(["kol", "smaltverk"])
		log_event("discover", {"item": "kol"})
		say("Du har hittat kol. Smältverket gör stål av 2 metall + 1 kol, dragverket drar kolfiber och ugnen bränner grafit. Bergslaget vill köpa stål.")
	var o = current_side_order()
	if o == null:
		return
	if o.kind == "count":
		if side_count >= o.amount:
			_complete_side_order()
		return
	if phase != "floor":
		return
	if flow_rate(o.item) >= o.amount:
		side_hold += 1
	else:
		side_hold = 0
	if side_hold >= o.get("minutes", 1) * B.TICKS_PER_MIN:
		_complete_side_order()

## Ritningar som inte är upplåsta (formarna byter inte till dem) och takterna som forskningen ger.
func sync_locks() -> void:
	Grid.belt_step = int(fx("belt_step", B.BELT_STEP))
	Grid.drill_ticks = B.TICKS_PER_MIN / int(fx("drill_rate", B.DRILL_RATE))
	var l := {}
	for rid in B.GATED_VERBS:
		if not has_unlock("recipe:" + rid):
			l[rid] = true
	Grid.locked = l

func _tick_orders() -> void:
	_tick_side_orders()
	var o = current_order()
	if o == null:
		return
	if o.kind == "count":
		if order_count >= o.amount:
			_complete_order()
		return
	if phase != "floor":
		return
	if flow_rate(o.item) >= o.amount:
		flow_hold += 1
	else:
		flow_hold = 0
	if flow_hold >= o.get("minutes", 1) * B.TICKS_PER_MIN:
		_complete_order()

func _roll_buckets() -> void:
	var keys := {}
	for k in flow_buckets:
		keys[k] = true
	for k in flow_cur:
		keys[k] = true
	for it in keys:
		if not flow_buckets.has(it):
			flow_buckets[it] = []
		flow_buckets[it].append(flow_cur.get(it, 0))
		if flow_buckets[it].size() > 60:
			flow_buckets[it].pop_front()
	flow_cur = {}

func floor_area() -> int:
	var a := 0
	for e in world.entities:
		if not (e.kind in ["source", "sink", "workbench"]):
			a += e.w * e.h
	return a

func floor_cost() -> int:
	var c := {}
	for e in world.entities:
		if e.kind == "instance":
			var v = get_version(e.module_id, e.version)
			if v != null:
				c = Grid.add_cost(c, v.card.cost)
		else:
			c = Grid.add_cost(c, Grid.entity_cost(e))
	var t := 0
	for k in c:
		t += c[k]
	return t

func _tick_records() -> void:
	if order_idx < B.ORDERS.size():
		return
	var rate := flow_rate("sondmodul")
	if rate > records.best_rate:
		records.best_rate = rate
		log_event("record", {"kind": "best_rate", "value": rate})
	if rate >= 6:
		var area := floor_area()
		var cost := floor_cost()
		if records.min_area == null or area < records.min_area:
			records.min_area = area
			log_event("record", {"kind": "min_area", "value": area})
		if records.min_cost == null or cost < records.min_cost:
			records.min_cost = cost
			log_event("record", {"kind": "min_cost", "value": cost})

# ---------- betalning och våg ----------

func can_pay(c: Dictionary) -> bool:
	for it in c:
		if c[it] > 0 and store.get(it, 0) < c[it]:
			return false
	return true

func pay(c: Dictionary) -> void:
	for it in c:
		store[it] = store.get(it, 0) - c[it]

func refund(c: Dictionary) -> void:
	store = Grid.add_cost(store, c)

func footprint_fits(inst: Dictionary, version: int):
	var v = get_version(inst.module_id, version)
	if v == null:
		return null
	var b := Grid.box_size(v.frame)
	var sz := Grid.rotated_size(b.x, b.y, inst.rot)
	if not B.in_world(inst.x, inst.y, sz.x, sz.y):
		return null
	if not world.is_free(inst.x, inst.y, sz.x, sz.y, inst.id):
		return null
	return sz

func _tick_wave() -> void:
	var inst = null
	for e in world.entities:
		if e.kind == "instance" and e.pending != null:
			inst = e
			break
	if inst == null:
		return
	var target: int = inst.pending
	var sz = footprint_fits(inst, target)
	if sz == null:
		inst.pending = null
		inst.stale = true
		return
	var diff := Grid.cost_diff(get_version(inst.module_id, target).card.cost, get_version(inst.module_id, inst.version).card.cost)
	if not can_pay(diff):
		inst.flow.reason = "väntar på material"
		return
	pay(diff)
	inst.version = target
	inst.w = sz.x
	inst.h = sz.y
	inst.pending = null
	inst.stale = false
	inst.flash = 40
	inst.flow = Grid.empty_flow()
	world.touch()
	log_event("upgrade", {"module": inst.module_id, "version": target, "id": inst.id})

# ---------- tick ----------

func tick() -> void:
	tick_n += 1
	sync_locks()
	bench.grid.tick(self)
	world.tick(self) # borrar och band i världen matar bänken redan i bänkfasen
	if phase == "floor" and tick_n % 10 == 0:
		_tick_wave()
	_tick_mining()
	_tick_craft()
	if tick_n % 10 == 0:
		_tick_research()
	if tick_n % 20 == 0:
		_roll_buckets()
		_record_bench_hist()
		_tick_records()
	_tick_orders()

func _record_bench_hist() -> void:
	var counts := {}
	for e in bench.grid.entities:
		if e.kind == "source" and e.port_id != "":
			counts[e.port_id + "|" + e.item] = e.emitted
		if e.kind == "sink" and e.port_id != "":
			for it in e.counts:
				counts[e.port_id + "|" + it] = e.counts[it]
	bench_hist.append({"tick": tick_n, "counts": counts})
	if bench_hist.size() > 31:
		bench_hist.pop_front()

## Takt per port på bänken de senaste 30 sekunderna, per minut.
func bench_rates() -> Dictionary:
	if bench_hist.size() < 2:
		return {}
	var a: Dictionary = bench_hist[0]
	var b: Dictionary = bench_hist[-1]
	var mins := float(b.tick - a.tick) / B.TICKS_PER_MIN
	var r := {}
	for k in b.counts:
		r[k] = (b.counts[k] - a.counts.get(k, 0)) / mins
	return r

# ---------- bygga och riva ----------

func tool_unlocked(t: Dictionary) -> bool:
	match t.kind:
		"belt", "splitter", "bridge", "drill", "sorter":
			return has_unlock(t.kind)
		"machine":
			if t.mtype == "ugn": return has_unlock("ugn")
			if t.mtype == "smaltverk": return has_unlock("smaltverk")
			if t.mtype == "montering": return has_unlock("montering")
			return true
		"inport", "outport", "copy":
			return phase == "floor"
	return true

func _pays_on(view: String) -> bool:
	return view == "floor" or phase == "bench"

func grid_of(view: String) -> Grid:
	return bench.grid if view == "bench" else world

func in_bounds(view: String, x: int, y: int, w: int, h: int) -> bool:
	if view != "bench":
		return B.in_world(x, y, w, h)
	return x >= 0 and y >= 0 and x + w <= bench.frame.x and y + h <= bench.frame.y

static func tool_size(t: Dictionary, rot: int, s = null) -> Vector2i:
	match t.kind:
		"drill": return Vector2i(2, 2)
		"machine":
			var d: Dictionary = B.MACHINES[t.mtype]
			return Grid.rotated_size(d.w, d.h, rot)
		"copy":
			if s != null:
				var m = s.get_module(t.module_id)
				if m != null:
					var b := Grid.box_size(m.versions[-1].frame)
					return Grid.rotated_size(b.x, b.y, rot)
	return Vector2i(1, 1)

func tool_cost(t: Dictionary) -> Dictionary:
	match t.kind:
		"belt", "splitter", "sorter", "drill", "bridge": return B.LOGISTICS_COST[t.kind]
		"machine": return B.MACHINES[t.mtype].cost
		"copy":
			var m = get_module(t.module_id)
			if m != null and free_copies <= 0:
				return m.versions[-1].card.cost
	return {}

## null om bygget lyckas, annars ett felmeddelande.
func build(view: String, t: Dictionary, x: int, y: int, rot: int, check_reach := true):
	if not tool_unlocked(t):
		return "Inte upplåst ännu."
	if t.kind == "copy":
		return place_copy(t.module_id, x, y, rot, check_reach)
	var grid := grid_of(view)
	var e: Dictionary
	match t.kind:
		"belt": e = Grid.make_belt(x, y, rot)
		"bridge": e = Grid.make_bridge(x, y)
		"splitter": e = Grid.make_splitter(x, y, rot)
		"sorter": e = Grid.make_sorter(x, y, rot, t.get("filter", "metall"))
		"drill":
			if view != "floor":
				return "Borren ställs i världen, på malm."
			var counts := {}
			for dy in 2:
				for dx in 2:
					var it = ore_at(x + dx, y + dy)
					if it != null:
						counts[it] = counts.get(it, 0) + 1
			if counts.is_empty():
				return "Borren måste stå på malm."
			var best = null
			for it in counts:
				if best == null or counts[it] > counts[best]:
					best = it
			e = Grid.make_drill(x, y, rot, best)
		"machine":
			if view == "floor":
				return "Maskiner byggs inne i arbetsbänken (E). I världen finns borrar, band och containrar."
			var d: Dictionary = B.MACHINES[t.mtype]
			var recipe = t.get("recipe", null)
			if d.fixed != "":
				recipe = d.fixed
			elif recipe != null and not has_unlock("recipe:" + recipe):
				recipe = null
			e = Grid.make_machine(t.mtype, x, y, rot, recipe)
		_:
			return "Okänt verktyg."
	if not in_bounds(view, e.x, e.y, e.w, e.h):
		return "Utanför ramen." if view == "bench" else "Utanför världen."
	# bandbron läggs ovanpå ett befintligt band: bandet ersätts och varan följer med
	var under = grid.at(x, y) if t.kind == "bridge" else null
	if under != null and under.kind != "belt":
		return "Bandbron läggs på ett band eller en tom ruta."
	if under == null and not grid.is_free(e.x, e.y, e.w, e.h):
		return "Upptaget."
	if view == "floor":
		if check_reach and not in_reach(e.x, e.y, e.w, e.h):
			return "För långt bort – gå närmare."
		if SOLID.has(e.kind) and covers_player(e.x, e.y, e.w, e.h):
			return "Gubben står i vägen."
	var cost := Grid.entity_cost(e)
	if _pays_on(view):
		if not can_pay(cost):
			return "Ryggsäcken räcker inte (%s)." % B.cost_label(cost)
		pay(cost)
	if under != null:
		if _pays_on(view):
			refund(Grid.entity_cost(under))
		if under.item != null:
			e.lanes[int(under.rot) % 2] = {"item": under.item, "dir": under.rot, "prog": under.prog}
		grid.remove(under.id)
	grid.add(e)
	log_event("build", {"view": view, "kind": e.kind, "mtype": e.get("mtype", "")})
	return null

func set_rot(view: String, x: int, y: int, rot: int) -> void:
	var grid := grid_of(view)
	var e = grid.at(x, y)
	if e != null and e.kind in ["belt", "splitter", "sorter"] and e.rot != rot:
		e.rot = rot
		grid.touch()

func remove_at(view: String, x: int, y: int, check_reach := true):
	var grid := grid_of(view)
	var e = grid.at(x, y)
	if e == null:
		return null
	if view == "floor" and check_reach and not in_reach(e.x, e.y, e.w, e.h):
		return "För långt bort – gå närmare."
	if e.kind == "workbench":
		return "Arbetsbänken står kvar."
	if e.kind == "source" or e.kind == "sink":
		if view == "bench" and e.get("port_id", "") != "" and phase == "floor":
			return remove_port(e.port_id)
		return "Den går inte att riva."
	if e.kind == "instance":
		var v = get_version(e.module_id, e.version)
		refund(v.card.cost if v != null else {})
		grid.remove(e.id)
		log_event("copy_removed", {"module": e.module_id, "version": e.version})
		return null
	if _pays_on(view):
		refund(Grid.entity_cost(e))
	grid.remove(e.id)
	log_event("remove", {"view": view, "kind": e.kind})
	return null

func set_recipe(id: int, recipe: String) -> void:
	var e = bench.grid.find_id(id)
	if e == null or e.kind != "machine" or B.MACHINES[e.mtype].fixed != "":
		return
	if not has_unlock("recipe:" + recipe):
		return
	e.recipe = recipe; e.inbuf = {}; e.prog = -1; e.out = 0
	log_event("recipe", {"recipe": recipe})

func set_sorter_filter(view: String, id: int, item: String) -> void:
	var e = grid_of(view).find_id(id)
	if e != null and e.kind == "sorter":
		e.filter = item

# ---------- ram och portar (ritbordet) ----------

func port_at_cell(x: int, y: int):
	var w: int = bench.frame.x
	var h: int = bench.frame.y
	if x == -1 and y >= 0 and y < h: return {"edge": 3, "offset": y}
	if x == w and y >= 0 and y < h: return {"edge": 1, "offset": y}
	if y == -1 and x >= 0 and x < w: return {"edge": 0, "offset": x}
	if y == h and x >= 0 and x < w: return {"edge": 2, "offset": x}
	return null

func place_port(x: int, y: int, dir: String, item):
	if phase != "floor":
		return "Portar kan flyttas först när golvet är öppet."
	var a = port_at_cell(x, y)
	if a == null:
		return "Portar placeras på ramens kant, utanför rutnätet."
	bench.ports = bench.ports.filter(func(p): return not (p.edge == a.edge and p.offset == a.offset))
	bench.ports.append({"edge": a.edge, "offset": a.offset, "dir": dir, "item": item if dir == "in" else null})
	sync_bench_ports()
	log_event("port", {"act": "place", "dir": dir, "item": item})
	return null

func remove_port(id: String):
	bench.ports = bench.ports.filter(func(p): return Grid.port_id(p) != id)
	sync_bench_ports()
	log_event("port", {"act": "remove"})
	return null

func set_frame(w: int, h: int):
	if phase != "floor":
		return "Ramen kan ändras först när golvet är öppet."
	w = clampi(w, 2, max_frame().x)
	h = clampi(h, 2, max_frame().y)
	for e in bench.grid.entities:
		if e.kind == "source" or e.kind == "sink":
			continue
		if e.x + e.w > w or e.y + e.h > h:
			return "Något står utanför den nya ramen. Flytta det först."
	bench.frame = Vector2i(w, h)
	var fr: Vector2i = bench.frame
	bench.ports = bench.ports.filter(func(p): return p.offset < Grid.edge_length(p.edge, fr))
	sync_bench_ports()
	log_event("frame", {"w": w, "h": h})
	return null

# ---------- försegling ----------

static func _rate_by_item(v: Dictionary, side: String) -> Dictionary:
	var r := {}
	for f in v.card[side]:
		r[f.item] = r.get(f.item, 0.0) + f.rate
	return r

func _prepare_version() -> Dictionary:
	var b := bench
	if Grid.port_collisions(b.ports).size() > 0:
		return {"error": "Två portar hamnar på samma ruta på lådan. Flytta isär dem (minst två rutor)."}
	sync_locks()
	var m := Grid.measure(b.frame, b.grid.entities, b.ports)
	if m.card.outputs.is_empty():
		return {"error": "Modulen producerar ingenting i provkörningen. Den behöver en utport som får varor."}
	var unused: Array = m.unused
	var ports: Array = b.ports.filter(func(p): return not (Grid.port_id(p) in unused)).duplicate(true)
	return {"v": {"frame": b.frame, "entities": Grid.clean_copy(b.grid.entities), "ports": ports, "card": m.card}, "removed": unused}

static func _same_port(a: Dictionary, b: Dictionary) -> bool:
	return a.cx == b.cx and a.cy == b.cy and a.outward == b.outward and a.dir == b.dir

## Försegla bänken. Returnerar {error} eller {module_id} eller {preview} (omförsegling av en befintlig modul).
func seal(name := "") -> Dictionary:
	if phase == "bench" and not has_unlock("floor"):
		return {"error": "Leverera 20 motorer först."}
	var p := _prepare_version()
	if p.has("error"):
		return p
	var v: Dictionary = p.v
	var b := bench
	if b.editing != null:
		var d = get_module(b.editing)
		var prev: Dictionary = d.versions[-1]
		var before := _rate_by_item(prev, "outputs")
		var after := _rate_by_item(v, "outputs")
		var items := {}
		for k in before: items[k] = true
		for k in after: items[k] = true
		var newp := Grid.box_ports(v.frame, v.ports, 0)
		var oldp := Grid.box_ports(prev.frame, prev.ports, 0)
		var changes := []
		for q in oldp:
			if not newp.any(func(n): return _same_port(n, q)):
				changes.append(q.id)
		var new_count := 0
		for n in newp:
			if not oldp.any(func(q): return _same_port(n, q)):
				new_count += 1
		var copies := world.entities.filter(func(e): return e.kind == "instance" and e.module_id == d.id)
		# vilka kopior får inte plats om lådan växer?
		d.versions.append(v)
		var blocked := 0
		for c in copies:
			if footprint_fits(c, d.versions.size()) == null:
				blocked += 1
		d.versions.pop_back()
		var rates := []
		for it in items:
			rates.append({"item": it, "before": before.get(it, 0.0), "after": after.get(it, 0.0)})
		return {"preview": {"module_id": d.id, "next": v, "prev": prev, "copies": copies.size(),
			"cost_per_copy": Grid.cost_diff(v.card.cost, prev.card.cost), "rates": rates,
			"port_changes": changes, "new_ports": new_count, "blocked": blocked, "removed": p.removed}}
	var id := "m%d" % next_module_id
	next_module_id += 1
	var dd := {"id": id, "name": name if name != "" else default_name(v), "versions": [v]}
	library.append(dd)
	var first := phase == "bench"
	log_event("seal", {"module": id, "first": first})
	if first:
		phase = "floor"
		free_copies = 1
		say("Det du byggt var hela tiden en maskin. Ställ ut containern i världen och mata den med band från borrarna. Bänken är nu ditt ritbord (Tab).")
		var o = current_order()
		if o != null:
			say(o.flavor)
		_clear_bench()
		b.frame = Vector2i(B.BENCH_W, B.BENCH_H)
		b.ports = B.DEFAULT_PORTS.duplicate(true)
		b.editing = null
		b.name = ""
		sync_bench_ports()
	else:
		b.editing = id
		b.name = dd.name
	return {"module_id": id, "removed": p.removed}

static func default_name(v: Dictionary) -> String:
	var names := {"plat": "Plåtlinje", "trad": "Trådlinje", "wafer": "Waferlinje", "motor": "Motorlinje", "ram": "Ramlinje",
		"kretskort": "Kretskortslinje", "sensor": "Sensorlinje", "servo": "Servolinje", "sondmodul": "Sondlinje"}
	if v.card.outputs.size() > 0:
		return names.get(v.card.outputs[0].item, "Modul")
	return "Modul"

func apply_reseal(pv: Dictionary, choice: String) -> String:
	var d = get_module(pv.module_id)
	if choice == "fork":
		var id := "m%d" % next_module_id
		next_module_id += 1
		library.append({"id": id, "name": d.name + " B", "versions": [pv.next]})
		bench.editing = id
		bench.name = d.name + " B"
		log_event("reseal", {"module": d.id, "choice": choice, "new_module": id, "copies": pv.copies})
		return id
	d.versions.append(pv.next)
	var n: int = d.versions.size()
	for e in world.entities:
		if e.kind != "instance" or e.module_id != d.id:
			continue
		if footprint_fits(e, n) != null:
			e.pending = n; e.stale = false
		else:
			e.stale = true; e.pending = null
	log_event("reseal", {"module": d.id, "choice": choice, "version": n, "copies": pv.copies, "blocked": pv.blocked})
	return d.id

func retry_upgrade(inst_id: int) -> void:
	var e = world.find_id(inst_id)
	if e == null or e.kind != "instance":
		return
	var d = get_module(e.module_id)
	if e.version < d.versions.size():
		e.pending = d.versions.size()
		e.stale = false

# ---------- kopior ----------

func place_copy(module_id: String, x: int, y: int, rot: int, check_reach := true):
	var d = get_module(module_id)
	if d == null:
		return "Okänd modul."
	var n: int = d.versions.size()
	var v: Dictionary = d.versions[n - 1]
	var e := Grid.make_instance(module_id, n, x, y, rot, v.frame)
	if not in_bounds("floor", e.x, e.y, e.w, e.h):
		return "Utanför världen."
	if not world.is_free(e.x, e.y, e.w, e.h):
		return "Upptaget."
	if check_reach and not in_reach(e.x, e.y, e.w, e.h):
		return "För långt bort – gå närmare."
	if covers_player(e.x, e.y, e.w, e.h):
		return "Gubben står i vägen."
	var free := free_copies > 0
	if not free:
		if not can_pay(v.card.cost):
			return "Ryggsäcken räcker inte (%s)." % B.cost_label(v.card.cost)
		pay(v.card.cost)
	else:
		free_copies -= 1
	world.add(e)
	log_event("copy_placed", {"module": module_id, "version": n, "free": free})
	return null

# ---------- ritbordet ----------

func _clear_bench() -> void:
	var g: Grid = bench.grid
	for e in g.entities.duplicate():
		if e.kind != "source" and e.kind != "sink":
			g.remove(e.id)

func new_design() -> void:
	_clear_bench()
	bench.frame = Vector2i(B.BENCH_W, B.BENCH_H)
	bench.ports = B.DEFAULT_PORTS.duplicate(true)
	bench.editing = null
	bench.name = ""
	sync_bench_ports()
	log_event("new_design")

func open_module(module_id: String) -> void:
	var d = get_module(module_id)
	if d == null:
		return
	var v: Dictionary = d.versions[-1]
	_clear_bench()
	bench.frame = v.frame
	bench.ports = v.ports.duplicate(true)
	for e in Grid.clean_copy(v.entities):
		e.erase("id")
		bench.grid.add(e)
	bench.editing = module_id
	bench.name = d.name
	sync_bench_ports()
	log_event("open_module", {"module": module_id, "version": d.versions.size()})

func rename_module(id: String, nm: String) -> void:
	var d = get_module(id)
	if d != null and nm.strip_edges() != "":
		d.name = nm.strip_edges()
		bench.name = d.name

func bench_has_content() -> bool:
	return bench.grid.entities.any(func(e): return e.kind != "source" and e.kind != "sink")

# ---------- sparning ----------

const FIELDS := ["tick_n", "play_ms", "phase", "store", "unlocks", "order_idx", "order_count", "flow_hold", "flow_buckets",
	"flow_cur", "side_idx", "side_count", "side_hold", "ore_used", "research_done", "research_active", "research_paid", "library", "next_module_id", "player", "mined_total", "free_copies", "records", "log", "last_action_ms", "messages"]

func to_text() -> String:
	var d := {"save_version": SAVE_VERSION}
	for f in FIELDS:
		d[f] = get(f)
	d.bench = {"frame": bench.frame, "grid": bench.grid.to_data(), "ports": bench.ports, "editing": bench.editing, "name": bench.name}
	d.world = world.to_data()
	return var_to_str(d)

static func from_text(txt: String):
	var d = str_to_var(txt)
	if typeof(d) != TYPE_DICTIONARY or d.get("save_version", 0) != SAVE_VERSION:
		return null
	var s := Game.new()
	for f in FIELDS:
		if d.has(f):
			s.set(f, d[f])
	s.bench = {"frame": d.bench.frame, "grid": Grid.from_data(d.bench.grid), "ports": d.bench.ports, "editing": d.bench.editing, "name": d.bench.name}
	s.world = Grid.from_data(d.world)
	s.ore = gen_ore()
	s.ore_cap = gen_ore_cap()
	s.mining = null
	return s

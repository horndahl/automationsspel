extends RefCounted
## Spelets tillstånd och regler (port av src/sim/game.ts). Fungerar som kontext (ctx) åt rutnäten.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Trial = preload("res://scripts/sim/prototype.gd")
const Field = preload("res://scripts/sim/fieldwork.gd")
const Ideas = preload("res://scripts/sim/apprentice_ideas.gd")
const Energy = preload("res://scripts/sim/energy.gd")
const Game = preload("res://scripts/sim/game.gd")
const RobotPath = preload("res://scripts/sim/robot_path.gd")
const Production = preload("res://scripts/sim/production.gd")
const Freight = preload("res://scripts/sim/freight.gd")
const Road = preload("res://scripts/sim/road.gd")
const PackVan = preload("res://scripts/sim/pack_van.gd")
const Distribution = preload("res://scripts/sim/distribution.gd")
const Moon = preload("res://scripts/sim/moon.gd")
const Industry = preload("res://scripts/sim/industry.gd")
const SealPlan = preload("res://scripts/sim/seal_plan.gd")
const Engineering = preload("res://scripts/sim/engineering.gd")
var flight: Moon
var first_landing := {}
# Speltid är lokal även i nätspel. Resultattavlan ligger utanför kontrollsumman.
var journey := {}
var industry := {}
var first_motor_docked := false
# Bara återkoppling till spelaren. Sparas med fabriken och påverkar inte simuleringen.
var first_steps := {"kretskort":false}

const SAVE_VERSION := 3
const SOLID := {"drill": true, "instance": true, "workbench": true, "sink": true, "power": true, "rela": true, "odling": true}
const ACTIONS := {"build": 1, "remove": 1, "load": 1, "seal": 1, "reseal": 1, "copy_placed": 1, "copy_removed": 1,
	"port": 1, "frame": 1, "recipe": 1, "open_module": 1, "new_design": 1, "insyn": 1}

var tick_n := 0
var production := Production.new()
var power_meter := preload("res://scripts/sim/power_meter.gd").new()
var play_ms := 0.0
var phase := "bench" # bench | floor
var store := {}
var unlocks := ["belt"]
var order_idx := 0
var order_count := 0
var flow_hold := 0
# En tidsstämpel per mottagen enhet, högst 100 totalt. Last, kö och takt
# kan då återskapas även om spelaren sparar mitt i en leverans.
var payload := {}
var flow_buckets := {}
var flow_cur := {}
var bench := {} # frame, grid, ports, editing, name, level (1 = container, 2 = hall)
var bench_hist := []
var engineering := {} # provutkast, pausad ritning och det senaste mätresultatet
const Exploration = preload("res://scripts/sim/exploration.gd")
var exploration := Exploration.new()
var world: Grid
var walk_map := RobotPath.new() # härledd ur marken och byggnaderna, ingår inte i sparningen
var library := [] # {id, name, versions: [{frame, entities, ports, card}]}
var next_module_id := 1
var player := B.PLAYER_START
var mining = null # {cell, prog, count, tree}: tree är sant när det är ett träd som huggs
var felled := {} # Vector2i -> tick när trädet fälldes. Det växer upp igen efter B.REGROW_TICKS.
var chop_hits := {} # Vector2i -> antal hugg i ett träd som inte har fallit än
# Bilens nummer är dess permanenta plats i listan. Ingen omnumrering vid byte.
var cars := [] # {x, y, dir, v, steer}. Riktning 0 är norrut.
var car_no := 1
var car:
	get:
		return null if cars.is_empty() else cars[car_no - 1]
	set(value):
		cars = [] if value == null else [value]
		car_no = 1
var in_car := false
var mined_total := 0
var side_idx := 0 # Bergslagets beställningar
var side_count := 0
var side_hold := 0
var ice_idx := 0 # Frostvikens beställningar
var ice_count := 0
var ice_hold := 0
var craft := {} # handförädling: recept -> antal kvar i kön
var craft_prog := 0
var ore := {}
var ore_cap := {} # ruta -> hur mycket malm rutan hade från början (räknas fram, sparas inte)
var ore_used := {} # ruta -> hur mycket som är taget
var robots := [] # lärlingar: {id, x, y, chore, step, prog, n, tc, state}
var chores := [] # sysslor: {id, name, steps: [{k, c, p, n, it}]}. Flera lärlingar kan dela en syssla.
var next_robot_id := 1
var couriers := []
var pack_vans := {} # spelare/garage → en personlig packbil
var pack_driver := PackVan.new()
var next_courier := 1
var carriers := [] # bärare: {id, x, y, route: [{k, p, c, items}], step, prog, state, carry}
var next_carrier_id := 1
var lines := [] # {id, route, rev, drops}. Bevaras även om sista bäraren skrotas.
var beds := {} # (ägare, bilnummer) -> {"inv": {vara: antal}, "box"?: true}
var garage = 0 # värden och ensamspelaren delar nyckel. Gästen behåller sitt namn vid återanslutning.
var cmd_from = null
var cmd_car_no := 0
var templates := [] # mallar: {id, name, w, h, parts: [{t, x, y, rot}]}. x och y räknas från mallens hörn.
var next_template_id := 1
var sites := [] # byggplatser från en stämpling: {id, t, x, y, rot, w, h, by}. by = lärlingen som har tagit den, 0 = ingen.
var next_site_id := 1
var site_rev := 0 # räknas upp när byggplatser ändras (även vid vridning), sparas inte
var next_chore_id := 1
var tree := 1 # forskningsträdets version; sparningar utan fältet är från före trädet
var research_done := []
var research_active := ""
var trials := {} # projekt -> provexemplar i världen och dess framsteg
var fieldwork := {"stage":"none"} # station, prover och undersökt fyndighet
var ideas := {} # projekt -> lärlingens nummer och om rabatten valts
var research_paid := {}
var workshop := {} # mottagna delar i garaget som ännu inte använts
var workshop_haul := false # lediga lärlingar får hämta delar till det aktiva projektet
var research_queue := [] # projekt som forskas i tur och ordning efter det som pågår
var free_copies := 0
var records := {"best_rate": 0.0, "min_area": null, "min_cost": null}
var net_mode := false # nätspel: allt som ändrar den delade världen går som kommandon (exec_cmd)
var me := 0 # mitt nummer i nätspelet. 0 när jag spelar ensam.
var outbox := [] # nätspel: kommandon som reglerna själva vill skicka (brytningen)
var crew := {} # namn -> {pos, cars, car_no, in_car}. Värden sparar gästernas fordon.
const STARTER_POWER := {"vind": 2, "pole": 5}
var power_kit := {}
var wind := Energy.new()
var lunar := false
var garage_net := -1 # endast det nät som faktiskt har en ledning till verkstaden
var power_nets := [] # lokala nät och vindlägen räknas fram, sparas inte
var _power_key := ""
var power_links := [] # [från, till, är_anslutning]: ledningar mellan noder och ner till förbrukare
var power_rev := 0
var log := []
var last_action_ms := 0.0
var messages := []
var events := [] # för grafik och ljud: {"kind": ...}

# ---------- uppstart ----------

static func new_game() -> Game:
	var s := Game.new()
	s.bench = {"frame": Vector2i(B.BENCH_W, B.BENCH_H), "grid": Grid.new(), "ports": B.DEFAULT_PORTS.duplicate(true), "editing": null, "name": "", "level": 1}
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
	s.exploration.update(s)
	s.say(B.t(B.ORDERS[0].flavor))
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

## Fynd och forskning är skilda saker. En borr får hitta kol, men själva
## forskningsgrenen öppnas fortfarande först när spelaren tar kol i ryggsäcken.
var discoveries := {}
const STATIONS := {"laddat": "laddare", "aluminium": "raffinaderi", "drivcell": "tappverk"}
var _item_catalog := {}
var _item_stamp := -1

func remember_stock() -> void:
	for inv in [store, stock_totals()]:
		for it in inv:
			if int(inv[it]) > 0 and it in B.ITEMS:
				discoveries[it] = true

func recipe_known(rid: String) -> bool:
	if rid in B.HAND_RECIPES:
		return hand_unlocked(rid)
	if rid == "manlandare":
		return has_unlock("slutmontering")
	return has_unlock("recipe:" + rid)

## Följ bara kedjan bakåt. Ett känt recept visar sina insatsvaror även om
## delsteget ännu är låst. Att hitta en råvara avslöjar aldrig alla slutprodukter.
func _catalog_chain(item: String) -> void:
	if _item_catalog.get(item, false):
		return
	_item_catalog[item] = true
	if STATIONS.has(item):
		for it in B.FLUID_PARTS[STATIONS[item]].solid:
			_catalog_chain(it)
	elif B.RECIPES.has(item):
		for it in B.RECIPES[item].inputs:
			_catalog_chain(it)

func item_stamp() -> int:
	# Både upptäckter och upplåsningar växer bara inom en spelomgång.
	var revision := unlocks.size() + discoveries.size() + research_done.size()
	return (revision * (B.ORDERS.size() + 1) + order_idx) * 2 + int(research_open())

## Visa bara forskningsmålet när spelaren faktiskt kan tillverka delarna.
func preparing_navigator() -> bool:
	var o = current_order()
	return (o != null and o.item == "manlandare" and recipe_known("laser") and recipe_known("sensor")
		and research_state("navigator") in ["open", "queued", "active"])

## Nyckel = synlig vara. Sant värde = visa även tillverkningskedjan.
func item_catalog() -> Dictionary:
	var stamp := item_stamp()
	if _item_stamp == stamp:
		return _item_catalog
	_item_stamp = stamp
	_item_catalog = {}
	for it in discoveries:
		_item_catalog[it] = false
	for it in ["kol", "kristall", "savskott"]:
		if has_unlock(it):
			_item_catalog[it] = false
	if has_unlock("frostviken"):
		_item_catalog["is"] = false
	# Ett projekt som går att påbörja måste gå att försörja, till exempel
	# det första litiumet till batteriforskningen. Visa bara själva råvaran.
	if research_open():
		for project in B.RESEARCH:
			for it in project.cost:
				if it in B.RAW and research_state(project.id) != "locked":
					_item_catalog[it] = false
	var order = current_order()
	if order != null and order.item in B.ITEMS:
		_item_catalog[order.item] = false
	if preparing_navigator():
		_item_catalog["navigator"] = false
	for rid in B.RECIPES:
		if recipe_known(rid):
			var recipe: Dictionary = B.RECIPES[rid]
			_catalog_chain(recipe.output)
			if recipe.has("name"):
				for it in recipe.inputs:
					_catalog_chain(it)
	for item in STATIONS:
		if tool_unlocked({"kind": "vatska", "vt": STATIONS[item]}):
			_catalog_chain(item)
	# Även maskiner med vätska som enda resultat behöver synliga råvaror.
	if has_unlock("vatska"):
		for vt in ["extraktor", "smaltare"]:
			for it in B.FLUID_PARTS[vt].solid:
				_catalog_chain(it)
	return _item_catalog

# ---------- ryggsäckens tak ----------

## Så mycket mer av varan som får plats i ryggsäcken.
func bag_room(item: String) -> int:
	return maxi(0, B.BAG_CAP - int(store.get(item, 0)))

func bag_full_text(item: String) -> String:
	return B.t("The backpack is full of %s (%d). Put it in a storage or use it.") % [B.item_name(item).to_lower(), B.BAG_CAP]

## Förrådet på arbetsbänken tar inte emot mer när ryggsäcken är full: då stannar bandet.
func bag_blocks(item: String) -> bool:
	return phase == "bench" and bag_room(item) < 1

## Lager inom räckhåll. Byggen och köp får betalas ur dem, efter ryggsäcken.
## Svaret minns till nästa tick eller steg: gränssnittet frågar efter det för varje vara på varje knapp.
var _near_key := []
var _near_list: Array = []
func near_depots() -> Array:
	var key := [tick_n, player, world.get_instance_id(), world.rev]
	if key == _near_key:
		return _near_list
	_near_key = key
	var out := []
	var far := reach()
	var dep := _catalog()
	var centers: PackedVector2Array = dep.centers
	for i in centers.size():
		if centers[i].distance_to(player) <= far:
			out.append(dep.depots[i])
	_near_list = out
	return out

## Det som finns att betala med: ryggsäcken, lager inom räckhåll och flaket om man sitter i lastbilen.
func have(item: String) -> int:
	var n: int = int(store.get(item, 0))
	for e in near_depots():
		n += Grid.stock_free(e, item)
	if in_car and has_truck():
		n += int(bed().inv.get(item, 0))
	return n

## Positivt tal anger en taktorder, -1 en efterfrågad enhet i en fast
## leverans och 0 att varan ska stanna före kajen. Landaren har förtur.
static func _order_limit(order, item: String, count: int) -> int:
	if order == null or order.item != item:
		return 0
	if order.kind == "flow":
		return order.amount
	return -1 if order.kind == "count" and count < order.amount else 0

func _dock_limit(item: String) -> int:
	if phase != "floor" or lunar:
		return 0
	if expedition_open() and not loaded() and B.EXPEDITION.has(item) and received(item) < payload_goal(item):
		return -1
	var limit := _order_limit(current_order(), item, order_count)
	if limit == 0:
		limit = _order_limit(current_side_order(), item, side_count)
	if limit == 0:
		limit = _order_limit(current_ice_order(), item, ice_count)
	return limit

## Visa även en taktorder som fått nog för den här minuten.
func dock_wants(item: String) -> bool:
	return _dock_limit(item) != 0 or (not industry.is_empty() and Industry.wants(self, item))

func is_dock(sink: Dictionary) -> bool:
	return not lunar and is_same(sink, world.at(B.DELIVERY.position.x, B.DELIVERY.position.y))

## Räkna med leveranser under den pågående sekunden. Ge plats för det
## som faller ur fönstret vid nästa avläsning så att klockan inte nollas.
func dock_blocks(sink: Dictionary, item: String) -> bool:
	if not is_dock(sink):
		return false
	var limit := _dock_limit(item)
	if limit == 0:
		return industry.is_empty() or not Industry.accepts(self, item)
	if limit < 0:
		return false
	var history: Array = flow_buckets.get(item, [])
	var leaves := int(history[0]) if history.size() >= 60 else 0
	return int(flow_rate(item)) - leaves + int(flow_cur.get(item, 0)) >= limit

func on_deliver(sink: Dictionary, item: String) -> void:
	if sink.role == "depot": # lagret har eget innehåll (Grid.offer) och räknas inte som levererat
		return
	if sink.role != "store":
		return
	# Förrådet på arbetsbänken lägger varan i ryggsäcken. Lastkajen lagrar inga varor åt spelaren.
	if sink.get("port_id", "") != "":
		store[item] = store.get(item, 0) + 1
		if phase == "bench" and bag_room(item) == 0:
			say(bag_full_text(item))
	else:
		production.shipped(item)
		# På en äldre karta kan sidokunder ha order kvar. Ge dem förtur
		# och för aldrig över samma vara eller takt till nästa kontrakt.
		if not industry.is_empty() and is_dock(sink) and _dock_limit(item) == 0 and Industry.accepts(self, item):
			Industry.deliver(self, item)
			return
		if item == "motor" and not first_motor_docked and phase == "floor" and order_idx == 3:
			first_motor_docked = true
			say(B.t("First motor at the dock! Keep them coming."))
		if phase == "floor" and order_idx == B.ORDERS.size() - 1 and B.EXPEDITION.has(item) and is_same(sink, world.at(B.DELIVERY.position.x, B.DELIVERY.position.y)):
			if not payload.has(item):
				payload[item] = []
			if payload[item].size() < payload_goal(item):
				payload[item].append(tick_n)
				return # reserverat för landaren. Först därefter kan Frostviken ta emot varan.
	var o = B.ORDERS[order_idx] if order_idx < B.ORDERS.size() else null
	if o != null and o.kind == "count" and o.item == item:
		order_count += 1
	var so = current_side_order()
	if so != null and so.kind == "count" and so.item == item:
		side_count += 1
	var io = current_ice_order()
	if io != null and io.kind == "count" and io.item == item:
		ice_count += 1
	if phase == "floor":
		flow_cur[item] = flow_cur.get(item, 0) + 1

func workbench_accept(_wb: Dictionary, x: int, y: int, item: String, dir: int) -> bool:
	if research_open():
		if workshop_missing(item) <= 0:
			return false
		workshop[item] = int(workshop.get(item, 0)) + 1
		return true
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

# ---------- landskapet: berg och sjöar ----------
# I de nya markerna finns berg och sjöar. Där går det inte att bygga, gå eller köra, så de är något att
# köra runt. Allt räknas fram ur rutans koordinater: ingenting sparas, och alla datorer får samma landskap.
# Den gamla världen och marken runt malmfälten är alltid fri.

const HILL_T := 0.615 # över det här värdet är det berg
const LAKE_T := 0.66
const CLEAR_OLD := 14.0 # så många rutor runt den gamla världen är alltid fria
const CLEAR_ORE := 5.0 # och så många runt varje malmfält

## Mjukt brus mellan 0 och 1: värden i ett glest rutnät, utjämnade emellan.
static func noise(x: float, y: float, scale: float, seed: int) -> float:
	var fx := x / scale
	var fy := y / scale
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := fx - x0
	var ty := fy - y0
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := lerpf(hash01(x0, y0, seed), hash01(x0 + 1, y0, seed), tx)
	var b := lerpf(hash01(x0, y0 + 1, seed), hash01(x0 + 1, y0 + 1, seed), tx)
	return lerpf(a, b, ty)

static var _ore_near := {} # grov ruta (32 × 32) -> fälten i närheten
static var _ore_near_ok := false

static func _ore_near_build() -> void:
	_ore_near = {}
	for p in B.ORE_PATCHES:
		if p.get("preserve", false):
			continue
		var m: float = p.r + CLEAR_ORE + 8.0
		for gy in range(floori((p.cy - m) / 32.0), floori((p.cy + m) / 32.0) + 1):
			for gx in range(floori((p.cx - m) / 32.0), floori((p.cx + m) / 32.0) + 1):
				var k := Vector2i(gx, gy)
				if not _ore_near.has(k):
					_ore_near[k] = []
				_ore_near[k].append(p)
	_ore_near_ok = true

## Hur fri marken måste vara här: 0 långt ute, 1 i den gamla världen och vid malmfälten, mjukt däremellan.
static func keep_clear(x: float, y: float) -> float:
	if not _ore_near_ok:
		_ore_near_build()
	var o := B.OLD_WORLD
	var dx := maxf(maxf(o.position.x - x, x - o.end.x), 0.0)
	var dy := maxf(maxf(o.position.y - y, y - o.end.y), 0.0)
	var c := 1.0 - clampf((sqrt(dx * dx + dy * dy) - CLEAR_OLD) / 10.0, 0.0, 1.0)
	var near = _ore_near.get(Vector2i(floori(x / 32.0), floori(y / 32.0)), null)
	if near != null:
		for p in near:
			var d: float = Vector2(x - p.cx, y - p.cy).length() - p.r - CLEAR_ORE
			c = maxf(c, 1.0 - clampf(d / 8.0, 0.0, 1.0))
	# världens kant är också fri, så att man alltid kan köra längs den
	var edge := minf(minf(x - B.WORLD_X0, B.WORLD_X1 - x), minf(y - B.WORLD_Y0, B.WORLD_Y1 - y))
	return maxf(c, 1.0 - clampf((edge - 3.0) / 6.0, 0.0, 1.0))

## Över 0 är det berg. Värdet växer inåt berget, och höjden följer det.
static func hill_field(x: float, y: float, clearance := -1.0) -> float:
	var k := keep_clear(x, y) if clearance < 0.0 else clearance
	if k >= 1.0:
		return -1.0
	return noise(x, y, 36.0, 101) * 0.7 + noise(x, y, 13.0, 102) * 0.3 - HILL_T - k * 0.5

## Över 0 är det vatten.
static func lake_field(x: float, y: float, clearance := -1.0) -> float:
	var k := keep_clear(x, y) if clearance < 0.0 else clearance
	if k >= 1.0:
		return -1.0
	return noise(x, y, 44.0, 103) * 0.8 + noise(x, y, 15.0, 104) * 0.2 - LAKE_T - k * 0.5

## Bergets höjd över marken där fältet är `f`: en brant kant och sedan en platå som stiger långsamt.
static func hill_height(f: float) -> float:
	if f <= 0.0:
		return 0.0
	var t := clampf(f / 0.045, 0.0, 1.0)
	return 3.2 * t * t * (3.0 - 2.0 * t) + f * 22.0

## En byte per ruta. Samma terräng för alla sparningar, framräknad med
## tools/bake_terrain.gd. Utanför kartan behöver landskapet fortfarande brus.
const TERRAIN_PATH := "res://scripts/sim/terrain.bin"
const GROUND := ["", "berg", "vatten"]
static var terrain := FileAccess.get_file_as_bytes(TERRAIN_PATH) if FileAccess.file_exists(TERRAIN_PATH) else PackedByteArray()

static func make_terrain() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(B.WORLD_W * B.WORLD_H)
	var i := 0
	for y in range(B.WORLD_Y0, B.WORLD_Y1):
		for x in range(B.WORLD_X0, B.WORLD_X1):
			data[i] = GROUND.find(_terrain_at(x, y))
			i += 1
	return data

static func terrain_at(x: int, y: int) -> String:
	if terrain.size() == B.WORLD_W * B.WORLD_H and B.in_world(x, y):
		return GROUND[terrain[(y - B.WORLD_Y0) * B.WORLD_W + (x - B.WORLD_X0)]]
	return _terrain_at(x, y)

static func _terrain_at(x: int, y: int) -> String:
	if B.OLD_WORLD.has_point(Vector2i(x, y)):
		return ""
	if hill_field(x + 0.5, y + 0.5) > 0.0:
		return "berg"
	if lake_field(x + 0.5, y + 0.5) > 0.0:
		return "vatten"
	return ""

## "" om marken under ytan är fri, annars varför det inte går att bygga där.
static func ground_error(x: int, y: int, w := 1, h := 1, on_moon := false) -> String:
	if not B.in_world(x, y, w, h):
		return B.t("Outside the world.")
	for dy in h:
		for dx in w:
			if not on_moon and B.garage_wall(x + dx, y + dy):
				return B.t("The garage wall is in the way. Use one of the two openings.")
			var t := terrain_at(x + dx, y + dy)
			if t == "berg":
				return B.t("You can't build on the mountain.")
			if t == "vatten":
				return B.t("You can't build in the water.")
	return ""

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
	discoveries[ore[c]] = true
	ore_used[c] = int(ore_used.get(c, 0)) + 1
	if ore_left(c.x, c.y) <= 0:
		if industry.get("active", -1) >= 0:
			Industry.renew_if_empty(self, ore[c])
			if ore_left(c.x, c.y) > 0:
				return
		events.append({"kind": "ore_out", "cell": c})
		var e = world.at(c.x, c.y)
		if e != null and e.kind == "drill" and drill_ore_left(e) == 0:
			_empty_drill(e)

func drill_ore_left(e: Dictionary) -> int:
	var total := 0
	for dy in int(e.h):
		for dx in int(e.w):
			var c := Vector2i(e.x + dx, e.y + dy)
			if ore.get(c) == e.item:
				total += ore_left(c.x, c.y)
	return total

func _empty_drill(e: Dictionary) -> void:
	if e.get("empty", false):
		return
	e["empty"] = true
	e["depleted_at"] = tick_n
	world.power_rev += 1
	_trouble_key.clear()
	events.append({"kind": "drill_empty", "id": e.id, "item": e.item})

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
				production.made(e.item)
				if e.has("prototype"):
					Trial.record(self, e)
				return true
	_empty_drill(e)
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

## Klart är det som är forskat, och det som redan är upplåst på annat sätt (äldre sparningar, demolägen).
func research_is_done(id: String) -> bool:
	if id in research_done:
		return true
	var r = B.research_def(id)
	if r == null:
		return false
	var u: Array = r.get("unlocks", [])
	return not u.is_empty() and u.all(func(x): return x in unlocks)

func research_condition(r: Dictionary) -> bool:
	return not r.has("when") or has_unlock(r.when) or (r.id == "aluminium" and fieldwork.stage == "legacy")

func research_state(id: String) -> String:
	if trials.has(id):
		return "trial"
	if research_is_done(id):
		return "done"
	if research_active == id:
		return "active"
	if id in research_queue:
		return "queued"
	var r = B.research_def(id)
	if r == null:
		return "locked"
	if r.has("needs") and not research_is_done(r.needs):
		return "locked"
	if not research_condition(r):
		return "locked"
	return "open"

## Varför projektet är låst, eller "" om det inte är det.
func research_block(id: String) -> String:
	var r = B.research_def(id)
	if r == null or research_state(id) != "locked":
		return ""
	if r.has("needs") and not research_is_done(r.needs):
		return B.t("Research %s first.") % B.t(B.research_def(r.needs).name)
	return B.t(r.get("when_text", "Not unlocked yet."))

func start_research(id: String) -> String:
	if not research_open():
		return B.t("Research opens when you have sealed your first container.")
	var st := research_state(id)
	if st == "done" or st == "trial":
		return ""
	if st == "locked":
		return research_block(id)
	if st == "queued" and not _research_ready(id):
		return B.t("Research %s first.") % B.t(B.research_def(B.research_def(id).needs).name)
	if research_active != id:
		research_queue.erase(id)
		if research_active != "":
			# Redan använda delar kan återbrukas, men stannar i garaget.
			var prev := research_active
			workshop = Grid.add_cost(workshop, research_paid)
			research_queue.push_front(prev)
		research_active = id
		research_paid = {}
		log_event("research_start", {"id": id})
	return ""

## Sant när projektet går att börja på just nu (det ovanför är klart och villkoret uppfyllt).
func _research_ready(id: String) -> bool:
	var r = B.research_def(id)
	if r == null or research_is_done(id) or trials.has(id):
		return false
	if r.has("needs") and not research_is_done(r.needs):
		return false
	return research_condition(r)

## Ställer ett projekt sist i kön. Pågår inget börjar det direkt. Det som ligger ovanför i trädet
## måste vara klart, pågå eller stå tidigare i kön.
func queue_research(id: String) -> String:
	if not research_open():
		return B.t("Research opens when you have sealed your first container.")
	var r = B.research_def(id)
	if r == null:
		return B.t("That project doesn't exist.")
	if research_is_done(id) or trials.has(id) or research_active == id or id in research_queue:
		return ""
	if not research_condition(r):
		return B.t(r.get("when_text", "Not unlocked yet."))
	if r.has("needs") and not research_is_done(r.needs) and research_active != r.needs and not trials.has(r.needs) and not (r.needs in research_queue):
		return B.t("Research %s first, or put it in the queue.") % B.t(B.research_def(r.needs).name)
	if research_active == "" and _research_ready(id):
		return start_research(id)
	research_queue.append(id)
	return ""

## Tar ett projekt ur kön, och det i kön som bygger på det.
func unqueue_research(id: String) -> void:
	if not (id in research_queue):
		return
	research_queue.erase(id)
	_research_prune()

## Rensar kön från det som inte längre kan bli av: det som bygger på något som varken är klart, pågår eller står före i kön.
func _research_prune() -> void:
	var keep := []
	for q in research_queue:
		var r = B.research_def(q)
		if r == null or research_is_done(q):
			continue
		if r.has("needs") and not research_is_done(r.needs) and research_active != r.needs and not trials.has(r.needs) and not (r.needs in keep):
			continue
		keep.append(q)
	research_queue = keep

## Börjar på det första i kön som går att börja på.
func _research_next() -> void:
	if research_active != "":
		return
	_research_prune()
	for q in research_queue:
		if _research_ready(q):
			research_queue.erase(q)
			research_active = q
			research_paid = {}
			log_event("research_start", {"id": q})
			return

func stop_research() -> void:
	workshop = Grid.add_cost(workshop, research_paid)
	research_active = ""
	research_paid = {}
	_research_next()

func field_action(op: String) -> String:
	return Field.perform(self, op)

func apply_idea(id: String) -> String:
	return Ideas.apply(self, id)

func research_cost(id: String) -> Dictionary:
	if id == "aluminium" and fieldwork.stage == "legacy":
		return Field.OLD_COST
	if ideas.has(id) and ideas[id].used:
		return Ideas.price(id)
	var r = B.research_def(id)
	return r.cost if r != null else {}

## Leveranser begränsas till projektet som är igång. En ny beställning
## räknar även av de delar som redan finns på hyllan efter ett avbrott.
func _workshop_left(it: String) -> int:
	var cost := research_cost(research_active)
	return maxi(0, int(cost.get(it, 0)) - int(research_paid.get(it, 0)))

func workshop_missing(it: String) -> int:
	return maxi(0, _workshop_left(it) - int(workshop.get(it, 0)))

func workshop_gaps() -> Dictionary:
	var gaps := {}
	for it in research_cost(research_active):
		var n := workshop_missing(it)
		if n > 0:
			gaps[it] = n
	return gaps

func workshop_delivery_hint() -> String:
	var gaps := workshop_gaps()
	if gaps.is_empty():
		return B.t("All parts delivered")
	return B.t("Missing from backpack · %s") % B.cost_label(gaps)

func workshop_spare(it: String) -> int:
	return maxi(0, int(workshop.get(it, 0)) - _workshop_left(it))

func workshop_hand() -> int:
	var n := 0
	for it in research_cost(research_active):
		n += mini(workshop_missing(it), int(store.get(it, 0)))
	return n

func deliver_research(id: String) -> String:
	if not research_open() or id.is_empty() or id != research_active:
		return B.t("Select the current project first.")
	if not near_workbench():
		return B.t("Walk up to the invention workshop in the garage.")
	if workshop_hand() <= 0:
		return workshop_delivery_hint()
	for it in research_cost(id):
		var n := mini(workshop_missing(it), int(store.get(it, 0)))
		if n > 0:
			store[it] -= n
			workshop[it] = int(workshop.get(it, 0)) + n
	return ""

func collect_research() -> String:
	if not research_open() or not near_workbench():
		return B.t("Walk up to the invention workshop in the garage.")
	for it in workshop.keys():
		var n := mini(workshop_spare(it), bag_room(it))
		if n > 0:
			store[it] = int(store.get(it, 0)) + n
			_workshop_take(it, n)
	return ""

func set_workshop_haul(enabled: bool) -> void:
	if research_open():
		workshop_haul = enabled

func workshop_needs_parts() -> bool:
	for it in research_cost(research_active):
		if workshop_missing(it) > 0:
			return true
	return false

func research_waiting() -> bool:
	var cost := research_cost(research_active)
	if cost.is_empty():
		return false
	var pending := false
	for it in cost:
		if _workshop_left(it) > 0:
			if int(workshop.get(it, 0)) > 0:
				return false
			pending = true
	return pending

## Planeringssaldo för order och rådgivare. Endast verkstadens egna delar kan bearbetas.
func research_stock(it: String, project := "") -> int:
	var n: int = int(store.get(it, 0)) + int(workshop.get(it, 0))
	if project != "" and project == research_active:
		n += int(research_paid.get(it, 0))
	for e in depots():
		n += Grid.stock_free(e, it)
	return n

func _workshop_take(it: String, n: int) -> int:
	var k := mini(n, int(workshop.get(it, 0)))
	if k > 0:
		workshop[it] -= k
		if workshop[it] == 0:
			workshop.erase(it)
	return k

func research_progress() -> float:
	var cost := research_cost(research_active)
	if cost.is_empty():
		return 0.0
	var need := 0
	var paid := 0
	for it in cost:
		need += int(cost[it])
		paid += int(research_paid.get(it, 0))
	return float(paid) / maxf(1.0, need)

func _tick_research() -> void:
	var cost := research_cost(research_active)
	if cost.is_empty():
		return
	var done := true
	for it in cost:
		var left: int = int(cost[it]) - int(research_paid.get(it, 0))
		if left <= 0:
			continue
		var n: int = _workshop_take(it, mini(left, 2))
		if n > 0:
			research_paid[it] = int(research_paid.get(it, 0)) + n
		if left - n > 0:
			done = false
	if done:
		var id := research_active
		research_active = ""
		research_paid = {}
		if Trial.TOOLS.has(id) and not (id == "aluminium" and fieldwork.stage == "legacy"):
			Trial.issue(self, id)
			_research_next() # andra grenar får arbeta medan provet pågår
		else:
			finish_research(id)

func finish_research(id: String) -> void:
	var r = B.research_def(id)
	if research_is_done(id):
		_research_next()
		return
	research_done.append(id)
	for u in r.get("unlocks", []):
		if not (u in unlocks):
			unlocks.append(u)
	if r.fx.has("free_copies"):
		free_copies += int(r.fx.free_copies)
	log_event("research_done", {"id": r.id})
	events.append({"kind": "research_done", "id": r.id})
	if id in ["lager", "lastbil"]:
		var left := warehouse_requirement()
		if left.is_empty():
			say(B.t("Warehouse unlocked! Storage and Freight vehicles are complete. Pick Warehouse in the Storage group or in Research (F)."))
		else:
			say(B.t("%s complete. Research %s to unlock the warehouse.") % [B.t(r.name), B.t(B.research_def(left).name)])
	else:
		say(B.t("Research done: %s. %s") % [B.t(r.name), B.t(r.text)])
	_research_next()

func send_test_plates(uid: int) -> String:
	return Trial.dispatch(self, uid)

## Ta loss provsatsen från en befintlig borr. En ny provborr flyttas genom rivning.
func detach_drill(uid: int) -> String:
	var e = Trial.unit(self, "borr1")
	if e == null or e.id != uid or e.get("trial_new", false):
		return B.t("Place the prototype first.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	Trial.release(self, e)
	return ""

func max_frame() -> Vector2i:
	if bench_level() >= 2:
		return Vector2i(B.HALL_W, B.HALL_H)
	return Vector2i(int(fx("frame_w", B.BENCH_W)), int(fx("frame_h", B.BENCH_H)))

## Nivån på det som ligger på ritbordet: 1 = container (maskiner), 2 = hall (containrar).
func bench_level() -> int:
	return int(bench.get("level", 1))

## Nivån på en förseglad modul.
func module_level(id: String) -> int:
	var m = get_module(id)
	return int(m.versions[-1].get("level", 1)) if m != null else 1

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

func _blocked(p: Vector2, r := B.PLAYER_R, moving := false) -> bool:
	if p.x - r < B.WORLD_X0 or p.y - r < B.WORLD_Y0 or p.x + r > B.WORLD_X1 or p.y + r > B.WORLD_Y1:
		return true
	for o in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r), Vector2.ZERO]:
		var cx := floori(p.x + o.x)
		var cy := floori(p.y + o.y)
		if not lunar and B.garage_wall(cx, cy):
			# En äldre sparning kan börja mitt i väggen. Tillåt att lämna rutan.
			if not moving or absf(player.x - cx - 0.5) >= 0.5 + r or absf(player.y - cy - 0.5) >= 0.5 + r:
				return true
		var e = world.at(cx, cy)
		if e != null and SOLID.has(e.kind):
			return true
		if terrain_at(cx, cy) != "":
			return true # berg och vatten
	return false

func move_player(dir: Vector2, dt: float) -> void:
	if dir == Vector2.ZERO or in_car:
		return
	var sp := float(fx("speed", B.PLAYER_SPEED))
	var r: float = B.PLAYER_R
	# Även vid ×4 och en lång bildruta måste vi testa hindren längs vägen.
	var steps := maxi(1, ceili(sp * dt / 0.45))
	var step := dir.normalized() * sp * dt / steps
	for i in steps:
		var start := player
		if step.x != 0.0 and not _blocked(Vector2(player.x + step.x, player.y), r, true):
			player.x += step.x
		if step.y != 0.0 and not _blocked(Vector2(player.x, player.y + step.y), r, true):
			player.y += step.y
		if player == start:
			break
	exploration.reveal(player)

# ---------- bilen ----------

static func cost_text(c: Dictionary) -> String:
	var parts := []
	for it in c:
		parts.append("%d %s" % [c[it], B.item_name(it).to_lower()])
	return ", ".join(parts)

## Bygger bilen och ställer den bredvid gubben. null om det gick.
func build_car():
	if in_car:
		return B.t("Get out of the car to build (G).")
	var spot = car_spot()
	if spot == null:
		return B.t(NO_CAR_SPOT)
	var r = buy_car()
	if r == null:
		place_car(spot)
	return r

const NO_CAR_SPOT := "There is no room for the car here. Go out onto open ground."

## En ledig plats för bilen bredvid gubben, eller null.
func car_spot(box := false):
	if box:
		for dy in [0.0, -1.25, 1.25]:
			for dx in [1.9, -1.9, 2.4, -2.4]:
				var at: Vector2 = player + Vector2(dx, dy)
				if _box_clear(at, 0.0, 0):
					return at
		return null
	for o in [Vector2(1.8, 0), Vector2(-1.8, 0), Vector2(0, -2.35), Vector2(0, 2.35),
			Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(1.8, 1.8), Vector2(-1.8, 1.8),
			Vector2(1.8, -1.8), Vector2(-1.8, -1.8)]:
		var p: Vector2 = player + o
		if not _blocked(p, B.CAR_R) and _clear_of_cars(p, 0, 2.9):
			return p
	return null

func _clear_of_cars(p: Vector2, skip: int, gap: float) -> bool:
	for i in cars.size():
		if i + 1 == skip:
			continue
		var other: Dictionary = cars[i]
		var at := Vector2(other.x, other.y)
		if p.distance_squared_to(at) < gap * gap:
			return false
		if p.distance_squared_to(at) >= 49.0:
			continue
		var b = vehicle_bed(i + 1)
		if is_box(b):
			if _box_distance(other, p) < gap + 0.22:
				return false
		elif b != null:
			var axle := at + Vector2(sin(other.dir), cos(other.dir)) * 3.35
			if p.distance_squared_to(axle) < gap * gap:
				return false
	return true

## Lastskåpet sitter fast på chassit. Testa hela den vridna rektangeln mot
## rutorna så att bakre hörnet inte kan svepa igenom hus och berg i en sväng.
func _box_clear(p: Vector2, angle: float, skip: int) -> bool:
	var axis := Vector2(sin(angle), cos(angle))
	var side := Vector2(axis.y, -axis.x)
	var extent := axis.abs() * B.BOX_HALF_LENGTH + side.abs() * B.BOX_HALF_WIDTH
	var low := p - extent
	var high := p + extent
	if low.x < B.WORLD_X0 or low.y < B.WORLD_Y0 or high.x > B.WORLD_X1 or high.y > B.WORLD_Y1:
		return false
	var tile := 0.5 * (absf(axis.x) + absf(axis.y))
	for y in range(floori(low.y), ceili(high.y)):
		for x in range(floori(low.x), ceili(high.x)):
			var cell := Vector2(x + 0.5, y + 0.5) - p
			if absf(cell.dot(axis)) >= B.BOX_HALF_LENGTH + tile or absf(cell.dot(side)) >= B.BOX_HALF_WIDTH + tile:
				continue
			var e = world.at(x, y)
			if (e != null and SOLID.has(e.kind)) or terrain_at(x, y) != "":
				return false
			if not lunar and B.garage_wall(x, y):
				# En lastbil parkerad före väggändringen ska kunna köras därifrån.
				if skip <= 0 or not in_car or car == null:
					return false
				var before := Vector2(sin(car.dir), cos(car.dir))
				var offset := Vector2(x + 0.5, y + 0.5) - player
				var reach := 0.5 * (absf(before.x) + absf(before.y))
				if absf(offset.dot(before)) >= B.BOX_HALF_LENGTH + reach or absf(offset.cross(before)) >= B.BOX_HALF_WIDTH + reach:
					return false
	if skip < 0:
		return true # på en linje är världens hinder gemensamma, spelarnas parkerade bilar lokala
	for offset in [-1.8, 0.0, 1.8]:
		if not _clear_of_cars(p + axis * offset, skip, 2.0):
			return false
	return true

static func _box_distance(c: Dictionary, p: Vector2) -> float:
	var rel := p - Vector2(c.x, c.y)
	var axis := Vector2(sin(c.dir), cos(c.dir))
	return (rel - axis * clampf(rel.dot(axis), -1.8, 1.8)).length()

## Nätspelare delar ryggsäck. Bilköpet är ett kommando och bilen placeras hos köparen (place_car).
func buy_car():
	if in_car:
		return B.t("Get out of the car to build (G).")
	if not has_unlock("bil"):
		return B.t("Research the Car first (F).")
	var payment := try_pay(B.CAR_COST)
	if payment != "":
		return payment
	log_event("car_built")
	return null

func place_car(p: Vector2) -> void:
	cars.append({"x": p.x, "y": p.y, "dir": 0.0})
	car_no = cars.size()
	events.append({"kind": "car_built"})

## Kör bilen. `throttle` är 1 (gas), -1 (back) eller 0. `steer` är 1 (vänster), -1 (höger) eller 0.
## Bilen svänger bara när den rullar, och åt andra hållet när den backar.
func drive_car(throttle: float, steer: float, dt: float) -> void:
	if not in_car or car == null:
		return
	if fieldwork.stage == "sampling" and Field.mounted(self, _current_bed_key()):
		car.v = 0.0
		return
	var v: float = car.get("v", 0.0)
	var st: float = move_toward(car.get("steer", 0.0), clampf(steer, -1.0, 1.0), dt * B.CAR_STEER_RATE)
	var box := is_box(bed())
	var top: float = B.BOX_SPEED if box else float(fx("car_speed", B.CAR_SPEED))
	var target: float = throttle * (top if throttle > 0.0 else B.CAR_REVERSE)
	var braking: bool = throttle == 0.0 or (v != 0.0 and signf(v) != signf(target))
	var accel := B.CAR_ACCEL * (0.62 if box else 1.0)
	v = move_toward(v, target, dt * (B.CAR_BRAKE if braking else accel))
	var wheelbase := B.BOX_WHEELBASE if box else B.CAR_WHEELBASE
	var omega := clampf(v / wheelbase * tan(st * B.CAR_STEER_MAX), -B.CAR_TURN_MAX, B.CAR_TURN_MAX)
	var start := player
	var initial_dir: float = car.dir
	if is_zero_approx(v):
		car.v = 0.0
		car.steer = st
		return
	# Prova hela rörelsen först. Dela långa bildsteg så att inget hinder
	# kan hoppas över. Vid sned kontakt fortsätter bilen längs den fria axeln.
	var steps := maxi(1, ceili(absf(v) * dt / 0.45))
	for i in steps:
		var dir := wrapf(car.dir + omega * dt / steps, -PI, PI)
		var step := Vector2(-sin(dir), -cos(dir)) * v * dt / steps
		if box and dir != car.dir:
			if _box_clear(player + step, dir, car_no):
				car.dir = dir
				player += step
				continue
			step = Vector2(-sin(car.dir), -cos(car.dir)) * v * dt / steps
		else:
			car.dir = dir
		if _drive_clear(player + step, box):
			player += step
			continue
		# En fast hastighetsgräns i stället för att bromsa till noll varje bildruta.
		v = clampf(v, -4.0, 4.0)
		step = step.limit_length(absf(v) * dt / steps)
		var slide := Vector2(step.x, 0)
		if absf(step.y) > absf(step.x):
			slide = Vector2(0, step.y)
		if not _drive_clear(player + slide, box):
			slide = step - slide
			if slide.length() < step.length() * 0.15 or not _drive_clear(player + slide, box):
				v = 0.0
				break
		player += slide
	car.x = player.x
	car.y = player.y
	car.v = v
	car.steer = st
	if player != start:
		exploration.reveal(player)
		_sweep_trees(start, initial_dir, box)

# Dela långa bildsteg så att även en stam mellan start och slut träffas.
# Kör på den faktiska förflyttningen efter kollisioner, aldrig på gaspådrag.
func _sweep_trees(start: Vector2, angle: float, box: bool) -> void:
	var travel := player - start
	var direction := travel.normalized()
	var flatbed := not box and has_truck()
	var axis_length := B.BOX_HALF_LENGTH if box else 1.24
	var width := B.BOX_HALF_WIDTH if box else B.CAR_R
	var steps := maxi(1, ceili((travel.length() + absf(angle_difference(angle, car.dir)) * (4.4 if flatbed else axis_length)) / 0.55))
	var axle: Vector2 = car.get("axle", Vector2.INF)
	for i in range(1, steps + 1):
		var f := float(i) / steps
		var p := start.lerp(player, f)
		var a := lerp_angle(angle, car.dir, f)
		var back := Vector2(sin(a), cos(a))
		_hit_trees(p, back, axis_length, width, direction)
		if flatbed:
			var hitch := p + back * B.HITCH
			var d := back if axle == Vector2.INF else Grid.trailer_dir(hitch, axle, back, B.TRAILER_MAX)
			axle = hitch + d * B.TRAILER_L
			_hit_trees(axle - d * 0.25, d, 1.15, 0.89, direction)

# Samma förskjutning som den synliga stammen. Under byggnader är träden dolda.
static func plant_position(x: int, y: int) -> Vector2:
	return plant_offset(x, y, hash01(x, y, 73), hash01(x, y, 74))

static func plant_offset(x: int, y: int, h1: float, h2: float) -> Vector2:
	return Vector2(x + 0.3 + h1 * 0.4, y + 0.3 + h2 * 0.4)

func _hit_trees(p: Vector2, axis: Vector2, half_len: float, width: float, direction: Vector2, automatic := false) -> void:
	var side := Vector2(axis.y, -axis.x)
	var extent := axis.abs() * half_len + side.abs() * width
	for y in range(floori(p.y - extent.y), ceili(p.y + extent.y)):
		for x in range(floori(p.x - extent.x), ceili(p.x + extent.x)):
			# Även i tät skog står alla träd i de första 21 procenten av urvalet.
			if hash01(x, y, 71) >= TREE_LIMIT:
				continue
			var delta := plant_position(x, y) - p
			if absf(delta.dot(axis)) > half_len or absf(delta.dot(side)) > width:
				continue
			var cell := Vector2i(x,y)
			if automatic:
				if world.at(x,y) == null:
					_fell_trunk(cell, direction, plant_position(x,y))
			elif not net_mode:
				run_over(cell, direction)
			elif not felled.has(cell) and world.at(x, y) == null and tree_at(x, y) != "":
				# Själva fällningen sker på samma steg för alla förare.
				if not outbox.any(func(c): return c.op == "run_over" and c.a[0] == cell):
					outbox.append({"op":"run_over", "a":[cell, direction]})

func run_over(cell: Vector2i, direction: Vector2) -> void:
	if not in_car or not direction.is_finite() or not B.in_world(cell.x, cell.y):
		return
	var trunk := plant_position(cell.x, cell.y)
	if (net_mode and player.distance_to(trunk) > 5.5) or world.at(cell.x, cell.y) != null:
		return
	_fell_trunk(cell, direction, trunk)

func _fell_trunk(cell: Vector2i, direction: Vector2, trunk: Vector2) -> void:
	var size := tree_at(cell.x, cell.y)
	if size.is_empty():
		return
	chop_hits.erase(cell)
	felled[cell] = tick_n
	events.append({"kind": "tree_fell", "cell": cell, "big": size == "big", "impact": true,
		"n": 0, "skott": 0, "from": trunk - direction})

func _drive_clear(p: Vector2, box := false) -> bool:
	if box:
		return _box_clear(p, car.dir, car_no)
	return not _blocked(p, B.CAR_R, true) and _clear_of_cars(p, car_no, 2.0)

const CAR_REACH := 2.6

func car_distance(no: int) -> float:
	var c: Dictionary = cars[no - 1]
	if is_box(vehicle_bed(no)):
		return _box_distance(c, player)
	return Vector2(c.x, c.y).distance_to(player)

# Vid lika avstånd har den valda bilen företräde. Växla aldrig när någon kör.
func select_nearest_car() -> void:
	if in_car or cars.size() < 2:
		return
	var best := car_distance(car_no)
	for i in cars.size():
		var d := car_distance(i + 1)
		if d <= CAR_REACH and d < best - 0.001:
			best = d
			car_no = i + 1

func near_car() -> bool:
	return car != null and car_distance(car_no) <= CAR_REACH

## Kliver i eller ur bilen. null om det gick.
func toggle_car(no := 0, camera_side := Vector2.ZERO):
	if car == null:
		return B.t("You have no car. Open Car at the top to build one.")
	if not in_car:
		if no > 0:
			if no > cars.size() or car_distance(no) > CAR_REACH:
				return B.t("Walk up to the car first.")
			car_no = no
		else:
			select_nearest_car()
		if not near_car():
			return B.t("Walk up to the car first.")
		if auto_truck(car_no) != null:
			return B.t("Park the truck on its line before getting in.")
		in_car = true
		mining = null
		player = Vector2(car.x, car.y)
		events.append({"kind": "car_enter"})
		return null
	var spot := car_exit_spot(camera_side)
	if spot == Vector2.INF:
		return B.t("There is no room to get out here.")
	leave_car(spot)
	return null

func car_exit_spot(camera_side: Vector2) -> Vector2:
	var left := Vector2(-cos(car.dir), sin(car.dir))
	var fwd := Vector2(-sin(car.dir), -cos(car.dir))
	var exits := [left * 1.3, -left * 1.3, -fwd * 2.0, fwd * 2.0]
	if is_box(bed()):
		# Kliv om möjligt ut där spelaren syns bredvid den höga hytten.
		if left.dot(camera_side) < 0.0:
			left = -left
		exits = [left * 1.65 + fwd * 1.8, -left * 1.65 + fwd * 1.8, left * 1.65, -left * 1.65, fwd * 3.4, -fwd * 3.4]
	for o in exits:
		if not _blocked(player + o) and _clear_of_cars(player + o, car_no, 1.05):
			return player + o
	return Vector2.INF

func leave_car(spot: Vector2) -> void:
	in_car = false
	car.v = 0.0
	car.steer = 0.0
	player = spot
	events.append({"kind": "car_exit"})

func in_reach(x: int, y: int, w := 1, h := 1) -> bool:
	return Vector2(x + w / 2.0, y + h / 2.0).distance_to(player) <= reach()

# ---------- fältreläer (fjärrstyrning plats för plats) ----------

func relays() -> Array:
	return _catalog().relays

func relay_online(e: Dictionary) -> bool:
	if not power_required():
		return true
	return int(e.get("net", -1)) >= 0 and float(e.get("pw", 0.0)) > 0.0

## Närmaste strömsatta fältrelä som täcker (x, y, w, h), eller null.
func relay_covering(x: int, y: int, w := 1, h := 1):
	var p := Vector2(x + w / 2.0, y + h / 2.0)
	var best = null
	var bd := 1e18
	for e in relays():
		if not relay_online(e):
			continue
		var d := p.distance_to(Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0))
		if d <= B.RELAY_RADIUS and d < bd:
			bd = d
			best = e
	return best

## Närmaste strömlösa fältrelä som täcker (x, y, w, h), eller null (för tydligt felbesked).
func relay_dark_covering(x: int, y: int, w := 1, h := 1):
	var p := Vector2(x + w / 2.0, y + h / 2.0)
	var best = null
	var bd := 1e18
	for e in relays():
		if relay_online(e):
			continue
		var d := p.distance_to(Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0))
		if d <= B.RELAY_RADIUS and d < bd:
			bd = d
			best = e
	return best

func in_relay(x: int, y: int, w := 1, h := 1) -> bool:
	return relay_covering(x, y, w, h) != null

func can_reach_site(x: int, y: int, w := 1, h := 1) -> bool:
	return in_relay(x, y, w, h) or in_reach(x, y, w, h)

## Tom sträng om rutan nås (för hand eller via fältrelä); annars tydligt besked om varför.
func reach_error(x: int, y: int, w := 1, h := 1, allow_relay := true) -> String:
	if (allow_relay and in_relay(x, y, w, h)) or in_reach(x, y, w, h):
		return ""
	if allow_relay:
		if relay_dark_covering(x, y, w, h) != null:
			return B.t("The field relay has no power – connect power to build remotely.")
		if has_unlock("rela"):
			return B.t("Too far away – outside field relay coverage.")
	return B.t("Too far away – go closer.")

## Antal lager och lärlingar inom ett fältreläs radie (för panelen och kartan).
func relay_stats(e: Dictionary) -> Dictionary:
	var cen := Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0)
	var dep_n := 0
	var rob_n := 0
	var idle_n := 0
	for d in depots():
		if cen.distance_to(Grid.storage_center(d)) <= B.RELAY_RADIUS:
			dep_n += 1
	for r in robots:
		if cen.distance_to(Vector2(r.x, r.y)) <= B.RELAY_RADIUS:
			rob_n += 1
			if r.chore == "":
				idle_n += 1
	return {"depots": dep_n, "robots": rob_n, "idle": idle_n}

## Lägger återbetalda varor vid fjärr-rivning i lagren inom reläets radie (rör aldrig ryggsäcken).
## Returnerar true om allt fick plats och lades in, annars false (inget ändrat).
func _deposit_to_relay(items: Dictionary, rel: Dictionary, from: Vector2, skip_id := -1) -> bool:
	var need := {}
	for it in B.ITEMS:
		var n: int = int(items.get(it, 0))
		if n > 0:
			need[it] = n
	if need.is_empty():
		return true
	var rcen := Vector2(rel.x + rel.w / 2.0, rel.y + rel.h / 2.0)
	var local := []
	for d in depots():
		if int(d.id) == skip_id:
			continue
		var dc := Grid.storage_center(d)
		if rcen.distance_to(dc) <= B.RELAY_RADIUS:
			local.append(d)
	if local.is_empty():
		return false
	local.sort_custom(func(a, b):
		var da := from.distance_squared_to(Grid.storage_center(a))
		var db := from.distance_squared_to(Grid.storage_center(b))
		return int(a.id) < int(b.id) if absf(da - db) < 0.001 else da < db)
	# provlägg i kopior först så att inget blir halvklart om det inte får plats
	var sim := []
	for d in local:
		sim.append({"inv": d.get("inv", {}).duplicate(), "slots": Grid.storage_slots(d)})
	for it in need:
		var left: int = int(need[it])
		for sd in sim:
			var room: int = Grid.inv_room(sd, it, sd.slots)
			var put: int = mini(left, room)
			if put > 0:
				Grid.inv_add(sd, it, put)
				left -= put
			if left <= 0:
				break
		if left > 0:
			return false
	for i in local.size():
		local[i]["inv"] = sim[i].inv
	return true

func covers_pack(x: int, y: int, w: int, h: int) -> bool:
	for owner in pack_vans:
		var v: Dictionary = pack_vans[owner]
		if Rect2i(x,y,w,h).grow(1).has_point(Vector2i(v.pos.floor())):
			return true
	return false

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
	if in_car:
		mining = null
		return B.t("Get out of the car to mine (G).")
	var is_tree: bool = ore_at(cell.x, cell.y) == null and tree_at(cell.x, cell.y) != ""
	if (ore_at(cell.x, cell.y) == null and not is_tree) or world.at(cell.x, cell.y) != null:
		mining = null
		return ""
	if not in_reach(cell.x, cell.y):
		mining = null
		return B.t("Too far away – go closer.")
	var got: String = "ved" if is_tree else str(ore_at(cell.x, cell.y))
	if bag_room(got) < 1:
		mining = null
		return bag_full_text(got)
	if mining == null or mining.cell != cell:
		mining = {"cell": cell, "prog": 0, "count": mining.count if mining != null else 0, "tree": is_tree}
	return ""

func _tick_mining() -> void:
	if mining == null:
		return
	var c: Vector2i = mining.cell
	var tree: bool = mining.get("tree", false)
	if (tree and tree_at(c.x, c.y) == "") or (not tree and ore_at(c.x, c.y) == null) or not in_reach(c.x, c.y):
		mining = null
		return
	var got: String = "ved" if tree else str(ore_at(c.x, c.y))
	if bag_room(got) < 1:
		mining = null
		say(bag_full_text(got))
		return
	mining.prog += 1
	if mining.prog >= mine_ticks():
		mining.prog = 0
		mining.count += 1
		var op := "chop" if tree else "mine"
		if net_mode:
			outbox.append({"op": op, "a": [c]}) # hackslaget räknas hos alla på samma steg
		elif tree:
			chop(c)
		else:
			mine(c)

# ---------- träd ----------
# Träden står inte i någon lista: vad som växer på en ruta räknas fram ur rutans koordinater, med samma
# regler som Scenery ritar efter. Det enda som sparas är vilka träd som är fällda och när.

const TREE_LIMIT := 0.21
const TREE_KINDS := ["tree", "birch", "tree_big", "birch_big"]
const SCENERY_CHUNK := 32 # samma som Scenery.CHUNK
const SCENERY_EDGE := 6 # samma som Scenery.EDGE

## Marken på rutan: "skog" (tät skog), "ang" (blomsteräng) eller "" (vanlig gräsmark).
## Den gamla världen är alltid vanlig gräsmark, och skogen tunnas ut mot dess kant.
static func biome(x: int, y: int) -> String:
	if B.OLD_WORLD.grow(10).has_point(Vector2i(x, y)):
		return ""
	var f := noise(x, y, 46.0, 91) * 0.75 + noise(x, y, 17.0, 92) * 0.25
	if f > 0.6:
		return "skog"
	if noise(x, y, 38.0, 93) > 0.66:
		return "ang"
	return ""

## Malm, garaget och vägen till lastkajen: där växer ingenting.
func bare(x: int, y: int, grow: int) -> bool:
	return ore.has(Vector2i(x, y)) or B.GARAGE.grow(grow).has_point(Vector2i(x, y)) or (x >= 50 - grow and y >= 14 - grow and y < 22 + grow)

## Det större som växer på rutan: "tree", "birch", "tree_big", "birch_big", "bush", "stump", "logs", "rock" eller "".
func plant_kind(x: int, y: int) -> String:
	if not B.in_world(x, y) or ore.has(Vector2i(x, y)) or bare(x, y, 1):
		return ""
	# Scenery räknar per bit om 32 × 32 rutor: bitar helt inne i den gamla världen har varken berg eller skog
	var kx := floori(float(x) / SCENERY_CHUNK) * SCENERY_CHUNK
	var ky := floori(float(y) / SCENERY_CHUNK) * SCENERY_CHUNK
	var x_lo := maxi(kx, B.WORLD_X0 - SCENERY_EDGE)
	var x_hi := mini(kx + SCENERY_CHUNK, B.WORLD_X1 + SCENERY_EDGE)
	var y_lo := maxi(ky, B.WORLD_Y0 - SCENERY_EDGE)
	var y_hi := mini(ky + SCENERY_CHUNK, B.WORLD_Y1 + SCENERY_EDGE)
	var old := B.OLD_WORLD.grow(10).encloses(Rect2i(x_lo, y_lo, x_hi - x_lo, y_hi - y_lo))
	var bio := ""
	if not old:
		var h0 := hill_field(x, y)
		var h1 := hill_field(x + 1, y)
		var l0 := -1.0 if h0 > 0.0 else lake_field(x, y)
		var l1 := -1.0 if h1 > 0.0 else lake_field(x + 1, y)
		if h0 > -0.012 or h1 > -0.012 or l0 > -0.004 or l1 > -0.004:
			return ""
		bio = biome((x >> 2) * 4 + 2, (y >> 2) * 4 + 2)
	if bare(x, y, 2):
		return ""
	var h := hash01(x, y, 71)
	if bio == "skog":
		if h < 0.14: return "tree_big"
		if h < TREE_LIMIT: return "birch_big"
		if h < 0.3: return "" # gläntor mellan träden
		if h < 0.38: return "bush"
		if h < 0.4: return "stump"
		if h < 0.415: return "logs"
		if h < 0.43: return "rock"
		return ""
	if h >= 0.108 and h <= 0.984:
		return ""
	if h > 0.984:
		return "rock"
	# tätare i dungar: ett långsamt brus avgör var det växer mycket
	var k := 1.0 + (2.6 if hash01(floori(x / 9.0), floori(y / 9.0), 72) > 0.7 else 0.0)
	if h < 0.012 * k: return "bush"
	if h < 0.019 * k: return "tree"
	if h < 0.025 * k: return "birch"
	if h < 0.028 * k: return "stump"
	if h < 0.030 * k: return "logs"
	return ""

## "small" eller "big" om det står ett träd på rutan som går att hugga, annars "".
func tree_at(x: int, y: int) -> String:
	if felled.has(Vector2i(x, y)):
		return ""
	var k := plant_kind(x, y)
	if not (k in TREE_KINDS):
		return ""
	return "big" if k.ends_with("_big") else "small"

## Ett yxhugg. När trädet har fått nog faller det och veden hamnar i ryggsäcken.
func chop(c: Vector2i):
	var size := tree_at(c.x, c.y)
	if size == "" or world.at(c.x, c.y) != null or not in_reach(c.x, c.y):
		return null
	if bag_room("ved") < 1:
		return bag_full_text("ved")
	last_action_ms = play_ms
	var n: int = int(chop_hits.get(c, 0)) + 1
	if n < int(B.CHOP_HITS[size]):
		chop_hits[c] = n
		events.append({"kind": "chopped", "cell": c})
		return null
	chop_hits.erase(c)
	felled[c] = tick_n
	var w: int = B.WOOD_YIELD[size]
	discoveries["ved"] = true
	store["ved"] = store.get("ved", 0) + w
	production.made("ved", w)
	# bland rötterna sitter ett skott
	var shoot := 1 if bag_room("savskott") > 0 else 0
	if shoot > 0:
		store["savskott"] = int(store.get("savskott", 0)) + shoot
		discoveries["savskott"] = true
		production.made("savskott", shoot)
	events.append({"kind": "tree_fell", "cell": c, "big": size == "big", "n": w, "skott": shoot, "from": player})
	return null

## Fällda träd växer upp igen efter ett dygn, om ingenting har byggts på rutan.
func _tick_regrow() -> void:
	var back := []
	for c in felled:
		if tick_n - int(felled[c]) >= B.REGROW_TICKS and world.at(c.x, c.y) == null:
			back.append(c)
	for c in back:
		felled.erase(c)
		events.append({"kind": "tree_grew", "cell": c})

## Ett färdigt hackslag: en malm ur rutan till ryggsäcken.
func mine(c: Vector2i):
	var it = ore_at(c.x, c.y)
	if it == null or world.at(c.x, c.y) != null or not in_reach(c.x, c.y):
		return null
	if bag_room(it) < 1:
		return bag_full_text(it)
	mined_total += 1
	_take_ore(c)
	production.made(it)
	store[it] = store.get(it, 0) + 1
	last_action_ms = play_ms
	events.append({"kind": "mined", "cell": c, "item": it})
	if mined_total % 10 == 1:
		log_event("mine", {"item": it, "total": mined_total})
	return null

## Handförädling: gör en vara av det som finns i ryggsäcken, långsamt (samma tid som en maskin).
## Räknas inte till beställningarna – den finns så att man aldrig fastnar utan material.
## Samma beräkning för knapparna i ryggsäcken och för själva beställningen.
func hand_supply(recipe: String) -> Dictionary:
	var r: Dictionary = B.RECIPES[recipe]
	var have := 999999
	var queued := int(craft.get(recipe, 0))
	var missing := {}
	for it in r.inputs:
		var count := int(store.get(it, 0))
		var per_batch := int(r.inputs[it])
		have = mini(have, count / per_batch)
		# Knapparna lägger till upp till fem eller max. Visa vad en till omgång kräver.
		var gap := (queued + 1) * per_batch - count
		if gap > 0:
			missing[it] = gap
	return {"batches": maxi(0, have - queued), "missing": missing}

func queue_craft(recipe: String, n := 5) -> String:
	if not HAND_RECIPES.has(recipe):
		return ""
	if not hand_unlocked(recipe):
		return B.t("Not unlocked yet.")
	var supply := hand_supply(recipe)
	var have: int = supply.batches
	if have < 1:
		var message := B.t("Missing from backpack · %s") % B.cost_label(supply.missing)
		if supply.missing.keys().any(func(it): return it in B.RAW):
			message += "." + B.t(" Mine ore first.")
		return message
	craft[recipe] = int(craft.get(recipe, 0)) + mini(n, have)
	return ""

## Töm kön för ett recept. Råvaran dras först när en omgång är klar, så inget går förlorat.
func clear_craft(recipe: String) -> String:
	if int(craft.get(recipe, 0)) <= 0:
		return ""
	for k in HAND_RECIPES:
		if int(craft.get(k, 0)) > 0:
			if k == recipe:
				craft_prog = 0 # det var den som pågick
			break
	craft.erase(recipe)
	return ""

const HAND_RECIPES := B.HAND_RECIPES

## Sant om varan går att förädla för hand nu: samma upplåsning som maskinen eller receptet kräver.
func hand_unlocked(recipe: String) -> bool:
	var need: String = B.HAND_NEEDS.get(recipe, "")
	return need == "" or has_unlock(need)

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
	for it in r.inputs:
		if int(store.get(it, 0)) < int(r.inputs[it]):
			craft.erase(rec)
			craft_prog = 0
			var missing := payment_missing(r.inputs, true)
			say(B.t("Cannot craft %s · missing from backpack · %s") % [B.item_name(r.output).to_lower(), B.cost_label(missing)])
			return
	if bag_room(r.output) < int(r.count):
		craft.erase(rec)
		craft_prog = 0
		say(bag_full_text(r.output))
		return
	craft_prog += 1
	if craft_prog >= craft_ticks(rec):
		craft_prog = 0
		for it in r.inputs:
			store[it] = int(store[it]) - int(r.inputs[it])
			production.used(it, r.inputs[it])
		store[r.output] = int(store.get(r.output, 0)) + int(r.count)
		production.made(r.output, r.count)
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

## Plocka det färdiga ur en maskin på arbetsbänken, för hand. Det hamnar i ryggsäcken och räknas som
## levererat, precis som det som når Förrådet. Bara i bänkfasen: ritbordets provkörning ger inga varor.
func take_output(x: int, y: int):
	if phase != "bench":
		return null
	var e = bench.grid.at(x, y)
	if e == null or e.kind != "machine" or e.recipe == null or int(e.out) < 1:
		return null
	var item: String = B.RECIPES[e.recipe].output
	var n: int = mini(int(e.out), bag_room(item))
	if n < 1:
		return bag_full_text(item)
	e.out = int(e.out) - n
	store[item] = store.get(item, 0) + n
	_count_bench_pickup(item, n)
	log_event("take", {"item": item, "n": n})
	return null

func _count_bench_pickup(item: String, n: int) -> void:
	var o = current_order()
	if o != null and o.kind == "count" and o.item == item:
		order_count += n
	var so = current_side_order()
	if so != null and so.kind == "count" and so.item == item:
		side_count += n

func belt_pickup_error(view: String, cell: Vector2i) -> String:
	if view == "bench" and phase != "bench":
		return B.t("Items on the drawing board are for testing only.")
	if in_car:
		return B.t("Get out of the vehicle to pick up items (G).")
	if view == "bench":
		return "" if near_workbench() else B.t("Walk up to the workbench in the garage first.")
	return "" if in_reach(cell.x, cell.y) else B.t("Too far away – go closer.")

## Spåret och varan följer med kommandot. Om lasten har gått vidare när värden
## kör det, ska nästa vara eller lasten på ett korsande band ligga kvar.
func take_belt(view: String, cell: Vector2i, lane: int, item: String):
	if view not in VIEWS or item not in B.ITEMS:
		return false
	var why := belt_pickup_error(view, cell)
	if why != "":
		return why
	var g := grid_of(view)
	if bag_room(item) < 1:
		return bag_full_text(item)
	if not g.take_belt_item(g.at(cell.x, cell.y), lane, item):
		return false
	store[item] = store.get(item, 0) + 1
	discoveries[item] = true
	last_action_ms = play_ms
	if view == "bench":
		_count_bench_pickup(item, 1)
	return true

# ---------- beställningar ----------

func flow_rate(item: String) -> float:
	var s := 0.0
	for v in flow_buckets.get(item, []):
		s += v
	return s

## En vanlig taktorder börjar om vid underskott. Händelsen är bara för den lokala visningen.
var last_flow_break := {}

func _advance_hold(order: Dictionary, held: int) -> int:
	var n := int(flow_rate(order.item))
	if n >= order.amount:
		return held + 1
	if held > 0:
		last_flow_break[order.item] = {"tick":tick_n, "held":held, "rate":n}
	return 0

## Simulera kommande sekundskiften utan nya leveranser. Den pågående
## sekunden ingår i prognosen men bokförs först när den avslutats.
func flow_forecast(order: Dictionary, held: int) -> Dictionary:
	var item: String = order.item
	var rate := int(flow_rate(item))
	var due := {"rate":rate, "units":0, "seconds":0}
	var spare: int = rate + flow_cur.get(item, 0) - order.amount
	if rate < order.amount:
		due.units = maxi(0, -spare)
		return due
	var left: int = order.minutes * B.TICKS_PER_MIN - held
	var history: Array = flow_buckets.get(item, [])
	var seconds := 60 - history.size()
	for n in history:
		seconds += 1
		if seconds * B.TPS - tick_n % B.TPS > left:
			return due
		spare -= int(n)
		if spare < 0:
			due.units = -spare
			due.seconds = seconds
			return due
	# Om hela målet ryms i den nyss levererade satsen faller även den
	# till sist ur mätningen, 60 sekunder efter nästa avläsning.
	if 61 * B.TPS - tick_n % B.TPS <= left:
		due.units = order.amount
		due.seconds = 61
	return due

func current_order():
	return B.ORDERS[order_idx] if order_idx < B.ORDERS.size() else null

func expedition_open() -> bool:
	return order_idx >= B.ORDERS.size() - 1

func loaded() -> bool:
	return order_idx >= B.ORDERS.size()

func industry_choice(slot: int, revision: int):
	return Industry.choose(self, slot, revision)

## Både värd och gäst väljer samma besättning. Ingen behöver klicka sig
## igenom provytan och ingen kan skicka ett färdigt resultat över nätet.
func _tick_flight() -> void:
	if not loaded() or not first_landing.is_empty():
		return
	if flight == null or flight.stalled():
		var manifest := Moon.manifest(self, flight != null)
		flight = Moon.new()
		flight.setup(Game.new(), self, manifest)
		log_event("launch", {"module":manifest.mid, "pilot":manifest.pilot})
		return
	flight.advance()
	if flight.finished():
		var p := flight.plan
		first_landing = {"name":p.name, "version":p.version, "pilot":p.pilot, "ticks":flight.sim.tick_n}
		journey = journey_stats()
		log_event("ten_more_plates", first_landing)
		say(B.t("You completed Skala 3D! Open Expedition (O) to see your journey."))

func journey_stats() -> Dictionary:
	if not journey.is_empty():
		return journey
	var result := production.journey_totals()
	result.seconds = int(play_ms / 1000.0)
	result.research = research_done.size()
	return result

func loading_ticks() -> int:
	return B.LOAD_TICKS if loaded() else (flow_hold if expedition_open() else 0)

static func payload_goal(item: String) -> int:
	return B.EXPEDITION[item] * B.LOAD_MINUTES

func received(item: String) -> int:
	return payload[item].size() if payload.has(item) else 0

func arrival_rate(item: String) -> int:
	var n := 0
	for tick in payload.get(item, []):
		if tick > tick_n - B.TICKS_PER_MIN:
			n += 1
	return n

# Vid första steget i varje intervall läggs nästa enhet ombord.
# Heltalsräkning ger samma sista steg på värd och gäst.
func aboard(item: String) -> int:
	return (loading_ticks() * int(B.EXPEDITION[item]) + B.TICKS_PER_MIN - 1) / B.TICKS_PER_MIN

func reserve_ticks(item: String) -> int:
	return received(item) * B.TICKS_PER_MIN / int(B.EXPEDITION[item]) - loading_ticks()

## Första kön som töms om leveranserna upphör nu. En full kö räcker
## alltid hela vägen, även om större delen ännu inte är ombord.
func limiting_cargo() -> String:
	var first := ""
	var shortest := B.LOAD_TICKS
	for item in B.EXPEDITION:
		if received(item) < payload_goal(item):
			var ticks := reserve_ticks(item)
			if ticks < shortest:
				first = item
				shortest = ticks
	return first

func waiting_for() -> String:
	if expedition_open() and not loaded():
		for item in B.EXPEDITION:
			if reserve_ticks(item) <= 0:
				return item
	return ""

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
		power_kit = STARTER_POWER.duplicate()
		say(B.t("The garage supplies %d kW. Place a pole within %d tiles of the workshop. You also have two turbines.") % [B.GARAGE_KW, B.POWER_WIRE])
		say(B.t("Research opens when you have sealed (F). There you unlock new buildings, vehicles and upgrades."))
		# Bara sista raden syns direkt. Nästa handling ska inte hamna bakom forskningen.
		say(B.t("20 motors in Stores! Choose Seal the bench at the workbench (E) to turn your line into a container."))
	elif nxt != null:
		say(B.t("Done: %s. %s") % [B.t(o.text), B.t(nxt.flavor)])
	if nxt == null:
		log_event("goal_reached")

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
	if nxt != null and nxt.item == o.item and o.kind == "count":
		flow_buckets.erase(o.item)
		flow_cur.erase(o.item)
	if nxt != null:
		say(B.t("Bergslaget: done, %s. %s") % [B.t(o.text).to_lower(), B.t(nxt.flavor)])
	else:
		say(B.t("Bergslaget is pleased. In research (F) there are more blueprints under the Smelter."))

func _tick_side_orders() -> void:
	# upptäckt: första kolet i ryggsäcken öppnar kolgrenen
	if not has_unlock("kol") and int(store.get("kol", 0)) > 0:
		unlocks.append("kol")
		log_event("discover", {"item": "kol"})
		say(B.t("You have found coal. Now the Smelter can be researched (F): it makes steel from 2 metal + 1 coal. The wire drawer draws carbon fibre and the furnace burns graphite. Bergslaget wants to buy steel."))
	if not has_unlock("savskott") and int(store.get("savskott", 0)) > 0:
		unlocks.append("savskott")
		log_event("discover", {"item": "savskott"})
		say(B.t("You have found a sapling. Now Cultivation can be researched (F): planter beds where saplings grow into sap trees."))
	if not has_unlock("kristall") and int(store.get("kristall", 0)) > 0:
		unlocks.append("kristall")
		log_event("discover", {"item": "kristall"})
		say(B.t("You have found crystal. It can't be drilled, but an apprentice can mine it for you. Now the Grinder can be researched (F): it grinds lenses from crystal."))
	var o = current_side_order()
	if o == null:
		return
	if o.kind == "count":
		if side_count >= o.amount:
			_complete_side_order()
		return
	if phase != "floor":
		return
	side_hold = _advance_hold(o, side_hold)
	if side_hold >= o.get("minutes", 1) * B.TICKS_PER_MIN:
		_complete_side_order()

# ---------- det som står still ----------

## Det i världen som står still just nu, och varför: {"id", "what", "kind", "item", "x", "y"}.
## `kind` är "starve" (väntar på en vara), "noel" (ingen el), "empty" (borr på tomt fält) eller "lost" (bärare utan lager).
## En container som är full ut räknas inte: det betyder oftast bara att nästa led inte hinner med.
## En gemensam genomgång i byggordning. Varje nytillkommen del läggs
## bara till sist. En rivning eller annan ändring förnyar listorna.
var _catalog_id := 0
var _catalog_rev := -1
var _catalog_size := 0
var _groups := {}

func _catalog() -> Dictionary:
	var id := world.get_instance_id()
	if _catalog_id == id and _catalog_rev == world.parts_rev:
		return _groups
	if _catalog_id != id or world.parts_rev - _catalog_rev != world.entities.size() - _catalog_size:
		_groups = {"power":[], "users":[], "equipment":[], "instances":[], "depots":[], "centers":PackedVector2Array(), "beds":[], "relays":[], "fluids":[]}
		_catalog_size = 0
	for i in range(_catalog_size, world.entities.size()):
		var e: Dictionary = world.entities[i]
		match e.kind:
			"power":
				_groups.power.append(e)
				if e.ptype == "biokraft":
					_groups.fluids.append(e)
			"sink":
				if e.role == "depot":
					_groups.depots.append(e)
					# Lagren står still. Vid förflyttning behöver bara avståndet räknas om.
					_groups.centers.append(Grid.storage_center(e))
			"odling":
				_groups.beds.append(e)
			"vatska":
				_groups.fluids.append(e)
			"drill", "instance", "rela":
				_groups.equipment.append(e)
				if e.kind == "instance":
					_groups.instances.append(e)
				elif e.kind == "rela":
					_groups.relays.append(e)
		if Grid.power_user(e):
			_groups.users.append(e)
	_catalog_id = id
	_catalog_rev = world.parts_rev
	_catalog_size = world.entities.size()
	return _groups

func has_drill() -> bool:
	return _catalog().equipment.any(func(e): return e.kind == "drill")

func containers() -> Array:
	return _catalog().instances

## Felöversikten, kartan och minikartan delar samma lista i en halv sekund.
var _trouble_key := []
var _trouble_list: Array = []
func troubles() -> Array:
	var key := [tick_n / 10, world.get_instance_id(), world.rev]
	if key != _trouble_key:
		_trouble_key = key
		var next := _troubles_now()
		if next != _trouble_list:
			_trouble_list = next
	return _trouble_list

func _troubles_now() -> Array:
	var out := []
	var need_el := power_required()
	for e in _catalog().equipment:
		var kind := ""
		var item := ""
		if e.kind == "instance":
			var f: Dictionary = e.flow
			if need_el and f.status == "noel":
				kind = "noel"
			elif f.util < TROUBLE_UTIL:
				var why = f.get("why")
				var status: String = why[0] if why != null else f.status
				var reason: String = why[1] if why != null else f.reason
				if status == "starve" and reason in B.ITEMS:
					kind = "starve"
					item = reason
		elif e.kind == "drill":
			if e.get("empty", false):
				kind = "empty"
				item = e.item
			elif need_el and e.get("pw", 1.0) <= 0.0:
				kind = "noel"
		elif e.kind == "rela":
			if need_el and e.get("pw", 1.0) <= 0.0:
				kind = "noel"
		if kind != "":
			var x: float = e.x + e.w / 2.0
			var y: float = e.y + e.h / 2.0
			# Återanvänd oförändrade markeringar även vid stora strömavbrott.
			if out.size() < _trouble_list.size():
				var old: Dictionary = _trouble_list[out.size()]
				if old.what == e.kind and old.id == e.id and old.kind == kind and old.item == item and old.x == x and old.y == y:
					out.append(old)
					continue
			out.append({"id": e.id, "what": e.kind, "kind": kind, "item": item, "x": x, "y": y})
	for c in carriers:
		if c.state == "lost":
			out.append({"id": "b%d" % c.id, "what": "carrier", "kind": "lost", "item": "", "x": float(c.x), "y": float(c.y)})
	return out

## En container räknas som stillastående när den har arbetat mindre än så här stor del av den senaste halvminuten.
const TROUBLE_UTIL := 0.4

static func trouble_text(t: Dictionary) -> String:
	match t.kind:
		"starve": return B.t("waiting for %s") % B.item_name(t.item).to_lower()
		"noel": return B.t("no power")
		"empty": return B.t("No %s left") % B.item_name(t.item).to_lower() if t.item in B.ITEMS else B.t("empty field")
		"lost": return B.t("can't find the storage")
	return ""

## Felen i klartext, grupperade: "2 containrar väntar på koppar · 1 borr på tomt fält".
static func trouble_summary(list: Array) -> String:
	var groups := {}
	var order := []
	for t in list:
		var k: String = "%s|%s|%s" % [t.what, t.kind, t.item]
		if not groups.has(k):
			groups[k] = 0
			order.append([k, t])
		groups[k] += 1
	var parts := []
	for o in order:
		var t: Dictionary = o[1]
		var n: int = groups[o[0]]
		var noun: String = {"instance": [B.t("container"), B.t("containers")], "drill": [B.t("drill"), B.t("drills")], "carrier": [B.t("carrier"), B.t("carriers")], "rela": [B.t("field relay"), B.t("field relays")]}[t.what][0 if n == 1 else 1]
		var txt: String = {"starve": B.t("waiting for %s") % B.item_name(t.item).to_lower(), "noel": B.t("without power"), "empty": B.t("on an empty field"), "lost": B.t("can't find the storage")}[t.kind]
		parts.append("%d %s %s" % [n, noun, txt])
	return " · ".join(parts)

## Var det närmaste felet ligger, sett från en plats: "34 rutor norrut". Tomt om det är alldeles intill.
static func trouble_where(list: Array, from: Vector2) -> String:
	var best = null
	var bd := 1e9
	for t in list:
		var d := from.distance_to(Vector2(t.x, t.y))
		if d < bd:
			bd = d
			best = t
	if best == null or bd < 12.0:
		return ""
	var a := Vector2(best.x - from.x, best.y - from.y).angle() # 0 = öster, medurs på kartan (y växer söderut)
	var dirs := [B.t("to the east"), B.t("to the south-east"), B.t("to the south"), B.t("to the south-west"), B.t("to the west"), B.t("to the north-west"), B.t("to the north"), B.t("to the north-east")]
	return B.t("%d tiles %s") % [int(bd), dirs[posmod(roundi(a / (PI / 4.0)), 8)]]

## Frostvikens beställning just nu, eller null om bilen inte finns eller stegen är klar.
func current_ice_order():
	if not has_unlock("frostviken") or ice_idx >= B.ICE_ORDERS.size():
		return null
	return B.ICE_ORDERS[ice_idx]

func _complete_ice_order() -> void:
	var o: Dictionary = B.ICE_ORDERS[ice_idx]
	store = Grid.add_cost(store, o.reward)
	log_event("order_done", {"order": "F%d" % o.id})
	ice_idx += 1
	ice_count = 0
	ice_hold = 0
	var nxt = current_ice_order()
	if nxt != null and nxt.item == o.item and o.kind == "count":
		flow_buckets.erase(o.item)
		flow_cur.erase(o.item)
	if nxt != null:
		say(B.t("Frostviken: done, %s. %s") % [B.t(o.text).to_lower(), B.t(nxt.flavor)])
	else:
		say(B.t("Frostviken gets its fuel cells by themselves now. The whole chain from sapling to cell runs without you."))

func _tick_ice_orders() -> void:
	if not has_unlock("frostviken"):
		if has_unlock("bil"):
			unlocks.append("frostviken")
			log_event("discover", {"item": "is"})
			say(B.t("A new customer, Frostviken Drivmedel, wants to buy ice. %s") % B.t(B.ICE_ORDERS[0].flavor))
		return
	var o = current_ice_order()
	if o == null:
		return
	if o.kind == "count":
		if ice_count >= o.amount:
			_complete_ice_order()
		return
	if phase != "floor":
		return
	ice_hold = _advance_hold(o, ice_hold)
	if ice_hold >= o.get("minutes", 1) * B.TICKS_PER_MIN:
		_complete_ice_order()

## Hur mycket snö som ligger på rutan: 1 vid isfältet, 0 utanför. Kanten är ojämn.
static func snow(x: float, y: float) -> float:
	var d := Vector2(x, y).distance_to(B.ICE_FIELD)
	if d > B.SNOW_R + 8.0:
		return 0.0
	d += (noise(x, y, 9.0, 131) - 0.5) * 12.0
	return 1.0 - clampf((d - B.SNOW_R * 0.75) / (B.SNOW_R * 0.25), 0.0, 1.0)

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
	_tick_ice_orders()
	var o = current_order()
	if o == null:
		return
	if o.kind == "count":
		if order_count >= o.amount:
			_complete_order()
		return
	if phase != "floor":
		return
	if o.kind == "expedition":
		if waiting_for().is_empty():
			flow_hold += 1
			if flow_hold == B.LOAD_TICKS:
				_complete_order()
		return
	flow_hold = _advance_hold(o, flow_hold)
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

## Första varan genom utporten. Hoppa över provkörning och rena genomflöden.
func record_first_output(grid: Grid, inst: Dictionary, card: Dictionary, item: String) -> void:
	if not is_same(world, grid) or card.inputs.any(func(p): return p.item == item):
		return
	first_steps[item] = true
	events.append({"kind":"first_motor" if item == "motor" else "first_board", "module":inst.module_id, "id":inst.id})

## Efter sista ordern stannar obeställda varor vid kajen. Räkna vid den
## verkliga utporten, aldrig i provkörningen eller när varor bara leds vidare.
func record_probe_output(grid: Grid, card: Dictionary) -> void:
	if order_idx < B.ORDERS.size() or not is_same(world, grid):
		return
	if not card.inputs.any(func(p): return p.item == "sondmodul"):
		records["pending"] = records.get("pending", 0) + 1

func probe_output_rate() -> int:
	var rate := 0
	for count in records.get("samples", []):
		rate += count
	return rate

func _tick_records() -> void:
	if order_idx < B.ORDERS.size():
		return
	var count: int = records.get("pending", 0)
	if not records.has("samples"):
		records["samples"] = []
	records.samples.append(count)
	if records.samples.size() > 60:
		records.samples.pop_front()
	if count == 0:
		return
	records.pending = 0
	var rate := probe_output_rate()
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
		if c[it] > 0 and have(it) < c[it]:
			return false
	return true

## Köp och byggen ska visa samma brist som stoppade betalningen.
func try_pay(cost: Dictionary) -> String:
	var gap := payment_missing(cost)
	if not gap.is_empty():
		return B.missing_text(gap)
	pay(cost)
	return ""

## Betalar ur ryggsäcken först, sedan ur lager inom räckhåll, sist ur flaket.
func pay(c: Dictionary) -> void:
	for it in c:
		var left: int = int(c[it])
		if left <= 0:
			store[it] = store.get(it, 0) - left # en mellanskillnad åt andra hållet kommer tillbaka
			continue
		var k: int = mini(left, int(store.get(it, 0)))
		store[it] = int(store.get(it, 0)) - k
		left -= k
		if left > 0:
			for e in near_depots():
				k = mini(left, Grid.stock_free(e, it))
				if k > 0:
					Grid.inv_add(e, it, -k)
					Grid.note_draw(e, it, "Purchase")
					left -= k
		if left > 0 and in_car and has_truck():
			var bi: Dictionary = bed().inv
			k = mini(left, int(bi.get(it, 0)))
			if k > 0:
				bi[it] = int(bi[it]) - k
				if int(bi[it]) <= 0:
					bi.erase(it)
				left -= k
		if left > 0:
			store[it] = int(store.get(it, 0)) - left

func refund(c: Dictionary) -> void:
	store = Grid.add_cost(store, c)

## Återlämning får gå över ryggsäckens tak precis som byggdelarna.
## Byggpriset är aldrig en leverans till den pågående ordern.
func _recover(cargo: Dictionary, bench_pickup := false, notify := false) -> void:
	if cargo.is_empty():
		return
	var overflow := false
	for it in cargo:
		if cargo[it] > 0:
			discoveries[it] = true
			overflow = overflow or cargo[it] > bag_room(it)
			if bench_pickup:
				_count_bench_pickup(it, cargo[it])
	refund(cargo)
	if overflow:
		say(B.t("Returned to your backpack above the normal limit · %s") % B.cost_label(cargo))
	elif notify:
		say(B.t("Returned to backpack") + " · " + B.cost_label(cargo))

## Vågen har ingen egen spelare. I nätspel är bara ryggsäcken gemensam,
## så olika avstånd till spelarnas lager får inte avgöra vilket steg som betalas.
func upgrade_missing(cost: Dictionary) -> Dictionary:
	return payment_missing(cost, net_mode)

func payment_missing(cost: Dictionary, backpack_only := false) -> Dictionary:
	var gap := {}
	for it in cost:
		var n: int = cost[it] - (int(store.get(it, 0)) if backpack_only else have(it))
		if n > 0:
			gap[it] = n
	return gap

func upgrade_space(e: Dictionary, v: Dictionary) -> Dictionary:
	var b := Grid.box_size(v.frame)
	var sz := Grid.rotated_size(b.x, b.y, e.rot)
	# Den gamla ytan är redan upptagen av kopian. Sök bara när den växer.
	if sz.x <= e.w and sz.y <= e.h:
		return {"size": sz, "error": ""}
	if covers_pack(e.x,e.y,sz.x,sz.y):
		return {"size":sz, "error":B.t("The supply van is in the way. Call it from a clear spot.")}
	var terrain := ground_error(e.x, e.y, sz.x, sz.y, lunar)
	if terrain != "":
		return {"size": sz, "error": terrain}
	for y in range(e.y, e.y + sz.y):
		for x in range(e.x, e.x + sz.x):
			var other = world.at(x, y)
			if other != null and other.id != e.id:
				return {"size": sz, "error": B.t("Clear tile %d, %d and try again.") % [x, y], "cell": Vector2i(x, y)}
	return {"size": sz, "error": ""}

func upgrade_cost(inst: Dictionary, v: Dictionary) -> Dictionary:
	return Grid.cost_diff(v.card.cost, get_version(inst.module_id, inst.version).card.cost)

## Skillnaden mot just den här kopians version, även om den har hoppat över en uppdatering.
func upgrade_status(e: Dictionary) -> Dictionary:
	var m = get_module(e.module_id)
	var target: int = e.pending if e.pending != null else m.versions.size()
	var info := {"target": target, "state": "current", "cost": {}, "missing": {}, "space": {}}
	if target <= e.version:
		return info
	var v: Dictionary = m.versions[target - 1]
	info.cost = upgrade_cost(e, v)
	info.missing = upgrade_missing(info.cost)
	info.space = upgrade_space(e, v)
	if info.space.error != "":
		info.state = "blocked"
	elif e.pending == null:
		info.state = "retry"
	elif not info.missing.is_empty():
		info.state = "material"
	else:
		info.state = "queued"
	return info

func old_parts(v: Dictionary) -> Array:
	var result := []
	for e in v.entities:
		if e.kind == "instance" and e.version < get_module(e.module_id).versions.size() and not e.module_id in result:
			result.append(e.module_id)
	return result

func _tick_wave() -> void:
	# En kopia per halvsekund. Räkna bristen en gång per versionspar även i en stor fabrik.
	var waiting := {}
	for e in containers():
		if e.pending == null:
			continue
		var v = get_version(e.module_id, e.pending)
		if v == null or e.pending <= e.version:
			e.pending = null
			continue
		var space := upgrade_space(e, v)
		if space.error != "":
			e.pending = null
			e.stale = true
			continue
		var key := [e.module_id, e.version, e.pending]
		if waiting.has(key):
			continue
		var diff := upgrade_cost(e, v)
		if not upgrade_missing(diff).is_empty():
			waiting[key] = true
			continue
		pay(diff)
		_upgrade(e, e.pending, space.size)
		return

func _upgrade(inst: Dictionary, target: int, sz: Vector2i) -> void:
	var old_size := Vector2i(inst.w, inst.h)
	var moved := Grid.transfer_flow(inst.flow, get_version(inst.module_id, inst.version).card, get_version(inst.module_id, target).card)
	inst.version = target
	inst.w = sz.x
	inst.h = sz.y
	inst.pending = null
	inst.stale = false
	inst.flash = 40
	inst.flow = moved.flow
	_recover(moved.cargo, false, true)
	world.instance_changed(inst, old_size)
	log_event("upgrade", {"module": inst.module_id, "version": target, "id": inst.id})
	# Räkna först när två befintliga kopior faktiskt har bytt version.
	# En nybyggd kopia eller en som väntar på plats eller material räknas inte.
	if not first_steps.has("wave"):
		var mid: String = inst.module_id
		var previous: Dictionary = first_steps.get("updates", {})
		var other = world.find_id(previous[mid]) if previous.has(mid) else null
		if other != null and other.id != inst.id and other.version == target:
			first_steps.erase("updates")
			first_steps.wave = true
			events.append({"kind":"first_wave", "module":mid, "version":target})
		else:
			previous[mid] = inst.id
			first_steps.updates = previous

# ---------- nätspel: kommandon och kontrollsumma ----------

## Allt en spelare kan göra med den delade världen. Värdet är argumentens typer; TYPE_NIL = text eller null.
const CMD_ARGS := {
	"industry_choice": [TYPE_INT, TYPE_INT],
	"build": [TYPE_STRING, TYPE_DICTIONARY, TYPE_INT, TYPE_INT, TYPE_INT],
	"remove_at": [TYPE_STRING, TYPE_INT, TYPE_INT],
	"set_rot": [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT],
	"mine": [TYPE_VECTOR2I],
	"chop": [TYPE_VECTOR2I],
	"run_over": [TYPE_VECTOR2I, TYPE_VECTOR2],
	"queue_craft": [TYPE_STRING, TYPE_INT],
	"clear_craft": [TYPE_STRING],
	"start_research": [TYPE_STRING],
	"field_action": [TYPE_STRING],
	"apply_idea": [TYPE_STRING],
	"stop_research": [],
	"deliver_research": [TYPE_STRING],
	"send_test_plates": [TYPE_INT],
	"detach_drill": [TYPE_INT],
	"collect_research": [],
	"set_workshop_haul": [TYPE_BOOL],
	"queue_research": [TYPE_STRING],
	"unqueue_research": [TYPE_STRING],
	"load_coal": [TYPE_INT, TYPE_INT],
	"load_hatch": [TYPE_INT, TYPE_INT],
	"take_output": [TYPE_INT, TYPE_INT],
	"take_belt": [TYPE_STRING, TYPE_VECTOR2I, TYPE_INT, TYPE_STRING],
	"load_feeder": [TYPE_INT, TYPE_INT],
	"lager_take": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_put": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_fill": [TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_minimum": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_want": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_keep": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"lager_rate": [TYPE_INT, TYPE_INT, TYPE_INT],
	"lager_filter": [TYPE_INT, TYPE_INT, TYPE_STRING],
	"hub_output": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"hub_name": [TYPE_INT, TYPE_INT, TYPE_STRING],
	"tend": [TYPE_INT, TYPE_INT],
	"mulch_bed": [TYPE_INT, TYPE_INT],
	"fluid_load": [TYPE_INT, TYPE_INT],
	"fluid_flush": [TYPE_INT, TYPE_INT],
	"fluid_take": [TYPE_INT, TYPE_INT],
	"fluid_recipe": [TYPE_INT, TYPE_INT, TYPE_INT],
	"fluid_mode": [TYPE_INT, TYPE_INT, TYPE_INT],
	"fluid_mark": [TYPE_INT, TYPE_INT, TYPE_STRING],
	"draft_setting": [TYPE_INT, TYPE_STRING, TYPE_STRING],
	"set_recipe": [TYPE_INT, TYPE_STRING],
	"set_sorter_filter": [TYPE_STRING, TYPE_INT, TYPE_STRING],
	"place_port": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_NIL],
	"set_frame": [TYPE_INT, TYPE_INT],
	"seal": [TYPE_STRING],
	"reseal": [TYPE_STRING],
	"confirm_reseal": [TYPE_STRING, TYPE_INT],
	"refresh_part": [TYPE_STRING],
	"retry_upgrade": [TYPE_INT],
	"new_design": [],
	"process_example": [TYPE_STRING, TYPE_INT],
	"engineering_board": [TYPE_BOOL, TYPE_STRING],
	"reset_engineering": [TYPE_INT],
	"new_hall": [],
	"buy_truck": [],
	"buy_carrier": [TYPE_ARRAY],
	"save_line": [TYPE_ARRAY],
	"distribution_link": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_PACKED_VECTOR2_ARRAY],
	"distribution_remove": [TYPE_INT, TYPE_INT],
	"reroute": [TYPE_STRING, TYPE_INT],
	"supply_rule": [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_BOOL],
	"dispatch_truck": [TYPE_ARRAY, TYPE_INT, TYPE_FLOAT],
	"park_truck": [TYPE_INT],
	"teach_carrier": [TYPE_INT, TYPE_ARRAY],
	"teach_line": [TYPE_INT, TYPE_ARRAY],
	"assign_line": [TYPE_INT, TYPE_INT],
	"buy_for_line": [TYPE_INT],
	"buy_box_for_line": [TYPE_INT, TYPE_INT],
	"delete_line": [TYPE_INT],
	"set_terminal": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT],
	"scrap_carrier": [TYPE_INT],
	"truck_load": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"truck_unload": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"truck_take": [TYPE_STRING, TYPE_INT],
	"truck_put": [TYPE_STRING, TYPE_INT],
	"save_template": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_STRING],
	"delete_template": [TYPE_STRING],
	"stamp": [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT],
	"add_hall_inputs": [TYPE_INT],
	"place_site": [TYPE_DICTIONARY, TYPE_INT, TYPE_INT, TYPE_INT],
	"set_site_rot": [TYPE_INT, TYPE_INT, TYPE_INT],
	"build_site": [TYPE_INT, TYPE_INT],
	"remove_site": [TYPE_INT, TYPE_INT],
	"clear_sites": [],
	"open_module": [TYPE_STRING],
	"rename_module": [TYPE_STRING, TYPE_STRING],
	"buy_car": [],
	"buy_pack_van": [],
	"pack_need": [TYPE_STRING, TYPE_INT],
	"pack_command": [TYPE_STRING],
	"pack_take": [TYPE_STRING, TYPE_INT],
	"buy_box_truck": [TYPE_INT],
	"buy_robot": [TYPE_INT, TYPE_INT],
	"scrap_robot": [TYPE_INT],
	"teach_robot": [TYPE_INT, TYPE_ARRAY],
	"assign_chore": [TYPE_INT, TYPE_STRING],
	"forget_chore": [TYPE_STRING],
}
const VIEWS := ["floor", "bench"]

## Kör ett kommando från en spelare: {"op", "a": [argument], "pos", "car", "from"}.
## I nätspel kör alla datorer samma kommandon på samma steg. Kommandot bär avsändarens läge och om
## hen sitter i bilen, så att räckvidden bedöms lika hos alla. Returnerar det metoden returnerar.
func exec_cmd(c: Dictionary):
	var keep_player := player
	var keep_in_car := in_car
	player = c.get("pos", player)
	in_car = c.get("car", in_car)
	var n0 := events.size()
	cmd_from = c.get("garage", c.get("from", garage))
	cmd_car_no = c.get("vehicle", 1 if c.has("from") else car_no)
	var r = callv(c.op, c.a)
	cmd_from = null
	cmd_car_no = 0
	var at := player
	player = keep_player
	in_car = keep_in_car
	var own: bool = c.get("from", me) == me
	for i in range(n0, events.size()):
		events[i]["own"] = own
		events[i]["at"] = at
	return r

## Sant om kommandot går att köra utan att reglerna kraschar. Värden kontrollerar allt gästerna skickar.
static func valid_cmd(c) -> bool:
	if typeof(c) != TYPE_DICTIONARY or typeof(c.get("op")) != TYPE_STRING or not CMD_ARGS.has(c.op):
		return false
	if typeof(c.get("a")) != TYPE_ARRAY or typeof(c.get("pos")) != TYPE_VECTOR2 or typeof(c.get("car")) != TYPE_BOOL:
		return false
	if typeof(c.get("vehicle", 1)) != TYPE_INT or c.get("vehicle", 1) < 1:
		return false
	var sig: Array = CMD_ARGS[c.op]
	var a: Array = c.a
	if c.op == "stamp" and a.size() == 3:
		a = a + [0] # ursprunglig stämpel utan vridning
	if a.size() != sig.size():
		return false
	for i in sig.size():
		var ty := typeof(a[i])
		if sig[i] == TYPE_NIL:
			if ty != TYPE_NIL and ty != TYPE_STRING:
				return false
		elif ty != sig[i]:
			return false
		if ty == TYPE_STRING and a[i].length() > 40:
			return false
	match c.op:
		"buy_pack_van": return c.pos.is_finite() and B.in_world(floori(c.pos.x), floori(c.pos.y))
		"pack_need": return a[0] in B.ITEMS and a[1] >= 0 and a[1] <= PackVan.SLOTS * B.STACK
		"industry_choice": return a[0] >= -1 and a[0] < Industry.CLIENTS.size() and a[1] >= 0
		"pack_command": return a[0] in ["pause", "auto", "call", "reroute"]
		"pack_take": return c.pos.is_finite() and (a[0] == "" or a[0] in B.ITEMS) and a[1] in [0, B.STACK]
		"run_over": return c.car and a[1].is_finite() and a[1].length_squared() <= 1.01 and B.in_world(a[0].x, a[0].y)
		"build": return a[0] in VIEWS and a[4] >= 0 and a[4] <= 3 and _valid_tool(a[1]) and (a[0] == "floor" or not a[1].has("prototype"))
		"remove_at": return a[0] in VIEWS
		"take_belt": return a[0] in VIEWS and a[2] >= -1 and a[2] <= 1 and a[3] in B.ITEMS
		"place_site": return a[3] >= 0 and a[3] <= 3 and _valid_tool(a[0]) and not a[0].has("prototype") and site_kind(a[0].kind)
		"stamp": return a[3] >= 0 and a[3] <= 3
		"set_site_rot": return a[2] >= 0 and a[2] <= 3
		"set_rot": return a[0] in VIEWS and a[3] >= 0 and a[3] <= 3
		"queue_craft": return a[1] > 0
		"field_action": return a[0] in ["pickup", "sample", "deliver", "restart"] and c.pos.is_finite()
		"apply_idea": return Ideas.GOALS.has(a[0])
		"start_research", "queue_research", "unqueue_research", "deliver_research": return B.research_def(a[0]) != null
		"set_recipe": return B.RECIPES.has(a[1])
		"set_sorter_filter": return a[0] in VIEWS and a[2] in B.ITEMS
		"place_port": return a[2] in ["in", "out"] and (a[3] == null or a[3] in B.ITEMS)
		"reseal", "confirm_reseal": return a[0] in ["update", "fork"]
		"teach_robot": return _valid_steps(a[1])
		"buy_box_truck": return a[0] > 0
		"buy_box_for_line": return a[0] > 0 and a[1] > 0
		"buy_carrier", "save_line": return _valid_route(a[0])
		"distribution_link": return a[0] > 0 and a[1] > 0 and a[0] != a[1] and a[3] >= 0 and Distribution.valid_path(a[2], a[4])
		"distribution_remove": return a[0] > 0 and a[1] >= 0
		"reroute": return a[0] in ["courier","line"] and a[1] > 0
		"supply_rule": return (a[1] == "urgent" and a[2] in B.ITEMS) or (a[1] == "disabled_supply" and a[2] in Distribution.MODES)
		"dispatch_truck":
			if not c.car or not c.pos.is_finite() or not is_finite(a[2]):
				return false
			return _valid_route(a[0]) and ((a[1] == 0 and not a[0].is_empty()) or (a[1] > 0 and a[0].is_empty()))
		"park_truck": return a[0] > 0
		"teach_carrier", "teach_line": return _valid_route(a[1])
		"set_terminal": return Freight.valid_terminal(a[2], a[3], a[4], B.HUB_CAP)
		"hub_output": return _valid_output(a[2], a[3], a[4])
		"lager_take", "lager_put", "truck_load", "truck_unload": return (a[2] == "" or a[2] in B.ITEMS) and a[3] >= 0
		"lager_rate": return a[2] in B.DEPOT_RATES
		"lager_filter": return _valid_lager_filter(a[2])
		"lager_fill": return a[0] > 0 and a[1] in B.ITEMS and a[2] >= 0 and a[2] <= B.HUB_CAP
		"lager_minimum": return a[2] in B.ITEMS and a[3] >= 0 and a[3] <= B.HUB_CAP
		"lager_want": return a[2] in B.ITEMS and a[3] >= -1 and a[3] <= B.HUB_CAP
		"lager_keep": return a[2] in B.ITEMS and a[3] >= 0 and a[3] <= B.HUB_CAP
		"truck_take", "truck_put": return (a[0] == "" or a[0] in B.ITEMS) and a[1] >= 0
	return true

static func _valid_steps(steps: Array) -> bool:
	if steps.size() > 20:
		return false
	for st in steps:
		if typeof(st) != TYPE_DICTIONARY or not (st.get("k") in ["mine", "coal", "feed", "tend", "chop"]):
			return false
		if typeof(st.get("c")) != TYPE_VECTOR2I or typeof(st.get("p")) != TYPE_VECTOR2:
			return false
		if st.k in ["mine", "chop"] and (typeof(st.get("n")) != TYPE_INT or st.n < 1 or st.n > 50):
			return false
	return true

static func _valid_route(steps: Array) -> bool:
	if steps.size() > B.CARRIER_STEPS:
		return false
	for st in steps:
		if typeof(st) != TYPE_DICTIONARY or not (st.get("k") in ["go", "load", "unload"]) or typeof(st.get("p")) != TYPE_VECTOR2:
			return false
		if not st.p.is_finite() or not B.in_world(floori(st.p.x), floori(st.p.y)):
			return false
		if st.has("dir") and (typeof(st.dir) != TYPE_FLOAT or not is_finite(st.dir)):
			return false
		if st.k == "go":
			continue
		if typeof(st.get("c")) != TYPE_VECTOR2I or typeof(st.get("items")) != TYPE_ARRAY or st.items.size() > 30:
			return false
		for it in st.items:
			if typeof(it) != TYPE_STRING or not (it in B.ITEMS):
				return false
	return true

static func _valid_tool(t: Dictionary) -> bool:
	if t.has("prototype") and (typeof(t.prototype) != TYPE_STRING or not Trial.matches(t)):
		return false
	if typeof(t.get("far_outlet", false)) != TYPE_BOOL:
		return false
	match t.get("kind", ""):
		"belt", "bridge", "splitter", "drill", "lager", "central", "matare", "rela", "odling":
			return true
		"vatska":
			return B.FLUID_PARTS.has(t.get("vt", ""))
		"sorter":
			return t.get("filter", "metall") in B.ITEMS
		"machine":
			var rc = t.get("recipe")
			return B.MACHINES.has(t.get("mtype", "")) and (rc == null or B.RECIPES.has(rc))
		"power":
			return B.POWER.has(t.get("ptype", ""))
		"copy":
			return typeof(t.get("module_id")) == TYPE_STRING
	return false

## Det av spelet som ska vara lika på alla datorer. Gubbarna, bilarna, loggen och meddelandena hör inte dit.
func net_state() -> Dictionary:
	var d := _net_state()
	if not industry.is_empty():
		d["industry"] = industry
	if not engineering.is_empty():
		d["engineering"] = engineering
	if not pack_vans.is_empty():
		d["pack_vans"] = pack_vans
	if flight != null:
		d["flight"] = flight.data()
	if not first_landing.is_empty():
		d["first_landing"] = first_landing
	if not felled.is_empty() or not chop_hits.is_empty():
		d["trad"] = [felled, chop_hits]
	if not research_queue.is_empty():
		d["forskningsko"] = research_queue
	return d

func _net_state() -> Dictionary:
	return {"tick": tick_n, "phase": phase, "store": store, "unlocks": unlocks, "power_kit": power_kit,
		"orders": [order_idx, order_count, flow_hold, payload, side_idx, side_count, side_hold, ice_idx, ice_count, ice_hold],
		"ore_used": ore_used, "research": [research_done, research_active, research_paid, workshop, workshop_haul, trials, ideas, fieldwork],
		"library": library.map(func(m): return [m.id, m.name, m.versions.size()]), "next_module": next_module_id,
		"free_copies": free_copies, "craft": [craft, craft_prog], "robots": [robots, chores, next_robot_id, next_chore_id],
		"flak": beds, "barare": [carriers, next_carrier_id, lines], "distribution": [couriers, next_courier],
		"mallar": [templates, next_template_id, sites, next_site_id],
		"bench_meta": [bench.frame, bench.ports, bench.editing, bench.name, bench_level()],
		"world": world.to_data(), "bench": bench.grid.to_data()}

func checksum() -> int:
	return hash(var_to_bytes(net_state()))

# ---------- el ----------

## Så mycket el en borr eller container vill ha, i kW.
func power_demand_of(e: Dictionary) -> float:
	if e.kind == "drill":
		return 0.0 if e.get("empty", false) else B.POWER_DRILL_KW
	if e.kind == "rela":
		return B.RELAY_KW
	if e.kind == "vatska":
		return float(B.FLUID_PARTS[e.vt].get("kw", 0))
	if e.kind == "instance":
		var v = get_version(e.module_id, e.version)
		return design_kw(v) if v != null else B.POWER_MACHINE_KW
	return 0.0

func design_kw(v: Dictionary) -> int:
	# Äldre ritningar saknar ett uppmätt elbehov.
	var kw: int = v.card.kw if v.card.has("kw") else Grid.machine_count(v.entities, self, true)
	return maxi(B.POWER_MACHINE_KW, kw)

## El är ett krav när förseglingen är upplåst. Före det (i garaget) går borrarna utan el.
func power_required() -> bool:
	return has_unlock("floor")

## Registrera varje elnod i områdena den kan nå. Listorna följer
## byggordningen även när två skilda nät når samma maskin.
const POWER_BIN := 8
const POWER_SPAN := 6

static func _power_near(zones: Dictionary, nodes: Array, e: Dictionary) -> Array:
	if e.w > POWER_SPAN or e.h > POWER_SPAN:
		return nodes
	return zones.get(Vector2i(floori(float(e.x) / POWER_BIN), floori(float(e.y) / POWER_BIN)), [])

## Verkstadens fasta anslutning är en enda källa även när flera ledningar når den.
## Den matar bara elnoder. Borrar behöver fortfarande en stolpe eller ett kraftverk.
func power_nodes() -> Array:
	return _catalog().power

func garage_socket():
	if lunar or not power_required() or not research_open():
		return null
	var e = world.at(B.WORKBENCH_POS.x, B.WORKBENCH_POS.y)
	return e if e != null and e.kind == "workbench" else null

func reaches_garage(part: Dictionary) -> bool:
	var socket = garage_socket()
	return socket != null and Grid.gap(part, socket) <= B.POWER_WIRE

## Bygger näten på nytt när något i världen har byggts eller rivits.
func _rebuild_power() -> void:
	power_nets = []
	power_links = []
	power_rev += 1
	wind.sync(self)
	garage_net = -1
	var nodes: Array = _catalog().power
	var socket = garage_socket()
	if socket != null and nodes.any(func(n): return Grid.gap(n, socket) <= B.POWER_WIRE):
		# Egen vy över fotytan så att noden varken sparas eller hamnar i byggkatalogen.
		nodes = nodes + [socket.merged({"ptype":"garage"})]
	var cons: Array = _groups.users
	var pw0 := 0.0 if power_required() else 1.0
	var zones := {}
	var reach := maxi(B.POWER_WIRE, B.POWER_REACH)
	for e in nodes:
		e.net = -1
		var lo := Vector2(e.x, e.y) - Vector2.ONE * (reach + POWER_SPAN)
		var hi := Vector2(e.x + e.w, e.y + e.h) + Vector2.ONE * reach
		for y in range(floori(lo.y / POWER_BIN), floori(hi.y / POWER_BIN) + 1):
			for x in range(floori(lo.x / POWER_BIN), floori(hi.x / POWER_BIN) + 1):
				var bin_key := Vector2i(x, y)
				if not zones.has(bin_key):
					zones[bin_key] = []
				zones[bin_key].append(e)
	for c in cons:
		c.pw = pw0
		c.net = -1
	for start in nodes:
		if start.net >= 0:
			continue
		var idx := power_nets.size()
		var net := {"nodes": [], "burners": [], "cons": [], "demand": 0.0, "supply": 0.0, "sat": 0.0,
			"base_kw": 0, "panels": 0}
		var queue := [start]
		start.net = idx
		while not queue.is_empty():
			var n: Dictionary = queue.pop_back()
			net.nodes.append(n)
			match n.ptype:
				"garage":
					garage_net = idx
					net.base_kw += B.GARAGE_KW
				"vind":
					net.base_kw += wind.output(n)
				"sol":
					if lunar or n.get("legacy_power", false):
						net.base_kw += B.POWER.sol.kw
					else:
						net.panels += 1
				"batteribank":
					if not net.has("banks"):
						net["banks"] = []
					net.banks.append(n)
				"kolkraft", "vedpanna", "biokraft":
					net.burners.append(n)
			for o in _power_near(zones, nodes, n):
				if o.net < 0 and Grid.gap(n, o) <= B.POWER_WIRE:
					o.net = idx
					queue.append(o)
					power_links.append([n, o, false])
		power_nets.append(net)
	for c in cons:
		if c.kind == "drill" and c.get("empty", false):
			continue
		for n in _power_near(zones, nodes, c):
			if n.ptype != "garage" and Grid.gap(c, n) < B.POWER_REACH:
				c.net = n.net
				power_links.append([n, c, true])
				power_nets[n.net].cons.append(c)
				power_nets[n.net].demand += power_demand_of(c)
				break

## Batterier täcker det som saknas efter övrig el. Ingen tomgångsförlust.
## En tom behållare måste ha plats innan nästa batteri kan börja användas.
func _battery_supply(bank: Dictionary, deficit: float) -> float:
	bank.lit = false
	if not bank.has("out"):
		bank["out"] = {}
	if not bank.out.is_empty() and tick_n % B.TPS == 0:
		_fluid_push(bank)
	if deficit <= 0.0:
		return 0.0
	var spec: Dictionary = B.POWER.batteribank
	if bank.burn <= 0:
		if bank.fuel <= 0 or bank.out.get("batteri", 0) >= B.BATTERY_CAP:
			return 0.0
		bank.fuel -= 1
		bank.burn = float(spec.fuel_ticks)
		production.used("laddat")
	var supplied := minf(minf(deficit, spec.kw), bank.burn * spec.kw)
	bank.burn = maxf(0, bank.burn - supplied / float(spec.kw))
	bank.lit = supplied > 0.0
	if bank.burn < 0.000001:
		bank.burn = 0.0
		bank.out["batteri"] = bank.out.get("batteri", 0) + 1
		production.made("batteri")
		_fluid_push(bank)
	return supplied

func _tick_power() -> void:
	# elnätet byggs bara om när något som har med el att göra ändras, inte för varje band
	var key := "%d:%d:%s:%s" % [world.get_instance_id(), world.power_rev, power_required(), research_open() and not lunar]
	if key != _power_key:
		_power_key = key
		_rebuild_power()
	var sun := Energy.solar_kw(tick_n)
	for net in power_nets:
		net.supply = float(net.base_kw + net.panels * sun)
		# Tänd bara så många reserver som behövs. Resten sparar även påbörjat bränsle.
		for g in net.burners:
			var need: float = net.demand - net.supply
			g.lit = false
			if need <= 0.0:
				continue
			if g.burn <= 0.0:
				# veden eldas först, så att kolet sparas
				if int(g.get("wood", 0)) > 0:
					g.wood -= 1
					production.used("ved")
					g.burn = float(B.POWER[g.ptype].get("wood_ticks", B.WOOD_BURN_TICKS))
				elif g.fuel > 0:
					g.fuel -= 1
					production.used("biodrivmedel" if g.ptype == "biokraft" else "kol")
					g.burn = float(B.POWER[g.ptype].get("fuel_ticks", B.COAL_BURN_TICKS))
			g.lit = g.burn > 0.0
			if g.lit:
				var kw: float = B.POWER[g.ptype].kw
				g.burn -= clampf(need / kw, B.COAL_IDLE, 1.0)
				net.supply += kw
		if net.has("banks"):
			for bank in net.banks:
				net.supply += _battery_supply(bank, net.demand - net.supply)
		net.sat = 0.0 if net.demand <= 0.0 else minf(1.0, net.supply / net.demand)
		if power_required():
			for c in net.cons:
				c.pw = net.sat

## Summan över alla nät, för panelen.
var _dark_key := []
var _dark := [0, 0.0]
var off_grid := [] # samma maskiner visas på elkartan och i vänsterpanelen
func power_summary() -> Dictionary:
	var out := {"supply": 0.0, "demand": 0.0, "nodes": 0, "cons": 0, "dark": 0, "dark_kw": 0.0, "panels": 0,
			"short_grids": 0, "short_kw": 0.0}
	if power_required():
		# vilka som står utan nät ändras bara när elnätet byggs om: räkna inte om hela världen varje gång
		var dkey := [_power_key, world.power_rev]
		if dkey != _dark_key:
			_dark_key = dkey
			_dark = [0, 0.0]
			off_grid.clear()
			for e in _catalog().users:
				if e.get("net", -1) < 0 and not e.get("empty", false):
					off_grid.append(e)
					_dark[0] += 1
					_dark[1] += power_demand_of(e)
		out.dark = _dark[0]
		out.dark_kw = _dark[1]
	for net in power_nets:
		out.panels += net.panels
		if net.supply < net.demand:
			out.short_grids += 1
			out.short_kw += net.demand - net.supply
		out.supply += net.supply
		out.demand += net.demand
		out.nodes += net.nodes.size()
		out.cons += net.cons.size()
	return out

## Lägger kol ur ryggsäcken i kraftverket på rutan, och annars ved. null om det gick.
func load_coal(x: int, y: int, n := 10):
	var e = world.at(x, y)
	if e != null and e.kind == "power" and e.ptype == "batteribank":
		if not in_reach(e.x, e.y, e.w, e.h):
			return B.t("Too far away – go closer.")
		var count := mini(mini(n, int(store.get("laddat", 0))), B.BATTERY_CAP - int(e.fuel))
		if count < 1:
			return B.t("The battery bank is full.") if e.fuel >= B.BATTERY_CAP else B.t("Bring charged batteries or connect an input belt.")
		e.fuel += count
		store.laddat -= count
		return null
	if e == null or e.kind != "power" or not (e.ptype in B.BURNERS):
		return B.t("That is not a power plant.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var only_wood: bool = e.ptype == "vedpanna"
	var have_coal: int = 0 if only_wood else int(store.get("kol", 0))
	var have_wood: int = int(store.get("ved", 0))
	var k := mini(mini(n, have_coal), B.COAL_CAP - int(e.fuel))
	if k > 0:
		store.kol -= k
		e.fuel += k
		return null
	var w := mini(mini(n * 2, have_wood), Grid.wood_cap(e) - int(e.get("wood", 0)))
	if w > 0:
		store.ved -= w
		e["wood"] = int(e.get("wood", 0)) + w
		return null
	if only_wood and have_wood < 1:
		return B.t("The backpack has no wood. Chop a tree: hold the left mouse button on it.")
	if have_coal < 1 and have_wood < 1:
		return B.t("The backpack has neither coal nor wood.")
	return B.t("The boiler is full.") if only_wood else B.t("The power plant is full.")

## Lägger kristall (eller det mataren tar) ur ryggsäcken i mataren på rutan. null om det gick.
func load_feeder(x: int, y: int):
	var e = world.at(x, y)
	if e == null or e.kind != "source" or e.role != "feeder":
		return B.t("That is not a feeder.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var have := int(store.get(e.item, 0))
	var k := mini(have, int(e.cap) - int(e.stock))
	if have < 1:
		return B.t("The backpack has no %s.") % B.item_name(e.item).to_lower()
	if k < 1:
		return B.t("The feeder is full.")
	store[e.item] = have - k
	e.stock += k
	return null

# ---------- lagret ----------
# Byggen kan använda närliggande lager. Forskning kräver leverans till verkstaden.

## Alla lager i världen, i byggordning.
func depots() -> Array:
	return _catalog().depots

func _depot_at(x: int, y: int):
	var e = world.at(x, y)
	return e if e != null and e.kind == "sink" and e.role == "depot" else null

## Tar högst `n` av en sort ur lagret till ryggsäcken (n = 0: allt av sorten; item "": allt i lagret). null om det gick.
func lager_take(x: int, y: int, item: String, n := 0):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var inv: Dictionary = e.get("inv", {})
	var moved := 0
	var full := false
	for it in inv.keys():
		if item == "" or it == item:
			var k: int = int(inv[it]) if n <= 0 or item == "" else mini(n, int(inv[it]))
			if k > bag_room(it):
				k = bag_room(it)
				full = true
			if k < 1:
				continue
			store[it] = int(store.get(it, 0)) + k
			Grid.inv_add(e, it, -k)
			Grid.note_draw(e, it, "Backpack")
			moved += k
	if moved == 0:
		if full:
			return B.t("The backpack is full (%d of each item).") % B.BAG_CAP
		return B.t("The storage is empty.") if item == "" else B.t("The storage has no %s.") % B.item_name(item).to_lower()
	log_event("lager_take", {"n": moved})
	return null

## Lägger högst `n` av en sort ur ryggsäcken i lagret (n = 0: allt av sorten; item "": allt), så mycket som får plats.
func lager_put(x: int, y: int, item: String, n := 0):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var moved := 0
	var had := false
	for it in store.keys():
		if (item == "" or it == item) and int(store[it]) > 0:
			had = true
			var k := mini(int(store[it]), Grid.inv_room(e, it))
			if n > 0 and item != "":
				k = mini(k, n)
			if k > 0:
				Grid.inv_add(e, it, k)
				store[it] = int(store[it]) - k
				moved += k
	if not had:
		return B.t("The backpack has nothing to put in.")
	if moved == 0:
		return B.t("The storage is full.")
	log_event("lager_put", {"n": moved})
	return null

# ---------- vätskor ----------
# Rör, rörbroar, tankar, pumpar och bevattnare som har en sida mot varandra bildar ett nät med en gemensam
# mängd av en vätska. Näten räknas en gång i sekunden. Varje del minns sin andel (`fl`) och vätskan (`fk`), så
# att sparningen och nätspelet ser samma sak. Maskinerna hör inte till något nät: de tar ur och lämnar i de nät
# de står intill.

var fluid_nets: Array = []
var _fluid_key := ""
var _fluid_active: Array = []
var _fluid_ports := {} # maskinens id -> angränsande nät i portordning

static func fluid_member(e: Dictionary) -> bool:
	return Grid.fluid_member(e)

## Nätet som en del hör till, eller null.
func _net_of(o):
	if o == null or not fluid_member(o) or int(o.fnet) < 0 or int(o.fnet) >= fluid_nets.size():
		return null
	return fluid_nets[int(o.fnet)]

## Vart varje utflöde ska: ett nät intill som redan för vätskan, annars ett omärkt som inget annat utflöde tar.
## null om något av dem inte får plats. Finns ett nät för vätskan men är fullt, spills den inte i ett omärkt.
func _fluid_plan(e: Dictionary, outs: Dictionary, blocked = null):
	var plan := {}
	var taken := []
	var nets: Array = _connected_nets(e)
	for f in outs:
		var pick = null
		var has_own := false
		for net in nets:
			if net.kind == f:
				has_own = true
				if pick == null and int(net.cap) - int(net.amount) >= int(outs[f]):
					pick = net
		if pick == null and not has_own:
			for net in nets:
				if net.kind == "" and int(net.cap) - int(net.amount) >= int(outs[f]) and not taken.any(func(q): return is_same(q, net)):
					pick = net
					break
		if pick == null:
			if blocked != null:
				blocked.append(f)
			return null
		taken.append(pick)
		plan[f] = pick
	return plan

## Färdiga varor lämnas på band och i lager som står intill maskinen.
static func fluid_edges(e: Dictionary) -> Array:
	var cells := []
	for dx in int(e.w):
		cells.append([Vector2i(e.x + dx, e.y - 1), 0])
	for dy in int(e.h):
		cells.append([Vector2i(e.x + e.w, e.y + dy), 1])
	for dx in int(e.w):
		cells.append([Vector2i(e.x + dx, e.y + e.h), 2])
	for dy in int(e.h):
		cells.append([Vector2i(e.x - 1, e.y + dy), 3])
	return cells

func _fluid_push(e: Dictionary) -> void:
	if e.out.is_empty():
		return
	for c in fluid_edges(e):
		if e.out.is_empty():
			return
		var o = world.at(c[0].x, c[0].y)
		if o == null or not (o.kind == "belt" or (o.kind == "sink" and o.role in ["depot", "test", "trash"])):
			continue
		var it: String = e.out.keys()[0]
		if world.offer(self, c[0].x, c[0].y, it, c[1]):
			e.out[it] = int(e.out[it]) - 1
			if int(e.out[it]) <= 0:
				e.out.erase(it)

## Tar de färdiga varorna ur maskinen till ryggsäcken. null om det gick.
func fluid_take(x: int, y: int):
	var e = world.at(x, y)
	if e == null or (e.kind != "vatska" and e.get("ptype") != "batteribank") or e.get("out", {}).is_empty():
		return B.t("There is nothing to take there.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	for it in e.out.keys():
		store[it] = int(store.get(it, 0)) + int(e.out[it])
	e.out = {}
	return null

## Väljer recept i en maskin som har flera. null om det gick.
func fluid_recipe(x: int, y: int, idx: int):
	var e = world.at(x, y)
	if e == null or e.kind != "vatska" or not B.FLUID_PARTS[e.vt].has("recipes"):
		return B.t("That machine has only one recipe.")
	if idx < 0 or idx >= B.FLUID_PARTS[e.vt].recipes.size():
		return B.t("Unknown recipe.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	e.rc = idx
	e.prog = -1 # det påbörjade går förlorat
	world.touch() # vid byte till fast harts får spjälkaren en bandöppning på rätt sida
	return null

## Ställer in ventilen: 0 överflöde 80 %, 1 överflöde 50 %, 2 backventil. null om det gick.
func fluid_mode(x: int, y: int, mode: int):
	var e = world.at(x, y)
	if e == null or e.kind != "vatska" or not B.FLUID_PARTS[e.vt].get("valve", false):
		return B.t("That is not a valve.")
	if mode < 0 or mode >= B.VALVE_MODES.size():
		return B.t("Unknown setting.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	e.mode = mode
	return null

## Märker tomma rör för en vätska ("" tar bort märkningen), så att en maskin med flera utflöden vet vart vad ska.
func fluid_mark(x: int, y: int, kind: String):
	var e = world.at(x, y)
	if e == null or not fluid_member(e):
		return B.t("That is not a pipe or a tank.")
	if kind != "" and not B.FLUIDS.has(kind):
		return B.t("Unknown liquid.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	for net in nets_at(e):
		if int(net.amount) > 0 and net.kind != kind:
			return B.t("There is liquid in the pipes. Empty them first.")
		net.kind = kind
	_fluid_store()
	return null

## Närmaste vattenruta i förhållande till pumpens mitt. Kontroll och sugslang använder samma ruta.
static func pump_intake(e: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	for y in range(e.y - 1, e.y + e.h + 1):
		for x in range(e.x - 1, e.x + e.w + 1):
			if terrain_at(x, y) == "vatten":
				var offset := Vector2(x + 0.5 - e.x - e.w * 0.5, y + 0.5 - e.y - e.h * 0.5)
				if best == Vector2.ZERO or offset.length_squared() < best.length_squared():
					best = offset
	return best

## Används före både placering och förhandsvisning. Bara den nya, lösa delen ändras.
func prepare_fluid(e: Dictionary, links: Array) -> String:
	if e.vt == "pump" and pump_intake(e) == Vector2.ZERO:
		return B.t("The water pump must stand at the edge of a lake.")
	if fluid_member(e):
		for link in links:
			var o: Dictionary = link.other
			if fluid_member(o) and o.fk != "":
				if e.fk != "" and e.fk != o.fk:
					return B.t("That would join pipes with different liquids. Empty one of them first.")
				e.fk = o.fk
	return ""

func _rebuild_fluids() -> void:
	_fluid_key = "%d:%d" % [world.get_instance_id(), world.fluid_rev]
	fluid_nets = []
	_fluid_active = []
	_fluid_ports.clear()
	var members := []
	for e in _catalog().fluids:
		if e.kind == "vatska":
			if fluid_member(e):
				e.fnet = -1
				members.append(e)
			if not fluid_member(e) or e.vt == "pump" or e.vt == "post":
				_fluid_active.append(e)
		elif e.kind == "power" and e.ptype == "biokraft":
			_fluid_active.append(e)
	for start in members:
		if int(start.fnet) >= 0:
			continue
		var idx := fluid_nets.size()
		var net := {"kind": "", "amount": 0, "cap": 0, "members": []}
		var queue := [start]
		start.fnet = idx
		while not queue.is_empty():
			var n: Dictionary = queue.pop_back()
			net.members.append(n)
			net.cap += int(B.FLUID_PARTS[n.vt].cap)
			net.amount += int(n.get("fl", 0))
			if net.kind == "" and n.get("fk", "") != "":
				net.kind = n.fk
			for link in world.fluid_links(n):
				var o: Dictionary = link.other
				if fluid_member(o) and int(o.fnet) < 0:
					o.fnet = idx
					queue.append(o)
		net.amount = mini(net.amount, net.cap)
		fluid_nets.append(net)
	# Kopplingarna ligger still tills nästa ombyggnad. Behåll referenser
	# till näten så att varje maskin ser vad den förra just har förbrukat.
	for e in _fluid_active:
		if not fluid_member(e) and Grid.has_pipe_port(e):
			_fluid_ports[e.id] = _adjacent_nets(e)

## Näten som `e` står intill (eller hör till).
func nets_at(e: Dictionary) -> Array:
	# Även när spelet är pausat kan rör ha byggts eller rivits sedan förra steget.
	_fluid_sync()
	return _connected_nets(e).duplicate()

## Inuti vätskesteget är näten redan uppdaterade. Ändra inte själva listan.
func _connected_nets(e: Dictionary) -> Array:
	if fluid_member(e):
		var net = _net_of(e)
		return [net] if net != null else []
	if _fluid_ports.has(e.get("id")) and is_same(world.at(e.x, e.y), e):
		return _fluid_ports[e.id]
	return _adjacent_nets(e)

func _adjacent_nets(e: Dictionary) -> Array:
	var out := []
	for link in world.fluid_links(e):
		var o: Dictionary = link.other
		if fluid_member(o) and int(o.fnet) >= 0 and int(o.fnet) < fluid_nets.size():
			var net: Dictionary = fluid_nets[int(o.fnet)]
			if not out.any(func(q): return is_same(q, net)):
				out.append(net)
	return out

## Ett nät intill `e` som har minst `n` liter av vätskan, eller null.
func _fluid_source(e: Dictionary, kind: String, n: int):
	for net in _connected_nets(e):
		if net.kind == kind and int(net.amount) >= n:
			return net
	return null

## Ett nät intill `e` som tar emot `n` liter av vätskan: helst ett som redan för den, annars ett omärkt.
func _fluid_dest(e: Dictionary, kind: String, n: int):
	var blank = null
	for net in _connected_nets(e):
		if int(net.cap) - int(net.amount) < n:
			continue
		if net.kind == kind:
			return net
		if net.kind == "" and blank == null:
			blank = net
	return blank

## Lägger fast råvara ur `from` i maskinen, så mycket som får plats. Returnerar antalet.
func _fluid_load(e: Dictionary, from: Dictionary) -> int:
	var moved := 0
	var solid: Dictionary = B.FLUID_PARTS[e.vt].get("solid", {})
	for it in solid:
		var k: int = mini(int(from.get(it, 0)), int(solid[it]) * 2 - int(e.buf.get(it, 0)))
		if k > 0:
			e.buf[it] = int(e.buf.get(it, 0)) + k
			from[it] = int(from[it]) - k
			if int(from[it]) <= 0:
				from.erase(it)
			moved += k
	return moved

## Lägger råvara ur ryggsäcken i vätskemaskinen på rutan. null om det gick.
func fluid_load(x: int, y: int):
	var e = world.at(x, y)
	if e == null or e.kind != "vatska" or B.FLUID_PARTS[e.vt].get("solid", {}).is_empty():
		return B.t("Nothing can be put in there by hand.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	if _fluid_load(e, store) == 0:
		var it: String = B.FLUID_PARTS[e.vt].solid.keys()[0]
		return B.t("The backpack has no %s.") % B.item_name(it).to_lower() if int(store.get(it, 0)) < 1 else B.t("It is full.")
	return null

## Tömmer hela nätet som delen hör till, och tar bort märkningen. null om det gick.
func fluid_flush(x: int, y: int):
	var e = world.at(x, y)
	if e == null or not fluid_member(e):
		return B.t("That is not a pipe or a tank.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	for net in nets_at(e):
		net.amount = 0
		net.kind = ""
	_fluid_store()
	log_event("fluid_flush")
	return null

func _fluid_sync() -> void:
	if _fluid_key != "%d:%d" % [world.get_instance_id(), world.fluid_rev]:
		_rebuild_fluids()

## Skriver tillbaka nätens mängd på delarna, i proportion till vad de rymmer.
func _fluid_store() -> void:
	for net in fluid_nets:
		# Samma mängd och märkning ger exakt samma fördelning.
		# Nya nät saknar dessa värden även om antalet liter är oförändrat.
		if net.get("stored_amount") == net.amount and net.get("stored_kind") == net.kind:
			continue
		net["stored_amount"] = net.amount
		net["stored_kind"] = net.kind
		var left: int = int(net.amount)
		for m in net.members:
			var share: int = int(net.amount) * int(B.FLUID_PARTS[m.vt].cap) / maxi(1, int(net.cap))
			m.fl = share
			m.fk = net.kind
			left -= share
		for m in net.members:
			if left <= 0:
				break
			var add: int = mini(left, int(B.FLUID_PARTS[m.vt].cap) - int(m.fl))
			m.fl = int(m.fl) + add
			left -= add

## Bäddarna som skördaren når.
func harvester_beds(e: Dictionary) -> Array:
	return odlingar().filter(func(b): return Grid.gap(e, b) <= B.HARVEST_RADIUS)

## Skördaren sköter en bädd i taget, i tur och ordning: skördar det som är moget och planterar skott i tomma
## platser. Är jorden utarmad myllar den ner ett skott. Barken lämnas på band och i lager intill.
func _tick_harvester(e: Dictionary) -> void:
	if not e.has("out"):
		e["out"] = {}
	_fluid_push(e)
	if (e.get("net", -1) < 0 and power_required()) or Grid.power_steps(e) <= 0:
		e.st = "nopower"
		return
	var held := 0
	for it in e.out:
		held += int(e.out[it])
	var room: int = B.HARVEST_OUT - held
	var have: int = int(e.buf.get("savskott", 0))
	var beds: Array = harvester_beds(e)
	var todo := []
	var ripe := false
	for b in beds:
		ripe = ripe or bed_ripe(b) > 0
		if (bed_ripe(b) > 0 and room >= B.BARK_YIELD) or (have > 0 and (bed_empty(b) > 0 or int(b.fert) < B.FERT_SLOW)):
			todo.append(b)
	if todo.is_empty():
		e.st = "full" if ripe and room < B.BARK_YIELD else "wait"
		e.prog = -1
		return
	e.st = "work"
	e.prog = int(e.prog) + 1
	if int(e.prog) < B.HARVEST_SECONDS:
		return
	e.prog = 0
	e["rr"] = int(e.get("rr", 0)) + 1
	var bed: Dictionary = todo[int(e.rr) % todo.size()]
	var cut := _bed_harvest(bed, e.out, room)
	var give: int = mini(have, bed_empty(bed) + (1 if int(bed.fert) < B.FERT_SLOW else 0))
	var hand := {"savskott": give} if give > 0 else {}
	var put: Array = _bed_plant(bed, hand)
	var used: int = give - int(hand.get("savskott", 0))
	if used > 0:
		e.buf["savskott"] = have - used
		if int(e.buf["savskott"]) <= 0:
			e.buf.erase("savskott")
	e.made = int(e.made) + cut
	if cut + int(put[0]) + int(put[1]) > 0:
		events.append({"kind": "bed_tended", "cell": Vector2i(bed.x, bed.y), "cut": cut, "planted": put[0], "mulch": put[1], "robot": true})
	_fluid_push(e)

func _tick_fluids() -> void:
	_fluid_sync()
	if fluid_nets.is_empty() and _fluid_active.is_empty():
		return
	for e in _fluid_active:
		if e.kind == "power":
			# biokraftverket fyller sin egen tank ur röret
			while int(e.fuel) < B.BIO_CAP:
				var src = _fluid_source(e, "biodrivmedel", 1)
				if src == null:
					break
				src.amount -= 1
				e.fuel += 1
			continue
		var d: Dictionary = B.FLUID_PARTS[e.vt]
		if e.vt == "pump":
			var net = _fluid_dest(e, "vatten", B.PUMP_RATE)
			if e.get("net", -1) < 0 and power_required():
				e.st = "nopower"
			elif net == null:
				e.st = "full"
			elif Grid.power_steps(e) > 0:
				net.amount += B.PUMP_RATE
				production.made("vatten", B.PUMP_RATE)
				net.kind = "vatten"
				e.st = "work"
			else:
				e.st = "nopower"
		elif e.vt == "post":
			e.st = "idle"
			var net = _fluid_source(e, "naring", 1)
			var rich: bool = net != null
			if net == null:
				net = _fluid_source(e, "vatten", 1)
			# vatten ges bara när jorden behöver det; näring också medan något växer, för då växer det fortare
			var thirsty := func(b): return Grid.gap(e, b) <= B.POST_RADIUS and (int(b.fert) < B.FERT_MAX or (rich and b.plots.any(func(p): return int(p) >= 0 and int(p) < B.GROW_TICKS)))
			if (tick_n / 20) % B.POST_EVERY != 0:
				e.st = "work" if net != null and odlingar().any(thirsty) else "idle"
				continue
			for bed in odlingar():
				if net == null or int(net.amount) < 1:
					break
				if thirsty.call(bed):
					net.amount -= 1
					production.used(net.kind)
					bed.fert = mini(B.FERT_MAX, int(bed.fert) + (B.NUTRIENT_FERT if rich else B.WATER_FERT))
					if rich:
						bed["nar"] = tick_n + B.POST_EVERY * 20 + 20
					e.st = "work"
		elif d.get("valve", false):
			# ventilen släpper fram det som ligger över gränsen i nätet bakom den, åt ett håll
			var rot: int = int(e.rot)
			var src = _net_of(world.at(e.x - Grid.DX[rot], e.y - Grid.DY[rot]))
			var dst = _net_of(world.at(e.x + Grid.DX[rot], e.y + Grid.DY[rot]))
			e.st = "idle"
			if src != null and dst != null and not is_same(src, dst) and src.kind != "" and (dst.kind == src.kind or dst.kind == ""):
				var lim: int = B.VALVE_MODES[clampi(int(e.get("mode", 0)), 0, B.VALVE_MODES.size() - 1)]
				var k: int = mini(mini(int(src.amount) - int(src.cap) * lim / 100, B.VALVE_RATE), int(dst.cap) - int(dst.amount))
				if k > 0:
					src.amount -= k
					dst.amount += k
					dst.kind = src.kind
					e.st = "work"
		elif d.get("harvest", false):
			_tick_harvester(e)
		else:
			var rc: Dictionary = Grid.fluid_recipe(e)
			if not e.has("out"):
				e["out"] = {}
			_fluid_push(e)
			if int(e.prog) < 0:
				var ok := true
				# Provlådan hör till stationen. Ta först ur den, sedan ur maskinens vanliga inlopp.
				var sample := mini(4, fieldwork.ore) if e.get("prototype") == "aluminium" else 0
				for it in rc.solid:
					ok = ok and int(e.buf.get(it, 0)) + sample >= int(rc.solid[it])
				for f in rc.ins:
					ok = ok and _fluid_source(e, f, int(rc.ins[f])) != null
				if not ok:
					e.st = "wait"
					continue
				for it in rc.solid:
					production.used(it, rc.solid[it])
					if sample > 0:
						fieldwork.ore -= sample
						e.sample_used = sample
					e.buf[it] = int(e.buf.get(it, 0)) - int(rc.solid[it]) + sample
					if int(e.buf[it]) <= 0:
						e.buf.erase(it)
				for f in rc.ins:
					production.used(f, rc.ins[f])
					_fluid_source(e, f, int(rc.ins[f])).amount -= int(rc.ins[f])
				e.prog = 0
			if int(e.prog) < int(rc.seconds):
				if e.get("net", -1) < 0 and power_required():
					e.st = "nopower"
					continue
				if Grid.power_steps(e) > 0:
					e.prog = int(e.prog) + 1
					e.st = "work"
				else:
					e.st = "nopower"
			if int(e.prog) >= int(rc.seconds):
				# allt som kommer ut måste få plats, annars står maskinen
				var plan = _fluid_plan(e, rc.outs)
				var items: Dictionary = rc.get("items", {})
				var held := 0
				for it in e.out:
					held += int(e.out[it])
				for it in items:
					held += int(items[it])
				if plan == null or (not items.is_empty() and held > B.FLUID_OUT_CAP):
					e.st = "full"
					continue
				for f in rc.outs:
					production.made(f, rc.outs[f])
					plan[f].amount += int(rc.outs[f])
					plan[f].kind = f
				for it in items:
					production.made(it, items[it])
					e.out[it] = int(e.out.get(it, 0)) + int(items[it])
				e.prog = -1
				e.made = int(e.made) + 1
				if e.has("prototype"):
					e.erase("sample_used")
					Trial.record(self, e)
				_fluid_push(e)
	_fluid_store()

# ---------- odling ----------
# En odlingsbädd har fyra platser. Ett skott växer till ett savträd, som skördas till bark. Skörden tär på
# jorden: under halv bördighet växer träden hälften så fort. Jorden återhämtar sig långsamt av sig själv,
# och fortare om skott myllas ner. Barken blir harts i pressen, och skott igen i plantskolan.

func odlingar() -> Array:
	return _catalog().beds

func harvesters() -> Array:
	return _catalog().fluids.filter(func(e): return e.get("vt") == "skordare")

func _bed_at(x: int, y: int):
	var e = world.at(x, y)
	return e if e != null and e.kind == "odling" else null

static func bed_ripe(e: Dictionary) -> int:
	return e.plots.filter(func(p): return int(p) >= B.GROW_TICKS).size()

static func bed_empty(e: Dictionary) -> int:
	return e.plots.filter(func(p): return int(p) < 0).size()

## Så många skott bädden kan ta emot just nu: tomma platser, och så mycket som jorden kan mylla ner.
static func bed_wants(e: Dictionary) -> int:
	return bed_empty(e) + (B.FERT_MAX - int(e.fert)) / B.FERT_COMPOST

## Skördar mogna träd, högst så många som barken får plats för. Returnerar antalet träd.
func _bed_harvest(e: Dictionary, into: Dictionary, room: int) -> int:
	var n := 0
	for i in e.plots.size():
		if int(e.plots[i]) >= B.GROW_TICKS and room >= B.BARK_YIELD:
			e.plots[i] = -1
			e.fert = maxi(0, int(e.fert) - B.FERT_HARVEST)
			into["savbark"] = int(into.get("savbark", 0)) + B.BARK_YIELD
			room -= B.BARK_YIELD
			n += 1
	if n > 0:
		production.made("savbark", n * B.BARK_YIELD)
	return n

## Planterar skott på tomma platser och myllar ner resten så länge jorden tar emot. Returnerar [planterade, myllade].
func _bed_plant(e: Dictionary, from: Dictionary, compost := true) -> Array:
	var have: int = int(from.get("savskott", 0))
	var planted := 0
	for i in e.plots.size():
		if int(e.plots[i]) < 0 and have > 0:
			e.plots[i] = 0
			have -= 1
			planted += 1
	var mulch: int = mini(have, (B.FERT_MAX - int(e.fert)) / B.FERT_COMPOST) if compost else 0
	e.fert = int(e.fert) + mulch * B.FERT_COMPOST
	have -= mulch
	if have > 0:
		from["savskott"] = have
	else:
		from.erase("savskott")
	if planted + mulch > 0:
		production.used("savskott", planted + mulch)
	return [planted, mulch]

## Sköter bädden för hand: skördar det som är moget och planterar skott ur ryggsäcken. null om något hände.
func tend(x: int, y: int):
	var e = _bed_at(x, y)
	if e == null:
		return B.t("That is not a planter bed.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var ripe := bed_ripe(e)
	var cut := _bed_harvest(e, store, bag_room("savbark"))
	var put: Array = _bed_plant(e, store, false)
	if cut + int(put[0]) + int(put[1]) == 0:
		if ripe > 0:
			return bag_full_text("savbark")
		if bed_empty(e) > 0:
			return B.t("You have no saplings. Fell a tree, or let a nursery make saplings from sap bark.")
		return B.t("Nothing is ripe yet.")
	last_action_ms = play_ms
	events.append({"kind": "bed_tended", "cell": Vector2i(e.x, e.y), "cut": cut, "planted": put[0], "mulch": put[1]})
	log_event("tend", {"cut": cut, "planted": put[0], "mulch": put[1]})
	return null

## Vid handplantering sparas resterande skott till nästa bädd.
func mulch_bed(x: int, y: int):
	var e = _bed_at(x, y)
	if e == null:
		return B.t("That is not a planter bed.")
	if not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	var n := mini(B.BED_PLOTS, (B.FERT_MAX - int(e.fert)) / B.FERT_COMPOST)
	if n == 0:
		return B.t("This soil is already fertile.")
	n = mini(n, int(store.get("savskott", 0)))
	if n == 0:
		return B.t("You have no saplings. Fell a tree, or let a nursery make saplings from sap bark.")
	e.fert += n * B.FERT_COMPOST
	store.savskott -= n
	if store.savskott == 0:
		store.erase("savskott")
	production.used("savskott", n)
	last_action_ms = play_ms
	events.append({"kind":"bed_tended", "cell":Vector2i(e.x, e.y), "mulch":n})
	log_event("tend", {"cut":0, "planted":0, "mulch":n})
	return null

func _tick_beds() -> void:
	for e in odlingar():
		e.fert = mini(B.FERT_MAX, int(e.fert) + B.FERT_REGEN)
		var grow: int = 20 if int(e.fert) >= B.FERT_SLOW else 10
		if int(e.get("nar", 0)) > tick_n:
			grow *= 2 # näring ur bevattnaren: dubbel växtfart
		for i in e.plots.size():
			var p: int = int(e.plots[i])
			if p >= 0 and p < B.GROW_TICKS:
				e.plots[i] = mini(B.GROW_TICKS, p + grow)

func _robot_tree_ok(c: Vector2i) -> bool:
	return tree_at(c.x, c.y) != "" and world.at(c.x, c.y) == null and ore_at(c.x, c.y) == null

## Fasta sökordningar. Välj i första hand malm på samma rad vid lika avstånd.
static var _resource_offsets := {}

static func _offsets(trees: bool) -> Array:
	if not _resource_offsets.has(trees):
		var radius := B.ROBOT_TREE_SEEK if trees else B.ROBOT_SEEK
		var offsets := []
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var v := Vector2i(dx, dy)
				if not trees or v.length_squared() <= radius * radius:
					offsets.append(v)
		offsets.sort_custom(func(a, b):
			if a.length_squared() != b.length_squared():
				return a.length_squared() < b.length_squared()
			return a < b if absi(a.y) == absi(b.y) else absi(a.y) < absi(b.y))
		_resource_offsets[trees] = offsets
	return _resource_offsets[trees]

func _robot_find_tree(from: Vector2i, busy := {}):
	for delta in _offsets(true):
		var c: Vector2i = from + delta
		if not busy.has(c) and _robot_tree_ok(c):
			return c
	return null

## Behåll ett påbörjat arbete. Sök först en egen ruta, dela bara den sista fyndigheten.
func _robot_target(r: Dictionary, ch: Dictionary, st: Dictionary) -> bool:
	var tree_job: bool = st.k == "chop"
	var blocked = null
	if r.state == "no_path" and r.get("route", {}).get("retry", 0) <= tick_n:
		blocked = r.tc
	if blocked == null and r.tc != null and (_robot_tree_ok(r.tc) if tree_job else _robot_ore_ok(r.tc, st.it)):
		return true
	if r.get("seek_work", 0) > tick_n:
		return false
	var busy := {}
	for other in robots:
		if other.tc != null and other.id != r.id and other.state != "no_path":
			busy[other.tc] = true
	if blocked != null:
		busy[blocked] = true
	r.prog = 0
	r.erase("route")
	if tree_job:
		r.tc = _robot_find_tree(st.c, busy)
		if r.tc == null and blocked != null and _robot_tree_ok(blocked):
			r.tc = blocked
	else:
		var shared = null
		r.tc = null
		for delta in _offsets(false):
			var cell: Vector2i = st.c + delta
			if _robot_ore_ok(cell, st.it):
				if not busy.has(cell):
					r.tc = cell
					break
				if shared == null:
					shared = cell
		if r.tc == null:
			r.tc = shared
	if r.tc != null:
		return true
	r.state = "notree" if tree_job else "empty"
	_robot_next(r, ch)
	if ch.steps.size() == 1:
		r["seek_work"] = tick_n + B.TPS
	return false

func _robot_full(r: Dictionary) -> void:
	r.tc = null
	r.erase("route")
	if r.get("seek", 0) > tick_n:
		return
	_seek_drop(r, Vector2(r.x, r.y))

## En blandad last kan behöva delas upp, till exempel ved och skott.
## Pröva även nästa vara om den första saknar ett tillåtet lager.
func _seek_drop(r: Dictionary, origin: Vector2, nearby := false) -> void:
	r.erase("route")
	r.prog = 0
	if r.get("seek", 0) > tick_n:
		return
	for it in r.carry:
		var dep = _nearest_depot(origin, it, B.OVERFLOW_RANGE if nearby else INF)
		if dep != null:
			r["dump"] = Vector2i(dep.x, dep.y)
			r.state = "dump"
			return
	r["seek"] = tick_n + B.TPS
	if not nearby:
		r.state = "nolager"
		if not depots().is_empty() and not depots().any(func(e): return _accepts_cargo(e, r.carry)):
			r.state = "filtered"

static func _accepts_cargo(e: Dictionary, cargo: Dictionary) -> bool:
	var rule: String = e.get("drop_filter", "")
	return rule == "" or cargo.has(rule)

## Lärlingens steg vid ett träd: fäller det visade trädet, eller närmaste som står kvar, och bär ved och skott.
## När famnen är full går den till närmaste lager, precis som när den bryter malm.
func _robot_chop(r: Dictionary, ch: Dictionary, st: Dictionary, spd: float, quick: int) -> void:
	if carried(r) >= robot_carry_max():
		_robot_full(r)
		return
	if not _robot_target(r, ch, st):
		return
	var c: Vector2i = r.tc
	# står på samma sida om trädet som du stod om det visade
	var off2: Vector2 = st.p - Vector2(st.c.x + 0.5, st.c.y + 0.5)
	var stand := Vector2(c.x + 0.5, c.y + 0.5) + (off2.normalized() if off2.length() > 0.01 else Vector2(0, 1)) * 0.9
	if not RobotPath.walk(self, r, stand, c, spd, "walk"):
		return
	r.prog = int(r.prog) + 1
	r.state = "chop"
	if int(r.prog) % (B.ROBOT_MINE_TICKS / quick) != 0:
		return
	var size := tree_at(c.x, c.y)
	if int(r.prog) / (B.ROBOT_MINE_TICKS / quick) < int(B.CHOP_HITS[size]):
		events.append({"kind": "chopped", "cell": c, "robot": true})
		return
	r.prog = 0
	chop_hits.erase(c)
	felled[c] = tick_n
	var w: int = B.WOOD_YIELD[size]
	r.carry["ved"] = int(r.carry.get("ved", 0)) + w
	r.carry["savskott"] = int(r.carry.get("savskott", 0)) + 1
	discoveries["ved"] = true
	discoveries["savskott"] = true
	production.made("ved", w)
	production.made("savskott")
	events.append({"kind": "tree_fell", "cell": c, "big": size == "big", "n": w, "skott": 1, "from": Vector2(r.x, r.y), "robot": true})
	r.tc = null
	r.n = int(r.n) + 1
	if int(r.n) >= int(st.n):
		_robot_next(r, ch)

## Lärlingens steg vid en bädd: hämtar skott i ett lager om bädden behöver, planterar, skördar, och går
## vidare till nästa steg när den har bark i famnen. Annars väntar den på att träden ska mogna.
func _robot_tend(r: Dictionary, ch: Dictionary, c: Vector2i, stand: Vector2, spd: float, quick: int) -> void:
	var bed = _bed_at(c.x, c.y)
	if bed == null:
		r.state = "empty" # bädden är riven: går vidare
		_robot_next(r, ch)
		return
	# när inte ens ett träds bark får plats i famnen, och inget finns att plantera: till närmaste lager,
	# som vid bryta och fälla. (Nio bark av tio räknas alltså som fullt, eftersom ett träd ger tre.)
	if carried(r) > 0 and robot_carry_max() - carried(r) < B.BARK_YIELD and int(r.carry.get("savskott", 0)) == 0:
		_robot_full(r)
		return
	var cap := robot_carry_max()
	var want: int = mini(bed_wants(bed), cap - carried(r))
	if want > 0 and int(r.carry.get("savskott", 0)) == 0:
		var dep = _depot_with(Vector2(bed.x + 1.5, bed.y + 1.5), {"savskott": 1})
		if dep != null and Grid.storage_center(dep).distance_to(Vector2(bed.x + 1.5, bed.y + 1.5)) <= B.HAUL_RANGE:
			var cen := Grid.storage_center(dep)
			if not RobotPath.walk(self, r, cen, Vector2i(dep.x, dep.y), spd, "fetch"):
				return
			var take: int = mini(want, Grid.stock_free(dep, "savskott"))
			Grid.inv_add(dep, "savskott", -take)
			if take > 0:
				Grid.note_draw(dep, "savskott", "Apprentice")
			r.carry["savskott"] = take
			r.prog = 0
			return
	if not RobotPath.walk(self, r, stand, c, spd, "walk"):
		return
	r.prog = int(r.prog) + 1
	r.state = "tend" if bed_ripe(bed) > 0 or (bed_wants(bed) > 0 and r.carry.has("savskott")) else "grow"
	if int(r.prog) < B.ROBOT_ACT_TICKS / quick:
		return
	r.prog = 0
	var put: Array = _bed_plant(bed, r.carry)
	var cut := _bed_harvest(bed, r.carry, cap - carried(r))
	if cut + int(put[0]) + int(put[1]) > 0:
		events.append({"kind": "bed_tended", "cell": c, "cut": cut, "planted": put[0], "mulch": put[1], "robot": true})
	if cut > 0:
		_robot_next(r, ch)

# ---------- ihopkopplade lager ----------
# Ett lager kan önska sig ett antal av en vara. Lediga lärlingar bär dit det som fattas från andra lager
# inom räckvidd. Ett lager utan önskemål för varan lämnar ifrån sig allt; ett lager med önskemål bara det
# som ligger över. Byggplatser går före.

func hub_name(x: int, y: int, title: String):
	var d = _depot_at(x, y)
	if d == null or not d.has("hub"):
		return B.t("That is not a storage.")
	var clean := title.replace("\n", " ").replace("\r", " ").replace("\t", " ").replace("[", "(").replace("]", ")").strip_edges().left(20)
	if clean == "":
		d.erase("title")
	else:
		d.title = clean
	return null

static func _valid_output(lane: int, item: String, rate: int) -> bool:
	return lane in [0, 1] and (item == "" or item == "off" or item in B.ITEMS) and rate in B.DEPOT_RATES

func hub_output(x: int, y: int, lane: int, item: String, rate: int):
	var e = _depot_at(x, y)
	if e == null or not e.has("hub") or not _valid_output(lane, item, rate):
		return B.t("Invalid warehouse output.")
	var out: Dictionary = e.lanes[lane]
	if out.item != item or out.per_min != rate:
		if out.item != item:
			world.output_rev += 1
		out.item = item
		out.per_min = rate
		out.cooldown = 0
		out.erase("rate_rest")
	return null

## Dosera ut varorna på bandet mellan två transporter. Vanliga lager är obegränsade.
func lager_rate(x: int, y: int, per_min: int):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if e.has("hub") or not per_min in B.DEPOT_RATES:
		return B.t("Unknown output rate.")
	if int(e.get("per_min", 0)) != per_min:
		e["per_min"] = per_min
		e["cooldown"] = 0
		e.erase("rate_rest")
	return null

## Bara lärlingarnas inleveranser. Terminalen, band och manuella flyttar har egna regler.
static func _valid_lager_filter(item: String) -> bool:
	return item == "" or item == "off" or item in B.ITEMS

static func accepts_drop(e: Dictionary, item: String) -> bool:
	var rule: String = e.get("drop_filter", "")
	return rule == "" or rule == item

func lager_filter(x: int, y: int, item: String):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if not _valid_lager_filter(item):
		return B.t("Invalid apprentice filter.")
	if item == "":
		e.erase("drop_filter")
	else:
		e.drop_filter = item
	# Släpp bokningen direkt så att t.ex. en distributionsbil kan ta behovet.
	for r in robots:
		var h = r.get("haul")
		if h != null and h.to == Vector2i(e.x, e.y) and not accepts_drop(e, h.it):
			_finish_haul(r, _depot_at(h.from.x, h.from.y))
		if r.state in ["filtered", "nolager", "wait"]:
			r.erase("seek")
	return null

func pack_van():
	return pack_vans.get(cmd_from if cmd_from != null else garage)

func buy_pack_van():
	return PackVan.build(self, cmd_from if cmd_from != null else garage)

func pack_need(item: String, n: int):
	var v = pack_van()
	return PackVan.set_need(v, item, n) if v != null else B.t("Build a supply van first.")

func pack_command(action: String):
	var v = pack_van()
	if v == null:
		return B.t("Build a supply van first.")
	if action == "reroute":
		return pack_driver.recalculate(self, v)
	PackVan.command(v, action)
	return null

func pack_take(item: String, n: int):
	var v = pack_van()
	return PackVan.take(self, v, item, n) if v != null else B.t("Build a supply van first.")

## Värden uppdaterar mötesplatsen i samma steg för alla spelare.
func pack_track(online: bool) -> void:
	var v = pack_van()
	if v != null:
		v.online = online
		v.meet = player

func distribution_link(home: int, dest: int, kind: String, vehicle_id: int, path: PackedVector2Array):
	return Distribution.connect_stores(self, home, dest, kind, vehicle_id, path)

## Bara typen och fordonsnumret skickas över nätet. Planera på samma
## simulationstick hos alla spelare, även om kartan varit öppen en stund.
func reroute(fleet: String, id: int):
	var v = carrier_by_id(id) if fleet == "line" else Distribution.vehicle(self, id)
	if v == null or (fleet == "line" and not v.has("truck")):
		return B.t("The vehicle is no longer driving to this stop.")
	if fleet == "line" and not is_same(v.owner, cmd_from if cmd_car_no > 0 else garage):
		return B.t("Only the owner can reroute this truck.")
	return Road.reroute(self, v, preload("res://scripts/delivery_path.gd").new())

func distribution_remove(id: int, stop: int):
	return Distribution.remove(self, id, stop)

func supply_rule(id: int, rule: String, key: String, active: bool):
	var e = Distribution.depot(self, id)
	if e == null or rule not in ["urgent", "disabled_supply"]:
		return B.t("That is not a storage.")
	if not e.has(rule):
		e[rule] = []
	e[rule].erase(key)
	if active:
		e[rule].append(key)
	return null

## Tak för band in, inte för transporter eller uttag. Använd id så att ett
## fördröjt kommando aldrig hamnar på ett nytt lager på samma ruta.
func lager_fill(id: int, item: String, n: int):
	var e = world.find_id(id)
	if e == null or e.kind != "sink" or e.role != "depot":
		return B.t("That is not a storage.")
	if item not in B.ITEMS or n < 0 or n > Grid.storage_slots(e) * B.STACK:
		return B.t("Invalid belt target.")
	if n > 0:
		if not e.has("fill_to"):
			e["fill_to"] = {}
		e.fill_to[item] = n
	elif e.has("fill_to"):
		e.fill_to.erase(item)
		if e.fill_to.is_empty():
			e.erase("fill_to")
	return null

## Frivilligt skydd för alla automatiska uttag, oberoende av behov och terminal.
func lager_minimum(x: int, y: int, item: String, n: int):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if item not in B.ITEMS or n < 0 or n > Grid.storage_slots(e) * B.STACK:
		return B.t("Invalid minimum stock.")
	if n == 0:
		e.get("minimum", {}).erase(item)
		if e.get("minimum", {}).is_empty():
			e.erase("minimum")
	else:
		if not e.has("minimum"):
			e["minimum"] = {}
		e.minimum[item] = n
	return null

## Ett negativt antal tar bort önskemålet.
func lager_want(x: int, y: int, item: String, n: int):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if not e.has("want"):
		e["want"] = {}
	if n < 0:
		e.want.erase(item)
		e.get("urgent", []).erase(item)
	else:
		e.want[item] = mini(n, Grid.storage_slots(e) * B.STACK)
	if e.get("keep", {}).has(item) and n <= int(e.keep[item]):
		_clear_keep(e, item)
	log_event("lager_want", {"item": item, "n": n})
	return null

## Utan ett eget värde följer skyddet alltid målet, även i äldre sparningar.
func lager_keep(x: int, y: int, item: String, n: int):
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	var goal: int = e.get("want", {}).get(item, -1)
	if item not in B.ITEMS or n < 0 or n > goal:
		return B.t("Invalid minimum stock.")
	if n == goal:
		_clear_keep(e, item)
	else:
		if not e.has("keep"):
			e["keep"] = {}
		e.keep[item] = n
	return null

static func _clear_keep(e: Dictionary, item: String) -> void:
	e.get("keep", {}).erase(item)
	if e.get("keep", {}).is_empty():
		e.erase("keep")

## Summan av varje vara över alla lager.
func stock_totals() -> Dictionary:
	var out := {}
	for e in depots():
		var inv: Dictionary = e.get("inv", {})
		for it in inv:
			out[it] = int(out.get(it, 0)) + int(inv[it])
	return out

## Lagren som har varan.
func depots_with(item: String) -> Array:
	return depots().filter(func(e): return int(e.get("inv", {}).get(item, 0)) > 0)

## Reglerna avser samma varor. Ett lägsta saldo på 20 och ett behov på 10 skyddar 20.
static func haul_limit(e: Dictionary, item: String) -> int:
	var reserve: int = e.terminal.reserve if e.has("terminal") and e.terminal.item == item else 0
	var keep: int = e.get("keep", {}).get(item, e.get("want", {}).get(item, 0))
	return maxi(reserve, maxi(int(e.get("minimum", {}).get(item, 0)), keep))

## Så mycket av varan lagret kan lämna ifrån sig, utöver det som lärlingar redan är på väg att hämta.
func haul_spare(e: Dictionary, item: String, except = null) -> int:
	var out: int = int(e.get("inv", {}).get(item, 0)) - haul_limit(e, item)
	out -= Distribution.reserved(self, e, item)
	for owner in pack_vans:
		var v: Dictionary = pack_vans[owner]
		if v.to == e.id and not is_same(v, except):
			out -= int(v.booking.get(item, 0))
	var at := Vector2i(e.x, e.y)
	for r in robots:
		var h = r.get("haul")
		if h != null and not is_same(h, except) and not h.got and h.from == at and h.it == item:
			out -= int(h.n)
	return out

## Två buffertar får hjälpa varandra upp till skyddat saldo. Därutöver
## skickar de bara överskott över hela målet, annars pendlar samma last.
func haul_offer(src: Dictionary, dst: Dictionary, item: String, except = null) -> int:
	var spare := haul_spare(src, item, except)
	if spare <= 0 or not src.get("keep", {}).has(item) or not dst.get("keep", {}).has(item):
		return spare
	var extra := spare - maxi(0, int(src.want[item]) - haul_limit(src, item))
	var gap := haul_limit(dst, item) - int(dst.get("inv", {}).get(item, 0)) - haul_incoming(dst, item, except)
	return mini(spare, maxi(0, maxi(extra, gap)))

## Vad andra lager i cirkeln kan avvara. Önskemål och pågående
## hämtningar är redan avdragna. Bara den öppna lagerpanelen frågar.
func nearby_surplus(target: Dictionary) -> Dictionary:
	var center := Grid.storage_center(target)
	var out := {}
	for src in depots():
		if is_same(src, target) or center.distance_to(Grid.storage_center(src)) > B.HAUL_RANGE:
			continue
		for it in src.get("inv", {}):
			var spare := haul_offer(src, target, it)
			if spare > 0:
				out[it] = int(out.get(it, 0)) + spare
	return out

## Både bokningar hos avsändaren och verklig last räknas, en gång vardera.
func haul_incoming(e: Dictionary, item: String, except = null) -> int:
	var n := 0 if e.get("kind") == "workbench" else Distribution.incoming(self, e, item)
	var at := Vector2i(e.x,e.y)
	for r in robots:
		var h = r.get("haul")
		if h != null and not is_same(h,except) and h.to == at and h.it == item:
			n += int(h.n)
	return n

## Återstående behov begränsas av de buntar som får plats efter alla bokningar.
func haul_short(e: Dictionary, item: String, except = null) -> int:
	if e.get("kind") == "workbench":
		return maxi(0, workshop_missing(item) - haul_incoming(e, item, except)) if workshop_haul else 0
	var w: int = int(e.get("want", {}).get(item, 0))
	if w <= 0:
		return 0
	var out: int = w - int(e.get("inv", {}).get(item, 0)) - haul_incoming(e, item, except)
	return mini(out, Distribution.room(self, e, item, except)) if out > 0 else 0

## Vad som händer med ett önskemål: hur många lärlingar som är på väg med varan och hur mycket de bär,
## och annars varför ingen kommer ("ok" fullt upp, "full" ingen plats, "nosource" inget överskott,
## "far" för långt till närmaste överskott, "noidle" ingen lärling utan syssla, "wait" de lediga har annat för sig).
func haul_status(e: Dictionary, item: String) -> Dictionary:
	var at := Vector2i(e.x, e.y)
	var coming := 0
	var workshop_target: bool = e.get("kind") == "workbench"
	var amount := 0 if workshop_target else Distribution.incoming(self, e, item)
	var by_vehicle := amount
	var blocked := 0
	var waiting := 0
	for r in robots:
		var h = r.get("haul")
		if h != null and h.to == at and h.it == item:
			if r.state == "no_path":
				blocked = int(r.id)
				continue
			coming += 1
			amount += int(h.n)
		var miss: Dictionary = r.get("missed_pickup", {})
		if miss.get("until", 0) > tick_n and miss.to == at and miss.it == item:
			waiting = int(r.id)
	var why := ""
	if blocked > 0:
		return {"coming":coming, "amount":amount, "why":"no_path", "robot":blocked}
	if by_vehicle > 0:
		return {"coming":coming, "amount":amount, "why":"vehicle", "vehicles":by_vehicle}
	if coming == 0:
		var dp := Grid.storage_center(e)
		var needs: int = workshop_missing(item) if workshop_target else int(e.get("want", {}).get(item, 0)) - int(e.get("inv", {}).get(item, 0))
		if needs <= 0:
			why = "ok"
		elif not workshop_target and Grid.inv_room(e, item) <= 0:
			why = "full"
		elif not Distribution.enabled(e, "walk"):
			why = "vehicles_only"
		elif not accepts_drop(e, item):
			why = "filtered"
		else:
			var nearest := INF
			var protected_at := INF
			var protected_by := {}
			for source in depots():
				if is_same(source, e):
					continue
				var distance := Grid.storage_center(source).distance_to(dp)
				if distance < nearest and haul_offer(source, e, item) > 0:
					nearest = distance
					if nearest <= B.HAUL_RANGE:
						break
				elif distance <= B.HAUL_RANGE and distance < protected_at:
					var held: int = source.get("minimum", {}).get(item, 0)
					var stock: int = source.get("inv", {}).get(item, 0)
					if stock > 0 and held >= stock and held == haul_limit(source, item):
						protected_at = distance
						protected_by = {"coming":0, "amount":0, "why":"minimum", "item":item, "x":source.x, "y":source.y, "limit":held}
			if nearest > B.HAUL_RANGE and not protected_by.is_empty():
				return protected_by
			if nearest == INF:
				why = "nosource"
			elif nearest > B.HAUL_RANGE:
				return {"coming":0, "amount":0, "why":"far", "distance":nearest}
			elif waiting > 0:
				return {"coming":0, "amount":0, "why":"no_path", "robot":waiting}
			elif not robots.any(func(r): return str(r.get("chore", "")) == ""):
				why = "noidle"
			else:
				why = "wait"
	return {"coming": coming, "amount": amount, "why": why}

## Den flytt som ger kortast väg för lärlingen, eller null om inget lager saknar något som ett annat har över.
func _find_haul(r: Dictionary):
	var here := Vector2(r.x, r.y)
	var best = null
	var bd := 1e18
	var cap := robot_carry_max()
	var groups := _catalog()
	var sources: Array = groups.depots
	var centers: PackedVector2Array = groups.centers
	# Bevara lagrens turordning vid lika avstånd. Sök bara bland varor som
	# lärlingen kan gå och hämta nu. Nästa lärling kan redan ha andra saldon.
	var by_item := {}
	var retry: Dictionary = r.get("retry_pickup", {})
	for i in sources.size():
		if here.distance_to(centers[i]) > B.HAUL_RANGE:
			continue
		var src: Dictionary = sources[i]
		if retry.get(src.id, 0) > tick_n:
			continue
		for it in src.get("inv", {}):
			if not by_item.has(it):
				by_item[it] = []
			by_item[it].append(i)
	if by_item.is_empty():
		return null
	var targets := sources
	# Verkstaden är bara ett mål. Den får aldrig ingå i lagersaldot för byggen.
	if workshop_haul and research_active != "" and not targets.is_empty():
		targets = targets + [workbench()]
	for d in targets:
		var want: Dictionary = research_cost(research_active) if d.kind == "workbench" else d.get("want", {})
		if want.is_empty() or not Distribution.enabled(d, "walk"):
			continue
		var dp := Grid.storage_center(d)
		for it in want:
			if d.kind != "workbench" and d.has("inv") and int(d.inv.get(it, 0)) >= int(want[it]):
				continue
			if not by_item.has(it) or not accepts_drop(d, it):
				continue
			var short := -1
			var bias := -1000.0 if Distribution.priority(d, it) else 0.0
			for i: int in by_item[it]:
				var src: Dictionary = sources[i]
				if is_same(src, d):
					continue
				var sp := centers[i]
				var leg := sp.distance_to(dp)
				var walk := here.distance_to(sp)
				if leg > B.HAUL_RANGE or walk + leg + bias >= bd:
					continue
				# Räkna av bokningar och kontrollera plats först när båda
				# sträckorna fungerar, högst en gång per behov.
				if short < 0:
					short = haul_short(d, it)
					if short <= 0:
						break
				var spare := haul_offer(src, d, it)
				if spare <= 0:
					continue
				bd = walk + leg + bias
				best = {"from": Vector2i(src.x, src.y), "to": Vector2i(d.x, d.y), "it": it, "n": mini(mini(short, spare), cap), "got": false}
	return best

## En ledig lärling utan bygge flyttar varor mellan lager. Sant om den har något att göra.
func _tick_hauler(r: Dictionary, spd: float, quick: int) -> bool:
	var h = r.get("haul")
	if h == null:
		if carried(r) > 0 or (tick_n + int(r.id)) % 10 != 0:
			return false
		if r.has("retry_pickup"):
			for id in r.retry_pickup.keys():
				if r.retry_pickup[id] <= tick_n:
					r.retry_pickup.erase(id)
			if r.retry_pickup.is_empty():
				r.erase("retry_pickup")
				r.erase("missed_pickup")
		h = _find_haul(r)
		if h == null:
			return false
		r["haul"] = h
		r.prog = 0
	var src = _depot_at(h.from.x, h.from.y)
	var dst = workbench() if h.to == B.WORKBENCH_POS else _depot_at(h.to.x, h.to.y)
	if dst == null or (not h.got and src == null) or not accepts_drop(dst, h.it):
		_finish_haul(r, src)
		return false
	var e: Dictionary = dst if h.got else src
	var cen := Grid.storage_center(e)
	r.state = "haul" if h.got else "fetch"
	if not RobotPath.walk(self, r, cen, Vector2i(e.x, e.y), spd, r.state):
		# Släpp den tomma bokningen direkt så att en annan lärling kan
		# ta över. Last som redan hämtats stannar hos sin bärare.
		if r.state == "no_path" and h.got and haul_short(dst, h.it, h) <= 0:
			_finish_haul(r, src)
			return false
		if r.state == "no_path" and not h.got:
			if not r.has("retry_pickup"):
				r["retry_pickup"] = {}
			var retry := tick_n + 5 * B.TPS
			r.retry_pickup[src.id] = retry
			r["missed_pickup"] = {"until":retry, "to":h.to, "it":h.it}
			_finish_haul(r, src)
			return false
		return true
	r.prog = int(r.prog) + 1
	if int(r.prog) < B.ROBOT_ACT_TICKS / quick:
		return true
	r.prog = 0
	r.erase("route")
	# Lagren kan ha fyllts eller fått nya önskemål under promenaden.
	if not h.got:
		var take := mini(int(h.n), mini(haul_offer(src, dst, h.it, h), haul_short(dst, h.it, h)))
		if take <= 0:
			r["haul"] = null # någon annan hann ta det
			return false
		Grid.inv_add(src, h.it, -take)
		Grid.note_draw(src, h.it, "Workshop" if dst.kind == "workbench" else "Apprentice")
		r.carry[h.it] = int(r.carry.get(h.it, 0)) + take
		h.n = take
		h.got = true
		return true
	var k := mini(int(r.carry.get(h.it, 0)), haul_short(dst, h.it, h))
	if k > 0:
		if dst.kind == "workbench":
			workshop[h.it] = int(workshop.get(h.it, 0)) + k
		else:
			Grid.inv_add(dst, h.it, k)
		if k == B.ROBOT_CARRY:
			Ideas.record(self, r, "sele")
		r.carry[h.it] = int(r.carry[h.it]) - k
		if int(r.carry[h.it]) <= 0:
			r.carry.erase(h.it)
	_finish_haul(r, src)
	return true

## Lägg tillbaka en rest vid källan om den tar emot varan. Annars söker
## lärlingen ett nytt lager med lasten kvar när den blir ledig.
func _finish_haul(r: Dictionary, src) -> void:
	var h: Dictionary = r.haul
	if h.got and carried(r) > 0 and src != null and accepts_drop(src, h.it) and Grid.inv_room(src, h.it) > 0:
		r["dump"] = h.from
	r["haul"] = null
	r.prog = 0
	r.erase("route")

## Föredra lager som har minst en öppen sida. Om alla är inbyggda
## visas det närmaste så att spelaren ser var en väg behöver öppnas.
func _nearest_depot(from: Vector2, item: String, distance_limit := INF):
	var best = null
	var closed = null
	var bd := INF
	for e in depots():
		if accepts_drop(e, item) and Grid.inv_room(e, item) > 0:
			var d := from.distance_squared_to(Grid.storage_center(e))
			if d <= distance_limit * distance_limit and d < bd:
				if not RobotPath.open_side(self, Vector2i(e.x, e.y), Vector2i(e.w, e.h)):
					if closed == null or d < from.distance_squared_to(Grid.storage_center(closed)):
						closed = e
					continue
				bd = d
				best = e
	return best if best != null else closed

# ---------- lärlingar ----------
# En lärling är en robot som upprepar en syssla. Sysslan visar man för hand: det man själv gör medan
# lärlingen tittar blir stegen. Flera lärlingar kan dela en syssla, och visar man om den ändras alla.

func robot_by_id(id: int):
	for r in robots:
		if int(r.id) == id:
			return r
	return null

func chore_by_id(id: String):
	for c in chores:
		if c.id == id:
			return c
	return null

func chore_users(id: String) -> int:
	return robots.filter(func(r): return r.chore == id).size()

func buy_robot(x: int, y: int):
	if not has_unlock("robot"):
		return B.t("Research Apprentice first (F).")
	var ground := ground_error(x, y, 1, 1, lunar)
	if ground != "":
		return ground
	if not in_reach(x, y):
		return B.t("Too far away – go closer.")
	if robots.size() >= B.ROBOT_MAX:
		return B.t("You can have at most %d apprentices.") % B.ROBOT_MAX
	var payment := try_pay(B.ROBOT_COST)
	if payment != "":
		return payment
	robots.append({"id": next_robot_id, "x": x + 0.5, "y": y + 0.5, "chore": "", "step": 0, "prog": 0, "n": 0, "tc": null, "state": "idle", "carry": {}})
	next_robot_id += 1
	log_event("robot_built")
	events.append({"kind": "robot_built"})
	return null

func scrap_robot(id: int):
	var r = robot_by_id(id)
	if r == null:
		return B.t("The apprentice doesn't exist.")
	_reset_robot(r)
	robots.erase(r)
	refund(B.ROBOT_COST)
	return null

## Det lärlingen bär läggs i ryggsäcken (när sysslan byts eller lärlingen skrotas).
func _robot_drop(r: Dictionary) -> void:
	var carry: Dictionary = r.get("carry", {})
	for it in carry:
		store[it] = int(store.get(it, 0)) + int(carry[it])
	r["carry"] = {}

static func carried(r: Dictionary) -> int:
	var n := 0
	var carry: Dictionary = r.get("carry", {})
	for it in carry:
		n += int(carry[it])
	return n

func robot_carry_max() -> int:
	return int(fx("robot_carry", B.ROBOT_CARRY))

func _reset_robot(r: Dictionary) -> void:
	for q in sites:
		if q.by == r.id:
			q.by = 0
	_robot_drop(r)
	r.step = 0
	r.prog = 0
	r.n = 0
	r.tc = null
	r["dump"] = null
	r["haul"] = null
	r.erase("route")
	r.erase("seek")
	r.erase("seek_work")
	r.erase("shortage")
	r.state = "idle"

## De pausade får också de nya stegen när de återgår till en delad syssla.
func chore_members(id: String) -> Array:
	var members := []
	if id != "":
		for r in robots:
			if r.chore == id or r.get("paused_chore", "") == id:
				members.append(r.id)
	return members

func forget_chore(id: String):
	var ch = chore_by_id(id)
	if ch == null:
		return B.t("The chore doesn't exist.")
	if not chore_members(id).is_empty():
		return B.t("An apprentice still uses this chore.")
	chores.erase(ch)
	return null

## Lärlingen får stegen som sin syssla. Har den redan en syssla skrivs den över, för alla som delar den.
func teach_robot(id: int, steps: Array):
	var r = robot_by_id(id)
	if r == null:
		return B.t("The apprentice doesn't exist.")
	var clean := []
	for st in steps:
		if st.k == "mine":
			var it = ore.get(st.c, null)
			if it != null:
				clean.append({"k": "mine", "c": st.c, "p": st.p, "n": int(st.n), "it": it})
		elif st.k == "feed":
			clean.append({"k": "feed", "c": st.c, "p": st.p})
		elif st.k == "chop":
			if plant_kind(st.c.x, st.c.y) in TREE_KINDS:
				clean.append({"k": "chop", "c": st.c, "p": st.p, "n": int(st.n)})
		elif st.k == "tend":
			var bed = _bed_at(st.c.x, st.c.y)
			if bed != null:
				clean.append({"k": "tend", "c": Vector2i(bed.x, bed.y), "p": st.p})
		else:
			clean.append({"k": "coal", "c": st.c, "p": st.p})
	if clean.is_empty():
		return B.t("You showed nothing. Mine ore, fell a tree, click a storage, tend a planter bed or refuel a coal plant while the apprentice watches.")
	var ch = chore_by_id(r.chore) if r.chore != "" else null
	if ch == null:
		ch = {"id": "s%d" % next_chore_id, "name": "Chore %d" % next_chore_id, "steps": []}
		next_chore_id += 1
		chores.append(ch)
		r.chore = ch.id
		r.erase("paused_chore")
	ch.steps = clean
	for o in robots:
		if o.chore == ch.id:
			_reset_robot(o)
	log_event("robot_taught", {"steps": clean.size()})
	if not first_steps.has("taught"):
		first_steps.taught = true
		events.append({"kind":"first_chore", "robot":id, "steps":clean})
	return null

## Ge lärlingen en syssla som redan finns, eller ingen ("").
func assign_chore(id: int, chore: String):
	var r = robot_by_id(id)
	if r == null:
		return B.t("The apprentice doesn't exist.")
	if chore != "" and chore_by_id(chore) == null:
		return B.t("The chore doesn't exist.")
	if r.chore == chore:
		return null
	if chore == "":
		r.paused_chore = r.chore
	else:
		r.erase("paused_chore")
	r.chore = chore
	_reset_robot(r)
	return null

## Ett stegs text. Vilket lager eller vilken bädd som menas pekas ut av sysslemarkeringarna i världen.
func step_text(st: Dictionary) -> String:
	if st.k == "mine":
		return B.t("mines %d %s") % [st.n, B.item_name(st.get("it", ore.get(st.c, null))).to_lower()]
	elif st.k == "chop":
		return B.t("fells %d trees") % int(st.n) if int(st.n) != 1 else B.t("fells a tree")
	elif st.k == "tend":
		return B.t("tends the planter bed")
	elif st.k == "feed":
		return B.t("unloads into the storage") if _depot_at(st.c.x, st.c.y) != null else B.t("carries to the feeder")
	return B.t("refuels the power plant")

func steps_text(steps: Array) -> String:
	var parts := []
	for i in steps.size():
		parts.append(("%d %s" % [i + 1, step_text(steps[i])]) if steps.size() > 1 else step_text(steps[i]))
	return " → ".join(parts)

func _robot_next(r: Dictionary, ch: Dictionary) -> void:
	r.step = (int(r.step) + 1) % ch.steps.size()
	r.prog = 0
	r.n = 0
	r.tc = null
	r.erase("route")

func _robot_ore_ok(c: Vector2i, it) -> bool:
	return ore.get(c, null) == it and ore_left(c.x, c.y) > 0 and world.at(c.x, c.y) == null

## Går till `stand` och lämnar det den bär i lagret eller mataren på `c`. Sant när det är klart
## (också när det inte finns något att lämna i där). Falskt medan den går, lastar av eller väntar på plats.
func _robot_unload(r: Dictionary, c: Vector2i, stand: Vector2, spd: float, quick: int) -> bool:
	if carried(r) <= 0:
		return true
	var e = world.at(c.x, c.y)
	var depot: bool = e != null and e.kind == "sink" and e.role == "depot"
	# Filtret kan ha ändrats mitt i en promenad. En visad avlämning får
	# samma lokala reservlager som när lagret är fullt.
	if depot and not _accepts_cargo(e, r.carry):
		var taught: bool = r.get("dump") == null
		r.state = "filtered"
		_seek_drop(r, Grid.storage_center(e) if taught else Vector2(r.x, r.y), taught)
		return false
	if not RobotPath.walk(self, r, stand, c, spd, "dump"):
		return false
	r.prog = int(r.prog) + 1
	r.state = "feed"
	if int(r.prog) < B.ROBOT_ACT_TICKS / quick:
		return false
	r.prog = 0
	# Returer från en avbruten körning och överblivna byggdelar är inga leveranser.
	var full: bool = r.chore != "" and carried(r) == B.ROBOT_CARRY
	if depot:
		for it in r.carry.keys():
			if not accepts_drop(e, it):
				continue
			var k := mini(int(r.carry[it]), Grid.inv_room(e, it))
			if k > 0:
				Grid.inv_add(e, it, k)
				r.carry[it] = int(r.carry[it]) - k
			if int(r.carry[it]) <= 0:
				r.carry.erase(it)
		if carried(r) > 0:
			r.state = "wait" if _accepts_cargo(e, r.carry) else "filtered"
			_seek_drop(r, Vector2(r.x, r.y), true)
			return false
	elif e != null and e.kind == "vatska" and B.FLUID_PARTS[e.vt].get("machine", false):
		_fluid_load(e, r.carry)
	elif e != null and e.kind == "source" and e.role == "feeder":
		var has: int = int(r.carry.get(e.item, 0))
		var k2 := mini(has, int(e.cap) - int(e.stock))
		e.stock += k2
		if has - k2 > 0:
			r.carry[e.item] = has - k2
			r.state = "wait"
			return false
		r.carry.erase(e.item)
	if full and carried(r) == 0:
		Ideas.record(self, r, "sele")
	return true

static func robot_stuck(r: Dictionary) -> bool:
	return r.state in ["empty", "nolager", "filtered", "nomat", "notree", "no_path", "wait"]

func _tick_robots() -> void:
	if robots.is_empty():
		return
	var quick := int(fx("robot_speed", 1))
	var spd: float = B.ROBOT_SPEED * quick / B.TPS
	for r in robots:
		if not r.has("carry"):
			r["carry"] = {}
		var ch = chore_by_id(r.chore) if r.chore != "" else null
		if ch == null or ch.steps.is_empty():
			if not _tick_builder(r, spd, quick):
				r.state = "idle"
				r.erase("route")
			if r.state != "nomat":
				r.erase("shortage")
			continue
		# på väg till ett lager med det den bär
		if r.get("dump") != null:
			var dc: Vector2i = r.dump
			if _depot_at(dc.x, dc.y) == null or _robot_unload(r, dc, Vector2(dc) + RobotPath.HALF, spd, quick):
				r["dump"] = null
				r.erase("route")
			continue
		var st: Dictionary = ch.steps[int(r.step) % ch.steps.size()]
		var c: Vector2i = st.c
		var stand: Vector2 = st.p
		if st.k == "mine":
			if carried(r) >= robot_carry_max():
				_robot_full(r)
				continue
			if not _robot_target(r, ch, st):
				continue
			c = r.tc
			stand = st.p + Vector2(c - st.c) # står likadant mot den nya rutan som du stod mot den visade
			if not RobotPath.walk(self, r, stand, c, spd, "walk"):
				continue
			r.prog = int(r.prog) + 1
			r.state = "mine"
			if int(r.prog) >= B.ROBOT_MINE_TICKS / quick:
				r.prog = 0
				_take_ore(c)
				production.made(st.it)
				r.carry[st.it] = int(r.carry.get(st.it, 0)) + 1
				r.n = int(r.n) + 1
				Ideas.record(self, r, "robot2")
				events.append({"kind": "robot_mined", "cell": c, "item": st.it})
				if int(r.n) >= int(st.n):
					_robot_next(r, ch)
		elif st.k == "feed":
			if _robot_unload(r, c, stand, spd, quick):
				_robot_next(r, ch)
		elif st.k == "tend":
			_robot_tend(r, ch, c, stand, spd, quick)
		elif st.k == "chop":
			_robot_chop(r, ch, st, spd, quick)
		else:
			# kolkraftverket fylls med det kol lärlingen bär
			if not RobotPath.walk(self, r, stand, c, spd, "walk"):
				continue
			r.prog = int(r.prog) + 1
			r.state = "coal"
			if int(r.prog) >= B.ROBOT_ACT_TICKS / quick:
				var e = world.at(c.x, c.y)
				if e != null and e.kind == "power" and e.ptype == "kolkraft":
					var k := mini(mini(10, int(r.carry.get("kol", 0))), B.COAL_CAP - int(e.fuel))
					if k > 0:
						r.carry["kol"] = int(r.carry["kol"]) - k
						if int(r.carry["kol"]) <= 0:
							r.carry.erase("kol")
						e.fuel += k
						if k == B.ROBOT_CARRY:
							Ideas.record(self, r, "sele")
				_robot_next(r, ch)

# ---------- godsfordon: flak och skåp ----------

# Första bilen behåller nyckeln från äldre sparningar. Positionerna är
# lokala, men flak och betalning ska vara identiska på alla datorer.
static func bed_key(owner, no: int):
	if no == 1 and typeof(owner) == TYPE_INT:
		return owner
	return "%s/%d" % [var_to_str(owner), no]

func vehicle_bed(no: int):
	return beds.get(bed_key(garage, no))

func _current_bed_key():
	return bed_key(cmd_from, cmd_car_no) if cmd_car_no > 0 else bed_key(garage, car_no)

func has_truck() -> bool:
	var b = bed()
	return b != null and not b.has("driver_id")

func auto_truck(no: int):
	var b = vehicle_bed(no)
	return carrier_by_id(b.driver_id) if b != null and b.has("driver_id") else null

func bed():
	return beds.get(_current_bed_key())

## Äldre flak har bara inv. Fordonstypen hör ihop med lastutrymmet,
## som följer både sparfilen och den gemensamma kontrollsumman.
static func is_box(b) -> bool:
	return b != null and b.get("box", false)

static func cargo_slots(b: Dictionary) -> int:
	return B.BOX_SLOTS if is_box(b) else B.TRUCK_SLOTS

func vehicle_name(no: int) -> String:
	var b = vehicle_bed(no)
	if is_box(b):
		return B.t("Box truck %d") % no
	return (B.t("Flatbed %d") if b != null else B.t("Car %d")) % no

func buy_box_truck(no: int):
	if in_car:
		return B.t("Get out of the car to build (G).")
	return _pay_box_truck(no)

func _pay_box_truck(no: int):
	if not has_unlock("lastbil"):
		return B.t("Research Freight vehicles first (F).")
	var key = bed_key(cmd_from if cmd_car_no > 0 else garage, no)
	if no < 1 or beds.has(key):
		return B.t("This vehicle already has a cargo space.")
	var payment := try_pay(B.BOX_COST)
	if payment != "":
		return payment
	beds[key] = {"inv": {}, "box": true}
	log_event("box_truck_built")
	return null

## Betalar flaket till den valda bilen.
func buy_truck():
	if not has_unlock("lastbil"):
		return B.t("Research Freight vehicles first (F).")
	if is_box(bed()):
		return B.t("This vehicle already has a cargo space.")
	if has_truck():
		return B.t("The car already has a flatbed.")
	var payment := try_pay(B.TRUCK_COST)
	if payment != "":
		return payment
	beds[_current_bed_key()] = {"inv": {}}
	log_event("truck_built")
	return null

## Flyttar varor mellan två högar. `item` "" är alla sorter, `n` 0 är allt av sorten.
## `slots` är platserna hos mottagaren (0 = obegränsat). Returnerar antalet som flyttades.
## `cap` är taket per vara hos mottagaren (0 = inget tak): det används för ryggsäcken.
static func _move(src: Dictionary, dst: Dictionary, item: String, n: int, slots: int, prune: bool, cap := 0) -> int:
	var moved := 0
	for it in src.keys():
		if (item != "" and it != item) or int(src[it]) <= 0:
			continue
		var k: int = int(src[it])
		if n > 0 and item != "":
			k = mini(k, n)
		if slots > 0:
			k = mini(k, Grid.inv_room({"inv": dst}, it, slots))
		if cap > 0:
			k = mini(k, cap - int(dst.get(it, 0)))
		if k <= 0:
			continue
		dst[it] = int(dst.get(it, 0)) + k
		src[it] = int(src[it]) - k
		if prune and int(src[it]) <= 0:
			src.erase(it)
		moved += k
	return moved

## Bekräfta uttaget vid lastning även om saldot har ändrats efter bokningen.
static func load_cargo(e: Dictionary, dst: Dictionary, item: String, n: int, slots: int, source: String, manual := false) -> int:
	var moved := 0
	for it in (e.inv.keys() if item == "" else [item]):
		var amount := n
		if not manual:
			amount = mini(n, Grid.stock_free(e, it))
			if amount <= 0: # _move tolkar noll som allt
				continue
		var k := _move(e.inv, dst, it, amount, slots, true)
		if k > 0:
			Grid.note_draw(e, it, source)
			moved += k
	return moved

## Lagret som lastbilen står vid: närmaste inom räckhåll från förarplatsen, eller null.
func truck_depot():
	if not in_car:
		return null
	var dep := _catalog()
	var centers: PackedVector2Array = dep.centers
	var best := -1
	var bd := B.TRUCK_REACH
	for i in centers.size():
		var d := player.distance_to(centers[i])
		if d <= bd:
			bd = d
			best = i
	return dep.depots[best] if best >= 0 else null

func _truck_check(x: int, y: int):
	if not has_truck():
		return B.t("The car has no flatbed.")
	if not in_car:
		return B.t("Get in a flatbed or box truck first (G).")
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if player.distance_to(Grid.storage_center(e)) > B.TRUCK_REACH:
		return B.t("Drive closer to the storage.")
	return e

## Lastar ur lagret på flaket, så mycket som får plats.
func truck_load(x: int, y: int, item: String, n := 0):
	var e = _truck_check(x, y)
	if typeof(e) == TYPE_STRING:
		return e
	if not e.has("inv"):
		e["inv"] = {}
	if Grid.inv_total(e) == 0:
		return B.t("The storage is empty.")
	if load_cargo(e, bed().inv, item, n, cargo_slots(bed()), "Manual loading", true) == 0:
		if item != "" and int(e.inv.get(item, 0)) == 0:
			return B.t("The storage has no %s.") % B.item_name(item).to_lower()
		return B.t("The cargo box is full.") if is_box(bed()) else B.t("The flatbed is full.")
	log_event("truck_load")
	return null

## Lossar flaket i lagret, så mycket som får plats.
func truck_unload(x: int, y: int, item: String, n := 0):
	var e = _truck_check(x, y)
	if typeof(e) == TYPE_STRING:
		return e
	if not e.has("inv"):
		e["inv"] = {}
	var b: Dictionary = bed()
	if Grid.inv_total(b) == 0:
		return B.t("The cargo box is empty.") if is_box(bed()) else B.t("The flatbed is empty.")
	if _move(b.inv, e.inv, item, n, Grid.storage_slots(e), true) == 0:
		return B.t("The storage is full.")
	log_event("truck_unload")
	return null

## Från flaket till ryggsäcken, från förarplatsen.
func truck_take(item: String, n := 0):
	if not has_truck():
		return B.t("The car has no flatbed.")
	if not in_car:
		return B.t("Get in a flatbed or box truck first (G).")
	if bed().inv.is_empty():
		return B.t("The cargo box is empty.") if is_box(bed()) else B.t("The flatbed is empty.")
	if _move(bed().inv, store, item, n, 0, true, B.BAG_CAP) == 0:
		return B.t("The backpack is full (%d of each item).") % B.BAG_CAP
	return null

## Från ryggsäcken till flaket.
func truck_put(item: String, n := 0):
	if not has_truck():
		return B.t("The car has no flatbed.")
	if not in_car:
		return B.t("Get in a flatbed or box truck first (G).")
	var had := false
	for it in store:
		if (item == "" or it == item) and int(store[it]) > 0:
			had = true
	if not had:
		return B.t("There is nothing to load from the backpack.")
	if _move(store, bed().inv, item, n, cargo_slots(bed()), false) == 0:
		return B.t("The cargo box is full.") if is_box(bed()) else B.t("The flatbed is full.")
	return null

# ---------- bäraren ----------
# En bärare är en lastrobot som upprepar en rutt mellan lager. Rutten visar man genom att köra den
# en gång i lastbilen: vägen blir vägpunkter, och det man lastar och lossar vid lagren blir stopp.

func carrier_by_id(id: int):
	for c in carriers:
		if int(c.id) == id:
			return c
	return null

## Rutten som den sparas: bara stopp vid lager som finns, och inga vägpunkter utanför världen.
func _clean_route(steps: Array) -> Array:
	var clean := []
	for st in steps:
		if not B.in_world(floori(st.p.x), floori(st.p.y)):
			continue
		if st.k == "go":
			clean.append({"k": "go", "p": st.p})
		else:
			var e = _depot_at(st.c.x, st.c.y)
			if e == null:
				continue
			var items: Array = st.items.duplicate()
			items.sort()
			clean.append({"k": st.k, "p": st.p, "c": Vector2i(e.x, e.y), "items": items})
		if st.has("dir"):
			clean[-1].dir = st.dir
	return clean

func _route_error(clean: Array) -> String:
	var load := false
	var unload := false
	for st in clean:
		load = load or st.k == "load"
		unload = unload or st.k == "unload"
	if not load and not unload:
		return B.t("The route has no stops. Load at one storage and unload at another while you record.")
	if not load:
		return B.t("The route never loads anything. Load at a storage while you record.")
	if not unload:
		return B.t("The route never unloads. Unload at a storage while you record.")
	return ""

func line_by_id(id: int):
	for freight_line in lines:
		if int(freight_line.id) == id:
			return freight_line
	return null

func line_members(id: int) -> Array:
	return carriers.filter(func(c): return c.line == id)

## Äldre fabriker har en egen inspelning per bärare, även om två råkar
## ha samma väg. Nya linjer får den första bärarens unika nummer.
func _new_line(id: int, route: Array) -> Dictionary:
	var entry := {"id": id, "route": route, "rev": 1, "drops": []}
	lines.append(entry)
	return entry

func _carrier_error() -> String:
	if not has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	if carriers.size() >= B.CARRIER_MAX:
		return B.t("At most %d vehicles can run automatically.") % B.CARRIER_MAX
	return B.missing_text(payment_missing(B.CARRIER_COST))

func _build_carrier(entry: Dictionary) -> void:
	pay(B.CARRIER_COST)
	var route: Array = entry.route
	carriers.append({"id": next_carrier_id, "line": entry.id, "x": route[0].p.x, "y": route[0].p.y, "route": route, "step": 0, "prog": 0, "state": "go", "carry": {}})
	next_carrier_id += 1
	log_event("carrier_built", {"steps": route.size()})
	events.append({"kind": "carrier_built"})

## Linjer och fordon delar nummerföljd. En sparad linje reserverar sitt nummer,
## men varken material eller en plats bland de automatiska fordonen.
func save_line(steps: Array):
	if not has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	var clean := _clean_route(steps)
	var issue := _route_error(clean)
	if issue != "":
		return issue
	var entry := _new_line(next_carrier_id, clean)
	next_carrier_id += 1
	return {"id": entry.id}

func buy_carrier(steps: Array):
	var clean := _clean_route(steps)
	var bad := _route_error(clean)
	if bad != "":
		return bad
	bad = _carrier_error()
	if bad != "":
		return bad
	_build_carrier(_new_line(next_carrier_id, clean))
	return null

func _truck_route_error(route: Array) -> String:
	if not has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	if carriers.size() >= B.CARRIER_MAX:
		return B.t("At most %d vehicles can run automatically.") % B.CARRIER_MAX
	var issue := _route_error(route)
	return issue if issue != "" else Freight.truck_route_error(route)

## En ny skåplastbil börjar vid första lastningen. Äldre rutter saknar riktning,
## så där ger nästa skilda vägpunkt bilens längdriktning.
func line_truck_start(id: int) -> Dictionary:
	var entry = line_by_id(id)
	if entry == null:
		return {"error": B.t("This line no longer exists.")}
	var route: Array = entry.route
	var issue := _truck_route_error(route)
	if issue != "":
		return {"error": issue}
	var first := -1
	for i in route.size():
		var st: Dictionary = route[i]
		if st.k != "go" and _depot_at(st.c.x, st.c.y) == null:
			return {"error": B.t("Missing storage")}
		if st.k == "load" and first < 0:
			first = i
	var stop: Dictionary = route[first]
	var angle: float = stop.get("dir", 0.0)
	if not stop.has("dir"):
		for offset in range(1, route.size()):
			var d: Vector2 = route[(first + offset) % route.size()].p - stop.p
			if d.length_squared() > 0.01:
				angle = atan2(-d.x, -d.y)
				break
	if not _box_clear(stop.p, angle, -1):
		return {"error": B.t("No room for a box truck at the first pickup. Record the stop on open ground.")}
	return {"error": "", "entry": entry, "pos": stop.p, "dir": angle, "step": first}

## Betala först när linjen är kontrollerad. Fordonslistan är lokal för ägaren,
## men betalning, last och föraren på linjen är gemensamma i nätspel.
func buy_box_for_line(id: int, no: int):
	var start := line_truck_start(id)
	if start.error != "":
		return start.error
	var owner = cmd_from if cmd_car_no > 0 else garage
	# I nätspel är bara lastutrymmena gemensamma. Jämför aldrig med en annan spelares lokala fordonslista.
	if not net_mode and is_same(owner, garage) and no != cars.size() + 1:
		return B.t("The vehicle list changed. Select the line again.")
	var issue = _pay_box_truck(no)
	if issue != null:
		return issue
	if is_same(owner, garage) and no == cars.size() + 1:
		cars.append({"x": start.pos.x, "y": start.pos.y, "dir": start.dir})
	_start_truck(start.entry, no, start.pos, start.dir, start.step)
	return null

## Skåplastbilen behåller sitt fordonsnummer. När den kör en linje finns
## lasten bara i linjens fordon, aldrig i två inventarier eller i ryggsäcken.
func dispatch_truck(steps: Array, line_id: int, angle: float):
	if Field.mounted(self, _current_bed_key()):
		return B.t("Return the survey station to the garage before assigning this truck to a line.")
	var b = bed()
	if not in_car or not is_box(b) or b.has("driver_id"):
		return B.t("Get in an available box truck first.")
	var entry = line_by_id(line_id)
	if line_id > 0 and entry == null:
		return B.t("This line no longer exists.")
	var route: Array = _clean_route(steps) if entry == null else entry.route
	var bad := _truck_route_error(route)
	if bad != "":
		return bad
	for it in b.inv:
		if not route.any(func(st): return st.k == "unload" and Freight.accepts(st, it)):
			return B.t("Unload %s first. No stop on this route accepts it.") % B.item_name(it).to_lower()
	var first := route.size() - 1
	# Återuppta en befintlig linje vid bilen. Kör aldrig en genväg tvärs över kartan.
	if entry != null:
		var best := INF
		for i in route.size():
			var d := player.distance_squared_to(route[i].p)
			if d < best:
				best = d
				first = i
	if player.distance_to(route[first].p) > 3.5:
		return B.t("Drive onto the recorded route before starting this truck.")
	if entry == null:
		entry = _new_line(next_carrier_id, route)
	var back: bool = first == route.size() - 1 and route_open(route) and b.inv.is_empty()
	_start_truck(entry, cmd_car_no if cmd_car_no > 0 else car_no, player, angle, first, back)
	return null

func _start_truck(entry: Dictionary, no: int, pos: Vector2, angle: float, first: int, back := false) -> void:
	var owner = cmd_from if cmd_car_no > 0 else garage
	var b: Dictionary = beds[bed_key(owner, no)]
	var c := {"id": next_carrier_id, "line": entry.id, "route": entry.route, "truck": no, "owner": owner,
		"x": pos.x, "y": pos.y, "dir": angle, "step": first, "prog": 0, "state": "go", "carry": b.inv}
	if back:
		c.back = true
	b.inv = {}
	b.driver_id = next_carrier_id
	carriers.append(c)
	next_carrier_id += 1
	_sync_truck(c)

func _sync_truck(c: Dictionary) -> void:
	if not is_same(c.owner, garage) or c.truck > cars.size():
		return
	var vehicle: Dictionary = cars[c.truck - 1]
	vehicle.x = c.x
	vehicle.y = c.y
	vehicle.dir = c.dir
	vehicle.v = 0.0
	vehicle.steer = 0.0

func sync_trucks() -> void:
	for c in carriers:
		if c.has("truck"):
			_sync_truck(c)
	if in_car and auto_truck(car_no) != null:
		in_car = false

func park_truck(id: int):
	var c = carrier_by_id(id)
	if c == null or not c.has("truck") or not is_same(c.owner, cmd_from if cmd_car_no > 0 else garage):
		return B.t("Only the owner can park this truck.")
	var b: Dictionary = beds[bed_key(c.owner, c.truck)]
	_sync_truck(c)
	b.inv = c.carry
	b.erase("driver_id")
	carriers.erase(c)
	return null

func buy_for_line(id: int):
	var entry = line_by_id(id)
	if entry == null:
		return B.t("This line no longer exists.")
	var bad := _carrier_error()
	if bad != "":
		return bad
	_build_carrier(entry)
	return null

func assign_line(carrier_id: int, id: int):
	var c = carrier_by_id(carrier_id)
	var entry = line_by_id(id)
	if c == null:
		return B.t("The carrier doesn't exist.")
	if entry == null:
		return B.t("This line no longer exists.")
	if c.line != id:
		if c.has("truck"):
			return B.t("Park the truck before changing lines.")
		Freight.connect_line(c, entry)
	return null

func delete_line(id: int):
	var entry = line_by_id(id)
	if entry == null:
		return B.t("This line no longer exists.")
	if not line_members(id).is_empty():
		return B.t("Move the carriers to another line first.")
	lines.erase(entry)
	return null

func teach_carrier(id: int, steps: Array):
	var c = carrier_by_id(id)
	if c == null:
		return B.t("The carrier doesn't exist.")
	return teach_line(c.line, steps)

func teach_line(id: int, steps: Array):
	var entry = line_by_id(id)
	if entry == null:
		return B.t("This line no longer exists.")
	var clean := _clean_route(steps)
	var bad := _route_error(clean)
	if bad != "":
		return bad
	if line_members(id).any(func(c): return c.has("truck")):
		return B.t("Park the truck before changing lines.")
	entry.route = clean
	entry.rev += 1
	for c in line_members(id):
		Freight.connect_line(c, entry)
	return null

func set_terminal(x: int, y: int, item: String, goal: int, reserve: int):
	if not has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	var e = _depot_at(x, y)
	if e == null:
		return B.t("That is not a storage.")
	if not Freight.valid_terminal(item, goal, reserve, Grid.storage_slots(e) * B.STACK):
		return B.t("The reserve cannot exceed the target.")
	if item == "":
		e.erase("terminal")
	else:
		e.terminal = {"item": item, "goal": goal, "reserve": reserve}
	return null

## Skrotar bäraren. Lasten hamnar i ryggsäcken och materialet kommer tillbaka.
func scrap_carrier(id: int):
	var c = carrier_by_id(id)
	if c == null:
		return B.t("The carrier doesn't exist.")
	if c.has("truck"):
		return B.t("Park the truck before changing lines.")
	for it in c.carry:
		store[it] = int(store.get(it, 0)) + int(c.carry[it])
	carriers.erase(c)
	refund(B.CARRIER_COST)
	return null

static func carrier_load(c: Dictionary) -> int:
	var n := 0
	for it in c.carry:
		n += int(c.carry[it])
	return n

static func _items_text(items: Array) -> String:
	if items.is_empty():
		return B.t("everything")
	return ", ".join(items.map(func(it): return B.item_name(it).to_lower()))

## Rutten i ord, bara stoppen.
static func route_text(steps: Array) -> String:
	var parts := []
	for st in steps:
		if st.k == "load":
			parts.append(B.t("loads %s") % _items_text(st.items))
		elif st.k == "unload":
			parts.append(B.t("unloads %s") % _items_text(st.items))
	return " → ".join(parts)

## En rutt som slutar långt från där den började är öppen: då kör bäraren samma väg tillbaka,
## i stället för rakt över berg och sjö till starten. En rutt som slutar nära starten går runt.
static func route_open(route: Array) -> bool:
	return route.size() >= 2 and route[0].p.distance_to(route[-1].p) > B.CARRIER_LOOP_GAP

## Nästa steg i rutten. På vägen tillbaka går stegen baklänges, och stoppen är bara vägpunkter.
func _carrier_next(c: Dictionary) -> void:
	var n: int = c.route.size()
	var i: int = int(c.step) % n
	if c.get("back", false):
		if i > 0:
			c.step = i - 1
		else:
			c["back"] = false
			c.step = 1 % n
	elif i + 1 >= n and route_open(c.route):
		c["back"] = true
		c.step = maxi(n - 2, 0)
	else:
		c.step = (i + 1) % n

## Prova båda sidor innan lastbilen lämnar vägen. Spara bara startläget och
## steget så att en påbörjad vändning går att återuppta efter laddning.
func _begin_truck_turn(c: Dictionary) -> bool:
	for side in [1, -1]:
		var turn := {"p": Vector2(c.x, c.y), "dir": c.dir, "side": side, "tick": 0}
		var clear := true
		for i in range(1, Freight.TURN_TICKS + 1):
			var pose := Freight.turn_pose(turn, i)
			if not _box_clear(Vector2(pose.x, pose.y), pose.z, -1):
				clear = false
				break
		if clear:
			c.turn = turn
			c.erase("retry_turn")
			return true
	return false

func _truck_pose(c: Dictionary, pos: Vector2, angle: float) -> bool:
	if not _box_clear(pos, angle, -1):
		Road.blocked(self, c)
		return false
	c.erase("waiting")
	c.dir = angle
	c.x = pos.x
	c.y = pos.y
	_sync_truck(c)
	return true

func _turn_truck(c: Dictionary) -> void:
	var tick: int = c.turn.tick + 1
	var pose := Freight.turn_pose(c.turn, tick)
	if not _truck_pose(c, Vector2(pose.x, pose.y), pose.z):
		return # ett nytt hinder kan ha byggts mitt i svängen
	c.state = "turning"
	c.turn.tick = tick
	if tick >= Freight.TURN_TICKS:
		c.erase("turn")
		c.state = "go"

func _drive_line_truck(c: Dictionary, st: Dictionary, d: Vector2, distance: float, travel: float) -> bool:
	var heading: float = st.dir if st.has("dir") else atan2(-d.x, -d.y)
	if c.get("back", false) and st.has("dir"):
		heading += PI
	if absf(angle_difference(c.dir, heading)) > PI * 0.65:
		# Backa bara ut ur trånga lägen tills en vändning ryms. Kontrollera
		# på nytt efter två rutor, även på äldre linjer med få vägpunkter.
		var pos := Vector2(c.x, c.y)
		if not c.has("retry_turn") or pos.distance_squared_to(c.retry_turn) >= 4.0:
			if _begin_truck_turn(c):
				_turn_truck(c)
				return false
			c.retry_turn = pos
		heading += PI
	else:
		c.erase("retry_turn")
	return _truck_pose(c, Vector2(c.x, c.y) + d / distance * travel, lerp_angle(c.dir, heading, travel / distance))

func _tick_carriers() -> void:
	var spd: float = B.CARRIER_SPEED / B.TPS
	for c in carriers:
		if c.route.is_empty():
			c.state = "idle"
			continue
		if c.has("detour"):
			Road.advance(self, c, B.CARRIER_SPEED)
			continue
		if c.has("turn"):
			_turn_truck(c)
			continue
		var st: Dictionary = c.route[int(c.step) % c.route.size()]
		var d: Vector2 = st.p - Vector2(c.x, c.y)
		var len := d.length()
		if len > 0.05:
			var m := minf(len, spd)
			if c.has("truck"):
				if not _drive_line_truck(c, st, d, len, m):
					continue
			else:
				c.x += d.x / len * m
				c.y += d.y / len * m
			c.prog = 0
			c.state = "go"
			continue
		if st.k == "go" or (c.get("back", false) and int(c.step) % c.route.size() > 0):
			_carrier_next(c)
			continue
		if c.get("pending", false):
			Freight.adopt(c, line_by_id(c.line), st)
			continue
		if c.get("back", false):
			c["back"] = false # hemma vid första stoppet igen
		var e = _depot_at(st.c.x, st.c.y)
		if e == null:
			if c.state != "lost":
				c.waiting = tick_n
			c.state = "lost" # lagret är rivet: väntar här tills det står ett lager där igen eller rutten visas om
			continue
		if not e.has("inv"):
			e["inv"] = {}
		c.prog = int(c.prog) + 1
		if int(c.prog) < B.CARRIER_ACT_TICKS:
			if not c.state in Freight.WAIT or c.state == "lost":
				c.state = st.k
				c.erase("waiting")
			continue
		c.prog = 0
		var state := Freight.pickup(self, c, st, e) if st.k == "load" else Freight.unload(self, c, st, e)
		if state == "go":
			_carrier_next(c)
			c.erase("waiting")
		elif c.state != state:
			c.waiting = tick_n
		c.state = state

# ---------- ritningsstämpeln: mallar och byggplatser ----------

## Verktyget som bygger entiteten igen, eller null om den inte hör hemma i en mall.
static func tool_of(e: Dictionary):
	match e.kind:
		"source": return {"kind": "matare"} if e.role == "feeder" else null
		"belt", "bridge", "splitter", "rela", "odling": return {"kind": e.kind}
		"drill": return {"kind": "drill", "far_outlet": true} if e.get("far_outlet", false) else {"kind": "drill"}
		"sorter": return {"kind": "sorter", "filter": e.filter}
		"power": return {"kind": "power", "ptype": e.ptype}
		"vatska": return {"kind": "vatska", "vt": e.vt}
		"instance": return {"kind": "copy", "module_id": e.module_id}
		"sink": return {"kind": "central" if e.has("hub") else "lager"} if e.role == "depot" else null
	return null

func template_by_id(id: String):
	for m in templates:
		if m.id == id:
			return m
	return null

## Vad det kostar att bygga hela mallen i dag (containrar kostar sin senaste version).
func template_cost(m: Dictionary) -> Dictionary:
	var c := {}
	var stock := power_kit.duplicate()
	for q in m.parts:
		if q.t.kind == "power" and stock.get(q.t.ptype, 0) > 0:
			stock[q.t.ptype] -= 1
			continue
		c = Grid.add_cost(c, _site_cost(q))
	return c

## Sparar det som står helt inom området som en mall. null om det gick, annars ett besked.
func save_template(x0: int, y0: int, x1: int, y1: int, name: String):
	if not has_unlock("mall"):
		return B.t("Research the Blueprint stamp first (F).")
	var ax := mini(x0, x1)
	var ay := mini(y0, y1)
	var bx := maxi(x0, x1)
	var by := maxi(y0, y1)
	if bx - ax >= B.TEMPLATE_SIDE or by - ay >= B.TEMPLATE_SIDE:
		return B.t("The area is too big. The longest side is %d tiles.") % B.TEMPLATE_SIDE
	if templates.size() >= B.TEMPLATE_MAX:
		return B.t("You already have %d templates. Remove one first.") % B.TEMPLATE_MAX
	var found := []
	for e in world.entities:
		if e.x < ax or e.y < ay or e.x + e.w - 1 > bx or e.y + e.h - 1 > by:
			continue
		var tl = tool_of(e)
		if tl != null:
			found.append([e, tl])
	if found.is_empty():
		return B.t("There is nothing to save here. Drag over drills, belts, poles, storages or containers.")
	var mx := 999999
	var my := 999999
	var w := 0
	var h := 0
	for f in found:
		mx = mini(mx, f[0].x)
		my = mini(my, f[0].y)
	var parts := []
	for f in found:
		var e: Dictionary = f[0]
		parts.append({"t": f[1], "x": int(e.x) - mx, "y": int(e.y) - my, "rot": int(e.rot)})
		w = maxi(w, int(e.x) - mx + int(e.w))
		h = maxi(h, int(e.y) - my + int(e.h))
	var id := "t%d" % next_template_id
	var nm := name.strip_edges()
	templates.append({"id": id, "name": nm if nm != "" else "Template %d" % next_template_id, "w": w, "h": h, "parts": parts})
	next_template_id += 1
	log_event("template_saved", {"parts": parts.size()})
	return null

func delete_template(id: String):
	var m = template_by_id(id)
	if m == null:
		return B.t("The template doesn't exist.")
	templates.erase(m)
	return null

## Indexera en gång per drag eller mall, inte en gång per undersökt ruta.
func site_cells() -> Dictionary:
	var taken := {}
	for q in sites:
		for dy in int(q.h):
			for dx in int(q.w):
				taken[Vector2i(q.x + dx, q.y + dy)] = q
	return taken

func site_at(x: int, y: int):
	for q in sites:
		if x >= q.x and y >= q.y and x < q.x + q.w and y < q.y + q.h:
			return q
	return null

func _drop_sites_under(x: int, y: int, w: int, h: int) -> void:
	if sites.is_empty():
		return
	for i in range(sites.size() - 1, -1, -1):
		var q: Dictionary = sites[i]
		if q.x + q.w <= x or x + w <= q.x or q.y + q.h <= y or y + h <= q.y:
			continue
		_release_starter(q)
		sites.remove_at(i)

func _add_site(q: Dictionary) -> void:
	if starter_count(q.t) > 0:
		q.starter = true
		power_kit[q.t.ptype] -= 1
	sites.append(q)
	next_site_id += 1

func _release_starter(q: Dictionary) -> void:
	if q.erase("starter"):
		power_kit[q.t.ptype] += 1

func _finish_site(q: Dictionary, check_reach: bool):
	var reserved: bool = q.get("starter", false)
	_release_starter(q)
	var msg = build("floor", q.t, int(q.x), int(q.y), int(q.rot), check_reach)
	if msg != null and reserved and check_reach:
		# Ett misslyckat handbygge lämnar platsen och dess reservation kvar.
		q.starter = true
		power_kit[q.t.ptype] -= 1
	return msg

## Samma golvverktyg i fjärrvyn, mallarna och nätkommandona.
static func site_kind(kind: String) -> bool:
	return B.LOGISTICS_COST.has(kind) or kind in ["copy", "power", "vatska"]

## Varför delen inte kan stå på (x, y), eller "" om den kan.
func _site_block(tl: Dictionary, x: int, y: int, rot: int, taken: Dictionary) -> String:
	if not site_kind(tl.kind):
		return B.t("Unknown tool.")
	if not tool_unlocked(tl) or (tl.kind == "copy" and get_module(tl.module_id) == null):
		return tool_lock_reason(tl)
	var sz := tool_size(tl, rot, self)
	var ground := ground_error(x, y, sz.x, sz.y, lunar)
	if ground != "":
		return ground
	var under = world.at(x, y) if tl.kind == "bridge" else null
	if not (under != null and under.kind == "belt") and not world.is_free(x, y, sz.x, sz.y):
		return B.t("The tiles are occupied.")
	for dy in sz.y:
		for dx in sz.x:
			if taken.has(Vector2i(x + dx, y + dy)):
				return B.t("The tiles are occupied.")
	if tl.kind == "drill":
		var ok := false
		for dy in 2:
			for dx in 2:
				var it = ore_at(x + dx, y + dy)
				if it != null and not (it in B.HAND_ONLY):
					ok = true
		if not ok:
			return B.t("The drill must stand on ore.")
	if tl.kind == "vatska":
		var part := Grid.make_fluid(tl.vt, x, y, rot)
		return prepare_fluid(part, world.fluid_links(part))
	return ""

## Håller utloppet på samma del av maskinen när långsidan byter håll.
static func turned_tool(t: Dictionary, before: int, after: int) -> Dictionary:
	if t.kind not in ["drill", "machine"] or (before < 2) == (after < 2):
		return t
	var turned := t.duplicate()
	if turned.get("far_outlet", false):
		turned.erase("far_outlet")
	else:
		turned.far_outlet = true
	return turned

## Vrid hela fotytan kring mallens hörn. Original och sparade verktyg lämnas orörda.
func turned_template(m: Dictionary, turns: int) -> Dictionary:
	if turns == 0:
		return m
	var size := Grid.rotated_size(m.w, m.h, turns)
	var parts := []
	for q in m.parts:
		var footprint := tool_size(q.t, q.rot, self)
		var x: int = q.x
		var y: int = q.y
		var right: int = m.w - x - footprint.x
		var bottom: int = m.h - y - footprint.y
		var at: Vector2i
		match turns:
			1: at = Vector2i(bottom, x)
			2: at = Vector2i(right, bottom)
			_: at = Vector2i(y, right)
		var dir: int = (q.rot + turns) % 4
		parts.append({"t": turned_tool(q.t, q.rot, dir), "x": at.x, "y": at.y, "rot": dir})
	return {"w": size.x, "h": size.y, "parts": parts}

## Samma resultat i förhandsvisningen och vid klick, även vid reläets kant.
func stamp_layout(m: Dictionary, x: int, y: int) -> Dictionary:
	var taken := site_cells()
	var available := int(power_kit.get("vind", 0))
	var parts := []
	var error := ""
	var local := in_reach(x, y, int(m.w), int(m.h))
	for q in m.parts:
		if sites.size() + parts.size() >= B.SITE_MAX:
			error = B.t("There are already %d build sites waiting.") % B.SITE_MAX
			break
		var px: int = x + int(q.x)
		var py: int = y + int(q.y)
		var sz := tool_size(q.t, int(q.rot), self)
		# Lokala mallar placeras som tidigare med mitten inom räckhåll.
		# På distans prövas varje del mot alla uppkopplade reläer.
		if not local and not can_reach_site(px, py, sz.x, sz.y):
			if error == "":
				error = reach_error(px, py, sz.x, sz.y)
			continue
		if _site_block(q.t, px, py, int(q.rot), taken) != "":
			continue
		if q.t.get("ptype") == "vind" and not has_unlock("vind"):
			if available <= 0:
				error = tool_lock_reason(q.t)
				continue
			available -= 1
		parts.append({"t": q.t, "x": px, "y": py, "rot": int(q.rot), "w": sz.x, "h": sz.y})
		for dy in sz.y:
			for dx in sz.x:
				taken[Vector2i(px + dx, py + dy)] = true
	return {"parts": parts, "error": error}

func stamp_fit(id: String, x: int, y: int, turns := 0) -> int:
	var m = template_by_id(id)
	return 0 if m == null else stamp_layout(turned_template(m, turns), x, y).parts.size()

## Stämplar mallen med hörnet på (x, y): varje del som får plats blir en byggplats.
func stamp(id: String, x: int, y: int, turns := 0):
	if not has_unlock("mall"):
		return B.t("Research the Blueprint stamp first (F).")
	var m = template_by_id(id)
	if m == null:
		return B.t("The template doesn't exist.")
	var layout := stamp_layout(turned_template(m, turns), x, y)
	var placed: int = layout.parts.size()
	if placed == 0:
		return layout.error if layout.error != "" else B.t("Nothing in the template fits here.")
	for part in layout.parts:
		part.t = part.t.duplicate(true)
		part.id = next_site_id
		part.by = 0
		_add_site(part)
	if placed < m.parts.size():
		if layout.error != "":
			say(B.t("%d of %d parts placed. %s") % [placed, m.parts.size(), layout.error])
		else:
			say(B.t("%d of %d parts in %s fitted. Drills need ore under them, and the tiles must be free.") % [placed, m.parts.size(), m.name])
	log_event("stamp", {"parts": placed})
	return null

## Det som fattas för att bygga efter att lagren (och det `carry` redan bär) är räknade. Tomt om allt finns.
func _short_of(cost: Dictionary, carry: Dictionary) -> Dictionary:
	return _short_in_storage(_missing(cost, carry))

func _short_in_storage(left: Dictionary) -> Dictionary:
	if left.is_empty():
		return left
	for e in depots():
		for it in left.keys():
			left[it] = int(left[it]) - Grid.stock_free(e, it)
			if int(left[it]) <= 0:
				left.erase(it)
		if left.is_empty():
			break
	return left

## Vad som fattas i lagren för att en lärling ska kunna bygga byggplatsen. Tomt om allt finns.
func site_missing(q: Dictionary) -> Dictionary:
	var r = robot_by_id(int(q.by)) if int(q.by) != 0 else null
	return _short_of(_site_cost(q), r.carry if r != null else {})

## Vad som fattas i lagren för att bygga alla byggplatser som väntar.
func sites_missing() -> Dictionary:
	var total := {}
	for q in sites:
		total = Grid.add_cost(total, _site_cost(q))
	var carry := {}
	for r in robots:
		if r.chore == "":
			carry = Grid.add_cost(carry, r.carry)
	return _short_of(total, carry)

## Förhandsvisningen och byggklicket använder samma regler, även långt från spelaren.
func site_error(t: Dictionary, x: int, y: int, rot: int) -> String:
	if t.has("prototype"):
		return B.t("Place the prototype yourself in the world.")
	if not has_unlock("robot"):
		return B.t("Research the Apprentice first (F): it is apprentices that build build sites.")
	if sites.size() >= B.SITE_MAX:
		return B.t("There are already %d build sites waiting.") % B.SITE_MAX
	var sz := tool_size(t, rot, self)
	var re := reach_error(x, y, sz.x, sz.y, true)
	if re != "":
		return re
	# Vid pekning prövas bara en yta. Undvik att räkna upp alla rutor i en hel utpost.
	var area := Rect2i(Vector2i(x, y), sz)
	for q in sites:
		if area.intersects(Rect2i(q.x, q.y, q.w, q.h)):
			return B.t("The tiles are occupied.")
	return _site_block(t, x, y, rot, {})

## Lägger en byggplats för ett verktyg, till exempel en container ur biblioteket: en ledig lärling
## hämtar materialet i lagren och bygger den. null om det gick, annars ett besked.
func place_site(t: Dictionary, x: int, y: int, rot: int):
	var issue := site_error(t, x, y, rot)
	if issue != "":
		return issue
	var tl := t.duplicate(true)
	tl.erase("site")
	var sz := tool_size(tl, rot, self)
	_add_site({"id": next_site_id, "t": tl, "x": x, "y": y, "rot": rot, "w": sz.x, "h": sz.y, "by": 0})
	log_event("site", {"kind": tl.kind})
	return null

## Vrider en lagd byggplats för band/delare/sorterare (så dragna fjärrband svänger rätt).
func set_site_rot(x: int, y: int, rot: int) -> void:
	var q = site_at(x, y)
	if q != null and q.t.kind in ["belt", "splitter", "sorter"] and can_reach_site(int(q.x), int(q.y), int(q.w), int(q.h)):
		if int(q.rot) != rot:
			q.rot = rot
			site_rev += 1

## Jag bygger en byggplats själv, ur ryggsäcken.
func build_site(x: int, y: int):
	var q = site_at(x, y)
	if q == null:
		return B.t("There is no build site here.")
	if not in_reach(int(q.x), int(q.y), int(q.w), int(q.h)) and in_relay(int(q.x), int(q.y), int(q.w), int(q.h)):
		return B.t("Apprentices build this site on location from local storages.")
	return _finish_site(q, true)

func remove_site(x: int, y: int):
	var q = site_at(x, y)
	if q != null:
		_release_starter(q)
		sites.erase(q)
	return null

func clear_sites():
	for q in sites:
		_release_starter(q)
	sites = []
	return null

## Det som fattas i famnen för att bygga med kostnaden `cost`.
static func _missing(cost: Dictionary, carry: Dictionary) -> Dictionary:
	var m := {}
	for it in cost:
		var n: int = int(cost[it]) - int(carry.get(it, 0))
		if n > 0:
			m[it] = n
	return m

## Behåll resultatet från sökningen. Panelerna behöver inte leta igenom
## alla lager en gång till för varje lärling och bildruta.
static func _wait_for_material(r: Dictionary, q, missing: Dictionary) -> void:
	r.erase("route")
	if q == null:
		r.state = "occupied"
		r.erase("shortage")
	else:
		r.state = "nomat"
		r.shortage = {"x": q.x, "y": q.y, "items": missing}

## Närmaste lager som har något av det som står i `need`.
## Samma varv hittar närmaste hämtning och räknar vid behov av det
## som finns till bygget. Ett närmare lager kan ha en annan del av lasten.
func _depot_with(from: Vector2, need: Dictionary, missing = null):
	var groups := _catalog()
	var centers: PackedVector2Array = groups.centers
	var best = null
	var bd := 1e18
	for i in centers.size():
		var e: Dictionary = groups.depots[i]
		if not e.has("inv"):
			continue
		var d := from.distance_squared_to(centers[i])
		if d >= bd and (missing == null or missing.is_empty()):
			continue
		for it in need:
			if not e.inv.has(it):
				continue
			var n := Grid.stock_free(e, it)
			if n <= 0:
				continue
			if d < bd:
				bd = d
				best = e
			if missing == null or missing.is_empty():
				break
			if missing.has(it):
				missing[it] -= n
				if missing[it] <= 0:
					missing.erase(it)
	return best

func _site_cost(q: Dictionary) -> Dictionary:
	if q.t.kind == "power":
		return {} if q.get("starter", false) else B.POWER[q.t.ptype].cost
	return B.LOGISTICS_COST.bridge if q.t.kind == "bridge" else tool_cost(q.t)

## En ledig lärling bygger byggplatser: hämtar materialet i ett eller flera lager, går dit och bygger.
## Sant om den har något att göra.
func _tick_builder(r: Dictionary, spd: float, quick: int) -> bool:
	var rid: int = int(r.id)
	var here := Vector2(r.x, r.y)
	var q = null
	for c in sites:
		if int(c.by) == rid:
			q = c
			break
	if r.get("dump") != null:
		var dc: Vector2i = r.dump
		if _depot_at(dc.x, dc.y) == null or _robot_unload(r, dc, Vector2(dc) + RobotPath.HALF, spd, quick):
			r["dump"] = null
			r.erase("route")
		return true
	if q == null and r.get("haul") != null:
		return _tick_hauler(r, spd, quick) # en påbörjad flytt mellan lager görs klart först
	if q == null:
		if sites.is_empty():
			# inget kvar att bygga: det som blev över bärs till ett lager
			if carried(r) > 0:
				_robot_full(r)
				return true
			return _tick_hauler(r, spd, quick)
		if (tick_n + rid) % 10 != 0:
			return r.state in ["nomat", "occupied"]
		# Välj alltid ett möjligt bygge först. Annars förklarar vi närmaste lediga plats.
		var bd := 1e18
		var waiting = null
		var missing := {}
		var nearest := INF
		for c in sites:
			var owner = robot_by_id(int(c.by)) if int(c.by) != 0 else null
			if owner != null and owner.chore == "":
				continue # en annan ledig lärling har redan tagit den
			var d := here.distance_squared_to(Vector2(c.x + c.w / 2.0, c.y + c.h / 2.0))
			if d >= bd:
				continue
			var shortage := _short_of(_site_cost(c), r.carry)
			if not shortage.is_empty():
				if d < nearest:
					nearest = d
					waiting = c
					missing = shortage
				continue
			bd = d
			q = c
		if q == null:
			if _tick_hauler(r, spd, quick):
				return true
			_wait_for_material(r, waiting, missing)
			return true
		q.by = rid
		r.prog = 0
	var need2 := _missing(_site_cost(q), r.carry)
	if not need2.is_empty():
		var missing := need2.duplicate()
		var dep2 = _depot_with(here, need2, missing)
		if not missing.is_empty():
			q.by = 0 # materialet tog slut på vägen: släpp platsen
			_wait_for_material(r, q, missing)
			return true
		var cen2 := Grid.storage_center(dep2)
		if not RobotPath.walk(self, r, cen2, Vector2i(dep2.x, dep2.y), spd, "fetch"):
			return true
		# ta det som finns här; resten hämtas i nästa lager
		for it in need2:
			var take: int = mini(int(need2[it]), Grid.stock_free(dep2, it))
			if take > 0:
				Grid.inv_add(dep2, it, -take)
				Grid.note_draw(dep2, it, "Construction")
				r.carry[it] = int(r.carry.get(it, 0)) + take
		return true
	var solid: bool = q.t.kind in ["drill", "copy", "power", "lager", "central", "rela", "odling", "matare"] or (
		q.t.kind == "vatska" and B.FLUID_PARTS[q.t.vt].get("machine", false))
	var stand := Vector2(q.x + q.w / 2.0, q.y + q.h / 2.0)
	var size := Vector2i(q.w, q.h) if solid else Vector2i.ZERO
	if not RobotPath.walk(self, r, stand, Vector2i(q.x, q.y), spd, "tobuild", size):
		return true
	r.state = "build"
	if solid and (covers_pack(q.x,q.y,q.w,q.h) or (not net_mode and covers_player(q.x,q.y,q.w,q.h))):
		return true # väntar tills gubben har gått ur vägen
	r.prog = int(r.prog) + 1
	if int(r.prog) < B.ROBOT_BUILD_TICKS / quick:
		return true
	r.prog = 0
	# bygget betalas ur det lärlingen bär, inte ur ryggsäcken
	var keep_store := store
	var keep_car := in_car
	var keep_player := player
	store = r.carry
	in_car = false
	player = Vector2(-9999, -9999) # gubben står aldrig i vägen för lärlingens räckvidd
	var msg = _finish_site(q, false)
	player = keep_player
	r.carry = store
	for it in r.carry.keys():
		if int(r.carry[it]) <= 0:
			r.carry.erase(it)
	store = keep_store
	in_car = keep_car
	sites.erase(q) # byggt, eller omöjligt att bygga: platsen är borta
	if msg == null:
		Ideas.record(self, r, "mall")
		events.append({"kind": "robot_built_site", "cell": Vector2i(q.x, q.y)})
	return true

# ---------- tick ----------

## Separat provkörning utan tillgång till spelarens värld eller ryggsäck.
## Nät och bäddar följer ritbordets rutnät även när man byter utkast.
var _draft_lab: Game
var _lab_key := []

func draft_lab() -> Game:
	var key := [bench.grid.get_instance_id(), bench.grid.parts_rev]
	if key != _lab_key:
		if _draft_lab == null or _draft_lab.world != bench.grid:
			_draft_lab = Grid.process_lab(bench.grid)
		_lab_key = key
	return _draft_lab

func process_second(step: int) -> void:
	tick_n = step
	_tick_beds()
	_tick_fluids()
	events.clear()

func allows_process(t: Dictionary) -> bool:
	return phase == "floor" and bench_level() == 1 and not Engineering.active(self) and t.get("vt") != "pump"

## Ändra bara provutrustning. Inget kommando här får lasta, skörda eller
## hämta ur provkörningen. Märkningen ska överleva även ett tomt rörnät.
func draft_setting(id: int, setting: String, value: String):
	var e = bench.grid.find_id(id)
	if e == null or e.kind != "vatska" or not allows_process(e):
		return B.t("Select a liquid part on the drawing board.")
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	if setting == "recipe" and d.has("recipes") and value.is_valid_int() and int(value) >= 0 and int(value) < d.recipes.size():
		e.rc = int(value)
		e.prog = -1
		bench.grid.touch()
	elif setting == "mode" and d.has("valve") and value.is_valid_int() and int(value) >= 0 and int(value) < B.VALVE_MODES.size():
		e.mode = int(value)
	elif setting == "mark" and fluid_member(e) and (value == "" or B.FLUIDS.has(value)):
		var lab := draft_lab()
		for net in lab.nets_at(e):
			net.kind = value
			net.amount = 0
			for m in net.members:
				if value == "":
					m.erase("mark")
				else:
					m.mark = value
		lab._fluid_store()
	else:
		return B.t("Unknown setting.")
	return null

func tick() -> void:
	tick_n += 1
	if fieldwork.stage == "sampling":
		Field.tick(self)
	sync_locks()
	_tick_power() # före världen, så att borrar och containrar vet hur mycket el de har
	if tick_n % B.TPS == 0 and power_required() and not lunar:
		power_meter.sample(self)
	world.production = production
	bench.grid.production = production if phase == "bench" else null
	bench.grid.tick(self)
	world.tick(self) # borrar och band i världen matar bänken redan i bänkfasen
	if phase == "floor" and tick_n % 10 == 0:
		_tick_wave()
	_tick_mining()
	if tick_n % 20 == 0:
		_tick_beds()
		_tick_fluids()
		if phase == "floor" and bench_level() == 1 and draft_lab() != null:
			_draft_lab.process_second(tick_n)
	if tick_n % 100 == 0 and not felled.is_empty():
		_tick_regrow()
	_tick_craft()
	if not couriers.is_empty():
		Distribution.tick(self)
	if not pack_vans.is_empty():
		pack_driver.tick(self)
	_tick_robots()
	_tick_carriers()
	if tick_n % 10 == 0:
		exploration.update(self)
		_tick_research()
	if tick_n % 20 == 0:
		_roll_buckets()
		_record_bench_hist()
		_tick_records()
	_tick_orders()
	if not industry.is_empty():
		Industry.tick(self)
	production.tick()
	if loaded() and first_landing.is_empty():
		_tick_flight()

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

## Lager och Godsfordon kan forskas i valfri ordning. Äldre spel och
## demofabriker kan ha fått upplåsningarna utan motsvarande forskningspost.
func warehouse_requirement() -> String:
	if not has_unlock("lager"):
		return "lager"
	return "" if has_unlock("lastbil") else "lastbil"

func tool_unlocked(t: Dictionary) -> bool:
	if t.has("prototype"):
		return Trial.available(self, t)
	match t.kind:
		"belt", "splitter", "bridge", "drill", "sorter":
			return has_unlock(t.kind)
		"lager":
			return has_unlock("lager")
		"central":
			return warehouse_requirement().is_empty()
		"matare":
			return has_unlock("matare")
		"robot":
			return has_unlock("robot")
		"mall", "stamp":
			return has_unlock("mall")
		"rela":
			return has_unlock("rela")
		"odling":
			return has_unlock("odling")
		"vatska":
			return has_unlock(str(B.FLUID_PARTS[t.vt].get("unlock", "vatska")))
		"machine":
			if t.mtype == "plantskola": return has_unlock("plantskola")
			if t.mtype == "ugn": return has_unlock("ugn")
			if t.mtype == "smaltverk": return has_unlock("smaltverk")
			if t.mtype == "slipverk": return has_unlock("slipverk")
			if t.mtype == "montering": return has_unlock("montering")
			if t.mtype == "slutmontering": return has_unlock("slutmontering")
			return true
		"power":
			if t.ptype == "vind":
				return has_unlock("floor") and (starter_count(t) > 0 or has_unlock("vind"))
			return has_unlock(t.ptype) if t.ptype in ["kolkraft", "sol", "biokraft", "batteribank"] else has_unlock("floor")
		"inport", "outport", "copy":
			return phase == "floor"
	return true

func _pays_on(view: String) -> bool:
	return view == "floor" or phase == "bench"

func grid_of(view: String) -> Grid:
	return bench.grid if view == "bench" else world

func in_bounds(view: String, x: int, y: int, w: int, h: int) -> bool:
	if view != "bench":
		return ground_error(x, y, w, h, lunar) == ""
	return x >= 0 and y >= 0 and x + w <= bench.frame.x and y + h <= bench.frame.y

static func turns_with_tool(t: Dictionary) -> bool:
	if t.kind == "vatska":
		return t.vt not in ["ror", "rorbro"]
	return t.kind in ["stamp", "copy", "belt", "splitter", "sorter", "drill", "machine", "lager", "central", "matare", "power", "odling", "rela"]

static func tool_size(t: Dictionary, rot: int, s = null) -> Vector2i:
	match t.kind:
		"drill", "central": return Vector2i(2, 2)
		"rela": return Vector2i(2, 2)
		"odling": return Vector2i(3, 3)
		"vatska": return Grid.rotated_size(B.FLUID_PARTS[t.vt].w, B.FLUID_PARTS[t.vt].h, rot)
		"power": return Vector2i(B.POWER[t.ptype].w, B.POWER[t.ptype].h)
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

func starter_count(t: Dictionary) -> int:
	return int(power_kit.get(t.ptype, 0)) if t.kind == "power" else 0

func tool_lock_reason(t: Dictionary) -> String:
	if t.kind == "central":
		var left := warehouse_requirement()
		if left != "":
			return B.t("Warehouse requires Storage and Freight vehicles. Still needed · %s (F).") % B.t(B.research_def(left).name)
	if t.get("ptype") == "vind" and has_unlock("floor"):
		return B.t("Research Wind power (F) or move a starter turbine.")
	return B.t("Not unlocked yet.")

func tool_cost(t: Dictionary) -> Dictionary:
	if t.has("prototype"):
		return {}
	match t.kind:
		"belt", "splitter", "sorter", "drill", "bridge", "lager", "central", "matare", "rela", "odling": return B.LOGISTICS_COST[t.kind]
		"machine": return B.MACHINES[t.mtype].cost
		"vatska": return B.FLUID_PARTS[t.vt].cost
		"power": return {} if starter_count(t) > 0 else B.POWER[t.ptype].cost
		"robot": return B.ROBOT_COST
		"copy":
			var m = get_module(t.module_id)
			if m != null and free_copies <= 0:
				return m.versions[-1].card.cost
	return {}

## null om bygget lyckas, annars ett felmeddelande.
func build(view: String, t: Dictionary, x: int, y: int, rot: int, check_reach := true):
	if t.has("prototype") and (view != "floor" or not check_reach or not Trial.available(self, t)):
		return B.t("Choose an available prototype in Research (F).")
	if not tool_unlocked(t):
		return tool_lock_reason(t)
	if view == "floor" and in_car:
		return B.t("Get out of the car to build (G).")
	if t.get("prototype") == "borr1":
		var base = world.at(x, y)
		if base != null and base.kind == "drill":
			if not in_reach(base.x, base.y, base.w, base.h):
				return B.t("Too far away – go closer.")
			Trial.mount(self, base, "borr1", false)
			return null
	if t.kind == "copy":
		return place_copy(t.module_id, x, y, rot, check_reach, view)
	if view == "bench" and t.kind in ["odling", "vatska"] and not allows_process(t):
		if t.get("vt") == "pump":
			return B.t("The water pump must stand at the edge of a lake.")
		return B.t("Use a container draft for beds and liquid equipment.")
	if t.kind == "machine":
		var in_hall: bool = view == "bench" and bench_level() >= 2
		var hall_only: bool = B.MACHINES[t.mtype].get("hall_only", false)
		if in_hall and not hall_only:
			return B.t("In a hall you place containers, belts and the final assembly. The other machines sit in the containers.")
		if hall_only and not in_hall:
			return B.t("%s only stands in a hall. Make a New hall on the drawing board (Tab).") % B.t(B.MACHINES[t.mtype].name)
	var grid := grid_of(view)
	var e: Dictionary
	match t.kind:
		"belt": e = Grid.make_belt(x, y, rot)
		"bridge": e = Grid.make_bridge(x, y)
		"splitter": e = Grid.make_splitter(x, y, rot)
		"sorter": e = Grid.make_sorter(x, y, rot, t.get("filter", "metall"))
		"drill":
			if view != "floor":
				return B.t("The drill is placed in the world, on ore.")
			var counts := {}
			var brittle := false
			for dy in 2:
				for dx in 2:
					var it = ore_at(x + dx, y + dy)
					if it != null and not (it in B.HAND_ONLY):
						counts[it] = counts.get(it, 0) + 1
					elif it != null:
						brittle = true
			if counts.is_empty():
				return B.t("Crystal cracks under the drill. Mine it by hand or let an apprentice do it.") if brittle else B.t("The drill must stand on ore.")
			var best = null
			for it in counts:
				if best == null or counts[it] > counts[best]:
					best = it
			e = Grid.make_drill(x, y, rot, best)
		"power":
			if view != "floor":
				return B.t("Power poles and power plants are placed in the world.")
			e = Grid.make_power(t.ptype, x, y, rot)
		"rela":
			if view != "floor":
				return B.t("The field relay is placed in the world.")
			e = Grid.make_rela(x, y, rot)
		"odling":
			e = Grid.make_bed(x, y, rot)
		"vatska":
			e = Grid.make_fluid(t.vt, x, y, rot)
			var issue := prepare_fluid(e, grid.fluid_links(e))
			if issue != "":
				return issue
		"lager", "central":
			if view != "floor":
				return B.t("The storage is placed in the world.")
			e = Grid.make_sink(x, y, rot, "depot")
			e["inv"] = {}
			if t.kind == "central":
				e.w = 2
				e.h = 2
				var no := 1
				for depot in depots():
					no = maxi(no, int(depot.get("hub", 0)) + 1)
				e.hub = no
				e.lanes = [{"item": "", "per_min": 0, "cooldown": 0}, {"item": "", "per_min": 0, "cooldown": 0}]
		"matare":
			if view != "floor":
				return B.t("The feeder is placed in the world.")
			e = Grid.make_source(x, y, rot, "kristall", "feeder", 0, B.FEEDER_CAP, 0)
		"machine":
			if view == "floor":
				return B.t("Machines are built inside the workbench (E). In the world there are drills, belts and containers.")
			var d: Dictionary = B.MACHINES[t.mtype]
			var recipe = t.get("recipe", null)
			if d.fixed != "":
				recipe = d.fixed
			elif Engineering.active(self):
				recipe = Engineering.RECIPE
			elif recipe != null and not assembler_recipe(recipe):
				recipe = null
			e = Grid.make_machine(t.mtype, x, y, rot, recipe)
		_:
			return B.t("Unknown tool.")
	if t.kind in ["drill", "machine"] and t.get("far_outlet", false):
		e.far_outlet = true
	if not in_bounds(view, e.x, e.y, e.w, e.h):
		return B.t("Outside the frame.") if view == "bench" else ground_error(e.x, e.y, e.w, e.h, lunar)
	# bandbron läggs ovanpå ett befintligt band: bandet ersätts och varan följer med
	var under = grid.at(x, y) if t.kind == "bridge" else null
	if under != null and under.kind != "belt":
		return B.t("The belt bridge is laid on a belt or an empty tile.")
	if under == null and not grid.is_free(e.x, e.y, e.w, e.h):
		return B.t("Occupied.")
	if view == "floor":
		if check_reach and not in_reach(e.x, e.y, e.w, e.h):
			return B.t("Too far away – go closer.")
		if not pack_vans.is_empty() and RobotPath._solid(self,e) and covers_pack(e.x,e.y,e.w,e.h):
			return B.t("The supply van is in the way. Call it from a clear spot.")
		if SOLID.has(e.kind) and covers_player(e.x, e.y, e.w, e.h):
			return B.t("Your character is in the way.")
	if view == "floor" and starter_count(t) > 0:
		e.starter = true
	var cost := {} if t.has("prototype") else Grid.entity_cost(e)
	if _pays_on(view):
		var payment := try_pay(cost)
		if payment != "":
			return payment
	if under != null:
		if _pays_on(view):
			refund(Grid.entity_cost(under))
		if under.item != null:
			e.lanes[int(under.rot) % 2] = {"item": under.item, "dir": under.rot, "prog": grid.belt_prog(under)}
		grid.remove(under.id)
	grid.add(e)
	if t.has("prototype"):
		Trial.mount(self, e, t.prototype, true)
	if view == "floor":
		if e.get("starter", false):
			power_kit[e.ptype] -= 1
		_drop_sites_under(e.x, e.y, e.w, e.h)
	log_event("build", {"view": view, "kind": e.kind, "mtype": e.get("mtype", "")})
	return null

func set_rot(view: String, x: int, y: int, rot: int) -> void:
	var grid := grid_of(view)
	var e = grid.at(x, y)
	if e != null and e.kind in ["belt", "splitter", "sorter"] and e.rot != rot:
		e.rot = rot
		grid.touch()

## Lokala ångrakommandon. De ingår inte i nätets CMD_ARGS.
func restore_belt(view: String, x: int, y: int, rot: int):
	var grid := grid_of(view)
	var bridge = grid.at(x, y)
	if bridge == null or bridge.kind != "bridge" or (view == "floor" and not in_reach(x, y)):
		return B.t("The building has changed or is out of reach.")
	var belt := Grid.make_belt(x, y, rot)
	var lane = bridge.lanes[rot % 2]
	if lane != null:
		belt.item = lane.item
		belt.prog = lane.prog
	if _pays_on(view):
		var payment := try_pay(Grid.cost_diff(Grid.entity_cost(belt), Grid.entity_cost(bridge)))
		if payment != "":
			return payment
		var crossing = bridge.lanes[1 - rot % 2]
		if crossing != null:
			_recover({crossing.item:1}, view == "bench")
	Trial.release(self, bridge)
	grid.remove(bridge.id)
	grid.add(belt)
	log_event("remove", {"view": view, "kind": "bridge"})
	log_event("build", {"view": view, "kind": "belt"})
	return null

func undo_free_copy(view: String, x: int, y: int):
	var e = world.at(x, y)
	if view != "floor" or e == null or e.kind != "instance" or not in_reach(e.x, e.y, e.w, e.h):
		return B.t("The building has changed or is out of reach.")
	_recover(Grid.contents(e, self))
	world.remove(e.id)
	free_copies += 1
	log_event("copy_removed", {"module": e.module_id, "version": e.version})
	return null

func remove_at(view: String, x: int, y: int, check_reach := true):
	var grid := grid_of(view)
	var e = grid.at(x, y)
	if e == null:
		return null
	var remote_rel = null
	if view == "floor" and check_reach and not in_reach(e.x, e.y, e.w, e.h):
		remote_rel = relay_covering(e.x, e.y, e.w, e.h)
		if remote_rel == null:
			return reach_error(e.x, e.y, e.w, e.h, true)
	if e.kind == "workbench":
		return B.t("The workbench stays.")
	if e.kind == "source" and e.role != "feeder":
		if view == "bench" and e.get("port_id", "") != "" and phase == "floor":
			return remove_port(e.port_id)
		return B.t("It can't be demolished.")
	if e.kind == "sink" and e.role != "depot":
		if view == "bench" and e.get("port_id", "") != "" and phase == "floor":
			return remove_port(e.port_id)
		return B.t("It can't be demolished.")
	var cargo := Grid.contents(e, self) if _pays_on(view) else {}
	# Fjärrivning är atomisk. Både byggdelar och last måste få plats i utposten.
	if remote_rel != null:
		var back := Grid.entity_cost(e, self)
		var ecen := Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0)
		var skip := int(e.id) if (e.kind == "sink" and e.role == "depot") else -1
		if not _deposit_to_relay(Grid.add_cost(back, cargo), remote_rel, ecen, skip):
			return B.t("Place a storage with room at the outpost to demolish remotely.")
		Trial.release(self, e)
		grid.remove(e.id)
		if e.get("starter", false):
			power_kit[e.ptype] += 1
		if e.kind == "instance":
			log_event("copy_removed", {"module": e.module_id, "version": e.version})
		elif e.kind == "source" and e.role == "feeder":
			log_event("remove", {"view": view, "kind": "matare"})
		else:
			log_event("remove", {"view": view, "kind": e.kind})
		return null
	if _pays_on(view):
		refund(Grid.entity_cost(e, self))
		_recover(cargo, view == "bench")
	Trial.release(self, e)
	grid.remove(e.id)
	if e.get("starter", false):
		power_kit[e.ptype] += 1
	if e.kind == "instance":
		log_event("copy_removed", {"module": e.module_id, "version": e.version})
	else:
		log_event("remove", {"view": view, "kind": "matare" if e.kind == "source" else e.kind})
	return null

func bench_data() -> Dictionary:
	return {"frame": bench.frame, "grid": bench.grid.to_data(), "ports": bench.ports, "editing": bench.editing, "name": bench.name, "level": bench_level()}

func restore_bench(data: Dictionary) -> void:
	bench = {"frame": data.frame, "grid": Grid.from_data(data.grid), "ports": data.ports, "editing": data.editing, "name": data.name, "level": int(data.get("level", 1))}
	bench_hist = []

func engineering_board(enter: bool, draft_name: String) -> String:
	return Engineering.switch_board(self, enter, draft_name)

func reset_engineering(stamp: int) -> String:
	if not Engineering.active(self) or stamp != SealPlan.signature(self):
		return B.t("The drawing board has already changed.")
	engineering.erase("report")
	Engineering.start(self)
	return ""

func assembler_recipe(recipe: String) -> bool:
	if Engineering.active(self):
		return recipe == Engineering.RECIPE
	return has_unlock("recipe:" + recipe)

func set_recipe(id: int, recipe: String) -> void:
	var e = bench.grid.find_id(id)
	if e == null or e.kind != "machine" or B.MACHINES[e.mtype].fixed != "":
		return
	if not assembler_recipe(recipe):
		return
	if phase == "bench" and e.recipe != recipe:
		_recover(Grid.contents(e), true, true)
	bench.grid.change_recipe(e, recipe)
	log_event("recipe", {"recipe": recipe})

func set_sorter_filter(view: String, id: int, item: String) -> void:
	var g := grid_of(view)
	var e = g.find_id(id)
	if e != null and e.kind == "sorter":
		g.change_filter(e, item)

# ---------- ram och portar (ritbordet) ----------

func port_at_cell(x: int, y: int):
	var w: int = bench.frame.x
	var h: int = bench.frame.y
	if x == -1 and y >= 0 and y < h: return {"edge": 3, "offset": y}
	if x == w and y >= 0 and y < h: return {"edge": 1, "offset": y}
	if y == -1 and x >= 0 and x < w: return {"edge": 0, "offset": x}
	if y == h and x >= 0 and x < w: return {"edge": 2, "offset": x}
	return null

## Följ ett inkommande band till en entydig containerport. Stanna vid
## luckor, korsningar, mötande band och slingor i stället för att gissa.
func _hall_input_item(cell: Vector2i, dir: int) -> String:
	var g: Grid = bench.grid
	for step in g.entities.size():
		cell += Vector2i(Grid.DX[dir], Grid.DY[dir])
		var e = g.at(cell.x, cell.y)
		if e == null:
			break
		if e.kind == "instance":
			for p in Grid.instance_ports(e, self):
				if p.ax == cell.x and p.ay == cell.y and p.dir == "in" and p.outward == Grid.opposite(dir):
					var v = get_version(e.module_id, e.version)
					for input in v.card.inputs:
						if input.port == p.id and input.item == p.item:
							return input.item
			break
		if e.kind != "belt" or e.rot == Grid.opposite(dir) or (step == 0 and e.rot != dir):
			break
		dir = e.rot
	return ""

## Gamla hallar kan ha förlorat fungerande portar när ett samlingsband
## var fullt. Erbjud bara lediga lägen, även på den hopvikta lådan.
func missing_hall_inputs() -> Array:
	var result := []
	if phase != "floor" or bench_level() != 2:
		return result
	var taken := {}
	for p in bench.ports:
		taken[Vector2i(p.edge, int(p.offset) / 2)] = true
	for edge in 4:
		for offset in Grid.edge_length(edge, bench.frame):
			var slot := Vector2i(edge, offset / 2)
			if taken.has(slot):
				continue
			var p := {"edge": edge, "offset": offset, "dir": "in"}
			var item := _hall_input_item(Grid.bench_port_cell(p, bench.frame), Grid.opposite(edge))
			if item != "":
				p.item = item
				result.append(p)
				taken[slot] = true
	return result

func add_hall_inputs(signature: int):
	var ports := missing_hall_inputs()
	if ports.is_empty() or hash(ports) != signature:
		return B.t("The hall has changed. Check the suggested inputs again.")
	bench.ports.append_array(ports)
	sync_bench_ports()
	return null

func place_port(x: int, y: int, dir: String, item):
	if Engineering.active(self) and dir == "in" and item not in Engineering.INPUTS:
		return Engineering.advice("frame")
	if phase != "floor":
		return B.t("Ports can only be moved once the floor is open.")
	var a = port_at_cell(x, y)
	if a == null:
		return B.t("Ports are placed on the edge of the frame, outside the grid.")
	bench.ports = bench.ports.filter(func(p): return not (p.edge == a.edge and p.offset == a.offset))
	bench.ports.append({"edge": a.edge, "offset": a.offset, "dir": dir, "item": item if dir == "in" else null})
	sync_bench_ports()
	log_event("port", {"act": "place", "dir": dir, "item": item})
	return null

func remove_port(id: String):
	if phase != "floor":
		return B.t("Ports can only be moved once the floor is open.")
	bench.ports = bench.ports.filter(func(p): return Grid.port_id(p) != id)
	sync_bench_ports()
	log_event("port", {"act": "remove"})
	return null

func set_frame(w: int, h: int):
	if Engineering.active(self):
		return Engineering.advice("frame")
	if phase != "floor":
		return B.t("The frame can only be changed once the floor is open.")
	w = clampi(w, 2, max_frame().x)
	h = clampi(h, 2, max_frame().y)
	for e in bench.grid.entities:
		if e.kind == "source" or e.kind == "sink":
			continue
		if e.x + e.w > w or e.y + e.h > h:
			return B.t("Something stands outside the new frame. Move it first.")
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

## Portarna på ritbordet som skulle hamna på samma ruta på lådan, parvis i ordning.
func clashing_ports() -> Array:
	var bad: Array = Grid.port_collisions(bench.ports)
	var out := []
	for id in bad:
		for p in bench.ports:
			if Grid.port_id(p) == id:
				out.append(p)
				break
	return out

static func port_label(p: Dictionary) -> String:
	var it = p.get("item")
	if it != null and B.ITEM_INFO.has(it):
		return "%s (%s)" % [B.t(B.ITEM_INFO[it].name), B.t("in port") if p.dir == "in" else B.t("out port")]
	return B.t("An in port") if p.dir == "in" else B.t("An out port")

func begin_seal() -> Dictionary:
	if phase == "bench" and not has_unlock("floor"):
		return {"error": B.t("Deliver 20 motors first.")}
	var clash := clashing_ports()
	if clash.size() > 0:
		var names: Array = clash.slice(0, 2).map(func(p): return port_label(p))
		return {"error": B.t("%s and %s end up on the same tile of the box: two tiles at the edge become one. Move one of them a step, so that there is an empty tile between them. They blink red.") % [names[0], names[1]]}
	return {"job": SealPlan.new(self)}

static func _same_port(a: Dictionary, b: Dictionary) -> bool:
	return a.cx == b.cx and a.cy == b.cy and a.outward == b.outward and a.dir == b.dir and a.item == b.item

static func rate_changes(prev: Dictionary, v: Dictionary, side: String) -> Array:
	var before := _rate_by_item(prev, side)
	var after := _rate_by_item(v, side)
	var items := before.duplicate()
	items.merge(after)
	var rates := []
	for it in items:
		rates.append({"item": it, "before": before.get(it, 0.0), "after": after.get(it, 0.0)})
	return rates

static func changed_ports(prev: Dictionary, v: Dictionary) -> Dictionary:
	var newp := Grid.box_ports(v.frame, v.ports, 0)
	var oldp := Grid.box_ports(prev.frame, prev.ports, 0)
	var changes := []
	for q in oldp:
		if not newp.any(func(n): return _same_port(n, q)):
			changes.append(q.id)
	var added := []
	for n in newp:
		if not oldp.any(func(q): return _same_port(n, q)):
			added.append(n.id)
	return {"port_changes": changes, "new_ports": added.size(), "added": added}

func _impact(mid: String, v: Dictionary) -> Dictionary:
	var prev: Dictionary = get_module(mid).versions[-1]
	var info := changed_ports(prev, v)
	info.merge({"module_id": mid, "next": v, "prev": prev, "copies": 0, "blocked": 0,
		"cost_per_copy": Grid.cost_diff(v.card.cost, prev.card.cost), "total": {}, "refund": {},
		"rates": rate_changes(prev, v, "outputs"), "inputs": rate_changes(prev, v, "inputs"),
		"obstacles": [], "locations": []})
	for e in containers():
		if e.module_id != mid:
			continue
		info.copies += 1
		var space := upgrade_space(e, v)
		if space.error != "":
			info.blocked += 1
			info.obstacles.append({"x": e.x, "y": e.y, "reason": space.error})
			continue
		var diff := upgrade_cost(e, v)
		info.locations.append({"x": e.x, "y": e.y, "version": e.version, "cost": diff})
		for it in diff:
			var dest: Dictionary = info.total if diff[it] > 0 else info.refund
			dest[it] = dest.get(it, 0) + absi(diff[it])
	return info

## Byggnader kan tillkomma, rivas eller betala en äldre uppdatering medan
## dialogen är öppen. Prissätt då samma prov på nytt utan att mäta om.
func price_preview(mid: String, v: Dictionary, stamp: int, removed: Array, halls: Array) -> Dictionary:
	var pv := _impact(mid, v)
	pv.stamp = stamp
	pv.removed = removed
	pv.halls = []
	pv.all_cost = pv.total.duplicate()
	pv.all_refund = pv.refund.duplicate()
	for h in halls:
		if h.get("issue", "") != "":
			var count := containers().filter(func(e): return e.module_id == h.module_id).size()
			pv.halls.append({"module_id": h.module_id, "issue": h.issue, "copies": count})
			continue
		var impact := _impact(h.module_id, h.next)
		pv.halls.append(impact)
		pv.all_cost = Grid.add_cost(pv.all_cost, impact.total)
		pv.all_refund = Grid.add_cost(pv.all_refund, impact.refund)
	return pv

## Samma beräkning i spelet, kampanjprovet och nätkommandon.
func seal(name := "", job = null) -> Dictionary:
	if job == null:
		var start := begin_seal()
		if start.has("error"):
			return start
		job = start.job
		job.run()
	var exam := Engineering.active(self)
	if job.stamp != SealPlan.signature(self):
		return {"error": B.t("The design or research changed. Seal again to run a new test.")}
	if exam and not job.next.is_empty():
		var report := Engineering.assess(self, job.next, job.stalls)
		engineering.report = report
		if report.reason != "":
			return {"error":Engineering.advice(report.reason), "report":report}
		name = "Motor pair"
	if job.error != "":
		if not job.blocked_feed.is_empty():
			var b: Dictionary = job.blocked_feed
			var direction: String = [B.t("north"), B.t("east"), B.t("south"), B.t("west")][b.dir]
			var part_name := B.t("Splitter") if b.kind == "splitter" else B.t("Sorter")
			return {"error":B.t("%s is stuck. %s in column %d, row %d needs its arrow pointing %s to accept this belt.") % [B.item_name(b.item), part_name, b.column, b.row, direction]}
		if phase == "bench" and not job.next.is_empty() and job.next.card.outputs.is_empty() and not bench.grid.output_gap("motor", bench.frame).is_empty():
			return {"error": B.t("No motors reached Stores in the test. Connect the assembler to Stores with a belt, then seal again.")}
		return {"error": B.t(job.error)}
	var v: Dictionary = job.next
	var b := bench
	if b.editing != null:
		return {"preview": price_preview(b.editing, v, job.stamp, job.removed, job.halls)}
	var id := "m%d" % next_module_id
	next_module_id += 1
	var dd := {"id": id, "name": name if name != "" else default_name(v), "versions": [v]}
	library.append(dd)
	var first := phase == "bench"
	log_event("seal", {"module": id, "first": first})
	if exam:
		Engineering.complete(self, id)
		return {"module_id":id, "engineering":true, "removed":job.removed}
	if first:
		var cargo := {}
		for part in b.grid.entities:
			cargo = Grid.add_cost(cargo, Grid.contents(part, self))
		_recover(cargo, true, true)
		phase = "floor"
		free_copies = 1
		say(B.t("Place your first container and feed it by belt from the drills. The garage now houses the invention workshop (F). Open the drawing board with Tab."))
		var o = current_order()
		if o != null:
			say(B.t(o.flavor))
		_clear_bench()
		b.frame = Vector2i(B.BENCH_W, B.BENCH_H)
		b.ports = B.DEFAULT_PORTS.duplicate(true)
		b.editing = null
		b.name = ""
		b.level = 1
		sync_bench_ports()
	else:
		b.editing = id
		b.name = dd.name
	return {"module_id": id, "removed": job.removed}

static func default_name(v: Dictionary) -> String:
	var names := {"plat": "Plate line", "trad": "Wire line", "wafer": "Wafer line", "motor": "Motor line", "ram": "Frame line", "lins": "Lens line",
		"kretskort": "Circuit board line", "sensor": "Sensor line", "servo": "Servo line", "sondmodul": "Probe line", "laser": "Laser line",
		"tryckkarl": "Pressure vessel line", "navigator": "Navigator line", "kraftmodul": "Power module line"}
	var hall: bool = int(v.get("level", 1)) >= 2
	if v.card.outputs.size() > 0:
		if hall:
			return B.item_name(v.card.outputs[0].item) + "hall"
		return names.get(v.card.outputs[0].item, "Module")
	return "Hall" if hall else "Module"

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
	_publish(pv)
	log_event("reseal", {"module": d.id, "choice": choice, "version": d.versions.size(), "copies": pv.copies, "blocked": pv.blocked})
	for h in pv.halls:
		var hall = get_module(h.module_id)
		match h.get("issue", ""):
			"space":
				say(B.t("%s no longer fits in %s. Open the hall on the drawing board and make room.") % [B.tname(d.name), B.tname(hall.name)])
			"ports":
				say(B.t("%s gives nothing with the new %s. Open the hall on the drawing board and re-lay the belts.") % [B.tname(hall.name), B.tname(d.name)])
			_:
				_publish(h)
				var n: int = hall.versions.size()
				log_event("reseal", {"module": hall.id, "choice": "wave", "version": n, "from": d.id})
				say(B.t("%s follows: v%d contains the new %s.") % [B.tname(hall.name), n, B.tname(d.name)])
	return d.id

func _publish(change: Dictionary) -> void:
	var m = get_module(change.module_id)
	m.versions.append(change.next)
	for e in containers():
		if e.module_id == m.id:
			e.stale = upgrade_space(e, change.next).error != ""
			e.pending = null if e.stale else m.versions.size()

## En hall som tidigare inte kunde följa med kan repareras i utkastet.
func refresh_part(mid: String):
	var m = get_module(mid)
	if bench_level() != 2 or m == null or not mid in old_parts({"entities": bench.grid.entities}):
		return B.t("Open a hall with an older container first.")
	var g := Grid.new()
	for e in Grid.clean_copy(bench.grid.entities):
		g.add(e)
	if not SealPlan.bump(g, bench.frame, mid, m.versions.size(), m.versions[-1].frame):
		return B.t("Make space in the hall or enlarge the frame, then try again.")
	SealPlan.bump(bench.grid, bench.frame, mid, m.versions.size(), m.versions[-1].frame)
	return null

func confirm_reseal(choice: String, stamp: int):
	if stamp != SealPlan.signature(self):
		return B.t("The design or research changed. Seal again to run a new test.")
	return reseal(choice)

## Omförsegling som ett enda kommando: mäter bänken som den är just nu och uppdaterar eller förgrenar.
## null om det gick, annars ett felmeddelande.
func reseal(choice: String):
	if bench.editing == null:
		return B.t("There is no module to seal again.")
	var r := seal()
	if not r.has("preview"):
		return r.get("error", B.t("Could not seal again."))
	apply_reseal(r.preview, choice)
	return null

func retry_upgrade(inst_id: int) -> void:
	var e = world.find_id(inst_id)
	if e == null or e.kind != "instance":
		return
	var d = get_module(e.module_id)
	if e.version < d.versions.size():
		e.pending = d.versions.size()
		e.stale = false

# ---------- kopior ----------

func place_copy(module_id: String, x: int, y: int, rot: int, check_reach := true, view := "floor"):
	var d = get_module(module_id)
	if d == null:
		return B.t("Unknown module.")
	var n: int = d.versions.size()
	var v: Dictionary = d.versions[n - 1]
	var e := Grid.make_instance(module_id, n, x, y, rot, v.frame)
	if view == "bench":
		# på ritbordet: en container ställs i en hall, och den kostar ingenting förrän hallen ställs ut
		if bench_level() < 2:
			return B.t("Containers are placed in the world, or in a hall on the drawing board.")
		if int(v.get("level", 1)) >= bench_level():
			return B.t("A hall can't stand in a hall.")
		if not in_bounds("bench", e.x, e.y, e.w, e.h):
			return B.t("Outside the frame.")
		if not bench.grid.is_free(e.x, e.y, e.w, e.h):
			return B.t("Occupied.")
		bench.grid.add(e)
		log_event("copy_placed", {"module": module_id, "version": n, "view": "bench"})
		return null
	if not in_bounds("floor", e.x, e.y, e.w, e.h):
		return ground_error(e.x, e.y, e.w, e.h, lunar)
	if not world.is_free(e.x, e.y, e.w, e.h):
		return B.t("Occupied.")
	if check_reach and not in_reach(e.x, e.y, e.w, e.h):
		return B.t("Too far away – go closer.")
	if covers_pack(e.x,e.y,e.w,e.h):
		return B.t("The supply van is in the way. Call it from a clear spot.")
	if covers_player(e.x, e.y, e.w, e.h):
		return B.t("Your character is in the way.")
	var free := free_copies > 0
	if not free:
		var payment := try_pay(v.card.cost)
		if payment != "":
			return payment
	else:
		free_copies -= 1
	world.add(e)
	_drop_sites_under(e.x, e.y, e.w, e.h)
	log_event("copy_placed", {"module": module_id, "version": n, "free": free})
	return null

# ---------- ritbordet ----------

func _clear_bench() -> void:
	var g: Grid = bench.grid
	for e in g.entities.duplicate():
		if e.kind != "source" and e.kind != "sink":
			g.remove(e.id)

func new_design() -> void:
	if phase != "floor" or Engineering.active(self):
		return
	_clear_bench()
	bench.frame = Vector2i(B.BENCH_W, B.BENCH_H)
	bench.ports = B.DEFAULT_PORTS.duplicate(true)
	bench.editing = null
	bench.name = ""
	bench.level = 1
	sync_bench_ports()
	log_event("new_design")

func can_try_example(kind: String) -> bool:
	if phase != "floor" or Engineering.active(self):
		return false
	match kind:
		"plantskola": return has_unlock("plantskola") and has_unlock("odling")
		"tappverk": return has_unlock("vatska") and recipe_known("tryckkarl") and item_catalog().has("savbark")
		"kraftmodul": return has_unlock("batteri") and recipe_known("batteri") and recipe_known("kraftmodul") and has_unlock("splitter") and has_unlock("montering")
		"skordare": return has_unlock("odling") and has_unlock("skordare")
		"raffinaderi": return has_unlock("vatska") and has_unlock("aluminium") and item_catalog().has("is")
	return false

## Vanliga redigerbara ritningar. Bekräftelsen gäller bara det utkast man sett.
func process_example(kind: String, stamp: int):
	if not can_try_example(kind) or SealPlan.signature(self) != stamp:
		return B.t("The drawing board has already changed.")
	new_design()
	var g: Grid = bench.grid
	if kind == "kraftmodul":
		# Tomma batterier delas mellan laddarna. Båda lämnar till bandet i mitten.
		bench.ports = [{"edge":3, "offset":3, "dir":"in", "item":"litium"},
			{"edge":0, "offset":2, "dir":"in", "item":"grafit"},
			{"edge":2, "offset":2, "dir":"in", "item":"koppar"},
			{"edge":0, "offset":8, "dir":"in", "item":"aluminium"},
			{"edge":2, "offset":8, "dir":"in", "item":"kretskort"},
			{"edge":1, "offset":3, "dir":"out", "item":null}]
		for x in [2, 8]:
			for y in 3:
				g.add(Grid.make_belt(x, y, 2))
				g.add(Grid.make_belt(x, 7 - y, 0))
		g.add(Grid.make_belt(0, 3, 1))
		g.add(Grid.make_machine("montering", 1, 3, 1, "batteri"))
		g.add(Grid.make_splitter(3, 3, 1))
		for y in [2, 4]:
			g.add(Grid.make_belt(3, y, 1))
			g.add(Grid.make_belt(6, y, 2 if y == 2 else 0))
		for y in [1, 4]:
			g.add(Grid.make_fluid("laddare", 4, y, 0))
		g.add(Grid.make_belt(6, 3, 1))
		g.add(Grid.make_machine("montering", 7, 3, 1, "kraftmodul"))
		g.add(Grid.make_belt(9, 3, 1))
		sync_bench_ports()
		return null
	if kind == "plantskola":
		bench.frame = Vector2i(4, 4)
		bench.ports = [{"edge":3, "offset":1, "dir":"in", "item":"savbark"},
			{"edge":1, "offset":1, "dir":"out", "item":null}]
		g.add(Grid.make_belt(0, 1, 1))
		g.add(Grid.make_machine("plantskola", 1, 1, 1))
		g.add(Grid.make_belt(2, 1, 1))
		g.add(Grid.make_belt(3, 1, 1))
		sync_bench_ports()
		return null
	if kind == "tappverk":
		# Håll råsav och biodrivmedel i var sitt nät. Kärl kommer från söder.
		bench.ports = [{"edge":3, "offset":3, "dir":"in", "item":"savbark"},
			{"edge":2, "offset":7, "dir":"in", "item":"tryckkarl"},
			{"edge":1, "offset":3, "dir":"out", "item":null}]
		g.add(Grid.make_belt(0, 3, 1))
		g.add(Grid.make_fluid("extraktor", 1, 3, 0))
		g.add(Grid.make_fluid("ror", 3, 3, 0))
		g.add(Grid.make_fluid("destillator", 4, 3, 0))
		g.add(Grid.make_fluid("ror", 6, 3, 0))
		g.add(Grid.make_fluid("tappverk", 7, 3, 0))
		g.add(Grid.make_belt(9, 3, 1))
		for y in range(5, bench.frame.y):
			g.add(Grid.make_belt(7, y, 0))
		sync_bench_ports()
		return null
	var harvest := kind == "skordare"
	bench.ports = [{"edge":3, "offset":5, "dir":"in", "item":"savskott" if harvest else "bauxit"},
		{"edge":1, "offset":5, "dir":"out", "item":null}]
	for x in 4:
		g.add(Grid.make_belt(x, 5, 1))
	if harvest:
		g.add(Grid.make_bed(3, 0))
		g.add(Grid.make_bed(6, 0))
	else:
		bench.ports.append({"edge":3, "offset":1, "dir":"in", "item":"is"})
		g.add(Grid.make_belt(0, 1, 1))
		g.add(Grid.make_fluid("smaltare", 1, 1, 0))
		for cell in [Vector2i(3, 2), Vector2i(4, 2), Vector2i(4, 3)]:
			g.add(Grid.make_fluid("ror", cell.x, cell.y, 0))
	var station := g.add(Grid.make_fluid(kind, 4, 4, 0))
	for x in range(station.x + station.w, bench.frame.x):
		g.add(Grid.make_belt(x, 5, 1))
	sync_bench_ports()
	return null

## Ett tomt utkast för en hall: större ram, och containrar i stället för maskiner.
func new_hall():
	if Engineering.active(self):
		return B.t("Pause the engineering challenge first.")
	if phase != "floor" or not has_unlock("hall"):
		return B.t("Research the Hall first (F).")
	if library.is_empty():
		return B.t("Seal a container first. The hall is built from containers.")
	_clear_bench()
	bench.frame = B.HALL_START
	bench.ports = B.HALL_PORTS.duplicate(true)
	bench.editing = null
	bench.name = ""
	bench.level = 2
	sync_bench_ports()
	log_event("new_design", {"level": 2})
	return null

func open_module(module_id: String) -> void:
	if Engineering.active(self):
		return
	var d = get_module(module_id)
	if d == null:
		return
	var v: Dictionary = d.versions[-1]
	_clear_bench()
	bench.frame = v.frame
	bench.ports = v.get("draft_ports", v.ports).duplicate(true)
	for e in Grid.clean_copy(v.entities):
		e.erase("id")
		bench.grid.add(e)
	bench.editing = module_id
	bench.name = d.name
	bench.level = int(v.get("level", 1))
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

const FIELDS := ["first_landing", "industry", "first_motor_docked", "first_steps", "power_kit", "tick_n", "play_ms", "phase", "store", "unlocks", "order_idx", "order_count", "flow_hold", "payload", "flow_buckets",
	"flow_cur", "side_idx", "side_count", "side_hold", "ice_idx", "ice_count", "ice_hold", "ore_used", "discoveries", "research_done", "trials", "ideas", "fieldwork", "engineering", "research_active", "research_paid", "research_queue", "workshop", "workshop_haul", "library", "next_module_id", "player", "cars", "car_no", "in_car", "mined_total", "free_copies", "records", "log", "last_action_ms", "messages", "craft", "craft_prog", "crew", "tree", "robots", "chores", "next_robot_id", "next_chore_id",
	"templates", "next_template_id", "sites", "next_site_id", "beds", "carriers", "next_carrier_id", "lines", "couriers", "next_courier", "pack_vans", "felled", "chop_hits"]

func to_text() -> String:
	return var_to_str(to_dict())

## Loggrader ändras aldrig. Autospararen läser också förseglade versioner
## och färdiga elmätningar direkt. Spelbara kopior får egna ritningar.
func snapshot(for_disk := false) -> Dictionary:
	var d := to_dict()
	d.log = null
	if for_disk:
		d.library = null
		d.power_meter = null
		d.world.entities = null
	d = d.duplicate(true)
	d.log = log.duplicate()
	if for_disk:
		d.world.entities = world.snapshot_entities()
		d.library = []
		for m in library:
			# Namn och versionslistor kan ändras. En redigering i ritbordet
			# arbetar på en kopia och publicerar en ny version.
			var module: Dictionary = m.duplicate()
			module.versions = m.versions.duplicate()
			d.library.append(module)
		d.power_meter = power_meter.snapshot()
	return d

## För nätet: binärt, så att decimaltalen kommer fram exakt. Text avrundar dem i sista siffran,
## och då går två datorer isär.
func to_bytes() -> PackedByteArray:
	var d := to_dict()
	d.log = [] # speltestloggen är värdens egen
	return var_to_bytes(d)

static func from_bytes(b: PackedByteArray):
	return from_dict(bytes_to_var(b))

func to_dict() -> Dictionary:
	var d := {"save_version": SAVE_VERSION, "building_rotation": true}
	for f in FIELDS:
		d[f] = get(f)
	d.bench = bench_data()
	d.world = world.to_data()
	d.production = production.data()
	if not journey.is_empty():
		d.journey = journey
	d.power_meter = power_meter.data()
	exploration.update(self)
	d.exploration = exploration.data()
	if flight != null:
		d["flight"] = flight.data()
	return d

static func from_text(txt: String):
	return from_dict(str_to_var(txt))

static func from_dict(d):
	if typeof(d) != TYPE_DICTIONARY or d.get("save_version", 0) != SAVE_VERSION:
		return null
	var s := Game.new()
	for f in FIELDS:
		if d.has(f):
			s.set(f, d[f])
	s.restore_bench(d.bench)
	s.world = Grid.from_data(d.world)
	# Äldre fabriker kan redan ha lämnat fler delar än den nya kostnaden.
	if s.research_active == "slutmontering":
		var price := s.research_cost(s.research_active)
		for it in price:
			var extra := int(s.research_paid.get(it, 0)) - int(price[it])
			if extra > 0:
				s.research_paid[it] = price[it]
				s.workshop[it] = int(s.workshop.get(it, 0)) + extra
	# Redan påbörjade och köade aluminiumprojekt behåller sitt avtal.
	if not d.has("fieldwork") and (s.research_active == "aluminium" or "aluminium" in s.research_queue or s.research_is_done("aluminium")):
		s.fieldwork.stage = "legacy"
	if not d.has("first_motor_docked"):
		s.first_motor_docked = s.flow_buckets.has("motor") or s.flow_cur.has("motor")
	if not d.has("first_steps"):
		if s.first_motor_docked or s.order_idx > 3 or (s.phase == "floor" and s.world.entities.any(func(e): return e.kind == "instance")):
			s.first_steps.motor = true
		if s.next_chore_id > 1 or not s.chores.is_empty():
			s.first_steps.taught = true
		if s.library.any(func(m): return m.versions.size() > 1):
			s.first_steps.wave = true
	if not d.has("power_kit") and s.has_unlock("floor"):
		# Äldre fabriker behåller sin effekt fram till rivning. Redan köpta
		# verk ger vanlig återbetalning. Gamla byggplatser är också betalda med varor.
		var had_wind := false
		for e in s.world.entities:
			if e.kind == "power" and e.ptype in ["vind", "sol"]:
				e.legacy_power = true
				had_wind = had_wind or e.ptype == "vind"
		if had_wind or s.sites.any(func(q): return q.t.get("ptype") == "vind"):
			if not s.has_unlock("vind"):
				s.unlocks.append("vind")
		else:
			s.power_kit = STARTER_POWER.duplicate()
	s.production.restore(d.get("production", {}), s.tick_n > 0)
	# Äldre fabriker saknar flaggan. Ett nytillverkat kort kan vänta bakom
	# en blockerad utport, så bevara ett sparat false även när statistiken ökat.
	if not d.get("first_steps", {}).has("kretskort"):
		s.first_steps.kretskort = s.production.has_unit("kretskort")
	s.power_meter.restore(d.get("power_meter", {}))
	if not d.get("building_rotation", false):
		# Äldre ritningar sparade verktygets riktning även för fasta modeller.
		# Behåll deras läge och särskilt fraktionatorns gamla 3 × 2 rutor.
		for e in s.world.entities:
			if e.kind == "vatska" and e.vt != "ventil":
				e.rot = 0
		for layout in s.templates + [{"parts": s.sites}]:
			for q in layout.parts:
				if q.t.kind in ["power", "rela", "odling"] or (q.t.kind == "vatska" and q.t.vt != "ventil"):
					q.rot = 0
	# Äldre jordprov ersätts av automatisk avfärd när lasten är klar.
	# En redan påbörjad månlandning fortsätter där den sparades.
	s.journey = d.get("journey", {})
	if d.has("flight") and s.loaded() and d.flight.lunar:
		var p: Dictionary = d.flight.plan
		if p.has("standard") or s.get_version(p.mid, p.version) != null:
			s.flight = Moon.new()
			s.flight.setup(Game.new(), s, p, d.flight)
	if not d.has("cars"):
		s.car = d.get("car")
	s.car_no = clampi(s.car_no, 1, maxi(1, s.cars.size()))
	s.in_car = s.in_car and s.car != null
	s.sync_trucks()
	# Tidigare kunde värdens flak hamna på spelar-id 1 i ett nätspel.
	if not d.has("cars") and s.beds.has(1) and not s.beds.has(0):
		s.beds[0] = s.beds[1]
		s.beds.erase(1)
	# Tidigare gav Sondmodul bara grundreceptet. Befintliga servolinjer behåller sitt recept.
	if s.has_unlock("recipe:sondmodul") and not s.has_unlock("recipe:servo_par"):
		s.unlocks.append("recipe:servo_par")
	# Sista steget i äldre sparningar var den sjunde beställningen.
	if not d.has("payload") and s.expedition_open():
		s.flow_hold = 0
		if not s.has_unlock("recipe:kraftmodul"):
			s.unlocks.append("recipe:kraftmodul")
	if not d.has("lines"):
		for c in s.carriers:
			c.line = c.id
			s._new_line(c.id, c.route)
	if not d.has("tree"):
		# sparning från före forskningsträdet: det som redan är byggt räknas som upplåst
		var had := []
		if s.car != null or not s.crew.is_empty():
			had.append("bil")
		for e in s.world.entities:
			if e.kind == "sink" and e.role == "depot":
				had.append("lager")
			if e.kind == "power" and e.ptype == "kolkraft":
				had.append("kolkraft")
		for u in had:
			if not (u in s.unlocks):
				s.unlocks.append(u)
	s.ore = gen_ore()
	s.ore_cap = gen_ore_cap()
	# Äldre versioner märkte tomma borrar först vid nästa brytförsök.
	for e in s.world.entities:
		if e.kind == "drill" and not e.get("empty", false) and s.drill_ore_left(e) == 0:
			for dy in e.h:
				for dx in e.w:
					if s.ore_used.has(Vector2i(e.x + dx, e.y + dy)):
						e["empty"] = true
	if not d.has("discoveries"):
		for cell in s.ore_used:
			if s.ore.has(cell) and int(s.ore_used[cell]) > 0:
				s.discoveries[s.ore[cell]] = true
		if s.has_unlock("savskott"):
			s.discoveries["ved"] = true
		s.remember_stock()
	s.exploration.restore(s, d.get("exploration"))
	s.mining = null
	return s

extends RefCounted
## Behovsstyrd trafik. En tur är alltid hem – kund – hem. Bara det som
## verkligen har lastats lämnar lagret, returfrakten bokas före avfärd.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Freight = preload("res://scripts/sim/freight.gd")
const Walk = preload("res://scripts/sim/robot_path.gd")
const Road = preload("res://scripts/sim/road.gd")
const MAX_FLEET := 24
const MAX_STOPS := 12
const RANGE_PER_CELL := 600.0
const MODES := ["walk", "moped", "van", "box", "air"]
const VEHICLES := {
	"moped": {"label":"Cargo moped", "slots":4, "speed":8.0, "radius":1, "color":"ffb54d", "cost":{"plat":22, "motor":4, "kretskort":1}},
	"van": {"label":"Delivery truck", "slots":8, "speed":11.0, "radius":2, "color":"41dfcb", "cost":{"plat":42, "stal":12, "motor":6, "kretskort":2}},
	"box": {"label":"Box truck", "slots":24, "speed":9.0, "radius":3, "color":"ff7862", "cost":B.BOX_COST},
	"air": {"label":"Cargo drone", "slots":2, "speed":22.0, "radius":0, "color":"bc9bff", "cost":{"aluminium":16, "motor":6, "kretskort":6, "batteri":2}}
}

static func state_text(v: Dictionary) -> String:
	match v.state:
		"out": return B.t("Picking up supplies") if v.carry.is_empty() else B.t("Delivering")
		"return": return B.t("Returning home")
		"turn": return B.t("Turning")
		"blocked": return B.t("Route blocked")
		"detour": return B.t("Taking a detour")
		"battery": return B.t("Needs a charged battery at home")
		"charging": return B.t("Charging")
		"lost": return B.t("Storage removed")
		"full": return B.t("Home storage full")
		"loading": return B.t("Loading")
	return B.t("Waiting for demand")

static func label(kind: String) -> String:
	return B.t("Apprentices") if kind == "walk" else B.t(VEHICLES[kind].label)

static func depot(s, id: int):
	var e = s.world.find_id(id)
	return e if e != null and e.kind == "sink" and e.role == "depot" else null

static func title(e) -> String:
	if e == null:
		return B.t("Storage removed")
	return Grid.hub_title(e) if e.has("hub") else B.t("Storage (%d, %d)") % [e.x, e.y]

static func vehicle(s, id: int):
	for v in s.couriers:
		if v.id == id:
			return v
	return null

static func serves(v: Dictionary, id: int) -> bool:
	return v.home == id or v.legs.any(func(leg): return leg.id == id)

## På hemvägen pekar to på hemmet. Index hör fortfarande till samma kund.
## När bilen står hemma finns föregående index kvar inför nästa stoppval.
static func trip_stop(v: Dictionary) -> int:
	if v.to == 0:
		return 0
	return v.legs[v.index].id if v.to == v.home and v.index >= 0 else v.to

static func enabled(e: Dictionary, kind: String) -> bool:
	return not e.get("disabled_supply", []).has(kind)

static func priority(e: Dictionary, it: String) -> bool:
	return e.get("urgent", []).has(it)

static func incoming(s, e: Dictionary, it: String) -> int:
	var n := Freight.incoming(s, e, it) if not s.carriers.is_empty() else 0
	for v in s.couriers:
		if v.to == e.id:
			n += int(v.carry.get(it, 0))
		if v.home == e.id:
			n += int(v.booking.get(it, 0))
	return n

static func reserved(s, e: Dictionary, it: String) -> int:
	var n := 0
	for v in s.couriers:
		if v.to == e.id:
			n += int(v.booking.get(it, 0))
	return n

## Vid flera varuslag måste även halvfulla, redan bokade buntar få plats.
static func room(s, e: Dictionary, it: String, except = null, extra := {}) -> int:
	var cargo: Dictionary = extra.duplicate()
	for v in s.couriers:
		if v.to == e.id:
			_add(cargo, v.carry)
		if v.home == e.id:
			_add(cargo, v.booking)
	for r in s.robots:
		var h = r.get("haul")
		if h != null and not is_same(h, except) and h.to == Vector2i(e.x, e.y):
			cargo[h.it] = int(cargo.get(h.it, 0)) + int(h.n)
	for c in s.carriers:
		for item in c.carry:
			if is_same(Freight.destination(s, c, item), e):
				cargo[item] = int(cargo.get(item, 0)) + int(c.carry[item])
	return _free(e, it, cargo)

static func _add(inv: Dictionary, more: Dictionary) -> void:
	for it in more:
		inv[it] = int(inv.get(it, 0)) + int(more[it])

static func _free(e: Dictionary, it: String, extra: Dictionary) -> int:
	if extra.is_empty():
		return Grid.inv_room(e, it)
	var inv: Dictionary = e.get("inv", {}).duplicate()
	_add(inv, extra)
	return maxi(0, Grid.inv_room({"inv":inv}, it, Grid.storage_slots(e)))

static func valid_path(kind: String, path: PackedVector2Array) -> bool:
	if not VEHICLES.has(kind) or path.size() < 2 or path.size() > 2048:
		return false
	var distance := 0.0
	for i in path.size():
		var p := path[i]
		if not p.is_finite() or not B.in_world(floori(p.x), floori(p.y)):
			return false
		if i > 0:
			var d := path[i - 1].distance_to(p)
			if d < 0.05:
				return false
			distance += d
	return distance <= 2600.0

static func clear(s, point: Vector2, kind: String) -> bool:
	if kind == "air":
		return true
	var r: int = VEHICLES[kind].radius
	var base := Vector2i(point.floor())
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if not Walk.clear_cell(s, base + Vector2i(x, y)):
				return false
	return true

static func connect_stores(s, home: int, dest: int, kind: String, id: int, path: PackedVector2Array):
	if not s.has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	if kind == "air" and not s.has_unlock("lastdronare"):
		return B.t("Research Cargo drones first (F).")
	var a = depot(s, home)
	var b = depot(s, dest)
	if a == null or b == null or home == dest:
		return B.t("Choose two different storages.")
	if not valid_path(kind, path) or path[0].distance_to(Grid.storage_center(a)) > 6.0 or path[-1].distance_to(Grid.storage_center(b)) > 6.0:
		return B.t("Check the route between the two storages.")
	if not clear(s, path[0], kind) or not clear(s, path[-1], kind):
		return B.t("Leave more space by the storage or choose a smaller vehicle.")
	var v = vehicle(s, id)
	if id == 0:
		if s.couriers.size() >= MAX_FLEET:
			return B.t("All %d distribution vehicles are in use.") % MAX_FLEET
		var payment: String = s.try_pay(VEHICLES[kind].cost)
		if payment != "":
			return payment
		v = {"id":s.next_courier, "kind":kind, "home":home, "to":0, "legs":[], "index":-1, "way":0,
			"pos":path[0], "dir":_heading(path[1] - path[0]), "state":"idle", "carry":{}, "booking":{},
			"power":0.0, "pause":0, "trips":0, "delivered":0}
		s.next_courier += 1
		s.couriers.append(v)
	elif v == null or v.home != home or v.kind != kind or not path[0].is_equal_approx(v.legs[0].path[0]):
		return B.t("Select the vehicle at its home storage.")
	elif v.legs.size() >= MAX_STOPS or v.legs.any(func(leg): return leg.id == dest):
		return B.t("Choose another stop or start a new vehicle.")
	v.legs.append({"id":dest, "path":path})
	return {"id":v.id}

static func remove(s, id: int, stop: int):
	var v = vehicle(s, id)
	if v == null:
		return B.t("Select a vehicle.")
	if stop != 0:
		if v.legs.size() < 2 or v.to != 0:
			return B.t("Remove a stop at home or dismantle the vehicle.")
		for i in v.legs.size():
			if v.legs[i].id == stop:
				v.legs.remove_at(i)
				v.index = -1
				break
		return null
	s.refund(VEHICLES[v.kind].cost)
	s.refund(v.carry)
	s.couriers.erase(v)
	return null

static func _heading(d: Vector2) -> float:
	return atan2(-d.x, -d.y)

## Välj först prioriterade behov, sedan övriga. Mängder gäller per tur.
static func _manifest(s, src: Dictionary, dst: Dictionary, kind: String) -> Dictionary:
	var cargo := {}
	if not enabled(dst, kind):
		return cargo
	var slots: int = VEHICLES[kind].slots
	for urgent in [true, false]:
		for it in dst.get("want", {}):
			if priority(dst, it) != urgent or int(src.get("inv", {}).get(it, 0)) <= 0:
				continue
			var n := mini(s.haul_offer(src, dst, it), s.haul_short(dst, it))
			if n <= 0:
				continue
			n = mini(n, Grid.inv_room({"inv":cargo}, it, slots))
			if not cargo.is_empty():
				n = mini(n, room(s, dst, it, null, cargo))
			if n > 0:
				cargo[it] = n
	return cargo

static func _pick(s, v: Dictionary, home: Dictionary) -> Dictionary:
	var best := {}
	var lost := false
	for j in v.legs.size():
		var i: int = (v.index + 1 + j) % v.legs.size()
		var e = depot(s, v.legs[i].id)
		if e == null:
			lost = true
			continue
		var send := _manifest(s, home, e, v.kind)
		var back := _manifest(s, e, home, v.kind)
		if send.is_empty() and back.is_empty():
			continue
		var choice := {"i":i, "send":send, "back":back}
		if send.keys().any(func(it): return priority(e, it)) or back.keys().any(func(it): return priority(home, it)):
			return choice
		if best.is_empty():
			best = choice
	v.state = "lost" if best.is_empty() and lost else "idle"
	return best

## Dockan växlar ett laddat batteri i hemlagret mot ett tomt per 600 rutor.
## Ingen flygning startar utan energi till hela returresan.
static func _charge(s, v: Dictionary, home: Dictionary, path: PackedVector2Array) -> bool:
	var distance := 0.0
	for i in range(1, path.size()):
		distance += path[i - 1].distance_to(path[i]) * 2.0
	if v.power + 0.01 >= distance:
		return true
	if s.haul_spare(home, "laddat") <= 0:
		v.state = "battery"
		return false
	if Grid.inv_room(home, "batteri") <= 0 and int(home.inv.laddat) % B.STACK != 1:
		v.state = "full"
		return false
	Grid.inv_add(home, "laddat", -1)
	Grid.note_draw(home, "laddat", "Drone")
	Grid.inv_add(home, "batteri", 1)
	v.power += RANGE_PER_CELL
	v.state = "charging"
	v.pause = 2 * B.TPS
	return false

static func _dispatch(s, v: Dictionary) -> void:
	var home = depot(s, v.home)
	if home == null:
		v.state = "lost"
		return
	if not v.carry.is_empty():
		s._move(v.carry, home.inv, "", 0, Grid.storage_slots(home), true)
		if not v.carry.is_empty():
			v.state = "full"
			return
	var job := _pick(s, v, home)
	if job.is_empty():
		return
	var leg: Dictionary = v.legs[job.i]
	if v.kind == "air" and not _charge(s, v, home, leg.path):
		return
	v.index = job.i
	v.way = 1
	v.to = leg.id
	v.booking = job.back
	for it in job.send:
		s.load_cargo(home, v.carry, it, job.send[it], VEHICLES[v.kind].slots, "Distribution")
	v.state = "loading"
	v.pause = B.TPS

static func _arrive(s, v: Dictionary) -> void:
	var home = depot(s, v.home)
	var e = depot(s, v.to)
	if home == null:
		v.booking = {}
		v.state = "lost"
		return
	if e == null:
		# Ett rivet kundlager kan inte ta emot lasten. Åk hem med den.
		v.booking = {}
		v.to = v.home
		v.way = v.legs[v.index].path.size() - 2
		v.state = "return"
		return
	var back: bool = v.to == v.home
	v.to = 0 # räkna inte av egen last när behovet kontrolleras på nytt
	v.booking = {}
	for it in v.carry.keys():
		var needed: int = s.haul_short(e, it)
		if needed > 0:
			v.delivered += s._move(v.carry, e.inv, it, needed, Grid.storage_slots(e), true)
	if back:
		v.state = "idle"
		v.trips += 1
	else:
		var cargo := _manifest(s, e, home, v.kind)
		for it in cargo:
			s.load_cargo(e, v.carry, it, cargo[it], VEHICLES[v.kind].slots, "Distribution")
		v.to = v.home
		v.way = v.legs[v.index].path.size() - 2
		v.state = "loading"
	v.pause = B.TPS

static func sweep_trees(s, v: Dictionary, next: Vector2) -> void:
	var forward := Vector2(-sin(v.dir),-cos(v.dir))
	var half_length := B.BOX_HALF_LENGTH if v.kind == "box" else (1.55 if v.kind == "van" else 1.1)
	s._hit_trees(next + forward*(half_length-0.25),forward,0.38,0.7 if v.kind == "moped" else 1.0,forward,true)

static func tick(s) -> void:
	for v in s.couriers:
		if v.pause > 0:
			v.pause -= 1
			continue
		if v.has("detour"):
			Road.advance(s, v, VEHICLES[v.kind].speed)
			continue
		if v.has("turn"):
			var pose := Freight.turn_pose(v.turn,v.turn.tick+1)
			if not s._box_clear(Vector2(pose.x,pose.y),pose.z,-1):
				Road.blocked(s, v)
				continue
			v.state = "turn"
			v.pos = Vector2(pose.x,pose.y)
			v.dir = pose.z
			v.turn.tick += 1
			if v.turn.tick >= Freight.TURN_TICKS:
				v.erase("turn")
			continue
		if v.to == 0:
			if (s.tick_n + v.id) % 10 == 0:
				_dispatch(s, v)
			continue
		var path: PackedVector2Array = v.legs[v.index].path
		if v.way < 0 or v.way >= path.size():
			_arrive(s, v)
			continue
		var target := path[v.way]
		var dest := _heading(target - v.pos)
		var angle := angle_difference(v.dir, dest)
		if v.kind == "box" and absf(angle) > PI*0.985 and v.state != "turn":
			var truck := {"x":v.pos.x,"y":v.pos.y,"dir":v.dir}
			if s._begin_truck_turn(truck):
				v.turn = truck.turn
				v.state = "turn"
				continue
		var step := (2.1 if v.kind == "box" else 4.4) / B.TPS
		v.dir = wrapf(rotate_toward(v.dir, dest, step),-PI,PI)
		if absf(angle) > 0.45 and v.kind != "air":
			v.state = "turn"
			continue
		var next: Vector2 = v.pos.move_toward(target, VEHICLES[v.kind].speed / B.TPS)
		if v.kind == "air":
			v.power = maxf(0.0, v.power - v.pos.distance_to(next))
		elif Vector2i(next.floor()) != Vector2i(v.pos.floor()) and not clear(s, next, v.kind):
			Road.blocked(s, v)
			continue
		if v.kind != "air":
			sweep_trees(s, v, next)
		v.pos = next
		v.state = "return" if v.to == v.home else "out"
		if v.pos == target:
			v.way += -1 if v.to == v.home else 1

extends RefCounted
## Bilens söknät är en cache. Själva körvägen sparas på bilen så att
## nästa steg blir samma efter laddning och på alla datorer i nätspel.
const B = preload("res://scripts/sim/balance.gd")
const Walk = preload("res://scripts/sim/robot_path.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const COST := {"plat":48, "stal":12, "motor":6, "kretskort":2}
const SLOTS := 12
const SPEED := 11.0
const REACH := 4.0
const HALF := Vector2(0.5, 0.5)
const WORLD := Walk.WORLD
const COLOR := Color("78dfb2")

static var _land: Image
var _roads: Image
var _rev := -1

## Ett fritt 3 × 3-fält ger plats för hela bilen när den svänger.
static func clear(s, point: Vector2) -> bool:
	var c := Vector2i(point.floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not Walk.clear_cell(s, c + Vector2i(x, y)):
				return false
	return true

static func _can_reach(s, p: Vector2, dest: Vector2, depot = null) -> bool:
	if p.distance_squared_to(dest) > REACH * REACH:
		return false
	# Ingen lastning genom en annan byggnad på väg till lagerporten.
	var n := ceili(p.distance_to(dest) * 3)
	for i in range(1, n):
		var c := Vector2i(p.lerp(dest, float(i) / n).floor())
		if depot != null and is_same(s.world.at(c.x, c.y), depot):
			return true
		if not Walk.clear_cell(s, c):
			return false
	return true

static func nearby(s, v: Dictionary) -> bool:
	return _can_reach(s, v.pos, s.player)

## En byte per ruta. Vitt markerar hinder med en rutas marginal för karossen.
## Terrängen är fast. Bara vid ombyggnad behöver vi lägga på husen igen.
func _mask(s, start: Vector2i) -> PackedByteArray:
	if _land == null:
		_land = Image.create(B.WORLD_W,B.WORLD_H,false,Image.FORMAT_L8)
		_land.fill(Color.WHITE)
		_land.fill_rect(Rect2i(Vector2i.ONE,WORLD.size-Vector2i(2,2)),Color.BLACK)
		var land: PackedByteArray = s.terrain
		if land.size() != WORLD.get_area():
			land = s.make_terrain()
		for y in B.WORLD_H:
			var row := land.slice(y * B.WORLD_W, (y+1) * B.WORLD_W)
			var x := 0
			while x < row.size():
				var rock := row.find(1,x)
				var water := row.find(2,x)
				x = maxi(rock,water) if mini(rock,water) < 0 else mini(rock,water)
				if x < 0:
					break
				var end := row.find(0,x)
				if end < 0:
					end = row.size()
				_land.fill_rect(Rect2i(x,y,end-x,1).grow(1),Color.WHITE)
				x = end
	if _roads == null or _rev != s.world.rev:
		_roads = _land.duplicate()
		_rev = s.world.rev
		if not s.lunar:
			for wall: Rect2i in B.GARAGE_WALLS:
				_roads.fill_rect(Rect2i(wall.position - WORLD.position, wall.size).grow(1), Color.WHITE)
		for e in s.world.entities:
			if Walk._solid(s,e):
				var tile := Vector2i(e.x,e.y) - WORLD.position
				_roads.fill_rect(Rect2i(tile,Vector2i(e.w,e.h)).grow(1),Color.WHITE)
	var mask := _roads.get_data()
	# De parkerade bilarna är lokala i nätspel, precis som vid körning på linje.
	if not s.net_mode:
		for car in s.cars:
			var center := Vector2i(floori(car.x),floori(car.y))
			if start.distance_to(center) < 6.0 and not s._clear_of_cars(Vector2(start)+HALF,0,2.4):
				continue
			for y in range(center.y-6, center.y+7):
				for x in range(center.x-6, center.x+7):
					if B.in_world(x,y) and not s._clear_of_cars(Vector2(x,y)+HALF,0,2.4):
						mask[_index(Vector2i(x,y))] = 255
	return mask

static func _index(tile: Vector2i) -> int:
	return (tile.y - B.WORLD_Y0) * B.WORLD_W + tile.x - B.WORLD_X0

static func _cell(i: int) -> Vector2i:
	return WORLD.position + Vector2i(i % B.WORLD_W, i / B.WORLD_W)

## Kan vi köra rakt mellan två rutmittpunkter? Vid en exakt diagonal
## måste båda sidor om hörnet vara fria, precis som vid förflyttning.
static func _straight(mask: PackedByteArray, a: Vector2i, b: Vector2i) -> bool:
	var d := (b - a).abs()
	var step := (b - a).sign()
	var i := _index(a)
	var dx := step.x
	var dy := step.y * B.WORLD_W
	var diff := d.y - d.x
	var end := _index(b)
	while i != end:
		if diff == 0 and (mask[i+dx] or mask[i+dy]):
			return false
		var x := diff <= 0
		if diff >= 0:
			i += dy
			diff -= 2*d.x
		if x:
			i += dx
			diff += 2*d.y
		if mask[i]:
			return false
	return true

## Gå bakåt från målet genom överlappande fria intervall. Dra sedan ut
## sträckorna så långt som går utan att skära genom ett hörn.
static func _trace(mask: PackedByteArray, runs: Array[Vector3i], k: int, start: Vector2i, goal: Vector2i) -> PackedVector2Array:
	var points: Array[Vector2i] = [goal]
	var p := goal
	while k > 0:
		var r := runs[k]
		k = r.z
		var prev := runs[k]
		var x := clampi(p.x, _cell(r.x).x, _cell(r.y).x)
		x = clampi(x,_cell(prev.x).x,_cell(prev.y).x)
		if x != p.x:
			points.append(p)
			points.append(Vector2i(x,p.y))
		p = Vector2i(x,_cell(prev.x).y)
	points.append(p)
	points.append(start)
	var result := PackedVector2Array()
	var from := start
	for i in range(points.size()-2,-1,-1):
		if not _straight(mask,from,points[i]):
			from = points[i+1]
			result.append(Vector2(from)+HALF)
	result.append(Vector2(goal)+HALF)
	return result

## En hel sammanhängande rad är ett söksteg. Prova samtliga lastplatser
## i samma sökning, även när en fabrik helt stängt av infarten.
func route(s, pos: Vector2, dest: Vector2, depot = null) -> PackedVector2Array:
	var start := Vector2i(pos.floor())
	var stop := Vector2i(dest.floor())
	var path := PackedVector2Array()
	if not WORLD.grow(-1).has_point(start) or not WORLD.has_point(stop):
		return path
	var mask := _mask(s,start)
	var origin := _index(start)
	if mask[origin]:
		return path
	var choices := []
	for y in range(-4,5):
		for x in range(-4,5):
			var tile := stop + Vector2i(x,y)
			if not WORLD.has_point(tile) or mask[_index(tile)]:
				continue
			var p := Vector2(tile) + HALF
			if p.distance_to(dest) >= 2.0 and _can_reach(s,p,dest,depot):
				choices.append([tile, p.distance_to(pos) + p.distance_to(dest) * 1.6])
	if choices.is_empty():
		return path
	choices.sort_custom(func(a,b): return a[1] < b[1])
	var first := mask.rfind(255,origin)+1
	var runs: Array[Vector3i] = [Vector3i(first,mask.find(255,origin)-1,-1)]
	var visited := {first:true}
	var best := choices.size()
	var found := -1
	var k := 0
	while k < runs.size():
		var r := runs[k]
		if absi(_cell(r.x).y - stop.y) <= 4:
			for j in best:
				var target := _index(choices[j][0])
				if target >= r.x and target <= r.y:
					best = j
					found = k
					break
			if best == 0:
				break
		for offset in [-B.WORLD_W,B.WORLD_W]:
			var hi: int = r.y + offset
			var x := mask.find(0,r.x + offset)
			while x >= 0 and x <= hi:
				var lo := mask.rfind(255,x) + 1
				var end := mask.find(255,x)
				if not visited.has(lo):
					visited[lo] = true
					runs.append(Vector3i(lo,end-1,k))
				x = mask.find(0,end) if end < hi else -1
		k += 1
	if found >= 0:
		if not pos.is_equal_approx(Vector2(start)+HALF):
			path.append(Vector2(start)+HALF)
		path.append_array(_trace(mask,runs,found,start,choices[best][0]))
	return path

static func build(s, owner):
	if not s.has_unlock("barare"):
		return B.t("Research the Carrier first (F).")
	if s.pack_vans.has(owner):
		return B.t("You already have a supply van.")
	if s.in_car:
		return B.t("Get out of the car to build (G).")
	var spot := Vector2.INF
	var best := INF
	for y in range(-4, 5):
		for x in range(-4, 5):
			var p: Vector2 = s.player.floor() + Vector2(x, y) + HALF
			var d: float = p.distance_to(s.player)
			if d < 2.3 or d >= best or not _can_reach(s, p, s.player) or not clear(s, p):
				continue
			if not s.net_mode and not s._clear_of_cars(p,0,2.4):
				continue
			if s.pack_vans.values().any(func(v): return p.distance_to(v.pos) < 3.0):
				continue
			spot = p
			best = d
	if spot == Vector2.INF:
		return B.t("Leave a clear 3 × 3 space beside you for the supply van.")
	var issue: String = s.try_pay(COST)
	if issue != "":
		return issue
	s.pack_vans[owner] = {"kind":"pack", "owner":owner, "pos":spot, "dir":0.0, "meet":s.player,
		"want":{}, "carry":{}, "booking":{}, "to":0, "state":"idle", "paused":false, "called":false,
		"path":PackedVector2Array(), "way":0, "delay":0, "skipped":{}, "online":true, "notify":false}
	return null

static func state_text(v: Dictionary) -> String:
	if v.paused:
		return B.t("Paused")
	match v.state:
		"fetch": return B.t("Picking up supplies")
		"load": return B.t("Loading")
		"return": return B.t("On the way to you")
		"blocked": return B.t("Route blocked")
		"ready": return B.t("Ready for pickup") if not v.carry.is_empty() else B.t("Waiting for you")
		"missing": return B.t("Waiting for surplus")
	return B.t("Waiting for demand") if v.want.is_empty() else B.t("Planning a pickup")

static func gap(v: Dictionary, item: String) -> int:
	return maxi(0, int(v.want.get(item, 0)) - int(v.carry.get(item, 0)))

static func _cancel(v: Dictionary) -> void:
	v.to = 0
	v.booking = {}
	v.path = PackedVector2Array()
	v.way = 0
	v.delay = 0
	v.state = "idle"

static func set_need(v: Dictionary, item: String, n: int):
	if not item in B.ITEMS or n < 0 or n > SLOTS * B.STACK:
		return B.t("Invalid supply van target.")
	var goals: Dictionary = v.want.duplicate()
	if n == 0:
		goals.erase(item)
	else:
		goals[item] = n
	if Grid.inv_slots({"inv":goals}) > SLOTS:
		return B.t("These targets need more than %d stacks. Lower another target first.") % SLOTS
	if v.want != goals:
		v.want = goals
		v.skipped.clear()
		_cancel(v)
	return null

static func command(v: Dictionary, action: String) -> void:
	_cancel(v)
	v.paused = action == "pause"
	v.called = action == "call"
	v.notify = v.called
	v.skipped.clear()

static func take(s, v: Dictionary, item: String, n: int):
	if not nearby(s, v):
		return B.t("Wait for the supply van to reach you.")
	if v.carry.is_empty() or (item != "" and not v.carry.has(item)):
		return B.t("The supply van has no such cargo.")
	if s._move(v.carry, s.store, item, n, 0, true, B.BAG_CAP) == 0:
		return B.t("Make space in your backpack first.")
	v.called = false
	_cancel(v)
	v.delay = B.TPS
	return null

## Boka bara den aktuella hämtningen. Det lediga utrymmet bestäms av
## verklig last, även om spelaren sänker en målnivå under färd.
static func _order(s, v: Dictionary, depot: Dictionary) -> Dictionary:
	var order := {}
	var load: Dictionary = v.carry.duplicate()
	for it in v.want:
		var n := mini(gap(v, it), int(depot.get("inv", {}).get(it, 0)))
		if n <= 0:
			continue
		n = mini(n, Grid.inv_room({"inv":load}, it, SLOTS))
		if n > 0:
			n = mini(n, s.haul_spare(depot, it, v))
		if n > 0:
			order[it] = n
			load[it] = int(load.get(it, 0)) + n
	return order

func recalculate(s, v: Dictionary):
	if v.paused or v.state not in ["blocked", "fetch", "return"]:
		return B.t("The vehicle is no longer driving to this stop.")
	# Behåll en redan bokad hämtning och en eventuell inkallning.
	var candidate := v.duplicate(true)
	candidate.skipped.clear()
	candidate.delay = 0
	candidate.way = 0
	if v.state == "blocked":
		_next(s, candidate)
	else:
		var e = D.depot(s, v.to) if v.to != 0 else null
		if e == null and v.to != 0:
			return B.t("A storage on the route has been removed.")
		candidate.path = route(s, v.pos, Grid.storage_center(e) if e != null else v.meet, e)
	if candidate.path.is_empty() and candidate.state not in ["ready", "load"]:
		return B.t("No clear route. Make room around the vehicle and its stop, then try again.")
	v.merge(candidate, true)
	return null

func _next(s, v: Dictionary) -> void:
	var short := false
	var room := false
	for it in v.want:
		if gap(v, it) > 0:
			short = true
			if Grid.inv_room({"inv":v.carry}, it, SLOTS) > 0:
				room = true
	var blocked := false
	if room and not v.called:
		var best = null
		var dist := INF
		for e in s.depots():
			if v.skipped.get(e.id, 0) > s.tick_n:
				blocked = true
				continue
			var d: float = v.pos.distance_squared_to(Grid.storage_center(e))
			if d >= dist or e.get("inv", {}).is_empty():
				continue
			var order := _order(s, v, e)
			if not order.is_empty():
				best = e
				dist = d
				v.booking = order
		if best != null:
			v.to = best.id
			var target := Grid.storage_center(best)
			if _can_reach(s, v.pos, target, best):
				v.state = "load"
				v.delay = B.TPS / 2
				return
			v.path = route(s, v.pos, target, best)
			if not v.path.is_empty():
				v.state = "fetch"
				return
			_skip(s, v)
			return
	if v.carry.is_empty() and not v.called:
		v.state = ("blocked" if blocked else "missing") if short else "idle"
		v.delay = B.TPS
		return
	if _can_reach(s, v.pos, v.meet):
		if v.notify:
			v.notify = false
			s.events.append({"kind":"van_arrived", "owner":v.owner})
		v.state = "ready"
		v.delay = B.TPS
		return
	v.path = route(s, v.pos, v.meet)
	v.state = "return" if not v.path.is_empty() else "blocked"
	if v.path.is_empty():
		v.delay = 2 * B.TPS

static func _skip(s, v: Dictionary) -> void:
	v.skipped[v.to] = s.tick_n + 6 * B.TPS
	_cancel(v)
	v.state = "blocked"
	v.delay = 4

static func _load(s, v: Dictionary, depot: Dictionary) -> void:
	# Banden kan ha hunnit ta varor, eller lagrets reserv kan ha höjts.
	var order := _order(s, v, depot)
	for it in order:
		s.load_cargo(depot, v.carry, it, order[it], SLOTS, "Pack van")
		v.notify = true
	_cancel(v)
	v.delay = 4

func _drive(s, v: Dictionary) -> void:
	var target: Vector2 = v.path[v.way]
	var diff: Vector2 = target - v.pos
	if not diff.is_zero_approx():
		var heading := atan2(-diff.x, -diff.y)
		v.dir = rotate_toward(v.dir, heading, 4.6 / B.TPS)
		if absf(angle_difference(v.dir, heading)) > 0.4:
			return
	var next: Vector2 = v.pos.move_toward(target, SPEED / B.TPS)
	var a := Vector2i(v.pos.floor())
	var b := Vector2i(next.floor())
	if a != b:
		var free := clear(s, next)
		if a.x != b.x and a.y != b.y:
			# Vid sned färd kan två rutgränser passeras under samma steg.
			# Kontrollera mellanrutan som bilen faktiskt kör genom.
			var crossing: Vector2 = (Vector2(a.max(b)) - v.pos) / (next - v.pos)
			if crossing.x <= crossing.y:
				free = free and clear(s, Vector2(b.x,a.y))
			if crossing.y <= crossing.x:
				free = free and clear(s, Vector2(a.x,b.y))
		if not free:
			_cancel(v)
			v.delay = 2
			return
		D.sweep_trees(s, v, next)
	v.pos = next
	if next == target:
		v.way += 1
		if v.way >= v.path.size():
			v.path = PackedVector2Array()
			v.way = 0
			if v.to != 0:
				v.state = "load"
				v.delay = B.TPS / 2

func tick(s) -> void:
	for owner in s.pack_vans:
		var v: Dictionary = s.pack_vans[owner]
		if not s.net_mode:
			v.online = is_same(owner, s.garage)
			if v.online:
				v.meet = s.player
		if not v.online or v.paused:
			if v.to != 0 or not v.path.is_empty():
				_cancel(v)
			continue
		if v.delay > 0:
			v.delay -= 1
			continue
		if v.to != 0:
			var depot = D.depot(s, v.to)
			if depot == null:
				_cancel(v)
			elif v.state == "load":
				if _can_reach(s, v.pos, Grid.storage_center(depot), depot):
					_load(s, v, depot)
				else:
					_skip(s, v)
				continue
		if v.state == "return" and not v.path.is_empty() and s.tick_n % 10 == 0:
			# Håll kursen på långa sträckor. Fånga upp en spelare som går
			# förbi eller byter riktning utan att planera om för varje ruta.
			var drift: float = v.path[-1].distance_to(v.meet)
			if _can_reach(s, v.pos, v.meet) or (drift > REACH and drift > v.pos.distance_to(v.meet) * 0.55):
				v.path = PackedVector2Array()
				v.way = 0
		if v.path.is_empty():
			_next(s, v)
		else:
			_drive(s, v)

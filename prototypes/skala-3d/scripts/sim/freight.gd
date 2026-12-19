extends RefCounted
## Transporter mellan lager. Allt mäts i simuleringssteg, även på gäster.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const WAIT := ["blocked", "wait_load", "wait_full", "wait_goal", "wait_filter", "wait_reserve", "lost"]

static func valid_terminal(item: String, goal: int, reserve: int, cap := B.LAGER_CAP) -> bool:
	return (item == "" and goal == 0 and reserve == 0) or (item in B.ITEMS and goal >= 0 and goal <= cap and reserve >= 0 and reserve <= cap and (goal == 0 or reserve <= goal))

static func accepts(st: Dictionary, it: String) -> bool:
	return st.items.is_empty() or it in st.items

static func slots(c: Dictionary) -> int:
	return B.BOX_SLOTS if c.has("truck") else B.CARRIER_SLOTS

static func vehicle_name(c: Dictionary) -> String:
	return B.t("Box truck %d") % c.truck if c.has("truck") else B.t("Carrier %d") % c.id

## Filtrera även "lasta allt" mot de varor som faktiskt kan lämnas.
static func truck_route_error(route: Array) -> String:
	var loads := {}
	var drops := {}
	for st in route:
		if st.k == "go":
			continue
		var dest := loads if st.k == "load" else drops
		for it in (B.ITEMS if st.items.is_empty() else st.items):
			if not dest.has(it):
				dest[it] = st.c
			elif dest[it] != st.c:
				dest[it] = null
	for it in loads:
		if drops.has(it) and (loads[it] == null or loads[it] != drops[it]):
			return ""
	return B.t("Load and unload the same item at two different storages.")

static func fits(e: Dictionary, it: String) -> bool:
	return not e.has("terminal") or e.terminal.item == it

## Linjen är originalet. Fordonet håller kvar sin påbörjade väg tills det är
## vid ett stopp. Vid flera ändringar under färd hämtas senaste versionen.
static func adopt(c: Dictionary, line: Dictionary, at: Dictionary) -> void:
	var start := 0
	var closest := INF
	for i in line.route.size():
		var st: Dictionary = line.route[i]
		if st.k == "go":
			continue
		if st.c == at.c:
			start = i
			closest = -1.0
			if st.k == at.k:
				break
		elif at.p.distance_squared_to(st.p) < closest:
			closest = at.p.distance_squared_to(st.p)
			start = i
	c.route = line.route
	c.step = start
	c.prog = 0
	c.back = false
	c.state = "go"
	c.erase("pending")
	c.erase("waiting")

static func connect_line(c: Dictionary, line: Dictionary) -> void:
	c.line = line.id
	var st: Dictionary = c.route[c.step]
	if st.k != "go" and Vector2(c.x, c.y).distance_to(st.p) <= 0.05 and not (c.get("back", false) and c.step > 0):
		adopt(c, line, st)
	else:
		c.pending = true

# Trepunktsvändning runt bakaxeln: fram i en kvartscirkel, motsatt rattutslag
# bakåt i en kvartscirkel och fram till samma punkt med hytten vänd åt andra hållet.
const TURN_RADIUS := 4.0
const REAR_AXLE := 1.51
const TURN_ARC := 22
const TURN_TICKS := 2 * TURN_ARC + 15

static func turn_pose(turn: Dictionary, tick: int) -> Vector3:
	var d: float = turn.dir
	var p: Vector2 = turn.p
	var a := PI
	var forward := 0.0
	var side := 0.0
	if tick < 2 * TURN_ARC:
		var reverse := tick >= TURN_ARC
		var t := float(tick % TURN_ARC) / TURN_ARC
		# Sänk farten före varje riktningsbyte.
		a = ((1.0 if reverse else 0.0) + smoothstep(0.0, 1.0, t)) * PI / 2.0
		forward = TURN_RADIUS * (2.0 - sin(a) if reverse else sin(a)) + REAR_AXLE * (cos(a) - 1.0)
		side = TURN_RADIUS * (1.0 - absf(cos(a))) + REAR_AXLE * sin(a)
	else:
		var t := float(tick - 2 * TURN_ARC) / (TURN_TICKS - 2 * TURN_ARC)
		forward = 2.0 * (TURN_RADIUS - REAR_AXLE) * (1.0 - t * t * (2.0 - t))
	p += Vector2(-sin(d), -cos(d)) * forward + Vector2(-cos(d), sin(d)) * side * turn.side
	return Vector3(p.x, p.y, wrapf(d + turn.side * a, -PI, PI))

## Tiden till nästa verkliga stopp, inklusive steget vid varje passerad
## vägpunkt. Vändande fordon kör förbi mellanstoppen på tillbakavägen.
static func arrival(s, c: Dictionary) -> Dictionary:
	var cursor := {"route": c.route, "step": c.step, "back": c.get("back", false)}
	var pos := Vector2(c.x, c.y)
	var ticks := 0
	if c.has("turn"):
		pos = c.turn.p
		ticks = TURN_TICKS - c.turn.tick
	for i in 2 * c.route.size():
		var st: Dictionary = c.route[cursor.step]
		var distance := pos.distance_to(st.p)
		var travel := maxi(0, ceili((distance - 0.05) * B.TPS / B.CARRIER_SPEED))
		ticks += travel
		if st.k != "go" and (not cursor.back or cursor.step == 0):
			return {"st": st, "ticks": ticks, "index": cursor.step}
		if travel > 0:
			pos = pos.move_toward(st.p, travel * B.CARRIER_SPEED / B.TPS)
		ticks += 1
		s._carrier_next(cursor)
	return {}

## Första lossningen efter den nuvarande positionen som tar emot varan.
## Används bara vid lastning, aldrig för varje vägpunkt under färden.
static func destination(s, c: Dictionary, it: String):
	var cursor := {"route": c.route, "step": c.step, "back": c.get("back", false)}
	for i in 2 * c.route.size():
		var st: Dictionary = c.route[cursor.step]
		if st.k == "unload" and (not cursor.back or cursor.step == 0) and accepts(st, it):
			return s._depot_at(st.c.x, st.c.y)
		s._carrier_next(cursor)
	return null

static func incoming(s, e: Dictionary, it: String) -> int:
	var n := 0
	for other in s.carriers:
		if int(other.carry.get(it, 0)) > 0 and is_same(destination(s, other, it), e):
			n += int(other.carry[it])
	return n

## Vid mål 0 bestämmer det fysiska utrymmet. Endast bärarna följer
## terminalens regler. Band, lärlingar och handlastning fungerar som förut.
static func pickup(s, c: Dictionary, st: Dictionary, e: Dictionary) -> String:
	var reason := "wait_load"
	if e.has("terminal") and not accepts(st, e.terminal.item):
		reason = "wait_filter"
	for it in (e.inv.keys() if st.items.is_empty() else st.items):
		if not fits(e, it):
			continue
		var stock := int(e.inv.get(it, 0))
		var target = destination(s, c, it)
		var amount: int = s.haul_offer(e, target, it) if target != null else s.haul_spare(e, it)
		if amount <= 0:
			if stock > 0:
				reason = "wait_reserve"
			continue
		if c.has("truck") and target == null:
			reason = "wait_filter"
			continue
		if target != null and int(target.get("want", {}).get(it, 0)) > 0:
			amount = mini(amount, s.haul_short(target, it))
			if amount <= 0:
				reason = "wait_goal"
				continue
		if target != null and target.has("terminal"):
			if not fits(target, it):
				reason = "wait_filter"
				continue
			var goal: int = target.terminal.goal
			if goal > 0:
				amount = mini(amount, goal - int(target.get("inv", {}).get(it, 0)) - s.haul_incoming(target, it))
				if amount <= 0:
					reason = "wait_goal"
					continue
		s.load_cargo(e, c.carry, it, amount, slots(c), "Transport")
	return "go" if s.carrier_load(c) > 0 else reason

## Bokför bara det som kom av flaket. En delvis lossad leverans
## eller en blockerad terminal lämnar resten i fordonet.
static func unload(s, c: Dictionary, st: Dictionary, e: Dictionary) -> String:
	var reason := "go"
	var count := 0
	for it in (c.carry.keys() if st.items.is_empty() else st.items):
		if int(c.carry.get(it, 0)) == 0:
			continue
		if not fits(e, it):
			reason = "wait_filter"
			continue
		var goal := int(e.get("terminal", {}).get("goal", 0))
		count += s._move(c.carry, e.inv, it, 0, Grid.storage_slots(e), true, goal)
		if int(c.carry.get(it, 0)) > 0:
			reason = "wait_goal" if goal > 0 and int(e.inv.get(it, 0)) >= goal else "wait_full"
	if count > 0:
		var line = s.line_by_id(c.line)
		if line != null:
			var log: Array = line.drops
			while not log.is_empty() and log[0][0] <= s.tick_n - B.TICKS_PER_MIN:
				log.pop_front()
			log.append([s.tick_n, count, st.c])
	return reason

static func rate(line: Dictionary, tick: int, cell = null) -> int:
	var total := 0
	for d in line.drops:
		if d[0] > tick - B.TICKS_PER_MIN and (cell == null or d[2] == cell):
			total += d[1]
	return total

## Hitta i första hand den bärare som står still med varan, även
## när något lager försvunnit. Använd även inspelade varuval.
static func carrier_for(s, item: String):
	var best = null
	var score := 0
	for c in s.carriers:
		var rank := 0
		if int(c.carry.get(item, 0)) > 0:
			rank = 3
		else:
			for st in c.route:
				if st.k == "go":
					continue
				var e = s._depot_at(st.c.x, st.c.y)
				if item in st.items or (st.items.is_empty() and e != null and e.get("terminal", {}).get("item") == item):
					rank = 1
					break
		if rank > 0 and c.state in WAIT:
			rank += 1
		if rank > score:
			score = rank
			best = c
	return best

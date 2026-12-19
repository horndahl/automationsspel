extends RefCounted
## Lokala omvägar för lastbilar på linje och markfordon i distributionen.
## Körplanen tillhör fordonet. Linjer, lagerstopp och bokningar förblir orörda.
const B = preload("res://scripts/sim/balance.gd")
const Walk = preload("res://scripts/sim/robot_path.gd")
const HALF := Vector2(0.5, 0.5)
const LOOK_AHEAD := 24.0
const MARGIN := 14

static func _pos(v: Dictionary) -> Vector2:
	return Vector2(v.x, v.y) if v.has("truck") else v.pos

## Gå framåt på just det ben som körs. Hoppa aldrig över ett lager, inte
## heller på öppna linjers retur. Långa raksträckor behöver bara en lokal sökning.
static func _goal(v: Dictionary, distance := LOOK_AHEAD) -> Dictionary:
	var line := v.has("truck")
	var back: bool = v.get("back", false) if line else v.to == v.home
	var i: int = v.step if line else v.way
	var points = v.route if line else v.legs[v.index].path
	var prev := _pos(v)
	var left := distance
	for n in points.size():
		var p: Vector2 = points[i].p if line else points[i]
		var d := p - prev
		var heading := atan2(-d.x, -d.y)
		if d.length() > left:
			return {"p":prev.move_toward(p, left), "dir":heading, "i":i}
		left -= d.length()
		var end: bool = i == (0 if back else points.size() - 1)
		if end or left < 0.05 or (line and points[i].k != "go"):
			if line and points[i].has("dir"):
				heading = points[i].dir + (PI if back else 0.0)
			return {"p":p, "dir":heading, "i":i}
		prev = p
		i += -1 if back else 1
	return {}

## Rutorna i söknätet har plats att svänga. Vid själva hindret kan hytten
## stå närmare väggen. Backa i så fall rakt ut till första fria svängyta.
static func _anchor(s, grid: AStarGrid2D, p: Vector2, angle: float, box: bool):
	var axis := Vector2(sin(angle), cos(angle))
	for side in [1, -1]:
		for i in (41 if box else 1):
			var q: Vector2 = p + axis * (side * i * 0.25)
			if box and not s._box_clear(q, angle, -1):
				break
			var c := Vector2i(q.floor())
			if not grid.is_in_boundsv(c) or grid.is_point_solid(c):
				continue
			return q
	return null

static func _path(s, v: Dictionary, goal: Dictionary, radius: int) -> PackedVector2Array:
	var start := _pos(v)
	var dest: Vector2 = goal.p
	var result := PackedVector2Array()
	var area := Rect2i(Vector2i(start.floor()), Vector2i.ONE).expand(Vector2i(dest.floor())).grow(MARGIN).intersection(Walk.WORLD.grow(-radius))
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	# Lärlingarnas gångnät känner redan till vatten, berg och byggnader.
	# Använd det när det finns. Utan nät räcker en lokal sökning.
	var obstacles: AStarGrid2D = s.walk_map.grid
	if obstacles != null:
		s.walk_map.prepare(s)
	var scan := area.grow(radius)
	for y in range(scan.position.y, scan.end.y):
		for x in range(scan.position.x, scan.end.x):
			var c := Vector2i(x, y)
			var blocked_cell := obstacles.is_point_solid(c) if obstacles != null else not Walk.clear_cell(s, c)
			if blocked_cell:
				grid.fill_solid_region(Rect2i(c, Vector2i.ONE).grow(radius))
	var box: bool = v.has("truck") or v.kind == "box"
	var a = _anchor(s, grid, start, v.dir, box)
	var b = _anchor(s, grid, dest, goal.dir, v.has("truck"))
	if a == null or b == null:
		return result
	var path := grid.get_id_path(Vector2i(a.floor()), Vector2i(b.floor()))
	if path.is_empty():
		return result
	# Behåll anslutningarna exakt längs fordonsaxeln vid en trång start
	# eller ett trångt stopp. Byt bara riktning där hela skåpet får rum.
	for i in path.size():
		if i > 0 and i + 1 < path.size() and path[i] - path[i - 1] == path[i + 1] - path[i]:
			continue
		result.append(Vector2(path[i]) + HALF)
	result[0] = a
	if result.size() == 1:
		result.append(b)
	else:
		result[-1] = b
	result.append(dest)
	return result

static func blocked(s, v: Dictionary) -> void:
	if v.state != "blocked":
		v.waiting = s.tick_n
		v.state = "blocked"
	# Fördela omförsöken över olika tick, även om flera fordon fastnat samtidigt.
	if (s.tick_n + v.id * 7) % (2 * B.TPS) != 0:
		return
	var goal := _goal(v)
	if goal.is_empty():
		return
	var radius: int = s.Distribution.VEHICLES["box" if v.has("truck") else v.kind].radius
	var path := _path(s, v, goal, radius)
	if not path.is_empty():
		_start(v, goal, path)

static func _start(v: Dictionary, goal: Dictionary, path: PackedVector2Array) -> void:
	v.erase("turn")
	v.erase("retry_turn")
	v.erase("waiting")
	v.detour = {"path":path, "i":0, "dir":goal.dir}
	if v.has("truck"):
		v.step = goal.i
	else:
		v.way = goal.i
	v.state = "detour"

## Spelarens vägval får söka ända till nästa stopp. För distributionen
## byts även den sparade sträckan i båda riktningarna. Ändra ingenting
## förrän både sträckan och anslutningen från fordonet är körbara.
static func reroute(s, v: Dictionary, planner):
	var line := v.has("truck")
	var kind: String = "box" if line else v.kind
	var goal := {}
	var replacement := PackedVector2Array()
	var no_path := B.t("No clear route. Make room around the vehicle and its stop, then try again.")
	if line:
		if v.route.is_empty() or v.state not in ["blocked", "detour", "go", "turning"]:
			return B.t("The vehicle is no longer driving to this stop.")
		goal = _goal(v, INF)
		if goal.is_empty() or not s._box_clear(goal.p, goal.dir, -1):
			return B.t("The recorded stop is blocked. Clear the space at the stop or record it again.")
	else:
		if kind == "air" or v.to == 0 or v.index < 0 or v.index >= v.legs.size():
			return B.t("The vehicle is no longer driving to this stop.")
		var home = s.Distribution.depot(s, v.home)
		var dest = s.Distribution.depot(s, v.legs[v.index].id)
		if home == null or dest == null:
			return B.t("A storage on the route has been removed.")
		var job: Dictionary = planner.snapshot(s, home, dest, kind, v)
		replacement = planner.plan(job)
		if not s.Distribution.valid_path(kind, replacement):
			return no_path
		var back: bool = v.to == v.home
		var i := 0 if back else replacement.size() - 1
		var d := replacement[i] - replacement[1 if back else i - 1]
		goal = {"p":replacement[i], "dir":atan2(-d.x,-d.y), "i":i}
	var path: PackedVector2Array = planner.join_route(s, v, goal, kind)
	if path.is_empty():
		return no_path
	if not line:
		v.legs[v.index].path = replacement
	_start(v, goal, path)
	return null

## Kontrollera nästa steg även på en omväg. Ett nytt bygge kan ha hunnit dit.
static func advance(s, v: Dictionary, speed: float) -> void:
	var plan: Dictionary = v.detour
	var pos := _pos(v)
	var target: Vector2 = plan.path[plan.i]
	var d := target - pos
	var last: bool = plan.i == plan.path.size() - 1
	var angle: float = v.dir
	if last:
		angle = plan.dir
	elif plan.i > 0 and not d.is_zero_approx():
		angle = atan2(-d.x, -d.y)
	var heading := rotate_toward(v.dir, angle, 3.2 / B.TPS)
	var next := pos
	if absf(angle_difference(heading, angle)) < 0.01:
		next = pos.move_toward(target, speed / B.TPS)
	var box: bool = v.has("truck") or v.kind == "box"
	if (box and not s._box_clear(next, heading, -1)) or (not box and not s.Distribution.clear(s, next, v.kind)):
		blocked(s, v)
		return
	v.state = "detour"
	v.erase("waiting")
	v.dir = heading
	if v.has("truck"):
		v.x = next.x
		v.y = next.y
		s._sync_truck(v)
	else:
		if pos != next:
			s.Distribution.sweep_trees(s, v, next)
		v.pos = next
	if next == target and absf(angle_difference(heading, angle)) < 0.01:
		if last:
			v.erase("detour")
			if v.has("truck"):
				v.state = "go"
			else:
				v.state = "return" if v.to == v.home else "out"
				if v.pos == v.legs[v.index].path[v.way]:
					v.way += -1 if v.to == v.home else 1
		else:
			plan.i += 1

static func remaining(v: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array([_pos(v)])
	pts.append_array(v.detour.path.slice(v.detour.i))
	return pts

static func _crosses(area: Rect2, a: Vector2, b: Vector2) -> bool:
	if not area.intersects(Rect2(a, b - a).abs(), true):
		return false
	var normal := (b - a).orthogonal()
	return absf(normal.dot(area.get_center() - a)) <= normal.abs().dot(area.size) * 0.5

## Förhandsvisningen kör ingen vägsökning. Testa bara den planerade
## byggnadens yta mot vägsträckorna med plats för fordonet på båda sidor.
static func risk(s, footprint: Rect2i) -> String:
	for v in s.couriers:
		if v.kind == "air":
			continue
		var area := Rect2(footprint).grow(s.Distribution.VEHICLES[v.kind].radius)
		for leg in v.legs:
			for i in range(1, leg.path.size()):
				if _crosses(area, leg.path[i - 1], leg.path[i]):
					return B.t("May block %s") % (s.Distribution.label(v.kind) + " " + str(v.id))
	var lane := Rect2(footprint).grow(B.BOX_HALF_WIDTH)
	for line in s.lines:
		var route: Array = line.route
		for i in range(1 if s.route_open(route) else 0, route.size()):
			if _crosses(lane, route[i - 1].p, route[i].p):
				return B.t("May block %s") % (B.t("Line %d") % line.id)
	return ""

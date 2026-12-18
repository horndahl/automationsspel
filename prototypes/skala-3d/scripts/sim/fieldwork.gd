extends RefCounted
## Verkstaden bygger en mobil provstation för hela fabriken. Fordonens
## positioner är lokala, men flaknyckeln, proverna och klockan är gemensamma.
const B = preload("res://scripts/sim/balance.gd")
const SITE := B.BAUXITE_SITE
const HOME := Vector2(B.GARAGE.position) + Vector2(B.GARAGE.size) * 0.5
const FIELD_RADIUS := 13.0
const HOME_RADIUS := 16.0
const SAMPLES := 20
const OUTPUT := 10
const PERIOD := B.TPS / 4
const OLD_COST := {"motor":8, "stal":10}

static func active(s) -> bool:
	return s.trials.has("aluminium") and s.fieldwork.stage != "test"

static func mounted(s, key) -> bool:
	return key != null and is_same(s.fieldwork.get("bed"), key)

static func target(s) -> Vector2:
	return SITE if s.fieldwork.get("stage") in ["out", "sampling"] else HOME

static func in_zone(s) -> bool:
	var place := target(s)
	return s.player.distance_to(place) <= (FIELD_RADIUS if place == SITE else HOME_RADIUS)

static func short_text(s) -> String:
	match s.fieldwork.stage:
		"pickup": return B.t("Pick up the station")
		"out": return B.t("Find bauxite")
		"sampling": return B.t("Cores · %d/%d") % [s.fieldwork.samples, SAMPLES]
		_: return B.t("Return the cores")

static func guidance(s) -> String:
	var f: Dictionary = s.fieldwork
	if f.stage == "pickup":
		return B.t("Drive a flatbed or box truck to the garage. The station has its own sample rack.")
	if not mounted(s, s._current_bed_key()):
		return B.t("The station is on vehicle %d. Return to it or restart at the garage with a different truck.") % f.number
	if not s.in_car:
		return B.t("Get back in vehicle %d (G) to continue the survey.") % f.number
	match f.stage:
		"out": return B.t("Park by the red bauxite in the northwest. Follow the orange marker on the map (M).")
		"sampling": return B.t("Stabilizers down. Drilling cores for the refinery test.")
		_: return B.t("Bring all %d cores back to the garage in this vehicle.") % SAMPLES

static func action(s) -> String:
	if not active(s) or not s.in_car or not s.has_truck():
		return ""
	if not mounted(s, s._current_bed_key()):
		if s.player.distance_to(HOME) > HOME_RADIUS:
			return ""
		return "pickup" if s.fieldwork.stage == "pickup" else "restart"
	if not in_zone(s):
		return ""
	match s.fieldwork.stage:
		"out": return "sample"
		"back": return "deliver"
		_: return ""

## Ett klick ska inte få en ny betydelse om en annan spelare hann före.
static func perform(s, op: String) -> String:
	if op.is_empty() or op != action(s):
		return B.t("Check the survey vehicle and the marked area on the map (M).")
	var f: Dictionary = s.fieldwork
	match op:
		"pickup", "restart":
			f.stage = "out"
			f.bed = s._current_bed_key()
			f.number = s.cmd_car_no if s.cmd_car_no > 0 else s.car_no
			f.samples = 0
			f.ore = 0
			s.say(B.t("Station mounted. Drive northwest to the orange circle on the map (M)."))
		"sample":
			f.stage = "sampling"
			f.start = s.tick_n
			f.cell = _rock(s, s.player)
			s.log_event("survey_start", {"cell":f.cell})
		"deliver":
			f.stage = "test"
			f.erase("bed")
			s.say(B.t("Samples delivered. Place the refinery prototype in Research (F). It carries %d bauxite.") % f.ore)
			s.log_event("survey_delivered", {"samples":f.samples, "ore":f.ore})
	return ""

## Sök bara när borren sänks. Vid uttömd fyndighet går det fortfarande
## att undersöka berggrunden, men då kommer ingen ny malm till fabriken.
static func _rock(s, origin: Vector2) -> Vector2i:
	var best := Vector2i(SITE)
	var distance := INF
	for y in range(int(SITE.y) - 8, int(SITE.y) + 9):
		for x in range(int(SITE.x) - 8, int(SITE.x) + 9):
			var c := Vector2i(x, y)
			var d := origin.distance_squared_to(Vector2(c) + Vector2(0.5, 0.5))
			if d < distance and s.ore_at(x, y) == "bauxit":
				best = c
				distance = d
	return best

static func tick(s) -> void:
	var f: Dictionary = s.fieldwork
	if (s.tick_n - f.start) % PERIOD != 0:
		return
	f.samples += 1
	for i in 2:
		var c: Vector2i = f.cell
		if s.ore_at(c.x, c.y) != "bauxit":
			c = _rock(s, SITE)
			f.cell = c
			if s.ore_at(c.x, c.y) != "bauxit":
				break
		s._take_ore(c)
		s.production.made("bauxit")
		f.ore += 1
	if f.samples >= SAMPLES:
		f.stage = "back"
		f.surveyed = true
		s.say(B.t("Survey complete. Drive back to the garage with %d cores.") % SAMPLES)

static func refinery_hint(s, e) -> String:
	if e == null:
		return B.t("Place the refinery near power and water. The sample rack holds %d bauxite.") % s.fieldwork.ore
	if (e.get("net", -1) < 0 and s.power_required()) or e.get("st") == "nopower":
		return B.t("Connect the refinery to power. It needs %d kW.") % B.FLUID_PARTS.raffinaderi.kw
	if e.get("st") == "full":
		return B.t("Output full. Take the aluminium or connect an outgoing belt.")
	if e.prog < 0:
		if e.buf.get("bauxit", 0) + s.fieldwork.ore < 4:
			return B.t("Supply %d more bauxite by belt or from your backpack.") % (4 - e.buf.get("bauxit", 0) - s.fieldwork.ore)
		if s._fluid_source(e, "vatten", 2) == null:
			return B.t("Connect a powered lake pump by pipe. Each aluminium needs 2 litres of water.")
	return B.t("Keep the water flowing. Collect the aluminium or run a belt to storage.")

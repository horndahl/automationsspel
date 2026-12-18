extends RefCounted
## Samma dygn för el och ljus. Grafikinställningar ändrar aldrig simuleringen.
const B = preload("res://scripts/sim/balance.gd")
const DAY_TICKS := 12 * 60 * B.TPS
const START := 0.16
const DUSK := 0.70
const RAMP := 0.10
const SPACING := 8

static func time_of(tick_n: int) -> float:
	return float((tick_n + roundi(START * DAY_TICKS)) % DAY_TICKS) / DAY_TICKS

static func solar_kw(tick_n: int) -> int:
	var t := time_of(tick_n)
	return roundi(B.POWER.sol.kw * smoothstep(0.0, RAMP, minf(t, DUSK - t)))

static func solar_status(tick_n: int, panels := 1) -> String:
	var clock := (tick_n + roundi(START * DAY_TICKS)) % DAY_TICKS
	var dusk := roundi(DUSK * DAY_TICKS)
	var remaining := (dusk if clock < dusk else DAY_TICKS) - clock
	var seconds := ceili(float(remaining) / B.TPS)
	var event := B.t("Sunset in %d:%02d") if clock < dusk else B.t("Sunrise in %d:%02d")
	return B.t("Solar · %d kW · %s") % [panels * solar_kw(tick_n), event % [floori(seconds / 60.0), seconds % 60]]

## Indexera bara om när nätets geometri ändras. Vinden är konstant mellan byggen.
var _world := 0
var _rev := -1
var _bins := {}
var _terrain := {}
var _output := {}

func _index(e: Dictionary, p: Vector2i) -> void:
	var cell := Vector2i(p.x >> 3, p.y >> 3)
	if not _bins.has(cell):
		_bins[cell] = []
	_bins[cell].append([p, e])

func sync(s) -> void:
	if _world == s.world.get_instance_id() and _rev == s.world.power_rev:
		return
	_world = s.world.get_instance_id()
	_rev = s.world.power_rev
	_bins.clear()
	_output.clear()
	var groups: Dictionary = s._catalog()
	for e in groups.power:
		if e.ptype == "vind":
			_index(e, Vector2i(e.x + 1, e.y + 1))
	for e in groups.users:
		_index(e, Vector2i(e.x + (e.w >> 1), e.y + (e.h >> 1)))
	for e in groups.power:
		if e.ptype == "vind":
			_output[e.id] = B.POWER.vind.kw if e.get("legacy_power", false) else _sample(s, Vector2i(e.x, e.y), false, e.id).kw

func output(e: Dictionary) -> int:
	return _output.get(e.id, 0)

## Grundvinden hör till landskapet. Enstaka träd och dekorstenar har ingen inverkan.
func _base(s, p: Vector2i) -> int:
	if _terrain.has(p):
		return _terrain[p]
	if _terrain.size() >= 16384:
		_terrain.clear()
	var kw := 40
	if not B.OLD_WORLD.grow(-5).has_point(p):
		var x := p.x + 1
		var y := p.y + 1
		if s.biome((x >> 2) * 4 + 2, (y >> 2) * 4 + 2) == "skog":
			kw = 10
		for delta in [Vector2i(-4, 0), Vector2i(3, 0), Vector2i(0, -4), Vector2i(0, 3),
				Vector2i(-3, -3), Vector2i(2, 2), Vector2i(2, -3), Vector2i(-3, 2)]:
			match s.terrain_at(x + delta.x, y + delta.y):
				"berg":
					kw = 50
					break
				"vatten":
					kw = 45
	_terrain[p] = kw
	return kw

func preview(s, p: Vector2i, detail := true) -> Dictionary:
	sync(s)
	return _sample(s, p, detail, -1)

func wind_info(s, p: Vector2i, existing := -1) -> String:
	sync(s)
	var site := _sample(s, p, existing < 0, existing)
	var lines := [B.t("Wind · %d kW · %s") % [site.kw, location(site.base)]]
	if site.loss > 0:
		lines.append(B.t("Wind shadow here −%d kW") % site.loss)
	if site.others > 0:
		lines.append(B.t("Other turbines lose %d kW") % site.others)
		lines.append(B.t("Net change %+d kW") % (site.kw - site.others))
	if existing >= 0 and site.loss > 0:
		lines.append(B.t("8 tiles apart"))
	return "\n".join(lines)

func _sample(s, p: Vector2i, detail: bool, exclude: int) -> Dictionary:
	var center := p + Vector2i.ONE
	var cell := Vector2i(center.x >> 3, center.y >> 3)
	var crowd := 0
	var loss := 0
	var others := 0
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var entries = _bins.get(Vector2i(x, y))
			if entries == null:
				continue
			for pair in entries:
				var d2 := center.distance_squared_to(pair[0])
				if d2 >= SPACING * SPACING:
					continue
				var e: Dictionary = pair[1]
				if e.kind != "power":
					if d2 <= 36:
						crowd += 1
				elif e.id != exclude:
					var penalty := ceili((SPACING - sqrt(d2)) * 5.0)
					loss += penalty
					if detail and not e.get("legacy_power", false):
						others += mini(penalty, maxi(0, output(e) - 10))
	var base := _base(s, p)
	if crowd >= 4:
		base = mini(base, 15)
	var kw := maxi(10, base - loss)
	return {"kw": kw, "base": base, "loss": base - kw, "others": others}

static func location(kw: int) -> String:
	match kw:
		10: return B.t("Forest")
		15: return B.t("Industrial area")
		45: return B.t("Lakeshore")
		50: return B.t("Ridge")
	return B.t("Open ground")

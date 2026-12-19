extends RefCounted
## Avläsning i kW per spelsekund. x = tilldelat, y = behov, z = tillgängligt.
## Grupperna följer ritningen, inte ett nätnummer som kan ändras vid nästa bygge.
const B = preload("res://scripts/sim/balance.gd")
const HISTORY := 600
const MAX_BINS := 120
const ALL := ""
var seconds := 0
var counts := {}
var _rev := -1
var _loads := []
var _sources := []
var _recent := []
var _bins := []
var _stride := 1
var _tail := {}

static func consumer(e: Dictionary) -> String:
	match e.kind:
		"instance": return "copy/" + e.module_id
		"vatska": return "fluid/" + e.vt
	return e.kind

func _index(s) -> void:
	_rev = s.power_rev
	counts.clear()
	_loads.clear()
	_sources.clear()
	s.power_summary() # uppdaterar listan över maskiner utanför nät
	for i in range(-1, s.power_nets.size()):
		var needs := {}
		for e in (s.off_grid if i < 0 else s.power_nets[i].cons):
			var key := consumer(e)
			counts[key] = counts.get(key, 0) + 1
			needs[key] = needs.get(key, 0.0) + s.power_demand_of(e)
		_loads.append(needs)
		if i < 0:
			continue
		var fixed := {}
		for n in s.power_nets[i].nodes:
			if n.ptype == "pole":
				continue
			var key: String = "source/" + n.ptype
			counts[key] = counts.get(key, 0) + 1
			var kw := 0
			match n.ptype:
				"garage": kw = B.GARAGE_KW
				"vind": kw = s.wind.output(n)
				"sol":
					if s.lunar or n.get("legacy_power", false):
						kw = B.POWER.sol.kw
			fixed[key] = fixed.get(key, 0) + kw
		_sources.append(fixed)

func read(s) -> Dictionary:
	if s.power_rev != _rev:
		_index(s)
	var current := {ALL: Vector3.ZERO}
	for i in range(-1, s.power_nets.size()):
		var sat: float = 0.0 if i < 0 else s.power_nets[i].sat
		var group: Dictionary = _loads[i + 1]
		for key in group:
			var kw: float = group[key]
			var load := Vector3(kw * sat, kw, 0)
			current[key] = current.get(key, Vector3.ZERO) + load
			current[ALL] += load
		if i < 0:
			continue
		var net: Dictionary = s.power_nets[i]
		var supply: Dictionary = _sources[i].duplicate()
		var primary: float = net.base_kw
		if net.panels > 0:
			var solar: int = net.panels * s.Energy.solar_kw(s.tick_n)
			supply["source/sol"] += solar
			primary += solar
		for burner in net.burners:
			if burner.lit:
				supply["source/" + burner.ptype] += B.POWER[burner.ptype].kw
				primary += B.POWER[burner.ptype].kw
		if net.has("banks"):
			supply["source/batteribank"] = maxf(0.0, net.supply - primary)
		for key in supply:
			current[key] = current.get(key, Vector3.ZERO) + Vector3(0, 0, supply[key])
		current[ALL].z += net.supply
	return current

## Lika sekunder sparas i ett stycke. Äldre data slås ihop parvis till
## tidsvägda medelvärden. Varken historik eller sparfil växer med speltiden.
func sample(s) -> void:
	var reading := read(s)
	seconds += 1
	if not _recent.is_empty() and _recent.back().values_kw == reading:
		_recent.back().end = seconds
	else:
		_recent.append({"end":seconds, "values_kw":reading})
	if _recent[0].end <= seconds - HISTORY:
		_recent.pop_front()
	_add(_tail, reading)
	if seconds % _stride == 0:
		_bins.append(_tail)
		_tail = {}
		if _bins.size() >= MAX_BINS:
			for i in range(0, MAX_BINS, 2):
				# Slå ihop i en ny post. En tidigare sparbild behåller originalen.
				_bins[i] = _bins[i].duplicate()
				_add(_bins[i], _bins[i + 1])
			_bins = _bins.slice(0, MAX_BINS, 2)
			_stride *= 2

static func _add(target: Dictionary, values: Dictionary) -> void:
	for key in values:
		target[key] = target.get(key, Vector3.ZERO) + values[key]

func trace(key: String, period: int) -> Dictionary:
	var points := PackedVector3Array()
	var span := seconds if period == 0 else mini(period, seconds)
	var sum := Vector3.ZERO
	var step := 1
	if period == 0:
		step = _stride
		for bin in _bins:
			var v: Vector3 = bin.get(key, Vector3.ZERO)
			points.append(v / step)
			sum += v
		if seconds % step:
			var v: Vector3 = _tail.get(key, Vector3.ZERO)
			points.append(v / (seconds % step))
			sum += v
	else:
		var start := seconds - span
		for block in _recent:
			if block.end <= start:
				continue
			var value: Vector3 = block.values_kw.get(key, Vector3.ZERO)
			sum += value * (block.end - start)
			for i in range(start, block.end):
				points.append(value)
			start = block.end
	return {"points":points, "span":span, "step":step, "average":sum / maxi(span, 1), "energy":sum / 3600.0}

func data() -> Dictionary:
	return {"seconds":seconds, "recent":_recent, "bins":_bins, "stride":_stride, "tail":_tail}

## Endast sista radens sluttid och det pågående intervallet kan ändras.
func snapshot() -> Dictionary:
	var copy := data()
	copy.recent = _recent.duplicate()
	if not _recent.is_empty():
		copy.recent[-1] = _recent.back().duplicate()
	copy.bins = _bins.duplicate()
	copy.tail = _tail.duplicate()
	return copy

func restore(saved: Dictionary) -> void:
	if not saved.is_empty():
		seconds = saved.seconds
		_recent = saved.recent
		_bins = saved.bins
		_stride = saved.stride
		_tail = saved.tail

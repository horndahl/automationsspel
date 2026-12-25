extends RefCounted
## Mätvärden utanför spelregler och nätverkets kontrollsumma. Takter är lokala,
## totalsummorna och en glesare kurva följer med fabriken när den sparas.
## Varje sekund sparas en vektor per vara: tillverkat, förbrukat, levererat till kund.
const B = preload("res://scripts/sim/balance.gd")
const STAPLES := ["stal", "wafer", "kretskort"]
# Endast rådgivning. En bunt och ett uppehåll på 30 spelsekunder
# skiljer en ny serie från korta luckor mellan två leveranser.
var _last_run := {}
var repeats := {}
const HISTORY := 600
const TOTAL := 0
const MAX_POINTS := 48
var total_seconds := 0
var partial := false
var stride := 1
var _history := []
var _totals := {}
var seconds := 0
var _stage_start := 0
var _ticks := 0
var _now := {}
var _samples: Array[Dictionary] = []
var _steps := {}
var _cards := {}

func made(item: String, n := 1.0) -> void:
	_now[item] = _now.get(item, Vector3.ZERO) + Vector3(n, 0, 0)

func used(item: String, n := 1.0) -> void:
	_now[item] = _now.get(item, Vector3.ZERO) + Vector3(0, n, 0)

func shipped(item: String) -> void:
	_now[item] = _now.get(item, Vector3.ZERO) + Vector3(0, 0, 1)

## Samla utförda steg. En kopias alla portar behöver då bara summeras en gång
## per spelsekund och vid byte av kort. En hall räknas vid sina yttre portar.
func worked(id: int, card: Dictionary) -> void:
	if not is_same(_cards.get(id), card):
		if _cards.has(id):
			_flush_card(_cards[id], _steps[id])
		_cards[id] = card
		_steps[id] = 0
	_steps[id] += 1

func _flush_card(card: Dictionary, steps: int) -> void:
	var minutes := float(steps) / B.TICKS_PER_MIN
	for port in card.inputs:
		used(port.item, port.rate * minutes)
	for port in card.outputs:
		made(port.item, port.rate * minutes)

func _flush_work() -> void:
	for id in _steps:
		_flush_card(_cards[id], _steps[id])
	_steps.clear()
	_cards.clear()

func tick() -> void:
	_ticks += 1
	if _ticks < B.TPS:
		return
	_ticks = 0
	_flush_work()
	# Summera i dubbel precision även när en container ger bråkdelar per sekund.
	for it in _now:
		if not _totals.has(it):
			_totals[it] = PackedFloat64Array([0.0, 0.0, 0.0])
		var amount: Vector3 = _now[it]
		var sum: PackedFloat64Array = _totals[it]
		if amount.x > 0 and it in STAPLES and not repeats.has(it):
			if _last_run.has(it) and total_seconds - _last_run[it] > 30 and sum[0] >= B.STACK - 0.001:
				repeats[it] = true
			_last_run[it] = total_seconds
		for i in 3:
			sum[i] += amount[i]
	total_seconds += 1
	if total_seconds % stride == 0:
		_history.append(totals())
		if _history.size() >= MAX_POINTS:
			# Behåll varannan mätpunkt. Hela speltiden ryms även efter många timmar.
			_history = _history.slice(1, _history.size(), 2)
			stride *= 2
	if _samples.size() < HISTORY:
		_samples.append(_now)
	else:
		_samples[seconds % HISTORY] = _now
	_now = {}
	seconds += 1

func has_unit(item: String) -> bool:
	return _totals.has(item) and _totals[item][0] >= 0.999

func totals() -> Dictionary:
	var result := {}
	for it in _totals:
		var v: PackedFloat64Array = _totals[it]
		result[it] = Vector3(snappedf(v[0], 0.001), snappedf(v[1], 0.001), snappedf(v[2], 0.001))
	return result

func cumulative(item: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	if total_seconds == 0:
		return points
	points.append(Vector2.ZERO)
	for sample in _history:
		var v: Vector3 = sample.get(item, Vector3.ZERO)
		points.append(Vector2(v.x, v.y + v.z))
	if total_seconds % stride != 0:
		var v: Vector3 = totals().get(item, Vector3.ZERO)
		points.append(Vector2(v.x, v.y + v.z))
	return points

## En ögonblicksbild vid målgången. Räkna även den del av sekunden
## som ännu inte ritats i produktionsgrafen. Håll liter och styck isär.
func journey_totals() -> Dictionary:
	_flush_work()
	var all := totals()
	for it in _now:
		all[it] = all.get(it, Vector3.ZERO) + _now[it]
	var units := 0.0
	var litres := 0.0
	var shipped_units := 0.0
	for it in all:
		if B.FLUIDS.has(it):
			litres += all[it].x
		else:
			units += all[it].x
			shipped_units += all[it].z
	return {"units":roundi(units), "litres":roundi(litres), "shipped":roundi(shipped_units),
		"plates":roundi(all.get("plat", Vector3.ZERO).x), "partial":partial}

## Även den påbörjade sekunden följer med, utan att spara referenser till kort.
func data() -> Dictionary:
	_flush_work()
	return {"seconds": total_seconds, "partial": partial, "totals": _totals, "history": _history,
		"stride": stride, "ticks": _ticks, "now": _now, "runs": _last_run, "repeats": repeats}

func restore(saved: Dictionary, played: bool) -> void:
	if saved.is_empty():
		partial = played
		return
	total_seconds = saved.seconds
	partial = saved.partial
	_totals = saved.totals
	_history = saved.history
	stride = saved.stride
	_ticks = saved.ticks
	_now = saved.now
	_last_run = saved.get("runs", {})
	repeats = saved.get("repeats", {})

## Takter per minut för den uppmätta delen av perioden. Räkna bara vid avläsning.
func rates(period: int) -> Dictionary:
	var n := mini(period, _samples.size())
	var totals := {}
	for t in range(seconds - n, seconds):
		var sample := _samples[t % HISTORY]
		for it in sample:
			totals[it] = totals.get(it, Vector3.ZERO) + sample[it]
	for it in totals:
		totals[it] = (totals[it] * (60.0 / n)).snapped(Vector3.ONE * 0.001)
	return totals

## Leveranstakten i orderboken räknas från den aktiva etappens första
## hela sekund. Tillverkning och förbrukning har kvar hela minutens data.
func begin_stage() -> void:
	_stage_start = seconds + 1

func stage_seconds() -> int:
	return maxi(0, seconds - _stage_start)

func project_rates() -> Dictionary:
	var result := rates(60)
	var n := stage_seconds()
	if n < 60 and n < seconds:
		var recent := rates(n)
		for it in result:
			result[it].z = recent.get(it, Vector3.ZERO).z
	return result

## Lika breda intervall för kurvorna. Den senaste punkten omfattar alltid
## den senaste hela sekunden. Delintervall normaliseras efter verklig längd.
func trend(item: String, period: int, bins := 12) -> PackedVector2Array:
	var n := mini(period, _samples.size())
	var points := PackedVector2Array()
	var count := mini(n, bins)
	for i in count:
		var start := seconds - n + i * n / count
		var stop := seconds - n + (i + 1) * n / count
		var total := Vector3.ZERO
		for t in range(start, stop):
			total += _samples[t % HISTORY].get(item, Vector3.ZERO)
		points.append(Vector2(total.x, total.y + total.z) * (60.0 / (stop - start)))
	return points

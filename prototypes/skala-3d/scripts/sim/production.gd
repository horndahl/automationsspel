extends RefCounted
## Lokala mätvärden, utanför spelregler, sparning och nätverkets kontrollsumma.
## Varje sekund sparas en vektor per vara: tillverkat, förbrukat, levererat till kund.
const B = preload("res://scripts/sim/balance.gd")
const HISTORY := 300
var seconds := 0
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

func tick() -> void:
	_ticks += 1
	if _ticks < B.TPS:
		return
	_ticks = 0
	for id in _steps:
		_flush_card(_cards[id], _steps[id])
	_steps.clear()
	_cards.clear()
	if _samples.size() < HISTORY:
		_samples.append(_now)
	else:
		_samples[seconds % HISTORY] = _now
	_now = {}
	seconds += 1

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

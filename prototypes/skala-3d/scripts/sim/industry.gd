extends RefCounted
## Jordens orderbok efter månen. Ett projekt i taget använder kajen.
## Erbjudandena är reproducerbara, valda projekt sparar själva kraven.
const B = preload("res://scripts/sim/balance.gd")
const CLIENTS := ["Norrsken Rymdteknik", "Bergslaget", "Frostviken Drivmedel"]
const PROJECTS := [
	# Byggmaterial, parti till invigningen och grundtakt för löpande drift.
	[
		["A new space station", {"kretskort":200}, {"sondmodul":30}, {"sondmodul":6}],
		["The polar observatory", {"lins":100}, {"navigator":30}, {"navigator":6}],
		["The satellite network", {"servo":180}, {"sensor":120}, {"sensor":12}],
	],
	[
		["Electrifying Norrland", {"stal":500}, {"motor":100}, {"motor":60}],
		["The coastal railway", {"aluminium":480}, {"tryckkarl":60}, {"stal":45}],
		["The deep mine", {"stal":350}, {"kolfiber":100}, {"tryckkarl":12}],
	],
	[
		["The Arctic research base", {"is":200}, {"drivcell":30}, {"drivcell":6}],
		["The island microgrid", {"batteri":80}, {"laddat":48}, {"laddat":12}],
		["The icebreaker fleet", {"is":300}, {"kraftmodul":30}, {"kraftmodul":6}],
	],
]
# Löpande drift efter introduktionen. En kombination per kund och projekt.
const OPERATIONS := [
	[{"sondmodul":12, "kretskort":30}, {"navigator":20, "sondmodul":10}, {"sondmodul":12, "sensor":15}],
	[{"motor":60, "stal":30}, {"aluminium":24, "stal":45}, {"tryckkarl":20, "motor":45}],
	[{"is":30, "drivcell":10}, {"laddat":24, "batteri":12}, {"drivcell":12, "kraftmodul":6}],
]
# Första samdriften följer direkt på ett dubbeluppdrag. Ge plats för
# att bygga den tredje linjen utan att först kräva dubbla slutkapaciteten.
const WARMUP := [
	{"sondmodul":6, "sensor":10}, {"tryckkarl":10, "motor":30}, {"drivcell":6, "kraftmodul":6},
]
const PARTNERS := [
	["sondmodul", "navigator", "sensor"],
	["stal", "motor", "aluminium"],
	["drivcell", "is", "laddat"],
]
# Takten för ett samarbete har tre olika varor och ryms sammanlagt
# på ett grundband (120/min). Flera separata band underlättar sortering.
const RATES := {"sondmodul":6, "navigator":6, "sensor":12, "stal":30, "motor":30,
	"aluminium":12, "drivcell":6, "is":30, "laddat":12}

static func _phase(items: Dictionary, seconds := 0, customers := {}) -> Dictionary:
	return {"items":items, "seconds":seconds, "customers":customers}

static func offer(level: int, slot: int) -> Dictionary:
	# Introducera en sak i taget. Högre nivåer växlar material och
	# samarbeten i stället för att till sist kräva omöjliga bandhastigheter.
	var variant := (level - 1) % 3
	if slot == 1 and level in [3, 4]:
		variant = 0 if level == 3 else 2
	if level > 6:
		variant = (variant + (level / 4) + slot) % 3
	var template: Array = PROJECTS[slot][variant]
	# Väx ett steg per återbesök. De dyrare projekten kräver redan
	# flera produktionskedjor och samdrift. Behåll jämna tillverkningsserier.
	var rounds := mini(6, (level - 1) / 3)
	var batch := {}
	for it in template[1]:
		var base: int = template[1][it]
		batch[it] = 10 * roundi(base * (1.0 + rounds / 3.0) / 10.0)
	if slot == 0 and level == 4:
		batch = {"kretskort":160, "servo":80}
	var phases := [_phase(batch)]
	if level < 3:
		phases.append(_phase(template[2].duplicate()))
	else:
		var line: Dictionary = template[3].duplicate()
		if level == 6:
			line = WARMUP[slot].duplicate()
		elif level >= 5:
			line = OPERATIONS[slot][variant].duplicate()
		phases.append(_phase(line, 60 * (5 if level == 6 else mini(8, level + 2))))
	if level >= 6:
		var items := {}
		var recipients := {}
		for client in CLIENTS.size():
			var pick := (level / (client + 1) + slot + client) % 3
			var it: String = PARTNERS[client][pick]
			recipients[it] = client
			items[it] = RATES[it] * (2 if level > 8 and client == slot else 1)
		phases.append(_phase(items, 600, recipients))
	return {"title":template[0], "client":slot, "phases":phases}

## Efter lastningens första steg blir orderboken en förhandsvisning.
## När filmen börjar har expeditionen företräde. Bara choose öppnar kajen.
static func book_available(s) -> bool:
	return not s.first_landing.is_empty() or (not s.loaded() and s.loading_ticks() > 0)

static func active(s) -> Dictionary:
	var slot: int = s.industry.get("active", -1)
	return s.industry.runs[slot] if slot >= 0 else {}

static func phase(run: Dictionary) -> Dictionary:
	return run.phases[run.step]

static func _reset(run: Dictionary) -> void:
	run.delivered = {}
	run.held = 0
	run.clock = 0
	# Äldre påbörjade projekt behåller etapp, leveranser och intjänad tid.
	for key in ["window", "bucket", "rate"]:
		run.erase(key)

static func choose(s, slot: int, revision: int):
	if s.first_landing.is_empty() or not s.loaded():
		return B.t("Complete the Moon landing first.")
	var book: Dictionary = s.industry
	if slot < -1 or slot >= CLIENTS.size() or revision != book.get("revision", 0) or (slot == -1) != (book.get("active", -1) >= 0):
		return B.t("The order book changed. Check the current project.")
	if book.is_empty():
		book.merge({"level":1, "revision":0, "last":"", "runs":{}})
	if slot >= 0 and not book.runs.has(slot):
		var run := offer(book.level, slot)
		run.step = 0
		_reset(run)
		book.runs[slot] = run
	book.active = slot
	book.revision += 1
	s.production.begin_stage()
	s.log_event("industry_choice", {"level":book.level, "client":slot})
	if slot >= 0:
		# Även en sparning med redan tömd karta ska kunna fortsätta.
		for item in B.RAW:
			renew_if_empty(s, item)
	return null

## Behåll kartans ändliga fält. Först när ALLA rutor av ett råämne är
## tömda i världen får just det ämnet en ny brytnivå på samma platser.
static func renew_if_empty(s, item: String) -> void:
	var cells := []
	for c in s.ore:
		if s.ore[c] != item:
			continue
		if s.ore_left(c.x, c.y) > 0:
			return
		cells.append(c)
	if cells.is_empty():
		return
	for c in cells:
		s.ore_used.erase(c)
	for e in s.world.entities:
		if e.kind == "drill" and e.item == item and e.get("empty", false) and s.drill_ore_left(e) > 0:
			e.erase("empty")
			e.erase("depleted_at")
	s._trouble_key.clear()
	s.world.power_rev += 1
	s.events.append({"kind":"new_seam", "cells":cells})
	s.say(B.t("New deposits of %s are available at the old mining sites.") % B.item_name(item).to_lower())

## För samdrift är delivered den oanvända bufferten. Tid är gemensam
## för alla varor. Heltalskvoter undviker avrundningsfel vid t.ex. 45/min.
static func total(p: Dictionary, item: String) -> int:
	return p.items[item] * maxi(1, p.seconds / 60)

static func _used(run: Dictionary, item: String) -> int:
	var p := phase(run)
	return (run.held * int(p.items[item])) / 60 if p.seconds > 0 else 0

static func received(run: Dictionary, item: String) -> int:
	return mini(total(phase(run), item), _used(run, item) + int(run.delivered.get(item, 0)))

static func remaining(run: Dictionary, item: String) -> int:
	return total(phase(run), item) - received(run, item)

## Hur många hela sekunder till klarar kajen med redan inlämnade varor?
static func coverage(run: Dictionary, item: String) -> int:
	return maxi(0, received(run, item) * 60 / int(phase(run).items[item]) - int(run.held))

static func wants(s, item: String) -> bool:
	var run := active(s)
	return not run.is_empty() and phase(run).items.has(item) and remaining(run, item) > 0

static func accepts(s, item: String) -> bool:
	var run := active(s)
	if run.is_empty() or run.delivered.get(item, 0) >= phase(run).items.get(item, 0):
		return false
	return phase(run).seconds == 0 or remaining(run, item) > 0

static func deliver(s, item: String) -> void:
	var run := active(s)
	run.delivered[item] = run.delivered.get(item, 0) + 1

## Kajen kan hålla en minuts behov i reserv per vara. Arbetet tar
## en sekund i taget, bara när alla kunder har material för den sekunden.
## Vid ett stopp ligger alla andra leveranser kvar. Inget går ut på tid.
static func tick(s) -> void:
	var run := active(s)
	if run.is_empty():
		return
	var p := phase(run)
	if p.seconds > 0:
		run.clock += 1
		if run.clock < B.TPS:
			return
		run.clock = 0
		for item in p.items:
			if coverage(run, item) < 1:
				return
		for item in p.items:
			var after: int = (run.held + 1) * int(p.items[item]) / 60
			run.delivered[item] -= after - _used(run, item)
		run.held += 1
		if run.held < p.seconds:
			return
	else:
		for item in p.items:
			if run.delivered.get(item, 0) < p.items[item]:
				return
	var book: Dictionary = s.industry
	book.revision += 1
	run.step += 1
	if run.step < run.phases.size():
		_reset(run)
		s.production.begin_stage()
		s.say(B.t("Delivery complete. Stage %d is ready in the order book (F4).") % (run.step + 1))
		return
	book.last = run.title
	book.runs.clear()
	book.active = -1
	book.level += 1
	s.log_event("industry_done", {"level":book.level - 1, "client":run.client})
	s.say(B.t("%s complete! Industry level %d · Choose a new project (F4).") % [B.t(book.last), book.level])

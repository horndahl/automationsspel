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
		["The satellite network", {"servo":150}, {"sensor":120}, {"sensor":12}],
	],
	[
		["Electrifying Norrland", {"stal":500}, {"motor":100}, {"motor":60}],
		["The coastal railway", {"aluminium":500}, {"tryckkarl":80}, {"stal":45}],
		["The deep mine", {"stal":350}, {"kolfiber":100}, {"tryckkarl":12}],
	],
	[
		["The Arctic research base", {"is":200}, {"drivcell":30}, {"drivcell":6}],
		["The island microgrid", {"batteri":80}, {"laddat":60}, {"laddat":12}],
		["The icebreaker fleet", {"is":300}, {"kraftmodul":30}, {"kraftmodul":6}],
	],
]
# Löpande drift efter introduktionen. En kombination per kund och projekt.
const OPERATIONS := [
	[{"sondmodul":12, "kretskort":30}, {"navigator":20, "sondmodul":10}, {"sondmodul":12, "sensor":15}],
	[{"motor":60, "stal":30}, {"aluminium":24, "stal":45}, {"tryckkarl":20, "motor":45}],
	[{"is":30, "drivcell":10}, {"laddat":24, "batteri":12}, {"drivcell":12, "kraftmodul":6}],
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
	var scale := mini(level, 4)
	if level >= 6:
		scale = 4 + mini(4, (level - 6) / 3) + ((level * 3 + slot) % 5)
	var batch := {}
	for it in template[1]:
		batch[it] = template[1][it] * scale
	if slot == 0 and level == 4:
		batch = {"kretskort":500, "servo":250}
	var phases := [_phase(batch)]
	if level < 3:
		phases.append(_phase(template[2].duplicate()))
	else:
		var line: Dictionary = template[3].duplicate()
		if level >= 5:
			line = OPERATIONS[slot][variant].duplicate()
		phases.append(_phase(line, 60 * mini(8, level + 2)))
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

static func active(s) -> Dictionary:
	var slot: int = s.industry.get("active", -1)
	return s.industry.runs[slot] if slot >= 0 else {}

static func phase(run: Dictionary) -> Dictionary:
	return run.phases[run.step]

static func _reset(run: Dictionary) -> void:
	run.delivered = {}
	run.held = 0
	run.clock = 0
	run.window = []
	run.bucket = {}
	run.rate = {}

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

static func wants(s, item: String) -> bool:
	var run := active(s)
	if run.is_empty():
		return false
	var p := phase(run)
	return p.items.has(item) and (p.seconds > 0 or run.delivered.get(item, 0) < p.items[item])

static func accepts(s, item: String) -> bool:
	var run := active(s)
	return not run.is_empty() and run.delivered.get(item, 0) < phase(run).items.get(item, 0)

static func deliver(s, item: String) -> void:
	var run := active(s)
	run.delivered[item] = run.delivered.get(item, 0) + 1
	if phase(run).seconds > 0:
		run.bucket[item] = run.bucket.get(item, 0) + 1

static func _enough(run: Dictionary, p: Dictionary) -> bool:
	for item in p.items:
		if run.delivered.get(item, 0) < p.items[item]:
			return false
	return true

## Takt mäts över den senaste spelminuten per projekt. Tid, mätfönster
## och halva sekunder fryses i fritt bygge. En vara kan aldrig räknas två gånger.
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
		run.rate = run.delivered.duplicate()
		if _enough(run, p):
			run.held += 1
		run.window.append(run.bucket)
		run.bucket = {}
		if run.window.size() >= 60:
			var oldest: Dictionary = run.window.pop_front()
			for item in oldest:
				run.delivered[item] -= oldest[item]
		if run.held < p.seconds:
			return
	elif not _enough(run, p):
		return
	var book: Dictionary = s.industry
	book.revision += 1
	run.step += 1
	if run.step < run.phases.size():
		_reset(run)
		s.say(B.t("Delivery complete. Stage %d is ready in the order book (F4).") % (run.step + 1))
		return
	book.last = run.title
	book.runs.clear()
	book.active = -1
	book.level += 1
	s.log_event("industry_done", {"level":book.level - 1, "client":run.client})
	s.say(B.t("%s complete! Industry level %d · Choose a new project (F4).") % [B.t(book.last), book.level])

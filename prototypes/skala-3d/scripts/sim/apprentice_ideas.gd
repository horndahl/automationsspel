extends RefCounted
## Erfarenhet hör till en lärling. En färdig idé hör till hela fabriken,
## även när upphovspersonen får en annan syssla eller skrotas.
const B = preload("res://scripts/sim/balance.gd")
const GOALS := {"robot2":20, "sele":3, "mall":5}
const DISCOUNT := 20
static var _prices := {}

## Anropas bara vid verklig brytning, full avlämning eller färdigt bygge.
static func record(s, robot: Dictionary, id: String) -> void:
	if s.ideas.has(id) or s.research_is_done(id):
		return
	if not robot.has("experience"):
		robot.experience = {}
	var n: int = robot.experience.get(id, 0) + 1
	robot.experience[id] = n
	if n < GOALS[id]:
		return
	s.ideas[id] = {"author":robot.id, "used":false}
	s.log_event("idea", {"project":id, "robot":robot.id})
	s.say(B.t("Apprentice %d has an idea for %s. Open Research (F) to save %d%% on parts.") % [robot.id, B.t(B.research_def(id).name), DISCOUNT])

## Beräkna priset från grundreceptet. Ändra aldrig den delade definitionen.
static func price(id: String) -> Dictionary:
	if not _prices.has(id):
		var cost: Dictionary = B.research_def(id).cost.duplicate()
		for item in cost:
			cost[item] -= int(cost[item]) * DISCOUNT / 100
		_prices[id] = cost
	return _prices[id]

static func apply(s, id: String) -> String:
	if not GOALS.has(id) or not s.research_open() or not s.ideas.has(id) or s.research_is_done(id) or s.ideas[id].used:
		return B.t("This idea is no longer available.")
	s.ideas[id].used = true
	# Om en del redan är färdigbearbetad läggs just överskottet på
	# verkstadens hylla. Vanliga hämtningar och band läser samma behov.
	if s.research_active == id:
		var cost := price(id)
		for item in cost:
			var extra: int = s.research_paid.get(item, 0) - cost[item]
			if extra > 0:
				s.research_paid[item] = cost[item]
				s.workshop[item] = int(s.workshop.get(item, 0)) + extra
	s.log_event("idea_used", {"project":id, "robot":s.ideas[id].author})
	return ""

## Visa den som är närmast målet. Vid lika antal vinner lägst nummer.
## Ett färdigt förslag behåller alltid den som först fick idén.
static func progress(s, id: String) -> Vector2i:
	if s.ideas.has(id):
		return Vector2i(s.ideas[id].author, GOALS[id])
	var best := Vector2i.ZERO
	for r in s.robots:
		if not r.has("experience"):
			continue
		var n: int = r.experience.get(id, 0)
		if n > best.y or (n > 0 and n == best.y and r.id < best.x):
			best = Vector2i(r.id, n)
	return best

static func available(s, id: String) -> bool:
	return s.ideas.has(id) and not s.ideas[id].used and not s.research_is_done(id)

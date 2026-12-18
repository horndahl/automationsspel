extends RefCounted
## Ett prov per forskningsprojekt i hela fabriken. Framstegen hör till
## verkstaden så att de överlever när spelaren flyttar exemplaret.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Field = preload("res://scripts/sim/fieldwork.gd")
const TOOLS := {"bro":"bridge", "borr1":"drill", "aluminium":"vatska"}
const DRILL_GOAL := 50

static func issue(s, id: String) -> void:
	# En av de inlämnade plåtarna per bana kan skickas ut på prov.
	s.trials[id] = {"unit":-1, "progress":0, "samples":3 if id == "bro" else 0}
	if id == "aluminium":
		s.fieldwork = {"stage":"pickup", "samples":0, "ore":0}
		s.say(B.t("Mobile station ready. Pick it up at the garage in a flatbed or box truck."))
		return
	s.say(B.t("%s prototype ready. Open Research (F) to place it for free.") % B.t(B.research_def(id).name))

static func unit(s, id: String):
	var uid: int = s.trials.get(id, {}).get("unit", -1)
	return s.world.find_id(uid) if uid >= 0 else null

static func tool(id: String) -> Dictionary:
	if id == "aluminium":
		return {"kind":"vatska", "vt":"raffinaderi", "prototype":id}
	return {"kind":TOOLS[id], "prototype":id}

static func matches(t: Dictionary) -> bool:
	var id = t.get("prototype")
	return TOOLS.has(id) and TOOLS[id] == t.get("kind") and (id != "aluminium" or t.get("vt") == "raffinaderi")

static func available(s, t: Dictionary) -> bool:
	var id = t.get("prototype")
	return s.trials.has(id) and matches(t) and s.trials[id].unit < 0 and (id != "aluminium" or s.fieldwork.stage == "test")

static func mount(s, e: Dictionary, id: String, supplied: bool) -> void:
	e.prototype = id
	if supplied:
		e.trial_new = true
	s.trials[id].unit = e.id
	s.events.append({"kind":"prototype", "id":e.id, "project":id})

static func release(s, e: Dictionary) -> void:
	if e.has("prototype"):
		if e.has("sample_used"):
			s.fieldwork.ore += e.sample_used
			e.erase("sample_used")
		s.trials[e.prototype].unit = -1
		e.erase("prototype")
		e.erase("trial_new")

## Räkna bara verklig passage, brytning eller färdig aluminium.
static func record(s, e: Dictionary, lane := -1) -> void:
	var id: String = e.prototype
	var trial: Dictionary = s.trials[id]
	if trial.unit != e.id:
		return
	if id == "bro":
		trial.progress |= 1 << lane
		if trial.progress != 3:
			return
	else:
		trial.progress += 1
		if trial.progress < (Field.OUTPUT if id == "aluminium" else DRILL_GOAL):
			return
	if id == "aluminium":
		s.fieldwork.stage = "done"
	release(s, e)
	s.trials.erase(id)
	s.finish_research(id)

## Testplåtar använder samma banor och köregler som vanliga varor.
## Välj ett utgående band. En redan full utfart ger ingen gratis passage.
static func output(s, e: Dictionary, lane: int) -> int:
	for d in [lane, lane + 2]:
		var next = s.world.at(e.x + Grid.DX[d], e.y + Grid.DY[d])
		if next != null and next.kind == "belt" and next.rot == d:
			return d
	return -1

static func dispatch(s, uid: int) -> String:
	var e = unit(s, "bro")
	if e == null or e.id != uid:
		return B.t("Place the prototype first.")
	if not s.in_reach(e.x, e.y):
		return B.t("Too far away – go closer.")
	var trial: Dictionary = s.trials.bro
	var sent := false
	var missing := false
	for k in 2:
		var bit := 1 << k
		if trial.progress & bit or e.lanes[k] != null:
			continue
		var d := output(s, e, k)
		if d < 0:
			continue
		if not (trial.samples & bit) and s.store.get("plat", 0) <= 0:
			missing = true
			continue
		if s.world.offer(s, e.x, e.y, "plat", d):
			if trial.samples & bit:
				trial.samples &= ~bit
			else:
				s.store.plat -= 1
			sent = true
	if sent:
		return ""
	if missing:
		return B.t("No spare test plate. Pick up a plate or make one from metal (Q).")
	return guidance(s, "bro")

static func progress(id: String, trial: Dictionary) -> String:
	if id == "bro":
		return "%d/2" % (int(trial.progress & 1) + int((trial.progress >> 1) & 1))
	return "%d/%d" % [trial.progress, Field.OUTPUT if id == "aluminium" else DRILL_GOAL]

static func goal(id: String) -> String:
	if id == "aluminium":
		return B.t("Bring %d bauxite cores home by truck. Make %d aluminium with the prototype.") % [Field.SAMPLES, Field.OUTPUT]
	if id == "bro":
		return B.t("Pass one item across each lane. Two test plates are included.")
	return B.t("Mine %d ore with the prototype. Fit an existing drill or place a new one on ore.") % DRILL_GOAL

static func guidance(s, id: String) -> String:
	var e = unit(s, id)
	if id == "aluminium":
		return Field.guidance(s) if Field.active(s) else Field.refinery_hint(s, e)
	if e == null:
		return B.t("Place the bridge on a belt or an empty tile. Progress stays when you move it.") if id == "bro" else goal(id)
	if id == "bro":
		var mask: int = s.trials.bro.progress
		for k in 2:
			if not (mask & (1 << k)) and e.lanes[k] != null:
				return B.t("Clear the exit so the item can leave the bridge.")
		if not (mask & 1) and output(s, e, 0) < 0:
			return B.t("Run a belt north or south, pointing away from the bridge.")
		if not (mask & 2) and output(s, e, 1) < 0:
			return B.t("Run a belt east or west, pointing away from the bridge.")
		return B.t("Feed the bridge by belt or send the test plates.")
	if e.get("empty", false):
		return B.t("Field depleted. Move the prototype to fresh ore. Progress is kept.")
	if e.get("pw", 1.0) <= 0.0:
		return B.t("Connect the drill to power. It needs %d kW.") % B.POWER_DRILL_KW
	if e.out >= 2:
		return B.t("Output full. Run a belt from the arrow to storage or a factory.")
	return B.t("Keep the drill powered and its output clear.")

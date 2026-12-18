extends RefCounted
## Ett separat utkast på det delade ritbordet. Bara en av ritningarna körs åt gången.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const FRAME := Vector2i(10, 6)
const GOAL := 24
const RECIPE := "motor_par"
const INPUTS := ["metall", "koppar"]

static func available(s) -> bool:
	return s.phase == "floor" and s.has_unlock("recipe:motor") and not s.has_unlock("recipe:" + RECIPE)

static func active(s) -> bool:
	return s.engineering.get("active", false)

static func start(s) -> void:
	# En press klarar båda motorerna, men dragverket ger bara 60 av 72 tråd/min.
	var g := Grid.new()
	g.add(Grid.make_machine("press", 1, 1, 1))
	g.add(Grid.make_machine("dragverk", 1, 3, 1))
	g.add(Grid.make_machine("montering", 4, 1, 1, RECIPE))
	for x in [0, 2, 3, 6, 7, 8, 9]:
		g.add(Grid.make_belt(x, 1, 1))
	for c in [Vector2i(0, 3), Vector2i(2, 3), Vector2i(3, 2), Vector2i(0, 5)]:
		g.add(Grid.make_belt(c.x, c.y, 1))
	g.add(Grid.make_belt(3, 3, 0))
	var ports := [
		{"edge":3, "offset":1, "dir":"in", "item":"metall"},
		{"edge":3, "offset":3, "dir":"in", "item":"koppar"},
		{"edge":3, "offset":5, "dir":"in", "item":"koppar"},
		{"edge":1, "offset":1, "dir":"out", "item":null},
	]
	s.bench = {"frame":FRAME, "grid":g, "ports":ports, "editing":null, "name":"Motor pair", "level":1}
	s.sync_bench_ports()

static func switch_board(s, enter: bool, draft_name: String) -> String:
	if not available(s) or active(s) == enter:
		return B.t("The drawing board has already changed.")
	var saved: Dictionary = s.engineering.get("parked", {})
	var current: Dictionary = s.bench_data()
	if enter and current.editing == null and not draft_name.is_empty():
		current.name = draft_name
	s.engineering.parked = current
	s.engineering.active = enter
	if saved.is_empty():
		start(s)
	else:
		s.restore_bench(saved)
	return ""

static func wiring(s) -> int:
	# Textsparningar sorterar om nycklarna. Jämför bara själva ritningen i fast ordning.
	var parts := []
	for p in s.bench.ports:
		parts.append([p.edge, p.offset, p.dir, p.item])
	for e in s.bench.grid.entities:
		if e.kind != "source" and e.kind != "sink":
			parts.append([e.kind, e.x, e.y, e.rot, e.get("mtype"), e.get("recipe"), e.get("filter")])
	return hash(parts)

## Kontrollera ramen och hela flödet även om en inport skulle mata färdiga varor.
static func assess(s, version: Dictionary, stalls: Dictionary) -> Dictionary:
	var rate := 0.0
	for out in version.card.outputs:
		if out.item == "motor":
			rate += out.rate
	var report := {"rate":rate, "reason":"", "wiring":wiring(s)}
	var pair = null
	var drawers := 0
	var press := false
	for e in version.entities:
		if e.kind != "machine":
			continue
		if e.recipe == RECIPE:
			pair = e
		elif e.mtype == "dragverk":
			drawers += 1
		elif e.mtype == "press":
			press = true
		elif e.recipe != null and B.RECIPES[e.recipe].output == "motor":
			report.reason = "pair"
			return report
	if version.frame != FRAME or version.level != 1 or version.get("draft_ports", version.ports).any(func(p): return p.dir == "in" and p.item not in INPUTS):
		report.reason = "frame"
	elif pair == null:
		report.reason = "pair"
	elif rate + 0.00001 < GOAL:
		var gap: Dictionary = s.bench.grid.output_gap("motor", FRAME)
		var wait_plate: int = stalls.get("plat", 0)
		var wait_wire: int = stalls.get("trad", 0)
		if (rate == 0 and not gap.is_empty()) or stalls.get("block", 0) > maxi(wait_plate, wait_wire):
			report.reason = "exit"
		elif not press or wait_plate > wait_wire or not version.card.inputs.any(func(i): return i.item == "metall"):
			report.reason = "plate"
		elif not version.card.inputs.any(func(i): return i.item == "koppar"):
			report.reason = "copper"
		elif drawers < 2:
			report.reason = "wire"
		else:
			report.reason = "feed"
	return report

static func advice(reason: String) -> String:
	match reason:
		"frame": return B.t("Use a 10×6 frame with only metal and copper inputs.")
		"pair": return B.t("Use Motor pair in the assembler. Connect its arrow to an output.")
		"exit": return B.t("Output blocked. Check the belt from the assembler to the output port.")
		"plate": return B.t("Check the metal input. Run a belt from the press to the assembler for plates.")
		"copper": return B.t("No copper is getting through. Connect a copper input to a wire drawer.")
		"wire": return B.t("One wire drawer supplies 60 wire/min. Motor pair needs 72. Add another drawer in parallel.")
		"feed": return B.t("The assembler is waiting for wire. Check that copper reaches both drawers and that both feed the assembler.")
	return B.t("Use only metal and copper. Test the line to find its bottleneck.")

static func complete(s, id: String) -> void:
	s.restore_bench(s.engineering.parked)
	s.engineering = {"module_id":id, "rate":s.engineering.report.rate}
	s.unlocks.append("recipe:" + RECIPE)
	s.log_event("engineering_passed", {"module":id, "rate":s.engineering.rate})

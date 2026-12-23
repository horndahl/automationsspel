extends RefCounted
## Insatser till återstående forskningsdelar, före den första navigatorn.
const ProductionReport = preload("res://scripts/production_report.gd")
const B = preload("res://scripts/sim/balance.gd")
const LineTiles = preload("res://scripts/line_tiles.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const PARTS := ["laser", "sensor"]
const INPUTS := ["kretskort", "wafer", "lins", "stal"]

var cells := {}
var supplies := {}
var materials: VBoxContainer
var hint: Label
var project: Button
var reading := ProbePlan.new()

## Dela på saldot av kretskort. En sensor som redan lämnats in ska
## varken kräva ett nytt kort eller en ny wafer i planen.
static func calculate(s) -> Dictionary:
	var cost: Dictionary = s.research_cost("navigator")
	var missing := {}
	var needs := {}
	var free := {}
	for it in PARTS:
		var recipe: Dictionary = B.RECIPES[it]
		missing[it] = maxi(0, cost[it] - s.research_stock(it, "navigator"))
		var batches := ceili(float(missing[it]) / recipe.count)
		for raw in recipe.inputs:
			needs[raw] = needs.get(raw, 0) + batches * recipe.inputs[raw]
	for it in INPUTS:
		free[it] = ProbePlan.available(s, it)
	return {"cost":cost, "missing":missing, "needs":needs, "free":free, "ready":missing.laser + missing.sensor == 0}

static func guide(data: Dictionary, running: Dictionary) -> String:
	if data.ready:
		return B.t("Both sets are ready. Start Navigator research and deliver the parts to the workshop.")
	var laser: bool = data.missing.laser > 0 and not running.has("laser")
	var sensor: bool = data.missing.sensor > 0 and not running.has("sensor")
	if not laser and not sensor:
		return B.t("Production is running. Take the first %d lasers and %d sensors to the workshop. Keep both lines for the next step.") % [data.cost.laser, data.cost.sensor]
	if laser and data.free.lins < data.needs.lins and not running.has("lins"):
		var lenses: int = data.needs.lins - data.free.lins
		return B.t("Feed %d crystals to a grinder for %d lenses. Each laser needs one lens.") % [lenses * B.RECIPES.lins.inputs.kristall, lenses]
	if laser and sensor:
		return B.t("Run two assemblers in parallel. Split the circuit boards between them and send extra wafers to the sensor line.")
	if sensor:
		return B.t("Make %d more sensors. Each needs a circuit board and a separate wafer.") % data.missing.sensor
	return B.t("Make %d more lasers. Feed lenses, circuit boards and steel to a second assembler.") % data.missing.laser

func build(ui, parent: Control) -> void:
	var panel: Control = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	parent.add_child(panel)
	var col: VBoxContainer = ui._column(8)
	panel.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	var heading: Label = ui._group_label(B.t("Workshop · parts for research").to_upper())
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	header.add_child(ui._grey(B.t("Select a line below")))
	cells = LineTiles.build(ui, col, PARTS, "Optics_", true, true)
	materials = ui._column(5)
	col.add_child(materials)
	materials.add_child(ui._group_label(B.t("Inputs for the remaining parts · available / needed").to_upper()))
	var row := HBoxContainer.new()
	materials.add_child(row)
	supplies.clear()
	for it in INPUTS:
		var b: Button = ui._button("", ui.production_panel.open_base.bind(it))
		b.name = "Supply_" + it
		b.icon = ui.item_icon(it)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 56
		b.tooltip_text = B.t("Steady production") + " · " + B.item_name(it)
		row.add_child(b)
		supplies[it] = b
	var note: Label = ui._grey(B.t("The left number counts loose parts in your backpack and unprotected storage. Belts and machines may already cover the difference."))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	materials.add_child(note)
	hint = ui._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	project = ui._top(B.t("Research") + " · " + B.item_name("navigator"), "forskning", ui._focus_research.bind("navigator"))
	col.add_child(project)
	refresh(ui.main.s)

func refresh(s) -> void:
	reading.sample(s)
	var data := calculate(s)
	for it in PARTS:
		var goal: int = data.cost[it]
		var n: int = goal - data.missing[it]
		var rate := B.t("Made · %s/min") % reading._shown_rate(it) if s.production.seconds else B.t("On hand %d") % n
		LineTiles.update(cells[it], "%d/%d" % [n, goal], rate, n, goal)
	materials.visible = not data.ready
	for it in INPUTS:
		var b: Button = supplies[it]
		var want: int = data.needs[it]
		var have: int = data.free[it]
		b.visible = want > 0
		b.text = "%s\n%d / %d" % [B.item_name(it), have, want]
		var color := LineTiles.GOOD if have >= want else LineTiles.LOW
		if b.get_theme_color("font_color") != color:
			b.add_theme_color_override("font_color", color)
	if s.research_active == "navigator":
		var gaps: Dictionary = s.workshop_gaps()
		hint.text = B.t("All parts delivered") if gaps.is_empty() else B.t("Still needed at the workshop · %s") % B.cost_label(gaps)
	elif s.research_state("navigator") == "queued":
		hint.text = B.t("%s is already queued. Check its materials before it starts.") % B.item_name("navigator")
	else:
		hint.text = guide(data, ProductionReport.running_lines(s))

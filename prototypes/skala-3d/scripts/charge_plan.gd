extends RefCounted
## Samma plan för receptet och expeditionen. Lager och kaj räknas en gång.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const BuildCatalog = preload("res://scripts/build_catalog.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const Report = preload("res://scripts/production_report.gd")
const CELL := B.FLUID_PARTS.laddare
const TARGET := B.EXPEDITION.kraftmodul
const POWER := 2 * (CELL.kw + B.POWER_MACHINE_KW)
const PARTS := ["litium", "grafit", "koppar", "aluminium", "kretskort"]

var status: Label
var hint: Label
var materials: VBoxContainer
var use_stock: Label
var supplies := {}
var reading := ProbePlan.new()

static func calculate(s) -> Dictionary:
	var stock := {}
	for it in PARTS + ["batteri", "laddat", "kraftmodul"]:
		stock[it] = ProbePlan.available(s, it)
	var remaining: int = maxi(0, s.payload_goal("kraftmodul") - s.received("kraftmodul"))
	var make := maxi(0, remaining - stock.kraftmodul)
	var parts := Grid.module_inputs(make, stock.laddat + stock.batteri)
	var batch := mini(make, int(stock.laddat))
	for item in ["aluminium", "kretskort"]:
		batch = mini(batch, int(stock[item]) / int(B.RECIPES.kraftmodul.inputs[item]))
	return {"remaining":remaining, "make":make, "parts":parts, "stock":stock, "batch":batch}

static func _step(ui, row: Control, item: String, units: int) -> void:
	var charging := item == "laddat"
	var tool := {"kind":"vatska","vt":"laddare"} if charging else {"kind":"machine","mtype":"montering"}
	var machine: Dictionary = CELL if charging else B.MACHINES.montering
	var key := "vatska_laddare" if charging else "machine_montering"
	var card: Control = ui._surface(Color("172d42"), 7, 6)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	var v: VBoxContainer = ui._column(3)
	card.add_child(v)
	var caption: String = ("2 × " if charging else "") + B.t(machine.name)
	var button := BuildCatalog.part_button(ui, tool, caption, key)
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(button)
	var product: Button = ui._item_button(item)
	product.name = "Product_" + item
	product.add_theme_font_size_override("font_size", 14)
	v.add_child(product)
	var kw: int = CELL.kw if charging else B.POWER_MACHINE_KW
	var seconds: int = CELL.seconds if charging else B.RECIPES[item].seconds
	v.add_child(ui._grey("%d kW  ·  max %d/min" % [units * kw, units * 60 / seconds]))

func build(ui, parent: Control) -> void:
	var s = ui.main.s
	var panel: Control = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	panel.name = "ChargePlan"
	parent.add_child(panel)
	var col: VBoxContainer = ui._column(7)
	panel.add_child(col)
	col.add_child(ui._h(B.t("Power module line · %d kW · dock target %d/min") % [POWER, TARGET]))
	if not s.has_unlock("batteri"):
		col.add_child(ui._p(B.t("Research Battery logistics to build chargers. Look for lithium south of the garage or farther southwest.")))
		col.add_child(ui._top(B.t("Battery logistics"), "forskning", ui._focus_research.bind("batteri")))
		return
	var row := HBoxContainer.new()
	col.add_child(row)
	_step(ui, row, "batteri", 1)
	row.add_child(ui._h("→"))
	_step(ui, row, "laddat", 2)
	row.add_child(ui._h("→"))
	_step(ui, row, "kraftmodul", 1)
	col.add_child(ui._p(B.t("Split the empty batteries between two chargers. Merge their belts before assembly. Each module keeps its battery.")))
	var actions := HFlowContainer.new()
	col.add_child(actions)
	BuildCatalog.add_example(ui, actions, "kraftmodul")
	if s.expedition_open() and not s.loaded():
		actions.add_child(ui._top(B.t("Expedition"), "expedition", ui.show_expedition.bind(true)))
	status = ui._small("")
	status.add_theme_color_override("font_color", Color("9de3c0"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	materials = ui._column(4)
	col.add_child(materials)
	materials.add_child(ui._group_label(B.t("Parts for the remaining modules · available / needed")))
	var parts := HFlowContainer.new()
	materials.add_child(parts)
	supplies.clear()
	for it in PARTS:
		var b: Button = ui._item_button(it)
		b.name = "Supply_" + it
		b.flat = false
		b.custom_minimum_size = Vector2(124, 54)
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = B.t("Backpack and storage above the protected minimum. Parts already fed to a line are excluded.")
		parts.add_child(b)
		supplies[it] = b
	use_stock = ui._grey("")
	use_stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	materials.add_child(use_stock)
	hint = ui._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	refresh(s)

func refresh(s) -> void:
	reading.sample(s)
	var data := calculate(s)
	var stock: Dictionary = data.stock
	status.text = B.t("On hand · %d empty · %d charged · %d modules") % [stock.batteri, stock.laddat, stock.kraftmodul]
	if s.expedition_open():
		status.text += B.t(" · Lander %d/%d") % [s.received("kraftmodul"), s.payload_goal("kraftmodul")]
	var running: bool = Report.running_lines(s).has("kraftmodul")
	materials.visible = data.make > 0 and not running and not s.loaded()
	if materials.visible:
		var count := mini(data.make, stock.laddat + stock.batteri)
		use_stock.visible = count > 0
		if count > 0:
			use_stock.text = B.t("The estimate uses %d batteries you already have. Charge any empties and feed these batteries to a separate assembler. The example makes its own batteries.") % count
		for it in PARTS:
			var b: Button = supplies[it]
			var have: int = stock[it]
			var need: int = data.parts[it]
			b.visible = need > 0
			b.text = "%s\n%d / %d" % [B.item_name(it), have, need]
			var color := Color("9de3c0") if have >= need else Color("ffc272")
			if b.get_theme_color("font_color") != color:
				b.add_theme_color_override("font_color", color)
	if data.remaining == 0 or s.loaded():
		hint.text = B.t("The lander has all its power modules.")
	elif stock.kraftmodul > 0:
		hint.text = B.t("Send finished modules on a separate belt. Loading can start with one of each cargo item.")
	elif running or s.arrival_rate("kraftmodul") > 0:
		hint.text = B.t("Modules produced · %s/min. Received at the dock in the last minute · %d.") % [reading._shown_rate("kraftmodul"), s.arrival_rate("kraftmodul")]
	elif data.batch > 0:
		hint.text = B.t("Ready for assembly · %d × Power module. Start a small batch while the other batteries charge.") % data.batch
	elif stock.batteri > 0:
		hint.text = B.t("Feed the empty batteries directly to the chargers. Keep charged batteries for assembly instead of sending them to a battery bank.")
	else:
		hint.text = B.t("The estimate excludes parts already on belts or in machines. Building the line costs extra.")

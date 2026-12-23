extends RefCounted
## Produktionsmål för sondordern. Planen läser bara spelarens fabrik.
## Utfallet mäts vid containrarnas portar, precis som i Produktionsöversikten.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")
const ORDER := B.ORDERS[5]
const PARTS := B.RECIPES.sondmodul.inputs
const GOOD := Color("71e3bf")
const LOW := Color("ffc171")

var _sample := -1
var _source := 0
var _rates := {}
var cells := {}
var heading: Label
var edit: Button
var hint: Label
var research := false

static func next_project(s) -> String:
	if s.has_unlock("recipe:sondmodul"):
		return ""
	for id in ["ugn", "sensor", "servo", "sond"]:
		if not s.research_is_done(id):
			return id
	return ""

## Bara hela uppsättningar som spelaren kan flytta. Verkstaden och redan
## inmatade delar är inte en extra sats att hämta.
static func available(s, it: String) -> int:
	return s.research_stock(it) - int(s.workshop.get(it, 0))

static func first_minute(s) -> int:
	var total := target(ORDER.item)
	for it in PARTS:
		var count := available(s, it) / int(PARTS[it])
		total = mini(total, count)
	return total

static func preparing(s) -> bool:
	var order = s.current_order()
	return order != null and order.item == ORDER.item and next_project(s) == "sond" and s.recipe_known("sensor") and s.recipe_known("servo")

static func _assembling(s) -> bool:
	for e in s.containers():
		if e.flow.status != "work":
			continue
		var v = s.get_version(e.module_id, e.version)
		if v != null and v.card.outputs.any(func(p): return p.item == ORDER.item and p.rate > 0):
			return true
	return false

static func _starting(s) -> bool:
	return not s.production.has_unit(ORDER.item) and s.flow_rate(ORDER.item) == 0 and available(s, ORDER.item) == 0

func guide(s) -> String:
	var id := next_project(s)
	if id != "" and s.research_state(id) == "open":
		var cost: Dictionary = s.research_cost(id)
		if cost.keys().all(func(it): return s.research_stock(it) >= cost[it]):
			return B.t("You have everything for %s. Open Research to start the project.") % B.t(B.research_def(id).name)
	match id:
		"ugn": return B.t("Research the Furnace to unlock boards and frames.")
		"sensor": return B.t("Use the boards from your order to research Sensor. Feed a board and a wafer into an assembler.")
		"servo": return B.t("Keep making sensors. Research Servo and combine a motor with a circuit board.")
		"sond":
			var cost: Dictionary = s.research_cost(id)
			return B.t("Run two assemblers in parallel. Bring the first %d servos and %d sensors to the workshop for research.") % [cost.servo, cost.sensor]
	if s.flow_hold > 0:
		return B.t("Keep this rate. Save %d probe modules for Final assembly.") % s.research_cost("slutmontering").sondmodul
	sample(s)
	var goal := target(ORDER.item)
	var delivered: int = s.flow_rate(ORDER.item)
	var working := _assembling(s)
	if _sample >= 60 and rate(ORDER.item) >= goal:
		if delivered > 0 and working:
			return B.t("Dock · %d/%d in the last minute. Keep the line supplied while the dock builds up speed.") % [delivered, goal]
		if working:
			for d in s.depots_with(ORDER.item):
				if Grid.stock_free(d, ORDER.item) >= goal:
					return B.t("One storage holds a minute of modules. Connect it to the dock at %d/min and keep making more.") % goal
		return B.t("The factory makes enough modules. Check the belt to the dock or set storage output to 6/min.")
	# Jämför andel av målet. Räkna inte ett lager som redan räcker en minut som ett stopp.
	if _sample >= 60 and rate(ORDER.item) > 0 and delivered > 0:
		var low := ""
		var share := 1.0
		for it in ["servo", "ram", "sensor"]:
			var ratio := rate(it) / target(it)
			if ratio < share and available(s, it) < target(it):
				share = ratio
				low = it
		match low:
			"ram": return B.t("Check the frame supply. Feed 12 plates per minute into a frame assembler.")
			"sensor": return B.t("Check the sensors. The line needs 6 boards and 6 extra wafers per minute.")
			"servo":
				if rate(low) >= 60.0 / B.RECIPES.servo.seconds and servo_module(s) != "":
					return B.t("One servo line makes 10/min. You need 12. Switch its assembler to Servo pair and seal again.")
				return B.t("Check the servo supply. Each module needs 2 servos. Supply 12 motors per minute.")
	if working:
		return B.t("Assembly is running. Keep feeding parts for the next minute. At a steady %d/min you can deliver while you build.") % goal
	if _starting(s):
		var ready := first_minute(s)
		if ready > 0:
			return B.t("Parts ready for %d out of %d modules. Start assembling now and replenish the parts as you go.") % [ready, goal]
	elif delivered == 0 and available(s, ORDER.item) > 0:
		return B.t("For batch production, collect %d modules in one storage. Set its output to %d/min and connect it to the dock.") % [goal * (ORDER.minutes + 1) + 1, goal]
	return B.t("Make frames, servos and sensors in parallel. Start assembly with 1 frame, 2 servos and 1 sensor.")

static func target(it: String) -> int:
	return int(ORDER.amount) * int(PARTS.get(it, 1))

func sample(s) -> void:
	var p = s.production
	if p.get_instance_id() != _source or _sample != p.seconds:
		_source = p.get_instance_id()
		_sample = p.seconds
		_rates = p.rates(60)

func rate(it: String) -> float:
	return _rates.get(it, Vector3.ZERO).x

func _shown_rate(it: String, compact := false) -> String:
	var n := rate(it)
	var value := "–"
	if _sample > 0:
		# Avrunda aldrig en takt under målet upp till en grön siffra.
		var shown := floori(n * 10 + 0.0001)
		value = str(shown / 10) if shown % 10 == 0 else "%.1f" % (shown / 10.0)
		if compact and shown >= 1000:
			value = "99+"
		if B.lang == "sv":
			value = value.replace(".", ",")
	return value

func reading(it: String, compact := false) -> String:
	return "%s/%d" % [_shown_rate(it, compact), target(it)]

func tint(it: String) -> Color:
	return GOOD if rate(it) >= target(it) else LOW

## Redigera bara ett entydigt original. För flera olika ritningar väljer spelaren i biblioteket.
static func servo_module(s) -> String:
	var mid := ""
	for m in s.library:
		var v: Dictionary = m.versions[-1]
		if not v.card.outputs.any(func(p): return p.item == "servo"):
			continue
		if v.entities.any(func(e): return e.kind == "machine" and e.get("recipe") == "servo"):
			if mid != "":
				return ""
			mid = m.id
	return mid

static func bench_servo(s) -> int:
	if s.bench.editing == null or not s.has_unlock("recipe:servo_par"):
		return -1
	var id := -1
	for e in s.bench.grid.entities:
		if e.kind == "machine":
			if id >= 0 or e.get("recipe") != "servo":
				return -1
			id = e.id
	return id

func build(hud, parent: Control, for_research := false) -> void:
	research = for_research
	var panel: PanelContainer = hud._surface(Color("0e1e2e"), 12, 10, hud.EDGE)
	parent.add_child(panel)
	var col: VBoxContainer = hud._column(6)
	panel.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	heading = hud._group_label("")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	header.add_child(hud._grey(B.t("Select a line below")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	cells.clear()
	var items: Array = ["servo", "sensor"] if research else PARTS.keys() + [ORDER.item]
	for it in items:
		var tile: Button = hud._button("", hud.production_panel.open_base.bind(it), B.t("Steady production") + " · " + B.item_name(it))
		tile.tooltip_text += "\n" + (B.t("Total in the factory, including the workshop. Open Research to see what still needs delivery.") if research else B.t("Backpack and storage above the protected minimum. Parts already fed to a line are excluded."))
		tile.name = "Probe_" + it
		tile.custom_minimum_size.y = 96
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
		var stack: VBoxContainer = hud._column(2)
		tile.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := HBoxContainer.new()
		title.alignment = BoxContainer.ALIGNMENT_CENTER
		title.add_child(Models.icons._icon_rect(it, 24))
		title.add_child(hud._small(B.item_name(it)))
		stack.add_child(title)
		var amount: Label = hud._h("")
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(amount)
		var stock: Label = hud._grey("")
		stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(stock)
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 4
		meter.add_theme_stylebox_override("background", hud._flat(Color("101d2c"), Color.TRANSPARENT, 0, 0))
		var fill: StyleBoxFlat = hud._flat(GOOD, Color.TRANSPARENT, 0, 0)
		meter.add_theme_stylebox_override("fill", fill)
		stack.add_child(meter)
		for control in [stack, title, amount, stock, meter] + title.get_children():
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cells[it] = {"button":tile, "amount":amount, "stock":stock, "meter":meter, "fill":fill}
	hint = hud._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	if research:
		col.add_child(hud._top(B.t("Research") + " · " + B.item_name(ORDER.item), "forskning", hud._focus_research.bind("sond")))
		refresh(hud.main.s)
		return
	edit = hud._button(B.t("Open servo line on drawing board"), func():
		var s = hud.main.s
		var mid := servo_module(s)
		if mid != "" and not s.bench_has_content():
			hud.close_window()
			hud.open_module(mid))
	edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit.icon = hud.ui_icon("bibliotek")
	col.add_child(edit)
	refresh(hud.main.s)

func refresh(s) -> void:
	sample(s)
	var o = s.current_order()
	var current: bool = o != null and o.item == ORDER.item
	var first := not research and current and _starting(s) and not _assembling(s)
	if research:
		heading.text = B.t("Workshop · parts for research").to_upper()
	elif first:
		heading.text = B.t("First minute · available / needed").to_upper()
	elif _sample == 0:
		heading.text = B.t("Target per minute · waiting for readings").to_upper()
	else:
		heading.text = (B.t("Made / target per min  ·  Last %d s") % mini(_sample, 60)).to_upper()
	var cost: Dictionary = s.research_cost("sond")
	for it in cells:
		var cell: Dictionary = cells[it]
		var have: int = s.research_stock(it, "sond") if research else available(s, it)
		var goal: int = cost[it] if research else target(it)
		var value: float = rate(it)
		var measured := _sample > 0
		if research or first:
			value = have
			cell.amount.text = "%d/%d" % [mini(have, goal), goal]
			cell.stock.text = B.t("Made · %s/min") % _shown_rate(it) if measured else B.t("On hand %d") % have
		else:
			cell.amount.text = reading(it) if measured else "%d/min" % goal
			cell.stock.text = B.t("On hand %d") % have
		cell.amount.modulate = (GOOD if value >= goal else LOW) if research or first or measured else Color.WHITE
		cell.meter.max_value = goal
		cell.meter.value = value
		cell.fill.bg_color = cell.amount.modulate
	if research:
		if s.research_active == "sond":
			hint.text = B.t("All parts delivered") if s.workshop_gaps().is_empty() else B.t("Still needed at the workshop · %s") % B.cost_label(s.workshop_gaps())
		elif s.research_state("sond") == "queued":
			hint.text = B.t("%s is already queued. Check its materials before it starts.") % B.item_name(ORDER.item)
		else:
			hint.text = guide(s)
		return
	var can_upgrade := servo_module(s) != ""
	edit.visible = can_upgrade and not s.bench_has_content()
	if current:
		hint.text = guide(s)
	else:
		hint.text = B.t("Servo pair makes 20/min instead of 10. Two motors share one board. Switch the assembler recipe and seal the line again.") if can_upgrade else B.t("With Servo pair, supply 12 motors, 12 boards, 6 extra wafers and 12 plates per minute for the three lines.")

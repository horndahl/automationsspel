extends RefCounted
## Produktionsmål för sondordern. Planen läser bara spelarens fabrik.
## Utfallet mäts vid containrarnas portar, precis som i Produktionsöversikten.
const B = preload("res://scripts/sim/balance.gd")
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

static func next_project(s) -> String:
	if s.has_unlock("recipe:sondmodul"):
		return ""
	for id in ["ugn", "sensor", "servo", "sond"]:
		if not s.research_is_done(id):
			return id
	return ""

func guide(s) -> String:
	var id := next_project(s)
	if id != "" and s.research_state(id) == "open":
		var r = B.research_def(id)
		if r.cost.keys().all(func(it): return s.research_stock(it) >= r.cost[it]):
			return B.t("You have everything for %s. Open the project below to start research.") % B.t(r.name)
	match id:
		"ugn": return B.t("Research the Furnace to unlock boards and frames.")
		"sensor": return B.t("Use the boards from your order to research Sensor. Feed a board and a wafer into an assembler.")
		"servo": return B.t("Keep making sensors. Research Servo and combine a motor with a circuit board.")
		"sond": return B.t("Deliver 10 servos and 10 sensors to the workshop for research. This also unlocks Servo pair.")
	if s.flow_hold > 0:
		return B.t("Keep this rate. Save %d probe modules for Final assembly.") % s.research_cost("slutmontering").sondmodul
	sample(s)
	if _sample >= 60 and rate(ORDER.item) >= target(ORDER.item):
		return B.t("The factory makes enough modules. Check the belt to the dock or set storage output to 6/min.")
	# Jämför andel av målet. Räkna inte ett lager som redan räcker en minut som ett stopp.
	if _sample >= 60 and rate(ORDER.item) > 0 and s.flow_rate(ORDER.item) > 0:
		var low := ""
		var share := 1.0
		for it in ["servo", "ram", "sensor"]:
			var ratio := rate(it) / target(it)
			if ratio < share and s.research_stock(it) < target(it):
				share = ratio
				low = it
		match low:
			"ram": return B.t("Check the frame supply. Feed 12 plates per minute into a frame assembler.")
			"sensor": return B.t("Check the sensors. The line needs 6 boards and 6 extra wafers per minute.")
			"servo":
				if rate(low) >= 60.0 / B.RECIPES.servo.seconds and servo_module(s) != "":
					return B.t("One servo line makes 10/min. You need 12. Switch its assembler to Servo pair and seal again.")
				return B.t("Check the servo supply. Each module needs 2 servos. Supply 12 motors per minute.")
	return B.t("Assemble 1 frame, 2 servos and 1 sensor. Feed the dock directly or put 25 modules in storage set to 6/min.")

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

func reading(it: String, compact := false) -> String:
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
	return "%s/%d" % [value, target(it)]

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

func build(hud, parent: Control) -> void:
	var panel: PanelContainer = hud._surface(Color("0e1e2e"), 12, 10, hud.EDGE)
	parent.add_child(panel)
	var col: VBoxContainer = hud._column(6)
	panel.add_child(col)
	heading = hud._group_label("")
	col.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	cells.clear()
	for it in PARTS.keys() + [ORDER.item]:
		var tile: PanelContainer = hud._surface(Color("1d3144"), 7, 6)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
		var stack: VBoxContainer = hud._column(3)
		tile.add_child(stack)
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
		cells[it] = {"amount": amount, "stock": stock}
	hint = hud._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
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
	heading.text = (B.t("Made / target per min  ·  Last %d s") % mini(_sample, 60)).to_upper()
	for it in cells:
		var cell: Dictionary = cells[it]
		cell.amount.text = reading(it)
		cell.amount.modulate = tint(it) if _sample > 0 else Color.WHITE
		cell.stock.text = B.t("On hand %d") % s.research_stock(it)
		cell.stock.tooltip_text = B.t("Backpack and all storage")
	var can_upgrade := servo_module(s) != ""
	edit.visible = can_upgrade and not s.bench_has_content()
	hint.text = B.t("Servo pair makes 20/min instead of 10. Two motors share one board. Switch the assembler recipe and seal the line again.") if can_upgrade else B.t("With Servo pair, supply 12 motors, 12 boards, 6 extra wafers and 12 plates per minute for the three lines.")

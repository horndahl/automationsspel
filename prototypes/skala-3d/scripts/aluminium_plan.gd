extends RefCounted
## Från gruvan till Bergslaget. Kajens minutmätning börjar om efter
## mängdordern. En full leverans ryms i ett lass även med uppstarten.
const B = preload("res://scripts/sim/balance.gd")
const AssemblyPlan = preload("res://scripts/assembly_plan.gd")
const BuildCatalog = preload("res://scripts/build_catalog.gd")
const Freight = preload("res://scripts/sim/freight.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const Report = preload("res://scripts/production_report.gd")
const PLANT := B.FLUID_PARTS.raffinaderi
const OUTPUT := 60 / PLANT.seconds
const ORE := OUTPUT * PLANT.solid.bauxit
const WATER := OUTPUT * PLANT.ins.vatten
const FLOW := B.SIDE_ORDERS[-1]
const BUFFER := FLOW.amount * (FLOW.minutes + 1)
const EARLY := 2 * FLOW.amount + 2

var panel: Control
var capacity: Label
var heading: Label
var stores: Button
var road: Button
var dock: Button
var progress: ProgressBar
var hint: Label
var delivery: Label
var speed: Button
var reading := ProbePlan.new()
var _buffer_id := -1
var _order_id := -1

static func drills(s) -> int:
	return ceili(float(ORE) / s.fx("drill_rate", B.DRILL_RATE))

static func power(s) -> int:
	return drills(s) * B.POWER_DRILL_KW + B.FLUID_PARTS.pump.kw + PLANT.kw

static func batch(remaining: int) -> String:
	return B.t("One trip · %d aluminium. To leave early, take %d and get %d more to the dock within the first two minutes of the timed order.") % [remaining + BUFFER, remaining + EARLY, BUFFER - EARLY]

## Frakten här avser bara linjefordon. Visa ankomst enbart när nästa
## stopp faktiskt lossar aluminium vid ett lager med direkt kajband.
static func shipment(s) -> Dictionary:
	var data := {"cargo":0, "arrival":-1, "next":0}
	for c in s.carriers:
		var n: int = c.carry.get("aluminium", 0)
		if n <= 0:
			continue
		data.cargo += n
		if c.has("detour") or c.state in Freight.WAIT:
			continue
		var leg := Freight.arrival(s, c)
		if leg.is_empty() or leg.st.k != "unload" or not Freight.accepts(leg.st, "aluminium"):
			continue
		var cell: Vector2i = leg.st.c
		var target = s.world.at(cell.x, cell.y)
		if target == null or target.get("role") != "depot" or not AssemblyPlan.feeds_dock(s, target):
			continue
		var seconds := ceili(float(leg.ticks) / B.TPS)
		if data.arrival < 0 or seconds < data.arrival:
			data.arrival = seconds
			data.next = n
	return data

static func guide(s, order, at_dock: int, arrival: int) -> String:
	if order == null:
		return B.t("Bergslaget is done. Use the %d aluminium reward for battery research and chargers. Keep the line running for power modules.") % FLOW.reward.aluminium
	if order.item != "aluminium":
		return B.t("Bergslaget still needs %s. Save the aluminium in separate storage until its turn.") % B.item_name(order.item).to_lower()
	if order.kind == "count":
		var left: int = order.amount - s.side_count
		if at_dock == 0:
			return batch(left)
		if at_dock < left + EARLY:
			return B.t("%d more for the first order. Keep the deliveries coming. Allow another %d aluminium to reach and hold the rate.") % [left, BUFFER]
		return B.t("Send %d more at full speed. The dock will then limit intake to %d/min. Allow another %d for the timed order, including the first minute.") % [left, FLOW.amount, BUFFER]
	var due: Dictionary = s.flow_forecast(order, s.side_hold)
	if due.rate < order.amount:
		return B.t("The first delivery is separate. Reach %d in the last 60 s to start the timer. Keep the belt connected.") % order.amount
	if due.units == 0:
		return B.t("Enough delivered to finish.")
	if arrival >= due.seconds and at_dock < due.units:
		return B.t("The next truck may be late. Check the belt or top up dock storage. The dock needs %d aluminium within %d s.") % [due.units, due.seconds]
	return B.t("Due at dock in %d s") % due.seconds + " · " + B.item_name("aluminium") + " × %d. " % due.units + B.t("The last 60 s count. A dip below %d/min resets the timer.") % order.amount

func _open_line(ui) -> void:
	var s = ui.main.s
	if not s.has_unlock("barare"):
		ui._focus_research("barare")
		return
	var c = Freight.carrier_for(s, "aluminium")
	if c != null:
		ui.show_lines(c.line, c.id)
	else:
		ui.show_lines()

func _open_stores(ui) -> void:
	ui.map_vehicle = 0
	ui.map_panel.hub_id = 0
	ui.map_focus = null
	ui.map_zoom = false
	ui.map_item = "aluminium"
	ui.show_map(true)

func _open_dock(ui) -> void:
	var depot = AssemblyPlan.dock_buffer(ui.main.s, "aluminium")
	if depot != null:
		ui.expedition_panel.show_stop(depot)
	else:
		_open_stores(ui)

## Justera bara ett entydigt utlager. Kontrollera igen
## vid klick om ett fordon, en rivning eller ett orderbyte hunnit före.
func _can_speed_up(depot, order) -> bool:
	if depot == null or order == null or order.item != "aluminium":
		return false
	var rate: int = depot.get("per_min", 0)
	return rate > 0 and (order.kind == "count" or rate < order.amount)

func _full_speed(ui) -> void:
	var s = ui.main.s
	var depot = AssemblyPlan.dedicated_buffer(AssemblyPlan.dock_buffers(s, "aluminium"), "aluminium")
	var order = s.current_side_order()
	if _can_speed_up(depot, order) and depot.id == _buffer_id and order.id == _order_id:
		ui.main.act("lager_rate", [depot.x, depot.y, 0])
	refresh(ui)

func _machine(ui, row: Control, tool: Dictionary, key: String, caption: String) -> void:
	var b := BuildCatalog.part_button(ui, tool, caption, key)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 54
	row.add_child(b)

func _metric(ui, row: Control, icon: String, cb: Callable, tip: String) -> Button:
	var b: Button = ui._top("", icon, cb, tip)
	b.custom_minimum_size.y = 42
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	return b

func _label(ui, col: Control) -> Label:
	var l: Label = ui._small("")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	return l

func build(ui, parent: Control) -> void:
	var s = ui.main.s
	panel = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	panel.name = "AluminiumPlan"
	parent.add_child(panel)
	var col: VBoxContainer = ui._column(7)
	panel.add_child(col)
	capacity = _label(ui, col)
	capacity.add_theme_color_override("font_color", Color("9de3c0"))
	var row := HBoxContainer.new()
	col.add_child(row)
	var drill := B.t("Drill III") if s.research_is_done("borr2") else (B.t("Drill II") if s.research_is_done("borr1") else B.t("Drill"))
	_machine(ui, row, {"kind":"drill"}, "drill", "%d × %s\n%s" % [drills(s), drill, B.t("Belt")])
	_machine(ui, row, {"kind":"vatska","vt":"pump"}, "vatska_pump", B.t("Water pump") + "\n" + B.t("Pipe"))
	_machine(ui, row, {"kind":"vatska","vt":"raffinaderi"}, "vatska_raffinaderi", B.t("Refinery") + "\n%d kW" % PLANT.kw)
	col.add_child(ui._p(B.t("Refinery") + "  ·  %d × %d    " % [PLANT.w, PLANT.h] + ui.cost_bb(PLANT.cost)))
	var actions := HFlowContainer.new()
	col.add_child(actions)
	actions.add_child(ui._refinery_action())
	actions.add_child(ui._top(B.item_name("bauxit"), "karta", ui.show_ore.bind("bauxit")))
	if ui.liquid_book.pages.has("vatten"):
		actions.add_child(ui._item_button("vatten"))
	BuildCatalog.add_example(ui, actions, "raffinaderi")
	col.add_child(HSeparator.new())
	heading = _label(ui, col)
	heading.add_theme_font_size_override("font_size", 17)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 6
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background", ui._flat(Color("263c50"), Color.TRANSPARENT, 0, 0))
	progress.add_theme_stylebox_override("fill", ui._flat(Color("9cc98b"), Color.TRANSPARENT, 0, 0))
	col.add_child(progress)
	var metrics := HBoxContainer.new()
	col.add_child(metrics)
	stores = _metric(ui, metrics, "karta", _open_stores.bind(ui), B.t("Show on the map which storages have %s") % B.item_name("aluminium").to_lower())
	road = _metric(ui, metrics, "bil", _open_line.bind(ui), B.t("Cargo on scheduled vehicles. Open lines.") if s.has_unlock("barare") else B.t("Research the carrier to automate the route."))
	dock = _metric(ui, metrics, "lager", _open_dock.bind(ui), B.t("Storage with a direct belt of up to 32 tiles to the dock. Open storage or map."))
	delivery = _label(ui, col)
	delivery.add_theme_color_override("font_color", Color("ffbf70"))
	hint = _label(ui, col)
	speed = ui._top(B.t("Dock belt · full speed"), "hoger", _full_speed.bind(ui), B.t("Change this storage output. The dock will limit intake during the timed order."))
	speed.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(speed)
	refresh(ui)

func refresh(ui) -> void:
	var s = ui.main.s
	reading.sample(s)
	capacity.text = B.t("Mine with lake pump · %d kW · %d bauxite + %d L of water → %d aluminium/min") % [power(s), ORE, WATER, OUTPUT]
	var buffers := AssemblyPlan.dock_buffers(s, "aluminium")
	var at_dock := 0
	for e in buffers:
		at_dock += int(e.get("inv", {}).get("aluminium", 0))
	var total := 0
	for e in s.depots_with("aluminium"):
		total += int(e.inv.aluminium)
	var cargo := shipment(s)
	stores.text = B.t("Other storage · %d") % (total - at_dock)
	road.text = B.t("On lines · %d") % cargo.cargo
	dock.text = B.t("Dock storage · %d") % at_dock
	var order = s.current_side_order()
	var active: bool = order != null and order.item == "aluminium"
	heading.text = B.t("Bergslaget")
	progress.visible = active
	if active and order.kind == "count":
		heading.text += B.t(" · %d/%d delivered · then %d/min for %d min") % [s.side_count, order.amount, FLOW.amount, FLOW.minutes]
		progress.max_value = order.amount
		progress.value = s.side_count
	elif active:
		var ticks: int = order.minutes * B.TICKS_PER_MIN
		heading.text += B.t(" · %d/%d per min · %s left") % [s.flow_rate("aluminium"), order.amount, Report.duration(ceili(float(ticks - s.side_hold) / B.TPS))]
		progress.max_value = ticks
		progress.value = s.side_hold
	elif order == null:
		heading.text += "  ·  " + B.t("All orders complete")
	hint.text = guide(s, order, at_dock, cargo.arrival)
	var news := PackedStringArray()
	if s.production.seconds > 0:
		news.append(B.t("Production · %s/min") % reading._shown_rate("aluminium"))
	if cargo.arrival >= 0:
		news.append(B.t("Next delivery to dock storage · %d aluminium in about %d s") % [cargo.next, cargo.arrival])
	elif active and at_dock == 0 and cargo.cargo == 0 and total > 0 and Freight.carrier_for(s, "aluminium") == null:
		news.append(B.t("Record a route from the mine to a storage belted to the dock.") if s.has_unlock("barare") else B.t("Research the carrier to automate the route."))
	var single = AssemblyPlan.dedicated_buffer(buffers, "aluminium")
	_buffer_id = single.id if single != null else -1
	_order_id = order.id if active else -1
	speed.visible = _can_speed_up(single, order)
	if speed.visible:
		news.append(B.t("Dock belt · %d/min") % single.per_min)
	delivery.visible = not news.is_empty()
	delivery.text = "  ·  ".join(news)

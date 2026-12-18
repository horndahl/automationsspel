extends RefCounted
## Jämför ritningens provkörning med fabriken och kundens rullande minut.
## Den här avläsningen påverkar varken simuleringen eller beställningen.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const ORDER = B.ORDERS[3]
# Första minuten fyller mätfönstret. Tre extra motorer ger en liten marginal.
const BUFFER = ORDER.amount * (ORDER.minutes + 1) + 3

var heading: RichTextLabel
var status: RichTextLabel
var copies: RichTextLabel
var storage: RichTextLabel
var _stamp := []
var _data := {}

static func _rate(version: Dictionary) -> float:
	var rate := 0.0
	for output in version.card.outputs:
		if output.item == "motor":
			rate += output.rate
	return rate

func sample(s) -> Dictionary:
	var stamp := [s.get_instance_id(), s.tick_n / B.TPS, s.world.rev, s.library.size()]
	if stamp == _stamp:
		return _data
	_stamp = stamp
	var plan := ""
	var best := 0.0
	for m in s.library:
		var rate := _rate(m.versions[-1])
		if rate > best:
			best = rate
			plan = B.tname(m.name)
	var capacity := 0.0
	var problem := ""
	var material := ""
	for e in s.containers():
		var rate := _rate(s.get_version(e.module_id, e.version))
		if rate <= 0.0:
			continue
		capacity += rate
		if e.flow.status == "noel":
			problem = "noel"
		elif problem == "" and e.flow.status in ["starve", "block"]:
			problem = e.flow.status
			material = e.flow.reason
	var stock := 0
	for e in s.depots():
		stock = maxi(stock, Grid.stock_free(e, "motor"))
	var actual: Vector3 = s.production.rates(60).get("motor", Vector3.ZERO)
	_data = {"name": plan, "rate": best, "copies": ceili(ORDER.amount / best) if best > 0 else 0,
		"capacity": capacity, "made": actual.x, "delivered": int(s.flow_rate("motor")),
		"stock": stock, "problem": problem, "material": material}
	return _data

static func pace(rate: float) -> String:
	# Undvik att visa 45/min innan linjen faktiskt når målet.
	var n := floori(rate * 10 + 0.0001)
	var value := str(n / 10) if n % 10 == 0 else "%.1f" % (n / 10.0)
	return value.replace(".", ",") if B.lang == "sv" else value

static func advice(d: Dictionary) -> String:
	if d.delivered >= ORDER.amount:
		return B.t("On target. Keep the dock supplied until the timer finishes.")
	if d.stock >= BUFFER:
		return B.t("Buffer ready. Set the belt output to %d/min and connect it to the dock.") % ORDER.amount
	if d.problem == "noel":
		return B.t("Power · Check the poles and power supply at the motor line.")
	if d.problem == "block":
		return B.t("Output blocked · Check the green port and the next belt or storage.")
	if d.problem == "starve" and d.material in B.ITEMS:
		return B.t("Input · A motor line is waiting for %s. Check the drill and the input belt.") % B.item_name(d.material).to_lower()
	if d.capacity == 0:
		return B.t("Place a motor container from the library and connect its inputs.")
	if d.made >= ORDER.amount:
		return B.t("Transport · Production is fast enough. Check the route to the dock and any storage limits.")
	return B.t("Build more copies or collect a batch before you connect the dock.")

func build(ui, parent: VBoxContainer) -> void:
	var panel: PanelContainer = ui._panel(Color("0e1e2e"))
	panel.name = "MotorPlan"
	var col: VBoxContainer = ui._column(6)
	heading = ui._rich(0)
	status = ui._rich(0)
	col.add_child(heading)
	col.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	copies = _option(ui, row, B.t("Parallel lines"))
	storage = _option(ui, row, B.t("One storage"))
	col.add_child(row)
	panel.add_child(col)
	parent.add_child(panel)
	refresh(ui.main.s)

static func _option(ui, row: HBoxContainer, title: String) -> RichTextLabel:
	var box: PanelContainer = ui._panel(Color("193044"))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: VBoxContainer = ui._column(4)
	col.add_child(ui._h(title))
	var body: RichTextLabel = ui._rich(0)
	col.add_child(body)
	box.add_child(col)
	row.add_child(box)
	return body

func refresh(s) -> void:
	var d := sample(s)
	heading.text = "[b]" + B.t("Motor plan") + "[/b]   ·   " + B.t("Built %s/min  ·  Dock %d of %d in 60 s") % [pace(d.made), d.delivered, ORDER.amount]
	status.text = "[color=#ffbf76]" + advice(d) + "[/color]"
	if d.rate > 0:
		copies.text = "[b]%s[/b]  ·  %s/min\n" % [d.name.replace("[", "[lb]"), pace(d.rate)]
		if d.copies == 1:
			copies.text += B.t("One copy is enough. Installed capacity is %s/min.") % pace(d.capacity)
		else:
			copies.text += B.t("%d copies at full speed give %s/min. Installed capacity is %s/min.") % [d.copies, pace(d.rate * d.copies), pace(d.capacity)]
	else:
		copies.text = B.t("Seal a blueprint that sends motors through an output.")
	storage.text = B.t("Largest free stock · %d / %d") % [d.stock, BUFFER] + "\n"
	storage.text += B.t("Collect %d motors without an output belt. Set %d/min, then connect the dock. Allow one minute to fill the counter and two to hold it.") % [BUFFER, ORDER.amount]

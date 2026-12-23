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
var toggle: Button
var details: VBoxContainer
var stats: RichTextLabel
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
	var lines := 0
	var problem := ""
	var material := ""
	for e in s.containers():
		var rate := _rate(s.get_version(e.module_id, e.version))
		if rate <= 0.0:
			continue
		capacity += rate
		lines += 1
		if e.flow.status == "noel":
			problem = "noel"
		elif problem == "" and e.flow.status in ["starve", "block"]:
			problem = e.flow.status
			material = e.flow.reason
	var stock := 0
	var combined := 0
	for e in s.depots():
		var available := Grid.stock_free(e, "motor")
		stock = maxi(stock, available)
		combined += available
	var actual: Vector3 = s.production.rates(60).get("motor", Vector3.ZERO)
	_data = {"name": plan, "rate": best, "copies": ceili(ORDER.amount / best) if best > 0 else 0,
		"capacity": capacity, "made": actual.x, "delivered": int(s.flow_rate("motor")),
		"stock": stock, "combined": combined, "lines":lines, "problem": problem, "material": material}
	return _data

static func pace(rate: float) -> String:
	# Undvik att visa 45/min innan linjen faktiskt når målet.
	var n := floori(rate * 10 + 0.0001)
	var value := str(n / 10) if n % 10 == 0 else "%.1f" % (n / 10.0)
	return value.replace(".", ",") if B.lang == "sv" else value

static func advice(d: Dictionary) -> String:
	if d.delivered >= ORDER.amount:
		return B.t("The dock is on pace. Keep this line running until the timer finishes.")
	if d.stock >= BUFFER:
		return B.t("You have enough in storage. Set the belt output to %d/min and connect it to the dock.") % ORDER.amount
	if d.get("combined", 0) >= BUFFER and d.delivered == 0:
		return B.t("Your storages have %d motors between them. Gather %d in one storage and feed the dock at %d/min.") % [d.combined, BUFFER, ORDER.amount]
	if d.problem == "noel":
		return B.t("A motor line has no power. Check its nearest power pole.")
	if d.problem == "block":
		return B.t("Motors are stuck. Follow the belt from the green output to find the blockage.")
	if d.problem == "starve" and d.material in B.ITEMS:
		return B.t("A motor line needs %s. Follow its input belt back to the source.") % B.item_name(d.material).to_lower()
	if d.delivered > 0 and d.stock > 0:
		return B.t("The countdown starts when the dock receives %d motors in one minute.") % ORDER.amount
	if d.rate <= 0 and d.capacity <= 0:
		return B.t("Try the sample line to see how to get a motor out of the assembler.")
	if d.capacity == 0:
		return B.t("Place a motor container from the library (B) near your drills.")
	if d.stock > 0 and d.made > 0 and d.delivered == 0 and d.capacity < ORDER.amount:
		return B.t("%d/%d motors in storage. A second line can fill it faster. Connect the output to the dock at %d/min when ready.") % [d.stock, BUFFER, ORDER.amount]
	if d.made >= ORDER.amount or (d.made > 0 and d.delivered == 0):
		return B.t("Follow the motors from the green output. Does the belt reach the dock?")
	if d.capacity >= ORDER.amount:
		return B.t("Your lines can reach the target. Check that each one keeps receiving materials.")
	return B.t("Try feeding the same dock from several motor lines. You can try this in the sandbox.")

func build(ui, parent: VBoxContainer) -> void:
	var panel: PanelContainer = ui._panel(Color("0e1e2e"))
	panel.name = "MotorPlan"
	var col: VBoxContainer = ui._column(6)
	var title := HBoxContainer.new()
	title.add_child(ui.IdeaPanel.lamp(ui, ui.IdeaPanel.GOLD))
	heading = ui._rich(0)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.text = "[b]" + B.t("Deliver at least %d motors per minute to the dock for %d minutes.") % [ORDER.amount, ORDER.minutes] + "[/b]"
	title.add_child(heading)
	col.add_child(title)
	status = ui._rich(0)
	col.add_child(status)
	var actions := HBoxContainer.new()
	actions.add_child(ui.motor_test_button())
	toggle = ui._button(B.t("Show examples ▾"), _toggle)
	actions.add_child(toggle)
	col.add_child(actions)
	details = ui._column(6)
	details.hide()
	stats = ui._rich(0)
	details.add_child(stats)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	copies = _option(ui, row, B.t("Several lines"))
	storage = _option(ui, row, B.t("Save up motors first"))
	details.add_child(row)
	col.add_child(details)
	panel.add_child(col)
	parent.add_child(panel)
	refresh(ui.main.s)

func _toggle() -> void:
	details.visible = not details.visible
	toggle.text = B.t("Hide examples ▴") if details.visible else B.t("Show examples ▾")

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
	status.text = "[color=#ffcd90]" + B.t("Tip") + "  ·  [/color]" + advice(d)
	stats.text = B.t("Your factory makes %s/min. The dock received %d in the last minute.") % [pace(d.made), d.delivered]
	if d.rate > 0:
		copies.text = "[b]%s[/b]  ·  %s/min\n" % [d.name.replace("[", "[lb]"), pace(d.rate)]
		if d.copies == 1:
			copies.text += B.t("One fully supplied copy is enough.")
		else:
			copies.text += B.t("With power and materials, %d copies together make %s/min.") % [d.copies, pace(d.rate * d.copies)]
		copies.text += "\n" + B.t("Installed capacity · %s/min") % pace(d.capacity)
	else:
		copies.text = B.t("Seal a blueprint that sends motors through an output.")
	storage.text = B.t("One option is to store %d motors before connecting the belt. Set the output to %d/min. This covers the first minute and the timed delivery.") % [BUFFER, ORDER.amount]
	storage.text += "\n" + B.t("Most available in one storage · %d") % d.stock

extends RefCounted
## Kajen fyller alltid landarens reserver först. Sidokunden har sedan
## två skilda order per vara. En fast leverans räknas aldrig in i takten.
const B = preload("res://scripts/sim/balance.gd")
const Report = preload("res://scripts/production_report.gd")

var panel: Control
var heading: Label
var status: Label
var hint: Label
var item: String

static func reserved(s, it: String) -> int:
	if not s.expedition_open() or s.loaded():
		return 0
	return maxi(0, s.payload_goal(it) - s.received(it))

static func priority(s, it: String) -> String:
	return B.t("First to the lander · %s × %d") % [B.item_name(it), reserved(s, it)]

static func progress(s, order: Dictionary) -> String:
	if order.kind == "count":
		return B.t("Frostviken · %d/%d delivered") % [s.ice_count, order.amount]
	var left: int = order.minutes * B.TICKS_PER_MIN - s.ice_hold
	return B.t("Frostviken · %d/%d per min · %s left") % [s.flow_rate(order.item), order.amount, Report.duration(ceili(float(left) / B.TPS))]

static func buffer(order: Dictionary) -> int:
	# En minut för att nå takten och två extra enheter som marginal.
	return order.amount * (order.minutes + 1) + 2

static func guide(s, order: Dictionary) -> String:
	if reserved(s, order.item) > 0:
		return priority(s, order.item) + ". " + B.t("Then the same belt supplies Frostviken.")
	if order.kind == "count":
		var flow: Dictionary = B.ICE_ORDERS[order.id]
		return B.t("Deliver %d more, then keep %d/min for %d min. The first delivery does not count towards the rate.") % [order.amount - s.ice_count, flow.amount, flow.minutes]
	if s.flow_rate(order.item) < order.amount:
		return B.t("Aim for %d/min. For a single batch, save %d in storage and set the belt to %d/min. Allow one minute to reach the rate.") % [order.amount, buffer(order), order.amount]
	return B.t("Leave the belt connected. The dock takes only what the order needs. If the rate drops, the timer starts over.")

func build(ui, parent: Control, it: String) -> void:
	item = it
	panel = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	panel.name = "FrostPlan"
	parent.add_child(panel)
	var col: VBoxContainer = ui._column(6)
	panel.add_child(col)
	heading = ui._group_label("")
	col.add_child(heading)
	status = ui._small("")
	status.add_theme_color_override("font_color", Color("9de3c0"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	hint = ui._small("")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	refresh(ui.main.s)

func refresh(s) -> void:
	var order = s.current_ice_order()
	panel.visible = order != null and (order.item == item or item == "drivcell")
	if not panel.visible:
		return
	heading.text = (B.t("Loading dock") + "  ·  " + B.item_name(item)).to_upper()
	status.text = progress(s, order) if order.item == item else B.t("Frostviken is still taking ice.")
	if s.expedition_open() and not s.loaded():
		status.text += B.t(" · Lander %d/%d") % [s.received(item), s.payload_goal(item)]
	if order.item == item:
		hint.text = guide(s, order)
		if order.kind == "count":
			var flow: Dictionary = B.ICE_ORDERS[order.id]
			var left: int = reserved(s, item) + order.amount - s.ice_count
			hint.text += "\n" + B.t("Batch plan · %d for current deliveries + %d in reserve for %d/min.") % [left, buffer(flow), flow.amount]
	elif reserved(s, item) > 0:
		hint.text = priority(s, item) + ". " + B.t("Keep the ice belt free. Use a second belt for fuel cells.")
	else:
		hint.text = B.t("Save fuel cells in storage until both ice orders are complete.")

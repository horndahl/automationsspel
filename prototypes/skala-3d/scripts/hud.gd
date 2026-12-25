extends CanvasLayer
## HUD: verktygsrad, ryggsäck, beställning, bänk/ritbord, bibliotek, granskare, meddelanden, hjälp och förhandsvisning.

const B = preload("res://scripts/sim/balance.gd")
const IdeaPanel = preload("res://scripts/idea_panel.gd")
const Ideas = preload("res://scripts/sim/apprentice_ideas.gd")
const Trial = preload("res://scripts/sim/prototype.gd")
const Field = preload("res://scripts/sim/fieldwork.gd")
const FieldPanel = preload("res://scripts/field_panel.gd")
const Grid = preload("res://scripts/sim/grid.gd")

const MotorPlan = preload("res://scripts/motor_plan.gd")
const Exam = preload("res://scripts/sim/engineering.gd")
const EngineeringPanel = preload("res://scripts/engineering_panel.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const OpticsPlan = preload("res://scripts/optics_plan.gd")
const FuelPlan = preload("res://scripts/fuel_plan.gd")
const ChargePlan = preload("res://scripts/charge_plan.gd")
const AluminiumPlan = preload("res://scripts/aluminium_plan.gd")
const FrostPlan = preload("res://scripts/frost_plan.gd")
const AssemblyPlan = preload("res://scripts/assembly_plan.gd")
const Advisor = preload("res://scripts/advisor.gd")
const WorkshopNote = preload("res://scripts/workshop_note.gd")
const ReturnPanel = preload("res://scripts/return_panel.gd")
const Graph = preload("res://scripts/supply_graph.gd")
const RoutingOverlay = preload("res://scripts/routing_overlay.gd")
var routing: RoutingOverlay
var compact := false
var flow_id := -1
var flow_focus = null
var _flow_zoom := 1.0
var _flow_text: RichTextLabel
var _flow_notice: RichTextLabel
var _flow_meter: ProgressBar
var _short_layout := false
var _compact_stop: Button

func streamlined() -> bool:
	return main.view == "floor" and (compact or flow_id >= 0)

func toggle_compact() -> void:
	if main.view != "floor":
		return
	if flow_id >= 0:
		end_flow()
		return
	else:
		compact = not compact
	_refresh_layout()

func _refresh_layout() -> void:
	var short := streamlined()
	pack_label.get_parent().get_parent().visible = not short
	order_scroll.get_parent().visible = not short
	_short_layout = short
	tools_info.get_parent().visible = not short
	tools_panel.offset_top = -88 if short else -150
	tools_panel.offset_bottom = -12
	context_key = ""
	refresh_top()
	refresh_tools()
	refresh_context()
	_update_trouble(1.0)
	_update_texts()
	_update_minimap(1.0)

func end_flow() -> void:
	if flow_id < 0:
		return
	flow_id = -1
	flow_focus = null
	main.zoom_target = _flow_zoom
	_refresh_layout()

func toggle_flow() -> void:
	if main.view != "floor":
		return
	if flow_id >= 0:
		end_flow()
		return
	var unit = main.s.world.find_id(main.selected_id) if main.selected_id >= 0 else null
	if not Graph.supports(unit) and main.hover != null:
		unit = main.s.world.at(main.hover.x, main.hover.y)
	if not Graph.supports(unit):
		main.err(B.t("Select a container or a pipe connection first."))
		return
	main.cancel_pointer()
	main.stop_watch()
	if main.is_remote():
		main.stop_remote()
	main.set_tool({"kind": "select"})
	main.selected_id = unit.id
	main.selected_robot = -1
	main.selected_carrier = -1
	flow_id = unit.id
	_flow_zoom = main.zoom_target
	routing.refresh(flow_id)
	var area: Rect2 = routing.graph.area
	var center := area.get_center()
	var extent := maxf(area.size.x / 15.0, area.size.y / 9.0)
	main.zoom_target = clampf(maxf(_flow_zoom, extent + 0.26), 0.65, 3.6)
	var shift: Vector2 = Vector2(2.65 * 1600.0 / maxf(root.size.x, 1200), 0).rotated(-main.yaw) * main.zoom_target
	flow_focus = Vector3(center.x + shift.x, 0, center.y + shift.y)
	_refresh_layout()

func _flow_button() -> Button:
	var btn := _top(B.t("Trace flow (V)"), "flode", toggle_flow, B.t("Show connections and production in the factory."))
	btn.add_theme_color_override("font_color", MINT)
	return btn

# Insyn. Varje rad motsvarar en fysisk port och, vid blandad utmatning,
# en vara. Bygg reglagen en gång och ändra enbart värdena under drift.
const Report = preload("res://scripts/production_report.gd")
var _inside_rows := []
var _inside_status: RichTextLabel
var _inside_time: Label

func _copy_update(e: Dictionary) -> void:
	var tracker := UpgradePanel.new(self)
	tracker.name = "CopyUpdate"
	context_box.add_child(tracker)
	tracker.compact(e)

func _inside_panel(e: Dictionary) -> void:
	var s = main.s
	var ver = s.get_version(e.module_id, e.version)
	var name := "%s v%d" % [B.tname(s.get_module(e.module_id).name), e.version]
	var title := HBoxContainer.new()
	var heading := _h(B.t("Inside · %s") % name)
	heading.clip_text = true
	heading.tooltip_text = name
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	title.add_child(_top(B.t("Close") + "  I", "stang", func(): main.toggle_insyn(e), B.t("Close") + "  (Esc)"))
	context_box.add_child(title)
	_copy_update(e)
	var card := _surface(Color("0b1828"), 10, 8)
	_inside_status = _rich(332)
	_inside_status.add_theme_constant_override("line_separation", 3)
	card.add_child(_inside_status)
	context_box.add_child(card)
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 7)
	table.add_theme_constant_override("v_separation", 6)
	context_box.add_child(table)
	for label in [B.t("Port"), B.t("Item"), B.t("Buffer"), B.t("Count")]:
		var h := _group_label(label)
		if table.get_child_count() == 3:
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		table.add_child(h)
	var ports := {}
	for p in Grid.instance_ports(e, s):
		ports[p.id] = p
	for incoming in [true, false]:
		var ix := {}
		for row in (ver.card.inputs if incoming else ver.card.outputs):
			if not ix.has(row.port):
				ix[row.port] = ix.size() + 1
			var p: Dictionary = ports[row.port]
			var tag := _small("%s %d" % [B.t("in").capitalize() if incoming else B.t("out").capitalize(), ix[row.port]])
			tag.tooltip_text = B.t("Port at %d, %d") % [p.ax, p.ay]
			tag.mouse_filter = Control.MOUSE_FILTER_PASS
			tag.custom_minimum_size.x = 45
			var port_info := _column(0)
			port_info.size_flags_horizontal = Control.SIZE_FILL
			port_info.add_child(tag)
			var queue: Label
			if incoming:
				queue = _small("")
				queue.add_theme_font_size_override("font_size", 12)
				queue.add_theme_color_override("font_color", Color("9bd8f1"))
				queue.mouse_filter = Control.MOUSE_FILTER_PASS
				queue.tooltip_text = B.t("The belt waits until one whole item fits in the buffer.")
				port_info.add_child(queue)
			table.add_child(port_info)
			var product := HBoxContainer.new()
			product.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var icon := TextureRect.new()
			icon.texture = item_icon(row.item)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(24, 24)
			product.add_child(icon)
			var it := _small(B.item_name(row.item))
			it.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			it.tooltip_text = it.text
			it.mouse_filter = Control.MOUSE_FILTER_PASS
			var details := _column(0)
			details.add_child(it)
			var speed := Report.number(row.rate) + "/min"
			var pace := _grey(speed)
			pace.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			pace.mouse_filter = Control.MOUSE_FILTER_PASS
			pace.tooltip_text = B.t("At full power  ·  %s") % speed
			details.add_child(pace)
			product.add_child(details)
			table.add_child(product)
			var col := _column(2)
			col.custom_minimum_size.x = 90
			var amount := _small("")
			col.add_child(amount)
			var bar := ProgressBar.new()
			bar.max_value = Grid.in_cap(row.rate) if incoming else Grid.out_cap(row.rate)
			bar.step = 0.001
			bar.show_percentage = false
			bar.custom_minimum_size.y = 5
			bar.add_theme_stylebox_override("background", _flat(EDGE, Color.TRANSPARENT, 0, 0))
			var fill := _flat(MINT, Color.TRANSPARENT, 0, 0)
			bar.add_theme_stylebox_override("fill", fill)
			col.add_child(bar)
			table.add_child(col)
			var count := _h("0")
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			table.add_child(count)
			_inside_rows.append({"input": incoming, "key": row.port if incoming else row.port + "|" + row.item,
				"rate": row.rate, "item": row.item, "port": p, "queue": queue,
				"tag": tag, "amount": amount, "bar": bar, "fill": fill, "count": count})
	context_box.add_child(HSeparator.new())
	_inside_time = _small("")
	_inside_time.add_theme_color_override("font_color", Color("b5cede"))
	context_box.add_child(_inside_time)
	context_box.add_child(_p("[color=#a0b7c9]" + B.t("Counts come from the ports. Queued items wait for space in the buffer.") + "[/color]"))
	var actions := HBoxContainer.new()
	actions.add_child(_flow_button())
	actions.add_child(_top(B.t("Drawing board"), "bibliotek", func(): open_module(e.module_id), B.t("Open on the drawing board")))
	context_box.add_child(actions)
	_update_inside(e)

func _update_inside(e: Dictionary) -> void:
	var inside = main.insyn.get(e.id)
	if inside == null:
		return
	var f: Dictionary = e.flow
	var state := B.t("Running")
	var color := MINT
	var advice := ""
	match f.status:
		"noel":
			state = B.t("The grid has no power.")
			advice = B.t("Connect a pole or a generator.") if e.get("net", -1) < 0 else B.t("Check fuel and generation.")
			color = Color("ff947f")
		"block":
			state = B.t("Output full")
			if f.reason in B.ITEMS:
				state += " · " + B.item_name(f.reason)
			advice = B.t("Make room on the belt or in storage.")
			color = Color("ff947f")
		"starve":
			color = Color("ffbf58")
			state = B.t("Starting…")
			if f.reason in B.ITEMS:
				state = B.t("Waiting for %s") % B.item_name(f.reason).to_lower()
				var gap: Dictionary = main.s.world.input_gap(e, f.reason, main.s)
				if not gap.is_empty():
					advice = B.t("Belt missing at %d, %d.") % [gap.cell.x, gap.cell.y]
	var caption := "[color=#%s]●  [b]%s[/b][/color]" % [color.to_html(false), state]
	if main.halted():
		caption += "   " + B.t("Paused")
	caption += "\n[color=#b4cfe4]" + B.t("Copy at %d, %d   ·   Power %d%%") % [e.x, e.y, roundi(e.get("pw", 1.0) * 100.0)] + "[/color]"
	if advice != "":
		caption += "\n" + advice
	if _inside_status.text != caption:
		_inside_status.text = caption
	var t: int = inside.elapsed_ticks() / B.TPS
	_inside_time.text = B.t("Count since opening  ·  %d:%02d") % [t / 60, t % 60]
	for r in _inside_rows:
		var n: float = maxf(0.0, (f.inbuf if r.input else f.outacc).get(r.key, 0.0))
		var low: bool = r.input and n < r.rate / B.TICKS_PER_MIN - 1e-9
		var full: bool = not r.input and n >= r.bar.max_value
		var shade := MINT if r.input else Color("81caff")
		if low or full:
			shade = Color("ffbf58") if low else Color("ff947f")
		if r.fill.bg_color != shade:
			r.fill.bg_color = shade
		if r.tag.get_theme_color("font_color") != shade:
			r.tag.add_theme_color_override("font_color", shade)
		if r.input:
			var queued := false
			if not Grid.input_fits(n, r.rate):
				var p: Dictionary = r.port
				var belt = main.s.world.at(p.ax + Grid.DX[p.outward], p.ay + Grid.DY[p.outward])
				queued = belt != null and belt.kind == "belt" and belt.rot == Grid.opposite(p.outward) and belt.item == r.item and main.s.world.belt_prog(belt) >= Grid.belt_step
			r.queue.text = B.t("Queued") if queued else ""
		r.amount.text = "%s / %s" % [Report.number(n), Report.number(r.bar.max_value)]
		r.bar.value = n
		r.count.text = str((inside.meter.received if r.input else inside.meter.shipped).get(r.key, 0))

func _flow_panel(e: Dictionary) -> void:
	var title := HBoxContainer.new()
	var name := B.tname(main.s.get_module(e.module_id).name) if e.kind == "instance" else B.t(B.FLUID_PARTS[e.vt].name if e.kind == "vatska" else B.POWER[e.ptype].name)
	var heading := _h(name)
	heading.clip_text = true
	heading.tooltip_text = name
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	title.add_child(_top(B.t("Close") + "  V", "stang", end_flow, B.t("Return to the factory (Esc)")))
	context_box.add_child(title)
	context_box.add_child(_group_label(B.t("Production flow") if e.kind == "instance" or Graph.battery_unit(e) else B.t("Pipe network")))
	_flow_meter = ProgressBar.new()
	_flow_meter.show_percentage = false
	_flow_meter.max_value = 1.0
	_flow_meter.custom_minimum_size.y = 7
	_flow_meter.add_theme_stylebox_override("fill", _flat(MINT, Color.TRANSPARENT, 0, 0))
	_flow_meter.add_theme_stylebox_override("background", _flat(EDGE, Color.TRANSPARENT, 0, 0))
	context_box.add_child(_flow_meter)
	_flow_text = _rich(348)
	_flow_text.add_theme_constant_override("line_separation", 5)
	context_box.add_child(_flow_text)
	var footer := _surface(Color("0b1828"), 9, 8)
	_flow_notice = _rich(325)
	_flow_notice.add_theme_font_size_override("normal_font_size", 14)
	footer.add_child(_flow_notice)
	context_box.add_child(footer)
	_update_flow_text(e)

func _update_flow_text(e: Dictionary) -> void:
	if not is_instance_valid(_flow_text) or routing.graph.is_empty():
		return
	var s = main.s
	var lines := []
	var hints := []
	if e.kind == "instance":
		var v = s.get_version(e.module_id, e.version)
		if v == null:
			return
		var f: Dictionary = e.flow
		var factor := Graph.estimate(e, 1.0)
		_flow_meter.value = factor
		lines.append("[color=#7ac9ff]●  [b]%s[/b][/color]" % B.t("Output · estimated / capacity"))
		for o in v.card.outputs:
			lines.append("%s %s   [b]≈ %.1f[/b] / %.1f %s" % [dot(o.item), B.item_name(o.item), Graph.estimate(e, o.rate), o.rate, B.t("per min")])
		lines.append("\n[color=#58e3bd]●  [b]%s[/b][/color]" % B.t("Inputs · required at full speed"))
		for row in v.card.inputs:
			var amount: float = f.inbuf.get(row.port, 0.0)
			var waiting: bool = f.status == "starve" and f.reason == row.item
			var label := B.item_name(row.item)
			var col := "ffbf58" if waiting else "e5f0fa"
			lines.append("%s [color=#%s]%s   [b]%.1f/min[/b][/color]" % [dot(row.item), col, label, row.rate])
			lines.append("[color=#abc3d5]      %s[/color]" % (B.t("Buffer  %.1f / %.1f") % [amount, Grid.in_cap(row.rate)]))
		match f.status:
			"noel": hints.append(B.t("The grid has no power."))
			"block": hints.append(B.t("Output full · add a belt or storage."))
			"starve":
				if f.reason in B.ITEMS:
					hints.append(B.t("Waiting for %s") % B.item_name(f.reason).to_lower())
		for route in routing.graph.branches:
			if not route.gap.is_empty():
				hints.append(B.t("Belt missing at %d, %d.") % [route.gap.cell.x, route.gap.cell.y])
			elif route.open:
				hints.append(B.t("Check the belt for %s.") % B.item_name(route.item).to_lower())
			elif route.input:
				for id in route.ends:
					var src = s.world.find_id(id)
					if src != null and src.kind == "drill" and src.get("empty", false):
						hints.append(B.t("Empty field at %d, %d.") % [src.x, src.y])
						break
		if hints.is_empty():
			hints.append(B.t("Recent utilisation  %d%%") % roundi(factor * 100))
	elif Graph.battery_unit(e):
		var charger: bool = e.kind == "vatska"
		var count_in := int(e.buf.get("batteri", 0)) if charger else int(e.fuel)
		var count_out := int(e.get("out", {}).get("laddat" if charger else "batteri", 0))
		_flow_meter.value = maxf(0.0, float(e.prog) / B.FLUID_PARTS.laddare.seconds) if charger else float(e.burn) / B.POWER.batteribank.fuel_ticks
		lines.append((B.t("Charging  %d%%") if charger else B.t("Remaining charge  %d%%")) % roundi(_flow_meter.value * 100))
		for incoming in [true, false]:
			var it := "batteri" if incoming == charger else "laddat"
			var attached := false
			for route in routing.graph.branches:
				if route.item == it:
					attached = true
					if route.open:
						hints.append(B.t("Check the belt for %s.") % B.item_name(it).to_lower())
			lines.append("%s %s  ·  %d" % ["↘" if incoming else "↗", B.item_name(it), count_in if incoming else count_out])
			if not attached:
				hints.append(B.t("Check the belt for %s.") % B.item_name(it).to_lower())
		if charger:
			lines.append(_fluid_status(e, []))
		if hints.is_empty():
			hints.append(B.t("Charged batteries go to the bank. Empty ones return to the charger."))
	else:
		var total := 0
		var cap := 0
		for net in s.nets_at(e):
			total += int(net.amount)
			cap += int(net.cap)
			var label := B.t(B.FLUIDS[net.kind].name) if net.kind != "" else B.t("Empty pipe")
			lines.append("[color=#7ac9ff]●[/color] [b]%s[/b]   %d / %d L" % [label, net.amount, net.cap])
			lines.append("[color=#abc3d5]    %s[/color]" % (B.t("%d connected parts") % net.members.size()))
		_flow_meter.value = float(total) / maxf(cap, 1)
		if e.kind == "vatska":
			lines.append(_fluid_status(e, s.nets_at(e)))
		if cap == 0:
			hints.append(B.t("No pipe connected"))
		else:
			hints.append(B.t("Blue lines show connected pipes."))
	if routing.graph.truncated:
		hints.append(B.t("Only the nearest connections are shown."))
	var txt := "\n".join(lines)
	if txt != _flow_text.text:
		_flow_text.text = txt
	var notice := "[color=#ffc375]" + "\n".join(hints) + "[/color]"
	if notice != _flow_notice.text:
		_flow_notice.text = notice

var main # main.gd
const FlowOverlay = preload("res://scripts/flow_overlay.gd")
var flow_overlay: FlowOverlay
var root: Control
var top_bar: HBoxContainer
var pack_label: RichTextLabel
var power_link: Button
var power_stats: Button
var power_panel := preload("res://scripts/power_panel.gd").new()
var power_label: RichTextLabel
var order_label: RichTextLabel
const HallPicker = preload("res://scripts/hall_picker.gd")
var hall_picker: HallPicker
var port_search: LineEdit
var _input_check := []
var _suggested_inputs := []
var context_box: VBoxContainer
var context_panel: PanelContainer
var inspector: RichTextLabel
var inspector_panel: PanelContainer
const ToolPicker = preload("res://scripts/tool_picker.gd")
var tool_picker: ToolPicker
var tools_box: HBoxContainer
var tools_panel: Control
var tools_info: Label
var turn_buttons: HBoxContainer
var msg_box: VBoxContainer
var _first_notes := []
var help_panel: PanelContainer
const ProductionPanel = preload("res://scripts/production_panel.gd")
var production_panel: ProductionPanel
var distribution_panel: PanelContainer
var storage_peek := preload("res://scripts/storage_peek.gd").new()
var storage_panel := preload("res://scripts/storage_panel.gd").new()
var stock_watch := preload("res://scripts/stock_watch.gd").new()
var distribution_btn: Button
const Industry = preload("res://scripts/sim/industry.gd")
const IndustryPanel = preload("res://scripts/industry_panel.gd")
var industry_panel: IndustryPanel
const ExpeditionPanel = preload("res://scripts/expedition_panel.gd")
var expedition_panel: ExpeditionPanel
var expedition_btn: Button
const UpgradePanel = preload("res://scripts/upgrade_panel.gd")
var preview_panel: ColorRect
var _preview_card: PanelContainer
var _measure_bar: ProgressBar
var _update_scope := ""
var _update_chosen := -1
var confirm: ConfirmationDialog
var name_edit: LineEdit
var messages := [] # {"text", "until", "error"}
var t_acc := 0.0
var context_key := ""
var sound_panel: PanelContainer
var help_card := preload("res://scripts/help_card.gd").new()

func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)
	help_card.setup(self)
	routing = RoutingOverlay.new()
	routing.main = main
	routing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	routing.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(routing)
	flow_overlay = FlowOverlay.new()
	flow_overlay.main = main
	flow_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(flow_overlay)
	_build_top()
	_build_pack()
	_build_order()
	_build_context()
	_build_inspector()
	_build_tools()
	_build_messages()
	notice.setup(self)
	_build_hint()
	storage_peek.setup(self)
	_build_help()
	_build_preview()
	_build_bag()
	_build_research()
	_build_library()
	_build_robots()
	_build_log()
	production_panel = ProductionPanel.new()
	production_panel.setup(self)
	power_panel.setup(self)
	distribution_panel = PanelContainer.new()
	expedition_panel = ExpeditionPanel.new()
	expedition_panel.hud = self
	industry_panel = IndustryPanel.new()
	industry_panel.hud = self
	_build_map()
	_build_minimap()
	_build_book()
	_build_net()
	# Gruppmenyn ska kunna ta emot klick även ovanpå minikartan.
	root.add_child(tool_picker)
	_build_windows()
	_build_menu()
	confirm = ConfirmationDialog.new()
	confirm.cancel_button_text = B.t("Cancel")
	confirm.theme = root.theme
	confirm.title = B.t("Confirm")
	confirm.add_theme_stylebox_override("panel", _flat(Color("142536"), EDGE, 18, 14))
	var border := _flat(Color("1d3349"), EDGE, 4, 4)
	border.expand_margin_top = 32
	border.expand_margin_left = 3
	border.expand_margin_right = 3
	border.expand_margin_bottom = 3
	border.shadow_size = 8
	border.shadow_color = Color("00000055")
	confirm.add_theme_stylebox_override("embedded_border", border)
	confirm.get_ok_button().add_theme_stylebox_override("normal", _flat(ACCENT, Color.TRANSPARENT, 15, 7))
	confirm.get_ok_button().add_theme_color_override("font_color", Color("251700"))
	confirm.get_ok_button().add_theme_color_override("font_focus_color", Color("251700"))
	confirm.confirmed.connect(func():
		if _confirm_cb.is_valid():
			_confirm_cb.call())
	add_child(confirm)
	get_viewport().size_changed.connect(_resize_hud)
	refresh_all()
	if DisplayServer.get_name() != "headless":
		# Modellikonerna renderas en gång under uppstarten. Första F-trycket slipper skapa vyportarna.
		_update_research()
		_book_buttons()
		_map_base_ready(main.s)

# ---------- utseendet: ett tema för alla knappar, fält och rutor ----------

const ACCENT := Color("ffaf48")
const MINT := Color("53dbbb")
const INK := Color("101e2df5")
const EDGE := Color("415469")
const MUTED := Color("b4c6d6")
const DANGER := Color("ff7a6a")
const BUS_NAMES := {"Musik": "Music", "Effekter": "Effects", "Miljö": "Ambience"} # bussarna heter som i inställningsfilen
const DANGER_WORDS := ["Scrap", "Remove", "Remove all"]

static func _flat(bg: Color, border := Color(0, 0, 0, 0), mx := 10, my := 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	if border.a > 0.0:
		sb.set_border_width_all(1)
		sb.border_color = border
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb

## Vanlig knapp: svag ram. Vald (verktyg, fart): orange ram och ton. Huvudknappar görs med _cta.
static func make_theme() -> Theme:
	var t := Theme.new()
	var line := Color("425568")
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _flat(Color("203346"), line))
		t.set_stylebox("hover", type, _flat(Color("2d465c"), Color("7795ac")))
		t.set_stylebox("pressed", type, _flat(Color("63452a"), ACCENT))
		t.set_stylebox("hover_pressed", type, _flat(Color("815226"), ACCENT))
		t.set_stylebox("disabled", type, _flat(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.07)))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color(0.93, 0.95, 1.0))
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, Color(0.93, 0.95, 1.0))
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.38))
	t.set_stylebox("normal", "LineEdit", _flat(Color(0, 0, 0, 0.35), line, 8, 4))
	t.set_stylebox("focus", "LineEdit", _flat(Color(0, 0, 0, 0.35), ACCENT, 8, 4))
	t.set_stylebox("panel", "TooltipPanel", _flat(Color(0.04, 0.05, 0.07, 0.97), Color(1, 1, 1, 0.22), 10, 6))
	t.set_color("font_color", "TooltipLabel", Color(0.93, 0.95, 1.0))
	t.set_font_size("font_size", "TooltipLabel", 14)
	# Den stängda knappen och den öppna listan använder var sitt tema för ikonstorlek.
	t.set_constant("icon_max_width", "OptionButton", 22)
	t.set_constant("icon_max_width", "PopupMenu", 22)
	t.set_constant("v_separation", "PopupMenu", 6)
	t.set_stylebox("panel", "PopupMenu", _flat(Color("142637"), EDGE, 6, 6))
	t.set_stylebox("hover", "PopupMenu", _flat(Color(ACCENT, 0.3)))
	t.set_stylebox("background", "ProgressBar", _flat(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _flat(Color("5cc489"), Color(0, 0, 0, 0), 0, 0))
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _flat(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber", type, _flat(Color(1, 1, 1, 0.25), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber_highlight", type, _flat(Color(1, 1, 1, 0.4), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber_pressed", type, _flat(Color(ACCENT, 0.8), Color(0, 0, 0, 0), 3, 3))
	return t

## En knapp som tar bort något: röd text och röd ram, så att den inte trycks av misstag.
func _danger(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _flat(Color(DANGER, 0.06), Color(DANGER, 0.45)))
	b.add_theme_stylebox_override("hover", _flat(Color(DANGER, 0.22), DANGER))
	b.add_theme_stylebox_override("pressed", _flat(Color(DANGER, 0.34), DANGER))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("ffb0a6"))

# ---------- varuikoner i löpande text ----------

static var _bb_icons := {} # Behåll bilderna och deras sökvägar även när ett språkbyte ersätter HUD:en.
var _bb_wait := 3

## Ikonerna ritas av grafikkortet och är klara först efter ett par bilder. Då kopieras de till bilder med
## en egen sökväg, så att de går att sätta in i löpande text. Tills dess, och utan fönster, visas färgrutor.
func _make_bb_icons() -> void:
	if _bb_wait < 0 or _bb_icons.size() == B.ITEMS.size() or DisplayServer.get_name() == "headless":
		return
	if _bb_wait == 3:
		for it in B.ITEMS:
			item_icon(it)
	_bb_wait -= 1
	if _bb_wait >= 0:
		return
	for it in B.ITEMS:
		var img: Image = item_icon(it).get_image()
		if img == null or img.is_empty():
			continue
		img.resize(48, 48, Image.INTERPOLATE_LANCZOS)
		var tex := ImageTexture.create_from_image(img)
		var path := "res://_ikon/%s.png" % it
		tex.take_over_path(path)
		_bb_icons[it] = tex
	context_key = "" # byt även prisrutorna mot de färdiga varuikonerna
	book_key = "" # receptboken kan vara öppen redan när den första bilden ritas

# ---------- byggstenar ----------

func _panel(color := INK) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _flat(color, EDGE, 12, 9)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.015, 0.035, 0.06, 0.32)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _rich(min_w := 300) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(min_w, 0)
	r.add_theme_font_size_override("normal_font_size", 15)
	r.add_theme_font_size_override("bold_font_size", 15)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static var _ui_icons := {}

## En liten vit ikon till menyraden, ritad med streck, rutor och prickar på ett rutnät om 24 × 24.
## Den ritas tre gånger så stor och krymps, så att kanterna blir mjuka.
static func ui_icon(name: String) -> ImageTexture:
	if _ui_icons.has(name):
		return _ui_icons[name]
	var k := 3.0
	var img := Image.create(72, 72, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var dot := func(c: Vector2, r: float, col := Color.WHITE):
		var cx := c.x * k
		var cy := c.y * k
		var rr := r * k
		for y in range(maxi(0, int(cy - rr)), mini(72, int(cy + rr) + 1)):
			for x in range(maxi(0, int(cx - rr)), mini(72, int(cx + rr) + 1)):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= rr:
					img.set_pixel(x, y, col)
	var box := func(x0: float, y0: float, x1: float, y1: float, col := Color.WHITE):
		img.fill_rect(Rect2i(int(x0 * k), int(y0 * k), int((x1 - x0) * k), int((y1 - y0) * k)), col)
	var line := func(pts: Array, w: float):
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := int(a.distance_to(b) * k) + 1
			for j in n + 1:
				dot.call(a.lerp(b, float(j) / n), w * 0.5)
	var ring := func(c: Vector2, r: float, w: float):
		for j in 120:
			dot.call(c + Vector2.from_angle(j * TAU / 120.0) * r, w * 0.5)
	var clear := Color(1, 1, 1, 0)
	match name:
		"clock":
			ring.call(Vector2(12, 12), 9, 2)
			line.call([Vector2(12, 6), Vector2(12, 12), Vector2(16.5, 14.5)], 2)
		"bell":
			line.call([Vector2(4,17),Vector2(6,14),Vector2(6,9),Vector2(7,6),Vector2(10,4),Vector2(14,4),Vector2(17,6),Vector2(18,9),Vector2(18,14),Vector2(20,17),Vector2(4,17)], 2.0)
			dot.call(Vector2(12,3), 1.8)
			line.call([Vector2(10,20),Vector2(12,21),Vector2(14,20)], 2.0)
		"bolt":
			line.call([Vector2(14,2), Vector2(6,13), Vector2(17,11), Vector2(10,22)], 3.2)
		"idea":
			ring.call(Vector2(12, 10), 5.2, 2.0)
			box.call(9.4, 14, 14.6, 16.4)
			line.call([Vector2(9.8, 18.4), Vector2(14.2, 18.4)], 1.8)
			line.call([Vector2(11.0, 21), Vector2(13.0, 21)], 1.8)
			for ray in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2(-1, -1).normalized(), Vector2(1, -1).normalized()]:
				line.call([Vector2(12, 10) + ray * 7.6, Vector2(12, 10) + ray * 9.0], 1.8)
		"lake":
			for y in [7, 12, 17]:
				line.call([Vector2(2, y + 1), Vector2(6, y - 1), Vector2(12, y + 1), Vector2(18, y - 1), Vector2(22, y + 1)], 2.3)
		"mountain":
			line.call([Vector2(2, 19), Vector2(11, 4), Vector2(20, 19), Vector2(2, 19)], 2.2)
			line.call([Vector2(7, 11), Vector2(10, 12), Vector2(12, 10), Vector2(15, 11)], 2.2)
		"halt":
			dot.call(Vector2(12,12), 10.0)
			box.call(10.7, 5.2, 13.3, 13.5, clear)
			dot.call(Vector2(12,17), 1.65, clear)
		"wait":
			dot.call(Vector2(12,12), 10.0)
			box.call(8, 7, 11, 17, clear)
			box.call(13, 7, 16, 17, clear)
		"expedition":
			# Landarkapsel med siktglas, motorring och två ben.
			line.call([Vector2(6, 14), Vector2(8, 5), Vector2(16, 5), Vector2(18, 14), Vector2(6, 14)], 2.2)
			line.call([Vector2(3, 21), Vector2(7, 14), Vector2(17, 14), Vector2(21, 21)], 2)
			box.call(9, 15, 15, 18)
			dot.call(Vector2(12, 9.5), 1.8)
			box.call(1, 20, 6, 22)
			box.call(18, 20, 23, 22)
		"transport_link":
			# Två hållplatser med en ny sträcka mellan dem.
			line.call([Vector2(8,19), Vector2(18,19), Vector2(18,9)], 2.6)
			ring.call(Vector2(5,19), 3.1, 2.4)
			ring.call(Vector2(18,5.5), 3.3, 2.4)
			line.call([Vector2(2,7), Vector2(10,7)], 2.6)
			line.call([Vector2(6,3), Vector2(6,11)], 2.6)
		"distribution":
			# Ett lager som förser två andra. Samma symbol i alla ingångar.
			line.call([Vector2(12, 8), Vector2(12, 12)], 2.2)
			line.call([Vector2(5, 17), Vector2(5, 12), Vector2(19, 12), Vector2(19, 17)], 2.2)
			for offset in [Vector2(12, 5), Vector2(5, 19), Vector2(19, 19)]:
				box.call(offset.x - 4, offset.y - 3.5, offset.x + 4, offset.y + 3.5)
				box.call(offset.x - 1, offset.y - 3.5, offset.x + 1, offset.y - 0.6, clear)
		"produktion":
			line.call([Vector2(3, 3), Vector2(3, 21), Vector2(22, 21)], 2.0)
			box.call(6, 12, 9.5, 18)
			box.call(12, 5, 15.5, 18)
			box.call(18, 8, 21.5, 18)
		"droppe":
			dot.call(Vector2(12, 14), 7.5)
			for j in 12:
				dot.call(Vector2(12, 2 + j), 0.6 + j * 0.62)
			for j in 6:
				dot.call(Vector2(8 + j * j * 0.1, 15 - j), 1.1, clear)
			dot.call(Vector2(9.4, 18), 0.85, clear)
		"kompakt", "normal":
			for dir in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var p: Vector2 = Vector2(12, 12) + dir * (3 if name == "kompakt" else 8)
				var d: Vector2 = dir * (5 if name == "kompakt" else -5)
				line.call([p + Vector2(d.x, 0), p, p + Vector2(0, d.y)], 2.2)
		"flode":
			line.call([Vector2(4, 17), Vector2(11, 17), Vector2(11, 7), Vector2(20, 7)], 2.4)
			dot.call(Vector2(4, 17), 3)
			line.call([Vector2(16, 3), Vector2(21, 7), Vector2(16, 11)], 2)
		"meny":
			for y in [6.0, 11.0, 16.0]:
				box.call(4, y, 20, y + 2.4)
		"recept":
			line.call([Vector2(12, 7), Vector2(7, 5), Vector2(3, 5), Vector2(3, 18), Vector2(7, 18), Vector2(12, 20), Vector2(12, 7), Vector2(17, 5), Vector2(21, 5), Vector2(21, 18), Vector2(17, 18), Vector2(12, 20)], 1.8)
		"las":
			ring.call(Vector2(12, 9), 4.7, 2.4)
			box.call(4, 10, 20, 21)
			dot.call(Vector2(12, 14), 1.7, clear)
			box.call(11, 14, 13, 18, clear)
		"vaska":
			ring.call(Vector2(12, 5.5), 3.2, 1.8)
			box.call(5, 6, 19, 21)
			box.call(3, 12, 5, 19)
			box.call(19, 12, 21, 19)
			box.call(7, 12, 17, 14, clear)
			box.call(14, 14, 16, 16, clear)
		"nat":
			line.call([Vector2(4, 17), Vector2(12, 6), Vector2(20, 17), Vector2(4, 17)], 1.8)
			for c in [Vector2(4, 17), Vector2(12, 6), Vector2(20, 17)]:
				dot.call(c, 3.4)
				dot.call(c, 1.3, clear)
		"stang", "ny":
			var d := Vector2(6, 6) if name == "stang" else Vector2(8, 0)
			for v in [d, d.orthogonal()]:
				line.call([Vector2(12, 12) - v, Vector2(12, 12) + v], 2.4)
		"paus":
			box.call(5, 4, 10, 20)
			box.call(14, 4, 19, 20)
		"spela":
			line.call([Vector2(6, 4), Vector2(19, 12), Vector2(6, 20), Vector2(6, 4)], 2.5)
		"medurs", "moturs":
			var sign_x := 1 if name == "medurs" else -1
			var path := []
			for i in 25:
				var ang := (0.25 + float(i) / 16.0) * PI
				path.append(Vector2(12 + sign_x * 8 * cos(ang), 12 + 8 * sin(ang)))
			line.call(path, 2.4)
			line.call([Vector2(12 + sign_x * 5, 11), Vector2(12 + sign_x * 9, 8), Vector2(12 + sign_x * 9, 3)], 2.3)
		"vanster", "hoger":
			var dx := 6 if name == "hoger" else -6
			line.call([Vector2(12 - dx, 12), Vector2(12 + dx, 12)], 2.0)
			line.call([Vector2(12, 6), Vector2(12 + dx, 12), Vector2(12, 18)], 2.0)
		"sok":
			ring.call(Vector2(10, 10), 6.5, 2.4)
			line.call([Vector2(15, 15), Vector2(21, 21)], 2.5)
		"spara", "ladda":
			var y := 15.0 if name == "spara" else 4.0
			var off := -5.0 if name == "spara" else 5.0
			line.call([Vector2(4, 15), Vector2(4, 20), Vector2(20, 20), Vector2(20, 15)], 2.0)
			line.call([Vector2(12, 4), Vector2(12, 15)], 2.0)
			line.call([Vector2(7, y + off), Vector2(12, y), Vector2(17, y + off)], 2.0)
		"reglage":
			for y in [6, 12, 18]:
				line.call([Vector2(4, y), Vector2(20, y)], 1.8)
				dot.call(Vector2(16 if y == 12 else 8, y), 2.7)
		"avsluta":
			ring.call(Vector2(12, 13), 8, 2.2)
			box.call(9, 2, 15, 8, clear)
			line.call([Vector2(12, 3), Vector2(12, 12)], 2.2)
		"lager":
			line.call([Vector2(3, 10), Vector2(12, 4), Vector2(21, 10), Vector2(21, 20), Vector2(3, 20), Vector2(3, 10)], 1.8)
			for y in [12, 16, 20]:
				line.call([Vector2(8, y), Vector2(16, y)], 2.2)
		"bibliotek":
			for c in [Vector2(4, 4), Vector2(13, 4), Vector2(4, 13), Vector2(13, 13)]:
				box.call(c.x, c.y, c.x + 7, c.y + 7)
		"larlingar":
			box.call(5, 8, 19, 19)
			box.call(8, 11, 10.6, 13.6, clear)
			box.call(13.4, 11, 16, 13.6, clear)
			line.call([Vector2(12, 8), Vector2(12, 4.5)], 1.6)
			dot.call(Vector2(12, 4), 1.7)
		"forskning":
			line.call([Vector2(8.5, 4), Vector2(15.5, 4)], 1.8)
			line.call([Vector2(10, 4), Vector2(10, 10), Vector2(5, 19.5), Vector2(19, 19.5), Vector2(14, 10), Vector2(14, 4)], 1.8)
			line.call([Vector2(7.6, 16), Vector2(16.4, 16)], 2.6)
		"karta":
			ring.call(Vector2(12, 9.5), 5.0, 2.2)
			line.call([Vector2(7.6, 12.2), Vector2(12, 21), Vector2(16.4, 12.2)], 2.0)
		"bil":
			box.call(2, 8, 14, 16)
			box.call(15, 11, 21.5, 16)
			line.call([Vector2(15.8, 11), Vector2(18.5, 8.6)], 1.6)
			dot.call(Vector2(6.5, 18), 2.6)
			dot.call(Vector2(17.5, 18), 2.6)
		"logg":
			for y in [7.0, 12.0, 17.0]:
				dot.call(Vector2(5, y), 1.4)
				box.call(8, y - 1.1, 20, y + 1.1)
		"hjalp":
			ring.call(Vector2(12, 12), 8.6, 2.0)
			line.call([Vector2(9.4, 9.6), Vector2(10.1, 7.7), Vector2(12, 6.9), Vector2(13.9, 7.7), Vector2(14.5, 9.5), Vector2(13.6, 11.2), Vector2(12, 12.4), Vector2(12, 14)], 1.8)
			dot.call(Vector2(12, 16.9), 1.25)
	img.resize(36, 36, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_ui_icons[name] = tex
	return tex

## En knapp i menyraden: ikon och text, med smalare marginaler så att raden får plats bredvid uppdragsrutan.
func _top(text: String, icon: String, cb: Callable, tip := "") -> Button:
	var b := _button(text, cb, tip)
	b.set_meta("caption", text)
	b.set_meta("icon_name", icon)
	b.add_theme_font_size_override("font_size", 14)
	b.icon = ui_icon(icon)
	b.custom_minimum_size = Vector2(34, 32)
	b.add_theme_color_override("icon_normal_color", Color("abd5e4"))
	b.add_theme_constant_override("icon_max_width", 17)
	b.add_theme_constant_override("h_separation", 5)
	b.add_theme_stylebox_override("normal", _flat(Color("1d3043"), Color.TRANSPARENT, 8, 5))
	b.add_theme_stylebox_override("hover", _flat(Color("304c61"), EDGE, 8, 5))
	return b

func transport_link_button(cb: Callable, primary := false) -> Button:
	var caption := B.t("Create transport link")
	var b := _cta(caption, cb, "", true) if primary else _button(caption, cb)
	b.icon = ui_icon("transport_link")
	b.add_theme_constant_override("icon_max_width", 19)
	b.add_theme_constant_override("h_separation", 6)
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_color_override("icon_" + state + "_color", Color("1a1206") if primary else Color("abd5e4"))
	return b

func _button(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		main.play("click", -14.0)
		cb.call())
	if DANGER_WORDS.any(func(w): return B.t(w) == text):
		_danger(b)
	return b

func _options(items: Array, current, cb: Callable) -> OptionButton:
	# items: [[värde, text], ...]
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(items[i][1], i)
		if items[i][0] == current:
			o.select(i)
	o.item_selected.connect(func(i): cb.call(items[i][0]))
	return o

## Terminal och lagerport. De första valen (Alla varor, Stängd) saknar varuikon.
func product_options(items: Array, current, first_item: int, cb: Callable) -> OptionButton:
	# Behåll befintliga val i äldre fabriker även om varan är okänd.
	if current in B.ITEMS and not items.any(func(row): return row[0] == current):
		items = items.duplicate()
		items.append([current, B.item_name(current)])
	var o := _options(items, current, cb)
	_product_icons(o, items, first_item)
	return o

func _product_icons(o: OptionButton, items: Array, first_item: int, recipes := false) -> void:
	o.fit_to_longest_item = false
	var menu := o.get_popup()
	menu.max_size.y = 476 # 16 rader samt panelens kanter
	# Första gången får raderna sina slutliga positioner när listan har ritats.
	menu.about_to_popup.connect(func():
		RenderingServer.frame_post_draw.connect(menu.scroll_to_item.bind(o.selected), CONNECT_ONE_SHOT))
	for i in range(first_item, items.size()):
		var id: String = items[i][0]
		o.set_item_icon(i, item_icon(B.RECIPES[id].output if recipes else id))

## Varans märke i löpande text: dess ikon, eller en färgad ruta innan ikonerna är ritade.
static func dot(it) -> String:
	if _bb_icons.has(it):
		return "[img=20x20]%s[/img]" % _bb_icons[it].resource_path
	return "[color=#%s]■[/color]" % B.item_color(it).to_html(false)

static func cost_bb(c: Dictionary) -> String:
	var parts := []
	for it in c:
		if c[it]:
			parts.append("%s%d" % [dot(it), c[it]])
	return " ".join(parts) if parts.size() > 0 else B.t("free")

func _build_top() -> void:
	var p := _panel()
	p.position = Vector2(16, 12)
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 4)
	p.add_child(top_bar)
	root.add_child(p)

func _resize_hud() -> void:
	_fit_windows()
	if preview_panel != null and preview_panel.visible:
		_fit_preview()
	if menu_visible():
		_fit_menu()
	_fit_top()
	refresh_tools()
	_render_messages()

## Behåll meny, hastighet och forskning längst. Mindre vanliga val fälls ihop till
## sina ikoner ett i taget. Hela texten finns på pekaren även på smala skärmar.
func _fit_top() -> void:
	var space := 0.0 if streamlined() else get_viewport().get_visible_rect().size.x - 460.0
	var actions := {}
	var width := -4.0
	for b in top_bar.get_children():
		if b == _compact_stop:
			b.visible = not main.s.troubles().is_empty()
		elif b == distribution_btn:
			b.visible = main.s.has_unlock("barare")
		elif b == expedition_btn:
			b.visible = main.s.expedition_open()
		else:
			b.visible = b != robots_btn or main.s.has_unlock("robot")
		if not b.visible:
			continue
		if b.has_meta("caption"):
			actions[b.get_meta("icon_name")] = b
			b.text = b.get_meta("caption")
			if b.text != "" and not b.tooltip_text.begins_with(b.text):
				b.tooltip_text = b.text + "\n" + b.tooltip_text
		width += b.get_combined_minimum_size().x + 4
	for action in ["hjalp", "logg", "karta", "larlingar", "bibliotek", "produktion", "distribution", "expedition", "recept", "meny", "bil", "forskning"]:
		if width <= space or not actions.has(action):
			continue
		var b: Button = actions[action]
		var old := b.get_combined_minimum_size().x
		b.text = "%d %%" % int(main.s.research_progress() * 100) if action == "forskning" and main.s.research_active != "" else ""
		width -= old - b.get_combined_minimum_size().x
	top_bar.get_child(0).visible = width <= space
	top_bar.get_parent().reset_size()

func refresh_top() -> void:
	_compact_stop = null
	for c in top_bar.get_children():
		top_bar.remove_child(c)
		c.queue_free()
	var title := Label.new()
	title.text = "SKALA  3D   "
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", ACCENT)
	top_bar.add_child(title)
	top_bar.add_child(_top(B.t("Menu"), "meny", func(): show_menu(true), B.t("Esc: new game, load, save, settings, play together")))
	var pb := _top("", "spela" if main.paused else "paus", func(): main.toggle_pause(), B.t("Pause (space)"))
	top_bar.add_child(pb)
	for sp in [1, 2, 4]:
		var b := _button("×%d" % sp, func(): main.set_speed(sp))
		b.toggle_mode = true
		b.button_pressed = main.speed == sp and not main.paused
		top_bar.add_child(b)
	top_bar.add_child(_top(B.t("Recipes"), "recept", func(): show_book(not book_visible()), B.t("K: what leads to what")))
	top_bar.add_child(_top(B.t("Library"), "bibliotek", func(): show_library(not library_visible()), B.t("Build catalogue, designs and lines") + "  (B)"))
	robots_btn = _top(B.t("Apprentices"), "larlingar", func(): show_robots(not robots_visible()), B.t("L: what each apprentice is doing and where it is"))
	robots_btn.visible = false
	top_bar.add_child(robots_btn)
	research_btn = _top(_research_short(), "forskning", func(): show_research(not research_visible()), B.t("F · Invention workshop, research tree and queue"))
	top_bar.add_child(research_btn)
	top_bar.add_child(_top(B.t("Production"), "produktion", func(): show_production(not production_panel.visible), B.t("T  ·  Production, consumption and shortages")))
	distribution_btn = _top(B.t("Distribution"), "distribution", func(): show_distribution(not distribution_panel.visible),
		B.t("U  ·  Storage needs, transport links and deliveries"))
	distribution_btn.name = "DistributionButton"
	top_bar.add_child(distribution_btn)
	expedition_btn = _top(B.t("Expedition"), "expedition", func(): show_expedition(true), B.t("O  ·  Cargo and supplies for the lander"))
	expedition_btn.add_theme_color_override("icon_normal_color", ACCENT)
	top_bar.add_child(expedition_btn)
	top_bar.add_child(_top(B.t("Map"), "karta", func(): show_map(not map_visible()), B.t("M: the whole world, with what has stopped")))
	var vehicles := _top(B.t("Car"), "bil", main.car_button, B.t("Find and build vehicles, fit a flatbed or open a line. G gets in and out."))
	vehicles.name = "VehiclesButton"
	top_bar.add_child(vehicles)
	top_bar.add_child(_top(B.t("Log"), "logg", func(): show_log(not log_visible()), B.t("J: the messages that have faded away")))
	top_bar.add_child(_top(B.t("Help"), "hjalp", func(): show_help(not help_visible()), B.t("H: all keys")))
	if main.view == "floor":
		if streamlined():
			top_bar.add_child(_top("", "vaska", func(): show_bag(true), B.t("Open (Q)")))
		top_bar.add_child(_top("", "normal" if streamlined() else "kompakt", toggle_compact,
			B.t("Full interface (F2)") if streamlined() else B.t("Compact interface (F2)")))
		if compact and flow_id < 0:
			_compact_stop = _button(B.t("Show stop"), func(): main.watch_trouble())
			_compact_stop.add_theme_color_override("font_color", ACCENT)
			top_bar.add_child(_compact_stop)
	_fit_top()

func _build_pack() -> void:
	var p := _panel()
	p.position = Vector2(16, 72)
	var v := VBoxContainer.new()
	var hb := HBoxContainer.new()
	var title := _h(B.t("Backpack"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(title)
	# att förädla för hand bor i ryggsäcksfönstret (Q), tillsammans med allt annat som görs för hand
	hb.add_child(_top(B.t("Open (Q)"), "vaska", func(): show_bag(not bag_visible()), B.t("Show everything in the backpack")))
	v.add_child(hb)
	pack_label = _rich(274)
	v.add_child(pack_label)
	power_link = _top("", "hoger", show_power_map, B.t("Open the power map to see separate grids and disconnected machines."))
	power_link.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	power_link.hide()
	v.add_child(power_link)
	power_stats = _top(B.t("Power overview") + "   F3", "bolt", func(): show_power(true), B.t("Power use and supply over time"))
	power_stats.hide()
	v.add_child(power_stats)
	power_label = _rich(0)
	power_link.add_child(power_label)
	power_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	power_label.offset_right = -28
	power_label.minimum_size_changed.connect(func():
		power_link.custom_minimum_size.y = maxf(34, power_label.get_combined_minimum_size().y + 12))
	p.add_child(v)
	root.add_child(p)

func _flatbed_icon_model() -> Node3D:
	var car: Node3D = Workshop.model("car")
	var trailer: Node3D = main._new_trailer()
	trailer.position.z = main.HITCH
	car.add_child(trailer)
	return car

func vehicle_icon(bed) -> Texture2D:
	if Game.is_box(bed):
		return Models.icons.box_truck_icon()
	if bed != null:
		return Models.icons.model_icon("fleet_flatbed", "", 137.0, 96, _flatbed_icon_model)
	return Models.icons.model_icon("map_car", "car", 145.0, 76)

## Räkna vid pekning. Spelaren kan ha flyttat sig eller fått en leverans sedan knappen skapades.
func payment_tip(btn: Button, cost: Dictionary, tool := {}) -> void:
	var base := btn.tooltip_text
	btn.mouse_entered.connect(func():
		if btn.disabled:
			return
		var planned: bool = not tool.is_empty() and main.is_remote() and main.can_plan_remote(tool)
		var gap: Dictionary = missing_of(cost, main.s.stock_totals()) if planned else main.s.payment_missing(cost)
		btn.tooltip_text = base if gap.is_empty() else base + "\n" + B.missing_text(gap))

func box_truck_button() -> Button:
	var btn := _button(B.t("Build box truck"), request_box_truck, B.t("Build a separate box truck for %s. It carries %d stacks and takes wider turns.") % [Game.cost_text(B.BOX_COST), B.BOX_SLOTS])
	payment_tip(btn, B.BOX_COST)
	btn.icon = Models.icons.box_truck_icon()
	btn.add_theme_constant_override("icon_max_width", 28)
	btn.add_theme_constant_override("h_separation", 6)
	btn.add_theme_font_size_override("font_size", 14)
	return btn

func request_box_truck(line_id := 0) -> void:
	if main.car_pending:
		return
	if line_id > 0:
		var start: Dictionary = main.s.line_truck_start(line_id)
		if start.error != "":
			main.err(start.error)
			return
		_vehicle_offer("line", line_id)
	elif not main.s.in_car and main.view == "floor" and not main.is_remote():
		_vehicle_offer("box")

func request_vehicle() -> void:
	if main.s.in_car or main.view != "floor" or main.car_pending or main.is_remote():
		return
	_vehicle_offer("car")

func request_flatbed(no: int) -> void:
	if not main.car_pending:
		_vehicle_offer("flatbed", no)

var _offer: HBoxContainer
var _offer_rows := {}

func _refresh_offer() -> void:
	var ready := true
	for it in _offer_rows:
		var row: Dictionary = _offer_rows[it]
		var count: int = main.s.have(it)
		var gap: int = maxi(0, row.cost - count)
		row.have.text = str(count)
		row.gap.text = str(gap) if gap > 0 else "–"
		row.gap.modulate = Color("ffac73") if gap > 0 else MUTED
		if gap > 0:
			ready = false
	confirm.get_ok_button().disabled = not ready

func _price_cell(grid: GridContainer, caption: String, heading := false) -> Label:
	var cell := _small(caption)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.custom_minimum_size.x = 64
	if heading:
		cell.modulate = MUTED
	grid.add_child(cell)
	return cell

## Samma modell, material och fordonsnummer i köpdialogen och på kartan.
func _vehicle_offer(kind: String, target := 0) -> void:
	var no: int = main.s.cars.size() + 1
	var box := kind in ["box", "line"]
	var cost: Dictionary = B.BOX_COST if box else B.TRUCK_COST if kind == "flatbed" else B.CAR_COST
	var title := (B.t("Box truck %d") if box else B.t("Car %d")) % no
	var detail := B.t("%d stacks · %d tiles/s") % [B.BOX_SLOTS, B.BOX_SPEED] if box else B.t("The car is almost three times as fast as you. G gets in and out.")
	confirm.ok_button_text = B.t("Build box truck") if box else B.t("Build car")
	_confirm_cb = main.buy_vehicle.bind(box)
	if kind == "line":
		title += "  ·  " + B.t("Line %d") % target
		detail = B.t("%d stacks · Starts at the first pickup stop.") % B.BOX_SLOTS
		_confirm_cb = main.buy_line_truck.bind(target)
	elif kind == "flatbed":
		title = B.t("Car %d") % target
		detail = B.t("%d stacks · The car keeps its number.") % B.TRUCK_SLOTS
		confirm.ok_button_text = B.t("Build flatbed")
		_confirm_cb = main.fit_flatbed.bind(target)
	if _offer:
		_offer.free()
	_offer = HBoxContainer.new()
	_offer.add_theme_constant_override("separation", 16)
	confirm.add_child(_offer)
	var preview := TextureRect.new()
	preview.texture = Models.icons.box_truck_icon() if box else vehicle_icon({} if kind == "flatbed" else null)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(108, 98)
	_offer.add_child(preview)
	var col := _column(7)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_offer.add_child(col)
	col.add_child(_h(title))
	col.add_child(_grey(detail))
	var prices := GridContainer.new()
	prices.columns = 5
	prices.add_theme_constant_override("h_separation", 10)
	prices.add_theme_constant_override("v_separation", 4)
	col.add_child(prices)
	prices.add_child(Control.new())
	prices.add_child(_grey(B.t("Item"), 90))
	for heading in [B.t("Costs"), B.t("Available"), B.t("Missing")]:
		_price_cell(prices, heading, true)
	_offer_rows.clear()
	for it in cost:
		prices.add_child(Models.icons._icon_rect(it, 23))
		prices.add_child(_small(B.item_name(it)))
		_price_cell(prices, str(cost[it]))
		_offer_rows[it] = {"cost":cost[it], "have":_price_cell(prices, ""), "gap":_price_cell(prices, "")}
	_refresh_offer()
	confirm.title = B.t("Vehicles")
	confirm.dialog_text = ""
	confirm.reset_size()
	confirm.popup_centered()

var right_col: VBoxContainer
var factory_panel: PanelContainer
var factory_scroll: ScrollContainer
var monitoring: VBoxContainer
var monitor_heading: Button
var monitor_details: VBoxContainer
var monitor_stops: Button
var _monitor_chosen := false
var order_scroll: ScrollContainer
var order_open := false # uppdragstexterna utfällda
var order_btn: Button
var industry_btn: Button
var _order_init := false
var drill_button: Button
var step_button: Button
var step_target := ""
var step_kind := ""
var step_text: RichTextLabel
var side_orders: RichTextLabel
var motor_plan := MotorPlan.new()
const MotorSandbox = preload("res://scripts/motor_sandbox.gd")
var motor_test: MotorSandbox
var probe_plan := ProbePlan.new()
var optics_plan := OpticsPlan.new()
var fuel_plan := FuelPlan.new()
var charge_plan := ChargePlan.new()
var aluminium_plan := AluminiumPlan.new()
var frost_plan := FrostPlan.new()
var assembly_plan := AssemblyPlan.new()
var advisor: Advisor
var notice := preload("res://scripts/advisor_notice.gd").new()
var dock_button: Button

## Första borren hör till världen, även om plåten blev klar inne på
## arbetsbänken. Låt spelaren välja när det är dags att lämna bänken.
func _first_drill() -> bool:
	var s = main.s
	return s.order_idx <= 3 and s.has_unlock("drill") and not s.has_drill() and not s.in_car \
		and main.selected_robot < 0 and main.selected_carrier < 0

func _update_drill_button() -> void:
	var first_box: bool = main.s.has_unlock("floor") and (main.s.phase == "bench" or (main.s.free_copies > 0 and main.tool.kind == "copy"))
	drill_button.visible = not first_box and _first_drill() and main.tool.kind != "drill"
	if not drill_button.visible:
		return
	var bench: bool = main.view == "bench"
	var shortcut: Dictionary = main.tool_rows.shortcut("floor", "drill")
	var label := B.t("Go outside and select drill") if bench else B.t("Select drill")
	if not shortcut.is_empty():
		label += "   ·   " + B.t("Row %d") % (shortcut.row + 1)
		# På bänken är samma tangent kopplad till en annan maskin.
		if not bench:
			label += "   ·   " + B.t("Key %d") % shortcut.key
	var cost: Dictionary = B.LOGISTICS_COST.drill
	var missing := B.missing_text(main.s.payment_missing(cost))
	if not missing.is_empty():
		label += "\n" + missing
	drill_button.text = label
	drill_button.tooltip_text = B.t("Place the drill on ore. Connect its output to a belt.") + "\n" + B.t("Cost") + "   " + B.cost_label(cost)

func _select_first_drill() -> void:
	if not _first_drill():
		return
	if main.view == "bench":
		main.toggle_bench()
	var shortcut: Dictionary = main.tool_rows.shortcut("floor", "drill")
	if not shortcut.is_empty() and shortcut.row != main.tool_rows.index("floor"):
		tool_picker.switch_to(shortcut.row)
	# Fungerar även om spelaren tagit bort alla genvägar till borren.
	main.set_tool({"kind": "drill"})

func _open_order_step() -> void:
	var s = main.s
	var o = s.current_order()
	if o == null:
		if s.industry.get("active", -1) >= 0:
			show_industry(true)
			return
		show_expedition(true)
		return
	if o.item == "motor":
		show_book(true, "motor")
		book_details.scroll_vertical = 0
		if o.kind == "count":
			_open_motor_test()
		return
	match step_kind:
		"research": _focus_research(step_target)
		"map": show_ore(step_target)
		"cargo": show_expedition(true)
		"set", "running", "recipe":
			show_book(true, step_target)
			book_details.scroll_vertical = 0

func show_item_stores(it: String) -> void:
	map_panel.focus_hub(0)
	map_panel.highlight_ore("")
	map_item = it
	show_map(true)

func show_ore(it: String) -> void:
	map_vehicle = 0
	map_panel.hub_id = 0
	map_focus = null
	map_item = ""
	show_map(true)
	map_zoom = main.s.exploration.fits_near(main.s.player, MAP_NEAR)
	map_panel.highlight_ore(it)

func _focus_research(project: String) -> void:
	research_sel = project
	show_research(true)
	if research_cards.has(project):
		_restore_tree.call_deferred(research_scroll, Vector2i(-1, -1), research_cards[project])

## När lasten är klar följer genvägen månfärden och sedan resan som helhet.
func _moon_step(s, tight: bool, _full: bool) -> void:
	var done: bool = not s.first_landing.is_empty()
	var run := Industry.active(s)
	if not run.is_empty():
		var p := Industry.phase(run)
		var stage := B.t("Stage %d of %d") % [run.step + 1, run.phases.size()]
		order_label.text = "[color=#95b8ce]%s   ·   %s[/color]\n[b]%s[/b]" % [B.t("Industry level %d") % s.industry.level, stage, B.t(run.title)]
		for it in p.items:
			order_label.text += "\n" + dot(it) + "  " + B.item_name(it) + "    " + IndustryPanel.goal(run, run.step, it)
		if p.seconds > 0:
			order_label.text += "\n" + _bar(float(run.held) / p.seconds, 145) + "   " + ExpeditionPanel.duration(run.held * B.TPS) + " / " + ExpeditionPanel.duration(p.seconds * B.TPS)
		step_button.hide()
		return
	var headline := B.t("You completed Skala 3D!") if done else B.t("Ten more plates")
	var status := B.t("Your factory on Earth keeps running.") if done else B.t("The lander is on its way.")
	if done and not s.industry.is_empty():
		headline = B.t("Industry level %d") % s.industry.level + "   ·   " + B.t("Free building")
		status = B.t("Pick a project when you are ready.")
	if not done and s.flight != null and s.flight.approach == 0:
		status = B.t("Your apprentice is building a copy.") if not s.flight.built else dot("plat") + " %d / 10" % s.flight.plates(1)
	order_label.text = "[b]%s[/b]\n%s" % [headline, status]
	step_target = "moon"
	step_button.visible = not tight
	var action := B.t("Your journey") if done else B.t("Follow the landing")
	step_text.text = dot("manlandare") + "  [b]" + action + "[/b]  ·  O"
	step_button.tooltip_text = action

func _milestone(goal: Dictionary) -> void:
	step_kind = goal.kind
	step_target = goal.target
	var parts := []
	match step_kind:
		"map":
			parts.append(dot(step_target) + "  " + B.t("Find %s on the map") % B.item_name(step_target).to_lower())
			step_button.tooltip_text = goal.tip
		"running":
			parts.append(dot(step_target) + "  " + B.t("Making the first %s") % B.item_name(step_target).to_lower())
			step_button.tooltip_text = B.t("K: what leads to what")
		"set":
			parts.append("[b]%s[/b] · 1 %s" % [B.t("Goal"), B.item_name(goal.item).to_lower()])
			for it in goal.parts:
				var count: Vector2i = goal.parts[it]
				var color := ProbePlan.GOOD if count.x == count.y else ProbePlan.LOW
				parts.append("%s [color=#%s]%d/%d[/color]" % [dot(it), color.to_html(false), count.x, count.y])
			step_button.tooltip_text = goal.tip
		"cargo":
			if goal.missing.is_empty():
				parts.append(B.t("Loading lander") + "  ·  " + B.t("View cargo"))
				step_button.tooltip_text = B.t("The lander launches automatically when full. Your apprentice will build the first copy on the Moon.")
			else:
				parts.append(B.t("Minute %d · Still needed") % goal.minute)
				for it in goal.missing:
					parts.append("%s %d" % [dot(it), goal.missing[it]])
				step_button.tooltip_text = B.t("Extra deliveries needed to cover the next minute of loading. Open Expedition.")
	step_text.text = "  ".join(parts)

func _order_step(s, o, tight: bool) -> void:
	step_kind = ""
	step_target = ""
	var first_motors: bool = o != null and o.item == "motor" and o.kind == "count"
	step_button.visible = first_motors or (not tight and o != null and (o.item in ["motor", "kretskort", "sondmodul", "manlandare"] or o.kind == "expedition") and s.research_open())
	if not step_button.visible:
		return
	if o.item == "motor":
		step_target = "motor"
		step_text.text = dot("motor") + "  [b]" + (B.t("Try the motor line") if first_motors else B.t("Tips for motor deliveries")) + "[/b]"
		step_button.tooltip_text = B.t("Test a ready-made prototype without changing your factory.") if first_motors else MotorPlan.advice(motor_plan.sample(s))
		return
	var goal := assembly_plan.milestone(s, o)
	if not goal.is_empty() and goal.kind != "research":
		_milestone(goal)
		return
	step_kind = "recipe"
	if o.item == "manlandare" and goal.is_empty():
		step_target = o.item
		step_text.text = dot(o.item) + "  " + B.t("Moon lander") + "  ·  " + B.t("Recipes")
		step_button.tooltip_text = B.t("K: what leads to what")
		return
	var project: String = goal.target if not goal.is_empty() else ProbePlan.next_project(s)
	var parts := []
	if o.item == "kretskort" and project != "ugn":
		step_target = o.item
		parts.append(dot("kretskort") + "  " + B.t("Circuit board") + "  ·  " + B.t("Recipes"))
		step_button.tooltip_text = B.t("K: what leads to what")
	elif project != "":
		step_kind = "research"
		step_target = project
		var r = B.research_def(project)
		var status := B.t("Research")
		if s.research_active == project:
			status = "%d %%" % int(s.research_progress() * 100)
		elif project in s.research_queue:
			status = B.t("Queued · %d") % (s.research_queue.find(project) + 1)
		parts.append("[b]%s[/b] · %s" % [B.t(r.name), status])
		var cost: Dictionary = s.research_cost(project)
		var plan_parts: bool = s.research_state(project) == "open" and (
			(project == "sond" and ProbePlan.preparing(s)) or (project == "navigator" and s.preparing_navigator()))
		var missing := false
		for it in cost:
			var n: int = mini(cost[it], s.research_stock(it, project))
			missing = missing or n < cost[it]
			var color := ProbePlan.GOOD if n >= cost[it] else ProbePlan.LOW
			parts.append("%s [color=#%s]%d/%d[/color]" % [dot(it), color.to_html(false), n, cost[it]])
		step_button.tooltip_text = B.t("Total in the factory, including the workshop. Open Research to see what still needs delivery.")
		if plan_parts and missing:
			step_kind = "recipe"
			step_target = "navigator" if project == "navigator" else o.item
			step_button.tooltip_text = B.t("Compare both lines and open the project when the parts are ready.")
	else:
		step_target = o.item
		probe_plan.sample(s)
		parts.append("[b]%s[/b]" % B.t("Probe line"))
		for it in ProbePlan.PARTS:
			parts.append("%s [color=#%s]%s[/color]" % [dot(it), probe_plan.tint(it).to_html(false), probe_plan.reading(it, true)])
		parts.append("/min")
		step_button.tooltip_text = B.t("Open the probe line to compare production with the order.")
	step_text.text = "  ".join(parts)

## Jämför samma rullande minut som ordern. Tid och takt har var sin mätare.
func _rate_text(o: Dictionary, hold: int, full: bool) -> String:
	var s = main.s
	var d: Dictionary = s.flow_forecast(o, hold)
	var total: int = o.minutes * B.TICKS_PER_MIN
	var left := ExpeditionPanel.duration(maxi(0, total - hold))
	var on_track: bool = d.rate >= o.amount
	var label := B.t("Rate") + " [b]%d/%d[/b] " % [d.rate, o.amount] + _bar(float(d.rate) / o.amount, 64)
	label += "   " + B.t("Time left") + " [b]%s[/b] " % left + _bar(float(hold) / total, 64)
	if s.phase != "floor":
		return label
	var last: Dictionary = s.last_flow_break.get(o.item, {})
	if on_track:
		if d.units > 0:
			var hue := "#ffbc61" if d.seconds <= 5 else "#b8cbd9"
			label += "\n[color=%s]" % hue + B.t("Due at dock in %d s") % d.seconds + "  ·  %s × %d[/color]" % [dot(o.item), d.units]
		else:
			label += "\n[color=#a9d492]" + B.t("Enough delivered to finish.") + "[/color]"
	elif not last.is_empty() and s.tick_n - last.tick < 15 * B.TPS:
		label += "\n[color=#ffbc61]" + B.t("Timer reset after %s at %d/%d") % [ExpeditionPanel.elapsed(last.held), last.rate, o.amount] + "[/color]"
	if full:
		label += "\n[color=#b8cbd9]" + B.t("The last 60 s count. A dip below %d/min resets the timer.") % o.amount + "[/color]"
	return label

static func order_guide(s, o: Dictionary, plan = null) -> String:
	if o.item == "motor" and o.kind == "flow":
		return B.t("The countdown starts when the dock receives %d motors in one minute.") % o.amount
	if o.item == "kretskort" and s.research_is_done("ugn"):
		return B.t("Smelt 2 silicon into 1 wafer and add 2 wire in an assembler. Deliver 10 boards/min to earn 20 boards for research.")
	if o.item == "sondmodul":
		return (ProbePlan.new() if plan == null else plan).guide(s)
	if o.item == "manlandare":
		if not s.has_unlock("kol") or not s.research_is_done("tryck"):
			return B.t("Mine coal or take some from storage. Research Smelter and Pressure vessel (F) for the navigator.")
		if not s.has_unlock("kristall"):
			return B.t("Mine a purple crystal by hand to unlock the Grinder (F). Use the lenses for lasers and navigators.")
		if not s.research_is_done("navigator"):
			return B.t("Research Grinder, Solar panel, Laser and Navigator (F). Assemble a laser, a sensor and a pressure vessel into a navigator.")
		var price: Dictionary = s.research_cost("slutmontering")
		if not s.has_unlock("hall"):
			return B.t("Research Bigger frame I and II, then The Hall (F). Reserve %d probe modules and %d navigators for Final assembly.") % [price.sondmodul, price.navigator]
		if not s.has_unlock("slutmontering"):
			return B.t("Research Final assembly (F) with %d probe modules and %d navigators.") % [price.sondmodul, price.navigator]
	if o.kind == "expedition":
		match s.waiting_for():
			"is":
				return B.t("Mine ice far north of the garage (M). Run a belt from storage to the loading dock. The lander reserves the first 50 ice.")
			"drivcell":
				if not s.has_unlock("savskott"):
					return B.t("Chop a tree by hand for a sapling. Research Cultivation (F) and grow sap bark for fuel cells.")
				if not s.has_unlock("vatska"):
					return B.t("Grow sap bark in planter beds. Make 20 resin from 40 bark and research Liquids (F).")
				return B.t("Extract raw sap from bark and distil it. Fill pressure vessels with biofuel at a bottling plant.")
			"kraftmodul":
				if not s.has_unlock("batteri"):
					return B.t("Find bauxite in the northwest and lithium in the southwest (M). Research Aluminium and Battery logistics (F).")
				return B.t("A power module needs 2 aluminium, 1 circuit board and a charged battery. The charger needs 100 kW.")
	var hint := B.t(o.flavor)
	if o.kind == "flow" and s.has_unlock("lager") and s.flow_hold == 0:
		hint += "\n[color=#81dfcb]" + B.t("Set storage output to %d/min.") % o.amount + "[/color]"
	return hint

func _build_order() -> void:
	right_col = VBoxContainer.new()
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.offset_left = -396
	right_col.offset_right = -16
	right_col.offset_top = 12
	# skulle något ändå bli för brett växer kolumnen inåt, aldrig ut över skärmkanten
	right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_col.add_theme_constant_override("separation", 8)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_col)
	_build_factory_panel()
	var p := _panel()
	var ovb := VBoxContainer.new()
	ovb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ovb.add_theme_constant_override("separation", 6)
	order_label = _rich(356)
	ovb.add_child(order_label)
	side_orders = _rich(356)
	side_orders.meta_clicked.connect(_side_link)
	ovb.add_child(side_orders)
	drill_button = _button("", _select_first_drill)
	drill_button.icon = Models.icons.tool_icon({"kind":"drill"})
	drill_button.add_theme_constant_override("icon_max_width", 30)
	drill_button.add_theme_constant_override("h_separation", 10)
	drill_button.add_theme_font_size_override("font_size", 14)
	drill_button.custom_minimum_size = Vector2(356, 40)
	drill_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	drill_button.hide()
	ovb.add_child(drill_button)
	step_button = _button("", _open_order_step)
	step_button.icon = ui_icon("hoger")
	step_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	step_button.add_theme_constant_override("icon_max_width", 16)
	step_button.custom_minimum_size = Vector2(356, 38)
	step_button.visible = false
	step_text = _rich(0)
	step_text.add_theme_font_size_override("normal_font_size", 14)
	step_text.add_theme_font_size_override("bold_font_size", 14)
	step_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	step_text.offset_left = 10
	step_text.offset_right = -28
	step_text.offset_top = 8
	step_button.add_child(step_text)
	step_text.minimum_size_changed.connect(func():
		step_button.custom_minimum_size.y = maxi(38, step_text.get_content_height() + 16))
	ovb.add_child(step_button)
	assembly_plan.build_strip(self, ovb)
	# rutan visar bara vara, takt och mätare. Uppdragstexten fälls ut med ett klick.
	order_btn = _button("", func():
		order_open = not order_open
		_update_texts(), B.t("Show or hide the mission texts"))
	order_btn.add_theme_font_size_override("font_size", 13)
	order_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 6)
	ovb.add_child(options)
	options.add_child(order_btn)
	industry_btn = _top(B.t("Order book") + "  ·  F4", "flode", show_industry.bind(true), B.t("Industry era"))
	options.add_child(industry_btn)
	dock_button = _top("", "bil", func(): notice.open_dock(), B.t("See what the dock needs now."))
	dock_button.add_theme_font_size_override("font_size", 13)
	options.add_child(dock_button)
	# kameran följer en lärling: ett klick (eller Esc, eller att gå) tar den tillbaka
	watch_btn = _cta("", func():
		if main.is_remote():
			main.stop_remote()
		else:
			main.stop_watch(), B.t("The camera returns to you"), true)
	watch_btn.anchor_left = 0.5
	watch_btn.anchor_right = 0.5
	watch_btn.offset_top = 70
	watch_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	watch_btn.visible = false
	root.add_child(watch_btn)
	order_scroll = ScrollContainer.new()
	order_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	order_scroll.add_child(ovb)
	p.add_child(order_scroll)
	right_col.add_child(p)

## Bevakningen hör till fabriken och finns kvar när spelaren stänger av råden.
func _build_factory_panel() -> void:
	factory_panel = _panel(Color("112e3df7"))
	var style: StyleBoxFlat = factory_panel.get_theme_stylebox("panel")
	style.border_color = Color("39727d")
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	right_col.add_child(factory_panel)
	factory_scroll = _scroll(372)
	factory_panel.add_child(factory_scroll)
	var content := _column(6)
	factory_scroll.add_child(content)
	advisor = Advisor.new()
	advisor.setup(self)
	content.add_child(advisor)
	monitoring = _column(4)
	content.add_child(monitoring)
	var head := HBoxContainer.new()
	monitoring.add_child(head)
	monitor_details = _column(4)
	monitoring.add_child(monitor_details)
	monitor_heading = _top("", "bell", func():
		_monitor_chosen = true
		_expand_monitoring(not monitor_details.visible))
	monitor_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	monitor_heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	monitor_heading.add_theme_font_size_override("font_size", 13)
	monitor_heading.add_theme_color_override("font_color", Color("9dc5da"))
	monitor_heading.add_theme_stylebox_override("normal", _flat(Color.TRANSPARENT, Color.TRANSPARENT, 0, 3))
	monitor_heading.add_theme_stylebox_override("hover", _flat(Color("224655"), Color.TRANSPARENT, 0, 3))
	head.add_child(monitor_heading)
	alert_btn = _top("", "reglage", func():
		var gv = main.world_view
		gv.set_alert_mode(GridView.ALERT_MODES[(GridView.ALERT_MODES.find(gv.alert_mode) + 1) % GridView.ALERT_MODES.size()])
		_trouble_t = 0.0, B.t("Switch how stopped things are marked in the world: symbol, text or nothing"))
	alert_btn.add_theme_font_size_override("font_size", 13)
	alert_btn.hide()
	head.add_child(alert_btn)
	stock_watch.setup(self)
	monitor_details.add_child(stock_watch)
	head.add_child(stock_watch.shortcut)
	var open_map := func(): show_map(true)
	monitor_stops = _top("", "karta", open_map)
	monitor_stops.add_theme_font_size_override("font_size", 13)
	head.add_child(monitor_stops)
	var stops := HBoxContainer.new()
	monitor_details.add_child(stops)
	trouble_btn = _top("", "karta", open_map)
	trouble_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	trouble_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trouble_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for btn in [trouble_btn, monitor_stops]:
		btn.add_theme_color_override("font_color", Color("ffb347"))
		btn.add_theme_color_override("icon_normal_color", Color("ffb347"))
	trouble_btn.hide()
	stops.add_child(trouble_btn)
	issue_btn = _top("", "hoger", func():
		main.watch_trouble()
		_trouble_t = 0.0, B.t("Move the camera to the cause. Walk or press Esc to return."))
	issue_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	issue_btn.add_theme_color_override("font_color", MINT)
	issue_btn.hide()
	stops.add_child(issue_btn)
	_expand_monitoring(true)
	factory_panel.hide()

func _expand_monitoring(expanded: bool) -> void:
	monitor_details.visible = expanded
	monitor_heading.text = B.t("Monitoring").to_upper() + ("  ▴" if expanded else "  ▾")
	monitor_heading.tooltip_text = B.t("Collapse monitoring") if expanded else B.t("Expand monitoring")

func _fit_factory_panel(total: float) -> float:
	monitoring.visible = stock_watch.visible or trouble_btn.visible
	factory_panel.visible = not streamlined() and (advisor.visible or monitoring.visible)
	if not factory_panel.visible:
		return total
	var expand := total >= 430
	if monitoring.visible:
		if not _monitor_chosen and monitor_details.visible != expand:
			_expand_monitoring(expand)
		stock_watch.shortcut.visible = stock_watch.visible and not monitor_details.visible
		monitor_stops.visible = trouble_btn.visible and not monitor_details.visible
		alert_btn.visible = trouble_btn.visible and monitor_details.visible
	if advisor.visible:
		# Samma höjdbudget även om avståndsraden försvinner eller spelaren fäller ihop bevakningen.
		var room := total
		if monitoring.visible:
			room -= 136.0 if expand else 38.0
		advisor.fit_space(room < 300 or (side_orders.visible and room < 456))
	# Även manuellt utfällda råd ska lämna plats åt uppdrag och valt objekt.
	var padding := factory_panel.get_theme_stylebox("panel").get_minimum_size().y + right_col.get_theme_constant("separation")
	var limit := maxf(0, total - padding - minf(total * 0.38, 156.0))
	var height := minf(limit, factory_scroll.get_child(0).get_combined_minimum_size().y)
	factory_scroll.custom_minimum_size.y = height
	return maxf(0, total - height - padding)

## Ge arbetsbänken plats mellan sidopanelerna, men behåll zoom med hjulet.
func bench_space() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var left := 270.0
	var right := vp.x - maxf(412, right_col.size.x + 16) - 10
	return Rect2(left, 74, maxf(240, right - left), maxf(200, vp.y - 236))

func _build_context() -> void:
	context_panel = _panel()
	context_box = VBoxContainer.new()
	context_box.add_theme_constant_override("separation", 6)
	context_box.custom_minimum_size = Vector2(356, 0)
	# panelen rullar när innehållet (till exempel ett långt bibliotek) inte får plats ovanför verktygsraden
	context_scroll = ScrollContainer.new()
	context_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	context_scroll.add_child(context_box)
	context_panel.add_child(context_scroll)
	right_col.add_child(context_panel)
	# Vanliga lager har alltid samma 20 platser. Bygg knapparna en
	# gång och flytta in dem först när ett fordon når ett lager.
	var transfer := _column(6)
	_vehicle_transfer(transfer, null)
	transfer.hide()
	root.add_child(transfer)

var context_scroll: ScrollContainer

## För felsökning (--bredd): skriver ut det i högerkolumnen som är bredare än kolumnen.
func _wide(n: Control, depth: int) -> void:
	if n.get_combined_minimum_size().x > 381.0:
		var t = n.get("text")
		print("BRED ", "  ".repeat(depth), n.get_class(), " ", n.get_combined_minimum_size().x, " ", str(t).left(40) if t != null else "")
		for c in n.get_children():
			if c is Control:
				_wide(c, depth + 1)

func _fit_context() -> void:
	if main.args.has("bredd") and main.frame_n == 30:
		_wide(right_col, 0)
	var want: float = context_box.get_combined_minimum_size().y
	# Lägg sidopanelen under verktygsknapparna när båda inte ryms i bredd.
	var top: Rect2 = top_bar.get_parent().get_global_rect()
	var y := top.end.y + 8.0 if top.end.x + 8 > right_col.position.x else 12.0
	if right_col.offset_top != y:
		right_col.offset_top = y
	# Byggradens verkliga överkant tar hänsyn till skalningen på små skärmar.
	# Lämna 10 px till byggraden och 18 px till panelens övre och undre kant.
	var total := maxf(100.0, floorf(tools_panel.get_global_rect().position.y - y) - 28.0)
	total = _fit_factory_panel(total)
	var reserve := minf(want + 26.0, total * 0.54) if context_panel.visible else 0.0
	# Ritbord, insyn och flöde ska rymmas även med en öppen rådgivare i 720p.
	if context_panel.visible and main.selected_id >= 0 and context_box.has_node("CopyUpdate"):
		reserve = maxf(reserve, minf(minf(196, want + 26.0), total - 88))
	# Ge biblioteket mer plats. Sidouppdragen finns kvar om man rullar i orderpanelen.
	if port_search != null or (hall_picker != null and hall_picker.search.visible) or (main.view == "bench" and Exam.active(main.s)):
		reserve = maxf(reserve, total - maxf(88, order_label.get_combined_minimum_size().y))
	var orders := 0.0 if streamlined() else minf(order_scroll.get_child(0).get_combined_minimum_size().y, total - reserve)
	order_scroll.custom_minimum_size = Vector2(372, orders)
	context_scroll.custom_minimum_size = Vector2(372, minf(want, maxf(0, total - orders - 26)))

func _build_inspector() -> void:
	inspector_panel = _panel()
	inspector_panel.anchor_top = 1.0
	inspector_panel.anchor_bottom = 1.0
	inspector_panel.offset_left = 16
	# ovanför verktygsraden, som kan vara lika bred som fönstret
	inspector_panel.offset_top = -162
	inspector_panel.offset_bottom = -162
	inspector_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	inspector = _rich(260)
	inspector_panel.add_child(inspector)
	root.add_child(inspector_panel)

## Verktygsraden krymps när den är bredare än fönstret, så att alla verktyg syns också sent i spelet.
func _fit_tools() -> void:
	await get_tree().process_frame
	if tools_panel == null or not is_instance_valid(tools_panel):
		return
	# Först nu har behållarna fått sina slutliga mått och sina teckensnitt.
	for r in _tool_rows:
		var row: HBoxContainer = r.labels.values()[0].get_parent()
		row.pivot_offset = row.size * 0.5
		row.scale = Vector2.ONE * minf(1, (r.button.size.x - 6) / maxf(1, row.size.x))
	_place_tools()

func _place_tools() -> void:
	var avail: float = get_viewport().get_visible_rect().size.x - 12.0
	var w: float = tools_panel.get_combined_minimum_size().x
	var h := maxf(76.0 if streamlined() else 138.0, tools_panel.get_combined_minimum_size().y)
	tools_panel.size = Vector2(w, h)
	var left := (root.size.x - w) * 0.5
	if tool_picker.anchor_width > 0 and w < avail:
		left = clampf((root.size.x - tool_picker.anchor_width) * 0.5, 6, root.size.x - w - 6)
	tools_panel.position = Vector2(left, root.size.y - 12.0 - h)
	tools_panel.pivot_offset = Vector2(w / 2.0, tools_panel.size.y)
	var k := minf(1.0, avail / maxf(w, 1.0))
	tools_panel.scale = Vector2(k, k)

func _build_tools() -> void:
	var p := _panel()
	tools_panel = p
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_top = -150
	p.offset_bottom = -12
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var vb := VBoxContainer.new()
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 8)
	tool_picker = ToolPicker.new()
	strip.add_child(tool_picker.setup(self))
	tools_box = HBoxContainer.new()
	tools_box.add_theme_constant_override("separation", 5)
	strip.add_child(tools_box)
	vb.add_child(strip)
	tools_info = Label.new()
	tools_info.add_theme_font_size_override("font_size", 13)
	tools_info.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	tools_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	vb.add_child(footer)
	turn_buttons = HBoxContainer.new()
	turn_buttons.add_child(_top("R", "medurs", func(): main.turn_tool(1), B.t("Rotate clockwise by 90°")))
	turn_buttons.add_child(_top("Shift+R", "moturs", func(): main.turn_tool(-1), B.t("Rotate counterclockwise by 90°")))
	footer.add_child(turn_buttons)
	footer.add_child(tools_info)
	p.add_child(vb)
	root.add_child(p)
	p.minimum_size_changed.connect(_place_tools, CONNECT_DEFERRED)

func _build_messages() -> void:
	msg_box = VBoxContainer.new()
	msg_box.anchor_left = 0.5
	msg_box.anchor_right = 0.5
	msg_box.anchor_top = 1.0
	msg_box.anchor_bottom = 1.0
	msg_box.offset_left = -380
	msg_box.offset_right = 380
	msg_box.offset_bottom = -168
	msg_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(msg_box)

var hint_panel: PanelContainer
var joint_dots: Control
var hint_text: Label
var _pickup := {}

func show_pickup(cell: Vector2i, item: String) -> void:
	var note := B.t("+1 %s  ·  %d in backpack") % [B.item_name(item), main.s.store[item]]
	_pickup = {"cell": cell, "view": main.view, "note": note, "until": Time.get_ticks_msec() + 850}

func _build_hint() -> void:
	joint_dots = Control.new()
	joint_dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	joint_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joint_dots.draw.connect(_draw_contacts)
	root.add_child(joint_dots)
	root.move_child(joint_dots, flow_overlay.get_index() + 1)
	hint_panel = _panel()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_text = Label.new()
	hint_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_text.add_theme_font_size_override("font_size", 14)
	hint_panel.add_child(hint_text)
	hint_panel.visible = false
	root.add_child(hint_panel)

## Samma markering för varje verklig anslutning, också bakom höga maskiner.
func _draw_contacts() -> void:
	if main.preview_power:
		map_panel.power.draw_preview(joint_dots, main)
	for p in main.build_contacts:
		var pt: Vector2 = main.camera.unproject_position(p)
		joint_dots.draw_circle(pt, 6, INK, true, -1, true)
		joint_dots.draw_circle(pt, 4, MINT, true, -1, true)
		joint_dots.draw_circle(pt, 1.7, Color.WHITE, true, -1, true)

func _update_hint() -> void:
	joint_dots.visible = (main.preview_power or not main.build_contacts.is_empty()) and not window_visible() and not menu_visible()
	if joint_dots.visible:
		joint_dots.queue_redraw()
	var planning: bool = main.drag != null and main.drag.kind == "plan"
	if planning and main.hover != null:
		var plan: Dictionary = main.drag.plan
		main.build_error = plan.error != ""
		var cost := B.cost_label(plan.cost) if not plan.cost.is_empty() else B.t("free")
		if main.build_error:
			main.build_hint = plan.error
		elif plan.sites:
			var count := B.t("1 tile") if plan.cells.size() == 1 else B.t("%d tiles") % plan.cells.size()
			main.build_hint = "  ·  ".join([count, cost, B.t("Apprentice builds")])
		elif plan.cells.size() == 1:
			main.build_hint = B.t("1 tile  ·  %s  ·  Release to build") % cost
		else:
			main.build_hint = B.t("%d tiles  ·  %s  ·  Release to build") % [plan.cells.size(), cost]
	if not _pickup.is_empty() and (main.hover != _pickup.cell or main.view != _pickup.view or main.tool.kind != "select" or Time.get_ticks_msec() >= _pickup.until):
		_pickup.clear()
	var label: String = main.build_hint if _pickup.is_empty() else _pickup.note
	hint_panel.visible = label != "" and main.hover != null and (not main.mouse_down or planning or not _pickup.is_empty())
	if not hint_panel.visible:
		return
	var available := maxf(175.0, root.size.x - (48.0 if streamlined() else 770.0))
	if hint_text.text != label or hint_text.get_meta("width", -1.0) != available:
		hint_text.set_meta("width", available)
		hint_text.text = label
		hint_text.autowrap_mode = TextServer.AUTOWRAP_OFF
		hint_text.custom_minimum_size.x = 0
		if hint_text.get_minimum_size().x > available:
			hint_text.custom_minimum_size.x = available
			hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_panel.reset_size()
	hint_text.modulate = Color("ff9989") if main.build_error else (Color("ffbf60") if main.build_risk else MINT)
	var cell: Vector2i = main.hover
	var sz := Game.tool_size(main.tool, main.rot, main.s)
	var pos: Vector2 = main.camera.unproject_position(main._view_origin() + Vector3(cell.x + sz.x * 0.5, 0, cell.y + sz.y * 0.5))
	var w := hint_panel.size.x
	var h := hint_panel.size.y
	var y := pos.y + 42
	if planning and main.drag.plan.cells.size() > 1:
		var prev: Vector2i = main.drag.plan.cells[-2]
		if prev.y > cell.y:
			y = pos.y - h - 54
	var right := root.size.x - 12 if streamlined() and not context_panel.visible else right_col.position.x
	var x := clampf(pos.x - w * 0.5, 16, maxf(16, right - w - 10))
	var over_message := msg_box.visible and msg_box.get_child_count() > 0 and msg_box.get_rect().intersects(Rect2(x, y, w, h).grow(6))
	if over_message or y + h > root.size.y - (100 if streamlined() else 164):
		y = pos.y - h - 54
	# Låt vindkortet ligga bredvid tornet så att både rotor och byggyta syns.
	if main.tool.get("ptype") == "vind" and not main.build_error:
		var gap := 72.0
		if pos.x + gap + w < right - 8:
			x = pos.x + gap
		elif pos.x - gap - w > 16:
			x = pos.x - gap - w
		y = clampf(pos.y - h * 0.5, 72.0, maxf(72, root.size.y - h - (108 if streamlined() else 180)))
	hint_panel.position = Vector2(x, maxf(72, y))

# ---------- Gemensam ram för fabriksfönstren ----------

var shade: ColorRect
var frame: PanelContainer
var nav_scroll: ScrollContainer
var nav: VBoxContainer
var pages: ScrollContainer
var page_title: Label
var page_icon: TextureRect
var page_speed: Button
var page_tabs := {}
var page_keys := {}
var active_page: Control
var page_notice: Button

func _surface(bg: Color, x := 12, y := 10, border := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(bg, border, x, y))
	return p

func _scroll(w := 0, h := 0) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(w, h)
	return sc

func _column(gap := 8) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return col

func _keycap(key: String) -> Label:
	var l := _small(key)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_stylebox_override("normal", _flat(Color("0b1827"), Color("3c5166"), 6, 2))
	l.add_theme_color_override("font_color", Color("dbeaf6"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _build_windows() -> void:
	shade = ColorRect.new()
	shade.color = Color("061321ad")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_force_pass_scroll_events = false
	shade.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			shade.accept_event()
			close_window())
	root.add_child(shade)
	frame = _panel(Color("0c1928"))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.mouse_force_pass_scroll_events = false
	shade.add_child(frame)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	frame.add_child(layout)
	nav_scroll = _scroll(192)
	nav_scroll.size_flags_horizontal = Control.SIZE_FILL
	nav = _column(5)
	nav_scroll.add_child(nav)
	layout.add_child(nav_scroll)
	var brand := _h("  SKALA  3D")
	brand.add_theme_color_override("font_color", ACCENT)
	brand.custom_minimum_size.y = 46
	nav.add_child(brand)
	var area := _surface(Color("142537"), 18, 14)
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(area)
	var body := _column(12)
	area.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	page_icon = TextureRect.new()
	page_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	page_icon.custom_minimum_size = Vector2(30, 30)
	page_icon.modulate = ACCENT
	head.add_child(page_icon)
	page_title = _h("")
	page_title.add_theme_font_size_override("font_size", 24)
	head.add_child(page_title)
	page_notice = _top("", "logg", func(): show_log(true))
	page_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page_notice.add_theme_color_override("font_color", Color("ffb098"))
	page_notice.hide()
	head.add_child(page_notice)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	page_notice.visibility_changed.connect(func(): gap.visible = not page_notice.visible)
	page_speed = _top("", "paus", func(): main.toggle_pause(), B.t("Pause (space)"))
	head.add_child(page_speed)
	var close := _top(B.t("Close") + "   Esc", "stang", close_window, B.t("Close") + "  (Esc)")
	close.custom_minimum_size.y = 36
	close.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(close)
	body.add_child(head)
	var rule := ColorRect.new()
	rule.color = EDGE
	rule.custom_minimum_size.y = 1
	body.add_child(rule)
	pages = _scroll()
	# Den yttre rullningen behövs bara på mycket små skärmar. Rubriken ligger alltid kvar.
	pages.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	pages.resized.connect(_fit_page_content)
	body.add_child(pages)
	var entries := [
		[bag_panel, "vaska", B.t("Backpack"), "Q", show_bag, B.t("Factory")],
		[storage_panel, "lager", B.t("Storage"), "", show_storage],
		[book_panel, "recept", B.t("Recipes"), "K", show_book],
		[research_panel, "forskning", B.t("Research"), "F", show_research],
		[lib_panel, "bibliotek", B.t("Library"), "B", show_library],
		[rob_panel, "larlingar", B.t("Apprentices"), "L", show_robots],
		[production_panel, "produktion", B.t("Production"), "T", show_production, B.t("Overview")],
		[power_panel, "bolt", B.t("Power overview"), "F3", show_power],
		[distribution_panel, "distribution", B.t("Distribution"), "U", show_distribution],
		[expedition_panel, "expedition", B.t("Expedition"), "O", show_expedition],
		[industry_panel, "flode", B.t("Order book"), "F4", show_industry],
		[map_panel, "karta", B.t("Map"), "M", show_map],
		[log_panel, "logg", B.t("Messages"), "J", show_log],
		[net_panel, "nat", B.t("Multiplayer"), "P", show_net],
		[help_panel, "hjalp", B.t("Help"), "H", show_help],
	]
	var tabs := ButtonGroup.new()
	for e in entries:
		if e.size() > 5:
			var group := _group_label("  " + e[5])
			group.custom_minimum_size.y = 32
			nav.add_child(group)
		var panel: Control = e[0]
		panel.hide()
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pages.add_child(panel)
		var open: Callable = e[4]
		if e[3] != "":
			page_keys[OS.find_keycode_from_string(e[3])] = {"panel": panel, "open": open}
		var tab := _top(e[2], e[1], func(): open.call(true), "%s  (%s)" % [e[2], e[3]] if e[3] != "" else e[2])
		tab.toggle_mode = true
		tab.button_group = tabs
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.custom_minimum_size = Vector2(42, 42)
		tab.add_theme_font_size_override("font_size", 15)
		tab.add_theme_constant_override("icon_max_width", 22)
		tab.add_theme_constant_override("h_separation", 9)
		tab.add_theme_stylebox_override("normal", _flat(Color.TRANSPARENT))
		tab.add_theme_stylebox_override("pressed", _flat(Color("604428"), ACCENT))
		tab.add_theme_color_override("icon_pressed_color", ACCENT)
		var key := _keycap(e[3])
		tab.add_child(key)
		key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		key.offset_left = -34
		key.offset_right = -8
		nav.add_child(tab)
		page_tabs[panel] = tab
	_fit_windows()
	_set_window(help_panel, true)

func _fit_windows() -> void:
	if frame == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var compact := vp.x < 1240 or (active_page == storage_panel and vp.x < 1450)
	for c in nav.get_children():
		if c is Button:
			c.custom_minimum_size.y = 38 if vp.y < 780 else 42
			c.text = "" if compact else c.get_meta("caption")
			c.alignment = HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
			c.get_child(0).visible = not compact and c != page_tabs[storage_panel]
		else:
			c.visible = not compact
	nav_scroll.custom_minimum_size.x = 52 if compact else 192
	# Behåll plats för spelvärlden i kanten och använd resten till sidans innehåll.
	var margin := (vp * 0.045).max(Vector2(48, 48))
	frame.size = (vp - margin).floor().min(Vector2(3000, 1720))
	frame.position = ((vp - frame.size) / 2.0).floor()
	var body := frame.size.x - (124 if compact else 264)
	bag_recipes.columns = 2 if body >= 1410 else 1
	var craft_width := clampf(body * 0.5, 870, 1100) if bag_recipes.columns == 2 else 418.0
	bag_recipes.get_parent().custom_minimum_size.x = craft_width
	var columns := clampi(int((body - craft_width - 26) / 94), 4, 12)
	bag_items.custom_minimum_size.x = columns * 94 + 6
	for group in bag_groups:
		group.grid.columns = columns
func window_visible() -> bool:
	return active_page != null

func page_shortcut(k: Key) -> bool:
	var entry = page_keys.get(KEY_H if k == KEY_F1 else k)
	if entry == null:
		return false
	if entry.panel == power_panel and (not main.s.power_required() or main.s.lunar):
		return false
	if entry.panel == distribution_panel and not main.s.has_unlock("barare"):
		return false
	if entry.panel == industry_panel and not Industry.book_available(main.s):
		return false
	if entry.panel == expedition_panel and not main.s.expedition_open():
		return false
	if entry.panel != rob_panel or main.s.has_unlock("robot"):
		entry.open.call(active_page != entry.panel)
		main.play("click", -14.0)
	return true

var _page_fade: Tween

func _set_window(panel: Control, v: bool) -> void:
	if not v:
		if panel == active_page:
			close_window()
		return
	if menu_visible():
		show_menu(false)
	if panel != active_page:
		if active_page == expedition_panel:
			expedition_panel.hide_finale()
		storage_peek.dismiss()
		if active_page == distribution_panel and delivery_page != null:
			delivery_page.close_picker()
		if active_page == storage_panel:
			storage_panel.cancel_name()
		close_motor_test()
		tool_picker.hide()
		get_viewport().gui_release_focus()
		main.cancel_pointer()
		if active_page != null:
			active_page.hide()
		var refit := active_page == storage_panel or panel == storage_panel
		active_page = panel
		if refit:
			_fit_windows()
		page_notice.hide()
		pages.scroll_vertical = 0
		pages.scroll_horizontal = 0
		panel.show()
		shade.show()
		if _page_fade:
			_page_fade.kill()
		# Alla knappar är aktiva direkt, även vid snabba flikbyten.
		_page_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_page_fade.tween_property(panel, "modulate:a", 1.0, 0.11).from(0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for p in page_tabs:
		page_tabs[p].set_pressed_no_signal(p == panel)
	page_tabs[distribution_panel].visible = main.s.has_unlock("barare")
	page_tabs[power_panel].visible = main.s.power_required() and not main.s.lunar
	page_tabs[rob_panel].visible = main.s.has_unlock("robot") or panel == rob_panel
	page_tabs[expedition_panel].visible = main.s.expedition_open()
	page_tabs[industry_panel].visible = Industry.book_available(main.s)
	page_tabs[storage_panel].visible = _selected_depot() != null
	page_title.text = B.t("Production overview") if panel == production_panel else page_tabs[panel].get_meta("caption")
	if panel == expedition_panel:
		page_title.text = B.t("Earth's final order")
	elif panel == industry_panel:
		page_title.text = B.t("Industry era") + "   /   " + B.t("Order book")
	page_icon.texture = page_tabs[panel].icon
	_update_window_speed()

func _update_window_speed() -> void:
	page_speed.text = B.t("Paused") if main.paused else "×%d" % main.speed
	page_speed.icon = ui_icon("spela" if main.paused else "paus")
	page_speed.modulate = ACCENT if main.paused else Color.WHITE

func close_window() -> void:
	if active_page == null:
		return
	storage_peek.dismiss()
	close_motor_test()
	get_viewport().gui_release_focus()
	var storage := active_page == storage_panel
	if active_page == expedition_panel:
		expedition_panel.hide_finale()
	if active_page == distribution_panel and delivery_page != null:
		delivery_page.close_picker()
	active_page.hide()
	active_page = null
	shade.hide()
	if storage:
		storage_panel.cancel_name()
		if _selected_depot() != null:
			main.selected_id = -1
		_fit_windows()
		refresh_context()

var _help_sections := []

func _fit_page_content() -> void:
	var width := pages.size.x
	var height := pages.size.y
	book_scroll.get_parent().custom_minimum_size.x = clampf(width * 0.41, 500, 1010) if width >= 1320 else 244.0
	net_box.custom_minimum_size.x = clampf(width, 800, 1160)
	var roomy := width >= 1320 and height >= 780
	var gap := clampi(floori((height - 540) / 19), 2, 24)
	for section in _help_sections:
		section.add_theme_constant_override("separation", gap)
		for row in section.get_children():
			if row is HBoxContainer:
				var cap: Label = row.get_child(0)
				cap.custom_minimum_size.x = 120 if roomy else 94
				cap.add_theme_font_size_override("font_size", 16 if roomy else 13)
				row.get_child(1).add_theme_font_size_override("font_size", 17 if roomy else 14)

func _help_section(col: VBoxContainer, title: String, entries: Array) -> void:
	var card := _surface(Color("0e1e2e"), 16, 8)
	col.add_child(card)
	var vb := _column(7)
	_help_sections.append(vb)
	card.add_child(vb)
	vb.add_child(_group_label(title))
	for entry in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var cap := _keycap(entry[0])
		cap.custom_minimum_size.x = 94
		row.add_child(cap)
		var lbl := _small(entry[1])
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		vb.add_child(row)

func _build_help() -> void:
	help_panel = PanelContainer.new()
	var vb := _column(8)
	vb.custom_minimum_size.x = 770
	help_panel.add_child(vb)
	var banner := _surface(Color("1d3848"))
	var intro := HBoxContainer.new()
	intro.add_theme_constant_override("separation", 16)
	var msg := _p(B.t("Build a factory on the workbench, seal it and place it in the world. Improve the original to upgrade every copy."))
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_child(msg)
	intro.add_child(_cta(B.t("To the factory"), close_window, "Esc", true))
	banner.add_child(intro)
	vb.add_child(banner)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	vb.add_child(cols)
	var left := _column(12)
	var right := _column(12)
	cols.add_child(left)
	cols.add_child(right)
	_help_section(left, B.t("Move and look"), [
		["W A S D", B.t("Walk. In the car, steer with A and D and reverse with S.")],
		[B.t("Hold left"), B.t("Mine ore or chop down a tree")],
		[B.t("Left click"), B.t("With Select (1), take one item from a belt. Hold for more.")],
		[B.t("Wheel"), B.t("Zoom in or out")],
		["Z / X", B.t("Turn the camera or drag with the middle button")],
		["N", B.t("Face north")], ["G", B.t("Get in or out of the car")]])
	_help_section(left, B.t("Build and edit"), [
		["1 – 9, 0", B.t("Select a tool. Press again to open its group.")],
		[B.t("Shift+wheel"), B.t("Switch tool rows. Right-click a slot to customise it.")],
		["R / Shift+R", B.t("Rotate clockwise or back")],
		[B.t("Right click"), B.t("Demolish. Hold and drag for a row.")], ["Ctrl+Z / Y", B.t("Undo or redo a local build or demolition")],
		["C", B.t("Copy the tool and direction under the pointer")],
		[B.t("Ctrl+drag"), B.t("Plan a belt or pipe around obstacles. Esc cancels.")],
		[B.t("Shift+click"), B.t("Have an apprentice build")]])
	_help_section(right, B.t("Workbench and factory"), [
		["E", B.t("Enter or leave the workbench")],
		["Tab", B.t("Drawing board after the first sealing")],
		["I", B.t("Look inside a container")],
		["V", B.t("Trace a container or pipe network")],
		["T", B.t("Production, use and deliveries over time")],
		["F3", B.t("Power use and supply over time")],
		["U", B.t("Distribution between storages")],
		["O", B.t("Earth's final order")],
		["F2", B.t("Toggle compact interface")],
		["Q / K", B.t("Make items by hand or look up a recipe")],
		["F / B", B.t("Research or open your library")],
		["L / M", B.t("Find apprentices or open the map")]])
	_help_section(right, B.t("Game and menus"), [
		[B.t("Space"), B.t("Pause or resume the factory")],
		["J / P", B.t("Read messages or play together")],
		["H / F1", B.t("Show these shortcuts")],
		["Esc", B.t("Close a window, put away a tool or open the main menu")]])
	var note := _p(B.t("Yellow arrows show the direction of flow. Connect drills and containers to a wind turbine, boiler or power plant with power poles.") + "\n" + B.t("The garage supplies %d kW through a pole within %d tiles of the workshop. You start with five poles and two turbines. Research Wind power (F) for more. Solar panels stop at night.") % [B.GARAGE_KW, B.POWER_WIRE])
	note.modulate = MUTED
	vb.add_child(note)

# ---------- huvudmenyn ----------

var menu_layer: ColorRect
var menu_page: VBoxContainer
var menu_now := ""
var menu_status: Label
var menu_buttons: VBoxContainer
var menu_saves: ScrollContainer
var _confirm_cb := Callable()

func ask(text: String, ok_text: String, cb: Callable) -> void:
	if _offer:
		_offer.hide()
	confirm.get_ok_button().disabled = false
	confirm.title = B.t("Confirm")
	confirm.dialog_text = text
	confirm.ok_button_text = ok_text
	_confirm_cb = cb
	confirm.popup_centered()

func _build_menu() -> void:
	menu_layer = ColorRect.new()
	menu_layer.color = Color("061321ad")
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_force_pass_scroll_events = false
	menu_layer.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			menu_layer.accept_event()
			show_menu(false))
	var p := _panel(Color("0c1928"))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_force_pass_scroll_events = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	menu_buttons = _column(6)
	menu_buttons.custom_minimum_size.x = 244
	hb.add_child(menu_buttons)
	var area := _surface(Color("142537"), 18, 14)
	menu_page = _column(12)
	menu_page.custom_minimum_size = Vector2(488, 404)
	area.add_child(menu_page)
	hb.add_child(area)
	p.add_child(hb)
	center.add_child(p)
	menu_layer.add_child(center)
	menu_layer.hide()
	root.add_child(menu_layer)

func menu_visible() -> bool:
	return menu_layer != null and menu_layer.visible

func show_menu(v: bool, page := "") -> void:
	menu_layer.visible = v
	if v:
		tool_picker.hide()
	else:
		main.return_stamp = 0
	get_viewport().gui_release_focus()
	if v:
		close_window()
		main.cancel_pointer()
		_menu_page(page)

func _has_summary() -> bool:
	return main.net != null and not main.net.active and (main.s.tick_n > 0 or main.s.play_ms > 0 or main.s.phase == "floor")

func _fit_menu() -> void:
	var vp := get_viewport().get_visible_rect().size
	if menu_now == "" and _has_summary():
		menu_page.custom_minimum_size = Vector2(clampf(vp.x * 0.55, 540, 840), clampf(vp.y - 164, 442, 546))
	else:
		menu_page.custom_minimum_size = Vector2(clampf(vp.x * 0.45, 488, 804), 404)
	if menu_saves != null:
		var list_height: float = menu_saves.get_child(0).get_combined_minimum_size().y
		menu_saves.custom_minimum_size.y = clampf(list_height, 300, maxf(300, vp.y - 288))

func _menu_page(page: String) -> void:
	menu_now = page
	menu_saves = null
	for parent in [menu_buttons, menu_page]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var title := _h("  SKALA  3D")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ACCENT)
	title.custom_minimum_size.y = 42
	menu_buttons.add_child(title)
	var items := [
		["spela", B.t("Continue"), func(): show_menu(false), "Esc"],
		["ny", B.t("New game"), _menu_new, ""],
		["ladda", B.t("Load game"), func(): _menu_page("ladda"), ""],
		["spara", B.t("Save game"), func(): _menu_page("spara"), ""],
		["reglage", B.t("Settings"), func(): _menu_page("installningar"), B.t("Sound, picture, advisor and language")],
		["nat", B.t("Play together"), func(): show_net(true), "P"],
		["hjalp", B.t("Help"), func(): show_help(true), "H"],
		["avsluta", B.t("Quit"), func(): main.quit_game(), B.t("The game is saved first") if main.saving else ""],
	]
	if _has_summary():
		items.insert(1, ["produktion", B.t("My factory"), func(): _menu_page(""), ""])
	for it in items:
		var b := _top(it[1], it[0], it[2], it[3])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 40
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_constant_override("h_separation", 10)
		b.toggle_mode = it[0] in ["ladda", "spara", "reglage", "produktion"]
		b.button_pressed = it[0] == {"installningar":"reglage", "":"produktion"}.get(page, page)
		if it[0] == "spela":
			b.add_theme_stylebox_override("normal", _flat(Color("1d4947"), Color("39776e")))
		elif it[0] == "avsluta":
			b.add_theme_color_override("icon_normal_color", DANGER)
		menu_buttons.add_child(b)
	var head := HBoxContainer.new()
	menu_status = _small(B.t("The game stands still while the menu is open.") if not main.net.active else B.t("You are playing together: the game goes on."))
	menu_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_status.modulate = MUTED
	head.add_child(menu_status)
	var close := _top(B.t("Close") + "   Esc", "stang", func(): show_menu(false))
	close.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(close)
	menu_page.add_child(head)
	match page:
		"ladda": _menu_load()
		"spara": _menu_save()
		"installningar": menu_page.add_child(_settings_box())
		_: _menu_front()
	_fit_menu()

func _menu_front() -> void:
	if _has_summary():
		var panel := ReturnPanel.new()
		menu_page.add_child(panel)
		panel.setup(self, main.return_stamp)
		menu_status.text = B.t("Paused") + "  ·  " + (B.t("The game saves automatically every ten seconds and when you quit.") if main.saving else B.t("Autosave is off. Choose Save game to keep a copy before you leave."))
		return
	var s = main.s
	var mins := int(s.play_ms / 60000.0)
	var ord: String = B.t("all orders done") if s.order_idx >= B.ORDERS.size() else B.t("order %d of %d") % [s.order_idx + 1, B.ORDERS.size()]
	var h := _h(B.t("Demo factory") if main.args.has("demo") else B.t("The game in progress"))
	h.add_theme_font_size_override("font_size", 24)
	menu_page.add_child(h)
	menu_page.add_child(_small(B.t("Play time %d h %02d min · %s") % [mins / 60, mins % 60, ord]))
	var o = s.current_order()
	if o != null:
		var card := _surface(Color("0e1e2e"), 14, 14)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(Models.icons._icon_rect(o.item, 56))
		var goal := _column(4)
		goal.add_child(_group_label("Norrsken Rymdteknik"))
		var desc := _p("[b]%s[/b]" % B.t(o.text))
		goal.add_child(desc)
		row.add_child(goal)
		card.add_child(row)
		menu_page.add_child(card)
	var note := _p(B.t("The game saves automatically every ten seconds and when you quit.") if main.saving else B.t("Autosave is off. Choose Save game to keep a copy before you leave."))
	note.modulate = MUTED if main.saving else ACCENT
	menu_page.add_child(note)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 8)
	links.add_child(_top(B.t("Recipes") + "  K", "recept", func(): show_book(true, o.item if o != null else "")))
	links.add_child(_top(B.t("Map") + "  M", "karta", func(): show_map(true)))
	links.add_child(_top(B.t("Messages") + "  J", "logg", func(): show_log(true)))
	menu_page.add_child(links)

func _menu_new() -> void:
	var prompt := B.t("Start a new game?\nWhat you are playing now is put away under Load game.") if main.saving and main.s.play_ms >= 60000 else B.t("Start a new game? Unsaved changes will be lost.")
	ask(prompt, B.t("New game"), func():
		main.new_game()
		show_menu(false))

func _when(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().bias) * 60
	return Time.get_datetime_string_from_unix_time(unix + bias, true).left(16)

func _save_rows(with_load: bool) -> void:
	var saves: Array = main.list_saves()
	if saves.is_empty():
		menu_page.add_child(_p(B.t("[color=#9aa7b5]There are no saved games yet. Save one under Save game.[/color]")))
		return
	menu_saves = _scroll(460, 300)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sv in saves:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := Label.new()
		l.text = sv.name
		l.tooltip_text = sv.name
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_small(_when(sv.time) + " "))
		var path: String = sv.path
		var nm: String = sv.name
		if with_load:
			row.add_child(_button(B.t("Load"), func():
				var r = main.load_save(path)
				if r != null:
					main.err(r)
				else:
					push_message(B.t("Loaded %s.") % nm)
					show_menu(_has_summary())))
		row.add_child(_button(B.t("Remove"), func():
			ask(B.t("Remove the save %s?\nIt cannot be brought back.") % nm, B.t("Remove"), func():
				main.delete_save(path)
				_menu_page(menu_now))))
		vb.add_child(row)
	menu_saves.add_child(vb)
	menu_page.add_child(menu_saves)

func _menu_load() -> void:
	menu_page.add_child(_h(B.t("Load game")))
	menu_page.add_child(_p(B.t("What you are playing now is put away here before another game is loaded.") if main.saving and main.s.play_ms >= 60000 else B.t("Loading another game will discard unsaved changes.")))
	_save_rows(true)

func _menu_save() -> void:
	menu_page.add_child(_h(B.t("Save game")))
	menu_page.add_child(_p(B.t("A copy of the game as it is now. The same name overwrites the old one.")))
	var row := HBoxContainer.new()
	var ed := LineEdit.new()
	ed.text = B.t("Factory ") + main.stamp()
	ed.max_length = 60
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.select_all_on_focus = true
	row.add_child(ed)
	var do_save := func():
		var r = main.save_as(ed.text)
		if r != null:
			main.err(r)
		else:
			push_message(B.t("Saved %s.") % main.save_name(ed.text))
			_menu_page("spara")
			menu_status.text = B.t("Saved %s.") % main.save_name(ed.text)
			menu_status.modulate = MINT
	ed.text_submitted.connect(func(_t): do_save.call())
	row.add_child(_button(B.t("Save"), do_save))
	menu_page.add_child(row)
	_save_rows(false)

## Ljud och bild, på sidan Inställningar i menyn.
func _settings_box() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.add_child(_h(B.t("Sound")))
	var au = main.audio
	for bus in au.BUSES:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = B.t(BUS_NAMES.get(bus, bus))
		l.custom_minimum_size = Vector2(80, 0)
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = au.vol.get(bus, 0.7)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.focus_mode = Control.FOCUS_NONE
		var b: String = bus
		var percent := _small("%d %%" % roundi(100 * sl.value))
		percent.custom_minimum_size.x = 52
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.value_changed.connect(func(v):
			au.set_volume(b, v)
			percent.text = "%d %%" % roundi(100 * v))
		row.add_child(sl)
		row.add_child(percent)
		vb.add_child(row)
	var mute := CheckBox.new()
	mute.text = B.t("Turn off all sound")
	mute.button_pressed = au.muted
	mute.focus_mode = Control.FOCUS_NONE
	mute.toggled.connect(func(_on): au.toggle_mute())
	vb.add_child(mute)
	vb.add_child(_h(B.t("Picture")))
	var dygn := CheckBox.new()
	dygn.text = B.t("Day and night lighting (solar power always follows the clock)")
	dygn.button_pressed = main.daylight.enabled
	dygn.focus_mode = Control.FOCUS_NONE
	dygn.toggled.connect(func(on): main.daylight.set_enabled(on))
	vb.add_child(dygn)
	vb.add_child(_h(B.t("Advisor")))
	var advice := CheckBox.new()
	advice.name = "AdvisorToggle"
	advice.text = B.t("Show tips in the order panel")
	advice.button_pressed = main.advisor_on
	advice.focus_mode = Control.FOCUS_NONE
	advice.toggled.connect(main.set_advisor)
	vb.add_child(advice)
	vb.add_child(_h(B.t("Language")))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	var langs := ButtonGroup.new()
	for l in B.LANG_NAMES:
		var code: String = l
		var lb := _button(B.LANG_NAMES[l], func(): main.set_language(code), "")
		lb.toggle_mode = true
		lb.button_group = langs
		lb.button_pressed = l == B.lang
		lrow.add_child(lb)
	vb.add_child(lrow)
	return vb

func _build_preview() -> void:
	preview_panel = ColorRect.new()
	preview_panel.color = Color("061321bf")
	preview_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_panel.mouse_force_pass_scroll_events = false
	preview_panel.z_index = 20
	preview_panel.hide()
	root.add_child(preview_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_panel.add_child(center)
	_preview_card = _surface(Color("102335"), 18, 16, EDGE)
	center.add_child(_preview_card)

func _fit_preview() -> void:
	_preview_card.custom_minimum_size = Vector2(510,170) if _measure_bar else (root.size - Vector2(56,60)).min(Vector2(1280,860))

func _present_preview() -> void:
	_fit_preview()
	root.get_viewport().gui_release_focus()
	preview_panel.move_to_front()
	preview_panel.show()

func measure_preview() -> void:
	hide_preview()
	var col := _column(10)
	_preview_card.add_child(col)
	col.add_child(_h(B.t("Testing design and halls")))
	_measure_bar = ProgressBar.new()
	_measure_bar.custom_minimum_size.y = 25
	col.add_child(_measure_bar)
	col.add_child(_small(B.t("The factory keeps its current designs during the test.")))
	col.add_child(_button(B.t("Cancel") + "   Esc", func(): main.resolve_preview("cancel")))
	_present_preview()

func measure_progress(value: float) -> void:
	if _measure_bar:
		_measure_bar.value = value * 100

# ---------- ryggsäcken (Q) ----------

const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
var bag_panel: PanelContainer
var bag_body: VBoxContainer
var bag_tabs: HBoxContainer
var bag_toggle: Button
var pack_toggle: Button
var pack_page := preload("res://scripts/pack_panel.gd").new()
var bag_slots := {} # vara -> {"panel", "count", "tip"}
var bag_items: ScrollContainer
var bag_groups := [] # {"label", "grid", "items"}: gruppens rubrik och rutnät, för att dölja tomma grupper
var bag_craft := {} # recept -> {"bar", "label"}
var bag_foot: Label

## Ikon för en vara (ritas av scripts/icons.gd).
func item_icon(it: String) -> Texture2D:
	return Models.icons.item_icon(it)

func uses_of(it: String) -> Array:
	var out := []
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		var nm: String = B.item_name(r.output).to_lower()
		if r.inputs.has(it) and recipe_known(rid) and not out.has(nm):
			out.append(nm)
	if it == "plat" or it == "trad":
		out.append(B.t("building machines, belts and containers"))
	return out

var bag_empty: RichTextLabel
var bag_summary: Label
var bag_recipes: GridContainer

func pack_icon() -> Texture2D:
	return Models.icons.model_icon("supply_pack", "", 138.0, 144, main.deliveries.preview.bind("pack"))

func pack_button() -> Button:
	var btn := _button(B.t("Supply van"),show_pack,B.t("Standing needs") + " · Q")
	btn.icon = pack_icon()
	btn.add_theme_constant_override("icon_max_width", 30)
	return btn

func _build_bag() -> void:
	bag_panel = PanelContainer.new()
	var outer := _column(10)
	bag_panel.add_child(outer)
	bag_tabs = HBoxContainer.new()
	outer.add_child(bag_tabs)
	bag_toggle = _button(B.t("Backpack"),show_bag.bind(true))
	bag_toggle.icon = ui_icon("vaska")
	bag_toggle.add_theme_constant_override("icon_max_width", 22)
	pack_toggle = pack_button()
	for btn in [bag_toggle,pack_toggle]:
		btn.toggle_mode = true
		bag_tabs.add_child(btn)
	outer.add_child(pack_page)
	pack_page.setup(self)
	pack_page.hide()
	var vb := _column(10)
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_body = vb
	outer.add_child(vb)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(cols)
	var left := _column(10)
	cols.add_child(left)
	bag_summary = _h("")
	left.add_child(bag_summary)
	bag_items = _scroll(476, 300)
	left.add_child(bag_items)
	var shelf := _column(8)
	bag_items.add_child(shelf)
	bag_empty = _p(B.t("Your backpack is empty. Hold the left mouse button over ore or a tree to gather materials."))
	shelf.add_child(bag_empty)
	for g in B.ITEM_GROUPS:
		var gl := _group_label(B.t(g[0]))
		shelf.add_child(gl)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		bag_groups.append({"label": gl, "grid": grid, "items": g[1]})
		shelf.add_child(grid)
		for it in g[1]:
			var item: String = it
			var slot := _surface(Color("20364a"), 4, 5, Color("344e63"))
			slot.custom_minimum_size = Vector2(88, 98)
			slot.gui_input.connect(func(ev):
				if not (ev is InputEventMouseButton and ev.pressed):
					return
				if ev.button_index == MOUSE_BUTTON_RIGHT:
					main.play("click", -14.0)
					show_book(true, item)
				elif ev.button_index == MOUSE_BUTTON_LEFT and B.HAND_RECIPES.has(item) and main.s.hand_unlocked(item):
					main.play("click", -14.0)
					main.act("queue_craft", [item, 5])
					_update_bag())
			var sv := _column(0)
			sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var icon: TextureRect = Models.icons._icon_rect(it, 48)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_child(icon)
			var nl := _small(B.item_name(it))
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.add_theme_font_size_override("font_size", 12)
			nl.add_theme_color_override("font_color", Color("c3d6e8"))
			sv.add_child(nl)
			var cl := _h("")
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sv.add_child(cl)
			slot.add_child(sv)
			grid.add_child(slot)
			bag_slots[it] = {"panel": slot, "count": cl}
	var right := _column(10)
	right.size_flags_horizontal = Control.SIZE_FILL
	cols.add_child(right)
	right.add_child(_h(B.t("Craft by hand")))
	var craft := _scroll(418, 300)
	right.add_child(craft)
	bag_recipes = GridContainer.new()
	bag_recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_recipes.add_theme_constant_override("h_separation", 10)
	bag_recipes.add_theme_constant_override("v_separation", 6)
	craft.add_child(bag_recipes)
	for r0 in B.HAND_RECIPES:
		var rd: Dictionary = B.RECIPES[r0]
		var card := _surface(Color("0e1e2e"), 10, 7)
		var lines := _column(3)
		card.add_child(lines)
		var title := HBoxContainer.new()
		title.add_child(_small(B.item_name(r0)))
		var ql := _small("")
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_child(ql)
		lines.add_child(title)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var rr: HBoxContainer = Models.icons.recipe_row(r0, 25, 14)
		rr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(rr)
		var tip := B.t("%s: %s gives %d in %d s") % [B.item_name(r0), recipe_text(r0), rd.count, rd.seconds]
		var five := _button("+5", func(): main.act("queue_craft", [r0, 5]), tip)
		var all := _button(B.t("Max"), func(): main.act("queue_craft", [r0, 9999]), tip)
		row.add_child(five)
		row.add_child(all)
		var stop := _top("", "stang", func(): main.act("clear_craft", [r0]), B.t("Cancel: empty the queue for %s. No material is lost.") % B.item_name(r0).to_lower())
		row.add_child(stop)
		lines.add_child(row)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 5
		bar.show_percentage = false
		bar.max_value = 1.0
		lines.add_child(bar)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bag_recipes.add_child(card)
		bag_craft[r0] = {"bar": bar, "label": ql, "row": card, "stop": stop, "five": five, "all": all, "tip": tip}
	bag_foot = _small("")
	bag_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag_foot.modulate = MUTED
	vb.add_child(bag_foot)

## Fönstret som är öppet, eller "".
func open_window() -> String:
	var names := {"ryggsäck": bag_panel, "forskning": research_panel, "bibliotek": lib_panel, "lärlingar": rob_panel, "logg": log_panel, "karta": map_panel, "recept": book_panel, "nät": net_panel, "hjälp": help_panel, "produktion": production_panel, "el": power_panel, "distribution": distribution_panel, "lager": storage_panel, "expedition": expedition_panel}
	var out := []
	for k in names:
		if names[k] != null and names[k].visible:
			out.append(k)
	return ",".join(out)

func show_industry(v: bool) -> void:
	if v and not Industry.book_available(main.s):
		return
	_set_window(industry_panel, v)
	if v:
		industry_panel.refresh(true)

func show_expedition(v: bool) -> void:
	if v and not main.s.expedition_open():
		return
	_set_window(expedition_panel, v)
	if v:
		expedition_panel.refresh()

func show_power(v: bool) -> void:
	_set_window(power_panel, v)
	if v:
		power_panel.refresh(true)

func show_production(v: bool) -> void:
	_set_window(production_panel, v)
	if v:
		production_panel.refresh(true)

func show_pack() -> void:
	if not main.s.has_unlock("barare"):
		if main.s.research_open():
			_focus_research("barare")
		return
	_set_window(bag_panel,true)
	bag_body.hide()
	pack_page.show()
	pack_page.refresh(true)
	_update_bag()

func show_bag(v: bool) -> void:
	_set_window(bag_panel, v)
	if v:
		pack_page.hide()
		bag_body.show()
		_update_bag()

func bag_visible() -> bool:
	return bag_panel.visible

func _update_bag() -> void:
	var s = main.s
	var unlocked: bool = s.has_unlock("barare")
	bag_tabs.visible = unlocked or s.research_open()
	pack_toggle.text = B.t("Supply van") if unlocked else B.t("Supply van  ·  Research")
	pack_toggle.tooltip_text = B.t("Standing needs") + " · Q" if unlocked else B.t("Show Carrier + van in the research tree.")
	bag_toggle.set_pressed_no_signal(bag_body.visible)
	pack_toggle.set_pressed_no_signal(pack_page.visible)
	if pack_page.visible:
		pack_page.refresh()
		return
	var count := 0
	for it in bag_slots:
		var n: int = int(s.store.get(it, 0))
		var sl: Dictionary = bag_slots[it]
		if sl.get("n") != n:
			sl.n = n
			sl.count.text = str(n)
			sl.count.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4) if n >= B.BAG_CAP else Color(1, 1, 1))
		# bara det man har (eller just förädlar) visas: färre symboler att leta bland
		sl.panel.visible = n > 0 or int(s.craft.get(it, 0)) > 0
		if not sl.panel.visible:
			continue
		count += 1
		var can: bool = B.HAND_RECIPES.has(it) and s.hand_unlocked(it)
		sl.panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW
		if sl.get("world") != s.get_instance_id() or sl.get("stamp") != s.item_stamp():
			sl.world = s.get_instance_id()
			sl.stamp = s.item_stamp()
			var uses := uses_of(it)
			sl.tip = B.item_name(it)
			if not uses.is_empty():
				sl.tip += B.t("\nUsed for: ") + ", ".join(uses)
			sl.tip += B.t("\nRight click to look up this item.")
		sl.panel.tooltip_text = sl.tip + (B.t("\nClick: put 5 in the by-hand queue.") if can else "")
		sl.panel.modulate = Color(1, 1, 1, 1) if n > 0 else Color(1, 1, 1, 0.38)
	for grp in bag_groups:
		var has_any: bool = grp.items.any(func(it2): return int(s.store.get(it2, 0)) > 0 or int(s.craft.get(it2, 0)) > 0)
		grp.label.visible = has_any
		grp.grid.visible = has_any
	var active := ""
	for k in s.HAND_RECIPES:
		if int(s.craft.get(k, 0)) > 0:
			active = k
			break
	for k in bag_craft:
		bag_craft[k].row.visible = s.hand_unlocked(k)
		if not bag_craft[k].row.visible:
			continue
		var q: int = int(s.craft.get(k, 0))
		bag_craft[k].bar.value = float(s.craft_prog) / float(s.craft_ticks(k)) if k == active else 0.0
		var supply: Dictionary = s.hand_supply(k)
		var available: int = supply.batches
		var ui: Dictionary = bag_craft[k]
		var missing := available <= 0
		var parts := B.cost_label(supply.missing) if missing else ""
		var hint: String = B.t("Missing from backpack · %s") % parts if missing else ui.tip
		for btn in [ui.five, ui.all]:
			btn.disabled = missing
			btn.tooltip_text = hint
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if missing else Control.CURSOR_POINTING_HAND
		if q > 0:
			ui.label.text = B.t("%d left") % (q * int(B.RECIPES[k].count))
		elif missing:
			ui.label.text = B.t("Needs %s") % parts
		else:
			ui.label.text = B.t("One batch available") if available == 1 else B.t("%d batches available") % available
		ui.label.modulate = MINT if q > 0 else Color("ffc478") if missing else MUTED
		ui.stop.disabled = q <= 0
		ui.stop.mouse_default_cursor_shape = Control.CURSOR_ARROW if q <= 0 else Control.CURSOR_POINTING_HAND
		ui.bar.visible = q > 0
	bag_empty.visible = count == 0
	bag_summary.text = B.t("Inventory  ·  %d of %d types") % [count, s.item_catalog().size()]
	bag_foot.text = B.t("Right click an item for recipes. Up to %d of each item. Orange means full. Buildings also use nearby storage.") % B.BAG_CAP
	bag_foot.tooltip_text = B.t("Mined by hand: %d ore · plate and wire pay for builds · new hand recipes come when the machine or recipe is unlocked · Q opens and closes") % s.mined_total

# ---------- forskning (F) ----------

var research_panel: PanelContainer
var research_box: VBoxContainer
var research_key := ""
var research_cards := {}
var research_detail: PanelContainer
var research_displayed := ""
var research_start = null
var research_bar: ProgressBar
var research_paid_label: RichTextLabel
var idea_progress: Label

func _build_research() -> void:
	research_panel = PanelContainer.new()
	research_box = VBoxContainer.new()
	research_box.add_theme_constant_override("separation", 10)
	research_panel.add_child(research_box)

# ---------- lärlingsfönstret: vad var och en gör och var den är ----------

const ApprenticePanel = preload("res://scripts/apprentice_panel.gd")
var rob_panel: ApprenticePanel
var robots_btn: Button
var watch_btn: Button

func _build_robots() -> void:
	rob_panel = ApprenticePanel.new()
	rob_panel.setup(self)

func show_robots(v: bool) -> void:
	_set_window(rob_panel, v)
	if v:
		rob_panel.refresh(0.0)

func robots_visible() -> bool:
	return rob_panel != null and rob_panel.visible

static func _builder_chore(s, r: Dictionary) -> String:
	var paused = s.chore_by_id(r.paused_chore) if r.has("paused_chore") else null
	return B.t("Paused · %s") % B.tname(paused.name) if paused != null else B.t("No chore (builds build sites)")

## En rad per lärling i nummerordning: {id, name, chore, doing, carry, where, bad, free}.
## `states` är texterna för lärlingens tillstånd, `from` platsen avståndet räknas från.
static func robot_activity(r: Dictionary, states: Dictionary) -> String:
	if r.state == "idle":
		if r.chore != "":
			return B.t("Starting up")
		if r.has("paused_chore"):
			return B.t("Ready to build or deliver")
	return B.t(states.get(r.state, str(r.state)))

static func robot_rows(s, from: Vector2, states: Dictionary) -> Array:
	var out := []
	for r in s.robots:
		var ch = s.chore_by_id(r.chore) if r.chore != "" else null
		var bad := Game.robot_stuck(r)
		var doing := robot_activity(r, states)
		if ch == null and r.state == "idle":
			doing = B.t("idle, waiting for a build site") if s.sites.is_empty() else B.t("idle, on its way to a build site")
		elif ch == null and r.state == "nomat":
			doing = B.t("Missing in storage · %s") % Game.cost_text(r.shortage.items) if r.has("shortage") else B.t("Waiting for building materials")
		var parts := []
		var carry: Dictionary = r.get("carry", {})
		for it in carry:
			if int(carry[it]) > 0:
				parts.append("%d %s" % [int(carry[it]), B.item_name(it).to_lower()])
		var where: String = Game.trouble_where([{"x": r.x, "y": r.y}], from)
		out.append({"id": int(r.id), "name": B.t("Apprentice %d") % int(r.id), "chore": B.tname(ch.name) if ch != null else _builder_chore(s, r),
			"doing": doing, "carry": ", ".join(parts), "where": where if where != "" else B.t("right here"), "bad": bad, "free": ch == null})
	out.sort_custom(func(a, b): return a.id < b.id)
	return out

static func robot_row_text(row: Dictionary) -> String:
	var t := "[b]%s[/b]  ·  %s\n" % [row.name, row.chore]
	t += ("[color=#ff9a7a][b]%s[/b][/color]" if row.bad else "[color=#cfe8ff]%s[/color]") % row.doing
	if row.carry != "":
		t += B.t("  ·  carrying %s") % row.carry
	return t + B.t("  ·  [color=#aaaaaa]%s[/color]") % row.where

func _update_watch() -> void:
	var s = main.s
	robots_btn.visible = s.has_unlock("robot")
	if main.is_remote():
		watch_btn.visible = true
		var rc: Vector2 = main.remote_cam
		var rx := floori(rc.x)
		var ry := floori(rc.y)
		var t: String
		if s.in_relay(rx, ry):
			t = B.t("Remote view · WASD pan · back to me (Esc)")
		elif s.relay_dark_covering(rx, ry) != null:
			t = B.t("Remote view · relay has no power · back to me (Esc)")
		else:
			t = B.t("Remote view · outside relay coverage · back to me (Esc)")
		if watch_btn.text != t:
			watch_btn.text = t
		return
	if not main.issue_focus.is_empty():
		watch_btn.visible = true
		watch_btn.text = B.t("Following carrier %d · back to me (Esc)") % main.issue_focus.carrier if main.issue_focus.has("carrier") else B.t("Back to me (Esc)")
		if main.issue_focus.has("courier"):
			var v = Game.Distribution.vehicle(main.s,main.issue_focus.courier)
			if v != null:
				watch_btn.text = "%s %d · %s" % [Game.Distribution.label(v.kind),v.id,B.t("Back to me (Esc)")]
		return
	var on: bool = main.watch_robot >= 0
	watch_btn.visible = on
	if on:
		var t := B.t("Following apprentice %d · back to me (Esc)") % main.watch_robot
		if watch_btn.text != t:
			watch_btn.text = t

# ---------- biblioteksfönstret: containrar, hallar och mallar i ett rutnät ----------

var lib_panel: PanelContainer
var lib_box: VBoxContainer
var lib_tab := "alla"
var lib_key := "-"
var lib_picker: HallPicker
var _lib_state := {}
var _lib_details: VBoxContainer
var _lib_current := ""
var _lib_world := 0
const FreightPanel = preload("res://scripts/freight_panel.gd")
const DeliveryPanel = preload("res://scripts/delivery_panel.gd")
var delivery_page: DeliveryPanel

## Behåll vald depå, kartläge och en påbörjad förbindelse vid sidbyte.
## En direktlänk från ett lager eller fordon ska däremot visa just det lagret.
func show_distribution(v: bool, depot := 0, link := false, vehicle := 0) -> void:
	if v and not main.s.has_unlock("barare"):
		return
	if v and (delivery_page == null or depot > 0):
		_clear_distribution()
		delivery_page = DeliveryPanel.new()
		distribution_panel.add_child(delivery_page)
		delivery_page.setup(self, depot, link)
		if vehicle > 0:
			delivery_page.focus_vehicle(vehicle)
	_set_window(distribution_panel, v)

func _clear_distribution() -> void:
	if delivery_page != null:
		delivery_page.close_picker()
		distribution_panel.remove_child(delivery_page)
		delivery_page.queue_free()
		delivery_page = null

const BuildCatalog = preload("res://scripts/build_catalog.gd")
const LIB_TABS := [["alla", "Designs"], ["build", "Build catalogue"], ["container", "Containers"], ["hall", "Halls"], ["mall", "Templates"], ["linje", "Lines"], ["updates", "Updates"]]
var line_id := 0
var line_page: FreightPanel
var map_lines: Button
var _freight_marks := {}

var line_focus := 0

func show_lines(id := 0, vehicle := 0) -> void:
	line_focus = vehicle
	lib_tab = "linje"
	if id > 0:
		line_id = id
	show_library(true)

func show_freight_stop(cell: Vector2i) -> void:
	close_window()
	end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.set_tool({"kind": "select"})
	var e = main.s._depot_at(cell.x, cell.y)
	main.selected_id = e.id if e != null else -1
	main.selected_robot = -1
	main.selected_carrier = -1
	main.focus_issue({"kind": "freight", "id": main.selected_id, "x": cell.x + 0.5, "y": cell.y + 0.5})

func terminal_updated() -> void:
	if library_visible() and is_instance_valid(line_page) and line_page.active >= 0:
		var i := line_page.active
		line_page.active = -1
		line_page.select_stop(i)

func _build_library() -> void:
	lib_panel = PanelContainer.new()
	lib_box = VBoxContainer.new()
	lib_box.add_theme_constant_override("separation", 10)
	lib_panel.add_child(lib_box)

func show_updates(mid := "", selected := -1) -> void:
	_update_scope = mid
	_update_chosen = selected
	lib_tab = "updates"
	show_library(true)

func show_library(v: bool, build_part := "") -> void:
	_set_window(lib_panel, v)
	if v:
		if build_part != "" or (lib_tab == "alla" and main.s.library.is_empty() and main.s.templates.is_empty()):
			lib_tab = "build"
		lib_key = "-"
		_update_library(build_part)

func library_visible() -> bool:
	return lib_panel != null and lib_panel.visible

## Det som ska visas under fliken: [["modul", m] eller ["mall", m], ...].
static func library_entries(s, tab: String) -> Array:
	if tab == "build":
		return BuildCatalog.entries(s)
	var out := []
	for m in s.library:
		var hall: bool = int(m.versions[-1].get("level", 1)) >= 2
		if tab == "alla" or (tab == "hall" and hall) or (tab == "container" and not hall):
			out.append(["modul", m])
	if tab == "alla" or tab == "mall":
		for m in s.templates:
			out.append(["mall", m])
	return out

func _update_library(build_part := "") -> void:
	var s = main.s
	var vp: Vector2 = root.get_viewport_rect().size if root.is_inside_tree() else Vector2(1600, 900)
	if lib_tab == "linje" and not s.has_unlock("barare"):
		lib_tab = "alla"
	var key := "%s|%s|%d|%d|%d|%s|%s|%d" % [lib_tab, str(s.library.map(func(m): return [m.id, m.name, m.versions.size()])), s.templates.size(), s.free_copies,
		s.containers().size(), main.view, str(main.tool.get("tid", "")) + str(main.tool.get("module_id", "")), s.unlocks.size()]
	key += "|%d|%d" % [s.lines.size(), s.get_instance_id()]
	if lib_tab == "updates":
		key = "%s|%s|%d|%d|%d|%d" % [lib_tab, _update_scope, s.get_instance_id(), s.library.size(), s.lines.size(), s.unlocks.size()]
	elif lib_tab != "linje":
		key += "|%s|%s" % [vp.x < 1320, vp.y >= 800]
	if lib_tab == "linje":
		key += "|%s|%d|%s" % [s.in_car, s.car_no, main.route_rec != null]
		key += "|%d|%d|%d|%d" % [s.get_instance_id(), s.world.rev, hash(s.lines.map(func(l): return [l.id, l.rev])), hash(s.carriers.map(func(c): return [c.id, c.line]))]
	elif lib_tab == "build":
		key += "|%s|%d|%d|%s|%s" % [s.phase, s.item_stamp(), s.bench_level(), s.power_kit, Exam.active(s)]
	if key == lib_key:
		if lib_tab == "build" and _lib_details.get_child_count() > 0:
			_lib_details.get_child(0).refresh_stock()
		return
	lib_key = key
	if _lib_world != s.get_instance_id():
		_lib_state.clear()
		_lib_world = s.get_instance_id()
	elif lib_picker != null:
		_lib_state[_lib_current] = {"query": lib_picker.search.text, "active": lib_picker.active,
			"category": lib_picker.category, "ready_only": lib_picker.ready_only}
	_lib_current = lib_tab
	lib_picker = null
	_lib_details = null
	line_page = null
	for c in lib_box.get_children():
		lib_box.remove_child(c)
		c.queue_free()
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 5)
	head.add_theme_constant_override("v_separation", 5)
	var tabs := ButtonGroup.new()
	for tb0 in LIB_TABS:
		var tb := [tb0[0], B.t(tb0[1])]
		var id: String = tb[0]
		if id == "linje" and not s.has_unlock("barare"):
			continue
		var n: int = s.lines.size() if id == "linje" else 0 if id == "build" else library_entries(s, id).size()
		if id == "mall" and not s.has_unlock("mall"):
			continue
		var b := _button(tb[1] if id in ["updates", "build"] else "%s (%d)" % [tb[1], n], func():
			lib_tab = id
			_update_scope = ""
			_update_library())
		b.name = "LibraryTab_" + id
		b.toggle_mode = true
		b.button_group = tabs
		b.button_pressed = lib_tab == id
		head.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	if s.has_unlock("mall") and main.view == "floor" and lib_tab not in ["linje", "updates", "build"]:
		head.add_child(_cta(B.t("New template") if vp.x < 1320 else B.t("New template: mark area"), func():
			show_library(false)
			main.set_tool({"kind": "mall"}), B.t("Drag over what you want to save as a template")))
	lib_box.add_child(head)
	if lib_tab == "updates":
		var tracker := UpgradePanel.new(self)
		tracker.name = "UpgradeList"
		lib_box.add_child(tracker)
		tracker.dashboard(_update_scope if s.get_module(_update_scope) != null else "", _update_chosen)
		_update_chosen = -1
		return
	if lib_tab == "linje":
		if s.lines.is_empty():
			lib_box.add_child(_h(B.t("Record your first line")))
			lib_box.add_child(_p(B.t("Get in a flatbed or box truck (G), record a route and move goods between two storages. Your line will appear here.")))
			return
		var entry = s.line_by_id(line_id)
		if entry == null:
			entry = s.lines[0]
			line_id = entry.id
		line_page = FreightPanel.new()
		lib_box.add_child(line_page)
		line_page.setup(self, entry, line_focus)
		return
	var entries := library_entries(s, lib_tab)
	if entries.is_empty():
		lib_box.add_child(_p(B.t("[color=#aaaaaa]Nothing here yet. Seal a bench to get a container, and mark an area in the world to get a template.[/color]")))
		return
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lib_box.add_child(body)
	# Direktlänkar ur receptboken ska synas även efter en tidigare filtrering.
	var state: Dictionary = _lib_state.get(lib_tab, {}) if build_part == "" else {"active":build_part}
	lib_picker = HallPicker.new()
	lib_picker.category = state.get("category", "")
	lib_picker.ready_only = state.get("ready_only", false)
	lib_picker.custom_minimum_size.x = 390
	lib_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Få ritningar ger mer plats åt planen. Filtrering ändrar inte fördelningen.
	lib_picker.size_flags_stretch_ratio = 0.85 if entries.size() < 8 and lib_tab != "mall" else 1.15
	body.add_child(lib_picker)
	lib_picker.setup_library(self, entries, state.get("query", ""), state.get("active", ""))
	if lib_tab == "mall":
		lib_picker.search.placeholder_text = B.t("Name")
		lib_picker.search.tooltip_text = B.t("Name") + "  (Ctrl+F)"
	var side := _scroll(372, 160)
	body.add_child(side)
	_lib_details = _column(10)
	_lib_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_lib_details)
	lib_picker.selected.connect(_show_library_selection)
	_show_library_selection(lib_picker.active)

## En detaljpanel i stället för att bygga alla recept och knappar på nytt vid varje sökning.
func _show_library_selection(id: String) -> void:
	for child in _lib_details.get_children():
		_lib_details.remove_child(child)
		child.queue_free()
	if id == "":
		return
	if lib_tab == "build":
		var detail := BuildCatalog.new()
		_lib_details.add_child(detail)
		detail.setup(self, lib_picker.parts[id])
		_lib_details.get_parent().scroll_vertical = 0
		return
	var m = main.s.get_module(id)
	if m != null:
		_lib_details.add_child(_library_card(m, true))
	else:
		var plan = main.s.template_by_id(id)
		if plan == null:
			return
		_lib_details.add_child(_template_card(plan, true))
	var help := B.t("Place the copy yourself using materials from your backpack and nearby storage.")
	if m == null:
		help = B.t("Stamp the template to create build sites for your apprentices.")
	elif main.view == "bench" and main.s.bench_level() > main.s.module_level(id):
		help = B.t("Place the container in the frame and connect its ports with belts.")
	elif main.is_remote():
		help = B.t("In remote view, place a copy or stamp a template. An idle apprentice collects materials from storage and builds it.")
	elif main.s.has_unlock("robot"):
		help += " " + B.t("Shift+click lets an apprentice fetch the materials and build it instead.")
	var info := _small(help)
	info.add_theme_color_override("font_color", MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lib_details.add_child(info)
	_lib_details.get_parent().scroll_vertical = 0

func show_research(v: bool) -> void:
	_set_window(research_panel, v)
	if v:
		_update_research()
		if research_start != null:
			_restore_tree.call_deferred(research_scroll, Vector2i(-1, -1), research_start)
			research_start = null

func research_visible() -> bool:
	return research_panel.visible

func _paid_text(r: Dictionary) -> String:
	var s = main.s
	var parts := []
	var cost: Dictionary = s.research_cost(r.id)
	for it in cost:
		parts.append("%s %d/%d" % [dot(it), int(cost[it]) - s.workshop_missing(it), int(cost[it])])
	return B.t("Delivered") + "   " + "   ".join(parts)

# Samma leveransrad finns kvar när spelaren tittar på ett annat kort i trädet.
var workshop_info: RichTextLabel
var workshop_locate: Button
var workshop_deliver: Button
var workshop_collect: Button
var workshop_auto: Button
var workshop_project := ""
var field_project: FieldPanel
var field_vehicle: FieldPanel
var trial_readout: RichTextLabel
var trial_buttons := {}
var trial_progress := {}
var _workshop_stamp := []

func _open_trial(id: String) -> void:
	var s = main.s
	if not s.trials.has(id) or (id == "aluminium" and Field.active(s)):
		return
	close_window()
	end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.stop_watch()
	main.selected_robot = -1
	main.selected_carrier = -1
	main.selected_id = -1
	var e = Trial.unit(s, id)
	if e == null:
		main.remote_cam = null
		main.set_tool(Trial.tool(id))
	else:
		main.set_tool({"kind":"select"})
		main.selected_id = e.id
		var p := Grid.storage_center(e)
		main.focus_issue({"kind":e.kind, "id":e.id, "x":p.x, "y":p.y})

func _trial_line(s, id: String) -> String:
	if id == "aluminium" and Field.active(s):
		return B.t("Field research") + " · " + Field.short_text(s)
	return B.t("Prototype") + " · " + B.t(B.research_def(id).name) + "  " + Trial.progress(id, s.trials[id])

func _update_trials(s) -> void:
	if field_project != null:
		field_project.refresh(self)
	for id in s.trials:
		if id == "aluminium" and Field.active(s):
			var n: int = s.fieldwork.samples
			if trial_progress.get(id, -1) != n:
				trial_progress[id] = n
				trial_buttons[id].text = _trial_line(s, id)
			continue
		if trial_progress.get(id, -1) == s.trials[id].progress:
			continue
		trial_progress[id] = s.trials[id].progress
		if trial_buttons.has(id):
			trial_buttons[id].text = _trial_line(s, id)
		if research_cards.has(id):
			research_cards[id].text = B.t(B.research_def(id).name) + "\n" + B.t("Test · %s") % Trial.progress(id, s.trials[id])
	if s.trials.has(research_displayed) and is_instance_valid(trial_readout):
		var id := research_displayed
		var content := "[color=#ffbc68][b]%s[/b][/color]\n%s" % [_trial_line(s, id), Trial.guidance(s, id)]
		if trial_readout.text != content:
			trial_readout.text = content

func _locate_workshop() -> void:
	close_window()
	end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.set_tool({"kind": "select"})
	var wb = main.s.workbench()
	var p := Grid.storage_center(wb)
	main.selected_robot = -1
	main.selected_carrier = -1
	main.selected_id = wb.id
	main.focus_issue({"kind":"workbench", "id":wb.id, "x":p.x, "y":p.y})

func _workshop_strip() -> PanelContainer:
	_workshop_stamp.clear()
	var panel := _surface(Color("102637"), 10, 5, EDGE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	workshop_info = _rich(210)
	workshop_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workshop_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(workshop_info)
	workshop_auto = _top("", "larlingar", func():
		main.act("set_workshop_haul", [not main.s.workshop_haul]),
		B.t("Idle apprentices fetch surplus within %d tiles for the current project and the queue. They respect storage requests and reserves.") % B.HAUL_RANGE)
	workshop_auto.toggle_mode = true
	workshop_auto.add_theme_stylebox_override("pressed", _flat(Color("175551"), Color("38cfb8"), 8, 5))
	workshop_collect = _top("", "vaska", func(): main.act("collect_research"))
	workshop_locate = _top(B.t("Show workshop"), "karta", _locate_workshop,
		B.t("View the garage. Walk there to deliver parts or connect a belt to any side."))
	workshop_deliver = _cta("", func(): main.act("deliver_research", [workshop_project]), "", true)
	workshop_deliver.icon = ui_icon("vaska")
	workshop_deliver.add_theme_constant_override("icon_max_width", 18)
	workshop_deliver.add_theme_color_override("icon_normal_color", Color("271907"))
	for b in [workshop_auto, workshop_collect, workshop_locate, workshop_deliver]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return panel

func _update_workshop(s) -> void:
	var near: bool = s.near_workbench()
	# Leveranser och handgrepp direkt. Transportläget läses av ett par gånger i sekunden.
	var stamp := [near, s.workshop_haul, s.workshop.hash(), s.research_paid.hash(), s.store.hash(), s.tick_n / 8]
	if stamp == _workshop_stamp:
		return
	_workshop_stamp = stamp
	var r = B.research_def(s.research_active)
	var hand: int = s.workshop_hand()
	var free := 0
	var extra := []
	for it in s.workshop:
		var n: int = s.workshop_spare(it)
		if n > 0:
			free += mini(n, s.bag_room(it))
			extra.append("%s × %d" % [B.item_name(it), n])
	workshop_auto.visible = s.has_unlock("robot")
	workshop_auto.set_pressed_no_signal(s.workshop_haul)
	workshop_auto.text = B.t("Apprentices on") if s.workshop_haul else B.t("Apprentices off")
	workshop_locate.visible = not near
	workshop_collect.visible = near and not extra.is_empty()
	workshop_collect.text = B.t("Take surplus") if free > 0 else B.t("Backpack full")
	workshop_collect.disabled = free == 0
	workshop_collect.tooltip_text = ", ".join(extra)
	workshop_deliver.visible = near and r != null
	workshop_deliver.disabled = hand == 0
	workshop_deliver.text = B.t("Deliver · %d") % hand if hand > 0 else B.t("Deliver parts")
	if r != null and is_instance_valid(research_bar):
		var progress: float = s.research_progress()
		research_bar.value = progress
		research_paid_label.text = _paid_text(r) + "   ·   " + B.t("%d %% processed") % int(progress * 100.0)
	var line := "[b][color=#80decd]%s[/color][/b]" % B.t("Invention workshop")
	var detail := B.t("Start a project. Bring parts to the garage or feed them by belt.")
	if r == null and not s.trials.is_empty():
		detail = B.t("The workshop can take on another project during the survey.") if Field.active(s) else B.t("Test your prototype in the world. You can research other branches meanwhile.")
	if r != null:
		line += "   ·   " + B.t(r.name)
		var gaps := []
		var giving := []
		var incoming := false
		var why := ""
		var wb: Dictionary = s.workbench()
		for it in r.cost:
			var need: int = s.workshop_missing(it)
			if need <= 0:
				continue
			gaps.append("%s %s × %d" % [dot(it), B.item_name(it), need])
			var n := mini(need, int(s.store.get(it, 0)))
			if n > 0:
				giving.append("%s × %d" % [B.item_name(it), n])
			if s.workshop_haul:
				var state: Dictionary = s.haul_status(wb, it)
				if state.amount > 0:
					incoming = true
					gaps[-1] += " [color=#7aefcd](" + B.t("%d on the way") % state.amount + ")[/color]"
				if why.is_empty():
					match state.why:
						"minimum": why = _protected_text(state)
						"no_path": why = B.t("Apprentice %d cannot get through.") % state.robot
						"nosource": why = B.t("No surplus of %s") % B.item_name(it).to_lower()
						"far": why = B.t("%s beyond %d tiles") % [B.item_name(it), B.HAUL_RANGE]
						"noidle": why = B.t("No free apprentice")
						"wait": why = B.t("Waiting for an apprentice")
		detail = B.t("All parts delivered") if gaps.is_empty() else "[color=#ffc478]%s[/color]  %s" % [B.t("Still needed"), "   ".join(gaps)]
		if not incoming and not why.is_empty():
			detail += "   ·   " + why
		elif not near and hand > 0:
			detail += "   ·   " + B.t("In backpack · %d") % hand
		workshop_deliver.tooltip_text = ", ".join(giving) if hand > 0 else s.workshop_delivery_hint()
	elif not extra.is_empty():
		detail = B.t("Surplus at the garage") + "   " + ", ".join(extra)
	var message := line + "\n" + detail
	if workshop_info.text != message:
		workshop_info.text = message

var research_sel := "" # projektet som visas i rutan under trädet
var research_scroll: ScrollContainer
const RES_W := 140.0
const RES_H := 94.0
const RES_GX := 6.0
const RES_GY := 22.0

var research_btn: Button
var _research_btn_t := 0.0

## Texten på knappen i menyraden: vad som forskas nu, hur långt det har kommit och hur många som står i kö.
func _research_short(gaps := {}) -> String:
	var s = main.s
	var r = B.research_def(s.research_active)
	if r == null and not s.trials.is_empty():
		return _trial_line(s, s.trials.keys()[0])
	if r == null:
		return B.t("Research")
	var t := B.t("Research: %s %d %%") % [B.t(r.name), int(s.research_progress() * 100.0)]
	if not gaps.is_empty():
		t += "  ·  " + B.missing_short(gaps)
	if not s.research_queue.is_empty():
		t += B.t(" · %d queued") % s.research_queue.size()
	return t

func _update_research_btn(dt: float) -> void:
	_research_btn_t -= dt
	if _research_btn_t > 0.0 or research_btn == null or not is_instance_valid(research_btn):
		return
	_research_btn_t = 0.3
	var gaps: Dictionary = main.s.workshop_gaps() if main.s.research_waiting() else {}
	var t := _research_short(gaps)
	var tip := t
	if gaps.size() > 1:
		tip += "\n" + B.missing_text(gaps)
	research_btn.tooltip_text = tip + "\n" + B.t("F · Invention workshop, research tree and queue")
	if research_btn.get_meta("caption") != t or robots_btn.visible != main.s.has_unlock("robot") or distribution_btn.visible != main.s.has_unlock("barare") or expedition_btn.visible != main.s.expedition_open():
		research_btn.set_meta("caption", t)
		_fit_top()
		research_btn.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45) if not gaps.is_empty() else Color(0.6, 0.85, 1.0) if main.s.research_active != "" else Color(0.88, 0.88, 0.88))

func _update_research() -> void:
	var s = main.s
	var key := "%d|%s|%s|%s|%d|%s" % [s.get_instance_id(), str(s.research_done), s.research_active, s.phase, s.item_stamp(), str(s.research_queue)]
	if s.has_unlock("lager") and s.has_unlock("lastbil"):
		key += "|driving:" + str(s.in_car)
	if not s.ideas.is_empty():
		key += "|ideas%d" % s.ideas.hash()
	if not s.engineering.is_empty():
		key += "|exam:" + str(Exam.active(s)) + str(s.engineering.has("module_id"))
	if not s.trials.is_empty():
		key += "|field:" + s.fieldwork.stage + str(s.in_car)
	for id in s.trials:
		key += "|%s:%d" % [id, s.trials[id].unit]
	if key != research_key:
		if research_sel == workshop_project and not s.trials.has(workshop_project) and s.research_active != "":
			research_sel = s.research_active
		workshop_project = s.research_active
		research_key = key
		_rebuild_research()
	elif research_displayed != research_sel:
		# Bara markeringen och detaljrutan ändras när man bläddrar i trädet.
		for id in [research_displayed, research_sel]:
			if research_cards.has(id):
				for state in ["normal", "hover", "pressed"]:
					var sb: StyleBoxFlat = research_cards[id].get_theme_stylebox(state)
					sb.set_border_width_all(3 if id == research_sel else 1)
					sb.border_color = Color(1.0, 0.85, 0.3) if id == research_sel else Color(1, 1, 1, 0.18)
		research_box.remove_child(research_detail)
		research_detail.queue_free()
		_research_details()
	if s.research_open():
		_update_workshop(s)
		_update_trials(s)
		if idea_progress != null:
			var work := Ideas.progress(s, research_sel)
			idea_progress.text = B.t("Optional idea · −%d%%  ·  %s") % [Ideas.DISCOUNT, IdeaPanel.counter(research_sel, work)]

func _research_icon(spec: String) -> Texture2D:
	if spec == "vehicle:pack":
		return pack_icon()
	var p := spec.split(":")
	match p[0]:
		"item": return item_icon(p[1])
		"machine": return Models.icons.tool_icon({"kind": "machine", "mtype": p[1]})
		"power": return Models.icons.tool_icon({"kind": "power", "ptype": p[1]})
		"vatska": return Models.icons.tool_icon({"kind": "vatska", "vt": p[1]})
		"model": return Models.icons.model_icon("res_" + p[1], p[1], 35.0)
	return Models.icons.tool_icon({"kind": p[1]})

## Lägger ut trädet: löven får var sin kolumn och varje projekt hamnar mitt över sina barn.
func _research_place(id: String, depth: int, kids: Dictionary, pos: Dictionary, next: Array) -> float:
	var ch: Array = kids.get(id, [])
	var x := 0.0
	if ch.is_empty():
		x = next[0]
		next[0] += 1.0
	else:
		var first := 0.0
		var last := 0.0
		for i in ch.size():
			var cx := _research_place(ch[i], depth + 1, kids, pos, next)
			if i == 0:
				first = cx
			last = cx
		x = (first + last) / 2.0
	pos[id] = Vector2(x, depth)
	return x

func _locked_marker(b: Button, top: bool) -> void:
	var lock := TextureRect.new()
	lock.texture = ui_icon("las")
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.modulate = Color("9bb4c9")
	b.add_child(lock)
	lock.set_anchors_preset(Control.PRESET_TOP_RIGHT if top else Control.PRESET_CENTER_RIGHT)
	lock.offset_left = -25
	lock.offset_right = -8
	lock.offset_top = 7 if top else -9
	lock.offset_bottom = lock.offset_top + 17
	b.add_theme_color_override("font_color", MUTED)
	b.add_theme_color_override("icon_normal_color", Color("c2d2df"))

func _research_card(title: String, sub: String, icon: Texture2D, bg: Color, selected: bool, dim: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.text = "%s\n%s" % [title, sub]
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 44)
	b.add_theme_font_size_override("font_size", 13)
	b.clip_text = true
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.08) if st == "hover" else bg
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(3 if selected else 1)
		sb.border_color = Color(1.0, 0.85, 0.3) if selected else Color(1, 1, 1, 0.18)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(st, sb)
	if dim:
		_locked_marker(b, true)
	b.size = Vector2(RES_W, RES_H)
	return b

## Visa hela priset utan att kapa varunamn. Texten står även i kortets hjälptext.
func _research_cost(card: Button, cost: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	card.add_child(row)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -24
	row.offset_bottom = -4
	for it in cost:
		var icon: TextureRect = Models.icons._icon_rect(it, 18)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label := _small(str(cost[it]))
		label.add_theme_font_size_override("font_size", 13)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)

## Behåll trädets grenar och markering vid storleksbyte. Komprimera bara när
## alla kolumner då ryms. I ett litet fönster får korten behålla full bredd.
func _fit_tree(sc: ScrollContainer, tree: Control, cards: Dictionary, pos: Dictionary, cols: int, rows: int, controls: HBoxContainer) -> void:
	var available := sc.size.x - 12 # plats för eventuell lodrät rullist
	var w := floorf((available + RES_GX) / cols) - RES_GX
	if w < 112 or w > RES_W:
		w = RES_W
	var total := cols * (w + RES_GX) - RES_GX
	for i in [1, 2]:
		controls.get_child(i).visible = total > available
	if is_instance_valid(research_detail) and research_displayed.is_empty():
		research_detail.visible = total > available
	# Reservera höjd för kö och aktivt projekt även när ett kort med mindre
	# text är valt. Då ligger nästa kort kvar under musen när man bläddrar.
	var tree_height := frame.size.y - 350
	var step := clampf(floorf((tree_height - 12 + RES_GY) / rows), RES_H + RES_GY, 170.0)
	var h := RES_H + floorf((step - RES_H - RES_GY) * 0.6)
	var extent := Vector2(total, (rows - 1) * step + h)
	if tree.custom_minimum_size == extent:
		return
	var was_full := tree.custom_minimum_size.x > 0 and not sc.get_h_scroll_bar().visible
	tree.custom_minimum_size = extent
	for id in cards:
		var b: Button = cards[id]
		b.position = Vector2(roundf(pos[id].x * (w + RES_GX)), pos[id].y * step)
		b.size = Vector2(w, h)
		b.add_theme_constant_override("icon_max_width", 44 + int(h - RES_H))
		var font_size := 14 if h >= 110 else 13
		var font := b.get_theme_font("font")
		while font_size > 12 and font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > w - 6:
			font_size -= 1
		b.add_theme_font_size_override("font_size", font_size)
	if was_full and total > available:
		sc.ensure_control_visible.call_deferred(cards.get(research_sel, cards[""]))
	tree.queue_redraw()

func _restore_tree(sc: ScrollContainer, old: Vector2i, start: Button) -> void:
	# Sätt läget efter att fönstret har fått sin slutliga bredd.
	await get_tree().process_frame
	if not is_instance_valid(sc) or sc != research_scroll:
		return
	sc.scroll_horizontal = old.x if old.x >= 0 else int(start.position.x + (start.size.x - sc.size.x) / 2)
	sc.scroll_vertical = old.y if old.y >= 0 else int(start.position.y + (start.size.y - sc.size.y) / 2)

## Nästa möjliga projekt behöver visa priset. Längre ned i grenen ska
## varken bilden, kostnaden eller hjälptexten råka visa framtida recept.
func _project_info(r: Dictionary, state: String) -> Dictionary:
	var s = main.s
	var parent: String = r.get("needs", "")
	var can_queue: bool = parent != "" and (s.research_active == parent or parent in s.research_queue or s.trials.has(parent)) and s.research_condition(r)
	var ready: bool = state == "done" or (s.research_open() and (state != "locked" or can_queue))
	var name := B.t(r.name)
	var icon := _research_icon(r.icon)
	var desc := B.t(r.text)
	if r.id == "aluminium" and state != "done" and s.fieldwork.stage != "legacy" and ready:
		desc = Trial.goal(r.id) if state != "trial" or Field.active(s) else B.t("Place the prototype by a pipe. Connect 40 kW and collect 10 aluminium. The refinery stays in your factory.")
	elif ready and state != "done" and r.id != "aluminium" and Trial.TOOLS.has(r.id):
		desc = Trial.goal(r.id) + " " + desc
	if state != "done" and ready and r.get("unlocks", []).any(func(u): return u.begins_with("recipe:")):
		desc = B.t("The recipe and its ingredients will appear in Recipes (K) when research is complete.")
	if not ready:
		if (r.icon.begins_with("item:") and r.has("unlocks")) or (r.id == "kolkraft" and not s.has_unlock("kol")):
			name = B.t("New discovery")
			icon = ui_icon("forskning")
		if not s.research_open():
			desc = B.t("Research opens when you have sealed your first container.")
		elif r.id == "aluminium" and s.research_is_done(parent):
			name = B.t(r.name)
			icon = _research_icon(r.icon)
			desc = s.research_block(r.id)
		elif parent != "":
			var previous = B.research_def(parent)
			desc = B.t("Research %s first.") % B.t(previous.name)
			if previous.icon.begins_with("item:") and s.research_state(parent) == "locked":
				desc = B.t("Follow this branch to reveal the next project.")
		else:
			desc = s.research_block(r.id)
	return {"name": name, "icon": icon, "text": desc, "ready": ready}

func _rebuild_research() -> void:
	var s = main.s
	var old_scroll := Vector2i(-1, -1)
	if is_instance_valid(research_scroll):
		old_scroll = Vector2i(research_scroll.scroll_horizontal, research_scroll.scroll_vertical)
	for c in research_box.get_children():
		research_box.remove_child(c)
		c.queue_free()
	research_cards.clear()
	if B.research_def(research_sel) == null:
		research_sel = s.research_active if s.trials.is_empty() else s.trials.keys()[0]
	trial_buttons.clear()
	trial_progress.clear()
	var qs := ScrollContainer.new()
	qs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	qs.custom_minimum_size.y = 48
	qs.visible = s.research_active != "" or not s.research_queue.is_empty() or not s.trials.is_empty()
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qs.add_child(qrow)
	for id in Ideas.GOALS:
		if Ideas.available(s, id):
			qs.visible = true
			qrow.add_child(IdeaPanel.shortcut(self, id))
	for key in s.trials:
		var project: String = key
		var chip := _cta(_trial_line(s, project), func():
			research_sel = project
			_update_research()
			_restore_tree.call_deferred(research_scroll, Vector2i(-1, -1), research_cards[project]), Trial.goal(project), true)
		chip.name = "Trial_" + project
		chip.icon = _research_icon(B.research_def(project).icon)
		chip.expand_icon = true
		chip.add_theme_constant_override("icon_max_width", 22)
		qrow.add_child(chip)
		trial_buttons[project] = chip
	if Exam.available(s):
		qs.visible = true
		qrow.add_child(EngineeringPanel.shortcut(self))
	research_box.add_child(qs)
	var controls := HBoxContainer.new()
	var info: Control
	if s.research_open():
		info = _workshop_strip()
		info.tooltip_text = B.t("Supply the active project from your backpack at the garage or by belt. Vehicles can deliver to storage connected by belt.")
	else:
		info = _small(B.t("Research opens when you have sealed your first container."))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(info)
	controls.add_child(_top("", "vanster", func(): research_scroll.scroll_horizontal -= int(research_scroll.size.x * 0.75), B.t("Pan left")))
	controls.add_child(_top("", "hoger", func(): research_scroll.scroll_horizontal += int(research_scroll.size.x * 0.75), B.t("Pan right")))
	research_box.add_child(controls)
	if s.research_active != "" or not s.research_queue.is_empty():
		var ids: Array = ([s.research_active] if s.research_active != "" else []) + s.research_queue
		for qi in ids.size():
			var qr = B.research_def(ids[qi])
			if qr == null:
				continue
			var now: bool = ids[qi] == s.research_active
			var qid: String = ids[qi]
			var n_q: int = qi if s.research_active != "" else qi + 1
			var qb := _cta((B.t("Researching now: %s") % B.t(qr.name)) if now else "%d. %s" % [n_q, B.t(qr.name)], func():
				research_sel = qid
				_update_research(), _project_info(qr, s.research_state(qr.id)).text, now)
			qb.icon = _research_icon(qr.icon)
			qb.expand_icon = true
			qb.add_theme_constant_override("icon_max_width", 22)
			qrow.add_child(qb)
			if qi < ids.size() - 1:
				qrow.add_child(_small("→"))
	# trädet
	var kids := {}
	for r in B.RESEARCH:
		var par: String = r.get("needs", "")
		if not kids.has(par):
			kids[par] = []
		kids[par].append(r.id)
	var pos := {}
	var next := [0.0]
	_research_place("", 0, kids, pos, next)
	var depth := 0.0
	for id in pos:
		depth = maxf(depth, pos[id].y)
	var tree := Control.new()
	tree.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tree.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cards := {}
	var open_now: bool = s.research_open()
	tree.draw.connect(func():
		for r in B.RESEARCH:
			var par: String = r.get("needs", "")
			var mid_x: float = cards[par].size.x / 2.0
			var a: Vector2 = cards[par].position + Vector2(mid_x, cards[par].size.y)
			var b: Vector2 = cards[r.id].position + Vector2(mid_x, 0)
			var mid := (a.y + b.y) / 2.0
			var lit: bool = open_now and (par == "" or s.research_is_done(par))
			var col := Color(0.45, 0.9, 0.6, 0.9) if lit else Color(1, 1, 1, 0.22)
			tree.draw_line(a, Vector2(a.x, mid), col, 2.0)
			tree.draw_line(Vector2(a.x, mid), Vector2(b.x, mid), col, 2.0)
			tree.draw_line(Vector2(b.x, mid), b, col, 2.0))
	var root_card := _research_card(B.t("Sealing"), B.t("Done") if open_now else B.t("Order 3"), Models.icons.tool_icon({"kind": "copy"}),
		Color(0.12, 0.26, 0.17) if open_now else Color(0.14, 0.17, 0.21), false, not open_now)
	cards[""] = root_card
	root_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	root_card.tooltip_text = B.t("Research opens when you have sealed your first container.")
	tree.add_child(root_card)
	for r in B.RESEARCH:
		var st: String = s.research_state(r.id)
		var sub := ""
		var bg := Color(0.16, 0.2, 0.26)
		match st:
			"done":
				sub = B.t("Done")
				bg = Color(0.12, 0.26, 0.17)
			"trial":
				sub = B.t("Field research") if r.id == "aluminium" and Field.active(s) else B.t("Test · %s") % Trial.progress(r.id, s.trials[r.id])
				bg = Color("72441f")
			"active":
				sub = B.t("Researching now")
				bg = Color(0.14, 0.24, 0.4)
			"queued":
				sub = B.t("Queued · %d") % (s.research_queue.find(r.id) + 1)
				bg = Color(0.26, 0.21, 0.36)
			"locked":
				bg = Color(0.11, 0.13, 0.16)
		var project := _project_info(r, st)
		var card := _research_card(project.name, " " if sub.is_empty() else sub, project.icon, bg, r.id == research_sel, st == "locked" or not open_now)
		var cost: Dictionary = s.research_cost(r.id)
		if sub.is_empty() and project.ready:
			_research_cost(card, cost)
		cards[r.id] = card
		card.tooltip_text = project.name + ("  ·  " + B.cost_label(cost) if project.ready else "") + "\n" + project.text
		if r.id in ["lager", "lastbil"] and open_now:
			card.tooltip_text += "\n" + (B.t("Warehouse unlocked · Storage + Freight vehicles") if s.tool_unlocked({"kind":"central"}) else B.t("Warehouse · Storage + Freight vehicles"))
		if s.ideas.has(r.id) and st != "done":
			var idea = s.ideas[r.id]
			var bulb := IdeaPanel.lamp(self, IdeaPanel.GREEN if idea.used else IdeaPanel.GOLD)
			bulb.position = Vector2(6, 6)
			card.add_child(bulb)
			card.tooltip_text += "\n" + IdeaPanel.story(r.id, idea.author)
		var rid: String = r.id
		card.pressed.connect(func():
			research_sel = rid
			main.play("click", -14.0)
			_update_research())
		research_cards[rid] = card
		tree.add_child(card)
	# trädet rullar om fönstret är för litet för hela, så att rubriken och rutan under alltid syns
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 200)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	research_scroll = sc
	# Behåll platsen i trädet när ett kort eller en köplats väljs.
	research_start = cards.get(research_sel, root_card)
	if research_visible():
		_restore_tree.call_deferred(sc, old_scroll, research_start)
		research_start = null
	sc.add_child(tree)
	research_box.add_child(sc)
	_research_details()
	var fit := _fit_tree.bind(sc, tree, cards, pos, int(next[0]), int(depth) + 1, controls)
	sc.resized.connect(fit)
	fit.call()

## Båda forskningsgrenarna ger samma byggnad. Länken går till den andra
## grenen eller väljer verktyget direkt, även med personliga byggrader.
func _warehouse_reward(project: String) -> Button:
	var s = main.s
	var other := "lastbil" if project == "lager" else "lager"
	var caption := B.t("Warehouse · Storage + Freight vehicles")
	var unlocked: bool = s.tool_unlocked({"kind":"central"})
	var jump: bool = not s.has_unlock(other)
	var line: String
	if unlocked:
		caption = B.t("Warehouse unlocked · Storage + Freight vehicles")
		line = B.t("Get out of the car to build (G).") if s.in_car else B.t("Select warehouse · %d slots, two outputs") % B.HUB_SLOTS
	elif jump:
		line = B.t("Show %s in Research") % B.t(B.research_def(other).name) + "  →"
	else:
		line = B.t("Unlocks when %s is complete") % B.t(B.research_def(project).name)
	var cb := _select_warehouse if unlocked else _focus_research.bind(other)
	var b := _button(caption + "\n" + line, cb)
	b.name = "WarehouseReward"
	b.disabled = s.in_car if unlocked else not jump
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_constant_override("h_separation", 10)
	b.custom_minimum_size.y = 52
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 38)
	b.icon = tool_picker.icon({"kind":"central"})
	b.tooltip_text = tool_about({"kind":"central"}, s)
	if unlocked:
		b.tooltip_text += "\n" + B.t("Cost") + "  " + B.cost_label(B.LOGISTICS_COST.central)
		b.add_theme_color_override("font_color", Color("acf0c4"))
	elif not jump:
		b.add_theme_color_override("font_disabled_color", MUTED)
	if b.disabled:
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return b

func _select_warehouse() -> void:
	if main.s.in_car or not main.s.tool_unlocked({"kind":"central"}):
		return
	close_window()
	end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.stop_watch()
	main.selected_robot = -1
	main.selected_carrier = -1
	main.selected_id = -1
	main.set_tool({"kind":"central"})

func _research_details() -> void:
	_workshop_stamp.clear()
	var s = main.s
	research_displayed = research_sel
	field_project = null
	trial_readout = null
	research_bar = null
	research_paid_label = null
	idea_progress = null
	var det := _surface(Color("0e1e2e"), 12, 10, EDGE)
	research_detail = det
	# Beskrivning och kostnad bredvid varandra när de får plats.
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 20)
	det.add_child(flow)
	var r = B.research_def(research_sel)
	if r == null:
		det.visible = research_scroll.get_child(0).custom_minimum_size.x > research_scroll.size.x - 12
		flow.add_child(_small(B.t("Use the arrows above the tree to see more projects. Hold Shift and scroll to move sideways.")))
	else:
		var st: String = s.research_state(r.id)
		var project := _project_info(r, st)
		var dh := HBoxContainer.new()
		dh.add_theme_constant_override("separation", 10)
		var ic := TextureRect.new()
		ic.texture = project.icon
		ic.custom_minimum_size = Vector2(56, 56)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dh.add_child(ic)
		var txt := _rich(390)
		txt.text = "[b]%s[/b]\n[color=#cccccc]%s[/color]" % [project.name, project.text]
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dh.add_child(txt)
		var description := _column(6)
		description.add_child(dh)
		if r.id in ["lager", "lastbil"] and s.research_open():
			description.add_child(_warehouse_reward(r.id))
		idea_progress = IdeaPanel.detail(self, description, r.id, project.ready)
		flow.add_child(description)
		if not project.ready:
			if r.id == "aluminium" and s.research_is_done(r.needs) and not s.has_unlock("lastbil"):
				flow.add_child(_button(B.t("Show Freight vehicles"), func(): _focus_research("lastbil")))
			research_box.add_child(det)
			return
		var dv := _column(6)
		dv.custom_minimum_size.x = 370
		flow.add_child(dv)
		if st == "trial":
			if r.id == "aluminium" and Field.active(s):
				field_project = FieldPanel.new()
				dv.add_child(field_project)
				field_project.setup(self)
				research_box.add_child(det)
				return
			var id: String = r.id
			trial_readout = _rich(370)
			dv.add_child(trial_readout)
			var button := _cta(B.t("Place prototype · free") if s.trials[id].unit < 0 else B.t("Show prototype"), func(): _open_trial(id), Trial.goal(id), true)
			if s.in_car and s.trials[id].unit < 0:
				button.disabled = true
				button.text = B.t("Get out of the car to build (G).")
			button.name = "OpenPrototype"
			dv.add_child(button)
			research_box.add_child(det)
			return
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 4)
		crow.add_child(_small(B.t("Costs")))
		var cost: Dictionary = s.research_cost(r.id)
		for it in cost:
			crow.add_child(Models.icons._icon_rect(it, 26))
			crow.add_child(_small(IdeaPanel.quantity(it, cost[it]) + "   "))
		dv.add_child(crow)
		var rid2: String = r.id
		if st == "done":
			var dl := _small(B.t("Done"))
			dl.add_theme_color_override("font_color", Color(0.45, 0.9, 0.6))
			dv.add_child(dl)
		elif st == "active":
			research_bar = ProgressBar.new()
			research_bar.max_value = 1.0
			research_bar.show_percentage = false
			research_bar.custom_minimum_size = Vector2(0, 14)
			dv.add_child(research_bar)
			research_paid_label = _rich(370)
			dv.add_child(research_paid_label)
			var brow := HBoxContainer.new()
			brow.add_child(_button(B.t("Cancel project"), func(): main.act("stop_research"),
				B.t("Parts stay at the garage for reuse or pickup. The next queued project starts.")))
			brow.add_child(_small(B.t("Parts stay at the garage.")))
			dv.add_child(brow)
		elif st == "queued":
			var ql := _small(B.t("Queued, place %d of %d.") % [s.research_queue.find(r.id) + 1, s.research_queue.size()])
			ql.add_theme_color_override("font_color", Color(0.78, 0.7, 1.0))
			dv.add_child(ql)
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_button(B.t("Remove from queue"), func(): main.act("unqueue_research", [rid2]), B.t("What is queued and builds on this is removed too")))
			var parent: String = r.get("needs", "")
			if parent != "" and not s.research_is_done(parent):
				var wait := _button(B.t("Waiting for %s") % B.t(B.research_def(parent).name), func(): _focus_research(parent))
				wait.name = "ShowPrerequisite"
				brow.add_child(wait)
			else:
				brow.add_child(_button(B.t("Research now instead"), func(): main.act("start_research", [rid2]), B.t("The current project moves to the front of the queue. Its parts stay in the workshop.")))
			dv.add_child(brow)
		elif st == "locked":
			var ll := _small(s.research_block(r.id))
			ll.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
			dv.add_child(ll)
			# _project_info visar bara knapparna om projektet får köas.
			var par: String = r.needs
			var brow := HBoxContainer.new()
			brow.add_child(_cta(B.t("Add to queue"), func(): main.act("queue_research", [rid2]), B.t("Starts when %s is done") % B.t(B.research_def(par).name), true))
			dv.add_child(brow)
		elif s.research_active == "":
			var brow := HBoxContainer.new()
			brow.add_child(_cta(B.t("Start project"), func(): main.act("start_research", [rid2]), B.t("Bring parts to the garage or connect a belt to any side."), true))
			dv.add_child(brow)
		else:
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_cta(B.t("Add to queue"), func(): main.act("queue_research", [rid2]), B.t("Starts when what is running and what is ahead in the queue is done"), true))
			brow.add_child(_button(B.t("Research now instead"), func(): main.act("start_research", [rid2]), B.t("The current project moves to the front of the queue. Its parts stay in the workshop.")))
			dv.add_child(brow)
	research_box.add_child(det)

# ---------- karta (M) ----------

const WorldMapPanel = preload("res://scripts/world_map_panel.gd")
var map_panel: WorldMapPanel
var map_rect: TextureRect
var map_relays_box: HBoxContainer
var map_relays_key := ""
var map_stock_key := ""
var map_item := ""
var map_vehicle := 0
var map_t := 0.0

func _build_map() -> void:
	map_panel = WorldMapPanel.new()
	map_panel.setup(self)

func focus_vehicle(no: int) -> void:
	var s = main.s
	if no < 1 or no > s.cars.size():
		return
	map_vehicle = no
	map_panel.hub_id = 0
	var car: Dictionary = s.cars[no - 1]
	map_zoom = true
	map_focus = Vector2(car.x, car.y)
	map_t = 0.0

## Minikartan: trakten runt kameran, alltid framme i världen. Ett klick öppnar kartan.
func _build_minimap() -> void:
	mini_panel = _panel()
	mini_panel.anchor_left = 0.0
	mini_panel.anchor_right = 0.0
	mini_panel.anchor_top = 1.0
	mini_panel.anchor_bottom = 1.0
	mini_panel.offset_left = 16
	mini_panel.offset_bottom = -162 # ovanför verktygsraden
	mini_panel.grow_horizontal = Control.GROW_DIRECTION_END
	mini_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mini_rect = Control.new()
	mini_rect.custom_minimum_size = Vector2(MINI_W, MINI_W * MINI_SIZES[0].y / MINI_SIZES[0].x)
	mini_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mini_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	mini_rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mini_rect.gui_input.connect(_mini_input)
	mini_rect.mouse_force_pass_scroll_events = false
	mini_rect.clip_contents = true
	mini_overlay = Control.new()
	mini_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_overlay.draw.connect(_draw_minimap)
	mini_rect.add_child(mini_overlay)
	_build_mini_controls()
	mini_panel.add_child(mini_rect)
	mini_panel.visible = false
	root.add_child(mini_panel)

func _mini_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			mini_rect.accept_event()
			_zoom_mini(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		MOUSE_BUTTON_LEFT:
			main.play("click", -12.0)
			var center = _mini_center()
			if center != null:
				show_haul_map(center)
			else:
				show_map(true)

func _build_mini_controls() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	mini_rect.add_child(bar)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -5
	bar.offset_bottom = -5
	_mini_out = _button("−", _zoom_mini.bind(1), B.t("Zoom out"))
	_mini_in = _button("+", _zoom_mini.bind(-1), B.t("Zoom in"))
	_mini_width = Label.new()
	_mini_width.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mini_width.custom_minimum_size.x = 34
	_mini_width.size_flags_vertical = Control.SIZE_FILL
	_mini_width.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mini_width.mouse_filter = Control.MOUSE_FILTER_STOP
	_mini_width.add_theme_font_size_override("font_size", 13)
	_mini_width.add_theme_stylebox_override("normal", _flat(Color("101e2de8"), Color.TRANSPARENT, 2, 1))
	for b in [_mini_out, _mini_in]:
		b.custom_minimum_size = Vector2(26, 25)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("normal", _flat(Color("101e2df2"), Color("7999ae"), 2, 0))
		b.add_theme_stylebox_override("hover", _flat(Color("284a60"), ACCENT, 2, 0))
		b.add_theme_stylebox_override("pressed", _flat(Color("55412b"), ACCENT, 2, 0))
		b.add_theme_stylebox_override("disabled", _flat(Color("101e2dd9"), Color.TRANSPARENT, 2, 0))
	bar.add_child(_mini_out)
	bar.add_child(_mini_width)
	bar.add_child(_mini_in)

func _zoom_mini(delta: int) -> void:
	var lower := MINI_HAUL if _mini_center() != null else 0
	var level := clampi(maxi(main.mini_zoom, lower) + delta, lower, MINI_SIZES.size() - 1)
	if level == maxi(main.mini_zoom, lower):
		return
	main.set_mini_zoom(level)
	mini_t = 0.0
	_update_mini_content(0.0)

func _mini_controls() -> void:
	var size := Vector2i(_mini_view.size)
	_mini_width.text = str(size.x)
	var tip := B.t("%d × %d tiles. Scroll over the minimap or use − and +.") % [size.x, size.y]
	_mini_width.tooltip_text = tip
	mini_rect.tooltip_text = tip + "\n" + (B.t("Green dots mark storages within range. The apprentice must also be within %d tiles of the pickup.") % int(B.HAUL_RANGE) if _mini_haul else B.t("The area around you. Click to open the map (M)."))
	_mini_out.disabled = size == MINI_SIZES[-1]
	_mini_in.disabled = size == MINI_SIZES[MINI_HAUL if _mini_haul else 0]
	_mini_in.tooltip_text = B.t("The full storage range must fit on the minimap.") if _mini_haul and _mini_in.disabled else B.t("Zoom in")

## Visa räckvidden tills spelaren går vidare. Lagerpanelen kan vara öppen
## även när man lämnar lagret. Vid utplacering följer kartan fortfarande markören.
func _mini_center():
	var center = main.haul_center()
	if center == null or main.tool.kind != "select":
		_mini_depot = -1
		return center
	if _mini_depot != main.selected_id:
		_mini_depot = main.selected_id
		_mini_at_pick = main.s.player
	elif main.s.player != _mini_at_pick:
		_mini_at_pick = Vector2.INF
		return null
	return center

## Gång och körning följer samma kamera, även där kartan har tomma marginaler.
func _mini_region(focus = _mini_center()) -> Rect2:
	var cen: Vector2 = focus if focus != null else Vector2(main.focus.x, main.focus.z)
	var tiles := Vector2(MINI_SIZES[maxi(main.mini_zoom, MINI_HAUL if focus != null else 0)])
	var corner := cen - tiles * 0.5
	if focus != null:
		corner = corner.clamp(MINI_WORLD.position, MINI_WORLD.end - tiles)
	return Rect2(corner, tiles)

func show_haul_map(center: Vector2) -> void:
	map_vehicle = 0
	map_panel.hub_id = 0
	map_panel.ore = ""
	map_item = ""
	map_zoom = true
	map_focus = center
	show_map(true)
	_update_map()

# Samma cirkel och lagerpunkter på båda kartorna. Klipp vid kartkanten,
# även när spelaren är intill östra kanten och kartan har tomma marginaler.
const HAUL_COLOR := Color("b4f894")

func _draw_haul_area(canvas: Control, rect: Rect2, region: Rect2, small: bool) -> void:
	var center = main.haul_center()
	if center == null:
		return
	var step := rect.size / region.size
	var origin := region.position
	var pos: Vector2 = rect.position + (center - origin) * step
	var radius := step * B.HAUL_RANGE
	if not rect.intersects(Rect2(pos - radius, radius * 2)):
		return
	var line := PackedVector2Array()
	for i in 129:
		var p := pos + Vector2.from_angle(i * TAU / 128.0) * radius
		if rect.has_point(p):
			line.append(p)
		if i==128 or not rect.has_point(p):
			if line.size() >= 2:
				canvas.draw_polyline(line, Color("0d211ee5"), 4.0 if small else 6.0, true)
				canvas.draw_polyline(line, HAUL_COLOR, 1.8 if small else 2.8, true)
			line.clear()
	for d in main.s.depots():
		var at := Grid.storage_center(d)
		var point := rect.position + (at - origin) * step
		if not rect.has_point(point) or at == center:
			continue
		var inside := at.distance_to(center) <= B.HAUL_RANGE
		var r := 2.6 if small else 4.2
		canvas.draw_circle(point, r + 1.4, INK, true, -1, true)
		canvas.draw_circle(point, r, HAUL_COLOR if inside else Color("afbdcc"), inside, -1.0 if inside else 1.4, true)
	if rect.has_point(pos):
		var r := 5.0 if small else 7.0
		canvas.draw_circle(pos, r + 2.0, INK, true, -1, true)
		canvas.draw_circle(pos, r, HAUL_COLOR, false, 2.0, true)
		canvas.draw_circle(pos, r * 0.48, Color.WHITE, true, -1, true)
	var label := B.t("%d tiles") % int(B.HAUL_RANGE) if small else B.t("Apprentices · %d tiles") % int(B.HAUL_RANGE)
	if not small and rect.size.x >= 355:
		label += "    ● " + B.t("In range") + "    ○ " + B.t("Out of range")
	var font := canvas.get_theme_default_font()
	var fs := 12 if small else 14
	var size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var badge := rect.position + Vector2(5,5)
	canvas.draw_rect(Rect2(badge, size+Vector2(14,4)), Color("0d211eeb"))
	canvas.draw_string(font, badge+Vector2(7,2+font.get_ascent(fs)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HAUL_COLOR)

## Flytta det sparade kartunderlaget under markörerna. Föräldern klipper bort marginalen.
func _draw_minimap() -> void:
	if _mini_texture == null or main.view != "floor":
		return
	var c := mini_overlay
	var sz := c.size
	var tiles := _mini_view.size
	var step := sz / tiles
	var origin := _mini_view.position
	var bounds := Rect2(Vector2.ZERO, sz)
	c.draw_rect(bounds, INK)
	c.draw_texture_rect(_mini_texture, Rect2((Vector2(_mini_buffer.position) - origin) * step, Vector2(_mini_buffer.size) * step), false)
	var grid_col := Color(0.8, 0.98, 1, 0.09)
	var x := fposmod(-origin.x, 16.0)
	while x < tiles.x:
		c.draw_line(Vector2(x * step.x, 0), Vector2(x * step.x, sz.y), grid_col)
		x += 16.0
	var y := fposmod(-origin.y, 16.0)
	while y < tiles.y:
		c.draw_line(Vector2(0, y * step.y), Vector2(sz.x, y * step.y), grid_col)
		y += 16.0
	if not MINI_WORLD.encloses(_mini_view):
		c.draw_rect(Rect2((MINI_WORLD.position - origin) * step, MINI_WORLD.size * step), Color("b4d2dc"), false, 1.5)
	if main.ground_corners.size() == 4:
		var pts := PackedVector2Array()
		for p in main.ground_corners:
			pts.append((p - origin) * step)
		c.draw_colored_polygon(pts, Color(0.84, 0.96, 1, 0.14))
		pts.append(pts[0])
		c.draw_polyline(pts, Color("101e2d99"), 3, true)
		c.draw_polyline(pts, Color("d6f5ffd9"), 1.3, true)
		c.draw_line(pts[0], pts[1], ACCENT, 2, true)
	if _mini_haul:
		_draw_haul_area(c, bounds, _mini_view, true)
	var pack = main.s.pack_van()
	if pack != null and _mini_view.has_point(pack.pos):
		var pos: Vector2 = (pack.pos - origin) * step
		c.draw_circle(pos, 4.5, INK)
		c.draw_circle(pos, 3.1, Game.PackVan.COLOR)
	for v in main.s.couriers:
		if _mini_view.has_point(v.pos):
			var p: Vector2 = (v.pos - origin) * step
			c.draw_circle(p, 3.5, INK)
			c.draw_circle(p, 2.3, Color(Game.Distribution.VEHICLES[v.kind].color))
	var s = main.s
	for i in s.cars.size():
		if s.in_car and i + 1 == s.car_no:
			continue
		var car: Dictionary = s.cars[i]
		var at := (Vector2(car.x, car.y) - origin) * step
		if bounds.has_point(at):
			var marker := Rect2(at - Vector2(5, 5), Vector2(10, 10))
			c.draw_rect(marker, INK)
			c.draw_rect(marker.grow(-2), ACCENT)
	if Field.active(s):
		var target := Field.target(s)
		FieldPanel.draw_marker(c, (target - origin) * step, (Field.FIELD_RADIUS if target == Field.SITE else Field.HOME_RADIUS) * step.x, bounds, false, true)
	var dot: Vector2 = (s.player - origin) * step
	if s.in_car:
		var forward := Vector2(-sin(s.car.dir), -cos(s.car.dir))
		var side := forward.orthogonal()
		var arrow := PackedVector2Array([dot + forward * 9, dot - forward * 6 + side * 6, dot - forward * 3, dot - forward * 6 - side * 6])
		var outline := arrow.duplicate()
		outline.append(arrow[0])
		c.draw_polyline(outline, INK, 5, true)
		c.draw_polyline(outline, Color.WHITE, 2.5, true)
		c.draw_colored_polygon(arrow, Color("ff7139"))
	else:
		c.draw_circle(dot, 5, INK, true, -1, true)
		c.draw_circle(dot, 3.5, Color.WHITE, true, -1, true)
		c.draw_circle(dot, 2.4, Color("ff7139"), true, -1, true)
	c.draw_rect(bounds, Color("6587a284"), false, 1)
	var north := Vector2(sz.x - 15, 16)
	c.draw_circle(north, 11, Color("101e2dcc"), true, -1, true)
	c.draw_colored_polygon(PackedVector2Array([north + Vector2(0, -8), north + Vector2(6, 5), north + Vector2(0, 2), north + Vector2(-6, 5)]), Color.WHITE)
	c.draw_rect(Rect2(5, sz.y - 23, 19, 18), Color("101e2dcc"))
	c.draw_string(c.get_theme_default_font(), Vector2(9, sz.y - 10), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e1f3ff"))

func _update_minimap(dt: float) -> void:
	if mini_panel == null:
		return
	var s = main.s
	var short := streamlined()
	var show: bool = main.view == "floor" and s.phase == "floor" and not map_visible() and flow_id < 0 and (not short or s.in_car)
	# Kartan krymper vid behov. Granskaren får plats även över en full ryggsäck.
	var clearance := 98.0 if short else 162.0
	var pack_end: float = 68.0 if short else pack_label.get_parent().get_parent().get_global_rect().end.y
	var available := root.size.y - clearance - 18 - pack_end
	var details := inspector_panel.size.y + 8 if inspector_panel.visible else 0.0
	var scale_factor := minf(1.0, (available - details) / maxf(1, mini_panel.size.y))
	show = show and scale_factor >= 0.48
	mini_panel.visible = show
	var lift := 0.0
	if show:
		mini_panel.position.y = root.size.y - clearance - mini_panel.size.y
		mini_panel.pivot_offset = Vector2(0, mini_panel.size.y)
		mini_panel.scale = Vector2.ONE * scale_factor
		lift = mini_panel.size.y * scale_factor + 8
	var bottom := -clearance - lift
	if inspector_panel.offset_bottom != bottom:
		inspector_panel.offset_top = bottom
		inspector_panel.offset_bottom = bottom
	if not show:
		return
	_update_mini_content(dt)

func _update_mini_content(dt: float) -> void:
	var s = main.s
	var center = _mini_center()
	var previous := _mini_view.size
	_mini_view = _mini_region(center)
	if _mini_view.size != previous or _mini_haul != (center != null):
		_mini_haul = center != null
		_mini_controls()
		mini_t = 0.0
	mini_overlay.queue_redraw()
	mini_t -= dt
	# Utsnittet flyttas varje bildruta. Läs bara in ny terräng när marginalen tar slut.
	var refill := _mini_texture == null or not Rect2(_mini_buffer).encloses(_mini_view.intersection(MINI_WORLD))
	if mini_t > 0.0 and not refill and _map_game_id == s.get_instance_id():
		return
	mini_t = 0.5
	if not _map_base_ready(s):
		return
	var size := Vector2i(_mini_view.size) + MINI_MARGIN * 2
	if refill or _mini_buffer.size != size:
		var corner := Vector2i(_mini_view.position.floor()) - MINI_MARGIN
		_mini_buffer = Rect2i(corner.clamp(Vector2i(MINI_WORLD.position), Vector2i(MINI_WORLD.end) - size), size)
	var relays: Array = s.relays().map(func(e): return s.relay_online(e))
	var key := [_mini_buffer, s.world.get_instance_id(), s.world.rev, s.troubles(), relays, s.exploration.revision]
	if key == _mini_key:
		return
	_mini_key = key
	var img := _map_image(s, 1, "", _mini_buffer)
	if _mini_texture == null or _mini_texture.get_size() != Vector2(size):
		_mini_texture = ImageTexture.create_from_image(img)
	else:
		_mini_texture.update(img)

## Var kartbilden faktiskt ritas i rutan: den håller formen, så det kan bli kanter runtom.
func _map_draw_rect() -> Rect2:
	return Rect2(Vector2.ZERO, map_rect.size)

## Bara ikoner som faktiskt ritas får träff. Flera fält kan ligga
## tätt i översikten, välj i så fall det närmaste under pekaren.
func _field_at(s, pointer: Vector2, region: Rect2, dr: Rect2) -> Dictionary:
	var best := {}
	var radius := 16.5 if map_zoom else 12.5
	for field in map_fields(s):
		if not region.has_point(field.at) or (map_panel.ore != "" and field.item != map_panel.ore):
			continue
		var point: Vector2 = dr.position + (field.at - region.position) / region.size * dr.size
		var distance := pointer.distance_to(point)
		if distance <= radius:
			radius = distance
			best = field
	return best

func _on_map_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	var dr := _map_draw_rect()
	if dr.size.x <= 1.0 or dr.size.y <= 1.0:
		return
	var s = main.s
	var reg := map_region(s)
	var u: Vector2 = (ev.position - dr.position) / dr.size
	var wx: int = reg.position.x + floori(clampf(u.x, 0.0, 0.9999) * reg.size.x)
	var wy: int = reg.position.y + floori(clampf(u.y, 0.0, 0.9999) * reg.size.y)
	# scrollhjulet zoomar in där pekaren är, och ut igen
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
		if not map_zoom:
			map_vehicle = 0
			map_zoom = true
			map_focus = Vector2(wx + 0.5, wy + 0.5)
			map_zoom_btn.text = B.t("Whole world")
			map_t = 0.0
		return
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if map_zoom:
			map_vehicle = 0
			map_panel.hub_id = 0
			map_zoom = false
			map_focus = null
			map_zoom_btn.text = B.t("Zoom in")
			map_t = 0.0
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if not dr.has_point(ev.position): # klick i kanten bredvid kartbilden
		return
	for no in map_panel.marks:
		var marker: Vector2 = map_panel.marks[no]
		if Rect2(marker - Vector2(14,11), Vector2(28,22)).has_point(ev.position):
			var truck = s.auto_truck(no)
			if truck != null and truck.state in ["blocked", "detour"]:
				show_lines(truck.line, truck.id)
			else:
				focus_vehicle(no)
			return
	for v in s.couriers:
		if Rect2(reg).has_point(v.pos):
			var p: Vector2 = dr.position + (v.pos - Vector2(reg.position)) / Vector2(reg.size) * dr.size
			if p.distance_to(ev.position) <= 9:
				show_distribution(true, v.home, false, v.id)
				return
	for id in map_panel.hub_marks:
		if ev.position.distance_to(map_panel.hub_marks[id]) < 15:
			map_panel.focus_hub(id)
			return
	var pack = s.pack_van()
	if pack != null and Rect2(reg).has_point(pack.pos):
		var point: Vector2 = dr.position + (pack.pos - Vector2(reg.position)) / Vector2(reg.size) * dr.size
		if point.distance_to(ev.position) <= 13.0:
			show_pack()
			return
	for key in _freight_marks:
		if ev.position.distance_to(_freight_marks[key]) <= 11.0:
			var c = s.carrier_by_id(key)
			if c != null:
				show_lines(c.line, c.id)
				return
	if s.relay_covering(wx, wy) != null or s.relay_dark_covering(wx, wy) != null:
		main.play("click", -10.0)
		main.enter_remote(Vector2(wx + 0.5, wy + 0.5))
		return
	var field := _field_at(s, ev.position, Rect2(reg), dr)
	if not field.is_empty():
		main.play("click", -12.0)
		map_panel.guide_to(field.at, field.item)
		return
	if Vector2(wx, wy).distance_to(s.player) <= maxf(s.reach(), 16.0):
		main.play("click", -12.0)
		main.stop_remote()
		show_map(false)
		return
	if not s.exploration.known(Vector2(wx, wy)):
		main.err(B.t("Unexplored. Walk or drive closer to map this area."))
		return
	main.err(B.t("No field relay covers that spot. Place a powered field relay there first."))

static func _map_color(it: String) -> Color:
	match it:
		"metall": return Color("c2c8d2")
		"koppar": return Color("e08a45")
		"kisel": return Color("7f95ff")
		"kol": return Color("15161a")
		"kristall": return Color("c58cff")
		"is": return Color("d8f6ff")
	return B.item_color(it)

var _first_map_world := 0

func show_power_map() -> void:
	show_map(true)
	map_panel.set_power(true)

func show_map(v: bool) -> void:
	_set_window(map_panel, v)
	if v:
		var s = main.s
		# I början ryms den utforskade trakten i närbild. Respektera sedan
		# spelarens zoom samt särskilda hopp till lager och fordon.
		if _first_map_world != s.get_instance_id():
			_first_map_world = s.get_instance_id()
			s.exploration.update(s)
			if map_vehicle == 0 and map_focus == null and map_item.is_empty():
				map_zoom = s.exploration.fits_near(s.player, MAP_NEAR)
		map_t = 0.0
		map_relays_key = ""

func map_visible() -> bool:
	return map_panel.visible

const Scenery = preload("res://scripts/scenery.gd")
const Game = preload("res://scripts/sim/game.gd")
const GridView = preload("res://scripts/grid_view.gd")
var _map_land: Image = null # skog, äng, berg och sjöar: ändras aldrig, så den ritas en enda gång
var _map_thread: Thread = null
const MAP_NEAR := Vector2i(160, 132) # så många rutor visar den inzoomade kartan
var map_zoom := false
var map_focus = null # Vector2: dit scrollhjulet zoomade; null = runt gubben
var map_zoom_btn: Button
var _mini_key := []
var mini_panel: PanelContainer # minikartan i nedre vänstra hörnet
var mini_rect: Control
var mini_overlay: Control
const MINI_WORLD := Rect2(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
const MINI_MARGIN := Vector2i(16, 16)
var _mini_view := Rect2()
var _mini_buffer := Rect2i()
var _mini_texture: ImageTexture
var mini_t := 0.0
# Samma bildförhållande i varje steg. Lagerområdet får alltid plats, även i närvyn.
const MINI_SIZES := [Vector2i(96, 76), Vector2i(120, 95), Vector2i(168, 133), Vector2i(216, 171)]
const MINI_DEFAULT := 1
const MINI_HAUL := 2
var _mini_in: Button
var _mini_out: Button
var _mini_width: Label
var _mini_haul := false
var _mini_depot := -1
var _mini_at_pick := Vector2.INF
const MINI_W := 230.0 # bredd på skärmen
var _map_base: Image = null
var _map_ore: Image
var _map_game_id := 0
var _mapped_ores := []
var _building_layer: Image
var _building_key := []
var _world_map_key := []

## Vegetationen följer skogens 4×4-rutor. Berg och strandlinjer följer terrängens exakta rutor.
static func _map_land_image() -> Image:
	var img := Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGBA8)
	img.fill(Color("385e51"))
	var x0: int = B.WORLD_X0
	var y0: int = B.WORLD_Y0
	for by in range(0, B.WORLD_H, 4):
		for bx in range(0, B.WORLD_W, 4):
			var bio: String = Scenery.biome(x0 + bx + 2, y0 + by + 2)
			if bio != "":
				img.fill_rect(Rect2i(bx, by, 4, 4), Color("234637") if bio == "skog" else Color("56775a"))
	var baked := Game.terrain.size() == B.WORLD_W * B.WORLD_H
	var rock := Color("77766e")
	var lake := Color("24618d")
	for y in B.WORLD_H:
		var row := y * B.WORLD_W
		for x in B.WORLD_W:
			var t: int = Game.terrain[row + x] if baked else Game.GROUND.find(Game.terrain_at(x0 + x, y0 + y))
			if t > 0:
				img.set_pixel(x, y, rock if t == 1 else lake)
	return img

func _exit_tree() -> void:
	if _map_thread != null:
		_map_thread.wait_to_finish()
		_map_thread = null

## Behåll malmlagret när landskapstråden är klar och när spelaren öppnar kartan igen.
func _ore_layer(s) -> Image:
	var x0: int = B.WORLD_X0
	var y0: int = B.WORLD_Y0
	var img := Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGBA8)
	for c in s.ore:
		if s.ore[c] not in _mapped_ores:
			continue
		var px: int = c.x - x0
		var py: int = c.y - y0
		if px < 0 or py < 0 or px >= B.WORLD_W or py >= B.WORLD_H:
			continue
		img.set_pixel(px, py, _map_color(s.ore[c]) if s.ore_left(c.x, c.y) > 0 else Color(0.33, 0.29, 0.22))
	for r in [B.GARAGE, B.DELIVERY]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				img.set_pixel(x - x0, y - y0, Color(0.6, 0.6, 0.57))
	return img

## Rutorna som kartan visar: hela världen, eller trakten runt gubben (eller runt det man scrollzoomade på).
func map_region(s) -> Rect2i:
	if not map_zoom:
		return Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var cen: Vector2 = map_focus if map_focus != null else s.player
	var x: int = clampi(floori(cen.x) - MAP_NEAR.x / 2, B.WORLD_X0, B.WORLD_X1 - MAP_NEAR.x)
	var y: int = clampi(floori(cen.y) - MAP_NEAR.y / 2, B.WORLD_Y0, B.WORLD_Y1 - MAP_NEAR.y)
	return Rect2i(x, y, MAP_NEAR.x, MAP_NEAR.y)

## Markbilden som kartan och minikartan ritar på. Landskapet byggs i en tråd första gången.
func _map_base_ready(s) -> bool:
	s.exploration.update(s)
	var available: Dictionary = s.item_catalog()
	var ores := B.RAW.filter(func(it): return available.has(it))
	if _map_game_id != s.get_instance_id() or _mapped_ores != ores:
		_map_game_id = s.get_instance_id()
		_mapped_ores = ores
		_map_ore = _ore_layer(s)
		_map_base = null
	if _map_land == null:
		# landskapet ritas i en egen tråd (det tar en knapp sekund). Tills det är klart visas bara gräsmark.
		if _map_thread == null:
			Game.keep_clear(0.0, 0.0) # så att tråden inte är den som bygger fältens register
			_map_thread = Thread.new()
			_map_thread.start(_map_land_image)
		elif not _map_thread.is_alive():
			_map_land = _map_thread.wait_to_finish()
			_map_thread = null
			_map_base = null
	if _map_base == null:
		_mini_key = []
		_building_key = []
		_world_map_key = []
		if _map_land:
			_map_base = _map_land.duplicate()
		else:
			_map_base = Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGBA8)
			_map_base.fill(Color("385e51"))
		_map_base.blend_rect(_map_ore, Rect2i(Vector2i.ZERO, _map_ore.get_size()), Vector2i.ZERO)
	return true

func ore_depleted(c: Vector2i) -> void:
	_mini_key = []
	_world_map_key = []
	_building_key = []
	_map_fields_key = ""
	var p := c - Vector2i(B.WORLD_X0, B.WORLD_Y0)
	if _map_ore and Rect2i(Vector2i.ZERO, _map_ore.get_size()).has_point(p):
		_map_ore.set_pixelv(p, Color(0.33, 0.29, 0.22))
		if _map_base:
			_map_base.set_pixelv(p, Color(0.33, 0.29, 0.22))

## Linjer och distribution ritar körvägar över samma mörker som på kartan.
var _cover_texture: ImageTexture
var _cover_key := []

func map_cover(s) -> ImageTexture:
	var key := [s.get_instance_id(), s.exploration.revision]
	if key != _cover_key:
		_cover_key = key
		if _cover_texture == null:
			_cover_texture = ImageTexture.create_from_image(s.exploration.mask())
		else:
			_cover_texture.update(s.exploration.mask())
	return _cover_texture

## Hela världen med byggnader, reläringar, fel, bil och gubbe. `small` är markörstorleken:
## 1 på den inzoomade kartan och minikartan, 3 på kartan över hela världen.
## Kartbilden över `reg` (hela världen om inget sägs). Bara den delen byggs: minikartan ritas om två gånger
## i sekunden, och hela världen i varje omritning gav ett hack i bilden.
func _map_structures(s) -> Image:
	# Både stora kartan och minikartan kan beskära samma lager.
	var key := [s.world.get_instance_id(), s.world.rev, s.relays().map(func(e): return s.relay_online(e))]
	if key == _building_key:
		return _building_layer
	var same_world: bool = not _building_key.is_empty() and _building_key[0] == key[0]
	var changes = s.world.changes_since(_building_key[1]) if same_world else null
	var x0 := B.WORLD_X0
	var y0 := B.WORLD_Y0
	var mw := B.WORLD_W
	var mh := B.WORLD_H
	var bounds := Rect2i(0, 0, mw, mh)
	var img: Image = _building_layer
	var parts: Array = s.world.entities
	if same_world and (key[1] == _building_key[1] or changes != null):
		# Återställ rivna ytor från markbilden. Läs dagens innehåll först
		# efter alla ändringar, även om samma ruta byggts om flera gånger.
		var dirty := {}
		if changes != null:
			for change in changes:
				var patch := Rect2i(change[1] - x0, change[2] - y0, change[3], change[4]).intersection(bounds)
				if not patch.has_area():
					continue
				img.blit_rect(_map_base, patch, patch.position)
				for y in range(patch.position.y, patch.end.y):
					for x in range(patch.position.x, patch.end.x):
						var e = s.world.at(x + x0, y + y0)
						if e != null:
							dirty[e.id] = e
		if _building_key[2] != key[2]:
			for e in s.relays():
				dirty[e.id] = e
		parts = dirty.values()
	else:
		img = _map_base.duplicate()
	_building_key = key
	for e in parts:
		if e.x >= x0 + mw or e.y >= y0 + mh or e.x + e.w <= x0 or e.y + e.h <= y0:
			continue
		var col := Color(0.16, 0.17, 0.2)
		match e.kind:
			"instance": col = Color("4aa0e8")
			"drill": col = Color("e0b040")
			"power": col = Color("fff06a")
			"rela": col = Color("4ce8ff") if s.relay_online(e) else Color("ff6a4a")
			"workbench": col = Color("b07a45")
			"sink": col = Color(0.85, 0.85, 0.8)
			"odling": col = Color("8fcf52")
			"vatska": col = Color("4aa8e8")
		img.fill_rect(Rect2i(e.x - x0, e.y - y0, e.w, e.h).intersection(bounds), col)
	_building_layer = img
	return img

func _map_image(s, small: int, item := "", reg := Rect2i()) -> Image:
	if reg.size.x <= 0:
		reg = Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var x0: int = reg.position.x
	var y0: int = reg.position.y
	var mw: int = reg.size.x
	var mh: int = reg.size.y
	var bounds := Rect2i(0, 0, mw, mh)
	var img: Image = _map_structures(s).get_region(Rect2i(x0 - B.WORLD_X0, y0 - B.WORLD_Y0, mw, mh))
	s.exploration.cover(img, reg.position)
	var wide: bool = small > 1
	# fältreläer: tydlig 40-rutors täckningsring
	for e in s.relays():
		var on: bool = s.relay_online(e)
		var cx: float = e.x + e.w / 2.0 - x0
		var cy: float = e.y + e.h / 2.0 - y0
		var rcol := Color("4ce8ff") if on else Color("ff6a4a")
		var steps := 240
		for si in steps:
			if not on and (si / 6) % 2 == 1:
				continue # streckad ring när reläet saknar el
			var a := TAU * float(si) / float(steps)
			var rx := roundi(cx + cos(a) * B.RELAY_RADIUS)
			var ry := roundi(cy + sin(a) * B.RELAY_RADIUS)
			if wide:
				var patch := Rect2i(rx - 1, ry - 1, 3, 3)
				if patch.intersects(bounds):
					img.fill_rect(patch.intersection(bounds), rcol)
			elif bounds.has_point(Vector2i(rx, ry)):
				img.set_pixel(rx, ry, rcol)
		var rb := 4 if wide else 2
		for dy in range(-rb, rb + 1):
			for dx in range(-rb, rb + 1):
				var q := Vector2i(roundi(cx) + dx, roundi(cy) + dy)
				if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
					img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == rb or absi(dy) == rb) else rcol)
	# lagren som har den utpekade varan: vit ram i varans färg
	if item != "":
		var mb := 5 if wide else 2
		var mcol: Color = B.item_color(item)
		for d in map_panel.locations(s, item):
			for dy in range(-mb, mb + 1):
				for dx in range(-mb, mb + 1):
					var q := Vector2i(int(d.x) - x0 + dx, int(d.y) - y0 + dy)
					if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
						img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == mb or absi(dy) == mb) else mcol)
	# det som står still: en fyrkant med vit kant, så att den syns också på kartan över hela världen
	var tb := 4 if wide else (1 if s.troubles().size() > 40 else 2)
	for t in s.troubles():
		var tc: Color = GridView.trouble_color(t.kind)
		var marker := Rect2i(floori(t.x) - x0 - tb, floori(t.y) - y0 - tb, 2 * tb + 1, 2 * tb + 1)
		if bounds.intersects(marker):
			img.fill_rect(marker.intersection(bounds), Color("272d38") if tb == 1 else Color.WHITE)
			img.fill_rect(marker.grow(-1).intersection(bounds), tc)
	return img

func _update_map() -> void:
	var s = main.s
	map_panel.power_btn.visible = s.power_required() and not s.lunar
	if map_panel.power.visible:
		_map_base_ready(s)
		map_panel.power.refresh()
		return
	map_lines.visible = s.has_unlock("barare")
	map_zoom_btn.text = B.t("Whole world") if map_zoom else B.t("Zoom in")
	if map_vehicle > 0 and map_vehicle <= s.cars.size():
		var c: Dictionary = s.cars[map_vehicle - 1]
		map_focus = Vector2(c.x, c.y)
	map_panel.update_vehicles(s)
	_map_base_ready(s)
	for it in map_panel.resources:
		# Ett uttryckligt tips från rådgivaren får peka ut just sitt sökmål.
		map_panel.resources[it].visible = it in _mapped_ores or map_panel.ore == it
	map_panel.update_exploration(s)
	# snabbknappar för reläerna i kartfönstret
	var rlist: Array = s.relays()
	var rparts := []
	for e in rlist:
		rparts.append("%d:%d" % [e.id, 1 if s.relay_online(e) else 0])
	var rkey := "relays/" + "|".join(rparts)
	if rkey != map_relays_key:
		map_relays_key = rkey
		for c in map_relays_box.get_children():
			c.queue_free()
		if not rlist.is_empty():
			map_relays_box.add_child(_group_label(B.t("Field relay")))
		for i in rlist.size():
			var re: Dictionary = rlist[i]
			var on: bool = s.relay_online(re)
			var rpos := Vector2(re.x + re.w / 2.0, re.y + re.h / 2.0)
			var st: Dictionary = s.relay_stats(re)
			var lbl := B.t("Field relay %d · %s") % [i + 1, B.t("online") if on else B.t("no power")]
			var tip := B.t("Jump to field relay %d (%d storages, %d idle apprentices)") % [i + 1, st.depots, st.idle]
			var link := _button(str(i + 1), func(): main.enter_remote(rpos), lbl + "\n" + tip)
			link.icon = Models.icons.tool_icon({"kind": "rela"})
			link.add_theme_constant_override("icon_max_width", 23)
			link.add_theme_color_override("font_color", MINT if on else Color("ff7967"))
			map_relays_box.add_child(link)
	# lagren: vad som finns totalt, och var den valda varan ligger
	var regional = map_panel.update_hubs(s)
	var totals: Dictionary = s.stock_totals() if regional == null else regional.inv
	if map_item != "" and not totals.has(map_item):
		map_item = ""
	var skey := str(map_panel.hub_id) + "/" + str(totals) + map_item + str(Vector2i(s.player)) + "/" + str(map_panel.hubs.size())
	if skey != map_stock_key:
		map_stock_key = skey
		map_panel.update_stock(s, totals)
	var region := map_region(s)
	var locations: Array = [] if map_item == "" else map_panel.locations(s, map_item).map(func(d): return d.id)
	map_panel.detail.visible = map_zoom
	map_panel.aspect.ratio = float(region.size.x) / region.size.y
	var layer_key := [s.world.get_instance_id(), region, s.exploration.revision]
	var details := [s.world.rev, rkey, s.troubles(), map_item, locations]
	if map_zoom:
		map_panel.detail.update_plan(s, region, details)
	else:
		layer_key.append_array(details)
	if layer_key != _world_map_key:
		_world_map_key = layer_key
		var img: Image
		if map_zoom:
			# Bara mark och upptäckta fyndigheter i texturen. Fabriken ritas
			# i skärmens upplösning, oberoende av hur många rutor den visar.
			img = _map_base.get_region(Rect2i(region.position - Vector2i(B.WORLD_X0, B.WORLD_Y0), region.size))
			s.exploration.cover(img, region.position)
			map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		else:
			img = _map_image(s, 3, map_item, region)
			map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if map_rect.texture == null or map_rect.texture.get_size() != Vector2(img.get_size()):
			map_rect.texture = ImageTexture.create_from_image(img)
		else:
			(map_rect.texture as ImageTexture).update(img)
	map_panel.marks_layer.queue_redraw()

## Om någon lärling är på väg till lagret med varan, och annars varför ingen kommer.
static func _protected_text(hs: Dictionary) -> String:
	return B.t("%s is protected at (%d, %d). Stock must exceed %d.") % [B.item_name(hs.item), hs.x, hs.y, hs.limit]

static func haul_status_text(hs: Dictionary) -> String:
	if hs.why == "no_path":
		return "[color=#ffb347]" + B.t("Apprentice %d cannot get through.") % hs.robot + "[/color]"
	if hs.why == "minimum":
		return "[color=#ffb347]" + _protected_text(hs) + "[/color]"
	if hs.why == "vehicle":
		return "[color=#8fe08f]" + B.t("%d booked or on the way · %d by vehicle") % [hs.amount,hs.vehicles] + "[/color]"
	if hs.why == "filtered":
		return "[color=#ffb347]" + B.t("The apprentice filter blocks this item.") + "[/color]"
	if hs.why == "vehicles_only":
		return "[color=#ffb347]" + B.t("Apprentices off. Check the distribution links.") + "[/color]"
	if int(hs.coming) > 0:
		return "[color=#8fe08f]" + (B.t("1 apprentice is on its way with %d") % int(hs.amount) if int(hs.coming) == 1 else B.t("%d apprentices are on their way with %d") % [int(hs.coming), int(hs.amount)]) + "[/color]"
	match hs.why:
		"full": return "[color=#ffb347]" + B.t("Nobody delivers: the storage is full") + "[/color]"
		"far": return "[color=#ffb347]" + B.t("Nearest surplus is %d tiles away. The limit is %d.") % [ceili(hs.distance),int(B.HAUL_RANGE)] + "[/color]"
		"nosource": return "[color=#ffb347]" + B.t("Nobody delivers: no storage within %d tiles has any to spare") % int(B.HAUL_RANGE) + "[/color]"
		"noidle": return "[color=#ffb347]" + B.t("Nobody delivers: every apprentice has a chore. Only those without one carry between storages") + "[/color]"
	return "[color=#aaaaaa]" + B.t("Nobody is on the way yet: the idle apprentices are busy or too far away") + "[/color]"

var _map_fields: Array = []
var _map_fields_key := ""

## Malmfälten som kartan märker ut: varje sammanhängande fält med sin vara och sin mittpunkt.
func map_fields(s) -> Array:
	var visible_fields := []
	for field in _deposits(s):
		if s.exploration.known(field.at) and (field.item in _mapped_ores or field.item == map_panel.ore):
			visible_fields.append(field)
	return visible_fields

func _deposits(s) -> Array:
	var key := "%d:%d" % [s.get_instance_id(), s.ore.size()]
	if key == _map_fields_key:
		return _map_fields
	_map_fields_key = key
	_map_fields = []
	var seen := {}
	for c0 in s.ore:
		if seen.has(c0):
			continue
		var it: String = s.ore[c0]
		var sum := Vector2.ZERO
		var n := 0
		var left := false
		var queue := [c0]
		seen[c0] = true
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			sum += Vector2(c.x + 0.5, c.y + 0.5)
			n += 1
			left = left or s.ore_left(c.x, c.y) > 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if not seen.has(q) and s.ore.get(q, "") == it:
					seen[q] = true
					queue.append(q)
		if left and n >= 4:
			_map_fields.append({"item": it, "at": sum / n, "n": n})
	return _map_fields

## Dämpade linjer bakom fyndigheterna. Klick på en bärare går direkt
## till dess linje. Den stora linjekartan visar varje enskilt stopp.
func _draw_freight(at: Callable, inside: Rect2) -> void:
	var s = main.s
	_freight_marks.clear()
	if not map_item.is_empty():
		return
	var drawn := {}
	for c in s.carriers:
		if not drawn.has(c.line):
			drawn[c.line] = true
			var entry = s.line_by_id(c.line)
			var pts := PackedVector2Array()
			for st in entry.route:
				pts.append(at.call(st.p))
			if not Game.route_open(entry.route):
				pts.append(pts[0])
			if pts.size() >= 2:
				map_panel.marks_layer.draw_polyline(pts, Color("0d192bd9"), 5.0, true)
				map_panel.marks_layer.draw_polyline(pts, Color("6cf6dbcc"), 2.0, true)
		if c.has("truck") and is_same(c.owner, s.garage):
			continue # fordonskartan ritar redan den egna lastbilen med rätt nummer
		var pos := Vector2(c.x, c.y)
		if inside.has_point(pos):
			_freight_marks[c.id] = at.call(pos)

func _draw_carrier_marks() -> void:
	for id in _freight_marks:
		var p: Vector2 = _freight_marks[id]
		var ring := PackedVector2Array([p+Vector2(0,-11), p+Vector2(11,0), p+Vector2(0,11), p+Vector2(-11,0), p+Vector2(0,-11)])
		map_panel.marks_layer.draw_colored_polygon(ring.slice(0, 4), Color("132130"))
		map_panel.marks_layer.draw_polyline(ring, MINT, 1.8, true)
		map_panel.marks_layer.draw_string(ThemeDB.fallback_font, p+Vector2(-10, 4), str(id), HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color.WHITE)

## Ikonerna ovanpå kartbilden: vad varje malmfält är, och var den valda varan ligger i lagren.
func _draw_map_icons() -> void:
	if map_rect.texture == null:
		return
	var s = main.s
	var dr := _map_draw_rect()
	var reg := map_region(s)
	var at := func(w: Vector2) -> Vector2:
		return dr.position + (w - Vector2(reg.position)) / Vector2(reg.size) * dr.size
	var inside := Rect2(Vector2(reg.position), Vector2(reg.size))
	_draw_freight(at, inside)
	var pack = s.pack_van()
	if pack != null:
		var path := PackedVector2Array([at.call(pack.pos)])
		for i in range(pack.way,pack.path.size()):
			path.append(at.call(pack.path[i]))
		if path.size() > 1:
			map_panel.marks_layer.draw_polyline(path, Game.PackVan.COLOR, 2.4, true)
		if inside.has_point(pack.pos):
			var point: Vector2 = at.call(pack.pos)
			map_panel.marks_layer.draw_circle(point, 13, INK)
			map_panel.marks_layer.draw_arc(point, 13.0, 0, TAU, 22, Game.PackVan.COLOR, 1.7, true)
			map_panel.marks_layer.draw_texture_rect(pack_icon(),Rect2(point-Vector2(12,12),Vector2(24,24)),false)
	for v in s.couriers:
		var col := Color(Game.Distribution.VEHICLES[v.kind].color)
		for leg in v.legs:
			var points := PackedVector2Array()
			for p in leg.path:
				points.append(at.call(p))
			if points.size() > 1:
				map_panel.marks_layer.draw_polyline(points, Color(col, 0.8), 2.4, true)
		if v.has("detour"):
			var bypass := PackedVector2Array()
			for pt in Game.Road.remaining(v):
				bypass.append(at.call(pt))
			map_panel.marks_layer.draw_polyline(bypass, ACCENT, 3.0, true)
		if inside.has_point(v.pos):
			if v.state == "blocked":
				map_panel.marks_layer.draw_circle(at.call(v.pos), 8, DANGER, true, -1, true)
			map_panel.marks_layer.draw_circle(at.call(v.pos),5,INK)
			map_panel.marks_layer.draw_circle(at.call(v.pos),3,col)
	for f in map_fields(s):
		if not inside.has_point(f.at) or (map_panel.ore != "" and f.item != map_panel.ore):
			continue
		var sz := 26.0 if map_zoom else 20.0
		var p: Vector2 = at.call(f.at)
		map_panel.marks_layer.draw_circle(p, sz * 0.62, Color(0.05, 0.06, 0.08, 0.6))
		map_panel.marks_layer.draw_texture_rect(item_icon(f.item), Rect2(p - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false)
	if map_item != "":
		var tex := item_icon(map_item)
		for d in map_panel.locations(s, map_item):
			var w := Grid.storage_center(d)
			if not inside.has_point(w):
				continue
			var p: Vector2 = at.call(w)
			map_panel.marks_layer.draw_circle(p, 17.0, Color.WHITE)
			map_panel.marks_layer.draw_circle(p, 15.0, Color(0.08, 0.09, 0.12))
			map_panel.marks_layer.draw_texture_rect(tex, Rect2(p - Vector2(13, 13), Vector2(26, 26)), false)

	_draw_haul_area(map_panel.marks_layer, dr, Rect2(reg), false)
	_draw_carrier_marks()
	map_panel.draw_vehicles(at, inside, dr)
	map_panel.draw_hubs(at, inside, dr)
	var scale: float = dr.size.x / reg.size.x
	if s.fieldwork.get("surveyed", false):
		FieldPanel.draw_marker(map_panel.marks_layer, at.call(Field.SITE), Field.FIELD_RADIUS * scale, dr, true, false)
	if Field.active(s):
		var target := Field.target(s)
		FieldPanel.draw_marker(map_panel.marks_layer, at.call(target), (Field.FIELD_RADIUS if target == Field.SITE else Field.HOME_RADIUS) * scale, dr, false, false)

## Läget i en odlingsbädd: träden och jorden.
static func _bed_text(e: Dictionary) -> String:
	var ripe: int = Game.bed_ripe(e)
	var empty: int = Game.bed_empty(e)
	var growing: int = B.BED_PLOTS - ripe - empty
	var parts := []
	if ripe > 0:
		parts.append(B.t("[color=#ffb52e][b]%d ripe[/b][/color]") % ripe)
	if growing > 0:
		var most := 0
		for p in e.plots:
			if int(p) < B.GROW_TICKS:
				most = maxi(most, int(p))
		parts.append(B.t("%d growing (%d %%)") % [growing, most * 100 / B.GROW_TICKS])
	if empty > 0:
		parts.append(B.t("%d empty") % empty)
	var pct: int = int(e.fert) * 100 / B.FERT_MAX
	var soil: String = B.t("Soil: [b]%d %%[/b] fertile") % pct
	if int(e.fert) < B.FERT_SLOW:
		soil = B.t("[color=#ffb060]Soil: [b]%d %%[/b] fertile. Worn out: the trees grow at half speed. Dig in saplings or let it rest.[/color]") % pct
	return " · ".join(parts) + "\n" + soil

## Raden om el för en borr eller container.
func _power_text(e: Dictionary) -> String:
	var s = main.s
	if not s.power_required():
		return ""
	var kw: float = s.power_demand_of(e)
	if e.get("net", -1) < 0:
		return B.t("\n[color=#ff7a6a][b]No power – standing still.[/b] Wants %d kW. Place a power pole or a power plant within %d tiles.[/color]") % [kw, B.POWER_REACH]
	var p: float = e.get("pw", 0.0)
	if p <= 0.0:
		return B.t("\n[color=#ff7a6a][b]The grid has no power – standing still.[/b] Wants %d kW. Connect a generator or supply fuel or batteries.[/color]") % kw
	if p < 0.999:
		return B.t("\n[color=#ffb060]Power: %d kW, but the grid only covers %d %% of the speed.[/color]") % [kw, roundi(p * 100)]
	return B.t("\n[color=#ffe14a]Power: %d kW[/color]") % kw

# ---------- receptbok (K) ----------

var book_panel: PanelContainer
var book_list: VBoxContainer
var book_right: VBoxContainer
var book_item := ""
var book_key := ""
var book_list_key := ""
var book_groups := []
var book_rows := {}
var book_empty: VBoxContainer
var liquid_book := preload("res://scripts/liquid_book.gd").new()
var book_liquids: Button
var book_all: Button

## Grundreceptet för en vara (inte ritningarna), eller "" för råvaror.
static func main_recipe(item: String) -> String:
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		if r.output == item and not r.has("name"):
			return rid
	return ""

static func alt_recipes(item: String) -> Array:
	var out := []
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		if r.output == item and r.has("name"):
			out.append(rid)
	return out

static func machine_of(rid: String) -> String:
	for mt in B.MACHINES:
		var d: Dictionary = B.MACHINES[mt]
		if d.fixed == rid or d.get("by_input", {}).values().has(rid) or d.get("recipes", []).has(rid):
			return mt
	return "montering"

## Går receptet att använda just nu?
func recipe_known(rid: String) -> bool:
	return main.s.recipe_known(rid)

## Produktionssteg som sker i världen och därför inte finns i B.RECIPES.
const BOOK_STATIONS := Game.STATIONS

## Råvaror som går åt för `qty` av varan, hela vägen ner.
static func raw_need(item: String, qty: float, totals: Dictionary) -> void:
	if BOOK_STATIONS.has(item):
		var part: Dictionary = B.FLUID_PARTS[BOOK_STATIONS[item]]
		var runs: float = qty / part.items[item]
		for it in part.solid:
			raw_need(it, runs * part.solid[it], totals)
		for f in part.ins:
			totals[f] = totals.get(f, 0.0) + runs * part.ins[f]
		return
	var rid := main_recipe(item)
	if rid == "":
		totals[item] = totals.get(item, 0.0) + qty
		return
	var r: Dictionary = B.RECIPES[rid]
	var batches: float = qty / float(r.count)
	for it in r.inputs:
		raw_need(it, batches * float(r.inputs[it]), totals)

var book_search: LineEdit
var book_scroll: ScrollContainer
var book_details: ScrollContainer

func _book_columns() -> int:
	return clampi(floori(book_scroll.size.x / 245), 1, 4)

func _build_book() -> void:
	book_panel = PanelContainer.new()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	var left := _column(10)
	left.size_flags_horizontal = Control.SIZE_FILL
	left.custom_minimum_size.x = 244
	hb.add_child(left)
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	var glass := TextureRect.new()
	glass.texture = ui_icon("sok")
	glass.custom_minimum_size.x = 23
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glass.modulate = MUTED
	search_row.add_child(glass)
	book_search = LineEdit.new()
	book_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	book_search.placeholder_text = B.t("Item or machine · Ctrl+F")
	book_search.clear_button_enabled = true
	book_search.custom_minimum_size.y = 36
	book_search.add_theme_font_size_override("font_size", 15)
	book_search.text_changed.connect(func(_t):
		book_scroll.scroll_vertical = 0
		_update_book())
	book_search.text_submitted.connect(func(_t): book_search.release_focus())
	search_row.add_child(book_search)
	left.add_child(search_row)
	var filters := HBoxContainer.new()
	left.add_child(filters)
	book_all = _top(B.t("All"), "recept", _filter_book.bind(false))
	book_liquids = _top(B.t("Liquids"), "droppe", _filter_book.bind(true))
	var book_filters := ButtonGroup.new()
	for btn in [book_all, book_liquids]:
		btn.button_group = book_filters
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filters.add_child(btn)
	book_all.button_pressed = true
	filters.hide()
	book_scroll = _scroll(244, 250)
	book_list = _column(2)
	book_scroll.add_child(book_list)
	book_scroll.resized.connect(func():
		for group in book_groups:
			group[2].columns = _book_columns())
	left.add_child(book_scroll)
	book_details = _scroll(580, 280)
	book_right = _column(9)
	book_right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book_details.add_child(book_right)
	hb.add_child(book_details)
	book_panel.add_child(hb)

func focus_search() -> void:
	if distribution_panel.visible and delivery_page != null:
		delivery_page.open_picker(delivery_page.editing)
		return
	if library_visible():
		if lib_picker != null:
			lib_picker.search.grab_focus()
			lib_picker.search.select_all()
		return
	if not window_visible() and port_search != null:
		port_search.grab_focus()
		port_search.select_all()
		context_scroll.ensure_control_visible(port_search)
		return
	if not window_visible() and hall_picker != null and hall_picker.search.visible:
		hall_picker.search.grab_focus()
		hall_picker.search.select_all()
		context_scroll.ensure_control_visible(hall_picker.search)
		return
	if robots_visible():
		rob_panel.search.grab_focus()
		rob_panel.search.select_all()
		return
	if production_panel.visible:
		production_panel.search.grab_focus()
		production_panel.search.select_all()
		return
	if not book_visible():
		show_book(true)
	close_motor_test()
	book_search.grab_focus()
	book_search.select_all()

func _filter_book(liquids: bool) -> void:
	book_search.clear()
	book_scroll.scroll_vertical = 0
	if liquids:
		book_liquids.button_pressed = true
	else:
		book_all.button_pressed = true
	_update_book()

func _book_matches(item: String, query: String) -> bool:
	if liquid_book.pages.has(item):
		return liquid_book.matches(item, query)
	if query.is_empty() or B.item_name(item).to_lower().contains(query):
		return true
	if not main.s.item_catalog().get(item, false):
		return false
	if BOOK_STATIONS.has(item):
		return B.t(B.FLUID_PARTS[BOOK_STATIONS[item]].name).to_lower().contains(query)
	var rid := main_recipe(item)
	return rid != "" and B.t(B.MACHINES[machine_of(rid)].name).to_lower().contains(query)

func motor_test_button() -> Button:
	var button := _cta(B.t("Try in sandbox"), _open_motor_test, B.t("Test a ready-made prototype without changing your factory."), true)
	button.name = "TryMotors"
	return button

func _open_motor_test() -> void:
	if motor_test != null or not book_visible() or book_item != "motor" or not recipe_known("motor"):
		return
	get_viewport().gui_release_focus()
	book_details.get_parent().hide()
	page_speed.hide()
	motor_test = MotorSandbox.new()
	book_panel.add_child(motor_test)
	var order = main.s.current_order()
	motor_test.setup(self, order.id if order != null else -1, main.net.active, close_motor_test)

func close_motor_test() -> void:
	if motor_test == null:
		return
	book_panel.remove_child(motor_test)
	motor_test.queue_free()
	motor_test = null
	book_details.get_parent().show()
	page_speed.show()

func show_book(v: bool, item := "") -> void:
	close_motor_test()
	var from_book := book_visible()
	if v and item == "" and not window_visible() and main.view == "floor" and main.selected_id >= 0:
		liquid_book.refresh(main.s)
		item = liquid_book.focus_for(main.s, main.s.world.find_id(main.selected_id))
	_set_window(book_panel, v)
	if not v:
		return
	_book_buttons()
	if item != "" and book_rows.has(item):
		if not liquid_book.pages.has(item):
			book_all.button_pressed = true
		elif not from_book:
			book_liquids.button_pressed = true
		if not _book_matches(item, book_search.text.strip_edges().to_lower()):
			book_search.text = ""
		book_item = item
	elif not book_rows.has(book_item):
		var o = main.s.current_order()
		book_item = o.item if o != null else "sondmodul"
	_update_book()
	_refresh_recipe_plan()

func _refresh_recipe_plan() -> void:
	if book_visible() and is_instance_valid(aluminium_plan.panel) and aluminium_plan.panel.is_inside_tree():
		aluminium_plan.refresh(self)
	if book_visible() and is_instance_valid(charge_plan.hint) and charge_plan.hint.is_inside_tree():
		charge_plan.refresh(main.s)
	if book_visible() and is_instance_valid(frost_plan.panel) and frost_plan.panel.is_inside_tree():
		frost_plan.refresh(main.s)
	if book_visible() and is_instance_valid(fuel_plan.hint) and fuel_plan.hint.is_inside_tree():
		fuel_plan.refresh(main.s)
	if book_visible() and is_instance_valid(optics_plan.hint) and optics_plan.hint.is_inside_tree():
		optics_plan.refresh(main.s)
	if book_visible() and book_item in AssemblyPlan.ITEMS and is_instance_valid(assembly_plan.card) and assembly_plan.card.is_inside_tree():
		assembly_plan.refresh(self)
	if book_visible() and book_item == "motor" and is_instance_valid(motor_plan.heading) and motor_plan.heading.is_inside_tree():
		motor_plan.refresh(main.s)
	if book_visible() and is_instance_valid(probe_plan.heading) and probe_plan.heading.is_inside_tree():
		probe_plan.refresh(main.s)

func book_visible() -> bool:
	return book_panel.visible

func _update_book() -> void:
	var key := "%d|%d|%s|%s|%s" % [main.s.get_instance_id(), main.s.item_stamp(), book_search.text, book_liquids.button_pressed, main.s.order_idx == 3 and main.s.phase == "floor"]
	if book_item + "|" + key == book_key:
		return
	_rebuild_book()
	book_key = book_item + "|" + key

func _group_label(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", Color("9dc5da"))
	l.add_theme_font_size_override("font_size", 13)
	return l

func _item_button(it: String, selected := false, in_list := false) -> Button:
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.text = "  " + (B.fluid_name(it) if B.FLUIDS.has(it) else B.item_name(it))
	b.icon = item_icon(it)
	if B.FLUIDS.has(it):
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width", 26)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.flat = not selected
	b.toggle_mode = in_list
	b.button_pressed = selected
	var rid := main_recipe(it)
	var station := str(BOOK_STATIONS.get(it, ""))
	if (rid != "" and not recipe_known(rid)) or (station != "" and not main.s.tool_unlocked({"kind": "vatska", "vt": station})):
		if in_list:
			_locked_marker(b, false)
		else:
			b.add_theme_color_override("font_color", MUTED)
		b.tooltip_text = B.t("Not unlocked yet")
	b.pressed.connect(func():
		main.play("click", -14.0)
		if in_list:
			b.set_pressed_no_signal(true)
		show_book(true, it))
	return b

func _station_cost(part: Dictionary) -> RichTextLabel:
	return _p(B.t("On the ground · %d × %d tiles") % [part.w, part.h] + "    " + cost_bb(part.cost))

func _aluminium_project() -> String:
	if not main.s.has_unlock("vatska"):
		return "vatskor"
	if not main.s.has_unlock("lastbil") and main.s.fieldwork.stage != "legacy":
		return "lastbil"
	return "aluminium"

func _side_link(meta: Variant) -> void:
	if meta != "aluminium":
		return
	if main.s.item_catalog().get("aluminium", false):
		show_book(true, "aluminium")
	elif main.s.research_open():
		_focus_research(_aluminium_project())

func _refinery_action() -> Button:
	var tool := {"kind":"vatska", "vt":"raffinaderi"}
	var btn: Button
	if main.s.tool_unlocked(tool):
		btn = _cta(B.t("Place refinery"), func():
			close_window()
			if main.view == "bench":
				main.toggle_bench(true)
			main.set_tool(tool), tool_about(tool), true)
	else:
		var project := _aluminium_project()
		btn = _cta(B.t("Research") + " · " + B.t(B.research_def(project).name), _focus_research.bind(project))
	btn.name = "RefineryAction"
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return btn

## Recept som körs direkt i världen saknar receptträd från arbetsbänken.
## Visa samma siffror och maskinikoner här som i byggmenyn.
func _book_station(vt: String) -> void:
	var bank := vt == "batteribank"
	var tool := {"kind": "power", "ptype": vt} if bank else {"kind": "vatska", "vt": vt}
	var part: Dictionary = B.POWER[vt] if bank else B.FLUID_PARTS[vt]
	var card := _surface(Color("14283b"), 14, 11, Color("2c435a"))
	book_right.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = Models.icons.tool_icon(tool)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(76, 76)
	row.add_child(icon)
	var info := _column(4)
	row.add_child(info)
	var lock := "" if main.s.tool_unlocked(tool) else B.t(" · not unlocked yet")
	var heading := _group_label(B.t(part.name))
	heading.text += "  ·  %d kW%s" % [int(part.kw), lock]
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(heading)
	if bank:
		info.add_child(_p(B.t("1 charged battery → 1 empty battery after %d s at full load.") % (part.fuel_ticks / B.TPS)))
		var tip := _grey(B.t("Charged batteries go to the bank. Empty ones return to the charger."))
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(tip)
	elif main.s.item_catalog().get(part.items.keys()[0], false):
		info.add_child(_p(fluid_recipe_text(part)))
		info.add_child(_grey(B.t("At full power  ·  %d/min") % (60 / part.seconds)))
		for f in part.ins:
			if liquid_book.pages.has(f):
				info.add_child(_item_button(f))
	if vt == "raffinaderi" and main.s.research_open():
		info.add_child(_refinery_action())

func _book_tree_add(tree: Tree, parent: TreeItem, item: String, count: int) -> void:
	var ti := tree.create_item(parent)
	ti.set_icon(0, item_icon(item))
	ti.set_icon_max_width(0, 26)
	ti.set_selectable(0, false)
	if BOOK_STATIONS.has(item):
		var part: Dictionary = B.FLUID_PARTS[BOOK_STATIONS[item]]
		var runs: int = ceili(float(count) / part.items[item])
		var title := "%d × %s   ·   %s, %d s" % [count, B.item_name(item), B.t(part.name).to_lower(), part.seconds]
		for f in part.ins:
			title += "   ·   " + B.t("%d L %s") % [runs * part.ins[f], B.fluid_name(f).to_lower()]
		ti.set_text(0, title)
		for it in part.solid:
			_book_tree_add(tree, ti, it, runs * part.solid[it])
		return
	var rid := main_recipe(item)
	if rid == "":
		var source := B.t("%d × %s   ·   harvested in a planter bed") if item == "savbark" else B.t("%d × %s   ·   raw material: mined by hand or with a drill")
		if item == "kristall":
			source = B.t("%d × %s   ·   mine by hand or teach an apprentice")
		ti.set_text(0, source % [count, B.item_name(item)])
		return
	var r: Dictionary = B.RECIPES[rid]
	var known := recipe_known(rid)
	ti.set_text(0, "%d × %s   ·   %s, %d s%s%s" % [count, B.item_name(item), B.t(B.MACHINES[machine_of(rid)].name).to_lower(), r.seconds,
		(B.t(", gives %d at a time") % r.count) if int(r.count) > 1 else "", B.t("   (not unlocked yet)") if not known else ""])
	if not known:
		ti.set_custom_color(0, Color(0.6, 0.62, 0.66))
	for it in r.inputs:
		_book_tree_add(tree, ti, it, int(r.inputs[it]))

func _reveal_item(btn: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(btn) and btn.is_inside_tree():
		book_scroll.ensure_control_visible(btn)

## Behåll varuknapparna under sökning och när man byter recept.
func _book_buttons() -> void:
	var key := "%d|%d" % [main.s.get_instance_id(), main.s.item_stamp()]
	if key == book_list_key:
		return
	book_list_key = key
	for c in book_list.get_children():
		book_list.remove_child(c)
		c.queue_free()
	book_rows.clear()
	book_groups.clear()
	var available: Dictionary = main.s.item_catalog()
	liquid_book.refresh(main.s)
	book_liquids.get_parent().visible = not liquid_book.pages.is_empty()
	if liquid_book.pages.is_empty():
		book_all.button_pressed = true
	var groups := B.ITEM_GROUPS.duplicate()
	groups.reverse()
	if not liquid_book.pages.is_empty():
		groups.insert(2, ["Liquids", B.FLUIDS.keys()])
	for g in groups:
		var heading := _group_label(B.t(g[0]))
		book_list.add_child(heading)
		var items: Array = g[1].filter(func(it): return available.has(it) or liquid_book.pages.has(it))
		var grid := GridContainer.new()
		grid.columns = _book_columns()
		grid.add_theme_constant_override("v_separation", 2)
		book_list.add_child(grid)
		book_groups.append([heading, items, grid])
		for it in items:
			var btn := _item_button(it, false, true)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(btn)
			book_rows[it] = btn
	if available.size() < B.ITEMS.size():
		var hint := _grey(B.t("Explore and research to discover more recipes."))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		book_list.add_child(hint)
	book_empty = _column(6)
	var empty := _small(B.t("No matching items."))
	empty.modulate = MUTED
	book_empty.add_child(empty)
	book_empty.add_child(_button(B.t("Clear search"), func():
		book_search.text = ""
		_update_book()
		focus_search()))
	book_list.add_child(book_empty)

func _rebuild_book() -> void:
	_book_buttons()
	for c in book_right.get_children():
		book_right.remove_child(c)
		c.queue_free()
	var query := book_search.text.strip_edges().to_lower()
	var hits := []
	for g in book_groups:
		var before := hits.size()
		for it in g[1]:
			var matches := (not book_liquids.button_pressed or liquid_book.pages.has(it)) and _book_matches(it, query)
			book_rows[it].visible = matches
			if matches:
				hits.append(it)
		g[0].visible = hits.size() > before
		g[2].visible = g[0].visible
	book_empty.visible = hits.is_empty()
	if hits.is_empty():
		return
	if book_item not in hits:
		book_item = hits[0]
	for it in hits:
		var btn: Button = book_rows[it]
		btn.flat = it != book_item
		btn.set_pressed_no_signal(it == book_item)
	_reveal_item.call_deferred(book_rows[book_item])
	book_details.scroll_vertical = 0
	var item := book_item
	var catalog: Dictionary = main.s.item_catalog()
	var liquid := liquid_book.pages.has(item)
	var chain: bool = catalog.get(item, false)
	var rid := main_recipe(item)
	# rubrik
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var ic := TextureRect.new()
	ic.texture = item_icon(item)
	ic.custom_minimum_size = Vector2(64, 64)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(ic)
	var hv := VBoxContainer.new()
	var nm := Label.new()
	nm.text = B.fluid_name(item) if liquid else B.item_name(item)
	nm.add_theme_font_size_override("font_size", 24)
	hv.add_child(nm)
	var sub := Label.new()
	sub.add_theme_color_override("font_color", Color(0.72, 0.75, 0.8))
	if liquid:
		sub.text = liquid_book.intro(item)
	elif not chain and (rid != "" or BOOK_STATIONS.has(item)):
		sub.text = B.t("Not unlocked yet")
	elif rid == "":
		match item:
			"ved": sub.text = B.t("Hold the left mouse button on a tree to chop wood.")
			"savbark": sub.text = B.t("Harvested from sap trees in a planter bed. A tree gives %d.") % B.BARK_YIELD
			"drivcell": sub.text = B.t("Made in a bottling plant from one pressure vessel and six litres of biofuel.")
			"bauxit": sub.text = B.t("Look for the red field in the northwest (M). Four bauxite and 2 L of water yield one aluminium.") if catalog.get("aluminium", false) else B.t("Research Aluminium to process bauxite.")
			"litium": sub.text = B.t("A small deposit lies south of home. The large mint green field is in the southwest (M).")
			"aluminium":
				sub.text = B.t("Refine beside the mine. Each ingot takes 4 bauxite and 2 L of water in 4 s. Hauling ingots saves three quarters of the cargo space.") if main.s.has_unlock("aluminium") else B.t("Refining one ingot takes 4 bauxite, 2 L of water and 4 s. Research Liquids and Freight vehicles, then test Aluminium in the field.")
			"laddat": sub.text = B.t("One charged battery powers a 60 kW outpost for 30 s. The bank only covers the shortfall after other generators.")
			"kristall": sub.text = B.t("Mine by hand on a crystal field. Open the map with M.")
			_: sub.text = B.t("Raw material. Mined by hand or with a drill. The fields show on the map (M).")
	else:
		var r: Dictionary = B.RECIPES[rid]
		sub.text = B.t("Made in %s · %d s · %.0f/min per machine%s") % [B.t(B.MACHINES[machine_of(rid)].name).to_lower(), r.seconds,
			60.0 / r.seconds * r.count, "" if recipe_known(rid) else B.t(" · not unlocked yet")]
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(sub)
	head.add_child(hv)
	book_right.add_child(head)
	if liquid:
		liquid_book.build(self, item)
		return
	if not chain and (rid != "" or BOOK_STATIONS.has(item)):
		if item == "navigator" and main.s.preparing_navigator():
			optics_plan.build(self, book_right)
			return
		if item == "sondmodul" and ProbePlan.preparing(main.s):
			probe_plan.build(self, book_right, true)
			return
		var target := "recipe:" + rid
		if item == "savskott":
			target = "odling"
		elif item == "manlandare":
			target = "slutmontering"
		elif BOOK_STATIONS.has(item):
			target = B.FLUID_PARTS[BOOK_STATIONS[item]].get("unlock", "vatska")
		for project in B.RESEARCH:
			if target in project.get("unlocks", []):
				var shortcut := _cta(B.t("Research") + " · " + B.t(project.name), _focus_research.bind(project.id))
				shortcut.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				book_right.add_child(shortcut)
				break
		return
	if item in ["kraftmodul", "batteri", "laddat"] and recipe_known("kraftmodul"):
		charge_plan.build(self, book_right)
	if item in ["is", "drivcell"] and main.s.has_unlock("frostviken"):
		frost_plan.build(self, book_right, item)
	match item:
		"bauxit", "aluminium":
			if main.s.has_unlock("aluminium"):
				aluminium_plan.build(self, book_right)
			else:
				_book_station("raffinaderi")
		"laddat":
			_book_station("laddare")
			_book_station("batteribank")
		"drivcell":
			fuel_plan.build(self, book_right, item)
		"savskott", "savbark":
			if main.s.has_unlock("odling"):
				fuel_plan.build(self, book_right, item)
	if rid != "":
		book_right.add_child(Models.icons.recipe_row(rid, 40, 20))
		if item == "motor" and main.s.order_idx == 3 and main.s.phase == "floor":
			motor_plan.build(self, book_right)
		elif item == "motor" and recipe_known("motor"):
			var test := motor_test_button()
			test.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			book_right.add_child(test)
		if item == "motor" and Exam.available(main.s):
			book_right.add_child(EngineeringPanel.shortcut(self))
		if item == "sondmodul" and recipe_known("servo_par"):
			probe_plan.build(self, book_right)
		elif item in ["servo", "sensor"] and ProbePlan.preparing(main.s):
			probe_plan.build(self, book_right, true)
		elif item in ["laser", "sensor", "lins"] and main.s.preparing_navigator():
			optics_plan.build(self, book_right)
		if item in AssemblyPlan.ITEMS and recipe_known(item) and (item == "navigator" or not main.s.has_unlock("slutmontering")):
			assembly_plan.build(self, book_right, item)
		# hela kedjan ner till råvarorna
		book_right.add_child(_group_label(B.t("Standard recipe chain") if item in ["servo", "sondmodul", "manlandare"] and recipe_known("servo_par") else B.t("The whole chain")))
		var tree := Tree.new()
		tree.hide_root = false
		tree.custom_minimum_size = Vector2(540, 160)
		tree.add_theme_stylebox_override("panel", _flat(Color("0e1e2e"), EDGE, 10, 8))
		tree.add_theme_constant_override("v_separation", 5)
		tree.focus_mode = Control.FOCUS_NONE
		tree.add_theme_font_size_override("font_size", 15)
		_book_tree_add(tree, null, item, 1)
		# Håll summeringen nära receptet. Långa kedjor får rulla i den lediga höjden.
		var rows := 0
		var node := tree.get_root()
		while node:
			rows += 1
			node = node.get_next_in_tree()
		if rows <= 6:
			tree.custom_minimum_size.y = rows * 38 + 22
		else:
			tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
		book_right.add_child(tree)
		var totals := {}
		raw_need(item, 1.0, totals)
		var parts := []
		for it in B.ITEMS:
			if totals.has(it):
				var q: float = totals[it]
				parts.append("%s %s %s" % [dot(it), ("%d" % int(q)) if is_equal_approx(q, round(q)) else ("%.1f" % q).replace(".", ","), B.item_name(it).to_lower()])
		for f in B.FLUIDS:
			if totals.has(f):
				parts.append(B.t("%d L %s") % [int(totals[f]), B.fluid_name(f).to_lower()])
		book_right.add_child(_p(B.t("[b]Raw materials each:[/b]  ") + "   ".join(parts)))
	# ritningar
	for alt in alt_recipes(item):
		if not recipe_known(alt):
			continue
		book_right.add_child(_group_label(B.t("Blueprint: %s%s") % [B.recipe_name(alt), ""]))
		book_right.add_child(Models.icons.recipe_row(alt, 32, 17))
	if item == "batteri" and catalog.get("laddat", false):
		_book_station("laddare")
	# vad varan används till
	var uses: Array = liquid_book.solid_uses.get(item, []).duplicate()
	for vt in ["raffinaderi", "laddare", "tappverk"]:
		var process: Dictionary = B.FLUID_PARTS[vt]
		if process.solid.has(item):
			for product in process.items:
				if catalog.get(product, false):
					uses.append(product)
	if item == "laddat":
		uses.append("batteri")
	for r2 in B.RECIPES:
		var rr: Dictionary = B.RECIPES[r2]
		if rr.inputs.has(item) and not uses.has(rr.output) and (recipe_known(r2) or (not rr.has("name") and catalog.get(rr.output, false))):
			uses.append(rr.output)
	book_right.add_child(_group_label(B.t("Used for")))
	var extra := {"plat": B.t("builds: machines, belts, drills and containers"), "trad": B.t("builds: machines and drills"),
		"motor": B.t("Research").to_lower(), "stal": B.t("Research").to_lower(), "kretskort": B.t("Sorter").to_lower()}
	if uses.is_empty():
		var use: String = extra.get(item, B.t("Nothing yet."))
		match item:
			"manlandare", "sondmodul", "kraftmodul": use = B.t("Delivered to Norrsken Rymdteknik.")
			"tryckkarl", "navigator": use = B.t("Delivered to Bergslaget.")
			"aluminium": use = B.t("Research") if not catalog.has("batteri") else B.t("Battery research, chargers, battery banks and orders from Bergslaget.")
			"drivcell": use = B.t("Delivered to Frostviken Drivmedel.")
			"savskott": use = B.t("Plant in empty beds, mulch worn soil or supply a harvester by belt.")
			"ved": use = B.t("Fuel for boilers and material for planter beds and nurseries.")
		book_right.add_child(_p(use))
	else:
		var flow := HFlowContainer.new()
		for u in uses:
			flow.add_child(_item_button(u))
		book_right.add_child(flow)
	if main.s.expedition_open() and B.EXPEDITION.has(item):
		book_right.add_child(_p(B.t("Expedition cargo  ·  %d in total at %d per minute.") % [main.s.payload_goal(item), B.EXPEDITION[item]]))
	if not uses.is_empty() and extra.has(item):
		book_right.add_child(_p(B.t("[color=#bbbbbb]Also: %s.[/color]") % extra[item]))

# ---------- publikt ----------

# ---------- nätspel ----------

var net_panel: PanelContainer
var net_box: VBoxContainer
var net_key := "-"

func _build_net() -> void:
	net_panel = PanelContainer.new()
	net_box = _column(20)
	# Håll värd- och anslutningsvalen tillsammans även på en bred skärm.
	net_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	net_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	net_box.custom_minimum_size.x = 800
	net_panel.add_child(net_box)

func show_net(v: bool) -> void:
	_set_window(net_panel, v)
	if v:
		net_key = "-"
		_update_net()

func net_visible() -> bool:
	return net_panel.visible

func _update_net() -> void:
	var n = main.net
	var key := "%s|%s|%s|%d" % [n.active, n.is_host, n.joined, n.rev]
	if key == net_key:
		return
	net_key = key
	for c in net_box.get_children():
		c.queue_free()
	if not n.active:
		net_box.add_child(_p(B.t("Up to four play in the same world. The backpack, the research and the drawing board are shared. The host has the world and saves it.")))
		var nrow := HBoxContainer.new()
		var nl := Label.new()
		nl.text = B.t("Your name:")
		nrow.add_child(nl)
		var ne := LineEdit.new()
		ne.text = n.my_name
		ne.max_length = 16
		ne.custom_minimum_size = Vector2(288, 38)
		ne.text_changed.connect(func(tx): n.my_name = n.clean_name(tx, B.t("Player")))
		nrow.add_child(ne)
		net_box.add_child(nrow)
		var options := HBoxContainer.new()
		options.add_theme_constant_override("separation", 12)
		net_box.add_child(options)
		var host := _column(18)
		var join := _column(18)
		for col in [host, join]:
			var card := _surface(Color("0e1e2e"), 20, 20, EDGE)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_child(col)
			options.add_child(card)
		host.add_child(_h(B.t("Host")))
		var details := _p(B.t("The other players join the world you are playing now."))
		details.size_flags_vertical = Control.SIZE_EXPAND_FILL
		host.add_child(details)
		var start := _button(B.t("Start as host"), func(): main.host_game())
		start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		host.add_child(start)
		join.add_child(_h(B.t("Join")))
		join.add_child(_p(B.t("Type the address the host sees in this box. Your own game is saved and waits for you until you leave.")))
		var arow := HBoxContainer.new()
		var ae := LineEdit.new()
		ae.text = n.last_addr
		ae.placeholder_text = "192.168.1.20"
		ae.max_length = 60
		ae.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ae.text_submitted.connect(func(tx): main.join_game(tx))
		arow.add_child(ae)
		arow.add_child(_button(B.t("Connect"), func(): main.join_game(ae.text)))
		join.add_child(arow)
	elif n.is_host:
		net_box.add_child(_h(B.t("You are the host")))
		var addrs: Array = n.local_addresses()
		if addrs.is_empty():
			net_box.add_child(_p(B.t("Can't find an address on the local network. Is the computer connected?")))
		else:
			net_box.add_child(_p(B.t("Your address: [b]%s[/b]") % B.t("[/b] or [b]").join(addrs)))
		net_box.add_child(_p(B.t("[color=#aaaaaa]It works on the same network. Over the internet you need a shared VPN network, or port %d (UDP) opened in the router. The first time, Windows asks whether the game may receive connections.[/color]") % n.PORT))
		net_box.add_child(_p(B.t("Here now: %s") % ", ".join(n.players())))
		var srow := HBoxContainer.new()
		srow.add_child(_button(B.t("Stop hosting"), func(): main.leave_net(), B.t("The others are disconnected. You play on alone.")))
		net_box.add_child(srow)
	elif n.joined:
		net_box.add_child(_h(B.t("You have joined %s") % n.host_name))
		net_box.add_child(_p(B.t("Here now: %s") % ", ".join(n.players())))
		net_box.add_child(_p(B.t("[color=#aaaaaa]The world is saved at the host. Only the host can pause and change the speed.[/color]")))
		var lrow := HBoxContainer.new()
		lrow.add_child(_button(B.t("Leave"), func(): main.leave_net(), B.t("Back to your own game")))
		net_box.add_child(lrow)
	else:
		net_box.add_child(_p(n.note))
		var crow := HBoxContainer.new()
		crow.add_child(_button(B.t("Cancel"), func(): main.leave_net()))
		net_box.add_child(crow)

func show_help(v: bool) -> void:
	_set_window(help_panel, v)

func help_visible() -> bool:
	return help_panel.visible

## Hur länge ett meddelande står kvar: längre text, längre tid.
static func message_ms(t: String) -> int:
	return clampi(5000 + 55 * t.length(), 6000, 20000)

static func age_text(ms: int) -> String:
	if ms < 60000:
		return B.t("just now")
	if ms < 3600000:
		return B.t("%d min ago") % (ms / 60000)
	return B.t("%d h ago") % (ms / 3600000)

func _log_add(t: String, error: bool) -> void:
	if not msg_log.is_empty() and msg_log[-1].text == t:
		msg_log[-1].ms = Time.get_ticks_msec()
		return
	msg_log.append({"text": t, "error": error, "ms": Time.get_ticks_msec()})
	while msg_log.size() > 80:
		msg_log.pop_front()

func first_note(event: Dictionary) -> void:
	var note := WorkshopNote.describe(main.s, event)
	_log_add((note.title + " · " + note.detail).replace("[", "[lb]"), false)
	_first_notes.append(note)

func clear_first_notes() -> void:
	_first_notes.clear()
	if messages.any(func(m): return m.has("note")):
		messages = messages.filter(func(m): return not m.has("note"))
		_render_messages()

func _show_first_note(now: int) -> void:
	if window_visible() or menu_visible() or preview_panel.visible or is_instance_valid(main._seal_view):
		return
	if messages.any(func(m): return m.until > now and (m.error or m.has("note"))):
		return
	var note: Dictionary = _first_notes.pop_front()
	messages.clear()
	messages.append({"note":note, "text":note.title, "until":now + 6500, "error":false})
	_render_messages()
	if note.kind in ["first_motor", "first_board"]:
		main.play("working", -5.0)
	elif note.kind == "first_chore":
		main.play("learned", -5.0)

func push_message(t: String) -> void:
	if t == "":
		return
	if order_open or (main.advisor_on and main.s.order_idx == 0):
		for o in B.ORDERS:
			if B.t(o.flavor) == t:
				_log_add(t, false)
				return # orderpanelen ger redan vägledning
	for m in messages:
		if m.text == t:
			return
	_log_add(t, false)
	messages.append({"text": t, "until": Time.get_ticks_msec() + message_ms(t), "error": false})
	while messages.size() > 2:
		messages.pop_front()
	_render_messages()

func push_error(t: String) -> void:
	if menu_visible() and is_instance_valid(menu_status):
		menu_status.text = t
		menu_status.modulate = DANGER
	elif window_visible() and not log_visible():
		page_notice.text = t
		page_notice.tooltip_text = t + "\n" + B.t("Messages") + "  (J)"
		page_notice.show()
	messages = messages.filter(func(m): return not (m.error and m.text == t))
	_log_add(t, true)
	messages.append({"text": t, "until": Time.get_ticks_msec() + 3500, "error": true})
	while messages.size() > 3:
		messages.pop_front()
	_render_messages()

func design_name() -> String:
	if not is_instance_valid(name_edit):
		return ""
	var original: String = main.s.bench.name
	return original if name_edit.text == B.tname(original) else name_edit.text

## I nätspel delar alla samma ritbord. Står någon annan där och det finns något på det
## krävs ett andra klick innan det ersätts. Sant om det är fritt fram.
var _replace_ok_ms := 0
var _replace_what := ""

func bench_free(what: String) -> bool:
	if Exam.active(main.s) and what != "pause_exam":
		push_message(B.t("Pause the engineering challenge first."))
		return false
	var mates: Array = main.bench_mates()
	if mates.is_empty() or not main.s.bench_has_content():
		return true
	var now := Time.get_ticks_msec()
	if _replace_what == what and now - _replace_ok_ms < 6000:
		_replace_what = ""
		return true
	_replace_what = what
	_replace_ok_ms = now
	push_message(B.t("%s is working at the drawing board, and you share it. Click once more to replace what is there.") % B.t(" and ").join(mates))
	return false

func open_module(id: String) -> void:
	var s = main.s
	if s.bench.editing != id and not bench_free("open:" + id):
		return
	if s.bench_has_content() and s.bench.editing != id:
		push_message(B.t("The drawing board had an unsaved draft – it was replaced."))
	main.act("open_module", [id]) # main._done går in i ritbordet när modulen är öppnad

func show_preview(pv: Dictionary) -> void:
	hide_preview()
	var ui := UpgradePanel.new(self)
	_preview_card.add_child(ui)
	ui.preview(pv)
	_present_preview()

func hide_preview() -> void:
	preview_panel.hide()
	_measure_bar = null
	for node in _preview_card.get_children():
		_preview_card.remove_child(node)
		node.queue_free()

func refresh_all() -> void:
	if delivery_page != null and delivery_page.s != main.s:
		_clear_distribution()
		if distribution_panel.visible:
			show_distribution(main.s.has_unlock("barare"))
	refresh_top()
	refresh_tools()
	context_key = ""
	refresh_context()
	_update_texts()

# ---------- verktygsrad ----------

## Hela urvalet, även när en viss del saknar genväg på den aktiva raden.
func palette() -> Array:
	var s = main.s
	var out := []
	if main.view == "floor":
		out.append({"label": B.t("Select / mine"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Drill"), "tool": {"kind": "drill"}})
		for pt in ["pole", "vind", "vedpanna", "kolkraft"]:
			out.append({"label": B.t(B.POWER[pt].name), "tool": {"kind": "power", "ptype": pt}})
		if s.has_unlock("sol"):
			out.append({"label": B.t("Solar panel"), "tool": {"kind": "power", "ptype": "sol"}})
		if s.has_unlock("biokraft"):
			out.append({"label": B.t("Bio plant"), "tool": {"kind": "power", "ptype": "biokraft"}})
		out.append({"label": B.t("Storage"), "tool": {"kind": "lager"}})
		if s.has_unlock("lager") or s.has_unlock("lastbil"):
			out.append({"label": B.t("Warehouse"), "tool": {"kind": "central"}})
		if s.has_unlock("matare"):
			out.append({"label": B.t("Feeder"), "tool": {"kind": "matare"}})
		if s.has_unlock("odling"):
			out.append({"label": B.t("Planter bed"), "tool": {"kind": "odling"}})
		if s.has_unlock("batteribank"):
			out.append({"label": B.t("Battery bank"), "tool": {"kind": "power", "ptype": "batteribank"}})
		for vt in B.FLUID_PARTS:
			var part := {"kind": "vatska", "vt": vt}
			if s.tool_unlocked(part):
				out.append({"label": B.t(B.FLUID_PARTS[vt].name), "tool": part})
		if s.has_unlock("rela"):
			out.append({"label": B.t("Field relay"), "tool": {"kind": "rela"}})
		out.append({"label": B.t("Apprentice"), "tool": {"kind": "robot"}})
		for m in s.library:
			out.append({"label": B.tname(m.name), "tool": {"kind": "copy", "module_id": m.id}})
	elif s.bench_level() >= 2:
		# en hall: band och containrar, inga maskiner
		out.append({"label": B.t("Select"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		for m in s.library:
			if s.module_level(m.id) < s.bench_level():
				out.append({"label": B.tname(m.name), "tool": {"kind": "copy", "module_id": m.id}})
		if s.has_unlock("slutmontering"):
			out.append({"label": B.t("Final assembly"), "tool": {"kind": "machine", "mtype": "slutmontering"}})
		out.append({"label": B.t("In port"), "tool": {"kind": "inport"}})
		out.append({"label": B.t("Out port"), "tool": {"kind": "outport"}})
	else:
		out.append({"label": B.t("Select / fill"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		var mts := ["press", "dragverk", "ugn", "montering"]
		if s.has_unlock("smaltverk"):
			mts.insert(3, "smaltverk")
		if s.has_unlock("slipverk"):
			mts.insert(mts.size() - 1, "slipverk")
		if s.has_unlock("plantskola"):
			mts.insert(mts.size() - 1, "plantskola")
		for mt in mts:
			var t := {"kind": "machine", "mtype": mt}
			if mt == "montering":
				t.recipe = Exam.RECIPE if Exam.active(s) else main.recipe
			out.append({"label": B.t(B.MACHINES[mt].name), "tool": t})
		if s.allows_process({}):
			if s.has_unlock("odling"):
				out.append({"label": B.t("Planter bed"), "tool": {"kind":"odling"}})
			for vt in B.FLUID_PARTS:
				var t := {"kind":"vatska", "vt":vt}
				if s.allows_process(t) and s.tool_unlocked(t):
					out.append({"label": B.t(B.FLUID_PARTS[vt].name), "tool":t})
		if s.phase == "floor":
			out.append({"label": B.t("In port"), "tool": {"kind": "inport"}})
			out.append({"label": B.t("Out port"), "tool": {"kind": "outport"}})
	return out

## Rörknappen öppnar menyn med alla vätskedelar. Delar med egen knapp (skördaren) väljs direkt.
static func tool_opens_menu(t: Dictionary) -> bool:
	return t.kind == "vatska" and not B.FLUID_PARTS[t.vt].get("own", false)

func _same_tool(a: Dictionary, b: Dictionary) -> bool:
	if a.kind == "vatska" and b.kind == "vatska":
		return a.vt == b.vt
	return a.kind == b.kind and a.get("mtype", "") == b.get("mtype", "") and a.get("ptype", "") == b.get("ptype", "") and a.get("module_id", "") == b.get("module_id", "")

var _tool_styles := {}
var _tool_rows := [] # verktygen som kostar något: {"button", "cost", "labels", "tool", "label"}
var _tool_have_t := 0.0

## Vad verktyget gör, i en mening. Samma ord som i rutan för det man pekar på.
static func tool_about(t: Dictionary, s = null) -> String:
	match t.kind:
		"select": return B.t("Select what stands in the world. Hold on ore or a tree to mine and chop.")
		"belt": return B.t("Moves items in the direction of the arrow, 120 items/min.")
		"bridge": return B.t("Two belts cross without mixing.")
		"splitter": return B.t("Distributes straight ahead, left and right in turn.")
		"sorter": return B.t("The chosen item goes left, everything else straight ahead.")
		"drill": return B.t("Mines the ore it stands on and puts it on the belt in front. Draws %d kW.") % B.POWER_DRILL_KW
		"central": return B.t("Holds %d stacks on 2 × 2 tiles. Set the item and speed separately for each of the two front belts.") % B.HUB_SLOTS
		"lager": return B.t("Holds %d stacks. Belts and apprentices leave items here, and builds are paid from storages within reach.") % B.LAGER_SLOTS
		"matare": return B.t("Feeds crystals onto the belt in front. Refill it by hand or with an apprentice.")
		"rela": return B.t("Gives remote control within %d tiles when powered. Draws %d kW.") % [int(B.RELAY_RADIUS), B.RELAY_KW]
		"odling": return B.t("Four saplings grow into sap trees here. Click to harvest and plant. Harvesting wears the soil.")
		"vatska":
			return fluid_about(t.vt)
		"robot": return B.t("An apprentice that mines ore, refuels power plants or builds build sites for you.")
		"copy":
			var design = s.get_module(t.get("module_id", "")) if s != null else null
			return B.t("Place a copy of the selected design.") + ("  ·  %d kW" % s.design_kw(design.versions[-1]) if design != null else "")
		"inport": return B.t("An item enters the box here.")
		"outport": return B.t("An item leaves the box here.")
		"machine": return machine_about(str(t.get("mtype", "")), s)
		"power":
			var d: Dictionary = B.POWER[t.ptype]
			match t.ptype:
				"pole": return B.t("Supplies drills and containers within %d tiles. Connects to poles and power plants within %d tiles.") % [B.POWER_REACH, B.POWER_WIRE]
				"vind": return B.t("10–50 kW. Open ground gives 40 kW. Leave 8 tiles between towers. Demolish starter equipment to move it.")
				"sol": return B.t("Up to 100 kW in daylight and 0 at night. Connect a backup plant or battery bank.")
				"batteribank": return B.t("Supplies up to %d kW when other generators fall short. Feed charged batteries in and take empties out by belt.") % d.kw
				"biokraft": return B.t("Gives %d kW. Burns biofuel from a pipe or a tank next to it.") % d.kw
				"vedpanna": return B.t("Gives %d kW. Fired with wood, by hand or by belt.") % d.kw
				"kolkraft": return B.t("Gives %d kW. Fired with coal, or wood if the coal runs out.") % d.kw
	return ""

## Vad en del i vätskesystemet gör, i en eller två meningar.
static func fluid_about(vt: String) -> String:
	var d: Dictionary = B.FLUID_PARTS[vt]
	match vt:
		"ror": return B.t("Carries one liquid. Pipes, tanks and pumps that touch share what is in them. Drag to lay a line.")
		"rorbro": return B.t("Place two bridge ends with one tile between them. Drag an ordinary pipe or a belt across that tile under the bridge. The liquids stay separate.")
		"tank": return B.t("Holds %d litres of one liquid.") % int(d.cap)
		"pump": return B.t("Must stand at a lake. Pumps %d litres of water a minute into the pipe next to it. Draws %d kW.") % [B.PUMP_RATE * 60, int(d.kw)]
		"post": return B.t("Connect a pipe with water or nutrient. Both restore soil fertility within %d tiles. Nutrient also doubles tree growth.") % B.POST_RADIUS
		"raffinaderi": return B.t("Connect a water pipe and feed bauxite by belt. Produces 15 aluminium per minute at %d kW.") % d.kw
		"laddare": return B.t("Takes empty batteries by belt or by hand. At %d kW it charges one every 20 s. Send it on to a battery bank.") % d.kw
		"skordare": return B.t("Tends the planter beds within %d tiles by itself: harvests ripe trees and plants saplings. Saplings come by belt or by hand, and the bark goes out on a belt or into a storage next to it. Draws %d kW.") % [B.HARVEST_RADIUS, int(d.kw)]
		"tappverk": return B.t("Fills a pressure vessel with %d litres of biofuel from the pipe next to it. The fuel cell goes out on a belt or into a storage next to it. Draws %d kW.") % [int(d.ins.biodrivmedel), int(d.kw)]
		"smaltare": return B.t("Melts 1 ice into %d litres of water. Ice comes by belt or by hand. Draws %d kW.") % [int(d.outs.vatten), int(d.kw)]
		"fraktionator": return B.t("Gets tar resin, biofuel and nutrient out of raw sap and water, all at once. It stands still when any of the three has no room. Give it one pipe for each liquid, and mark the empty ones so it knows what goes where. Draws %d kW.") % int(d.kw)
		"spjalkare": return B.t("Turns one liquid into another, or tar resin into solid resin. Choose what in the panel. Draws %d kW.") % int(d.kw)
		"ventil": return B.t("Lets liquid through in the direction of the arrow, but only what is above the limit in the pipes behind it. Sends the surplus of a full tank on to something that can use it.")
		"extraktor": return B.t("Presses %d litres of raw sap from %d sap bark. Bark comes by belt or by hand, and the sap goes into the pipe next to it. Draws %d kW.") % [int(d.outs.rasav), int(d.solid.savbark), int(d.kw)]
		"destillator": return B.t("Makes %d litres of biofuel from %d litres of raw sap. It needs two pipes: one with sap in, and an empty one for the fuel. Draws %d kW.") % [int(d.outs.biodrivmedel), int(d.ins.rasav), int(d.kw)]
	return ""

## En enda tömning gäller alla sammankopplade tankar.
func _confirm_flush(e: Dictionary) -> void:
	var nets: Array = main.s.nets_at(e)
	var flush := func(): main.act("fluid_flush", [e.x, e.y])
	if nets.is_empty() or nets[0].amount <= 0:
		flush.call()
		return
	var net: Dictionary = nets[0]
	ask(B.t("Empty this whole pipe network?\nIt contains %d L of %s.") % [net.amount, B.fluid_name(net.kind).to_lower()], B.t("Empty the pipes"), flush)

## Beskrivning av vätskemaskinen på kartan och i granskaren.
func _fluid_text(e: Dictionary) -> String:
	var s = main.s.draft_lab() if main.view == "bench" else main.s
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	var lines := ["[b]%s[/b]" % B.t(d.name)]
	if d.get("harvest", false):
		# skördaren har inga rör: den säger hur många bäddar den når, vad den har i sig och varför den står
		var hb: Array = s.harvester_beds(e)
		lines.append(B.t("Reaches %d planter beds, %d ripe trees right now.") % [hb.size(), hb.reduce(func(a, b): return a + Game.bed_ripe(b), 0)] if not hb.is_empty() else B.t("[color=#ffb060]No planter bed within reach. Move it closer.[/color]"))
		for it in e.get("out", {}):
			lines.append(B.t("%s Ready: %d %s") % [dot(it), int(e.out[it]), B.item_name(it).to_lower()])
		lines.append("%s %s: %d" % [dot("savskott"), B.item_name("savskott"), int(e.buf.get("savskott", 0))])
		match str(e.get("st", "")):
			"work": lines.append(B.t("[color=#8fe36b]Working.[/color]"))
			"wait": lines.append(B.t("[color=#aaaaaa]Nothing to do right now: no ripe trees, and no saplings to plant.[/color]") if not hb.is_empty() else "")
			"full": lines.append(B.t("[color=#ffb060]Full of bark. Put a belt or a storage next to it.[/color]"))
		return "\n".join(lines.filter(func(l): return l != "")) + (_power_text(e) if main.view == "floor" else "")
	var nets: Array = s.nets_at(e)
	lines.append(_fluid_status(e, nets))
	if nets.size() == 1:
		var net: Dictionary = nets[0]
		lines.append("%s   %d / %d L" % [B.fluid_name(net.kind) if net.kind != "" else B.t("Any liquid"), net.amount, net.cap])
	elif not nets.is_empty():
		lines.append(B.t("Pipe networks: %d") % nets.size())
	return "\n".join(lines.filter(func(l): return l != ""))

func _fluid_status(e: Dictionary, nets: Array) -> String:
	var s = main.s.draft_lab() if main.view == "bench" else main.s
	var rc := Grid.fluid_recipe(e)
	var warning := "[color=#ffc375]%s[/color]"
	if e.vt == "post":
		if nets.is_empty() or nets[0].kind == "":
			return warning % B.t("Connect a water or nutrient pipe.")
		var supply: String = nets[0].kind
		var liquid := B.fluid_name(supply)
		if supply not in ["vatten", "naring"]:
			return warning % (B.t("Cannot use %s. Connect water or nutrient.") % liquid.to_lower())
		if not s.odlingar().any(func(b): return Grid.gap(e, b) <= B.POST_RADIUS):
			return warning % (B.t("Place a planter bed within %d tiles.") % B.POST_RADIUS)
		if nets[0].amount == 0:
			return warning % (B.t("Waiting for %s") % liquid.to_lower())
		if e.get("st") != "work":
			return B.t("%s  ·  No demand right now") % liquid
		return "[color=#8fe36b]%s[/color]" % (B.t("Nutrient  ·  Double growth") if supply == "naring" else B.t("Water  ·  Restoring soil fertility"))
	if e.vt == "rorbro" and not s.world.fluid_links(e).any(func(l): return l.span):
		return warning % B.t("Place the other bridge two tiles away")
	if e.vt == "ventil" and nets.size() < 2:
		return warning % B.t("Use a separate pipe network at each end.")
	if nets.is_empty() and not Grid.fluid_member(e) and Grid.has_pipe_port(e):
		return warning % B.t("No pipe connected")
	match str(e.get("st", "")):
		"work":
			return "[color=#60e3bd]%s[/color]" % B.t("Running")
		"nopower":
			return "[color=#ff9386]%s[/color]" % B.t("no power").capitalize()
		"wait":
			var missing := []
			for it in rc.solid:
				var lack: int = int(rc.solid[it]) - int(e.buf.get(it, 0))
				if e.get("prototype") == "aluminium":
					lack -= s.fieldwork.ore
				if lack > 0:
					missing.append("%d %s" % [lack, B.item_name(it).to_lower()])
			for f in rc.ins:
				var available := 0
				for net in nets:
					if net.kind == f:
						available = maxi(available, net.amount)
				if available < int(rc.ins[f]):
					missing.append("%d L %s" % [int(rc.ins[f]) - available, B.fluid_name(f).to_lower()])
			if not missing.is_empty():
				return warning % (B.t("Needs %s") % " + ".join(missing))
		"full":
			var blocked := []
			if e.vt == "pump":
				blocked.append("vatten")
			else:
				s._fluid_plan(e, rc.outs, blocked)
			if not blocked.is_empty():
				return warning % (B.t("Make room for %s in a pipe or tank.") % B.fluid_name(blocked[0]).to_lower())
			return warning % B.t("Output full · add a belt or storage.")
	return ""

var _fluid_readout: RichTextLabel
var _fluid_meters: VBoxContainer
var _fluid_id := -1

## Värden uppdateras utan att bygga om panelen eller stänga en öppen receptmeny.
func _update_fluid_readout() -> void:
	if _fluid_id < 0 or not is_instance_valid(_fluid_readout):
		return
	var s = main.s.draft_lab() if main.view == "bench" else main.s
	if s == null:
		return
	var e = s.world.find_id(_fluid_id)
	if e == null or e.kind != "vatska":
		return
	var nets: Array = s.nets_at(e)
	if main.view == "bench" and e.vt == "skordare":
		_fluid_readout.text = _fluid_text(e)
		return
	var rc := Grid.fluid_recipe(e)
	var lines := [_fluid_status(e, nets)]
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	if e.vt == "tank":
		lines.append(B.t("In this tank   %d / %d L") % [e.fl, d.cap])
	if Grid.fluid_member(e) and not nets.is_empty():
		lines.append("[color=#b4c6d6]" + B.t("Whole pipe network") + "[/color]")
	if d.get("machine", false) and not d.has("recipes"):
		lines.append(fluid_recipe_text(rc))
	for it in rc.get("solid", {}):
		if e.get("prototype") == "aluminium" and main.s.fieldwork.ore > 0 and not e.buf.has(it):
			continue
		lines.append("%s %s   [b]%d[/b] / %d" % [dot(it), B.item_name(it), int(e.buf.get(it, 0)), int(rc.solid[it]) * 2])
	for it in e.get("out", {}):
		lines.append(B.t("%s Ready: %d %s") % [dot(it), int(e.out[it]), B.item_name(it).to_lower()])
	var summary := "\n".join(lines.filter(func(l): return l != "")) + (_power_text(e) if main.view == "floor" and d.has("kw") else "")
	if _fluid_readout.text != summary.strip_edges():
		_fluid_readout.text = summary.strip_edges()
		_fluid_readout.visible = _fluid_readout.text != ""
	if _fluid_meters.get_child_count() != nets.size():
		for row in _fluid_meters.get_children():
			_fluid_meters.remove_child(row)
			row.queue_free()
		for net in nets:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 9)
			var what := Label.new()
			what.custom_minimum_size.x = 128
			what.add_theme_font_size_override("font_size", 14)
			row.add_child(what)
			var meter := ProgressBar.new()
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			meter.custom_minimum_size.y = 7
			meter.show_percentage = false
			meter.add_theme_stylebox_override("fill", _flat(MINT, Color.TRANSPARENT, 0, 0))
			row.add_child(meter)
			var count := Label.new()
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			count.custom_minimum_size.x = 110
			count.add_theme_font_size_override("font_size", 14)
			row.add_child(count)
			_fluid_meters.add_child(row)
	for i in nets.size():
		var net: Dictionary = nets[i]
		var row := _fluid_meters.get_child(i)
		var what: Label = row.get_child(0)
		var meter: ProgressBar = row.get_child(1)
		var count: Label = row.get_child(2)
		var col: Color = B.FLUIDS[net.kind].color if net.kind != "" else MUTED
		var dir := ""
		if rc.get("ins", {}).has(net.kind):
			dir = B.t("IN")
		elif rc.get("outs", {}).has(net.kind):
			dir = B.t("OUT")
		elif e.vt == "ventil":
			var src = main.s.world.at(e.x - Grid.DX[e.rot], e.y - Grid.DY[e.rot])
			dir = B.t("IN") if src != null and Grid.fluid_member(src) and src.fnet == net.members[0].fnet else B.t("OUT")
		what.text = (dir + "  " if dir != "" else "") + (B.fluid_name(net.kind) if net.kind != "" else B.t("Any liquid"))
		what.modulate = col.lightened(0.42)
		meter.max_value = net.cap
		meter.value = net.amount
		meter.get_theme_stylebox("fill").bg_color = col
		count.text = "%d / %d L" % [net.amount, net.cap]
		count.modulate = ACCENT if net.amount >= net.cap else Color.WHITE

## "6 L råsav + 4 L vatten → 2 L tjärharts + 3 L biodrivmedel (6 s)"
static func fluid_recipe_text(rc: Dictionary) -> String:
	var a := []
	var b := []
	for it in rc.get("solid", {}):
		a.append("%d %s" % [int(rc.solid[it]), B.item_name(it).to_lower()])
	for f in rc.ins:
		a.append(B.t("%d L %s") % [int(rc.ins[f]), B.fluid_name(f).to_lower()])
	for f in rc.outs:
		b.append(B.t("%d L %s") % [int(rc.outs[f]), B.fluid_name(f).to_lower()])
	for it in rc.get("items", {}):
		b.append("%d %s" % [int(rc.items[it]), B.item_name(it).to_lower()])
	return B.t("%s → %s (%d s)") % [" + ".join(a), " + ".join(b), int(rc.seconds)]

static func valve_mode_text(mode: int) -> String:
	var lim: int = B.VALVE_MODES[clampi(mode, 0, B.VALVE_MODES.size() - 1)]
	return B.t("One-way valve: lets everything through") if lim == 0 else B.t("Overflow: lets through what is above %d %%") % lim

## En fast meny gör det möjligt att växla mellan exempelvis tank, rör och ventil med ett klick.
func _fluid_menu() -> void:
	var vt: String = main.tool.vt
	var data: Dictionary = B.FLUID_PARTS[vt]
	var head := HBoxContainer.new()
	var name_label := _h(B.t(data.name))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var cost := _rich(0)
	cost.text = "[right]" + cost_bb(data.cost) + "[/right]"
	cost.custom_minimum_size.x = 140
	head.add_child(cost)
	context_box.add_child(head)
	var choices := GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 4)
	for k in B.FLUID_PARTS:
		var t := {"kind": "vatska", "vt": k}
		# Behåll även den tidigare vägen via Rör för raffinaderiet.
		if main.view == "bench" and not main.s.allows_process(t):
			continue
		if not main.s.tool_unlocked(t) or (not tool_opens_menu(t) and k != "raffinaderi"):
			continue
		var d: Dictionary = B.FLUID_PARTS[k]
		var b := _button(B.t(d.name), func(): main.set_tool(t), fluid_about(k) + "\n" + B.t("Costs: %s") % B.cost_label(d.cost))
		payment_tip(b, d.cost, t)
		b.icon = Models.icons.tool_icon(t)
		b.toggle_mode = true
		b.button_pressed = k == vt
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(174, 36)
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_font_size_override("font_size", 13)
		choices.add_child(b)
	context_box.add_child(choices)
	context_box.add_child(_p("[color=#bdd0de]" + fluid_about(vt) + "[/color]"))

static func _and(parts: Array) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + B.t(" and ") + parts[-1]

## Vad en maskin på bänken gör, uträknat ur dess recept: "Gör plåt av metall och folie av koppar."
static func machine_about(mtype: String, s = null) -> String:
	var m = B.MACHINES.get(mtype)
	if m == null:
		return B.t("A machine on the bench.")
	var out := []
	if m.has("by_input"):
		var ps := []
		for src in m.by_input:
			if s != null and not s.recipe_known(m.by_input[src]):
				continue
			var r = B.RECIPES.get(m.by_input[src])
			ps.append(B.t("%s from %s") % [B.item_name(r.output if r != null else m.by_input[src]).to_lower(), B.item_name(src).to_lower()])
		if not ps.is_empty():
			out.append(B.t("Makes %s. It retools itself for what comes in.") % _and(ps))
	elif m.has("recipes"):
		var names := []
		for rid in m.recipes:
			if s != null and not s.assembler_recipe(rid):
				continue
			var nm: String = B.item_name(B.RECIPES[rid].output).to_lower()
			if not names.has(nm):
				names.append(nm)
		if not names.is_empty():
			out.append(B.t("Assembles the recipe you choose: %s.") % _and(names))
	elif B.RECIPES.has(m.get("fixed", "")) and (s == null or s.recipe_known(m.fixed)):
		var r2: Dictionary = B.RECIPES[m.fixed]
		var ins := []
		for it in r2.inputs:
			ins.append(B.item_name(it).to_lower())
		out.append(B.t("Makes %s from %s.") % [B.item_name(r2.output).to_lower(), _and(ins)])
	if int(m.w) * int(m.h) > 1:
		out.append(B.t("Takes %d × %d tiles.") % [m.w, m.h])
	if m.get("hall_only", false):
		out.append(B.t("Can only be placed in a hall."))
	return " ".join(out)

## Hjälprutan för ett verktyg: namn, vad det gör, vad det kostar och vad som fattas.
static func tool_tip(label: String, about: String, cost: String, missing: Dictionary, unlocked := true) -> String:
	var lines := [label]
	if about != "":
		lines.append(about)
	if not unlocked:
		lines.append(B.t("Locked: research it (F)."))
	elif cost != "":
		lines.append(B.t("Costs: %s") % cost)
	if not missing.is_empty():
		lines.append(B.t("You are missing: %s") % B.cost_label(missing))
	return "\n".join(lines)

## Vad som fattas för att betala kostnaden, givet vad som finns: {vara: antal}.
static func missing_of(cost: Dictionary, have: Dictionary) -> Dictionary:
	var out := {}
	for it in cost:
		var lack: int = int(cost[it]) - int(have.get(it, 0))
		if lack > 0:
			out[it] = lack
	return out

## Priset blir rött för det som fattas, och hjälprutan säger vad. Räknas om tre gånger i sekunden.
func _update_tool_costs(dt: float) -> void:
	_tool_have_t -= dt
	if _tool_have_t > 0.0 or _tool_rows.is_empty():
		return
	_tool_have_t = 0.3
	tool_picker.update_goal()
	var s = main.s
	var have := {}
	# Fjärrbyggen betalas med samma lagersaldon som lärlingens materialkontroll.
	var remote: bool = main.is_remote() and main.view == "floor"
	var stock: Dictionary = s.stock_totals() if remote else {}
	for r in _tool_rows:
		if not is_instance_valid(r.button):
			continue
		var planned: bool = remote and main.can_plan_remote(r.tool)
		if not planned:
			for it in r.cost:
				if not have.has(it):
					have[it] = s.have(it)
		var miss := missing_of(r.cost, stock if planned else have) if s._pays_on(main.view) else {}
		for it in r.labels:
			var col := Color("ff8576") if miss.has(it) else Color(1, 1, 1, 0.9)
			var l: Label = r.labels[it]
			if l.get_theme_color("font_color") != col:
				l.add_theme_color_override("font_color", col)
		var tip := tool_tip(r.label, tool_about(r.tool, main.s), B.cost_label(r.cost), miss)
		if r.button.tooltip_text != tip:
			r.button.tooltip_text = tip

# Upplåsningar läggs bara till under spel. Vid byte av värld kör adopt()
# alltid refresh_all(), även om de två världarna har lika många upplåsningar.
var _tool_unlock_count := -1
var _tool_kit := {}
var _tool_free_copy := false
var _tool_library_count := -1

func refresh_tools() -> void:
	if tools_box == null:
		return
	if _tool_styles.is_empty():
		_tool_styles = {
			"normal": _flat(Color("1d3043"), Color("344b5e"), 2, 4),
			"hover": _flat(Color("2e475b"), Color("83abc6"), 2, 4),
			"pressed": _flat(Color("55412b"), ACCENT, 2, 4),
			"hover_pressed": _flat(Color("695035"), Color("ffd692"), 2, 4),
			"disabled": _flat(Color("172637"), Color("314357"), 2, 4),
		}
		for style in _tool_styles.values():
			style.content_margin_top = 21
	for c in tools_box.get_children():
		tools_box.remove_child(c)
		c.queue_free()
	_tool_rows = []
	_fit_tools()
	_tool_have_t = 0.0
	var s = main.s
	_tool_unlock_count = s.unlocks.size()
	_tool_kit = s.power_kit.duplicate()
	_tool_free_copy = s.free_copies > 0
	_tool_library_count = s.library.size()
	var mini := streamlined()
	var slot := 62 if mini else clampi(floori((root.size.x - 212.0) / 10.0), 88, 112)
	var slots := tool_picker.refresh(palette(), slot)
	for i in slots.size():
		var p: Dictionary = slots[i].choice
		if tool_picker.skip(i):
			tools_box.add_child(tool_picker.short_slot(i, slot, mini))
			continue
		if p.is_empty():
			tools_box.add_child(tool_picker.empty_button(i, slot, mini))
			continue
		var unlocked: bool = s.tool_unlocked(p.tool)
		var cost := ""
		var cdict := {}
		if unlocked:
			var c: Dictionary = s.tool_cost(p.tool)
			if s.starter_count(p.tool) > 0:
				cost = B.t("Starter · %d left") % s.starter_count(p.tool)
			elif p.tool.kind == "copy" and (s.free_copies > 0 or main.view == "bench"):
				cost = B.t("free") if main.view != "bench" else ""
			elif not c.is_empty():
				cost = B.cost_label(c)
				for it in c:
					if int(c[it]) > 0:
						cdict[it] = int(c[it])
		var full_cost := cost
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var key := str((i + 1) % 10)
		var title: String = p.label
		if p.tool.get("vt") == "raffinaderi":
			title = B.t("Refinery")
			b.name = "RefineryTool"
		b.text = "" if mini else "%s\n%s" % [title, " " if not cdict.is_empty() else (cost if unlocked else B.t("locked"))]
		b.clip_text = true
		b.disabled = not unlocked
		b.toggle_mode = true
		b.button_pressed = _same_tool(main.tool, p.tool)
		b.add_theme_font_size_override("font_size", 12 if slot < 84 else 13)
		b.custom_minimum_size = Vector2(slot, 56 if mini else 104)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked else Control.CURSOR_ARROW
		if key != "":
			var shortcut := Label.new()
			shortcut.text = key
			shortcut.position = Vector2(4, 3)
			shortcut.custom_minimum_size = Vector2(16, 16)
			shortcut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			shortcut.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shortcut.add_theme_font_size_override("font_size", 11)
			shortcut.add_theme_color_override("font_color", ACCENT if b.button_pressed else MUTED)
			shortcut.add_theme_stylebox_override("normal", _flat(Color("0a1622d8"), Color.TRANSPARENT, 1, 0))
			b.add_child(shortcut)
		if not mini and not cdict.is_empty():
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 1)
			row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
			row.grow_horizontal = Control.GROW_DIRECTION_BOTH
			row.offset_top = -23
			row.offset_bottom = -5
			var labels := {}
			for it in cdict:
				var ic := TextureRect.new()
				ic.texture = item_icon(it)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				var icon_w := 12 if cdict.size() >= 3 else 14
				ic.custom_minimum_size = Vector2(icon_w, icon_w)
				ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(ic)
				var cl := Label.new()
				cl.text = str(cdict[it])
				cl.add_theme_font_size_override("font_size", 11 if cdict.size() >= 3 else 12)
				cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(cl)
				labels[it] = cl
			b.add_child(row)
			_tool_rows.append({"button": b, "cost": cdict, "labels": labels, "tool": p.tool, "label": p.label})
		for stn in _tool_styles:
			b.add_theme_stylebox_override(stn, _tool_styles[stn])
		b.icon = tool_picker.icon(p.tool)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 39 if mini else 54)
		if not unlocked:
			b.modulate = Color(0.84, 0.92, 1.0, 0.78)
			b.add_theme_color_override("font_disabled_color", MUTED)
		b.tooltip_text = tool_tip(p.label, tool_about(p.tool, main.s), full_cost if unlocked and s.starter_count(p.tool) == 0 else "", {}, unlocked)
		if s.starter_count(p.tool) > 0:
			b.tooltip_text += "\n" + cost
		elif not unlocked and (p.tool.kind == "central" or p.tool.get("ptype") == "vind"):
			b.tooltip_text = p.label + "\n" + s.tool_lock_reason(p.tool)
		tool_picker.decorate(b, i, mini)
		tools_box.add_child(b)
	_update_drill_button()
	refresh_tool_hint()

## När bandet svänger räcker det att ändra riktningen i tipsraden.
func refresh_tool_hint() -> void:
	var s = main.s
	var dirs := [B.t("north"), B.t("east"), B.t("south"), B.t("west")]
	var where := B.t("Workbench") if main.view == "bench" and s.phase == "bench" else (B.t("Drawing board") if main.view == "bench" else B.t("World"))
	var kind: String = main.tool.kind
	var hint := tool_hint(kind, main.view == "floor", s.has_unlock("robot") and kind in main.SITE_KINDS)
	var turns := Game.turns_with_tool(main.tool)
	if s.in_car and main.view == "floor" and not main.is_remote():
		turn_buttons.hide()
		tools_info.text = B.t("W · Accelerate    A / D · Steer    S · Brake and reverse    G · Get out    M · Map")
		return
	turn_buttons.visible = turns
	if kind == "drill" and _first_drill() and not main.is_remote():
		tools_info.text = B.t("Place the drill on ore. Connect its output to a belt.") + "   ·   " + B.t("Esc to finish")
		return
	if tool_picker.garage and kind == "select":
		tools_info.text = B.t("WASD · Move    Hold left · Mine    E · Workbench    H · Help") if main.view == "floor" else B.t("Click a hatch to fill it   ·   Right-click to remove   ·   Ctrl+Z to undo   ·   E to leave")
		return
	if kind == "stamp":
		var m = s.template_by_id(main.tool.tid)
		if m != null:
			var step: int = main.tool.get("turns", 0)
			var box := Grid.rotated_size(m.w, m.h, step)
			tools_info.text = B.t("Template  ·  %d°  ·  %d × %d  ·  Click to stamp  ·  Esc to finish") % [step * 90, box.x, box.y]
			return
	if main.tool.get("ptype") == "vind":
		hint = B.t("Wind map · Orange 10–39 · Green 40 · Blue 45–50 kW") + " · " + B.t("8 tiles apart")
	elif kind == "mall":
		hint = B.t("Drag to mark an area, then rotate the template with R or Shift+R")
	elif kind in ["inport", "outport"]:
		hint = B.t("Click on the frame. The port follows the edge.")
	elif main.view == "floor" and main.is_remote() and main.can_plan_remote(main.tool):
		if kind == "belt" or main.tool.get("vt") == "ror":
			hint = B.t("Drag to place build sites · Ctrl+drag to route around obstacles · Esc to finish")
		else:
			hint = B.t("Click to place a build site · An apprentice collects the materials from storage · Esc to finish")
	elif kind == "vatska" and main.tool.vt == "ror":
		hint = B.t("Drag to lay pipe · Ctrl+drag to plan · Right-click to remove")
	elif kind == "belt":
		hint = B.t("Ctrl+drag to plan · R to adjust · C to copy · Ctrl+Z to undo")
	elif not turns and kind in ["power", "odling", "vatska", "bridge", "rela"]:
		hint = B.t("Click to build · Right-click to remove · Esc to finish")
		if s.has_unlock("robot") and kind in main.SITE_KINDS:
			hint += B.t(" · Shift+click: let an apprentice build")
	tools_info.text = B.t("%s · %s%s · H: all keys") % [
		where, B.t("facing: %s · ") % dirs[main.rot] if turns else "", hint]

## Tipsraden under verktygen: bara det som gäller verktyget du håller. Resten står i hjälpen (H).
static func tool_hint(kind: String, in_world: bool, robots: bool) -> String:
	if kind == "select":
		if in_world:
			return B.t("Click to select or take from belts · Hold to mine or chop · Right-click to demolish · Ctrl+Z to undo")
		return B.t("Left: select · Right-click: demolish · Ctrl+Z: undo demolition")
	if kind == "robot":
		return B.t("Left: place the apprentice · Esc: put away")
	var t := B.t("Left: build · R: rotate · Right-click: demolish · Esc: put away")
	if in_world and robots:
		t += B.t(" · Shift+click: let an apprentice build")
	return t

# ---------- sammanhangspanel ----------

func refresh_context() -> void:
	if context_box == null:
		return
	var s = main.s
	var sel = s.grid_of(main.view).find_id(main.selected_id) if main.selected_id >= 0 else null
	var hall: bool = main.view == "bench" and s.bench_level() >= 2
	# Band, portar och containrar delar panel så att namn, sökning och rulläge ligger kvar.
	var kind: String = "hall" if hall and main.tool.kind not in ["machine", "sorter"] else main.tool.kind
	var key := "%s|%s|%s|%s|%d|%s|%s|%s|%d|%s" % [main.view, s.phase, str(s.bench.editing), s.bench.name, s.library.size(),
		str(sel.id if sel else -1), str(sel.get("recipe", "") if sel else ""), kind, s.item_stamp(), str(s.bench.frame)]
	if main.view == "bench":
		if s.phase == "bench":
			key += "|seal" + str(s.has_unlock("floor"))
		key += "|servo%d" % ProbePlan.bench_servo(s)
		if Exam.active(s):
			key += "|exam:%s:%d:%d" % [main.motor_hints, s.bench.grid.rev, hash(s.engineering.get("report", {}))]
		if main.tool.kind == "machine":
			key += "|%s:%s" % [main.tool.mtype, main.recipe]
		elif main.tool.kind == "inport":
			key += "|in:" + main.inport_item
		if hall:
			key += str(s.old_parts({"entities":s.bench.grid.entities}))
			var check := [s.bench.grid.get_instance_id(), s.bench.grid.rev, s.bench.frame]
			if check != _input_check:
				_input_check = check
				_suggested_inputs = s.missing_hall_inputs()
			key += "|imports%d" % hash(_suggested_inputs)
	if main.selected_robot >= 0:
		key += "|ideas%d|%d" % [s.ideas.hash(), s.research_done.size()]
	if main.tool.has("prototype"):
		key += "|trial:" + main.tool.prototype
	if sel != null and sel.has("prototype"):
		key += "|test:%s:%s" % [s.trials[sel.prototype], Trial.guidance(s, sel.prototype)]
		if sel.prototype == "aluminium":
			key += str(s.fieldwork.ore)
	if kind == "stamp":
		key += "|turn%d" % main.tool.get("turns", 0)
	var driving: bool = s.in_car and s.has_truck() and main.view == "floor" and main.teach == null
	var td = s.truck_depot() if driving else null
	if driving:
		key += "|field:" + s.fieldwork.stage
		var cargo: Dictionary = s.bed()
		# På vägen och vid vanliga lager återanvänds samma panel.
		# Centrallager har egna filter, sökruta och summerade saldon.
		var stop: int = td.id if td != null and td.has("hub") else -1
		key += "|last%d|%d|%d|%d" % [s.car_no, 0 if Game.is_box(cargo) else hash(cargo), hash(s.store), stop]
		# Lastpanelen visar inga byggen. Behåll knapparna när en lärling
		# skaffar material, en byggplats blir klar eller biblioteket ändras.
		key += "|%s|%d" % [main.carrier_key(), s.lines.size()]
	elif hall:
		key += "|hall|" + ",".join(main.bench_mates())
	else:
		key += "|%s|%s|%s|%d|%d|%s|%s" % [str(s.sites_missing()) if not s.sites.is_empty() else "", lib_open, main.robot_key(), s.templates.size(), s.sites.size(), str(main.tool.get("tid", "")) + str(main.tool.get("module_id", "")), ",".join(main.bench_mates())]
	if active_page == storage_panel:
		if _selected_depot() == null:
			close_window()
			return
		storage_panel.refresh(self, sel)
	if sel != null and sel.kind == "sorter":
		key += "|" + sel.filter
	if not driving:
		for m in s.library:
			key += "|%s%d" % [m.name, m.versions.size()]
		key += "|%d|%d" % [s.free_copies, s.containers().size()]
	key += "|" + str(main.tool.get("vt", ""))
	if sel != null and sel.get("ptype") == "batteribank":
		key += "|" + str(sel.get("out", {}).is_empty())
	if sel != null and sel.kind == "vatska" and main.view == "bench":
		key += "|%s:%s:%s" % [sel.get("mark", ""), sel.get("rc", 0), sel.get("mode", 0)]
	elif sel != null and sel.kind == "odling" and main.view == "bench":
		key += "|%d" % (s.tick_n / B.TPS)
	elif sel != null and sel.kind == "vatska":
		var empty := true
		for net in s.nets_at(sel):
			if net.amount > 0:
				empty = false
		key += "|%s:%s:%s:%s:%s" % [empty, sel.get("fk", ""), sel.get("out", {}).is_empty(), str(sel.get("rc", 0)), str(sel.get("mode", 0))]
	key += "|%d|%s" % [flow_id, streamlined()]
	if sel != null and sel.kind == "instance" and main.view == "floor":
		key += "|%d|%s|%s" % [sel.version, sel.stale, main.insyn.has(sel.id)]
	if not _hub_ui.is_empty():
		_update_hub_totals()
	if key == context_key:
		if field_vehicle != null:
			field_vehicle.refresh(self)
		if _route_need != null:
			update_carrier_need(_route_need)
		if hall_picker != null:
			hall_picker.select_tool(main.tool)
		if _truck_stock.has("bag"):
			_refresh_truck_stock(td)
		if not _box_ui.is_empty():
			_update_box_totals()
		if flow_id >= 0 and sel != null:
			_update_flow_text(sel)
		if _robot_readout != null:
			_update_robot_readout()
		_update_fluid_readout()
		if _junction_readout != null:
			_update_junction(sel)
		if _inside_status != null:
			_update_inside(sel)
		return
	context_key = key
	field_vehicle = null
	_route_need = null
	_hub_ui.clear()
	_box_ui.clear()
	if _truck_stock.has("bag"):
		_truck_stock.erase("bag")
		var transfer: VBoxContainer = _truck_stock.transfer
		transfer.hide()
		if transfer.get_parent() == context_box:
			transfer.reparent(root, false)
	_flat_ui.clear()
	_truck_stop = null
	_fluid_id = -1
	_robot_readout = null
	_junction_readout = null
	_junction_slots.clear()
	_inside_rows.clear()
	_inside_status = null
	var query := hall_picker.search.text if hall_picker != null and hall else ""
	var port_query := ""
	if port_search != null and sel != null and main.view == "bench" and port_search.get_meta("cell") == Vector2i(sel.x, sel.y):
		port_query = port_search.text
	elif main.view == "bench" and sel != null and sel.kind == "source" and sel.has("port_id"):
		context_scroll.scroll_vertical = 0
	port_search = null
	hall_picker = null
	for c in context_box.get_children():
		context_box.remove_child(c)
		c.queue_free()
	name_edit = null
	if main.view == "bench":
		_context_bench(sel, query, port_query)
	else:
		_context_floor(sel)
	context_panel.visible = context_box.get_child_count() > 0
	_update_chore_markers()

const CHORE_LABEL_NAMES := {"text": "Marks in the world: number and text", "nummer": "Marks in the world: number only", "av": "Marks in the world: off"}

## Växlar hur sysslans steg märks ut i världen: nummer med text, bara nummer, eller inte alls.
func _chore_labels_button() -> Button:
	var b := _button(B.t(CHORE_LABEL_NAMES[main.chore_labels]), func():
		main.chore_labels = main.CHORE_LABELS[(main.CHORE_LABELS.find(main.chore_labels) + 1) % main.CHORE_LABELS.size()]
		context_key = ""
		refresh_context(), B.t("Switch how the steps of the chore are marked in the world: number and text, number only, or nothing"))
	b.add_theme_font_size_override("font_size", 13)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

## Markeringarna i världen följer panelen: den valda lärlingens syssla, eller stegen som visas just nu.
func _update_chore_markers() -> void:
	var s = main.s
	if main.view == "bench":
		main.hide_chore_markers()
		return
	if main.teach != null:
		main.show_chore_markers(main.teach.steps)
		return
	var rb = s.robot_by_id(main.selected_robot) if main.selected_robot >= 0 else null
	var ch = s.chore_by_id(rb.chore) if rb != null and rb.chore != "" else null
	main.show_chore_markers(ch.steps if ch != null else [])

var lib_open := true # biblioteket i sammanhangspanelen: utfällt eller hopfällt

func _small(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	return l

func _h(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color("dbeaf6"))
	return l

func _p(text: String) -> RichTextLabel:
	var r := _rich(356)
	r.text = text
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_font_size_override("bold_font_size", 14)
	return r

## Vad en form (press, dragverk, ugn) gör av olika råvaror.
func _verbs_text(mtype: String) -> String:
	var by: Dictionary = B.MACHINES[mtype].get("by_input", {})
	var parts := []
	for it in by:
		var rid: String = by[it]
		if not recipe_known(rid):
			continue
		var r: Dictionary = B.RECIPES[rid]
		parts.append("%s → %s" % [B.item_name(it).to_lower(), B.item_name(r.output).to_lower()])
	if parts.size() < 2:
		return ""
	return B.t("\n[color=#aaaaaa]Retools itself for the raw material: %s[/color]") % ", ".join(parts)

func _recipe_picker(current: String, cb: Callable) -> OptionButton:
	var items := _recipe_options()
	var picker := _options(items, current, cb)
	_product_icons(picker, items, 0, true)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.ready.connect(_reveal_recipe.bind(picker), CONNECT_ONE_SHOT)
	return picker

## Vänta in både orderkortets och rullistens layout. En maskin som redan
## syns ska inte flytta sig när vi byter recept eller uppdaterar panelen.
func _reveal_recipe(picker: OptionButton) -> void:
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(picker) or not picker.is_visible_in_tree():
			return
	var edge := context_scroll.get_global_rect()
	var box := picker.get_global_rect()
	if context_scroll.is_ancestor_of(picker) and not edge.encloses(box):
		context_scroll.scroll_vertical += roundi(box.position.y - edge.position.y - 36)

func _recipe_options() -> Array:
	var s = main.s
	var items := []
	for r in B.MACHINES.montering.recipes:
		if s.assembler_recipe(r):
			items.append([r, "%s  (%s)" % [B.recipe_name(r), recipe_text(r)]])
	return items

## Receptets insatsvaror som text: "1 plåt + 3 tråd".
static func recipe_text(rid: String) -> String:
	var r: Dictionary = B.RECIPES[rid]
	var parts := []
	for it in r.inputs:
		parts.append("%d %s" % [r.inputs[it], B.item_name(it).to_lower()])
	return " + ".join(parts)

## Receptet med ikoner och takt, för sammanhangspanelen.
func _recipe_block(rid) -> void:
	if rid == null or not B.RECIPES.has(rid):
		return
	var r: Dictionary = B.RECIPES[rid]
	context_box.add_child(Models.icons.recipe_row(rid, 30, 16))
	context_box.add_child(_p(B.t("[color=#bbbbbb]Requires %s. Gives %d %s in %d s, that is %.0f/min.[/color]") % [
		recipe_text(rid), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]))
	context_box.add_child(_button(B.t("Show in the recipe book (K)"), func(): show_book(true, r.output)))

func _item_options(only_raw := false) -> Array:
	var items := []
	var available: Dictionary = main.s.item_catalog()
	for it in (B.RAW if only_raw else B.ITEMS):
		if available.has(it):
			items.append([it, B.item_name(it)])
	return items

func _port_options() -> Array:
	if Exam.active(main.s):
		return Exam.INPUTS.map(func(it): return [it, B.item_name(it)])
	return _item_options()

func _context_bench(sel, query: String, port_query: String) -> void:
	var s = main.s
	if s.phase == "bench":
		context_box.add_child(_h(B.t("Workbench")))
		if s.has_unlock("floor"):
			var seal := _cta(B.t("Seal the bench"), main.do_seal, B.t("Everything on the bench becomes a container"), true)
			seal.icon = Models.icons.tool_icon({"kind":"copy"})
			seal.add_theme_constant_override("icon_max_width", 26)
			context_box.add_child(seal)
			context_box.add_child(_p(B.t("This whole line becomes one container. Keep the design in your library and place the first copy for free.")))
		else:
			context_box.add_child(_p(B.t("Click a hatch to put in ore from the backpack. Belts from drills in the world can also feed the hatches (the arrows on the left side of the bench). What reaches [b]Stores[/b] ends up in the backpack.")))
			context_box.add_child(_p(B.t("[color=#aaaaaa]Sealing is unlocked when 20 motors are delivered.[/color]")))
	elif Exam.active(s):
		EngineeringPanel.build(self)
		if main.tool.kind == "inport":
			context_box.add_child(product_options(_port_options(), main.inport_item, 0, func(v): main.inport_item = v))
		elif sel != null and sel.kind == "source":
			_input_picker(sel, port_query)
	else:
		var is_hall: bool = s.bench_level() >= 2
		context_box.add_child(_h((B.t("Drawing board – hall: ") if is_hall else B.t("Drawing board – ")) + (B.tname(s.bench.name) if s.bench.editing != null else (B.t("new draft") if not is_hall else B.t("new")))))
		var hb := HBoxContainer.new()
		hb.add_child(Label.new())
		hb.get_child(0).text = B.t("Name:")
		name_edit = LineEdit.new()
		name_edit.text = B.tname(s.bench.name)
		name_edit.custom_minimum_size = Vector2(220, 0)
		name_edit.text_submitted.connect(func(t):
			if s.bench.editing != null and t != B.tname(s.bench.name):
				main.act("rename_module", [s.bench.editing, t.left(40)])
			else:
				refresh_all())
		hb.add_child(name_edit)
		context_box.add_child(hb)
		var row := HBoxContainer.new()
		row.add_child(_button(B.t("Seal") if s.bench.editing == null else B.t("Seal again"), func(): main.do_seal()))
		row.add_child(_button(B.t("New draft"), func():
			if bench_free("new_design"):
				main.act("new_design"), B.t("An empty drawing board for a container of machines")))
		if s.has_unlock("hall"):
			row.add_child(_button(B.t("New hall"), func():
				if bench_free("new_hall"):
					main.act("new_hall"), B.t("A bigger drawing board where you place containers instead of machines")))
		context_box.add_child(row)
		if Exam.available(s):
			context_box.add_child(EngineeringPanel.shortcut(self))
		if is_hall:
			for mid0 in s.old_parts({"entities": s.bench.grid.entities}):
				var mid: String = mid0
				var m = s.get_module(mid)
				var caption := B.t("Use %s v%d in this draft") % [B.tname(m.name), m.versions.size()]
				var button := _button(caption, func(): main.act("refresh_part", [mid]), caption)
				button.clip_text = true
				context_box.add_child(button)
		var servo := ProbePlan.bench_servo(s)
		if servo >= 0:
			context_box.add_child(_cta(B.t("Switch to Servo pair  ·  20/min"), func():
				if ProbePlan.bench_servo(s) == servo:
					main.act("set_recipe", [servo, "servo_par"])
					refresh_context(), B.t("Changes this drawing only. Seal again to update copies."), true))
		var mates: Array = main.bench_mates()
		if not mates.is_empty():
			context_box.add_child(_p(B.t("[color=#ffd75a]%s is at the drawing board too. You are changing the same board.[/color]") % B.t(" and ").join(mates)))
		var fr: Vector2i = s.bench.frame
		var frow := HBoxContainer.new()
		var fl := Label.new()
		fl.text = B.t("Frame %d×%d  →  box %d×%d   ") % [fr.x, fr.y, Grid.box_size(fr).x, Grid.box_size(fr).y]
		frow.add_child(fl)
		frow.add_child(_button("B−", func(): main.act("set_frame", [fr.x - 1, fr.y]), B.t("Narrower frame")))
		frow.add_child(_button("B+", func(): main.act("set_frame", [fr.x + 1, fr.y]), B.t("Wider frame")))
		frow.add_child(_button("H−", func(): main.act("set_frame", [fr.x, fr.y - 1]), B.t("Lower frame")))
		frow.add_child(_button("H+", func(): main.act("set_frame", [fr.x, fr.y + 1]), B.t("Taller frame")))
		context_box.add_child(frow)
		var editing_input: bool = sel != null and sel.kind == "source" and sel.get("port_id", "") != ""
		if not editing_input or main.tool.kind == "inport":
			var prow := HBoxContainer.new()
			var pl := Label.new()
			pl.text = B.t("Next input") if editing_input else B.t("In port:")
			prow.add_child(pl)
			var pick := product_options(_port_options(), main.inport_item, 0, func(v):
				main.inport_item = v
				main.set_tool({"kind": "inport"}))
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prow.add_child(pick)
			context_box.add_child(prow)
		if editing_input:
			_input_picker(sel, port_query)
		if is_hall:
			if not _suggested_inputs.is_empty():
				var signature := hash(_suggested_inputs)
				var items := PackedStringArray()
				for p in _suggested_inputs:
					var name := B.item_name(p.item)
					if not items.has(name):
						items.append(name)
				var label := B.t("Add missing input") if _suggested_inputs.size() == 1 else B.t("Add %d missing inputs") % _suggested_inputs.size()
				var repair := _cta(label, func(): main.act("add_hall_inputs", [signature]),
					B.t("Connect the free ends on the frame to the containers that need %s. Existing ports stay in place.") % ", ".join(items), true)
				repair.name = "AddHallInputs"
				context_box.add_child(repair)
			hall_picker = HallPicker.new()
			hall_picker.setup(self, query)
			context_box.add_child(hall_picker)
		elif main.tool.kind in ["odling", "vatska"] or (sel != null and sel.kind in ["vatska", "odling"]):
			if main.tool.kind in ["odling", "vatska"]:
				context_box.add_child(_p(_process_hint(main.tool)))
			if main.tool.kind == "vatska" and tool_opens_menu(main.tool):
				_fluid_menu()
		elif not editing_input:
			context_box.add_child(_p(B.t("[color=#aaaaaa]Ports sit in the dark edge around the frame. The in port / out port tool places them; right-click removes. Click a port to change its item. The test run feeds the in ports without limit.[/color]")))
	# recept för monteringsverktyget och filter för sorteraren
	if main.tool.kind == "machine" and main.tool.mtype == "montering" and not Exam.active(s):
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = B.t("Recipe:")
		r.add_child(l)
		r.add_child(_recipe_picker(main.recipe, func(v):
			main.recipe = v
			main.set_tool({"kind": "machine", "mtype": "montering", "recipe": v})))
		context_box.add_child(r)
		_recipe_block(main.recipe)
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null and sel.kind in ["vatska", "odling"]:
		if main.tool.kind not in ["vatska", "odling"]:
			_draft_part(sel)
	elif sel != null and port_search == null:
		_selected_block(sel)

static func _process_hint(t: Dictionary) -> String:
	if t.get("mtype") == "plantskola":
		return B.t("Split the bark belt. Send one branch to the nursery and return its saplings to the harvester.")
	if t.get("vt") in ["extraktor", "destillator", "tappverk"]:
		return B.t("Connect the extractor to the distiller by pipe. Use a separate pipe to the bottling plant and a belt for pressure vessels.")
	if t.kind == "odling" or t.get("vt") == "skordare":
		return B.t("Feed saplings to a harvester within %d tiles of a bed. Run a belt from the harvester to the bark outlet.") % B.HARVEST_RADIUS
	if t.get("vt") == "laddare":
		return B.t("Belt in empty batteries and belt out charged ones. Each charger needs %d kW.") % B.FLUID_PARTS.laddare.kw
	return B.t("Only goods cross the frame. Make liquids inside, for example by melting ice and piping the water to a refinery.")

func _draft_part(e: Dictionary) -> void:
	if e.kind == "odling":
		context_box.add_child(_h(B.t("Selected: Planter bed")))
		context_box.add_child(_p(_bed_text(e)))
		context_box.add_child(_p(_process_hint(e)))
		return
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	context_box.add_child(_h(B.t(d.name)))
	_fluid_id = e.id
	_fluid_readout = _p("")
	context_box.add_child(_fluid_readout)
	_fluid_meters = VBoxContainer.new()
	context_box.add_child(_fluid_meters)
	_update_fluid_readout()
	var options := []
	if d.has("recipes"):
		for i in d.recipes.size():
			options.append([i, fluid_recipe_text(d.recipes[i])])
		context_box.add_child(_options(options, e.rc, func(v): main.act("draft_setting", [e.id, "recipe", str(v)])))
	elif d.has("valve"):
		for i in B.VALVE_MODES.size():
			options.append([i, valve_mode_text(i)])
		context_box.add_child(_options(options, e.mode, func(v): main.act("draft_setting", [e.id, "mode", str(v)])))
	elif Grid.fluid_member(e):
		options.append(["", B.t("Any liquid")])
		liquid_book.refresh(main.s)
		for f in B.FLUIDS:
			if liquid_book.pages.has(f) or f == e.get("mark", ""):
				options.append([f, B.t("Only %s") % B.fluid_name(f).to_lower()])
		context_box.add_child(_options(options, e.get("mark", ""), func(v): main.act("draft_setting", [e.id, "mark", v])))
		context_box.add_child(_button(B.t("Empty the pipes"), func(): main.act("draft_setting", [e.id, "mark", ""])))
	if Grid.has_pipe_port(e):
		context_box.add_child(_button(B.t("Lay pipe"), func(): main.set_tool({"kind":"vatska", "vt":"ror"})))
	context_box.add_child(_p(_process_hint(e)))

func _input_picker(sel: Dictionary, query: String) -> void:
	var cell := Vector2i(sel.x, sel.y)
	var head := HBoxContainer.new()
	var title := _h(B.t("In port"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Make it an out port"), func(): main.act("place_port", [cell.x, cell.y, "out", null])))
	head.add_child(_button(B.t("Remove"), func(): main.do_remove("bench", cell.x, cell.y)))
	context_box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(Models.icons._icon_rect(sel.item, 28))
	var current := _small(B.item_name(sel.item))
	current.add_theme_color_override("font_color", ACCENT)
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(current)
	port_search = LineEdit.new()
	port_search.name = "PortSearch"
	port_search.set_meta("cell", cell)
	port_search.custom_minimum_size.x = 174
	port_search.add_theme_font_size_override("font_size", 14)
	port_search.placeholder_text = B.t("Find item  ·  Ctrl+F")
	port_search.clear_button_enabled = true
	port_search.text = query
	port_search.text_submitted.connect(func(_value): port_search.release_focus())
	row.add_child(port_search)
	context_box.add_child(row)
	var grid := GridContainer.new()
	grid.name = "PortItems"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	context_box.add_child(grid)
	var group := ButtonGroup.new()
	for option in _port_options():
		var item: String = option[0]
		var btn := _button(option[1], func():
			port_search.release_focus()
			main.inport_item = item
			if item != sel.item:
				main.act("place_port", [cell.x, cell.y, "in", item]), option[1])
		btn.name = "PortItem_" + item
		btn.icon = item_icon(item)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 32)
		btn.add_theme_constant_override("h_separation", 7)
		btn.add_theme_font_size_override("font_size", 14)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size.y = 44
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.toggle_mode = true
		btn.button_group = group
		btn.button_pressed = item == sel.item
		grid.add_child(btn)
	var empty := _grey(B.t("No matching items."))
	context_box.add_child(empty)
	var filter := func(text: String):
		var q := text.strip_edges().to_lower()
		empty.visible = true
		for button in grid.get_children():
			button.visible = q.is_empty() or q in button.text.to_lower()
			if button.visible:
				empty.visible = false
	port_search.text_changed.connect(filter)
	filter.call(query)

func _sorter_row(sel) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = B.t("The sorter's filter:")
	r.add_child(l)
	var cur = sel.filter if sel != null else main.sorter_filter
	r.add_child(product_options(_item_options(), cur, 0, func(v):
		if sel != null:
			main.act("set_sorter_filter", [main.view, sel.id, v])
		else:
			main.sorter_filter = v
			main.set_tool({"kind": "sorter", "filter": v})))
	return r

var _junction_readout: RichTextLabel
var _junction_slots: Array[RichTextLabel] = []

func _junction_stop(e: Dictionary) -> String:
	var view = main.bench_view if main.view == "bench" else main.world_view
	if not view.junction_waiting(e):
		return ""
	var reason := B.t("All exits are blocked.")
	if e.kind == "sorter":
		reason = B.t("Left exit blocked.") if e.item == e.filter else B.t("Straight exit blocked.")
	return "\n[color=#ffab77]%s %s · %s[/color]" % [dot(e.item), B.item_name(e.item), reason]

func _outlet(g, e: Dictionary, dir: int) -> String:
	var n = g.at(e.x + Grid.DX[dir], e.y + Grid.DY[dir])
	if n == null:
		return "[color=#ffc374]" + B.t("No connection") + "[/color]"
	var busy := false
	match n.kind:
		"belt", "splitter", "sorter":
			if (n.kind == "belt" and n.rot == Grid.opposite(dir)) or (n.kind != "belt" and n.rot != dir):
				return "[color=#ffc374]" + B.t("Wrong direction") + "[/color]"
			busy = n.item != null
			if busy and n.kind == "belt":
				if g.belt_prog(n) >= Grid.belt_step:
					return "[color=#ffab77]" + B.t("Queue") + "[/color]"
				return "[color=#9ddcff]" + B.t("Moving") + "[/color]"
		"bridge":
			busy = n.lanes[dir % 2] != null
		"sink":
			if n.role == "depot":
				var it = e.filter if e.kind == "sorter" and dir != e.rot else e.item
				if Grid.inv_total(n) >= Grid.storage_slots(n) * B.STACK or (it != null and Grid.inv_room(n, it) < 1):
					return "[color=#ffab77]" + B.t("Storage full") + "[/color]"
				return "[color=#a6c5dc]" + B.t("Storage") + "[/color]"
		"machine":
			return "[color=#a6c5dc]" + B.t(B.MACHINES[n.mtype].name) + "[/color]"
		"instance", "workbench", "power", "vatska":
			return "[color=#a6c5dc]" + B.t("Connected") + "[/color]"
		_:
			return "[color=#ffc374]" + B.t("No connection") + "[/color]"
	return "[color=#9ddcff]" + B.t("In use") + "[/color]" if busy else "[color=#91e6b2]" + B.t("Clear") + "[/color]"

func _junction_panel(sel: Dictionary) -> void:
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 8)
	table.add_theme_constant_override("v_separation", 5)
	var labels := [B.t("Straight ahead"), B.t("Left"), B.t("Right")]
	for i in (2 if sel.kind == "sorter" else 3):
		var title := _rich(94)
		title.text = "[b]%s[/b]" % labels[i]
		table.add_child(title)
		var cargo := _rich(130)
		cargo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sel.kind == "sorter":
			cargo.text = B.t("Other items") if i == 0 else dot(sel.filter) + " " + B.item_name(sel.filter)
		table.add_child(cargo)
		var state := _rich(113)
		table.add_child(state)
		_junction_slots.append(state)
	context_box.add_child(HSeparator.new())
	context_box.add_child(table)
	_junction_readout = _p("")
	context_box.add_child(_junction_readout)
	_update_junction(sel)

func _update_junction(sel: Dictionary) -> void:
	var g = main.s.grid_of(main.view)
	var dirs := [sel.rot, Grid.left(sel.rot), Grid.right(sel.rot)]
	for i in _junction_slots.size():
		var status := "[right]" + _outlet(g, sel, dirs[i]) + "[/right]"
		if _junction_slots[i].text != status:
			_junction_slots[i].text = status
	var waiting := _junction_stop(sel).strip_edges()
	if _junction_readout.text != waiting:
		_junction_readout.text = waiting
	_junction_readout.visible = waiting != ""

func _liquid_link(sel: Dictionary) -> void:
	liquid_book.refresh(main.s)
	if liquid_book.pages.is_empty():
		return
	var link := _top(B.t("Show in the recipe book (K)"), "recept", func():
		show_book(true, liquid_book.focus_for(main.s, sel)))
	link.name = "LiquidRecipes"
	context_box.add_child(link)

func _selected_block(sel: Dictionary) -> void:
	var s = main.s
	match sel.kind:
		"machine":
			context_box.add_child(_h(B.t("Selected: ") + B.t(B.MACHINES[sel.mtype].name)))
			if B.MACHINES[sel.mtype].fixed == "":
				var r := HBoxContainer.new()
				var l := Label.new()
				l.text = B.t("Recipe:")
				r.add_child(l)
				r.add_child(_recipe_picker(sel.recipe, func(v):
					main.act("set_recipe", [sel.id, v])))
				context_box.add_child(r)
			_recipe_block(sel.recipe)
		"sorter", "splitter":
			if sel.kind == "sorter":
				context_box.add_child(_h(B.t("Selected: Sorter")))
				context_box.add_child(_sorter_row(sel))
			else:
				context_box.add_child(_h(B.t("Splitter")))
				context_box.add_child(_p(B.t("Takes turns and skips blocked exits.")))
			_junction_panel(sel)
		"source", "sink":
			if sel.kind == "sink" and sel.role == "depot":
				_lager_block(sel)
				return
			if s.phase != "floor" or main.view != "bench" or sel.get("port_id", "") == "":
				return
			context_box.add_child(_h(B.t("Selected: ") + B.t("Out port")))
			var px: int = sel.x
			var py: int = sel.y
			var prow := HBoxContainer.new()
			prow.add_child(_button(B.t("Make it an in port"), func(): main.act("place_port", [px, py, "in", main.inport_item]),
				B.t("Receives ") + B.item_name(main.inport_item).to_lower()))
			prow.add_child(_button(B.t("Remove"), func(): main.do_remove("bench", px, py)))
			context_box.add_child(prow)
		"instance":
			var m = s.get_module(sel.module_id)
			context_box.add_child(_h(B.t("Selected: %s v%d") % [B.tname(m.name), sel.version]))
			var row := HBoxContainer.new()
			if main.view == "bench":
				# en container i en hall på ritbordet: visa vad den ger och behöver
				var cv = s.get_version(sel.module_id, sel.version)
				if cv != null:
					context_box.add_child(_library_line(B.t("Gives"), cv.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
					context_box.add_child(_library_line(B.t("Needs"), cv.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
				var sx: int = sel.x
				var sy: int = sel.y
				row.add_child(_button(B.t("Remove"), func(): main.do_remove("bench", sx, sy)))
				context_box.add_child(row)
				return
			_copy_update(sel)
			var look := B.t("Close") + "  I" if main.insyn.has(sel.id) else B.t("Look inside (I)")
			row.add_child(_button(look, func(): main.toggle_insyn(sel)))
			var edit := _button(B.t("Open on the drawing board"), func(): open_module(sel.module_id))
			if main.advisor_on and not s.first_steps.has("wave") and m.versions.size() == 1:
				var copies: int = s.containers().filter(func(e): return e.module_id == sel.module_id).size()
				if copies > 1:
					edit.text = B.t("Drawing board · %d copies") % copies
					edit.tooltip_text = B.t("These %d copies share a design. Edit it once and seal again to see what each copy needs.") % copies
			row.add_child(edit)
			context_box.add_child(row)
			var links := HBoxContainer.new()
			var flow := _flow_button()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			links.add_child(flow)
			var version = s.get_version(sel.module_id, sel.version)
			if version != null:
				for out in version.card.outputs:
					if out.rate > 0:
						var grow := _top(B.t("Build on this"), "produktion", production_panel.open_base.bind(out.item, sel.id),
							B.t("See the inputs, suppliers and capacity of this line."))
						grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						links.add_child(grow)
						break
			context_box.add_child(links)
		"power":
			if sel.ptype == "biokraft":
				_liquid_link(sel)
			if sel.ptype == "batteribank":
				context_box.add_child(_flow_button())
				context_box.add_child(_button(B.t("Put in %s") % B.item_name("laddat").to_lower(), func(): main.act("load_coal", [sel.x, sel.y])))
				if not sel.get("out", {}).is_empty():
					context_box.add_child(_button(B.t("Take the goods"), func(): main.act("fluid_take", [sel.x, sel.y])))
		"vatska":
			var head := HBoxContainer.new()
			var icon := TextureRect.new()
			icon.texture = Models.icons.tool_icon(sel)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(40, 40)
			head.add_child(icon)
			var title := _h(B.t(B.FLUID_PARTS[sel.vt].name))
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(title)
			if Grid.has_pipe_port(sel):
				head.add_child(_button(B.t("Lay pipe"), func(): main.set_tool({"kind": "vatska", "vt": "ror"})))
			context_box.add_child(head)
			if Graph.supports(sel):
				context_box.add_child(_flow_button())
				_fluid_id = sel.id
				_fluid_readout = _p("")
				context_box.add_child(_fluid_readout)
				_fluid_meters = VBoxContainer.new()
				context_box.add_child(_fluid_meters)
				_update_fluid_readout()
			else:
				context_box.add_child(_p(_fluid_text(sel)))
			var fx: int = sel.x
			var fy: int = sel.y
			var frow := HBoxContainer.new()
			frow.add_theme_constant_override("separation", 8)
			var fd: Dictionary = B.FLUID_PARTS[sel.vt]
			if not sel.get("out", {}).is_empty():
				frow.add_child(_cta(B.t("Take the goods"), func(): main.act("fluid_take", [fx, fy]), B.t("Moves what the machine has made to the backpack."), true))
			if not fd.get("solid", {}).is_empty():
				frow.add_child(_cta(B.t("Put in %s") % B.item_name(fd.solid.keys()[0]).to_lower(), func(): main.act("fluid_load", [fx, fy]), B.t("Puts it in from the backpack."), sel.get("out", {}).is_empty()))
			if s.fluid_member(sel):
				frow.add_child(_button(B.t("Empty the pipes"), func(): _confirm_flush(sel), B.t("Pours out everything in these pipes and tanks, so that they can carry another liquid.")))
			context_box.add_child(frow)
			if fd.has("recipes"):
				var ropts := []
				for i in fd.recipes.size():
					ropts.append([i, fluid_recipe_text(fd.recipes[i])])
				context_box.add_child(_options(ropts, int(sel.get("rc", 0)), func(v): main.act("fluid_recipe", [fx, fy, int(v)])))
			if fd.get("valve", false):
				var mopts := []
				for i in B.VALVE_MODES.size():
					mopts.append([i, valve_mode_text(i)])
				context_box.add_child(_options(mopts, int(sel.get("mode", 0)), func(v): main.act("fluid_mode", [fx, fy, int(v)])))
			if s.fluid_member(sel) and s.nets_at(sel).all(func(net): return net.amount == 0):
				# tomma rör kan märkas, så att en maskin med flera utflöden vet vart vad ska
				var kopts := [["", B.t("Any liquid")]]
				liquid_book.refresh(s)
				for f in B.FLUIDS:
					if liquid_book.pages.has(f) or f == sel.get("fk", ""):
						kopts.append([f, B.t("Only %s") % B.fluid_name(f).to_lower()])
				var krow := HBoxContainer.new()
				var kl := Label.new()
				kl.text = B.t("These pipes take:")
				krow.add_child(kl)
				krow.add_child(_options(kopts, str(sel.get("fk", "")), func(v): main.act("fluid_mark", [fx, fy, str(v)])))
				context_box.add_child(krow)
			if sel.vt != "tank":
				context_box.add_child(_p("[color=#aec4d5]" + fluid_about(sel.vt) + "[/color]"))
			if Grid.has_pipe_port(sel):
				_liquid_link(sel)
		"odling":
			context_box.add_child(_h(B.t("Selected: Planter bed")))
			context_box.add_child(_p(_bed_text(sel)))
			var bx: int = sel.x
			var by: int = sel.y
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_cta(B.t("Harvest and plant"), func(): main.act("tend", [bx, by]), B.t("Harvest ripe trees and fill empty plots. Spare saplings stay in your backpack."), true))
			brow.add_child(_cta(B.t("Mulch"), func(): main.act("mulch_bed", [bx, by]), B.t("Improve the soil with up to %d saplings from your backpack.") % B.BED_PLOTS))
			context_box.add_child(brow)
			_liquid_link(sel)
			context_box.add_child(_p("[color=#aaaaaa]" + B.t("A tree gives %d bark. The press makes resin from bark, and the nursery makes 2 saplings from 1 bark: part of the harvest has to go back. Show an apprentice the bed and a storage, and it fetches saplings from storages by itself.") % B.BARK_YIELD + "[/color]"))
		"rela":
			context_box.add_child(_h(B.t("Selected: Field relay")))
			var on: bool = s.relay_online(sel)
			var st: Dictionary = s.relay_stats(sel)
			var status := B.t("[color=#4ce8ff][b]Online[/b][/color] · remote build radius %d tiles") % int(B.RELAY_RADIUS) if on else B.t("[color=#ff7a6a][b]Offline – no power.[/b][/color]")
			context_box.add_child(_p("%s\n%s%s" % [
				status,
				B.t("Within radius: %d storage(s) · %d apprentice(s) (%d idle)") % [st.depots, st.robots, st.idle],
				_power_text(sel)]))
			var rpos := Vector2(sel.x + sel.w / 2.0, sel.y + sel.h / 2.0)
			var rrow := HBoxContainer.new()
			if not main.is_remote():
				rrow.add_child(_cta(B.t("Remote view"), func(): main.enter_remote(rpos), B.t("Pan over the outpost with WASD and lay build sites"), true))
			else:
				rrow.add_child(_button(B.t("Back to me (Esc)"), func(): main.stop_remote()))
			context_box.add_child(rrow)

## Samma tre stilar återkommer i alla lager. Behåll dem när
## lastpanelen byter lager flera gånger under en körning.
var _slot_styles: Array[StyleBoxFlat] = []

func _slot_style(index: int) -> StyleBoxFlat:
	if _slot_styles.is_empty():
		for i in 3:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0.35) if i == 0 else Color(1, 1, 1, 0.2 if i == 2 else 0.09)
			sb.set_corner_radius_all(6)
			sb.set_border_width_all(1)
			sb.border_color = Color(1, 1, 1, 0.14 if i == 0 else 0.3)
			_slot_styles.append(sb)
	return _slot_styles[index]

## En plats i lagret eller en hög i ryggsäcken: en ruta med varans bild och antalet i hörnet.
func _slot(item, n: int, tip: String, cb = null, tile := 58) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(tile, tile)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _slot_style(0 if st == "disabled" else (2 if st == "hover" else 1)))
	if item == null and cb == null:
		b.disabled = true
		return b
	b.icon = item_icon(item) if item != null else null
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", mini(36, tile - 11))
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var l := Label.new()
	l.text = str(n)
	l.add_theme_font_size_override("font_size", 13 if tile < 50 else 14)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.position -= Vector2(5, 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if cb != null:
		b.pressed.connect(func():
			main.play("click", -14.0)
			cb.call())
	return b

func _slot_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	return g

## Ett avgränsat block i sammanhangspanelen: egen ruta, så att lagret, önskemålen
## och ryggsäcken inte flyter ihop.
func _block() -> VBoxContainer:
	var p := _panel(Color(1, 1, 1, 0.05))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	context_box.add_child(p)
	return v

## Ryggsäcken i grupper (råvaror, material, delar), så att en full ryggsäck går att läsa.
## `tip` och `cb` anropas med varan och antalet.
func _backpack_groups(into: Container, tip: Callable, cb: Callable) -> void:
	var s = main.s
	for grp in B.ITEM_GROUPS:
		var owned: Array = grp[1].filter(func(it): return int(s.store.get(it, 0)) > 0)
		if owned.is_empty():
			continue
		into.add_child(_grey(B.t(grp[0])))
		var g := _slot_grid()
		for it in owned:
			var item: String = it
			var n: int = int(s.store.get(item, 0))
			g.add_child(_slot(item, n, tip.call(item, n), func(): cb.call(item, n)))
		into.add_child(g)

## I centrallagret visas en summa per vara i fast ordning. Bara räknarna
## ändras när banden går, så panelens väljare kan stå öppna under tiden.
var _hub_ui := {}
var _box_ui := {}

func _hub_stock(parent: Container, depot: Dictionary) -> void:
	var head := HBoxContainer.new()
	var title := _h(Grid.hub_title(depot))
	title.tooltip_text = title.text
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var count := _small("")
	count.modulate = MINT
	head.add_child(count)
	parent.add_child(head)
	var bar := _stock_bar(B.HUB_SLOTS)
	parent.add_child(bar)
	var note := _grey(B.t("Click an item to move one stack."))
	parent.add_child(note)
	var cells := _slot_grid()
	parent.add_child(cells)
	_hub_ui = {"depot": depot, "count": count, "bar": bar, "grid": cells, "note": note, "cells": {}, "stock": -1}
	_update_hub_totals()

func _update_hub_totals() -> void:
	var d: Dictionary = _hub_ui.depot
	var stamp := hash(d.inv)
	if stamp == _hub_ui.stock:
		return
	_hub_ui.stock = stamp
	var slots := Grid.inv_slots(d)
	_hub_ui.bar.value = slots
	_hub_ui.count.text = "%d / %d" % [slots, B.HUB_SLOTS]
	_hub_ui.bar.tooltip_text = B.t("Storage · %d of %d slots") % [slots, B.HUB_SLOTS]
	_hub_ui.note.text = B.t("The storage is empty.") if slots == 0 else B.t("Click for one stack · Shift-click for all")
	_hub_ui.note.visible = slots == 0 or not Game.is_box(main.s.bed())
	_stock_cells(_hub_ui, d.inv, func(item): main.act("truck_load", [d.x, d.y, item, _cargo_count(B.STACK)]))

func _stock_bar(capacity: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = capacity
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("background", _flat(Color("101d2a"), Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", _flat(Color("42dec0"), Color.TRANSPARENT, 0, 0))
	return bar

## Återanvänd samma knappar i skåpet och lagret under lastning.
func _stock_cells(ui: Dictionary, inv: Dictionary, transfer: Callable) -> void:
	var index := 0
	for item in B.ITEMS:
		var count: int = inv.get(item, 0)
		var slot: Button = ui.cells.get(item)
		if count == 0:
			if slot:
				slot.visible = false
			continue
		if slot == null:
			slot = _slot(item, count, "", transfer.bind(item), ui.get("tile", 58))
			ui.grid.add_child(slot)
			ui.cells[item] = slot
		slot.visible = true
		if slot.get_index() != index:
			ui.grid.move_child(slot, index)
		index += 1
		slot.get_child(0).text = str(count)
		slot.tooltip_text = "%s  × %d" % [B.item_name(item), count]

# Varans ikon visar vilken av de aktiva beställningarna som passar takten.
func _delivery_rates(current: int, cb: Callable) -> OptionButton:
	var s = main.s
	var rates := []
	for limit in B.DEPOT_RATES:
		rates.append([limit, B.t("Full speed") if limit == 0 else "%d/min" % limit])
	var menu := _options(rates, current, cb)
	menu.add_theme_constant_override("icon_max_width", 20)
	var orders := [s.current_order(), s.current_side_order(), s.current_ice_order()]
	var run := Industry.active(s)
	if not run.is_empty() and Industry.phase(run).seconds > 0:
		var items: Dictionary = Industry.phase(run).items
		for it in items:
			orders.append({"kind":"flow", "item":it, "amount":items[it]})
	for order in orders:
		if order == null or order.kind != "flow":
			continue
		var idx := B.DEPOT_RATES.find(order.amount)
		if idx >= 0:
			menu.set_item_icon(idx, item_icon(order.item))
			menu.get_popup().set_item_tooltip(idx, B.t("Order · %s · %d/min") % [B.item_name(order.item), order.amount])
	return menu

func _hub_lanes(parent: Container, depot: Dictionary) -> void:
	var dir: String = [B.t("north"), B.t("east"), B.t("south"), B.t("west")][depot.rot]
	var links := GridView.inlets(main.world_view.nodes.get(depot.id))
	var heading := HBoxContainer.new()
	var count := _small(B.t("Belt inputs · %d") % links.x)
	count.modulate = Color("7fd4ff")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(count)
	heading.add_child(_grey((B.t("Front · %s") if links.y else B.t("Belt outputs · %s")) % dir))
	parent.add_child(heading)
	var items := [["", B.t("All items")], ["off", B.t("Closed")]] + _item_options()
	for i in 2:
		var lane: int = i
		var rule: Dictionary = depot.lanes[i]
		var row := HBoxContainer.new()
		var label := _h("AB"[i])
		label.modulate = Color("28efd3") if i == 0 else ACCENT
		label.custom_minimum_size.x = 24
		row.add_child(label)
		if links.y & (1 << lane):
			label.modulate = Color("7fd4ff")
			row.add_child(_small(B.t("Input · point the belt out to unload")))
			parent.add_child(row)
			continue
		var choose := product_options(items, rule.item, 2, func(v): main.act("hub_output", [depot.x, depot.y, lane, v, rule.per_min]))
		choose.name = "Gate" + str(lane)
		choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choose.tooltip_text = B.t("Run a belt straight out of this gate. Other items stay in storage.")
		row.add_child(choose)
		var speed := _delivery_rates(rule.per_min, func(v): main.act("hub_output", [depot.x, depot.y, lane, rule.item, v]))
		speed.name = "Rate" + str(lane)
		speed.disabled = rule.item == "off"
		row.add_child(speed)
		parent.add_child(row)

func _selected_depot():
	if main.selected_id < 0 or main.view != "floor" or main.teach != null:
		return null
	return Game.Distribution.depot(main.s, main.selected_id)

func show_storage(v := true) -> void:
	var depot = _selected_depot()
	if not v or depot == null:
		_set_window(storage_panel, false)
		return
	_set_window(storage_panel, true)
	storage_panel.refresh(self, depot, true)

## Visa på kartan och följ ett stopp ska fortfarande kunna visa världen.
func _lager_block(sel: Dictionary) -> void:
	var row := HBoxContainer.new()
	var open := _top(Game.Distribution.title(sel), "lager", show_storage, B.t("Open storage"))
	open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(open)
	row.add_child(_top("", "stang", func():
		main.selected_id = -1
		refresh_context(), B.t("Close")))
	context_box.add_child(row)

## Från förarplatsen i lastbilen: flaket, lagret intill och ryggsäcken.
var _truck_stock := {}
var _flat_ui := {}
var _truck_stop # lagret som lastpanelen visar, eller null ute på vägen

func _truck_block() -> void:
	var s = main.s
	var b: Dictionary = s.bed()
	_truck_stop = s.truck_depot()
	if Game.is_box(b):
		_box_inventory(b)
	else:
		_flatbed_inventory(b)
	if _truck_stop != null and _truck_stop.has("hub"):
		_vehicle_transfer(context_box, _truck_stop)
		return
	var bag := _column(6)
	context_box.add_child(bag)
	_truck_stock.bag = bag
	_refresh_truck_stock(_truck_stop)

func _cargo_count(n: int) -> int:
	return 0 if Input.is_key_pressed(KEY_SHIFT) else n

## Ett skåp kan ha 24 buntar. Visa en enda ikon och en summa per vara.
func _box_inventory(b: Dictionary) -> void:
	var title := _h("")
	var bar := _stock_bar(B.BOX_SLOTS)
	var note := _grey("")
	var grid := _slot_grid()
	context_box.add_child(title)
	context_box.add_child(bar)
	context_box.add_child(note)
	context_box.add_child(grid)
	_box_ui = {"bed": b, "title": title, "bar": bar, "note": note, "grid": grid, "cells": {}, "stock": -1}
	_update_box_totals()

func _update_box_totals() -> void:
	var b: Dictionary = _box_ui.bed
	var stamp := hash(b.inv)
	if stamp == _box_ui.stock:
		return
	_box_ui.stock = stamp
	var used := Grid.inv_slots(b)
	_box_ui.title.text = B.t("Box truck · %d of %d slots") % [used, B.BOX_SLOTS]
	_box_ui.bar.value = used
	_box_ui.note.text = B.t("The cargo box is empty.") if used == 0 else B.t("Click for one stack · Shift-click for all")
	_stock_cells(_box_ui, b.inv, func(item): _unload_stack(item, _cargo_count(B.STACK)))

func _flatbed_inventory(b: Dictionary) -> void:
	var stacks: Array = Grid.inv_stacks(b)
	context_box.add_child(_h(B.t("Flatbed · %d of %d slots") % [stacks.size(), B.TRUCK_SLOTS]))
	var hint := _grey("")
	context_box.add_child(hint)
	var g := _slot_grid()
	for i in B.TRUCK_SLOTS:
		if i < stacks.size():
			var it: String = stacks[i][0]
			var n: int = stacks[i][1]
			g.add_child(_slot(it, n, "", _unload_stack.bind(it, n)))
		else:
			g.add_child(_slot(null, 0, ""))
	context_box.add_child(g)
	_flat_ui = {"hint":hint, "grid":g, "stacks":stacks}
	_flatbed_hint()

func _unload_stack(it: String, n: int) -> void:
	if _truck_stop != null:
		main.act("truck_unload", [_truck_stop.x, _truck_stop.y, it, n])
	else:
		main.act("truck_take", [it, n])

func _flatbed_hint() -> void:
	var docked := _truck_stop != null
	_flat_ui.hint.text = B.t("Click a stack to unload it into the storage.") if docked else B.t("Click a stack to take it to the backpack.")
	var tip := B.t("Unload %d %s into the storage") if docked else B.t("Take %d %s to the backpack")
	for i in _flat_ui.stacks.size():
		var stack: Array = _flat_ui.stacks[i]
		_flat_ui.grid.get_child(i).tooltip_text = tip % [stack[1], B.item_name(stack[0]).to_lower()]

func _vehicle_transfer(parent: VBoxContainer, dep) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.add_child(_cta(B.t("Load all"), _transfer_all.bind("truck_load"), B.t("Load as much as the vehicle can carry"), true))
	r.add_child(_cta(B.t("Unload all"), _transfer_all.bind("truck_unload"), B.t("Unload as much as the storage can hold")))
	parent.add_child(r)
	if dep != null and dep.has("hub"):
		_hub_stock(parent, dep)
		return
	var title := _h("")
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 8)
	gap.add_child(title)
	parent.add_child(gap)
	parent.add_child(_grey(B.t("Click a stack to load it.")))
	var grid := _slot_grid()
	for i in B.LAGER_SLOTS:
		grid.add_child(_slot(null, 0, "", _load_stack.bind(i)))
	parent.add_child(grid)
	_truck_stock = {"title":title, "grid":grid, "stacks":[], "stamp":-1, "transfer":parent}

func _transfer_all(action: String) -> void:
	if _truck_stop != null:
		main.act(action, [_truck_stop.x, _truck_stop.y, "", 0])

func _load_stack(i: int) -> void:
	if _truck_stop == null or not _truck_stock.has("bag") or i >= _truck_stock.stacks.size():
		return
	var stack: Array = _truck_stock.stacks[i]
	var n: int = _cargo_count(stack[1]) if Game.is_box(main.s.bed()) else stack[1]
	main.act("truck_load", [_truck_stop.x, _truck_stop.y, stack[0], n])

func _refresh_truck_stock(dep) -> void:
	var change := (_truck_stop == null) != (dep == null)
	_truck_stop = dep
	if dep != null and _truck_stock.transfer.get_parent() != context_box:
		_truck_stock.transfer.reparent(context_box, false)
	if dep == null and _truck_stock.bag.get_child_count() == 0:
		_vehicle_backpack(_truck_stock.bag)
	_truck_stock.transfer.visible = dep != null
	_truck_stock.bag.visible = dep == null
	if change and not _flat_ui.is_empty():
		_flatbed_hint()
	if dep == null:
		return
	var stamp := hash(dep.get("inv", {}))
	if _truck_stock.stamp == stamp:
		return
	_truck_stock.stamp = stamp
	var stacks := Grid.inv_stacks(dep)
	_truck_stock.title.text = B.t("The storage alongside · %d of %d slots") % [stacks.size(), B.LAGER_SLOTS]
	for i in B.LAGER_SLOTS:
		var stack = stacks[i] if i < stacks.size() else null
		if i < _truck_stock.stacks.size() and _truck_stock.stacks[i] == stack:
			continue
		var button: Button = _truck_stock.grid.get_child(i)
		var count: Label = button.get_child(0)
		count.visible = stack != null
		button.disabled = stack == null
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if stack == null else Control.CURSOR_POINTING_HAND
		button.icon = item_icon(stack[0]) if stack != null else null
		button.tooltip_text = B.t("Load %d %s") % [stack[1], B.item_name(stack[0]).to_lower()] if stack != null else ""
		if stack != null:
			count.text = str(stack[1])
	_truck_stock.stacks = stacks

func _vehicle_backpack(parent: VBoxContainer) -> void:
	parent.add_child(_p(B.t("[color=#aaaaaa]Drive up to a storage, within %d tiles, to load and unload without getting out.[/color]") % int(B.TRUCK_REACH)))
	var gap2 := MarginContainer.new()
	gap2.add_theme_constant_override("margin_top", 8)
	gap2.add_child(_grey(B.t("Backpack · Click to load a stack.")))
	parent.add_child(gap2)
	_backpack_groups(parent,
		func(it, n): return B.t("Load %d %s from the backpack") % [mini(int(n), B.STACK), B.item_name(it).to_lower()],
		func(it, _n): main.act("truck_put", [it, _cargo_count(B.STACK)]))
	var r2 := HBoxContainer.new()
	r2.add_child(_cta(B.t("All to the backpack"), func(): main.act("truck_take", ["", 0]), B.t("Move as much cargo as fits in the backpack")))
	parent.add_child(r2)

var _robot_readout: RichTextLabel

static func robot_hint(r: Dictionary) -> String:
	match r.state:
		"no_path": return B.t("Open a path to the red mark. The apprentice will try again.")
		"empty": return B.t("Show a new ore patch of the same kind.")
		"notree": return B.t("Show another grove or wait for a free tree.")
		"nolager": return B.t("Make space in a storage or build another one.")
		"filtered": return B.t("Allow the cargo under Apprentices drop off in a nearby storage.")
		"nomat": return B.t("Put these items in storage. Apprentices cannot use your backpack.")
		"wait": return B.t("Free up space at the drop-off point.")
	return ""

func _update_robot_readout() -> void:
	var s = main.s
	var r = s.robot_by_id(main.selected_robot)
	if r == null:
		return
	var ch = s.chore_by_id(r.chore) if r.chore != "" else null
	var color := "#ff9c75" if Game.robot_stuck(r) else "#73efd1"
	var status := robot_activity(r, main.ROBOT_STATE)
	var route = r.get("route")
	if r.state == "nomat" and r.has("shortage"):
		status = B.t("Missing in storage · %s") % Game.cost_text(r.shortage.items)
	if r.state == "walk" and ch != null:
		status = B.t("walking to %s") % B.item_name(ch.steps[r.step].it).to_lower() if ch.steps[r.step].k == "mine" else status
	var caption := "[color=%s][b]%s[/b][/color]" % [color, status.left(1).to_upper() + status.substr(1)]
	if ch != null and ch.steps.size() > 1 and r.get("dump") == null:
		caption += "   ·   " + B.t("Step %d of %d") % [r.step + 1, ch.steps.size()]
	if route != null and (Game.robot_stuck(r) or route.i < route.points.size() - 1):
		caption += "   [color=#bed0df]→  %d, %d[/color]" % [route.work.x, route.work.y]
	if r.state == "nomat" and r.has("shortage"):
		var q = s.site_at(r.shortage.x, r.shortage.y)
		if q != null:
			caption += "\n" + B.t("Nearest free build site · %s (%d, %d)") % [_part_name(q.t), q.x, q.y]
			if s.depots().is_empty():
				caption += "\n" + B.t("Build a storage first.")
	var cargo := []
	for it in r.carry:
		cargo.append("%d %s" % [r.carry[it], B.item_name(it).to_lower()])
	caption += "\n" + B.t("Load %d/%d") % [Game.carried(r), s.robot_carry_max()]
	if not cargo.is_empty():
		caption += "   ·   " + ", ".join(cargo)
	elif r.get("haul") != null:
		caption += "   ·   " + B.t("Picking up %d %s") % [r.haul.n, B.item_name(r.haul.it).to_lower()]
	var hint := robot_hint(r)
	if hint != "":
		caption += "\n[color=#ffd19b]" + hint + "[/color]"
	if r.has("experience"):
		for project in r.experience:
			if not s.ideas.has(project) and not s.research_is_done(project):
				var count := IdeaPanel.counter(project, Vector2i(0, r.experience[project]))
				caption += "\n[color=#a9c7d9]" + B.t("Idea · %s") % B.t(B.research_def(project).name) + "  ·  " + count + "[/color]"
	if _robot_readout.text != caption:
		_robot_readout.text = caption

func _shared_chore_warning(rb) -> String:
	if rb == null or rb.chore == "":
		return ""
	var ids: Array = main.s.chore_members(rb.chore)
	if ids.size() < 2:
		return ""
	return B.t("New steps will apply to apprentices %s, including anyone on a break.") % ", ".join(ids.map(func(i): return str(i)))

func _teaching_steps(steps: Array) -> void:
	var s = main.s
	var instructions := B.t("Do the chore yourself now: mine ore or crystal, or fell a tree (hold the left mouse button). Click a storage if the apprentice should unload right there, otherwise it goes to the nearest storage when it is full. A click on a coal plant makes it refuel the plant with coal it has mined. A click on a planter bed makes it tend the bed.")
	var row := HBoxContainer.new()
	var done := _cta(B.t("Done"), main.finish_teach, B.t("The apprentice starts working"), true)
	done.disabled = steps.is_empty()
	row.add_child(done)
	row.add_child(_button(B.t("Cancel"), main.cancel_teach))
	row.add_child(help_card.badge(B.t("Show a chore"), instructions, "teach"))
	context_box.add_child(row)
	if steps.is_empty():
		context_box.add_child(_p(B.t("Hold the left mouse button on ore or a tree. The apprentice watches what you do.")))
		return
	var list := GridContainer.new()
	list.columns = 3
	list.add_theme_constant_override("h_separation", 9)
	context_box.add_child(list)
	for i in steps.size():
		var st: Dictionary = steps[i]
		var number := _small(str(i + 1))
		number.add_theme_color_override("font_color", Color("ffcd84"))
		list.add_child(number)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(26, 26)
		match st.k:
			"mine": icon.texture = item_icon(s.ore.get(st.c, "metall"))
			"chop": icon.texture = item_icon("ved")
			"tend": icon.texture = Models.icons.tool_icon({"kind":"odling"})
			"coal": icon.texture = Models.icons.tool_icon({"kind":"power", "ptype":"kolkraft"})
			"feed":
				var dest = s.world.at(st.c.x, st.c.y)
				if dest != null:
					icon.texture = Models.icons.tool_icon({"kind":"matare" if dest.kind == "source" else ("central" if dest.has("hub") else "lager")})
		list.add_child(icon)
		list.add_child(_small(s.step_text(st)))
	if main.advisor_on and not s.first_steps.has("taught"):
		if steps[-1].k in ["mine", "chop"]:
			var tip := B.t("Click a storage to unload there each trip. Or choose Done to unload when full.")
			if s.depots().is_empty():
				tip = B.t("Choose Done to start. Build a storage for the apprentice to unload when full.")
			context_box.add_child(_p(tip))
		elif steps[-1].k == "feed" and steps.size() > 1:
			context_box.add_child(_p(B.t("Choose Done. The apprentice will repeat these steps on its own.")))

func _context_robot() -> void:
	var s = main.s
	if main.teach != null:
		context_box.add_child(_h(B.t("Showing a chore to apprentice %d") % main.teach.robot))
		var warning := _shared_chore_warning(s.robot_by_id(main.teach.robot))
		if warning != "":
			context_box.add_child(_p("[color=#ffba69]" + warning + "[/color]"))
		_teaching_steps(main.teach.steps)
		context_box.add_child(_chore_labels_button())
		return
	var rb = s.robot_by_id(main.selected_robot) if main.selected_robot >= 0 else null
	if rb == null:
		return
	var id: int = int(rb.id)
	var top := HBoxContainer.new()
	top.add_child(Models.icons.portrait(id, 36))
	var title := _h(B.t("Apprentice %d") % id)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_button(B.t("Follow"), func(): main.watch(id), B.t("The camera goes to the apprentice and follows it. Walk or press Esc to come back.")))
	context_box.add_child(top)
	var card := _panel(Color("163440"))
	_robot_readout = _rich(324)
	_robot_readout.add_theme_constant_override("line_separation", 3)
	card.add_child(_robot_readout)
	context_box.add_child(card)
	_update_robot_readout()
	for project in Ideas.GOALS:
		if Ideas.available(s, project) and s.ideas[project].author == id:
			context_box.add_child(IdeaPanel.shortcut(self, project))
	var ch = s.chore_by_id(rb.chore) if rb.chore != "" else null
	var paused = s.chore_by_id(rb.paused_chore) if rb.has("paused_chore") else null
	if paused != null:
		var back := _cta(B.t("Resume chore") + " · " + B.tname(paused.name), func(): main.act("assign_chore", [id, paused.id]), s.steps_text(paused.steps), true)
		back.name = "ResumeChore"
		context_box.add_child(back)
	# lärlingar utan syssla bygger byggplatser: härifrån når man biblioteket
	if ch == null and (not s.library.is_empty() or not s.templates.is_empty()):
		var rb0 := HBoxContainer.new()
		rb0.add_child(_cta(B.t("Let it build from the library"), func(): show_library(true),
			B.t("Choose a container (Apprentice builds) or a template (Stamp). They become build sites that idle apprentices build from the storages."), paused == null))
		context_box.add_child(rb0)
	if ch == null:
		if paused != null:
			context_box.add_child(_p(B.t("Paused · %s") % s.steps_text(paused.steps)))
		else:
			context_box.add_child(_p(B.t("Without a chore, the apprentice builds and moves goods between storages.")))
		var r0 := HBoxContainer.new()
		r0.add_child(_cta(B.t("Show a chore"), func(): main.start_teach(id), "", paused == null and not s.first_steps.has("taught")))
		context_box.add_child(r0)
	else:
		var n: int = s.chore_users(ch.id)
		context_box.add_child(_p("[b]%s[/b] · %d %s\n%s" % [B.tname(ch.name), n, B.t("apprentice") if n == 1 else B.t("apprentices"), s.steps_text(ch.steps)]))
		context_box.add_child(_chore_labels_button())
		if ch.steps.any(func(st): return st.k == "tend"):
			context_box.add_child(_p("[color=#aaaaaa]" + B.t("Tending one bed = planting saplings (fetched from a storage nearby), mulching the rest and harvesting sap bark. Unloading is its own step: click a storage while you show the chore.") + "[/color]"))
		var affected := _shared_chore_warning(rb)
		if affected != "":
			context_box.add_child(_p("[color=#ffba69]" + affected + "[/color]"))
		var build := _button(B.t("Build for now"), func(): main.act("assign_chore", [id, ""]),
			B.t("Cargo goes to your backpack. The apprentice helps with construction and deliveries. Resume restarts the chore from step one."))
		build.name = "PauseChore"
		context_box.add_child(build)
		context_box.add_child(_button(B.t("Show the chore again"), func(): main.start_teach(id),
			affected if affected != "" else B.t("Replaces the steps with what you show now")))
	var others: Array = s.chores.filter(func(o): return o.id != rb.chore and o.id != rb.get("paused_chore", ""))
	if not others.is_empty():
		context_box.add_child(_p("[color=#abbac9]" + B.t("Or give it a chore that already exists. Point at a row to see where in the world it happens.") + "[/color]"))
	for other in others:
		var oid: String = other.id
		var osteps: Array = other.steps
		var n2: int = s.chore_users(other.id)
		var r2 := HBoxContainer.new()
		r2.add_theme_constant_override("separation", 8)
		var b2 := _button(B.t("Do as %s") % B.tname(other.name), func(): main.act("assign_chore", [id, oid]))
		b2.mouse_entered.connect(func(): main.show_chore_markers(osteps))
		b2.mouse_exited.connect(func(): _update_chore_markers())
		r2.add_child(b2)
		var d := _grey("%d %s · %s" % [n2, B.t("apprentice") if n2 == 1 else B.t("apprentices"), s.steps_text(osteps)])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r2.add_child(d)
		if n2 == 0 and s.chore_members(oid).is_empty():
			var name_text: String = B.tname(other.name)
			r2.add_child(_button("×", func(): ask(B.t("Delete %s and its steps?") % name_text, B.t("Delete"), func(): main.act("forget_chore", [oid])), B.t("Delete unused chore")))
		context_box.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_child(_button(B.t("Scrap"), func(): main.act("scrap_robot", [id]), B.t("Gives back %s") % B.cost_label(B.ROBOT_COST)))
	context_box.add_child(r3)

## En knapp som ser ut som en knapp: fylld (primary) eller med ram.
func _cta(text: String, cb: Callable, tip := "", primary := false) -> Button:
	var b := _button(text, cb, tip)
	var base := Color("e08a2c") if primary else Color(1, 1, 1, 0.06)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = base
		if st == "hover":
			sb.bg_color = base.lightened(0.15) if primary else Color(1, 1, 1, 0.16)
		elif st == "pressed":
			sb.bg_color = base.darkened(0.15) if primary else Color(1, 1, 1, 0.1)
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(0 if primary else 1)
		sb.border_color = Color(1, 1, 1, 0.38)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_font_size_override("font_size", 15)
	var fc := Color("1a1206") if primary else Color(0.95, 0.96, 1.0)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fc)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if DANGER_WORDS.any(func(w): return B.t(w) == text):
		_danger(b)
	return b

func _grey(text: String, w := 0) -> Label:
	var l := _small(text)
	l.add_theme_color_override("font_color", Color(0.66, 0.7, 0.76))
	if w > 0:
		l.custom_minimum_size = Vector2(w, 0)
	return l

## En rad i bibliotekskortet: grå etikett till vänster, sedan ikon och tal för varje vara.
func _library_line(label: String, items: Array, empty := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(_grey(label, 62))
	if items.is_empty() and empty != "":
		row.add_child(_small(empty))
	# varorna bryts på flera rader när de är många, annars blir kortet bredare än panelen
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 2)
	for it in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 4)
		pair.add_child(Models.icons._icon_rect(it[0], 24))
		var n := _small(it[1])
		n.custom_minimum_size = Vector2(46, 0)
		pair.add_child(n)
		flow.add_child(pair)
	row.add_child(flow)
	return row

## Ritningen ritas bara för det valda kortet, i samma rutnät som på ritbordet.
func _draw_design(plan: Control, v: Dictionary, problem := {}) -> void:
	var frame := Vector2(v.frame)
	var k := floorf(minf(plan.size.x / (frame.x + 2), plan.size.y / (frame.y + 2)))
	if k < 2:
		return
	var origin := ((plan.size - frame * k) * 0.5).floor()
	plan.draw_rect(Rect2(Vector2.ZERO, plan.size), Color("112536"))
	for x in int(frame.x) + 1:
		var a := origin + Vector2(x * k, 0)
		plan.draw_line(a, a + Vector2(0, frame.y * k), Color("2c4354"))
	for y in int(frame.y) + 1:
		var a := origin + Vector2(0, y * k)
		plan.draw_line(a, a + Vector2(frame.x * k, 0), Color("2c4354"))
	for e in v.entities:
		var bounds := Rect2(origin + Vector2(e.x, e.y) * k, Vector2(e.w, e.h) * k)
		if e.kind == "belt":
			plan.draw_rect(bounds, Color("425d72"))
			var d := Vector2(Grid.DX[e.rot], Grid.DY[e.rot]) * k * 0.24
			var h := bounds.get_center() + d * 0.5
			plan.draw_polyline(PackedVector2Array([h - d + d.orthogonal(), h, h - d - d.orthogonal()]), Color("c2dcec"), 1.2, true)
		else:
			var hall_part: bool = e.kind == "instance"
			plan.draw_rect(bounds.grow(-0.5), Color("225c66") if hall_part else Color("385574"))
			var tex: Texture2D = Models.icons.tool_icon({"kind":"copy", "module_id": e.module_id} if hall_part else e)
			if tex != null:
				var side := minf(bounds.size.x, bounds.size.y)
				plan.draw_texture_rect(tex, Rect2(bounds.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	for p in v.ports:
		var cell := Vector2(Grid.bench_port_cell(p, v.frame))
		var rect := Rect2(origin + cell * k, Vector2.ONE * k).grow(-1)
		plan.draw_rect(rect, Color("55d8c6") if p.dir == "in" else ACCENT)
		if Grid.port_id(p) == problem.get("port", ""):
			plan.draw_rect(rect.grow(-1), Color("fa745f"))
			plan.draw_rect(rect.grow(-2), Color.WHITE, false, 2)
			plan.draw_texture_rect(ui_icon("stang"), rect.grow(-k * 0.18), false, Color("101e2c"))
	var wall: int = problem.get("wall", -1)
	if wall >= 0:
		var first := Vector2(Grid.bench_port_cell({"edge":wall, "offset":0}, v.frame))
		var last := Vector2(Grid.bench_port_cell({"edge":wall, "offset":Grid.edge_length(wall, v.frame) - 1}, v.frame))
		var zone := Rect2(origin + first * k, (last - first + Vector2.ONE) * k).grow(-3)
		plan.draw_rect(zone, Color("a6d78e2b"))
		plan.draw_rect(zone, Color("a6d78e"), false, 2.5)


## Ett kort för den valda ritningen, med produktion, kostnad och byggval.
func _library_card(m: Dictionary, in_window := false) -> Control:
	var s = main.s
	var v: Dictionary = m.versions[-1]
	var mid: String = m.id
	var copies: int = s.containers().filter(func(e): return e.module_id == mid).size()
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_top", 0 if in_window else 8)
	var card := _surface(Color("1d3348"), 14, 12, EDGE) if in_window else _panel(Color(1, 1, 1, 0.07))
	wrap.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var head := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = B.tname(m.name)
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	var lvl: int = int(v.get("level", 1))
	var meta := "v%d · %d %s" % [m.versions.size(), copies, B.t("copy") if copies == 1 else B.t("copies")]
	if in_window:
		meta += "  ·  %d kW" % main.s.design_kw(v)
		var model := TextureRect.new()
		model.texture = Models.icons.tool_icon({"kind": "copy", "module_id": mid, "level": lvl})
		model.custom_minimum_size = Vector2(56, 52)
		model.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		model.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(model)
		var title := _column(2)
		title.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_child(title)
		name_l.tooltip_text = name_l.text
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_child(name_l)
		var dims := Grid.box_size(v.frame)
		title.add_child(_grey("%s  ·  %d×%d  ·  %s" % [B.t("Hall") if lvl >= 2 else B.t("container").capitalize(), dims.x, dims.y, meta]))
	else:
		head.add_child(name_l)
		head.add_child(_grey(("Hall · " if lvl >= 2 else "") + meta))
	box.add_child(head)
	if in_window and lvl >= 2:
		var old: Array = s.old_parts(v)
		if not old.is_empty():
			var note := _p(B.t("Older containers in this hall: %s. Open the hall, update the draft and check the belts.") % ", ".join(old.map(func(id): return B.tname(s.get_module(id).name))))
			note.modulate = Color("ffb454")
			box.add_child(note)
	if in_window:
		var plan := Control.new()
		plan.name = "DesignPlan"
		wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plan.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plan.custom_minimum_size.y = 156
		plan.draw.connect(_draw_design.bind(plan, v))
		plan.tooltip_text = B.t("Drawing board · %d × %d tiles. Green ports are inputs and orange ports are outputs.") % [v.frame.x, v.frame.y]
		box.add_child(plan)
	box.add_child(_library_line(B.t("Gives"), v.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
	box.add_child(_library_line(B.t("Needs"), v.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
	var cost := []
	if s.free_copies <= 0:
		for it in v.card.cost:
			if v.card.cost[it]:
				cost.append([it, "%d" % v.card.cost[it]])
	box.add_child(_library_line(B.t("Costs"), cost, B.t("nothing (free copy)")))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 4)
	gap.add_child(row)
	var in_hall: bool = main.view == "bench" and s.bench_level() > lvl
	var remote: bool = main.view == "floor" and main.is_remote()
	if not remote:
		row.add_child(_cta(B.t("Place in the hall") if in_hall else B.t("Place"), func():
			if in_window:
				show_library(false)
			main.set_tool({"kind": "copy", "module_id": mid}), B.t("Hold a copy in your hand and click where it should stand. You build it yourself."), true))
	if main.view == "floor" and s.has_unlock("robot"):
		row.add_child(_cta(B.t("Apprentice builds"), func():
			if in_window:
				show_library(false)
			main.set_tool({"kind": "copy", "module_id": mid, "site": true}), B.t("Click where it should stand: it becomes a build site, and an idle apprentice fetches the material from the storages and builds"), remote))
	row.add_child(_cta(B.t("Change") if in_window else B.t("Change on the drawing board"), func():
		if in_window:
			show_library(false)
		open_module(mid), B.t("Edit the design. Seal again to preview which copies and halls can upgrade.")))
	if in_window:
		row.add_child(_cta(B.t("Updates"), func(): show_updates(mid)))
	box.add_child(gap)
	return wrap

## Ett kort per mall: namn, storlek, kostnad och knappar.
func _template_card(m: Dictionary, in_window := false) -> Control:
	var s = main.s
	var tid: String = m.id
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_top", 0 if in_window else 8)
	var held: bool = main.tool.kind == "stamp" and main.tool.tid == tid
	var card := _panel(Color(0.56, 0.85, 1.0, 0.16) if held else Color(1, 1, 1, 0.07))
	wrap.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var top := HBoxContainer.new()
	var nl := Label.new()
	nl.text = B.tname(m.name)
	nl.add_theme_font_size_override("font_size", 17)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	top.add_child(nl)
	var angle: int = main.tool.get("turns", 0) if held and not in_window else 0
	var extent := Grid.rotated_size(m.w, m.h, angle)
	top.add_child(_grey(B.t("Template · %d parts · %d × %d") % [m.parts.size(), extent.x, extent.y]))
	box.add_child(top)
	# vad mallen består av, så att man känner igen den
	var kinds := {}
	for q in m.parts:
		var nm: String = _part_name(q.t)
		kinds[nm] = int(kinds.get(nm, 0)) + 1
	var bits := []
	for k in kinds:
		bits.append("%d %s" % [kinds[k], k])
	var cl := _small(", ".join(bits))
	cl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72))
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.custom_minimum_size = Vector2(300, 0)
	box.add_child(cl)
	var cost := []
	var tc: Dictionary = s.template_cost(m)
	for it in tc:
		if tc[it]:
			cost.append([it, "%d" % tc[it]])
	box.add_child(_library_line(B.t("Costs"), cost, B.t("nothing")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if held and not in_window:
		row.add_child(_top(B.t("Rotate") + "  R", "medurs", func(): main.turn_tool(1), B.t("Rotate clockwise by 90°")))
	else:
		row.add_child(_cta(B.t("Stamp"), func():
			show_library(false)
			main.set_tool({"kind": "stamp", "tid": tid}), B.t("Hold the template in your hand and click where it should stand. The parts become build sites that apprentices build."), true))
	row.add_child(_cta(B.t("Remove"), func(): main.act("delete_template", [tid]), B.t("The template disappears. What is already built stays.")))
	box.add_child(row)
	return wrap

## Vad en del i en mall heter, i klartext.
func _part_name(t: Dictionary) -> String:
	match t.kind:
		"belt": return B.t("belt")
		"bridge": return B.t("belt bridge")
		"splitter": return B.t("splitter")
		"sorter": return B.t("sorter")
		"drill": return B.t("drill")
		"central": return B.t("Warehouse")
		"lager": return B.t("storage")
		"matare": return B.t("Feeder")
		"rela": return B.t("field relay")
		"odling": return B.t("planter bed")
		"vatska": return B.t(B.FLUID_PARTS[t.vt].name).to_lower()
		"power": return B.t(str(B.POWER[t.ptype].get("name", t.ptype))).to_lower()
		"copy":
			var md = main.s.get_module(t.module_id)
			return B.tname(md.name) if md != null else B.t("container")
	return t.kind

## Ritningsstämpeln: knappen som markerar ett område, mallarna och byggplatserna som väntar.
func _templates_block() -> void:
	var s = main.s
	if not s.has_unlock("mall"):
		return
	var head := HBoxContainer.new()
	var hl := _h(B.t("Templates (%d)") % s.templates.size())
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	head.add_child(_cta(B.t("Mark area"), func(): main.set_tool({"kind": "mall"}), B.t("Drag over what you want to save as a template"), s.templates.is_empty()))
	context_box.add_child(head)
	if main.tool.kind == "mall":
		context_box.add_child(_p(B.t("[color=#8fd8ff]Hold the left mouse button and drag over drills, belts, poles, storages and containers. Release to save.[/color]")))
	elif s.templates.is_empty():
		context_box.add_child(_p(B.t("[color=#aaaaaa]A template is a piece of the world that you can stamp again somewhere else.[/color]")))
	# mallarna själva ligger i biblioteksfönstret (B). Här visas bara den man håller i handen.
	for m in s.templates:
		if main.tool.kind == "stamp" and main.tool.tid == m.id:
			context_box.add_child(_template_card(m))
	if not s.sites.is_empty():
		var free: int = s.robots.filter(func(r): return r.chore == "").size()
		var srow := HBoxContainer.new()
		var sl := _small(B.t("%d build sites waiting · %d %s") % [s.sites.size(), free, B.t("idle apprentice") if free == 1 else B.t("idle apprentices")])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(120, 0)
		srow.add_child(sl)
		srow.add_child(_cta(B.t("Remove all"), func(): main.act("clear_sites", []), B.t("All build sites disappear. Nothing is paid for yet.")))
		var sg := MarginContainer.new()
		sg.add_theme_constant_override("margin_top", 8)
		sg.add_child(srow)
		context_box.add_child(sg)
		var smiss: Dictionary = s.sites_missing()
		if not smiss.is_empty():
			context_box.add_child(_p(B.t("[color=#ff9a7a][b]Missing in the storages:[/b] %s[/color]") % Game.cost_text(smiss)))
		if s.depots().is_empty():
			context_box.add_child(_p(B.t("[color=#ffd27a]There is no storage. Apprentices only fetch from storages, not from the backpack.[/color]")))
		if free == 0:
			context_box.add_child(_p(B.t("[color=#ffd27a]No apprentice is idle. Give an apprentice \"no chore\", or click a build site with Select to build it yourself from the backpack.[/color]")))
		else:
			context_box.add_child(_p(B.t("[color=#aaaaaa]The apprentices fetch the material from the nearest storage that has it. Right-click on a build site removes it.[/color]")))

var _route_need: Label

func carrier_need() -> Label:
	var label := _small("")
	label.add_theme_color_override("font_color", Color("ffc478"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	update_carrier_need(label)
	return label

func update_carrier_need(label: Label) -> void:
	var gap: Dictionary = main.s.payment_missing(B.CARRIER_COST)
	label.visible = not gap.is_empty()
	label.text = "" if gap.is_empty() else B.t("Carrier") + "  ·  " + B.missing_text(gap)

## Från lastbilen: spela in en rutt åt en bärare. Under inspelningen syns stoppen och knapparna Klar och Avbryt.
func _route_block() -> void:
	var s = main.s
	if not s.in_car or not s.has_truck():
		return
	var box := Game.is_box(s.bed())
	if not s.has_unlock("barare"):
		if box and s.research_open():
			context_box.add_child(_button(B.t("Unlock routes · The Carrier"), func(): _focus_research("barare"),
				B.t("Research the Carrier to let this truck drive a route automatically.")))
		return
	var rec = main.route_rec
	var truck_tip := B.t("You get out. This truck repeats the route with up to %d stacks. Park it to drive it yourself.") % B.BOX_SLOTS
	if rec == null:
		var row := HBoxContainer.new()
		var record := _cta(B.t("Record route") if box else B.t("Record a route for a carrier"), func(): main.start_route(),
			truck_tip if box else B.t("Drive the route once yourself, and the carrier then drives it again and again. The carrier costs %s and carries %d stacks. You have %d of %d.") % [B.cost_label(B.CARRIER_COST), B.CARRIER_SLOTS, s.carriers.size(), B.CARRIER_MAX], box)
		if not box:
			payment_tip(record, B.CARRIER_COST)
		record.name = "RecordRoute"
		row.add_child(record)
		if box and not s.lines.is_empty():
			row.add_child(_button(B.t("Lines"), func(): show_lines(), B.t("Show lines, cargo and arrivals")))
		context_box.add_child(row)
		return
	var editing: bool = rec.has("line") or rec.carrier >= 0
	var steps: Array = main.route_steps()
	var stops: Array = steps.filter(func(st): return st.k != "go")
	var head := HBoxContainer.new()
	var title := _h(B.t("Recording line %d") % rec.line if rec.has("line") else B.t("Recording a route"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Cancel"), func(): main.cancel_route()))
	context_box.add_child(head)
	var full: bool = s.carriers.size() >= B.CARRIER_MAX and not editing
	if full:
		context_box.add_child(_p("[color=#ffd27a]" + B.t("All %d vehicle slots are in use. Save the line or free a slot.") % B.CARRIER_MAX + "[/color]"))
	var hint := ""
	if rec.get("overflow", false):
		hint = B.t("The recording is full. Cancel and record a shorter route.")
	elif not stops.any(func(st): return st.k == "load"):
		hint = B.t("Load from a storage to record a pickup.")
	elif not stops.any(func(st): return st.k == "unload"):
		hint = B.t("Drive to another storage and unload.")
	if hint != "":
		context_box.add_child(_p("[color=#ffd27a]" + hint + "[/color]"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 5)
	if hint == "" and editing:
		row.add_child(_cta(B.t("Done: new route"), func(): main.finish_route(), B.t("All carriers on this line will switch at the next stop."), true))
	elif hint == "":
		if not full:
			if box:
				var issue := Game.Freight.truck_route_error(stops)
				if issue == "":
					var start := _cta(B.t("Start truck"), func(): main.dispatch_truck(), truck_tip, true)
					start.name = "DispatchTruck"
					row.add_child(start)
				else:
					context_box.add_child(_p("[color=#ffd27a]" + issue + "[/color]"))
			var build := _cta(B.t("Build carrier") if box else B.t("Done: build carrier"), func(): main.finish_route(), B.t("Costs %s. The carrier starts driving the route at once.") % B.cost_label(B.CARRIER_COST), not box)
			_route_need = carrier_need()
			context_box.add_child(_route_need)
			payment_tip(build, B.CARRIER_COST)
			build.name = "BuildRouteCarrier"
			row.add_child(build)
		var save := _cta(B.t("Save line"), main.finish_route.bind(true), B.t("Keep the recording without buying a vehicle. Assign one in Lines whenever you like."), full)
		save.name = "SaveRoute"
		row.add_child(save)
	if full:
		var manage := _button(B.t("Manage vehicles"), func(): show_lines(s.carriers[0].line if not s.carriers.is_empty() else 0), B.t("Park a truck or scrap a carrier. Your recording stays open."))
		manage.name = "ManageFleet"
		row.add_child(manage)
	if row.get_child_count() > 0:
		context_box.add_child(row)
	else:
		row.free()
	if not stops.is_empty():
		context_box.add_child(_p(s.route_text(stops)))

func scrap_carrier_button(id: int) -> Button:
	var refund := B.t("Gives back %s. The cargo ends up in the backpack.") % B.cost_label(B.CARRIER_COST)
	var btn := _button(B.t("Scrap"), func():
		ask(B.t("Scrap carrier %d? The line is kept.") % id + "\n" + refund, B.t("Scrap"), func(): main.act("scrap_carrier", [id])), refund)
	btn.name = "ScrapCarrier" + str(id)
	return btn

func reroute_button(fleet: String, id: int) -> Button:
	var btn := _button(B.t("Recalculate route"), func():
		if fleet == "pack":
			main.act("pack_command", ["reroute"])
		else:
			main.act("reroute", [fleet, id]))
	btn.name = "Recalculate"
	btn.icon = ui_icon("transport_link")
	btn.add_theme_constant_override("icon_max_width", 18)
	btn.add_theme_color_override("icon_normal_color", ACCENT)
	btn.tooltip_text = B.t("Find a new path from here to the next stop. Keep the recorded line and cargo.") if fleet == "line" else B.t("Find a clear route from here without unloading or changing the stops.")
	return btn

func park_truck_button(id: int) -> Button:
	var btn := _button(B.t("Park truck"), func(): main.act("park_truck", [id]), B.t("Stop here and keep the cargo. You can reuse the line."))
	btn.name = "ParkTruck"
	return btn

func _context_carrier() -> void:
	var s = main.s
	var cb = s.carrier_by_id(main.selected_carrier) if main.selected_carrier >= 0 else null
	if cb == null or main.route_rec != null:
		return
	var id: int = int(cb.id)
	var box := _block()
	var line = s.line_by_id(cb.line)
	var head := HBoxContainer.new()
	var name := _h(Game.Freight.vehicle_name(cb))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	head.add_child(_button(B.t("Follow"), func(): main.follow_carrier(id)))
	head.add_child(_button(B.t("Lines"), func(): show_lines(cb.line)))
	box.add_child(head)
	box.add_child(_p(B.t("%s · carrying %d of %d") % [main.carrier_status(cb).capitalize(), s.carrier_load(cb), Game.Freight.slots(cb) * B.STACK]))
	if cb.state == "lost":
		box.add_child(_p(B.t("[color=#ffd27a]The storage it is going to has been demolished. Place a storage on the same tile or record the route again.[/color]")))
	if cb.has("truck"):
		if cb.state in ["blocked", "detour", "go", "turning"] and is_same(cb.owner, s.garage):
			box.add_child(reroute_button("line", id))
		if cb.state == "blocked":
			box.add_child(_p(B.t("Looking for a clear detour. If the stop is blocked, clear the road or park the truck and drive it yourself.")))
		if line != null:
			box.add_child(_p(FreightPanel.title(line) + "\n" + s.route_text(line.route)))
		if is_same(cb.owner, s.garage):
			box.add_child(park_truck_button(id))
		return
	if cb.get("pending", false):
		box.add_child(_p(B.t("Switch at stop")))
	var names: Array = s.lines.map(func(l): return [l.id, FreightPanel.title(l)])
	var pick := _options(names, cb.line, func(v): main.act("assign_line", [id, v]))
	pick.tooltip_text = B.t("Change line at the next stop. The carrier keeps its cargo.")
	box.add_child(pick)
	if line != null:
		box.add_child(_p(s.route_text(line.route)))
	var row := HBoxContainer.new()
	row.add_child(_button(B.t("Record again"), func(): main.record_line(cb.line), B.t("Drive the new route in a flatbed or box truck. Carriers switch at the next stop and keep their cargo.")))
	row.add_child(scrap_carrier_button(id))
	box.add_child(row)

func _trial_panel(e: Dictionary) -> void:
	var s = main.s
	var id: String = e.prototype
	var trial: Dictionary = s.trials[id]
	var panel := _block()
	panel.get_parent().name = "PrototypePanel"
	panel.add_child(_h(_trial_line(s, id)))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.max_value = 2 if id == "bro" else (Field.OUTPUT if id == "aluminium" else Trial.DRILL_GOAL)
	bar.value = int(trial.progress != 0) if id == "bro" else trial.progress
	panel.add_child(bar)
	if id == "bro":
		var axes := []
		for k in 2:
			var title := B.t("North–south") if k == 0 else B.t("East–west")
			var done: bool = (trial.progress & (1 << k)) != 0
			axes.append(("[color=#a9e49b]✓ " if done else "[color=#ffbf76]○ ") + title + "[/color]")
		panel.add_child(_p("      ".join(axes)))
	panel.add_child(_p(Trial.guidance(s, id)))
	if id == "aluminium":
		panel.add_child(_p(B.t("Bauxite in sample rack · %d") % s.fieldwork.ore))
	if id == "bro":
		var send := _cta(B.t("Send test plates"), func(): main.act("send_test_plates", [e.id]), Trial.goal(id), true)
		send.name = "SendTestPlates"
		panel.add_child(send)
		panel.add_child(_p("[color=#abbac9]" + B.t("One outgoing belt per lane. Make belts from plate (Q). Extra test plates come from your backpack.") + "[/color]"))
	elif not e.get("trial_new", false):
		panel.add_child(_button(B.t("Detach and keep progress"), func(): main.act("detach_drill", [e.id]), B.t("The original drill stays connected.")))
		panel.add_child(_p("[color=#abbac9]" + B.t("The original drill stays connected.") + "[/color]"))
	if e.get("trial_new", false):
		panel.add_child(_p("[color=#abbac9]" + B.t("Dismantle to move the prototype. Place it again for free via F.") + "[/color]"))

func _context_floor(sel) -> void:
	var s = main.s
	if main.tool.has("prototype"):
		var project: String = main.tool.prototype
		if s.trials.has(project):
			var panel := _block()
			panel.add_child(_h(_trial_line(s, project)))
			panel.add_child(_p(Trial.guidance(s, project)))
			panel.add_child(_grey(B.t("Click to place · Esc to cancel")))
		return
	if flow_id >= 0 and sel != null and sel.id == flow_id:
		_flow_panel(sel)
		return
	if sel != null and sel.has("prototype") and main.tool.kind == "select":
		_trial_panel(sel)
		if sel.get("vt") == "raffinaderi":
			_selected_block(sel)
		return
	if sel != null and main.insyn.has(sel.id) and main.tool.kind == "select" and main.teach == null:
		_inside_panel(sel)
		return
	if s.in_car and s.has_truck() and Field.active(s) and main.teach == null:
		field_vehicle = FieldPanel.new()
		context_box.add_child(field_vehicle)
		field_vehicle.setup(self)
	_route_block()
	_context_carrier()
	if sel != null and sel.kind == "instance" and main.tool.kind == "select" and main.teach == null:
		_selected_block(sel)
		return
	# i lastbilen visar panelen flaket och lagret intill
	if s.in_car and s.has_truck() and main.teach == null:
		_truck_block()
		return
	if main.tool.get("vt") == "raffinaderi":
		var part: Dictionary = B.FLUID_PARTS.raffinaderi
		context_box.add_child(_h(B.t(part.name)))
		context_box.add_child(_station_cost(part))
		context_box.add_child(_p(fluid_recipe_text(part)))
		context_box.add_child(_p(fluid_about("raffinaderi")))
		return
	if tool_opens_menu(main.tool):
		_fluid_menu()
		return
	if sel != null and sel.kind in ["vatska", "sorter", "splitter"] and main.tool.kind == "select" and main.teach == null:
		_selected_block(sel)
		return
	# Från en kartmarkering kan spelaren öppna lagret utan ett nytt klick i världen.
	if sel != null and sel.kind == "sink" and sel.get("role", "") == "depot" and main.teach == null:
		_lager_block(sel)
		return
	_context_robot()
	if main.selected_robot >= 0 or main.teach != null:
		return
	_templates_block()
	if s.library.size() > 0 and (not streamlined() or main.tool.kind == "copy"):
		var head := HBoxContainer.new()
		var hl := _h(B.t("Library (%d)") % s.library.size())
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		head.add_child(_cta(B.t("Open (B)"), func(): show_library(true), B.t("All containers, halls and templates in a window of their own"), true))
		context_box.add_child(head)
		# korten ligger i fönstret. Här visas bara den container man håller i handen.
		for m in s.library:
			if main.tool.kind == "copy" and main.tool.get("module_id", "") == m.id:
				context_box.add_child(_library_card(m))
				if main.is_remote() or main.tool.get("site", false):
					context_box.add_child(_p(B.t("[color=#8fd8ff]Click where it should stand. It becomes a build site that an idle apprentice builds from the storages.[/color]")))
	if main.tool.kind == "vatska" and not tool_opens_menu(main.tool):
		context_box.add_child(_p("[color=#aaaaaa]" + fluid_about(main.tool.vt) + "[/color]"))
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null:
		_selected_block(sel)

# ---------- texter som uppdateras löpande ----------

var issue_btn: Button
var trouble_btn: Button
var alert_btn: Button
var _trouble_t := 0.0
var _last_summary := []
var _last_summary_pos := Vector2.INF
var _nearest_stop := ""
const ALERT_NAMES := {"symbol": "Signs in the world: symbol", "text": "Signs in the world: text", "av": "Signs in the world: off"}

## Bevakningen visar vad som står still och var det närmaste felet ligger.
func _update_trouble(dt: float) -> void:
	_trouble_t -= dt
	if _trouble_t > 0.0 or trouble_btn == null:
		return
	_trouble_t = 0.5
	var s = main.s
	var list: Array = s.troubles() if s.phase == "floor" and main.view == "floor" else []
	if _compact_stop != null:
		_compact_stop.visible = not list.is_empty()
		_compact_stop.text = B.t("Stops (%d)") % list.size()
	issue_btn.visible = not list.is_empty()
	issue_btn.text = B.t("Show stop") if main.issue_focus.is_empty() else B.t("Next stop")
	trouble_btn.visible = not list.is_empty()
	trouble_btn.get_parent().visible = trouble_btn.visible
	if list.is_empty():
		return
	var an: String = B.t(ALERT_NAMES[main.world_view.alert_mode])
	if alert_btn.text != an:
		alert_btn.text = an
	if not is_same(list, _last_summary) or _last_summary_pos != s.player:
		_last_summary_pos = s.player
		_nearest_stop = Game.trouble_where(list, s.player)
	var t: String = B.t("Stops (%d)") % list.size() + "   (M)" + ("\n" + _nearest_stop if _nearest_stop != "" else "")
	if not is_same(list, _last_summary):
		_last_summary = list
		trouble_btn.tooltip_text = Game.trouble_summary(list) + "\n" + B.t("Show on the map (M): what has stopped is marked in red and orange")
		monitor_stops.text = B.t("Stops (%d)") % list.size()
		monitor_stops.tooltip_text = trouble_btn.tooltip_text
	if trouble_btn.text != t:
		trouble_btn.text = t

func update(dt: float) -> void:
	if flow_id >= 0 and (main.view != "floor" or main.tool.kind != "select" or main.selected_id != flow_id or routing._unit == null or not is_same(main.s.world.at(routing._unit.x, routing._unit.y), routing._unit)):
		end_flow()
	if streamlined() != _short_layout:
		_refresh_layout()
	elif _tool_unlock_count != main.s.unlocks.size() or _tool_kit != main.s.power_kit or _tool_free_copy != (main.s.free_copies > 0) or _tool_library_count != main.s.library.size():
		# Forskning och order kan bli klara utan att spelaren byter verktyg.
		refresh_tools()
	routing.refresh(flow_id)
	_make_bb_icons()
	_update_hint()
	storage_peek.refresh(dt)
	_update_tool_costs(dt)
	main._pf("h:toolcost")
	var now0 := Time.get_ticks_msec()
	if not _first_notes.is_empty():
		_show_first_note(now0)
	for m in messages: # den sista sekunden tonar meddelandet bort
		var nd = m.get("node")
		if nd != null and is_instance_valid(nd):
			nd.modulate.a = clampf((m.until - now0) / 1200.0, 0.0, 1.0)
	_fit_context()
	main._pf("h:fit")
	_update_research_btn(dt)
	main._pf("h:resbtn")
	_update_trouble(dt)
	notice.refresh(dt)
	flow_overlay.refresh(dt)
	main._pf("h:trouble")
	_update_watch()
	map_panel.update_guide()
	main._pf("h:watch")
	_update_minimap(dt)
	main._pf("h:minimap")
	if robots_visible():
		rob_panel.refresh(dt)
	if library_visible():
		_update_library()
	if bag_panel.visible:
		_update_bag()
	if research_panel.visible:
		_update_research()
	if book_panel.visible:
		_update_book()
	if net_panel.visible:
		_update_net()
	if map_panel.visible:
		map_t -= dt
		if map_t <= 0.0:
			map_t = 0.5
			_update_map()
	t_acc += dt
	if t_acc < 0.15:
		return
	if window_visible():
		_update_window_speed()
		page_tabs[expedition_panel].visible = main.s.expedition_open()
		page_tabs[industry_panel].visible = Industry.book_available(main.s)
		if expedition_panel.visible:
			expedition_panel.refresh()
		if industry_panel.visible:
			industry_panel.refresh()
		if production_panel.visible:
			production_panel.refresh()
		if power_panel.visible:
			power_panel.refresh()
		_refresh_recipe_plan()
		page_tabs[distribution_panel].visible = main.s.has_unlock("barare")
		page_tabs[power_panel].visible = main.s.power_required() and not main.s.lunar
		page_tabs[rob_panel].visible = main.s.has_unlock("robot") or robots_visible()
	t_acc = 0.0
	if confirm.visible and _offer and _offer.visible:
		_refresh_offer()
	_update_texts()
	main._pf("h:texts")
	if log_visible():
		_update_log()
	refresh_context()
	main._pf("h:context")
	var now := Time.get_ticks_msec()
	if page_notice.visible and not messages.any(func(m): return m.error and m.until > now):
		page_notice.hide()
	var n := messages.size()
	messages = messages.filter(func(m): return m.until > now)
	if messages.size() != n:
		_render_messages()

func _render_messages() -> void:
	for c in msg_box.get_children():
		msg_box.remove_child(c)
		c.queue_free()
	# Lägg texten mellan kolumnerna. Långa uppdrag finns i sin helhet i loggen.
	var width := minf(660, maxf(160, get_viewport().get_visible_rect().size.x - 840))
	msg_box.offset_left = -width * 0.5 - 36
	msg_box.offset_right = width * 0.5 - 36
	for m in messages.slice(-1):
		if m.has("note"):
			var note := WorkshopNote.new()
			msg_box.add_child(note)
			note.setup(self, m.note, width)
			m.node = note
			return
		var p := _panel(Color("632e32f7") if m.error else INK)
		var l := _rich(0)
		var body: String = m.text
		if not m.error and body.length() > 148 and not body.contains("["):
			var cut := body.find(". ")
			body = body.left(cut + 1) if cut > 24 and cut < 148 else body.left(134).rsplit(" ", true, 1)[0] + "…"
			body += "   [color=#91cde9]" + B.t("Log") + " (J)[/color]"
		l.text = ("[color=#ffdfce]%s[/color]" if m.error else "%s") % body
		l.add_theme_font_size_override("normal_font_size", 15)
		p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		msg_box.add_child(p)
		m.node = p

# ---------- loggen: meddelandena som har tonat bort ----------

var msg_log := [] # {"text", "error", "ms"}: bara den här sessionen, sparas inte
var log_panel: PanelContainer
var log_text: RichTextLabel
var _log_shown := ""

var log_errors_only := false
var log_all: Button
var log_errors: Button
var log_scroll: ScrollContainer

func _build_log() -> void:
	log_panel = PanelContainer.new()
	var vb := _column(12)
	var filters := HBoxContainer.new()
	log_all = _button("", func(): _filter_log(false))
	log_errors = _button("", func(): _filter_log(true))
	for btn in [log_all, log_errors]:
		btn.toggle_mode = true
		filters.add_child(btn)
	vb.add_child(filters)
	log_scroll = _scroll(560, 260)
	log_text = _rich(520)
	log_text.add_theme_constant_override("table_h_separation", 20)
	log_text.add_theme_constant_override("table_v_separation", 10)
	log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := _surface(Color("0e1e2e"), 14, 12)
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bg.add_child(log_text)
	log_scroll.add_child(bg)
	vb.add_child(log_scroll)
	log_panel.add_child(vb)

func _filter_log(errors: bool) -> void:
	log_errors_only = errors
	log_scroll.scroll_vertical = 0
	_update_log()

func show_log(v: bool) -> void:
	_set_window(log_panel, v)
	if v:
		_filter_log(false)

func log_visible() -> bool:
	return log_panel != null and log_panel.visible

static func log_text_of(entries: Array, now_ms: int) -> String:
	if entries.is_empty():
		return B.t("[color=#aaaaaa]No messages yet.[/color]")
	var rows := []
	for i in range(entries.size() - 1, -1, -1):
		var m: Dictionary = entries[i]
		rows.append("[cell][color=#9bb9cd]%s[/color][/cell][cell]%s[/cell]" % [age_text(now_ms - int(m.ms)), ("[color=#ffb08a]%s[/color]" % m.text) if m.error else str(m.text)])
	return "[table=2]" + "".join(rows) + "[/table]"

func _update_log() -> void:
	var errors := msg_log.filter(func(m): return m.error)
	log_all.text = "%s (%d)" % [B.t("All"), msg_log.size()]
	log_errors.text = "%s (%d)" % [B.t("Warnings"), errors.size()]
	log_all.set_pressed_no_signal(not log_errors_only)
	log_errors.set_pressed_no_signal(log_errors_only)
	var t := log_text_of(errors if log_errors_only else msg_log, Time.get_ticks_msec())
	if log_errors_only and errors.is_empty():
		t = B.t("No warnings this session.")
	if t != _log_shown:
		_log_shown = t
		log_text.text = t

func _update_texts() -> void:
	var s = main.s
	# ryggsäcken
	var parts := []
	for it in B.ITEMS:
		var n: int = int(s.store.get(it, 0))
		if n > 0 or (s.phase != "floor" and it in ["metall", "koppar", "plat"]):
			parts.append("%s %s [b]%d[/b]%s" % [dot(it), B.item_name(it), n, " [color=#ffb866]full[/color]" if n >= B.BAG_CAP else ""])
	var max_rows := clampi(int((root.size.y - 590) / 22), 3, 7)
	if parts.size() > max_rows:
		var more := parts.size() - max_rows
		parts.resize(max_rows)
		parts.append("[color=#a5bfd4]" + B.t("+ %d more in the backpack (Q)") % more + "[/color]")
	for k in s.HAND_RECIPES:
		var q: int = int(s.craft.get(k, 0))
		if q > 0:
			parts.append(B.t("[color=#aaaaaa]By hand: %d %s left[/color]") % [q * int(B.RECIPES[k].count), B.item_name(k).to_lower()])
	var pw: Dictionary = s.power_summary()
	var stock_lines := parts
	parts = []
	if pw.nodes > 0:
		parts.append(B.t("[color=#ffe14a]Power:[/color] [b]%d[/b] of %d kW in use") % [pw.demand - pw.short_kw, pw.supply]
			+ ("\n[color=#ff9a6a]" + B.t("Power shortfall in %d grids · %d kW") % [pw.short_grids, ceili(pw.short_kw)] + "[/color]" if pw.short_grids > 0 else ""))
	if s.garage_net >= 0:
		parts.append("[color=#a5bfd4]" + (B.t("Includes %d kW from the garage") % B.GARAGE_KW) + "[/color]")
	if pw.panels > 0:
		parts.append(Game.Energy.solar_status(s.tick_n, pw.panels))
	if pw.dark > 0:
		parts.append(B.t("[color=#ff947c][b]%d off grid[/b] · %d kW[/color]") % [pw.dark, pw.dark_kw])
	power_link.visible = s.power_required() and not s.lunar and main.view == "floor"
	power_stats.visible = power_link.visible
	if power_link.visible:
		if parts.is_empty():
			parts.append(B.t("Power grids"))
		power_label.text = "\n".join(parts)
	else:
		stock_lines.append_array(parts)
	pack_label.text = "\n".join(stock_lines)
	pack_label.visible = not stock_lines.is_empty()
	var pack_width := 212 if main.view == "bench" else 274
	if pack_label.custom_minimum_size.x != pack_width:
		pack_label.custom_minimum_size.x = pack_width
		pack_label.get_parent().get_parent().reset_size()
		inspector.custom_minimum_size.x = mini(260, pack_width)
		inspector_panel.reset_size()
	# beställningen. Är något valt behövs platsen under till dess ruta: då visas bara det korta.
	var tight: bool = main.selected_robot >= 0 or main.selected_carrier >= 0 or main.tool.kind == "vatska" or main.view == "bench"
	var o = s.current_order()
	if not _order_init:
		_order_init = true
		order_open = not main.advisor_on and o != null and int(o.id) == 1
	var full: bool = order_open and not tight
	if order_btn != null:
		order_btn.visible = not tight and o != null
		industry_btn.visible = not s.first_landing.is_empty()
		dock_button.visible = not tight and main.view == "floor" and s.phase == "floor" and not s.lunar
		dock_button.text = B.t("Dock · Demand")
		var ob := B.t("Hide the mission text ▴") if order_open else B.t("Show the mission text ▾")
		if order_btn.text != ob:
			order_btn.text = ob
	if o == null:
		_moon_step(s, tight, full)
	else:
		var prog := ""
		var order_name := B.t(o.text)
		if o.kind == "expedition":
			order_name += "    [color=#95b8ce]" + B.t("Cargo (O)") + "[/color]"
			var missing: String = s.waiting_for()
			prog = B.t("Loading lander")
			if missing != "":
				prog = "[color=#ffb64f]" + B.t("Waiting for %s") % B.item_name(missing).to_lower() + "[/color]"
			if missing.is_empty() and s.limiting_cargo().is_empty():
				prog = "[color=#57e3c2]" + B.t("All cargo received") + "[/color]"
			prog += "   ·   " + ExpeditionPanel.time_left(s)
			prog += "\n" + _bar(float(s.loading_ticks()) / B.LOAD_TICKS)
			prog += "\n" + _dock_receipts(s, false)
		elif o.kind == "count":
			prog = "%d / %d" % [s.order_count, o.amount]
			prog += "\n" + _bar(float(s.order_count) / o.amount)
		else:
			prog = _rate_text(o, s.flow_hold, full)
			if s.phase != "floor":
				prog += B.t("\n[color=#aaaaaa]Counted when the floor is open.[/color]")
		var un := []
		for u in o.unlocks:
			un.append(B.t("recipe ") + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.t(B.UNLOCK_NAMES.get(u, u)))
		order_label.text = B.t("[color=#aaaaaa]ORDER %d OF %d · NORRSKEN RYMDTEKNIK[/color]\n%s [b]%s[/b]\n%s%s%s") % [
			o.id, B.ORDERS.size(), dot(o.item), order_name, prog, "\n[color=#bbbbbb]%s[/color]" % order_guide(s, o, probe_plan) if full else "",
			(B.t("\n[color=#aaaaaa]Unlocks: %s[/color]") % ", ".join(un)) if un.size() > 0 and full else ""]
	# Bergslagets beställning (kolgrenen)
	var details := ""
	var so = s.current_side_order()
	var io = s.current_ice_order()
	var plan_link: bool = so != null and so.item == "aluminium" and s.research_open()
	side_orders.mouse_filter = Control.MOUSE_FILTER_PASS if plan_link else Control.MOUSE_FILTER_IGNORE
	var both: bool = (so != null and io != null) or tight # två sidokunder samtidigt: då får de korta texter
	if so != null:
		var sp := ""
		if so.kind == "count":
			sp = _count_progress(s.side_count, so.amount)
			if s.phase == "floor" and full:
				sp += B.t("\n[color=#aaaaaa]Counted at the loading dock.[/color]")
		else:
			sp = _rate_text(so, s.side_hold, full)
			if s.phase != "floor":
				sp += B.t("\n[color=#aaaaaa]Counted when the floor is open.[/color]")
		var sun := []
		for u in so.unlocks:
			sun.append(B.t("blueprint ") + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.t(B.UNLOCK_NAMES.get(u, u)))
		var caption := B.t(so.text)
		if plan_link:
			caption = "[url=aluminium]" + caption + "  [color=#a9d492]" + (B.t("Plan") if s.has_unlock("aluminium") else B.t("Research")) + " →[/color][/url]"
		details += B.t("\n\n[color=#aaaaaa]BERGSLAGET %d OF %d[/color]\n%s [b]%s[/b]\n%s") % [so.id, B.SIDE_ORDERS.size(), dot(so.item), caption, sp]
		# rutan får inte växa över biblioteket: med tre kunder får sidokunderna korta texter
		if full and not both:
			details += "\n[color=#bbbbbb]%s[/color]" % B.t(so.flavor)
		if not sun.is_empty() and full:
			details += B.t("\n[color=#aaaaaa]Gives: %s[/color]") % ", ".join(sun)
	elif s.has_unlock("kol") and s.first_landing.is_empty():
		details += B.t("\n\n[color=#aaaaaa]BERGSLAGET · all orders done[/color]")
	# Frostvikens beställning (isen långt norrut)
	if io != null:
		var ip := _count_progress(s.ice_count, io.amount) if io.kind == "count" else _rate_text(io, s.ice_hold, full)
		if FrostPlan.reserved(s, io.item) > 0:
			ip += "\n[color=#ffbf70]" + FrostPlan.priority(s, io.item) + "[/color]"
		elif full and io.kind == "count":
			ip += B.t("\n[color=#aaaaaa]Counted at the loading dock.[/color]")
		details += B.t("\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL %d OF %d[/color]\n%s [b]%s[/b]\n%s") % [io.id, B.ICE_ORDERS.size(), dot(io.item), B.t(io.text), ip]
		if full:
			details += "\n[color=#bbbbbb]%s[/color]" % B.t(io.short if both else io.flavor)
	elif s.has_unlock("frostviken") and s.first_landing.is_empty():
		details += B.t("\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL · all orders done[/color]")
	if o != null:
		_order_step(s, o, tight)
	_update_drill_button()
	assembly_plan.update_strip(s, tight)
	stock_watch.refresh()
	advisor.refresh()
	order_label.text = order_label.text.replace("#aaaaaa", "#95b8ce").replace("#bbbbbb", "#b8cbd9")
	side_orders.visible = not details.is_empty()
	side_orders.text = details.strip_edges().replace("\n\n[color=#aaaaaa]", "\n[color=#aaaaaa]").replace("#aaaaaa", "#95b8ce").replace("#bbbbbb", "#b8cbd9")
	# granskaren: det musen pekar på
	inspector.text = _inspect()
	inspector_panel.visible = flow_id < 0 and inspector.text != "" and main.build_hint == ""

var _bars := {}

func _count_progress(count: int, amount: int) -> String:
	return "%s   %d / %d" % [_bar(float(count) / amount, 244), count, amount]

func _bar(f: float, width := 336) -> String:
	var n := roundi(clampf(f, 0.0, 1.0) * 100)
	if not _bars.has(n):
		var bar := Image.create(336, 6, false, Image.FORMAT_RGBA8)
		bar.fill(Color("33495c"))
		if n > 0:
			bar.fill_rect(Rect2i(0, 0, roundi(3.36 * n), 6), MINT)
		var tex := ImageTexture.create_from_image(bar)
		tex.take_over_path("res://_ikon/progress_%d.png" % n)
		_bars[n] = tex
	return "[img=%dx6]%s[/img]" % [width, _bars[n].resource_path]

## Byggplatsen under musen: vad den är, vad den kostar, vad som fattas i lagren och vem som bygger.
func _inspect_site(q: Dictionary) -> String:
	var s = main.s
	var cost: Dictionary = s._site_cost(q)
	var miss: Dictionary = s.site_missing(q)
	var lines := [B.t("[b]Build site: %s[/b]") % _part_name(q.t), B.t("Costs: %s") % (Game.cost_text(cost) if not cost.is_empty() else B.t("nothing"))]
	if q.get("starter", false):
		lines.append(B.t("Reserved from the starter kit."))
	elif miss.is_empty():
		lines.append(B.t("[color=#8fe0a0]Everything is in the storages.[/color]"))
	else:
		lines.append(B.t("[color=#ff9a7a][b]Missing in the storages: %s[/b][/color]") % Game.cost_text(miss))
	var free: int = s.robots.filter(func(r): return r.chore == "").size()
	var owner = s.robot_by_id(int(q.by)) if int(q.by) != 0 else null
	if owner != null:
		lines.append(B.t("Apprentice %d is on its way to build it.") % int(owner.id))
	elif s.depots().is_empty():
		lines.append(B.t("[color=#ffd27a]There is no storage. Apprentices only fetch from storages, not from the backpack.[/color]"))
	elif free == 0:
		lines.append(B.t("[color=#ffd27a]No apprentice is idle. Only apprentices without a chore build.[/color]"))
	elif not miss.is_empty():
		lines.append(B.t("The apprentice waits until the storages have everything."))
	else:
		lines.append(B.t("An idle apprentice fetches the material from the nearest storage and builds."))
	lines.append(B.t("[color=#aaaaaa]Click: build it yourself from the backpack · right-click: remove[/color]"))
	return "\n".join(lines)

# Kajen tar emot alla tre varorna oberoende av lastningsklockan.
func _dock_receipts(s, detailed: bool) -> String:
	var lines := [B.t("Received at the dock") + "  ·  O" if detailed else B.t("Received")]
	for it in B.EXPEDITION:
		var total: int = s.received(it)
		var goal: int = s.payload_goal(it)
		var count := "%d/%d" % [total, goal]
		if total == goal:
			count = "[color=#57e3c2]" + count + "[/color]"
		elif s.reserve_ticks(it) <= 0:
			count = "[color=#ffb64f]" + count + "[/color]"
		if detailed:
			var status := B.t("%d needed") % (goal - total) if total < goal else B.t("%d queued") % (total - s.aboard(it))
			lines.append("%s [font_size=14]%s %s · %s[/font_size]" % [dot(it), B.item_name(it), count, status])
		else:
			lines.append(dot(it) + " " + count)
	if detailed:
		lines.append(B.t("Orders only. Other goods stay on the belt."))
	return ("\n" if detailed else "   ").join(lines)

func _inspect_belt(e: Dictionary) -> String:
	var info: String = B.t("[b]Belt bridge[/b]\nTwo belts cross without mixing.") if e.kind == "bridge" else B.t("[b]Belt[/b]  ·  %d items/min") % (B.TICKS_PER_MIN / Grid.belt_step)
	var lane := Grid.pickup_lane(e)
	var cell := Vector2i(e.x, e.y)
	if main.drag != null and main.drag.kind == "pickup" and main.drag.last == cell:
		lane = main.drag.get("lane", lane)
	var item := Grid.belt_item(e, lane)
	if item != "":
		var cargo := B.t("\nCarries: %s %s")
		if e.kind == "bridge":
			cargo = B.t("\nUpper belt  ·  %s %s") if lane == 1 else B.t("\nLower belt  ·  %s %s")
		info += cargo % [dot(item), B.item_name(item)]
		if main.view == "floor":
			var dir: int = e.rot if e.kind == "belt" else e.lanes[lane].dir
			var dest = main.s.world.at(e.x + Grid.DX[dir], e.y + Grid.DY[dir])
			if dest != null and main.s.dock_blocks(dest, item):
				var why := B.t("The dock has enough this minute. This item will move when needed.") if main.s.dock_wants(item) else B.t("No order. Pick up the item or wait for a new order.")
				var project := Industry.active(main.s)
				if not project.is_empty() and not main.s.dock_wants(item):
					for i in range(project.step + 1, project.phases.size()):
						if project.phases[i].items.has(item):
							why = B.t("Ready for stage %d. This item will move automatically.") % (i + 1)
							break
				info += "\n[color=#ffc374]" + why + "[/color]"
	if main.teach != null:
		return info
	var why: String = main.s.belt_pickup_error(main.view, cell)
	if why != "":
		return info + "\n[color=#b8cbd9]" + why + "[/color]"
	if main.tool.kind != "select":
		return info + "\n" + B.t("Press 1 to pick up items.")
	var tip := B.t("Click to pick up. Hold for more.") if item != "" else B.t("Hold left to catch the next item.")
	return info + "\n[color=#57e3c2]" + tip + "[/color]"

func _gather_hint(cell: Vector2i, item: String) -> String:
	var s = main.s
	if s.in_car:
		return B.t("Get out of the vehicle to chop wood (G).") if item == "ved" else B.t("Get out of the car to mine (G).")
	if not s.in_reach(cell.x, cell.y):
		return B.t("Too far away – go closer.")
	if s.bag_room(item) < 1:
		return s.bag_full_text(item)
	if item == "ved":
		var left := int(B.CHOP_HITS[s.tree_at(cell.x, cell.y)]) - int(s.chop_hits.get(cell, 0))
		return B.t("Hold the left mouse button to chop (%d strokes left)") % left
	return B.t("Hold the left mouse button to mine")

func _inspect() -> String:
	var s = main.s
	var h = main.hover
	if h == null:
		return ""
	var g = s.grid_of(main.view)
	var e = g.at(h.x, h.y)
	if e == null:
		if main.view == "floor" and s.site_at(h.x, h.y) != null:
			return _inspect_site(s.site_at(h.x, h.y))
		if main.view == "floor":
			var it = s.ore_at(h.x, h.y)
			if it != null:
				var deposit := B.t("%s [b]%s[/b] · %d left in the tile") % [dot(it), B.item_name(it), s.ore_left(h.x, h.y)]
				return deposit + "\n" + _gather_hint(h, it)
			elif s.ore.has(Vector2i(h.x, h.y)):
				return B.t("[color=#aaaaaa]The ore has run out here.[/color]")
			var tree: String = s.tree_at(h.x, h.y)
			if tree != "":
				var timber := B.t("%s [b]%s[/b] · gives %d wood") % [dot("ved"), B.t("Big tree") if tree == "big" else B.t("Tree"), int(B.WOOD_YIELD[tree])]
				return timber + "\n" + _gather_hint(h, "ved")
			if s.felled.has(Vector2i(h.x, h.y)):
				var mins: int = ceili(maxf(0.0, float(B.REGROW_TICKS - (s.tick_n - int(s.felled[Vector2i(h.x, h.y)]))) / B.TICKS_PER_MIN))
				return B.t("[color=#aaaaaa]A stump. The tree grows back in about %d min.[/color]") % mins
		elif s.phase == "floor" and s.port_at_cell(h.x, h.y) != null:
			return B.t("Edge: a port can sit here (In port / Out port).")
		return ""
	match e.kind:
		"belt", "bridge":
			return _inspect_belt(e)
		"splitter":
			return "" if main.selected_id == e.id and main.tool.kind == "select" else B.t("[b]Splitter[/b]\nDistributes straight ahead, left and right in turn.") + _junction_stop(e)
		"sorter":
			return "" if main.selected_id == e.id and main.tool.kind == "select" else B.t("[b]Sorter[/b]\n%s %s goes left, everything else straight ahead.") % [dot(e.filter), B.item_name(e.filter)] + _junction_stop(e)
		"drill":
			var left: int = s.drill_ore_left(e)
			if e.get("empty", false) or left <= 0:
				return B.t("[b]Drill[/b] on %s %s\n[color=#ffb060]The field under the drill is empty. Demolish it and place it on new ore.[/color]") % [dot(e.item), B.item_name(e.item)]
			var drate: float = B.TICKS_PER_MIN / float(Grid.drill_period(e)) * maxf(e.get("pw", 1.0), 0.01)
			return B.t("[b]Drill[/b] on %s %s\n%d/min · %d%% working\n%d ore left under the drill (lasts about %d min)%s") % [
				dot(e.item), B.item_name(e.item), drate, int(e.util * 100), left, int(left / drate), _power_text(e)]
		"machine":
			var st: String = {"work": B.t("working"), "starve": B.t("waiting"), "block": B.t("the output is full"), "idle": B.t("no recipe")}.get(e.status, e.status)
			var r = B.RECIPES.get(e.recipe) if e.recipe != null else null
			var rtxt := ""
			if r != null:
				if e.status == "starve":
					var missing := missing_of(r.inputs, e.inbuf)
					if not missing.is_empty():
						st = B.t("Needs %s") % B.cost_label(missing)
				var ins := []
				for it in r.inputs:
					ins.append("%d %s" % [r.inputs[it], B.item_name(it).to_lower()])
				rtxt = B.t("\n%s → %d %s in %d s (%.0f/min)") % [", ".join(ins), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]
			var out_txt := ""
			if int(e.out) > 0 and s.phase == "bench" and main.view == "bench":
				out_txt = B.t("\n[color=#ffd75a]%d finished ones are left in the machine. Click with Select to take them, or lay a belt at the green arrow.[/color]") % int(e.out)
			return B.t("[b]%s[/b] · %s%s\n%d%% working%s%s") % [B.t(B.MACHINES[e.mtype].name), st, rtxt, int(e.util * 100), _verbs_text(e.mtype), out_txt]
		"source":
			if e.role == "hatch":
				if not s.item_catalog().has(e.item):
					return B.t("Explore or research to identify this hatch.")
				return B.t("[b]Hatch[/b] %s %s\n%d of %d · click to refill from the backpack") % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			if e.role == "feeder":
				return B.t("[b]Feeder[/b] %s %s · %d of %d\nPuts crystal on the belt in front of it. Click to refill from the backpack, or let an apprentice carry here what it mines.") % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			return B.t("[b]In port[/b] %s %s (test run: unlimited)") % [dot(e.item), B.item_name(e.item)]
		"sink":
			if e.role == "depot":
				if storage_peek.depot != null:
					return ""
				if e.has("hub"):
					return "[b]" + Grid.hub_title(e) + "[/b]" + B.t("  ·  %d of %d slots") % [Grid.inv_slots(e), B.HUB_SLOTS] + "\n" + B.t("Point a belt at any side to open a blue input.") + "\n" + B.t("Click to set the item and speed for each belt.")
				var front: String = [B.t("north"), B.t("east"), B.t("south"), B.t("west")][int(e.rot) % 4]
				return B.t("[b]Storage[/b] · %d of %d slots") % [Grid.inv_slots(e), B.LAGER_SLOTS] + "\n" + B.t("Point a belt at any side to open a blue input.") + "\n" + B.t("To unload, run a belt out of the front (%s).") % front
			if main.view == "floor":
				var o = s.current_order()
				if s.expedition_open():
					if not s.loaded():
						return _dock_receipts(s, true)
					if not s.first_landing.is_empty():
						return "[b]" + B.t("Order book") + "  ·  F4[/b]\n" + B.t("Orders only. Other goods stay on the belt.")
					return B.t("[b]Expedition dock[/b]  ·  O") + "\n" + B.t("Orders only. Other goods stay on the belt.")
				return "[b]" + B.t("Loading dock · Norrsken Rymdteknik") + "[/b]\n" + B.t("Orders only. Other goods stay on the belt.") + "\n" + B.t("Click to see current demand.") + (B.t("\n%s: %.0f/min") % [B.item_name(o.item), s.flow_rate(o.item)] if o != null else "")
			return B.t("[b]Stores[/b] → the backpack") if e.role == "store" else B.t("[b]Out port[/b] (test run)")
		"workbench":
			if s.research_open():
				var t := "[b]%s  ·  F[/b]\n" % B.t("Invention workshop")
				t += (B.t("Garage connection · %d kW") % B.GARAGE_KW) + "\n"
				if s.garage_net < 0:
					t += (B.t("Place a pole within %d tiles to connect.") % B.POWER_WIRE) + "\n"
				var project = B.research_def(s.research_active)
				if project != null:
					t += B.t(project.name) + "\n" + _paid_text(project) + "\n"
					var gaps: Dictionary = s.workshop_gaps()
					if not gaps.is_empty():
						t += B.missing_text(gaps) + "\n"
				return t + B.t("Click for research. Bring parts here or connect a belt. E opens the drawing board.")
			return B.t("[b]The workbench[/b]\nPress E when you stand at it.")
		"instance":
			var m = s.get_module(e.module_id)
			var v = s.get_version(e.module_id, e.version)
			if main.view == "floor" and main.insyn.has(e.id) and main.selected_id == e.id:
				return ""
			var lines := ["[b]%s[/b] v%d" % [B.tname(m.name), e.version]]
			if e.flow.status == "starve" and e.flow.reason in B.ITEMS:
				lines.append("[color=#ffc478]%s[/color]" % (B.t("Waiting for %s") % B.item_name(e.flow.reason).to_lower()))
			for o in v.card.outputs:
				lines.append(B.t("out %s %s %.1f/min") % [dot(o.item), B.item_name(o.item), o.rate])
			for i in v.card.inputs:
				lines.append(B.t("in %s %s %.1f/min (buffer %.0f)") % [dot(i.item), B.item_name(i.item), i.rate, e.flow.inbuf.get(i.port, 0.0)])
			lines.append(B.t("%d%% working · I = look inside") % int(e.flow.util * 100))
			if e.pending != null or e.stale:
				var info: Dictionary = s.upgrade_status(e)
				lines.append("[color=#ffb454]→ v%d  ·  %s[/color]" % [info.target, UpgradePanel.status_name(info.state)])
				if not info.missing.is_empty():
					lines.append(B.missing_text(info.missing))
			return "\n".join(lines) + _power_text(e)
		"vatska":
			return "" if main.selected_id == e.id and main.tool.kind == "select" else _fluid_text(e)
		"odling":
			return B.t("[b]Planter bed[/b]") + "\n" + _bed_text(e)
		"rela":
			var on: bool = s.relay_online(e)
			var st: Dictionary = s.relay_stats(e)
			return B.t("[b]Field relay[/b] · %s\nRemote control within %d tiles. Within radius: %d storage(s), %d idle apprentice(s).%s") % [
				B.t("[color=#4ce8ff]online[/color]") if on else B.t("[color=#ff7a6a]no power[/color]"),
				int(B.RELAY_RADIUS), st.depots, st.idle, _power_text(e)]
		"power":
			var d: Dictionary = B.POWER[e.ptype]
			var net = s.power_nets[e.net] if e.get("net", -1) >= 0 and e.net < s.power_nets.size() else null
			var nt := ""
			if net != null:
				nt = B.t("\nThe grid: %d kW available, %d kW needed · %d consumers") % [net.supply, net.demand, net.cons.size()]
				if e.net == s.garage_net:
					nt += "\n" + B.t("Includes %d kW from the garage") % B.GARAGE_KW
				if net.supply < net.demand:
					nt += "\n[color=#ffb060]" + (B.t("This grid needs %d more kW.") % ceili(net.demand - net.supply)) + "[/color]"
				if net.supply <= 0.0:
					nt += B.t("\n[color=#ffb060]The grid has no power plant running.[/color]")
			if e.get("starter", false):
				nt = "\n" + B.t("Starter equipment · dismantle to move") + nt
			if e.get("legacy_power", false):
				return "[b]%s[/b] · %d kW\n%s%s" % [B.t(d.name), d.kw, B.t("Original output until moved."), nt]
			match e.ptype:
				"pole":
					return B.t("[b]Power pole[/b]\nSupplies drills and containers within %d tiles. Connects to poles and power plants within %d tiles.%s") % [B.POWER_REACH, B.POWER_WIRE, nt]
				"vind":
					return "[b]%s[/b]\n%s%s" % [B.t(d.name), s.wind.wind_info(s, Vector2i(e.x, e.y), e.id), nt]
				"sol":
					return "[b]%s[/b]\n%s%s" % [B.t(d.name), Game.Energy.solar_status(s.tick_n), nt]
				"batteribank":
					var empty := int(e.get("out", {}).get("batteri", 0))
					var charge := ceili(100.0 * float(e.burn) / float(d.fuel_ticks))
					var hint := B.t("Click to collect empty batteries or add a return belt.") if empty > 0 else B.t("Click to insert charged batteries or add a belt.")
					return B.t("[b]Battery bank[/b] · up to %d kW\nIn use %d%%  ·  charged %d/%d  ·  empty %d/%d\n%s%s") % [d.kw, charge, e.fuel, B.BATTERY_CAP, empty, B.BATTERY_CAP, hint, nt]
				"biokraft":
					return B.t("[b]Bio plant[/b] · %d kW · %s\nBiofuel: %d of %d litres\nTakes biofuel from a pipe or a tank next to it. One litre lasts %d s at full load and longer when the load is small.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), e.fuel, B.BIO_CAP, int(d.fuel_ticks) / B.TPS, nt]
				"vedpanna":
					return B.t("[b]Wood boiler[/b] · %d kW · %s\n%s Wood: %d of %d\nClick: put in wood from the backpack. Or run a belt here. One wood lasts %d s at full load and longer when the load is small.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e), int(d.wood_ticks) / B.TPS, nt]
				"kolkraft":
					return B.t("[b]Coal plant[/b] · %d kW · %s\n%s Coal: %d of %d · %s Wood: %d of %d\nClick: put in coal, or wood if you have no coal. Or run a belt here. The wood is burnt first; one wood lasts %d s, one coal %d s.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), dot("kol"), e.fuel, B.COAL_CAP, dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e),
						B.WOOD_BURN_TICKS / B.TPS, B.COAL_BURN_TICKS / B.TPS, nt]
	return ""

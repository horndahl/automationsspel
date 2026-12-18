extends PanelContainer
## En förbrukare per typ eller ritning. Nätens knappar använder samma nummer som elkartan.
const B = preload("res://scripts/sim/balance.gd")
const Chart = preload("res://scripts/power_chart.gd")
const Report = preload("res://scripts/production_report.gd")
const MUTED := Color("a6c1d5")
const ALERT := Color("ff967d")
const PAPER := Color("ebf4ff")
var hud
var period := 300
var selected := ""
var sources := false
var chart := Chart.new()
var rows := {}
var networks := {}
var periods := {}
var _tabs := []
var _metrics := []
var _legend := []
var _stamp := []
var _title: Label
var _span: Label
var _stats: Label
var _hint: Label
var _reset: Button
var _list: VBoxContainer
var _nets: VBoxContainer
var _empty: Label
var _heading: Label

func _label(text: String, px := 14, color := MUTED, expand := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if expand:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

func _body(parent: Control, weight: float) -> VBoxContainer:
	var panel: PanelContainer = hud._surface(Color("0e1e2e"), 12, 10, Color("2a4257"))
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = weight
	parent.add_child(panel)
	var col: VBoxContainer = hud._column(8)
	panel.add_child(col)
	return col

func setup(ui) -> void:
	hud = ui
	var col: VBoxContainer = hud._column(10)
	add_child(col)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	col.add_child(bar)
	bar.add_child(hud._group_label(B.t("Right now · kW")))
	_span = _label("", 13, MUTED, true)
	bar.add_child(_span)
	for duration in [60,300,600,0]:
		var btn: Button = hud._button(B.t("Total") if duration == 0 else "%d min" % (duration / 60), func():
			period = duration
			refresh(true))
		btn.toggle_mode = true
		periods[duration] = btn
		bar.add_child(btn)
	bar.add_child(hud._top(B.t("Power map"), "karta", hud.show_power_map))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	col.add_child(cards)
	var titles := [B.t("Power used"), B.t("Demand"), B.t("Supply"), B.t("Shortfall")]
	var tips := [B.t("Power allocated by the grids. Idle machines still draw power."), B.t("Includes equipment outside the grids. Exhausted drills stop drawing power."), B.t("Available now, including active reserves."), B.t("Missing power in each grid plus disconnected demand. Surplus cannot cross grids.")]
	for i in 4:
		var card := _body(cards, 1)
		card.get_parent().tooltip_text = tips[i]
		card.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation", 0)
		card.add_child(_label(titles[i], 14, MUTED))
		var number := _label("", 22, PAPER)
		card.add_child(number)
		_metrics.append(number)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 10)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(split)
	var left := _body(split, 0.43)
	left.custom_minimum_size.x = 308
	var tabs := HBoxContainer.new()
	left.add_child(tabs)
	for generators in [false,true]:
		var tab: Button = hud._top(B.t("Power sources") if generators else B.t("Consumers"), "bolt" if generators else "produktion", func():
			sources = generators
			choose(""))
		tab.toggle_mode = true
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(tab)
		_tabs.append(tab)
	var head := HBoxContainer.new()
	head.add_child(_label(B.t("Type × count"), 13, MUTED, true))
	_heading = _label("", 13)
	head.add_child(_heading)
	left.add_child(head)
	var scroll: ScrollContainer = hud._scroll(0, 100)
	left.add_child(scroll)
	_list = hud._column(4)
	scroll.add_child(_list)
	_empty = _label("", 14)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_empty)
	_hint = _label("", 13)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_hint)
	var right := _body(split, 0.57)
	var cap := HBoxContainer.new()
	right.add_child(cap)
	_title = _label("", 18, PAPER, true)
	cap.add_child(_title)
	_reset = hud._button(B.t("Whole factory"), func(): choose(""))
	cap.add_child(_reset)
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 14)
	right.add_child(key)
	for i in 3:
		var label := _label(["●  ", "– –  ", "■  "][i] + titles[i], 14, Chart.COLORS[i])
		_legend.append(label)
		key.add_child(label)
	right.add_child(chart)
	_stats = _label("", 14, PAPER, true)
	right.add_child(_stats)
	right.add_child(HSeparator.new())
	right.add_child(hud._group_label(B.t("Grids now · select to locate")))
	var sc: ScrollContainer = hud._scroll(0, 56)
	sc.size_flags_stretch_ratio = 0.44
	right.add_child(sc)
	_nets = hud._column(4)
	sc.add_child(_nets)

func choose(key: String) -> void:
	selected = key
	refresh(true)

func _name(key: String) -> String:
	var id := key.get_slice("/", 1)
	match key.get_slice("/", 0):
		"copy":
			var module = hud.main.s.get_module(id)
			return B.tname(module.name) if module != null else id
		"fluid": return B.t(B.FLUID_PARTS[id].name)
		"source": return B.t("Workshop in the garage") if id == "garage" else B.t(B.POWER[id].name)
		"drill": return B.t("Drill")
		"rela": return B.t("Field relay")
	return B.t("Whole factory")

func _icon(key: String) -> Texture2D:
	var id := key.get_slice("/", 1)
	match key.get_slice("/", 0):
		"copy": return hud.Models.icons.tool_icon({"kind":"copy", "module_id":id})
		"fluid": return hud.Models.icons.tool_icon({"kind":"vatska","vt":id})
		"source": return hud.ui_icon("bolt") if id == "garage" else hud.Models.icons.tool_icon({"kind":"power","ptype":id})
	return hud.Models.icons.tool_icon({"kind":key})

func _row(key: String) -> Dictionary:
	var button: Button = hud._button("", func(): choose("" if selected == key else key))
	button.toggle_mode = true
	button.custom_minimum_size.y = 48
	button.add_theme_stylebox_override("normal", hud._flat(Color("192f43"), Color.TRANSPARENT))
	_list.add_child(button)
	var strip := HBoxContainer.new()
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation", 8)
	button.add_child(strip)
	strip.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	strip.offset_bottom = -10
	var icon := TextureRect.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.custom_minimum_size.x = 32
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon(key)
	strip.add_child(icon)
	var title := _label("", 15, PAPER, true)
	strip.add_child(title)
	var number := _label("", 15)
	strip.add_child(number)
	var rail := ColorRect.new()
	rail.mouse_filter = MOUSE_FILTER_IGNORE
	rail.color = Color("314c60")
	button.add_child(rail)
	rail.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 9)
	rail.offset_top = -8
	rail.offset_bottom = -5
	var fill := ColorRect.new()
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	fill.color = Chart.COLORS[2 if sources else 0]
	rail.add_child(fill)
	fill.anchor_bottom = 1
	return {"btn":button, "title":title, "number":number, "fill":fill}

func _grid(id: int, title: String, used: float, need: float, supply: float) -> void:
	if not networks.has(id):
		var btn: Button = hud._top("", "karta", func():
			hud.show_power_map()
			hud.map_panel.power.select_group(id))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		_nets.add_child(btn)
		networks[id] = btn
	var button: Button = networks[id]
	var status := ""
	if need > used:
		status = B.t("%d kW short") % ceili(need - used)
	elif id >= 0:
		status = B.t("%s kW available") % Report.number(supply)
	button.text = "%s   ·   %s / %s kW   ·   %s" % [title, Report.number(used), Report.number(need), status]
	button.tooltip_text = B.t("Power used / demand · select to open on the map") + "\n" + button.text
	button.add_theme_color_override("font_color", ALERT if need > used else PAPER)

func _prune(table: Dictionary, keep: Array) -> void:
	for id in table.keys():
		if not keep.has(id):
			var btn: Button = table[id] if table[id] is Button else table[id].btn
			btn.get_parent().remove_child(btn)
			btn.queue_free()
			table.erase(id)

func refresh(force := false) -> void:
	var s = hud.main.s
	var meter = s.power_meter
	var stamp := [s.get_instance_id(), s.power_rev, meter.seconds]
	if not force and _stamp == stamp:
		return
	if not _stamp.is_empty() and _stamp[0] != stamp[0]:
		selected = ""
		sources = false
		_prune(rows, [])
	_stamp = stamp
	var now: Dictionary = meter.read(s)
	var total: Vector3 = now[""]
	var short_kw := maxf(0, total.y - total.x)
	for i in 4:
		var number: Label = _metrics[i]
		number.text = Report.number(snappedf([total.x, total.y, total.z, short_kw][i],0.1)) + " kW"
		number.add_theme_color_override("font_color", Chart.COLORS[i] if i < 3 else (ALERT if short_kw > 0 else PAPER))
	for duration in periods:
		periods[duration].set_pressed_no_signal(duration == period)
	_tabs[0].set_pressed_no_signal(not sources)
	_tabs[1].set_pressed_no_signal(sources)
	_heading.text = B.t("Supply · kW") if sources else B.t("Used / demand · kW")
	var ids: Array = meter.counts.keys().filter(func(k): return k.begins_with("source/") == sources)
	_prune(rows, ids)
	# Sortera när raden tillkommer. Behåll läget när solen går ner och reserver tänds.
	var reorder := force or ids.size() != rows.size()
	if reorder:
		ids.sort_custom(func(a,b): return now[a][2 if sources else 1] > now[b][2 if sources else 1])
	var rank := 0
	for key in ids:
		if not rows.has(key):
			rows[key] = _row(key)
		var row: Dictionary = rows[key]
		if reorder:
			_list.move_child(row.btn, rank)
			rank += 1
		var reading: Vector3 = now[key]
		row.btn.set_pressed_no_signal(key == selected)
		row.title.text = "%s  ×%d" % [_name(key), meter.counts[key]]
		row.number.text = Report.number(snappedf(reading.z,0.1)) if sources else "%s / %s" % [Report.number(snappedf(reading.x,0.1)), Report.number(reading.y)]
		row.number.add_theme_color_override("font_color", ALERT if reading.x < reading.y else PAPER)
		row.fill.anchor_right = clampf(reading.z / maxf(total.z,1) if sources else reading.x / maxf(total.x,1), 0, 1)
		row.btn.tooltip_text = row.title.text + "   ·   " + row.number.text + " kW\n" + B.t("Select to see history")
	_empty.visible = ids.is_empty()
	_empty.text = B.t("No power sources yet.") if sources else B.t("No machines require power yet.")
	_hint.text = B.t("Supply includes active reserves. Select a source to see how its output changes.") if sources else B.t("Idle machines still draw power. Select a row to see its history.")
	if not ids.has(selected):
		selected = ""
	_title.text = _name(selected) + "  ·  kW"
	_reset.visible = selected != ""
	chart.series = [0,1,2] if selected == "" else ([2] if sources else [0,1])
	for i in 3:
		_legend[i].visible = i in chart.series
	chart.trace = meter.trace(selected, period)
	chart.queue_redraw()
	var t: Dictionary = chart.trace
	_span.text = "  ·  " + (B.t("%s measured") % Report.duration(t.span))
	if sources and selected != "":
		_stats.text = B.t("Average available power %s kW") % Report.number(t.average.z)
	else:
		_stats.text = B.t("Average %s kW  ·  %s kWh used") % [Report.number(t.average.x), Report.number(t.energy.x)]
	_stats.tooltip_text = B.t("Sampled once per game second. Total starts with the first reading.")
	var grids := range(s.power_nets.size())
	var totals: Dictionary = s.power_summary()
	if not s.off_grid.is_empty():
		grids.append(-1)
	_prune(networks, grids)
	for i in grids:
		if i == -1:
			_grid(i, B.t("Off grid"), 0, totals.dark_kw, 0)
		else:
			var net: Dictionary = s.power_nets[i]
			var title := (B.t("Grid %d · Garage") if i == s.garage_net else B.t("Grid %d")) % (i + 1)
			_grid(i, title, minf(net.demand, net.supply), net.demand, net.supply)

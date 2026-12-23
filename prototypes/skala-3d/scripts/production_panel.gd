extends PanelContainer
## Produktionssidan använder samma fönster, kortkommandon och färger som övriga sidor.
const B = preload("res://scripts/sim/balance.gd")
const Report = preload("res://scripts/production_report.gd")
const Chart = preload("res://scripts/production_chart.gd")
const BASE := Color("0d1d2e")
const TEXT := Color("edf6ff")
const MUTED := Color("a9c1d5")
const RED := Color("ff9381")
const WIDTHS := [0, 92, 86, 87, 68]
const Production = preload("res://scripts/sim/production.gd")
const PERIODS := [60, 300, Production.HISTORY, Production.TOTAL]

const BaseProduction = preload("res://scripts/base_production.gd")
const BASE_TAB := 3
var base := BaseProduction.new()
var _columns := HBoxContainer.new()
var _requested := ""
var _requested_line := -1
var hud
var report := Report.new()
var selected := ""
var period := 60
var filter := 0
var search := LineEdit.new()
var _sort := -1
var _descending := false
var _stamp := []
var _keys := []
var _rows := {}
var _filters := []
var _periods := []
var _heads := []
var _list := VBoxContainer.new()
var _scroll: ScrollContainer
var _empty: Label
var _scope: Label
var _detail: PanelContainer
var _image: TextureRect
var _title: Label
var _stock: Label
var _result: Label
var _summary: Label
var _chart := Chart.new()
var _state: Label
var _hint: Label
var _locate: Button
var _recipe: Button
var _freight: Button
const Freight = preload("res://scripts/sim/freight.gd")

func _label(text: String, px := 14, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _icon(px: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(px, px)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _set_icon(rect: TextureRect, row: Report.Row) -> void:
	rect.texture = hud.item_icon(row.item)
	rect.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if row.liquid else TEXTURE_FILTER_PARENT_NODE

func _tab(text: String, cb: Callable) -> Button:
	var btn: Button = hud._button(text, cb)
	btn.toggle_mode = true
	btn.custom_minimum_size.y = 34
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("pressed", hud._flat(Color("58402a"), hud.ACCENT, 10, 5))
	btn.add_theme_color_override("font_pressed_color", Color("ffce88"))
	return btn

func setup(owner_hud) -> void:
	hud = owner_hud
	var body: VBoxContainer = hud._column(12)
	add_child(body)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	body.add_child(bar)
	for i in 4:
		var button := _tab("", func():
			filter = i
			_scroll.scroll_vertical = 0
			_render())
		_filters.append(button)
		bar.add_child(button)
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	bar.add_child(gap)
	search.placeholder_text = B.t("Find item  ·  Ctrl+F")
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 158
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_size_override("font_size", 14)
	search.text_changed.connect(func(_value): _scroll.scroll_vertical = 0; _render())
	search.text_submitted.connect(func(_value): search.release_focus())
	bar.add_child(search)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 12
	bar.add_child(spacer)
	for duration in PERIODS:
		var btn := _tab(B.t("Total") if duration == Production.TOTAL else "%d min" % (duration / 60), func():
			period = duration
			refresh(true))
		_periods.append(btn)
		bar.add_child(btn)
	_filters[BASE_TAB].text = B.t("Steady production")
	_filters[BASE_TAB].tooltip_text = B.t("Keep a line running and restock automatically after withdrawals.")
	_columns.add_theme_constant_override("separation", 14)
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_columns)
	base.setup(hud)
	body.add_child(base)
	base.hide()
	var left: VBoxContainer = hud._column(6)
	_columns.add_child(left)
	var table_head := HBoxContainer.new()
	table_head.add_theme_constant_override("separation", 0)
	left.add_child(table_head)
	var titles := [B.t("Item"), B.t("Produced"), B.t("Consumed"), B.t("Delivered"), B.t("Net")]
	var tips := [B.t("Sort by item"), B.t("Extracted or made"), B.t("Ingredients and fuel used"), B.t("Delivered to the dock"), B.t("Produced minus consumed and delivered")]
	for i in titles.size():
		var b: Button = hud._button(titles[i], func():
			_descending = not _descending if _sort == i else i > 0
			_sort = i
			_scroll.scroll_vertical = 0
			_render(), tips[i])
		b.set_meta("name", titles[i])
		b.custom_minimum_size = Vector2(141 if i == 0 else WIDTHS[i], 32)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		if i == 0:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", MUTED)
		b.add_theme_stylebox_override("normal", hud._flat(Color.TRANSPARENT, Color.TRANSPARENT, 4, 2))
		b.add_theme_stylebox_override("hover", hud._flat(Color("25415a"), Color.TRANSPARENT, 4, 2))
		table_head.add_child(b)
		_heads.append(b)
	# Fasta marginaler ger samma kolumner med och utan rullist.
	var margin := Control.new()
	margin.custom_minimum_size.x = 16
	table_head.add_child(margin)
	_scroll = hud._scroll(516, 150) # plats för bland annat Biodrivmedel
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	left.add_child(_scroll)
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_empty = _label("", 15, MUTED)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size.y = 100
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(_empty)
	_detail = hud._surface(BASE, 16, 14)
	# Dela bredden lika med tabellen tills någon sida når sin minsta bredd.
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.custom_minimum_size.x = 320
	_columns.add_child(_detail)
	_setup_detail()
	_scope = _label("", 13, MUTED)
	_scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scope.mouse_filter = Control.MOUSE_FILTER_PASS
	_scope.tooltip_text = B.t("Counts actual work, harvesting, crafting, fuels and deliveries. Transfers, construction costs and test runs are excluded. Minute views restart on load. Totals are saved with the factory.")
	body.add_child(_scope)

func _setup_detail() -> void:
	var box: VBoxContainer = hud._column(8)
	_detail.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_image = _icon(44)
	top.add_child(_image)
	var name_box: VBoxContainer = hud._column(1)
	top.add_child(name_box)
	_title = _label("", 21)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stock = _label("", 13, MUTED)
	_stock.mouse_filter = Control.MOUSE_FILTER_PASS
	name_box.add_child(_title)
	name_box.add_child(_stock)
	var totals := HBoxContainer.new()
	box.add_child(totals)
	_result = _label("", 22)
	totals.add_child(_result)
	_summary = _label("", 13, MUTED)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	totals.add_child(_summary)
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_chart)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 16)
	legend.add_child(_label("●  " + B.t("Produced"), 13, Chart.MADE))
	legend.add_child(_label("■  " + B.t("Used + delivered"), 13, Chart.OUT))
	box.add_child(legend)
	var rule := ColorRect.new()
	rule.color = Color("314b60")
	rule.custom_minimum_size.y = 1
	box.add_child(rule)
	_state = _label("", 16)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_state)
	_hint = _label("", 14, MUTED)
	_hint.custom_minimum_size.y = 56
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	_locate = hud._cta(B.t("Show stop"), locate, "", true)
	_recipe = hud._button(B.t("Recipes"), func(): hud.show_book(true, selected))
	actions.add_child(_locate)
	actions.add_child(_recipe)
	_freight = hud._button(B.t("Follow cargo"), func():
		var c = Freight.carrier_for(hud.main.s, selected)
		if c != null:
			hud.main.follow_carrier(c.id)
		else:
			refresh(true), B.t("Follow the carrier for this item."))
	actions.add_child(_freight)

func open_base(it: String, line_id := -1) -> void:
	hud.show_production(true)
	search.clear()
	filter = BASE_TAB
	_requested = it
	_requested_line = line_id
	_render()

func refresh(force := false) -> void:
	var s = hud.main.s
	var key := [s.get_instance_id(), s.production.seconds, s.world.rev, s.world.output_rev, s.bench.grid.rev, s.item_stamp(), period, B.lang]
	if not force and _stamp == key:
		return
	if not _stamp.is_empty() and _stamp[0] != key[0]:
		filter = 0
		search.text = ""
		selected = ""
	_stamp = key
	report.read(s, period)
	_render()

func _value(row: Report.Row, col: int):
	if col == 0:
		return row.title
	return row.net if col == 4 else row.rates[col - 1]

func _before(a: Report.Row, b: Report.Row) -> bool:
	if _sort >= 0:
		var av = _value(a, _sort)
		var bv = _value(b, _sort)
		if av != bv:
			return av > bv if _descending else av < bv
	else:
		if a.waiting != b.waiting:
			return a.waiting > b.waiting
		if a.shortage() != b.shortage():
			return a.shortage()
		if a.liquid != b.liquid:
			return not a.liquid
	return a.title < b.title

func _render() -> void:
	_filters[BASE_TAB].visible = hud.main.s.phase == "floor" and not hud.main.s.lunar
	if filter == BASE_TAB and not _filters[BASE_TAB].visible:
		filter = 0
	base.visible = filter == BASE_TAB
	_columns.visible = not base.visible
	var items: Array = report.rows.values()
	var n_bad := 0
	var n_fluid := 0
	var query := search.text.strip_edges().to_lower()
	var shown := []
	for row in items:
		n_bad += int(row.shortage())
		n_fluid += int(row.liquid)
		if (filter == 1 and not row.shortage()) or (filter == 2 and not row.liquid):
			continue
		if query.is_empty() or row.title.to_lower().contains(query):
			shown.append(row)
	_filters[0].text = "%s  %d" % [B.t("All"), items.size()]
	_filters[1].text = "%s  %d" % [B.t("Shortages"), n_bad]
	_filters[2].text = "%s  %d" % [B.t("Liquids"), n_fluid]
	_filters[1].add_theme_color_override("font_color", RED if n_bad > 0 else TEXT)
	for i in _filters.size():
		_filters[i].set_pressed_no_signal(i == filter)
	for i in PERIODS.size():
		_periods[i].set_pressed_no_signal(period == PERIODS[i])
		_periods[i].visible = not base.visible
	if base.visible:
		base.refresh(query, report, _requested, _requested_line)
		_requested = ""
		_requested_line = -1
		_scope.text = B.t("Stock counts all storages. Each target applies to one item at one storage. It never reserves goods.")
		return
	for i in _heads.size():
		var b: Button = _heads[i]
		b.text = b.get_meta("name") + ((" ↓" if _descending else " ↑") if _sort == i else "")
	shown.sort_custom(_before)
	var keys := shown.map(func(r): return r.item)
	if not keys.has(selected):
		selected = keys.front() if not keys.is_empty() else ""
	if _keys != keys:
		for key in _rows.keys():
			if not keys.has(key):
				var old: Button = _rows[key].button
				_list.remove_child(old)
				old.queue_free()
				_rows.erase(key)
		for i in keys.size():
			var key: String = keys[i]
			if not _rows.has(key):
				_rows[key] = _create_row(report.rows[key])
			_list.move_child(_rows[key].button, i)
		_keys = keys
	_empty.visible = shown.is_empty()
	_detail.visible = not shown.is_empty()
	if items.is_empty():
		_empty.text = B.t("No production yet. Mine ore or start a machine to see the first figures.")
	elif filter == 1 and n_bad == 0:
		_empty.text = B.t("No shortages right now.")
	elif filter == 2 and n_fluid == 0:
		_empty.text = B.t("No liquids in the factory yet.")
	else:
		_empty.text = B.t("No matches. Try another item.")
	for row in shown:
		_update_row(row)
	if not selected.is_empty():
		_show_detail(report.rows[selected])
	var span := B.t("Per minute")
	if period == Production.TOTAL:
		span = B.t("Total since the update") if hud.main.s.production.partial else B.t("Total since the start")
	_scope.text = B.t("%s  ·  items or litres  ·  %s measured  ·  Net = produced − consumed − delivered") % [span, Report.duration(report.elapsed)]

func _create_row(row: Report.Row) -> Dictionary:
	var key := row.item
	var b: Button = hud._button("", func():
		selected = key
		search.release_focus()
		_render())
	b.toggle_mode = true
	b.custom_minimum_size.y = 46
	b.add_theme_stylebox_override("normal", hud._flat(Color("192f43"), Color.TRANSPARENT, 0, 0))
	b.add_theme_stylebox_override("hover", hud._flat(Color("244158"), Color("547185"), 0, 0))
	b.add_theme_stylebox_override("pressed", hud._flat(Color("273d4c"), hud.ACCENT, 0, 0))
	var strip := HBoxContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation", 0)
	b.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.offset_left = 7
	strip.offset_right = -12
	var name_box := HBoxContainer.new()
	name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_theme_constant_override("separation", 6)
	var alert := _label("!", 16, RED)
	alert.custom_minimum_size.x = 9
	name_box.add_child(alert)
	var pic := _icon(30)
	_set_icon(pic, row)
	name_box.add_child(pic)
	var name_label := _label(row.title, 15)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_label.max_lines_visible = 2
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_child(name_label)
	strip.add_child(name_box)
	var fields := []
	for i in range(1, 5):
		var value := _label("", 15)
		value.custom_minimum_size.x = WIDTHS[i]
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fields.append(value)
		strip.add_child(value)
	_list.add_child(b)
	return {"button": b, "alert": alert, "fields": fields, "title": name_label}

func _update_row(row: Report.Row) -> void:
	var ui: Dictionary = _rows[row.item]
	ui.button.set_pressed_no_signal(row.item == selected)
	ui.title.text = row.title
	ui.title.add_theme_color_override("font_color", hud.ACCENT if row.item == selected else TEXT)
	ui.alert.text = "!" if row.waiting > 0 or row.dock_wait else ""
	ui.button.tooltip_text = row.title + ("  ·  " + B.t("Waiting for input") if row.waiting > 0 else "")
	if row.dock_wait:
		ui.button.tooltip_text += "  ·  " + B.t("Loading paused")
	for i in 4:
		var value: float = _value(row, i + 1)
		var field: Label = ui.fields[i]
		var exact := Report.number(value, i == 3)
		field.text = Report.compact(value, i == 3) if exact.length() > (7 if i == 3 else 9) else exact
		if period == Production.TOTAL:
			ui.button.tooltip_text += "\n%s  %s" % [_heads[i + 1].get_meta("name"), exact]
		var tone := TEXT if absf(value) >= 0.005 else Color("7795ab")
		if i == 3 and row.net != 0:
			tone = RED if row.net < 0 else Chart.MADE
		field.add_theme_color_override("font_color", tone)

func _show_detail(row: Report.Row) -> void:
	_set_icon(_image, row)
	_title.text = row.title
	_stock.text = B.t("In pipes and tanks  ·  %d L") % row.stock if row.liquid else B.t("In storage  ·  %d") % row.stock
	_stock.tooltip_text = "" if row.liquid else B.t("Storage buildings only. Items on belts, in machines or in your backpack are excluded.")
	var meter = hud.main.s.production
	var total := period == Production.TOTAL
	var units := " L" if row.liquid else B.t(" units")
	_result.text = Report.number(row.net, true) + units + ("" if total else "/min")
	_result.add_theme_color_override("font_color", RED if row.net < 0 else (Chart.MADE if row.net > 0 else TEXT))
	_summary.text = B.t("Net")
	if total:
		_chart.update_series(meter.cumulative(row.item), report.elapsed, meter.stride)
	else:
		_chart.update_series(meter.trend(row.item, period), report.elapsed)
	_state.add_theme_color_override("font_color", RED if row.shortage() else Chart.MADE)
	if row.dock_wait:
		_state.text = B.t("Loading paused")
		_hint.text = B.t("The lander needs %s at the dock. Check the last belt and the delivery route.") % row.title.to_lower()
		if not row.source.is_empty() and row.source.kind == "instance" and row.source.flow.status == "starve":
			_hint.text = B.t("%s  ·  Waiting for %s.") % [row.title, B.item_name(row.source.flow.reason).to_lower()]
	elif row.waiting > 0:
		_state.text = B.t("Waiting for %s") % row.title.to_lower()
		if row.waiting > 1:
			_state.text += "  ×%d" % row.waiting
		if row.net > 0 and not total:
			_hint.text = B.t("The factory has a surplus, but a machine is waiting. Check the connection.")
		else:
			_hint.text = B.t("A machine is missing this input. Check the supply and the route to the machine.")
		var e := row.target
		if not e.is_empty():
			var machine := ""
			var s = hud.main.s
			if e.kind == "instance":
				machine = B.tname(s.get_module(e.module_id).name)
				var gap: Dictionary = s.world.input_gap(e, row.item, s)
				if not gap.is_empty():
					_hint.text = B.t("Belt missing at %d, %d.") % [gap.cell.x, gap.cell.y]
				elif row.net <= 0:
					_hint.text = B.t("Check the input belt and the supply of %s.") % row.title.to_lower()
			elif e.kind == "vatska":
				machine = B.t(B.FLUID_PARTS[e.vt].name)
				_hint.text = B.t("Check the pipe and the liquid supply.") if row.liquid else B.t("Check the input belt and the supply of %s.") % row.title.to_lower()
			elif e.kind == "workbench":
				_hint.text = B.t("Supply the workbench with %s.") % row.title.to_lower()
			if not machine.is_empty():
				_hint.text = "%s  ·  %d, %d\n%s" % [machine.left(25), e.x, e.y, _hint.text]
	elif total and row.net != 0:
		_state.text = B.t("Total since the update") if meter.partial else B.t("Total since the start")
		_hint.text = B.t("The curves show cumulative quantities. Choose a minute view to see current rates.")
	elif row.net < 0:
		_state.text = B.t("Deficit")
		_hint.text = B.t("More is used or delivered than is produced. Check the supply before the buffers run out.")
	elif row.net > 0:
		_state.text = B.t("Surplus")
		_hint.text = B.t("More liquid enters the pipes than is used. Check the available tank capacity.") if row.liquid else B.t("Production exceeds use and deliveries. Check for stock building up in buffers or on belts.")
	elif row.rates == Vector3.ZERO:
		_state.text = B.t("No activity")
		_hint.text = B.t("No production, use or deliveries recorded during this period.")
	else:
		_state.text = B.t("Balanced")
		_hint.text = B.t("Production matches use and deliveries over this period.")
	hud.liquid_book.refresh(hud.main.s)
	_recipe.visible = not row.liquid or hud.liquid_book.pages.has(selected)
	_freight.visible = not row.liquid and Freight.carrier_for(hud.main.s, selected) != null
	_locate.visible = row.dock_wait or not row.target.is_empty() or not row.consumer.is_empty()
	_locate.text = B.t("Show stop") if not row.target.is_empty() else B.t("Show consumer")
	if row.dock_wait:
		_locate.text = B.t("Expedition") if row.source.is_empty() else B.t("Show stop")

func locate() -> void:
	var main = hud.main
	var row: Report.Row = report.rows.get(selected)
	if row == null:
		return
	if row.dock_wait:
		var source := Report.stalled_source(main.s, selected)
		if source.is_empty():
			hud.show_expedition(true)
		else:
			hud.expedition_panel.show_stop(source)
		return
	var e := row.target if not row.target.is_empty() else row.consumer
	if e.is_empty() or not is_same(main.s.world.at(e.x, e.y), e):
		refresh(true)
		return
	hud.close_window()
	hud.end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.set_tool({"kind": "select"})
	main.selected_id = e.id
	main.selected_robot = -1
	main.selected_carrier = -1
	var kind := "starve" if e.kind == "instance" and row.waiting > 0 else "input"
	main.focus_issue({"kind": kind, "id": e.id, "x": e.x + e.w * 0.5, "y": e.y + e.h * 0.5, "item": selected})

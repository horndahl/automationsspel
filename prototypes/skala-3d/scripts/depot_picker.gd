extends PanelContainer
## Jämför båda riktningarna utan att välja en hållplats eller starta en vägsökning.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Freight = preload("res://scripts/freight_panel.gd")
const GREEN := Color("b4e199")
const GOLD := Color("ffc06e")
const BLUE := Color("abc6db")

var page
var hud
var other := true
var search: LineEdit
var matches: Button
var count: Label
var scroll: ScrollContainer
var list: VBoxContainer
var empty: Label
var rows := {}
var _stamp := []
var _poll := 0.0

func setup(ui, target: bool) -> void:
	page = ui
	hud = page.hud
	other = target
	name = "DepotPicker"
	add_theme_stylebox_override("panel", hud._flat(Color("142537"), Color.TRANSPARENT, 0, 0))
	mouse_filter = MOUSE_FILTER_STOP
	var col: VBoxContainer = hud._column(10)
	add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var title: Label = hud._h(B.t("Connect %s to…") % D.title(D.depot(page.s, page.home)) if other else B.t("Choose home storage"))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	count = hud._small("")
	count.modulate = BLUE
	top.add_child(count)
	top.add_child(hud._top(B.t("Back to map"), "karta", page.close_picker))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	col.add_child(bar)
	search = LineEdit.new()
	search.name = "DepotSearch"
	search.placeholder_text = B.t("Search by storage, coordinates or item")
	search.clear_button_enabled = true
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.text_changed.connect(func(_text): _filter(true))
	search.text_submitted.connect(func(_text):
		for id in rows:
			if rows[id].node.visible:
				_choose(id)
				return)
	bar.add_child(search)
	matches = hud._button(B.t("Matching goods"), func(): _filter(true))
	matches.name = "Matches"
	matches.toggle_mode = true
	matches.visible = other
	matches.tooltip_text = B.t("Only show storages that can exchange goods with the selected vehicle right now.")
	matches.add_theme_stylebox_override("pressed", hud._flat(Color("354e34"), GREEN))
	bar.add_child(matches)
	if other:
		var legend: Label = hud._small(B.t("→ Drop off   ← Pick up   ·   Green shows what the %s can carry now.") % D.label(page.kind).to_lower())
		legend.modulate = GREEN
		legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(legend)
	var heading := _line()
	for text in [B.t("Storage"), B.t("Requests · stock / target"), B.t("Contents · spare / total")]:
		var label: Label = hud._group_label(text)
		_cell(heading, label)
	col.add_child(heading)
	scroll = hud._scroll()
	col.add_child(scroll)
	list = hud._column(5)
	scroll.add_child(list)
	empty = hud._small(B.t("No matches. Try another filter or clear the search."))
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(empty)
	var tip: Label = hud._small(B.t("Spare stock excludes requests, reserves and booked pickups."))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.modulate = BLUE
	col.add_child(tip)
	_refresh()
	search.grab_focus()

func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	return line

func _cell(line: HBoxContainer, cell: Control) -> void:
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = [0.74, 1.16, 1.42][line.get_child_count()]
	cell.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(cell)

func _choose(id: int) -> void:
	if D.depot(page.s, id) == null:
		_refresh()
		return
	page.close_picker()
	if other:
		if page.dest != id:
			page._target(id)
	elif page.home != id:
		page._home(id)

func _process(dt: float) -> void:
	if not is_visible_in_tree() or hud.main.s != page.s:
		return
	_poll -= dt
	if _poll <= 0.0:
		_refresh()

func _refresh() -> void:
	_poll = 0.75
	var home = D.depot(page.s, page.home)
	if home == null:
		page.close_picker()
		return
	var depots: Array = page.s.depots()
	var ids: Array = depots.map(func(e): return e.id)
	if ids != _stamp:
		_stamp = ids
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		rows.clear()
		for e in depots:
			if not other or e.id != page.home:
				_make_row(e)
	for e in depots:
		if rows.has(e.id):
			_update_row(rows[e.id], e, home)
	_filter(false)

func _make_row(e: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var pick: Button = hud._button("", _choose.bind(e.id))
	pick.name = "ChooseDepot_" + str(e.id)
	var current: bool = e.id == (page.dest if other else page.home)
	pick.add_theme_stylebox_override("normal", hud._flat(Color("423627") if current else Color("1a3043"), GOLD if current else Color("284054"), 0, 0))
	pick.add_theme_stylebox_override("hover", hud._flat(Color("2a4256"), GOLD, 0, 0))
	panel.add_child(pick)
	var inset: PanelContainer = hud._surface(Color.TRANSPARENT, 10, 8)
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(inset)
	var line := _line()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	inset.add_child(line)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	_cell(line, heading)
	heading.add_child(Freight._icon(hud._research_icon("tool:central" if e.has("hub") else "tool:lager"), 31))
	var title: Label = hud._small("")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.modulate = GOLD if current else Color.WHITE
	title.mouse_filter = MOUSE_FILTER_IGNORE
	heading.add_child(title)
	var items := []
	for i in 2:
		var flow := HFlowContainer.new()
		flow.size_flags_vertical = SIZE_SHRINK_CENTER
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 4)
		_cell(line, flow)
		items.append(flow)
	list.add_child(panel)
	rows[e.id] = {"node":panel, "title":title, "items":items, "stamp":[], "keywords":"", "match":false}

func _update_row(row: Dictionary, e: Dictionary, home: Dictionary) -> void:
	var inbound := D._manifest(page.s, home, e, page.kind) if other else {}
	var outbound := D._manifest(page.s, e, home, page.kind) if other else {}
	var free := {}
	for it in e.inv:
		free[it] = maxi(0, page.s.haul_spare(e, it))
	var wants: Dictionary = e.get("want", {})
	var key := [D.title(e), hash(wants), hash(e.inv), hash(e.get("urgent", [])), free, inbound, outbound]
	if key == row.stamp:
		return
	row.stamp = key
	row.title.text = key[0]
	row.match = not inbound.is_empty() or not outbound.is_empty()
	var words := [key[0], "%d,%d" % [e.x, e.y]]
	for i in 2:
		var flow: HFlowContainer = row.items[i]
		var entries: Dictionary = wants if i == 0 else e.inv
		var moving: Dictionary = inbound if i == 0 else outbound
		var index := 0
		if flow.get_child_count() > 0 and flow.get_child(0) is Label:
			var dash := flow.get_child(0)
			flow.remove_child(dash)
			dash.queue_free()
		for it in B.ITEMS:
			if not entries.has(it) or (i == 1 and entries[it] <= 0):
				continue
			words.append(B.item_name(it))
			var chip: HBoxContainer
			if index < flow.get_child_count():
				chip = flow.get_child(index)
			else:
				chip = HBoxContainer.new()
				chip.mouse_filter = MOUSE_FILTER_IGNORE
				chip.add_child(Freight._icon(hud.item_icon(it), 22))
				var text: Label = hud._small("")
				text.mouse_filter = MOUSE_FILTER_IGNORE
				chip.add_child(text)
				flow.add_child(chip)
			var n: int = e.inv.get(it, 0) if i == 0 else free[it]
			var tag: Label = chip.get_child(1)
			chip.get_child(0).texture = hud.item_icon(it)
			var direction := ("→ " if i == 0 else "← ") if moving.has(it) else ""
			var star := "★ " if i == 0 and D.priority(e, it) else ""
			tag.text = direction + star + B.item_name(it) + " %d/%d" % [n, entries[it]]
			tag.modulate = GREEN if moving.has(it) else BLUE
			index += 1
		while flow.get_child_count() > index:
			var old := flow.get_child(index)
			flow.remove_child(old)
			old.queue_free()
		if index == 0:
			var dash: Label = hud._small("—")
			dash.modulate = Color("7a96a9")
			dash.mouse_filter = MOUSE_FILTER_IGNORE
			flow.add_child(dash)
	row.keywords = " ".join(words).to_lower().replace(" ", "")

func _filter(reset: bool) -> void:
	var query := search.text.to_lower().replace(" ", "")
	var n := 0
	for item in rows.values():
		item.node.visible = (not matches.button_pressed or item.match) and (query.is_empty() or item.keywords.contains(query))
		if item.node.visible:
			n += 1
	count.text = "%d / %d" % [n, rows.size()]
	empty.visible = n == 0
	if reset:
		scroll.scroll_vertical = 0

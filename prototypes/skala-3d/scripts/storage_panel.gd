extends PanelContainer
## Lagerbesök delar ram, kortkommandon och pausknapp med resten av fabriken.
## Lastpanelen i bilen är separat och behöver inte bygga den här sidan.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Freight = preload("res://scripts/freight_panel.gd")
const Delivery = preload("res://scripts/delivery_panel.gd")
const GridView = preload("res://scripts/grid_view.gd")
const Production = preload("res://scripts/production_panel.gd")
const BLUE := Color("a9c7dc")
const GREEN := Color("b4de92")
const GOLD := Color("ffbe6b")
const RED := Color("ff947e")

var hud
var depot := {}
var stock := {}
var bag := {}
var wishes := {}
var available := {}
var minimum := {}
var editor: HBoxContainer
var watch_editor: VBoxContainer
var title: Label
var slots: Label
var bar: ProgressBar
var take: Button
var put: Button
var traffic: Label
var fleet: VBoxContainer
var vehicles := {}
var _key := []
var _scrolls := []
var _last_poll := -1

func refresh(ui, e: Dictionary, opened := false) -> void:
	hud = ui
	var s = hud.main.s
	var changed := not is_same(e, depot)
	var key := [s.item_stamp(), s.depots().size(), s.order_idx, s.side_idx, s.ice_idx, s.has_unlock("barare"),
		e.rot, GridView.inlets(hud.main.world_view.nodes.get(e.id)), e.get("per_min", 0), e.get("drop_filter", ""),
		hash(e.get("want", {})), hash(e.get("keep", {})), hash(e.get("minimum", {})), hash(e.get("terminal", {})), hash(e.get("fill_to", {})),
		e.counts.keys()[0] if e.counts.size() == 1 else "", _tile_size(), _wide_requests()]
	# Utmatningens nedräkning ändras varje steg. Bygg bara om när spelaren ändrar portens filter eller takt.
	if e.has("hub"):
		for lane in e.lanes:
			key.append([lane.item, lane.per_min])
	if changed or key != _key:
		if not changed:
			if editor != null and editor.visible:
				return
			var focus := get_viewport().gui_get_focus_owner()
			if focus != null and watch_editor != null and watch_editor.visible and watch_editor.is_ancestor_of(focus):
				return
			for picker in find_children("*", "OptionButton", true, false):
				if picker.get_popup().visible:
					return
		var offsets := []
		if not changed:
			for sc in _scrolls:
				offsets.append(sc.scroll_vertical)
		depot = e
		_key = key
		_build(s)
		for i in offsets.size():
			_scrolls[i].set_deferred("scroll_vertical", offsets[i])
		_last_poll = -1
	title.text = D.title(e)
	title.tooltip_text = title.text
	if stock.stamp != hash(e.inv):
		stock.stamp = hash(e.inv)
		var count := Grid.inv_slots(e)
		bar.value = count
		slots.text = "%d / %d" % [count, Grid.storage_slots(e)]
		slots.tooltip_text = B.t("Storage · %d of %d slots") % [count, Grid.storage_slots(e)]
		take.disabled = count == 0
		stock.empty.visible = count == 0
		if e.has("hub"):
			hud._stock_cells(stock, e.inv, _take_stack)
		else:
			_stacks()
	if bag.stamp != hash(s.store):
		bag.stamp = hash(s.store)
		hud._stock_cells(bag, s.store, _put_stack)
		bag.empty.visible = s.store.values().all(func(n): return n <= 0)
		put.disabled = bag.empty.visible
	for it in wishes:
		wishes[it].amount.text = str(e.inv.get(it, 0))
	# Fasta rader medan band, lärlingar och fordon ändrar saldon.
	if not opened and _last_poll == s.tick_n / 5:
		return
	_last_poll = s.tick_n / 5
	if traffic != null:
		_refresh_traffic(s)
	Freight.refresh_minimum(e, minimum)
	for it in wishes:
		var hs: Dictionary = s.haul_status(e, it)
		var status: RichTextLabel = wishes[it].status
		status.visible = hs.why != "ok"
		if status.visible:
			var text: String = hud.haul_status_text(hs)
			if not vehicles.is_empty() and hs.why == "noidle":
				text = "[color=#a9c7dc]" + B.t("No delivery booked yet. No apprentice is free.") + "[/color]"
			if text != status.text:
				status.text = text
	var local: Dictionary = s.nearby_surplus(e)
	for it in available:
		var n: int = local.get(it, 0)
		available[it].text = str(n)
		available[it].modulate = GREEN if n > 0 else BLUE

func _tile_size() -> int:
	var vp := get_viewport_rect().size
	if vp.y < 780 or vp.x < 1300:
		return 41
	return 58 if vp.x >= 1700 and vp.y >= 940 else 48

func _row(gap := 7) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row

func _heading(text: String, icon: String, color := BLUE) -> HBoxContainer:
	var line := _row()
	var symbol := Freight._icon(hud.ui_icon(icon), 20)
	symbol.modulate = color
	line.add_child(symbol)
	var label: Label = hud._group_label(text)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 15)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(label)
	return line

func _section(parent: Container, ratio: float) -> VBoxContainer:
	var card: PanelContainer = hud._surface(Color("0e1e2e"), 12, 10, Color("2a4256"))
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = ratio
	parent.add_child(card)
	var sc: ScrollContainer = hud._scroll()
	card.add_child(sc)
	_scrolls.append(sc)
	var content: VBoxContainer = hud._column(5 if _tile_size() < 48 else 8)
	sc.add_child(content)
	return content

func _build(s) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_scrolls.clear()
	available.clear()
	wishes.clear()
	minimum.clear()
	editor = null
	traffic = null
	fleet = null
	vehicles.clear()
	var root: VBoxContainer = hud._column(10)
	add_child(root)
	var top := _row(10)
	root.add_child(top)
	var name_box := _row()
	name_box.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name_box)
	name_box.add_child(Freight._icon(hud._research_icon("tool:central" if depot.has("hub") else "tool:lager"), 40))
	title = hud._h("")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	name_box.add_child(title)
	if depot.has("hub"):
		_name_field(top, name_box)
	if s.has_unlock("barare"):
		traffic = hud._small("")
		traffic.name = "TrafficSummary"
		traffic.mouse_filter = MOUSE_FILTER_PASS
		traffic.tooltip_text = B.t("Active vehicles are loading or travelling to or from this storage.")
		top.add_child(traffic)
		top.add_child(hud._top(B.t("Distribution"), "distribution", func(): hud.show_distribution(true, depot.id), B.t("Manage needs and deliveries")))
		var connect_btn: Button = hud.transport_link_button(func(): hud.show_distribution(true, depot.id, true), true)
		connect_btn.name = "CreateLink"
		top.add_child(connect_btn)
	var columns := _row(10)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(columns)
	_inventory(_section(columns, 0.94))
	_requests(_section(columns, 1.05), s)
	_settings(_section(columns, 1.05), s)

func _name_field(top: Container, head: Control) -> void:
	editor = _row()
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(editor)
	editor.hide()
	var field := LineEdit.new()
	field.name = "HubName"
	field.placeholder_text = B.t("Warehouse %d") % depot.hub
	field.max_length = 20
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.select_all_on_focus = true
	editor.add_child(field)
	var finish := func():
		field.release_focus()
		editor.hide()
		head.show()
	var save := func():
		finish.call()
		hud.main.act("hub_name", [depot.x, depot.y, field.text])
	field.text_submitted.connect(func(_value): save.call())
	editor.add_child(hud._button(B.t("Save"), save))
	var cancel: Button = hud._button(B.t("Cancel"), finish)
	cancel.name = "CancelName"
	editor.add_child(cancel)
	head.add_child(hud._button(B.t("Name"), func():
		head.hide()
		editor.show()
		field.text = depot.get("title", "")
		field.grab_focus(), B.t("Name this warehouse on the map. Leave blank for the original name.")))

func cancel_name() -> bool:
	if editor == null or not editor.visible:
		return false
	editor.get_node("CancelName").pressed.emit()
	return true

func _slot_grid(parent: Container, empty_text: String, stacks := false) -> Dictionary:
	var empty: Label = hud._grey(empty_text)
	parent.add_child(empty)
	var grid: Container = hud._slot_grid() if stacks else HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	if stacks:
		grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	parent.add_child(grid)
	return {"grid":grid, "cells":{}, "empty":empty, "stamp":-1, "tile":_tile_size()}

func _inventory(col: VBoxContainer) -> void:
	var head := _heading(B.t("In storage"), "lager", BLUE)
	slots = hud._small("")
	slots.modulate = GREEN
	head.add_child(slots)
	var watch: Button = hud._top(B.t("Track"), "bell", _toggle_watch, B.t("Get a reminder when this storage reaches your target."))
	watch.name = "TrackStock"
	head.add_child(watch)
	col.add_child(head)
	bar = hud._stock_bar(Grid.storage_slots(depot))
	col.add_child(bar)
	watch_editor = hud._column(5)
	watch_editor.hide()
	col.add_child(watch_editor)
	stock = _slot_grid(col, B.t("The storage is empty."), not depot.has("hub"))
	var exchange := _row(8)
	take = hud._top(B.t("Take all"), "ladda", func(): hud.main.act("lager_take", [depot.x, depot.y, "", 0]), B.t("Everything in the storage to the backpack"))
	put = hud._top(B.t("Put in all"), "spara", func(): hud.main.act("lager_put", [depot.x, depot.y, "", 0]), B.t("Everything in the backpack that fits"))
	for button in [take, put]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		exchange.add_child(button)
	col.add_child(exchange)
	col.add_child(HSeparator.new())
	col.add_child(_heading(B.t("Backpack"), "vaska", GOLD))
	bag = _slot_grid(col, B.t("Your backpack is empty."))
	var guide: Label = hud._grey(B.t("Click an item to move one stack between storage and backpack."))
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(guide)

func _toggle_watch() -> void:
	if watch_editor.visible:
		watch_editor.hide()
		return
	for node in watch_editor.get_children():
		watch_editor.remove_child(node)
		node.queue_free()
	var watch = hud.stock_watch
	var items: Array = hud._item_options()
	var it: String = watch.item if is_same(watch.depot, depot) else ""
	if it.is_empty():
		for source in [depot.inv, depot.get("fill_to", {}), depot.get("want", {}), depot.counts]:
			if not source.is_empty():
				it = source.keys()[0]
				break
	if it.is_empty():
		it = items[0][0]
	var info: Label = hud._small(B.t("A new reminder replaces the current one.") if watch.target else B.t("Notify me once when this stock reaches the target."))
	watch_editor.add_child(info)
	var row := _row(5)
	watch_editor.add_child(row)
	var count := SpinBox.new()
	count.min_value = 1
	count.max_value = Grid.storage_slots(depot) * B.STACK
	count.value = watch.suggestion(depot, it)
	count.custom_minimum_size.x = 80
	count.get_line_edit().select_all_on_focus = true
	if not items.any(func(pair): return pair[0] == it):
		items.append([it, B.item_name(it)])
	var choice: OptionButton = hud.product_options(items, it, 0, func(key): count.value = watch.suggestion(depot, key))
	choice.size_flags_horizontal = SIZE_EXPAND_FILL
	choice.clip_text = true
	choice.add_theme_font_size_override("font_size", 14)
	row.add_child(choice)
	row.add_child(count)
	var follow: Button = hud._cta(B.t("Follow"), func():
		if count.get_line_edit().has_focus():
			count.apply()
		watch.start(depot, items[choice.selected][0], int(count.value))
		watch_editor.hide()
		hud.close_window(), B.t("Only tracks the total. Belts and delivery rules stay as they are."), true)
	row.add_child(follow)
	watch_editor.show()

func _take_stack(it: String, n := B.STACK) -> void:
	hud.main.act("lager_take", [depot.x, depot.y, it, n])

func _put_stack(it: String) -> void:
	hud.main.act("lager_put", [depot.x, depot.y, it, B.STACK])

func _stacks() -> void:
	var stacks := Grid.inv_stacks(depot)
	for i in B.LAGER_SLOTS:
		var cell: Button = stock.cells.get(i)
		if cell == null:
			cell = hud._slot(null, 0, "", _take_at.bind(i), stock.tile)
			stock.grid.add_child(cell)
			stock.cells[i] = cell
		cell.disabled = i >= stacks.size()
		cell.get_child(0).visible = not cell.disabled
		cell.icon = null if cell.disabled else hud.item_icon(stacks[i][0])
		cell.tooltip_text = "" if cell.disabled else B.t("Take %d %s") % [stacks[i][1], B.item_name(stacks[i][0]).to_lower()]
		if not cell.disabled:
			cell.get_child(0).text = str(stacks[i][1])

func _take_at(i: int) -> void:
	var stacks := Grid.inv_stacks(depot)
	if i < stacks.size():
		_take_stack(stacks[i][0], stacks[i][1])

func _requests(col: VBoxContainer, s) -> void:
	col.name = "Wishes"
	var head := _heading(B.t("Requests"), "larlingar", GREEN)
	var center := Grid.storage_center(depot)
	var reach: Button = hud._top(B.t("%d tiles") % int(B.HAUL_RANGE), "karta", func(): hud.show_haul_map(center), B.t("Show the apprentice range on the map") + "\n" + B.t("Green dots mark storages within range. The apprentice must also be within %d tiles of the pickup.") % int(B.HAUL_RANGE))
	reach.name = "HaulRange"
	reach.add_theme_color_override("font_color", GREEN)
	head.add_child(reach)
	col.add_child(head)
	var count := 0
	for other in s.depots():
		if other.id != depot.id and center.distance_to(Grid.storage_center(other)) <= B.HAUL_RANGE:
			count += 1
	var hint: Label = hud._grey(B.t("Nearby storages · %d") % count)
	hint.tooltip_text = B.t("Idle apprentices fetch surplus within the green circle.")
	hint.mouse_filter = MOUSE_FILTER_PASS
	col.add_child(hint)
	var want: Dictionary = depot.get("want", {})
	if want.is_empty():
		var note: Label = hud._small(B.t("Choose an item below to keep it stocked here."))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(note)
	else:
		var line := _row(4)
		var title_item: Label = hud._group_label(B.t("Item"))
		title_item.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title_item)
		for cell in [[B.t("Stock"), 46], [B.t("Fill to"), Freight.REQUEST_WIDTH + (72 if _wide_requests() else 0)], [B.t("Keep"), Freight.REQUEST_WIDTH], ["", 32]]:
			var heading: Label = hud._group_label(cell[0])
			heading.custom_minimum_size.x = cell[1]
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.add_child(heading)
		col.add_child(line)
		for it in B.ITEMS:
			if want.has(it):
				_request_row(col, it, want[it])
		var help: Label = hud._grey(Freight.request_hint())
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(help)
	col.add_child(HSeparator.new())
	var add: Label = hud._small(B.t("Add a request · surplus in range"))
	add.modulate = GREEN
	add.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(add)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	var catalog: Dictionary = s.item_catalog()
	var tile := _tile_size()
	if tile < 48 and catalog.size() > 21:
		tile = 37
	for group in B.ITEM_GROUPS:
		for it in group[1]:
			if want.has(it) or not catalog.has(it):
				continue
			var item: String = it
			var tip := B.t("Request %s. The number shows the surplus in other storages within %d tiles.") % [B.item_name(item).to_lower(), int(B.HAUL_RANGE)]
			var cell: Button = hud._slot(item, 0, tip, _want.bind(item, B.STACK), tile)
			cell.name = "AddWish_" + item
			grid.add_child(cell)
			available[item] = cell.get_child(0)
	add.visible = not available.is_empty()

func _want(item: String, n: int) -> void:
	hud.main.act("lager_want", [depot.x, depot.y, item, n])

func _wide_requests() -> bool:
	return get_viewport_rect().size.x >= 1600

func _request_row(col: VBoxContainer, item: String, target: int) -> void:
	var row := _row(4)
	col.add_child(row)
	row.add_child(Freight._icon(hud.item_icon(item), 24))
	var label: Label = hud._small(B.item_name(item))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = label.text
	label.mouse_filter = MOUSE_FILTER_PASS
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var amount: Label = hud._small("")
	amount.custom_minimum_size.x = 46
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(amount)
	if _wide_requests():
		_request_button(row, "−", _want.bind(item, maxi(0, target - B.STACK)), B.t("Wish for 20 fewer"))
	row.add_child(Freight.request_picker(hud, depot, item))
	if _wide_requests():
		_request_button(row, "+", _want.bind(item, mini(Grid.storage_slots(depot) * B.STACK, target + B.STACK)), B.t("Wish for 20 more"))
	row.add_child(Freight.request_picker(hud, depot, item, true))
	_request_button(row, "×", _want.bind(item, -1), B.t("Remove the wish"))
	if depot.get("keep", {}).has(item):
		var summary: Label = hud._small(Freight.request_summary(depot, item))
		summary.modulate = GOLD if Freight.Game.haul_limit(depot, item) > depot.keep[item] else GREEN
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(summary)
	var status: RichTextLabel = hud._rich(0)
	status.add_theme_font_size_override("normal_font_size", 13)
	col.add_child(status)
	wishes[item] = {"amount": amount, "status": status}

func _request_button(row: HBoxContainer, caption: String, cb: Callable, tip: String) -> void:
	var button: Button = hud._button(caption, cb, tip)
	button.custom_minimum_size.x = 32
	row.add_child(button)

func _settings(col: VBoxContainer, s) -> void:
	col.add_child(_heading(B.t("Belts"), "transport_link"))
	if depot.has("hub"):
		hud._hub_lanes(col, depot)
	else:
		_output(col)
	_fill_targets(col)
	col.add_child(HSeparator.new())
	col.add_child(_heading(B.t("Delivery rules"), "reglage"))
	col.add_child(Freight.apprentice_editor(hud, depot))
	if s.has_unlock("barare"):
		col.add_child(Freight.terminal_editor(hud, depot))
	col.add_child(Freight.minimum_editor(hud, depot, minimum))
	if s.has_unlock("barare"):
		fleet = hud._column(4 if _tile_size() < 48 else 6)
		fleet.add_child(HSeparator.new())
		fleet.add_child(_heading(B.t("Distribution"), "distribution"))
		col.add_child(fleet)

## Behåll samma knappar och ordning även när ett fordon vänder eller byter last.
func _refresh_traffic(s) -> void:
	var active := 0
	var stopped := 0
	var linked := {}
	for v in s.couriers:
		if not D.serves(v, depot.id):
			continue
		linked[v.id] = true
		if not vehicles.has(v.id):
			vehicles[v.id] = _vehicle_row(v)
		var stop := D.trip_stop(v)
		var here: bool = stop != 0 and (v.home == depot.id or stop == depot.id)
		var stalled: bool = v.state in ["blocked", "lost", "battery", "full"]
		if stalled:
			stopped += 1
		elif here:
			active += 1
		_update_vehicle(s, vehicles[v.id], v, stop, here, stalled)
	for id in vehicles.keys():
		if not linked.has(id):
			var button: Button = vehicles[id].button
			fleet.remove_child(button)
			button.queue_free()
			vehicles.erase(id)
	fleet.visible = not linked.is_empty()
	var summary := B.t("No distribution links") if linked.is_empty() else B.t("Active vehicles  %d/%d") % [active, linked.size()]
	if stopped:
		summary += "  ·  " + B.t("%d stopped") % stopped
	traffic.text = summary
	traffic.modulate = RED if stopped else (GREEN if active else BLUE)

func _vehicle_row(v: Dictionary) -> Dictionary:
	var button: Button = hud._button("", hud.show_distribution.bind(true, depot.id, false, v.id))
	button.name = "Delivery_%d" % v.id
	button.custom_minimum_size.y = 50 if _tile_size() < 48 else 54
	button.add_theme_stylebox_override("normal", hud._flat(Color("14293c"), Color("30485d")))
	fleet.add_child(button)
	var row := _row(8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	var icon: Texture2D = hud.Models.icons.model_icon("supply_" + v.kind, "", 138.0, 96, hud.main.deliveries.preview.bind(v.kind))
	row.add_child(Freight._icon(icon, 36))
	var lines: VBoxContainer = hud._column(0)
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(lines)
	var head := _row()
	var detail := _row(4)
	for line in [head, detail]:
		line.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_child(line)
	head.add_child(Freight._text("%s %d" % [D.label(v.kind), v.id], 14, Color("edf6ff"), true))
	var state := Freight._text("", 14)
	head.add_child(state)
	var route := Freight._text("", 13, BLUE, true)
	detail.add_child(route)
	var item := Freight._icon(null, 18)
	detail.add_child(item)
	var cargo := Freight._text("", 13)
	detail.add_child(cargo)
	row.add_child(Freight._text("›", 22, BLUE))
	return {"button":button, "state":state, "route":route, "item":item, "cargo":cargo}

func _update_vehicle(s, row: Dictionary, v: Dictionary, stop: int, here: bool, stalled: bool) -> void:
	var state := D.state_text(v)
	if v.state == "battery":
		state = B.t("Needs a battery")
	elif stop != 0 and not here and not stalled:
		state = B.t("Serving another stop")
	var other: int = v.home
	if depot.id == v.home:
		other = stop if stop != 0 else v.legs[0].id
	var name_other := D.title(D.depot(s, other))
	var route := "↔ " + name_other
	if here:
		route = (B.t("From %s") if v.to == depot.id else B.t("To %s")) % name_other
	elif depot.id == v.home and v.legs.size() > 1:
		route += "  ·  " + B.t("+%d more") % (v.legs.size() - 1)
	row.route.text = route
	row.state.text = state
	row.state.modulate = RED if stalled else (GREEN if here else BLUE)
	# En bokad returlast är ännu kvar på hyllan. Visa bara verklig last på den här turen.
	var loaded: bool = here and not v.carry.is_empty()
	row.item.visible = loaded
	row.cargo.visible = loaded
	if loaded:
		var it: String = v.carry.keys()[0]
		row.item.texture = hud.item_icon(it)
		var amount := "%d %s" % [v.carry[it], B.item_name(it)]
		if v.carry.size() > 1:
			amount += "  +%d" % (v.carry.size() - 1)
		row.cargo.text = amount
	row.button.tooltip_text = route + "\n" + Delivery.vehicle_info(s, v) + "\n" + B.t("Show route")

func _output(col: VBoxContainer) -> void:
	var links := GridView.inlets(hud.main.world_view.nodes.get(depot.id))
	if links.x:
		var inputs = hud._small(B.t("Belt inputs · %d") % links.x)
		inputs.modulate = Color("7fd4ff")
		col.add_child(inputs)
	var delivery := HBoxContainer.new()
	var direction: String = [B.t("north"), B.t("east"), B.t("south"), B.t("west")][int(depot.rot) % 4]
	var label := Label.new()
	label.text = B.t("Input · point the belt out to unload") if links.y else B.t("Belt output · %s") % direction
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delivery.add_child(label)
	var rate = hud._delivery_rates(int(depot.get("per_min", 0)), func(v): hud.main.act("lager_rate", [depot.x, depot.y, int(v)]))
	rate.tooltip_text = B.t("Run a belt away from the front. Lower the rate to make deliveries last between trips.")
	rate.visible = not links.y
	delivery.add_child(rate)
	col.add_child(delivery)

func _fill_targets(col: VBoxContainer) -> void:
	# Ett eget band får ett snabbval direkt vid första inleveransen.
	# Behåll även tidigare val om spelaren senare drar om banden.
	var rules: Array = depot.get("fill_to", {}).keys()
	if depot.counts.size() == 1:
		var incoming: String = depot.counts.keys()[0]
		if incoming in B.ITEMS and incoming not in rules:
			rules.append(incoming)
	if not rules.is_empty():
		col.add_child(hud._group_label(B.t("Belt input target")))
		for it in rules:
			var row := HBoxContainer.new()
			if depot.get("fill_to", {}).has(it):
				var link = hud._button(B.item_name(it), hud.production_panel.open_base.bind(it), B.t("Steady production"))
				link.icon = hud.item_icon(it)
				link.add_theme_constant_override("icon_max_width", 22)
				link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(link)
			else:
				row.add_child(Freight._icon(hud.item_icon(it), 22))
				var label: Label = hud._small(B.item_name(it))
				label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(label)
			row.add_child(Production.BaseProduction.fill_options(hud, depot, it))
			col.add_child(row)

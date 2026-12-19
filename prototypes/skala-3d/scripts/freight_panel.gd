extends HBoxContainer
## Bibliotekets linjekarta. Bakgrunden återanvänds från världskartan.
## Kontrollerna ligger kvar under färden. Bara mätvärden och fordonslägen ändras.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const F = preload("res://scripts/sim/freight.gd")
const Game = preload("res://scripts/sim/game.gd")
const MINT := Color("58e0c3")
const GOLD := Color("ffb24c")
const LIGHT := Color("e6f3ff")
const BLUE := Color("a6c4d9")
const INK := Color("0d1d2e")

var hud
var line: Dictionary
var members: Array
var canvas := Control.new()
var rate: Label
var carrier_need: Label
var stops := []
var vehicles := []
var stop_points := []
var terrain: ImageTexture
var previous_land: Image
var timer := 0.0
var active := -1
var _config := VBoxContainer.new()
var _scroll: ScrollContainer
var _wide := false

static func title(entry: Dictionary) -> String:
	var name := B.t("Line %d") % entry.id
	for st in entry.route:
		if st.k == "load" and not st.items.is_empty():
			return name + "  ·  " + B.item_name(st.items[0])
	return name

static func _text(caption: String, px := 15, col := LIGHT, expand := false) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

static func _row(gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row

static func _icon(img: Texture2D, px := 32) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(px, px)
	rect.texture = img
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## Snabbval för både terminalens mål och vad lärlingarna ska fylla på.
static func stock_targets(e: Dictionary) -> Array:
	var choices := [0, 1, 2, 4, 5, 8, 10, 12, 15, 20, 30, 40, 50, 60, 80, 100, 120, 150, 160, 200, 300, B.LAGER_CAP]
	if e.has("hub"):
		choices.append_array([500, 600, 800, 1000, 1200, 1500, 1800, B.HUB_CAP])
	return choices

## Samma val i lagerfönstret och på distributionskartan.
const REQUEST_WIDTH := 76

static func request_hint() -> String:
	return B.t("Set Keep below Fill to so the storage can supply others.")

static func request_picker(ui, e: Dictionary, item: String, keep := false) -> OptionButton:
	var goal: int = e.want[item]
	var held: int = e.get("keep", {}).get(item, goal)
	var value := held if keep else goal
	var cap := goal if keep else Grid.storage_slots(e) * B.STACK
	var options := stock_targets(e).filter(func(n): return n <= cap)
	for n in [value, goal, maxi(0, value - B.STACK), mini(cap, value + B.STACK)]:
		if not options.has(n):
			options.append(n)
	options.sort()
	var action := "lager_keep" if keep else "lager_want"
	var pick: OptionButton = ui._options(options.map(func(n): return [n, str(n)]), value,
		func(n): ui.main.act(action, [e.x, e.y, item, n]))
	pick.name = ("Keep_" if keep else "Wish_") + item
	pick.fit_to_longest_item = false
	pick.custom_minimum_size.x = REQUEST_WIDTH
	pick.add_theme_font_size_override("font_size", 14)
	pick.tooltip_text = B.t("Deliveries refill this storage up to the target.")
	if keep:
		pick.tooltip_text = B.t("Fill to 150 and keep 100 to pass on up to 50. Set both numbers equal to protect the full target.")
		pick.disabled = goal == 0
		if held < goal:
			var limit := Game.haul_limit(e, item)
			pick.add_theme_color_override("font_color", GOLD if limit > held else MINT)
			pick.tooltip_text += "\n" + request_summary(e, item)
	return pick

static func request_summary(e: Dictionary, item: String) -> String:
	var limit := Game.haul_limit(e, item)
	if limit > int(e.keep[item]):
		return B.t("Minimum stock or terminal reserve protects %d.") % limit
	return B.t("Can pass on up to %d when refilled.") % (int(e.want[item]) - limit)

## Etiketter ignorerar normalt musen. Ge hela ordet samma hjälp som varuvalet.
static func _help_label(caption: String, tip: String, px := 14, expand := true) -> Label:
	var label := _text(caption, px, BLUE, expand)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.mouse_default_cursor_shape = Control.CURSOR_HELP
	label.tooltip_text = tip
	return label

## De två filtren använder samma varulista och hjälp, men styr olika flöden.
static func _filter_row(ui, caption: String, tip: String, depot_id: int, current: String, cb: Callable, apprentices := false) -> HBoxContainer:
	var row := _row()
	var title := _row(6)
	title.name = "ApprenticeHelp" if apprentices else "TerminalHelp"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = tip
	title.mouse_default_cursor_shape = Control.CURSOR_HELP
	title.add_child(_help_label(caption, tip, 15, false))
	title.add_child(ui.help_card.badge(caption, tip, "%s:%d" % [title.name, depot_id]))
	row.add_child(title)
	var items := [["", B.t("All items")]]
	if apprentices:
		items.append(["off", B.t("No items")])
	var available: Dictionary = ui.main.s.item_catalog()
	for group in B.ITEM_GROUPS:
		for it in group[1]:
			if available.has(it):
				items.append([it, B.item_name(it)])
	var select: OptionButton = ui.product_options(items, current, 2 if apprentices else 1, cb)
	select.name = "ApprenticeFilter" if apprentices else "TerminalFilter"
	select.custom_minimum_size.x = 179
	select.tooltip_text = tip
	if not apprentices:
		select.tooltip_text += "\n" + B.t("Changing the item resets the target and reserve.")
	row.add_child(select)
	return row

static func apprentice_editor(ui, e: Dictionary) -> HBoxContainer:
	var tip := B.t("Choose what apprentices may drop off here, including chores and requests.")
	tip += "\n" + B.t("They can still collect any item. Belts, vehicles and manual transfers are unaffected.")
	return _filter_row(ui, B.t("Apprentices drop off"), tip, e.id, e.get("drop_filter", ""), func(v):
		ui.main.act("lager_filter", [e.x, e.y, v]), true)

## Lägsta saldo finns även innan spelaren har låst upp transportterminalen.
static func minimum_editor(ui, e: Dictionary, labels: Dictionary) -> VBoxContainer:
	var col: VBoxContainer = ui._column(4)
	var header := _row(6)
	var title := B.t("Minimum stock")
	var hint := B.t("Keep at least this many of each item. Belts, purchases, apprentices, research and vehicles only use the surplus. You can still take goods by hand.")
	hint += "\n" + B.t("Use a request to refill the storage. The highest applicable limit wins.")
	header.add_child(_help_label(title, hint, 15, false))
	header.add_child(ui.help_card.badge(title, hint, "Minimum:%d" % e.id))
	var choices := [["", B.t("Protect item…")]]
	var known: Dictionary = ui.main.s.item_catalog()
	var limits: Dictionary = e.get("minimum", {})
	for group in B.ITEM_GROUPS:
		for it in group[1]:
			if known.has(it) and not limits.has(it):
				choices.append([it, B.item_name(it)])
	var add: OptionButton = ui.product_options(choices, "", 1, func(it):
		if it != "":
			ui.main.act("lager_minimum", [e.x, e.y, it, B.STACK]))
	add.name = "AddMinimum"
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.disabled = choices.size() < 2
	add.tooltip_text = hint
	header.add_child(add)
	col.add_child(header)
	for key in limits:
		var item: String = key
		var row := _row(6)
		row.add_child(_icon(ui.item_icon(item), 22))
		row.add_child(_text(B.item_name(item), 15, Color.WHITE, true))
		var values := stock_targets(e)
		if not limits[item] in values:
			values.append(limits[item])
			values.sort()
		var level: OptionButton = ui._options(values.map(func(n): return [n, str(n) if n else B.t("Off")]), limits[item],
			func(n): ui.main.act("lager_minimum", [e.x, e.y, item, n]))
		level.name = "Minimum_" + item
		level.tooltip_text = hint
		row.add_child(level)
		row.add_child(ui._button("×", func(): ui.main.act("lager_minimum", [e.x, e.y, item, 0]), B.t("Remove protection")))
		col.add_child(row)
		labels[item] = ui._small("")
		labels[item].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(labels[item])
	refresh_minimum(e, labels)
	return col

static func refresh_minimum(e: Dictionary, labels: Dictionary) -> void:
	for it in labels:
		var free := Grid.stock_free(e, it)
		var status := B.t("%d above minimum") % free if free else B.t("Minimum reached")
		var limit := Game.haul_limit(e, it)
		if free > 0 and limit >= int(e.inv[it]):
			status += "  ·  " + B.t("Pickup needs more than %d") % limit
		var last: String = e.get("last_draw", {}).get(it, "")
		if last != "":
			status += "  ·  " + B.t("Last withdrawal · %s") % B.t(last)
		labels[it].text = status
		labels[it].modulate = BLUE if free else Color("ffbf76")

## Samma filter och saldon på kartan och direkt i lagerpanelen.
static func terminal_editor(ui, e: Dictionary) -> VBoxContainer:
	var col: VBoxContainer = ui._column(6)
	var rule: Dictionary = e.get("terminal", {"item": "", "goal": 0, "reserve": 0})
	var tip := B.t("Terminal rules apply to this storage on every route.")
	tip += "\n" + B.t("Choose what carriers and automatic trucks may collect and deliver.")
	tip += "\n" + B.t("All items removes the filter, target and reserve.")
	tip += "\n\n" + B.t("The reserve also applies to apprentice deliveries. Belts, builders and manual transfers ignore it.")
	col.add_child(_filter_row(ui, B.t("Terminal"), tip, e.id, rule.item, func(v):
		ui.main.act("set_terminal", [e.x, e.y, v, 0, 0])))
	if rule.item == "":
		return col
	for key in ["goal", "reserve"]:
		var limits := _row()
		var goal: bool = key == "goal"
		limits.name = "TerminalTarget" if goal else "TerminalReserve"
		var values := []
		for val in stock_targets(e):
			if val > 0 and ((goal and val < rule.reserve) or (not goal and rule.goal > 0 and val > rule.goal)):
				continue
			values.append([val, "∞" if goal and val == 0 else str(val)])
		if not values.any(func(v): return v[0] == rule[key]):
			values.append([rule[key], str(rule[key])])
		var pick: OptionButton = ui._options(values, rule[key], func(v):
			ui.main.act("set_terminal", [e.x, e.y, rule.item, v if goal else rule.goal, rule.reserve if goal else v]))
		if goal:
			pick.tooltip_text = B.t("The target limits deliveries. ∞ uses all available space.")
			pick.tooltip_text += "\n" + B.t("Target 100, stock 60 and 20 in transit means 20 more can be sent.")
		else:
			pick.tooltip_text = B.t("Keeps goods for local use. Belts and builders can still take them. Use Minimum stock to protect them too.")
			pick.tooltip_text += "\n" + B.t("With 60 in stock and a reserve of 20, vehicles can collect 40.")
		limits.add_child(_help_label(B.t("Target") if goal else B.t("Transport reserve"), pick.tooltip_text))
		pick.custom_minimum_size.x = 100
		limits.add_child(pick)
		col.add_child(limits)
	return col

var selected_vehicle := 0
func setup(ui, entry: Dictionary, selected := 0) -> void:
	selected_vehicle = selected
	hud = ui
	line = entry
	var s = hud.main.s
	members = s.line_members(line.id)
	var lead = s.carrier_by_id(selected)
	if lead != null and lead in members:
		members.erase(lead)
		members.push_front(lead)
	add_theme_constant_override("separation", 16)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = hud._column(10)
	left.custom_minimum_size.x = 416
	add_child(left)
	var tools := _row()
	var names: Array = s.lines.map(func(l): return [l.id, title(l)])
	var pick: OptionButton = hud._options(names, line.id, func(value): hud.show_lines(value))
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_theme_font_size_override("font_size", 18)
	tools.add_child(pick)
	rate = _text("", 16, MINT)
	rate.tooltip_text = B.t("Items unloaded on this line in the last 60 seconds.")
	rate.mouse_filter = Control.MOUSE_FILTER_PASS
	tools.add_child(rate)
	left.add_child(tools)
	canvas.custom_minimum_size.y = 214
	canvas.clip_contents = true
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.draw.connect(_draw_network)
	canvas.gui_input.connect(_pick)
	canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	left.add_child(canvas)
	var legend := _row(12)
	legend.add_child(_text("●  " + B.t("Pickup"), 14, MINT))
	legend.add_child(_text("●  " + B.t("Drop-off"), 14, GOLD))
	legend.add_child(_text("◆  " + B.t("Vehicle"), 14, LIGHT, true))
	var zoom: Button = hud._button(B.t("Whole world"), func(): _zoom())
	zoom.name = "Zoom"
	legend.name = "Legend"
	legend.add_child(zoom)
	left.add_child(legend)
	var vehicles_row := _row()
	var buy: Button = hud._cta(B.t("Add carrier"), func(): hud.main.act("buy_for_line", [line.id]),
		B.t("Costs %s. The carrier starts driving the route at once.") % B.cost_label(B.CARRIER_COST), true)
	vehicles_row.add_child(buy)
	var truck: Button = hud._cta(B.t("Build box truck"), hud.request_box_truck.bind(line.id),
		B.t("Costs %s. Starts at the first pickup and carries %d stacks.") % [B.cost_label(B.BOX_COST), B.BOX_SLOTS])
	truck.name = "BuildLineTruck"
	truck.icon = hud.vehicle_icon({"box": true})
	truck.add_theme_constant_override("icon_max_width", 28)
	vehicles_row.add_child(truck)
	for button in [buy, truck]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if s.carriers.size() >= B.CARRIER_MAX:
			button.disabled = true
			button.tooltip_text = B.t("At most %d vehicles can run automatically.") % B.CARRIER_MAX
	if not s.has_unlock("lastbil"):
		truck.disabled = true
		truck.tooltip_text = B.t("Research Freight vehicles first (F).")
	hud.payment_tip(buy, B.CARRIER_COST)
	hud.payment_tip(truck, B.BOX_COST)
	left.add_child(vehicles_row)
	if not buy.disabled:
		carrier_need = hud.carrier_need()
		left.add_child(carrier_need)
	var command := _row()
	var change: Button = hud._cta(B.t("Record again"), func(): hud.main.record_line(line.id),
		B.t("Drive the new route in a flatbed or box truck. Carriers switch at the next stop and keep their cargo."))
	change.disabled = hud.main.route_rec != null or members.any(func(c): return c.has("truck"))
	if change.disabled:
		change.tooltip_text = B.t("Park the truck before changing lines.") if hud.main.route_rec == null else B.t("Finish or cancel the recording before getting out.")
	command.add_child(change)
	if members.is_empty():
		command.add_child(hud._button(B.t("Remove"), func(): hud.main.act("delete_line", [line.id])))
	var count := _text(B.t("Vehicles %d/%d") % [s.carriers.size(), B.CARRIER_MAX], 14, BLUE, true)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	command.add_child(count)
	left.add_child(command)
	if s.in_car and Game.is_box(s.bed()) and hud.main.route_rec == null:
		var join: Button = hud._cta(B.t("Start %s on this line") % s.vehicle_name(s.car_no).to_lower(), func(): hud.main.dispatch_truck(line.id),
			B.t("Drive onto the recorded route before starting this truck."))
		join.name = "JoinTruck"
		left.add_child(join)
	_scroll = hud._scroll(402, 260)
	_scroll.size_flags_stretch_ratio = 0.65
	add_child(_scroll)
	var details: VBoxContainer = hud._column(6)
	_scroll.add_child(details)
	if hud.main.route_rec != null:
		var note := _text(B.t("Recording in progress. Close Lines to continue."), 14, GOLD)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(note)
	details.add_child(hud._group_label(B.t("Vehicles on this line")))
	_offer_transfer(details)
	for c in members:
		_vehicle(details, c)
	if members.is_empty():
		details.add_child(_text(B.t("No vehicles assigned"), 15, BLUE))
	details.add_child(hud._group_label(B.t("Stops and stock")))
	for st in line.route:
		if st.k != "go":
			_stop(details, st)
	details.add_child(_config)
	_refresh()

func _zoom() -> void:
	_wide = not _wide
	var b: Button = canvas.get_parent().get_node("Legend/Zoom")
	b.text = B.t("Fit line") if _wide else B.t("Whole world")
	canvas.queue_redraw()

## En ny linje kan ta över ett befintligt fordon utan att spelaren först skrotar det.
func _offer_transfer(box: Control) -> void:
	var choices := [[0, B.t("Move a carrier here…")]]
	for c in hud.main.s.carriers:
		if not c.has("truck") and c.line != line.id:
			var source = hud.main.s.line_by_id(c.line)
			if source != null:
				choices.append([c.id, F.vehicle_name(c) + "  ·  " + title(source)])
	if choices.size() == 1:
		return
	var pick: OptionButton = hud._options(choices, 0, func(id):
		if id != 0:
			var tip := B.t("Move carrier %d to line %d?") % [id, line.id] + "\n" + B.t("Change line at the next stop. The carrier keeps its cargo.")
			hud.ask(tip, B.t("Move here"), hud.main.act.bind("assign_line", [id, line.id])))
	pick.name = "MoveCarrierHere"
	pick.fit_to_longest_item = false
	pick.tooltip_text = B.t("Change line at the next stop. The carrier keeps its cargo.")
	pick.item_selected.connect(func(_i): pick.select(0))
	box.add_child(pick)

func _vehicle(box: Control, c: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud._flat(Color("1d3448"), GOLD if c.id == selected_vehicle else Color("345169"), 11, 9))
	var col: VBoxContainer = hud._column(4)
	panel.add_child(col)
	var row := _row()
	var id: int = c.id
	row.add_child(_text(F.vehicle_name(c), 17))
	var state := _text("", 14, MINT, true)
	row.add_child(state)
	row.add_child(hud._button(B.t("Follow"), func(): hud.main.follow_carrier(id)))
	col.add_child(row)
	var bottom := _row(5)
	var image := _icon(null, 22)
	bottom.add_child(image)
	var load_text := _text("", 14, BLUE, true)
	bottom.add_child(load_text)
	var eta := _text("", 14)
	bottom.add_child(eta)
	col.add_child(bottom)
	var recalc: Button
	if not c.has("truck"):
		row.add_child(hud.scrap_carrier_button(id))
	elif is_same(c.owner, hud.main.s.garage):
		var actions := _row()
		recalc = hud.reroute_button("line", id)
		recalc.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(recalc)
		actions.add_child(hud.park_truck_button(id))
		col.add_child(actions)
	box.add_child(panel)
	vehicles.append({"c": c, "recalc": recalc, "state": state, "load_text": load_text, "image": image, "eta": eta})

func _stop(box: Control, st: Dictionary) -> void:
	var i := stops.size()
	var b: Button = hud._button("", func(): select_stop(i))
	b.custom_minimum_size.y = 53
	b.add_theme_stylebox_override("normal", hud._flat(Color("142739"), Color("30485d")))
	b.tooltip_text = B.t("Open terminal settings") + "  ·  %d, %d" % [st.c.x, st.c.y]
	var row := _row(9)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := MINT if st.k == "load" else GOLD
	row.add_child(_text(str(i + 1), 18, tint))
	var image := _icon(null, 30)
	row.add_child(image)
	var labels: VBoxContainer = hud._column(0)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_child(_text(B.t("Pickup") if st.k == "load" else B.t("Drop-off"), 13, tint))
	var content := _text("", 15, LIGHT, true)
	labels.add_child(content)
	row.add_child(labels)
	var stock := _text("", 15)
	row.add_child(stock)
	row.add_child(_text("›", 22, BLUE))
	b.add_child(row)
	box.add_child(b)
	stops.append({"st": st, "button": b, "image": image, "label": content, "stock": stock})

func select_stop(i: int) -> void:
	active = i if active != i else -1
	for n in stops.size():
		var button: Button = stops[n].button
		button.add_theme_stylebox_override("normal", hud._flat(Color("203c50") if active == n else Color("142739"), MINT if active == n else Color("30485d")))
	for child in _config.get_children():
		_config.remove_child(child)
		child.queue_free()
	if active >= 0:
		var st: Dictionary = stops[active].st
		var e = hud.main.s._depot_at(st.c.x, st.c.y)
		var heading := _row()
		heading.add_child(_text(B.t("Stop %d") % (active + 1) + "   ·   %d, %d" % [st.c.x, st.c.y], 15, GOLD, true))
		heading.add_child(hud._button(B.t("Show"), func(): hud.show_freight_stop(st.c)))
		_config.add_child(heading)
		if e != null:
			_config.add_child(terminal_editor(hud, e))
		else:
			_config.add_child(_text(B.t("Rebuild the storage on this tile."), 14, GOLD))
		_reveal.call_deferred()
	canvas.queue_redraw()

func _reveal() -> void:
	if is_inside_tree():
		_scroll.set_deferred("scroll_vertical", 100000)

func _process(dt: float) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	timer -= dt
	if timer <= 0.0:
		timer = 0.2
		_refresh()

func _refresh() -> void:
	var s = hud.main.s
	if carrier_need != null:
		hud.update_carrier_need(carrier_need)
	rate.text = B.t("%d/min unloaded") % F.rate(line, s.tick_n)
	for stop in stops:
		var st: Dictionary = stop.st
		var e = s._depot_at(st.c.x, st.c.y)
		var rule: Dictionary = e.get("terminal", {}) if e != null else {}
		var it: String = rule.get("item", st.items[0] if st.items.size() == 1 else "")
		stop.image.texture = hud.item_icon(it) if it != "" else hud.ui_icon("vaska")
		stop.label.text = B.item_name(it) if it != "" else Game._items_text(st.items).capitalize()
		var status: String = ""
		var col := LIGHT
		if e == null:
			status = B.t("Missing storage")
			col = Color("ff9181")
		elif it != "" and not F.accepts(st, it):
			status = B.t("Wrong filter")
			col = GOLD
		else:
			var n: int = Game.Grid.inv_total(e) if it == "" else int(e.get("inv", {}).get(it, 0))
			status = str(n)
			if st.k == "unload" and rule.get("goal", 0) > 0:
				status += " / %d" % rule.goal
			elif st.k == "load" and it != "":
				var limit := Game.haul_limit(e, it)
				if limit > 0:
					status += B.t(" · keep %d") % limit
					if n <= limit:
						col = GOLD
		stop.stock.text = status
		stop.stock.add_theme_color_override("font_color", col)
	for rec in vehicles:
		var c: Dictionary = rec.c
		if rec.recalc != null:
			rec.recalc.visible = c.state in ["blocked","detour","go","turning"]
		var to := F.arrival(s, c)
		var waiting: bool = c.state in F.WAIT
		var state: String = hud.main.carrier_status(c)
		rec.state.text = B.t("Switch at stop") if c.get("pending", false) else state.left(1).to_upper() + state.substr(1)
		rec.state.add_theme_color_override("font_color", GOLD if waiting else MINT)
		rec.image.visible = not c.carry.is_empty()
		if rec.image.visible:
			var it: String = c.carry.keys()[0]
			rec.image.texture = hud.item_icon(it)
			rec.load_text.text = "%d %s" % [c.carry[it], B.item_name(it).to_lower()] + ("  +%d" % (c.carry.size() - 1) if c.carry.size() > 1 else "")
		else:
			rec.load_text.text = B.t("The cargo box is empty.") if c.has("truck") else B.t("Empty flatbed")
		var at := ""
		if not to.is_empty() and not c.get("pending", false):
			for i in stops.size():
				if is_same(stops[i].st, to.st) or stops[i].st == to.st:
					at = B.t("Stop %d") % (i + 1)
					break
		if waiting:
			at += "  ·  " + B.t("wait %d s") % maxi(0, (s.tick_n - int(c.get("waiting", s.tick_n))) / B.TPS)
		elif not to.is_empty():
			var secs := ceili(float(to.ticks) / B.TPS)
			at += ("  ·  " if not at.is_empty() else "") + (B.t("in %d s") % secs if secs > 0 else B.t("now"))
		rec.eta.text = at
	hud._map_base_ready(s)
	if terrain == null or not is_same(previous_land, hud._map_base):
		previous_land = hud._map_base
		terrain = ImageTexture.create_from_image(previous_land)
	canvas.queue_redraw()

func _pick(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for i in stop_points.size():
			if stop_points[i].distance_to(ev.position) < 19:
				select_stop(i)
				return
		if stop_points.is_empty():
			_zoom()
			return
		for v in vehicles:
			if v.get("point", Vector2(-40, -40)).distance_to(ev.position) < 15:
				hud.main.follow_carrier(v.c.id)
				return
		_zoom()

## I närbild går det att följa en leverans hela vägen till maskinen.
## Slå bara upp de rutor som faktiskt syns på kartan.
func _draw_industry(origin: Vector2, scale_map: float) -> void:
	if scale_map < 13.0:
		return
	var world = hud.main.s.world
	var lo := Vector2i((-origin / scale_map).floor())
	var hi := Vector2i(((canvas.size - origin) / scale_map).ceil())
	for x in range(lo.x, hi.x):
		var xx := origin.x + x * scale_map
		canvas.draw_line(Vector2(xx, 0), Vector2(xx, canvas.size.y), Color("a6c4d916"))
	for y in range(lo.y, hi.y):
		var yy := origin.y + y * scale_map
		canvas.draw_line(Vector2(0, yy), Vector2(canvas.size.x, yy), Color("a6c4d916"))
		for x in range(lo.x, hi.x):
			var e = world.at(x, y)
			if e == null or x != e.x or y != e.y:
				continue
			var rect := Rect2(origin + Vector2(x, y) * scale_map, Vector2(e.get("w", 1), e.get("h", 1)) * scale_map)
			var center := rect.get_center()
			canvas.draw_rect(rect.grow(-0.5), Color("102132de"))
			if e.kind == "belt":
				var axis := Vector2.UP.rotated(e.rot * PI / 2.0)
				var d := axis * (scale_map * 0.21)
				var v := d.orthogonal()
				canvas.draw_polyline(PackedVector2Array([center - d + v, center + d, center - d - v]), BLUE, 2.0, true)
				continue
			var tex: Texture2D
			if e.kind == "sink" and e.role == "depot":
				tex = hud.item_icon(e.terminal.item) if e.has("terminal") else hud.Models.icons.tool_icon({"kind":"central" if e.has("hub") else "lager"})
			elif e.kind in ["power", "vatska", "drill", "machine", "sorter", "splitter", "rela"]:
				tex = hud.Models.icons.tool_icon(e)
			elif e.kind == "instance":
				tex = hud.Models.icons.tool_icon({"kind":"copy", "level":int(e.get("level", 1))})
			if tex != null:
				var dim := minf(rect.size.x, rect.size.y)
				canvas.draw_texture_rect(tex, Rect2(center - Vector2.ONE * (dim / 2.0), Vector2.ONE * dim), false)

## Låt marken behålla sitt höjd/breddförhållande och centrera vald
## sträcka. Kartan klipper utanför kanten, även på mycket långa linjer.
func _draw_network() -> void:
	if terrain == null or line.is_empty():
		return
	var world := Rect2(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var bounds := Rect2(line.route[0].p, Vector2.ZERO)
	for st in line.route:
		bounds = bounds.expand(st.p)
	var bypasses := []
	for v in vehicles:
		if v.c.has("detour"):
			var bypass := Game.Road.remaining(v.c)
			for p in bypass:
				bounds = bounds.expand(p)
			bypasses.append(bypass)
	var size := canvas.size
	var center := bounds.get_center() if not _wide else world.get_center()
	var fit := bounds.size.max(Vector2(31, 11)) if not _wide else world.size
	var scale_map := minf((size.x - 100) / fit.x, (size.y - 108) / fit.y)
	if _wide:
		scale_map = minf(size.x / fit.x, size.y / fit.y)
	var origin := size * 0.5 - center * scale_map
	for ax in 2:
		var margin := size[ax] - world.size[ax] * scale_map
		var edge := -world.position[ax] * scale_map
		var room := 0.0 if _wide else 14.0
		origin[ax] = edge + margin * 0.5 if margin >= -room * 2.0 else clampf(origin[ax], edge + margin + room, edge - room)
	var bg := Rect2(Vector2.ZERO, size)
	canvas.draw_rect(bg, INK)
	var region := Rect2(origin + world.position * scale_map, world.size * scale_map)
	canvas.draw_texture_rect(terrain, region, false)
	canvas.draw_texture_rect(hud.map_cover(hud.main.s), region, false)
	canvas.draw_rect(bg, Color("0715237a"))
	_draw_industry(origin, scale_map)
	var pts := PackedVector2Array()
	stop_points.clear()
	for st in line.route:
		var pt: Vector2 = origin + st.p * scale_map
		pts.append(pt)
		if st.k != "go":
			stop_points.append(pt)
	if _wide and bounds.size.length() * scale_map < 42:
		var p := origin + bounds.get_center() * scale_map
		canvas.draw_circle(p, 14, INK)
		canvas.draw_circle(p, 9, MINT)
		stop_points.clear()
		return
	if not Game.route_open(line.route):
		pts.append(pts[0])
	canvas.draw_polyline(pts, INK, 9.0, true)
	canvas.draw_polyline(pts, MINT, 3.5, true)
	for i in range(1, pts.size()):
		if pts[i - 1].distance_to(pts[i]) < 88.0:
			continue
		var mid := (pts[i] + pts[i - 1]) * 0.5
		var d := pts[i - 1].direction_to(pts[i])
		var side := d.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array([mid + d*10, mid - d*5 + side*8, mid - d*5 - side*8]), LIGHT)
	for bypass in bypasses:
		var points := PackedVector2Array()
		for q in bypass:
			points.append(origin + q * scale_map)
		canvas.draw_polyline(points, INK, 7.0, true)
		canvas.draw_polyline(points, GOLD, 3.5, true)
	for i in stop_points.size():
		var p: Vector2 = stop_points[i]
		var stop: Dictionary = stops[i]
		var color := MINT if stop.st.k == "load" else GOLD
		if active == i:
			canvas.draw_circle(p, 19.0, LIGHT, false, 2.0, true)
		canvas.draw_circle(p, 17.0, INK, true, -1.0, true)
		canvas.draw_circle(p, 13.0, color, true, -1.0, true)
		canvas.draw_string(ThemeDB.fallback_font, p + Vector2(-13, 5), str(i+1), HORIZONTAL_ALIGNMENT_CENTER, 26, 15, INK)
	for v in vehicles:
		var p: Vector2 = origin + Vector2(v.c.x, v.c.y) * scale_map
		for pt in stop_points:
			if p.distance_to(pt) < 30:
				p.y = pt.y + (32 if pt.y > size.y * 0.5 else -32)
				break
		v.point = p
		if v.c.id == selected_vehicle or v.c.state == "blocked":
			canvas.draw_circle(p, 17.0, Color("ff7764") if v.c.state == "blocked" else GOLD, false, 2.5, true)
		var d := PackedVector2Array([p + Vector2.UP * 12, p + Vector2.RIGHT * 12, p + Vector2.DOWN * 12, p + Vector2.LEFT * 12])
		canvas.draw_colored_polygon(d, GOLD if v.c.has("truck") else LIGHT)
		d.append(d[0])
		canvas.draw_polyline(d, INK, 2.0, true)
		canvas.draw_string(ThemeDB.fallback_font, p + Vector2(-12, 4), str(v.c.get("truck", v.c.id)), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, INK)
	canvas.draw_rect(bg, Color("38546a"), false, 2.0)

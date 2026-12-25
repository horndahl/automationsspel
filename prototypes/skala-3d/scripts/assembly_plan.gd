extends RefCounted
## Planering av navigatorer och materialet som forskningen behöver efter sondordern.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")
const LineTiles = preload("res://scripts/line_tiles.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const ProductionReport = preload("res://scripts/production_report.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")
const ITEMS := ["sondmodul", "navigator"]
const PARTS := B.RECIPES.navigator.inputs
const AMBER := Color("ffc171")
const GREEN := Color("a9d492")

var strip: HBoxContainer
var caption: Label
var counters := {}
var card: PanelContainer
var amounts := {}
var title: Label
var hint: Label
var locate: Button
var dock: Label
var set_rate: Button
var stock: Label
var research: Button
var warehouse: Button
var _stamp := []
var _rows := {}
var _issue := {}
var _stock_stamp := []
var _counts := {}
var _buffer_stamp := []
var _buffer
var _buffers := []

## Följ första hela satsen även när en fabrik är byggd utan separata
## mellanlager. När den första produkten finns handlar nästa mål om takten.
static func _has_unit(s, it: String) -> bool:
	return s.production.has_unit(it) or s.flow_rate(it) > 0 or s.research_stock(it, "slutmontering") > 0

static func _first_set(s, it: String) -> Dictionary:
	# Bara en kopia kan använda sina egna inmatade delar. Summera aldrig
	# halvfärdiga satser från två skilda maskiner till en fiktiv hel sats.
	var recipe: Dictionary = B.RECIPES[it].inputs
	var available := {}
	for raw in recipe:
		available[raw] = s.research_stock(raw) - int(s.workshop.get(raw, 0))
	var best := {}
	var best_score := -1
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		if v == null or not v.card.outputs.any(func(p): return p.item == it and p.rate > 0):
			continue
		if e.flow.status == "work":
			return {"kind":"running", "target":it}
		var loaded := {}
		for p in v.card.inputs:
			if p.item in recipe:
				loaded[p.item] = loaded.get(p.item, 0.0) + e.flow.inbuf.get(p.port, 0.0)
		var score := 0
		for raw in loaded:
			score += mini(maxi(0, recipe[raw] - available[raw]), floori(loaded[raw]))
		if score > best_score:
			best = loaded
			best_score = score
	var parts := {}
	var missing := ""
	for raw in recipe:
		var need: int = recipe[raw]
		var have: int = available[raw] + floori(best.get(raw, 0.0))
		parts[raw] = Vector2i(mini(need, have), need)
		if have < need and missing == "":
			missing = raw
	var tip := B.t("Parts for one %s. Counts your backpack, unprotected storage and parts already fed to one line.") % B.item_name(it).to_lower()
	tip += "\n" + (B.t("Set ready. Open the assembly recipe.") if missing == "" else B.t("Open the recipe for %s.") % B.item_name(missing).to_lower())
	return {"kind":"set", "target":it if missing == "" else missing, "item":it, "parts":parts, "tip":tip}

## Räkna hela lastminuter som kajen redan kan försörja, oavsett
## vilken leverans som kom först. Väntan och avbrott tar inte bort last.
static func cargo_step(s) -> Dictionary:
	var covered := B.LOAD_MINUTES
	for it in B.EXPEDITION:
		covered = mini(covered, int(s.received(it)) / int(B.EXPEDITION[it]))
	var missing := {}
	if covered < B.LOAD_MINUTES:
		for it in B.EXPEDITION:
			var n: int = (covered + 1) * B.EXPEDITION[it] - s.received(it)
			if n > 0:
				missing[it] = n
	return {"kind":"cargo", "target":"cargo", "minute":covered + 1, "missing":missing}

static func lander_project(s) -> String:
	if s.has_unlock("slutmontering"):
		return ""
	for id in ["tryck", "navigator", "slutmontering"]:
		if s.research_is_done(id):
			continue
		var project = B.research_def(id)
		while project.has("needs") and not s.research_is_done(project.needs):
			project = B.research_def(project.needs)
		return project.id
	return ""

var _goal_key := []
var _goal := {}

func milestone(s, order: Dictionary) -> Dictionary:
	if order.kind == "expedition":
		return cargo_step(s)
	if order.item not in ["kretskort", "sondmodul", "manlandare"]:
		return {}
	var key := [s.get_instance_id(), order.item, s.tick_n / (B.TPS / 2), s.world.rev,
		s.item_stamp(), s.store.hash(), s.research_active, s.workshop.hash()]
	if _goal_key != key:
		_goal_key = key
		_goal = _next(s, order.item)
	return _goal

static func _next(s, it: String) -> Dictionary:
	if it == "manlandare" and not s.has_unlock("slutmontering"):
		if s.recipe_known("navigator") and s.recipe_known("tryckkarl") and not _has_unit(s, "navigator"):
			return _first_set(s, "navigator")
		var id := lander_project(s)
		if id == "":
			return {}
		var r = B.research_def(id)
		if not s.research_condition(r):
			return {"kind":"map", "target":r.when, "tip":s.research_block(id)}
		return {"kind":"research", "target":id}
	if s.recipe_known(it) and not _has_unit(s, it):
		return _first_set(s, it)
	return {}

static func navigation_order(s) -> bool:
	var o = s.current_side_order()
	return o != null and o.item == "navigator"

## Exempel med en enda montering. Den uppmätta takten visas separat i planen.
static func first_navigation(s) -> String:
	var per_min: int = 60 * B.RECIPES.navigator.count / B.RECIPES.navigator.seconds
	var ship: int = s.current_side_order().amount
	return B.t("Start assembling navigators. At full speed one assembler makes %d/min. Send %d/min to Bergslaget and save %d/min for research.") % [per_min, ship, per_min - ship]

func build_strip(ui, parent: Control) -> void:
	strip = HBoxContainer.new()
	strip.name = "AssemblyStock"
	strip.visible = false
	parent.add_child(strip)
	caption = ui._small("")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(caption)
	for key in ITEMS:
		var it: String = key
		var b: Button = ui._button("", func():
			ui.show_book(true, it)
			ui.book_details.scroll_vertical = 0)
		b.name = "Plan_" + it
		b.icon = Models.icons.item_icon(it)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_font_size_override("font_size", 14)
		b.custom_minimum_size.x = 88
		strip.add_child(b)
		counters[it] = b

func _stock(s) -> Dictionary:
	var key := [s.get_instance_id(), s.tick_n / (B.TPS / 2), s.world.rev, s.item_stamp(), s.research_active]
	if _stock_stamp != key:
		_stock_stamp = key
		_counts = {}
		for it in ITEMS:
			if s.recipe_known(it):
				_counts[it] = s.research_stock(it, "slutmontering")
	return _counts

func update_strip(s, tight: bool) -> void:
	var nav := navigation_order(s)
	var pending: bool = not s.has_unlock("slutmontering")
	strip.visible = not tight and s.phase == "floor" and ((s.order_idx >= 5 and pending) or nav)
	if not strip.visible:
		return
	var count := _stock(s)
	var cost: Dictionary = s.research_cost("slutmontering")
	var any := false
	caption.text = B.t("For final assembly") if pending else B.t("Navigator line")
	for it in ITEMS:
		var b: Button = counters[it]
		b.visible = count.has(it) and (pending or it == "navigator")
		if b.visible:
			any = true
			b.text = "%d/%d" % [count[it], cost[it]] if pending else B.t("Plan")
			var color := GREEN if count[it] >= cost[it] or not pending else AMBER
			if b.get_theme_color("font_color") != color:
				b.add_theme_color_override("font_color", color)
			b.tooltip_text = B.item_name(it) + " · " + (B.t("Available for research, including parts already delivered. Open the plan.") if pending else B.t("Navigator line"))
	strip.visible = any

## Samma tidsfönster som i T. Räkna bara den version som faktiskt står ute.
## Spara mätningen mellan uppdateringar av receptboken, även när spelet är pausat.
func sample(s) -> Dictionary:
	var key := [s.get_instance_id(), s.production.seconds, s.world.rev, s.side_idx, navigation_order(s)]
	if _stamp == key:
		return _rows
	_stamp = key
	_rows = {}
	var speeds: Dictionary = s.production.rates(60)
	var goal: int = B.SIDE_ORDERS[3].amount if navigation_order(s) else 60 / B.RECIPES.navigator.seconds
	for it in PARTS.keys() + ["navigator"]:
		_rows[it] = {"target":goal * PARTS.get(it, 1), "made":speeds.get(it, Vector3.ZERO).x,
			"capacity":0.0, "best":0.0, "issue":{}, "working":false}
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		for p in v.card.outputs:
			if not _rows.has(p.item):
				continue
			var row: Dictionary = _rows[p.item]
			row.capacity += p.rate
			row.best = maxf(row.best, p.rate)
			var flow: Dictionary = e.flow
			if flow.status == "work":
				row.working = true
			if flow.status == "noel" or (row.issue.is_empty() and flow.status in ["starve", "block"]):
				row.issue = {"id":e.id, "kind":flow.status, "item":flow.reason,
					"x":e.x + e.w * 0.5, "y":e.y + e.h * 0.5}
	return _rows

## Följ monteringen bakåt till den del som hindrar arbetet. En extra
## kopia hjälper först när befintliga linjer kan försörjas.
func diagnose(s) -> Dictionary:
	var rows := sample(s)
	var out: Dictionary = rows.navigator
	var cause: Dictionary = out.issue
	if not cause.is_empty() and cause.kind != "starve":
		return {"item":"navigator", "issue":cause}
	if not cause.is_empty() and rows.has(cause.item):
		var source: Dictionary = rows[cause.item]
		if not source.issue.is_empty() and source.issue.kind in ["starve", "noel"] and source.made < source.target:
			return {"item":cause.item, "issue":source.issue}
		if source.capacity == 0 and s.research_stock(cause.item) == 0:
			return {"item":cause.item, "issue":{}}
		if source.capacity >= source.target or s.research_stock(cause.item) > 0:
			return {"item":"navigator", "issue":cause}
	if out.made >= out.target:
		return {}
	if out.working and cause.is_empty() and out.capacity >= out.target and (s.production.seconds < 60 or not s.production.has_unit("navigator")):
		return {"item":"navigator", "issue":{}, "starting":true}
	var low := ""
	var share := 1.0
	for it in PARTS:
		var row: Dictionary = rows[it]
		if row.made / row.target < share and s.research_stock(it) < row.target:
			share = row.made / row.target
			low = it
	if low == "":
		return {"item":"navigator", "issue":cause}
	return {"item":low, "issue":rows[low].issue}

func advice(s, result: Dictionary) -> String:
	if result.get("starting", false):
		return B.t("Assembly is running. Keep the three inputs supplied while the first navigators come through.")
	if result.is_empty():
		if navigation_order(s) and s.flow_rate("navigator") < _rows.navigator.target:
			return B.t("Production is on target. Check the belt from the navigator line to the dock.")
		if navigation_order(s):
			var surplus: float = _rows.navigator.made - _rows.navigator.target
			if surplus >= 0.1:
				return B.t("You make %s more navigators per minute than the order needs.") % MotorPlan.pace(surplus)
		return B.t("The navigator line is on target.")
	var it: String = result.item
	var product := B.item_name(it)
	var row: Dictionary = _rows[it]
	var t: Dictionary = result.issue
	match t.get("kind", ""):
		"noel": return B.t("%s has no power. Check the poles and generation.") % product
		"starve": return B.t("%s needs %s. Check the incoming belt and supply.") % [product, B.item_name(t.item).to_lower()]
		"block": return B.t("%s cannot leave the container. Check the output belt.") % product
	if row.capacity == 0:
		if it == "navigator" and navigation_order(s) and PARTS.keys().all(func(k): return ProbePlan.available(s, k) >= PARTS[k]):
			return first_navigation(s)
		return B.t("Build a line for %s. You can make the other parts at the same time.") % product.to_lower()
	if row.capacity < row.target:
		return B.t("%s can make %s/min. Improve the drawing or add a copy for %s/min in total at full supply.") % [product, MotorPlan.pace(row.capacity), MotorPlan.pace(row.capacity + row.best)]
	return B.t("%s has capacity for %s/min. Check the belts and power before adding a copy.") % [product, MotorPlan.pace(row.capacity)]

func _show_stop(ui) -> void:
	var main = ui.main
	var e = main.s.world.find_id(_issue.get("id", -1))
	if e == null or e.kind != "instance" or e.flow.status != _issue.kind or e.flow.reason != _issue.item:
		_stamp = []
		refresh(ui)
		return
	ui.expedition_panel.show_stop(e)

## Bara ett lager med belägg för varan och obrutet band till kajen.
## Filtren för terminal och lärlingar styr inte bandet.
static func dock_buffers(s, item: String) -> Array:
	var found := []
	for depot in s.depots():
		if depot.has("hub"):
			continue
		var stock: Dictionary = depot.get("inv", {})
		if not stock.has(item) and (not stock.is_empty() or depot.get("last_draw", {}).get(item) != "Belt"):
			continue
		if feeds_dock(s, depot):
			found.append(depot)
	return found

## Även ett tomt mottagarlager kan ha ett lass på väg mot kajen.
static func feeds_dock(s, depot: Dictionary) -> bool:
	return last_dock_belt(s, depot) != null

static func last_dock_belt(s, depot: Dictionary):
	if depot.has("hub"):
		return null
	var cell := Vector2i(depot.x, depot.y)
	var rot: int = depot.rot
	var belt
	for i in 32:
		cell += Vector2i(Grid.DX[rot], Grid.DY[rot])
		if B.DELIVERY.has_point(cell):
			return belt
		belt = s.world.at(cell.x, cell.y)
		if belt == null or belt.kind != "belt" or (i == 0 and belt.rot != rot) or belt.rot == Grid.opposite(rot):
			return null
		rot = belt.rot
	return null

static func dock_buffer(s, item: String):
	var buffers := dock_buffers(s, item)
	return null if buffers.is_empty() else buffers[0]

func _open_storage(ui) -> void:
	var buffer = dock_buffer(ui.main.s, ui.book_item)
	if buffer != null:
		ui.expedition_panel.show_stop(buffer)
	elif warehouse.text == B.t("Select storage"):
		ui.close_window()
		if ui.main.view == "bench":
			ui.main._leave_bench()
		ui.main.stop_watch()
		ui.main.set_tool({"kind":"lager"})

## Hastighetsknappen gäller ett enda, entydigt utlager. Kontrollera
## bandet och innehållet igen vid klick även om spelet kör i ×4.
static func dedicated_buffer(buffers: Array, item: String):
	if buffers.size() != 1:
		return null
	var items: Dictionary = buffers[0].get("inv", {})
	return buffers[0] if items.size() == 1 and items.get(item, 0) > 0 else null

func _set_rate(ui) -> void:
	var s = ui.main.s
	var item: String = ui.book_item
	var buyer = s.current_order() if item == "sondmodul" else s.current_side_order()
	var e = dedicated_buffer(dock_buffers(s, item), item)
	if e != null and _buffer != null and e.id == _buffer.id and buyer != null and buyer.item == item:
		ui.main.act("lager_rate", [e.x, e.y, int(buyer.amount)])
	_buffer_stamp.clear()
	refresh(ui)

func build(ui, parent: Control, item: String) -> void:
	card = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	card.name = "AssemblyPlan"
	parent.add_child(card)
	var col: VBoxContainer = ui._column(6)
	card.add_child(col)
	amounts.clear()
	if item == "navigator":
		title = ui._group_label("")
		col.add_child(title)
		amounts = LineTiles.build(ui, col, PARTS.keys() + [item], "Assembly_")
		dock = ui._small("")
		dock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(dock)
		hint = ui._small("")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint)
		locate = ui._cta(B.t("Show stop"), _show_stop.bind(ui))
		locate.name = "LocateNavigatorStop"
		locate.icon = ui.ui_icon("karta")
		locate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(locate)
	if not ui.main.s.has_unlock("slutmontering"):
		stock = ui._small("")
		stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stock.name = "ReserveAdvice"
		col.add_child(stock)
		var actions := HBoxContainer.new()
		col.add_child(actions)
		warehouse = ui._button(B.t("Select storage"), _open_storage.bind(ui))
		warehouse.custom_minimum_size.x = 142
		warehouse.name = "SelectBuffer"
		warehouse.icon = Models.icons.tool_icon({"kind":"lager"})
		warehouse.expand_icon = true
		warehouse.add_theme_constant_override("icon_max_width", 22)
		actions.add_child(warehouse)
		set_rate = ui._button("", _set_rate.bind(ui))
		set_rate.name = "SetDockRate"
		set_rate.icon = ui.ui_icon("lager")
		actions.add_child(set_rate)
		research = ui._button(B.t("Final assembly") + "  ·  F", ui._focus_research.bind("slutmontering"))
		research.icon = ui.ui_icon("forskning")
		actions.add_child(research)
	refresh(ui)

func refresh(ui) -> void:
	var s = ui.main.s
	if not amounts.is_empty():
		var result := diagnose(s)
		var scope := B.t("Bergslaget") if navigation_order(s) else B.t("Full speed")
		var period := B.t("Made / target per min  ·  Last %d s") % mini(s.production.seconds, 60) if s.production.seconds else B.t("Target per minute · waiting for readings")
		title.text = scope.to_upper() + "  ·  " + period
		for it in amounts:
			var row: Dictionary = _rows[it]
			var value := "%s/%d" % [MotorPlan.pace(row.made), row.target] if s.production.seconds else "%d/min" % row.target
			LineTiles.update(amounts[it], value, B.t("On hand %d") % ProbePlan.available(s, it), row.made, row.target, s.production.seconds > 0)
		dock.visible = navigation_order(s)
		if dock.visible:
			var goal = s.current_side_order()
			var left := ceili(float(goal.minutes * B.TICKS_PER_MIN - s.side_hold) / B.TPS)
			dock.text = B.t("Bergslaget · %d/%d per min at the dock · %s left") % [s.flow_rate("navigator"), goal.amount, ProductionReport.duration(left)]
			if not s.has_unlock("slutmontering"):
				dock.text += "  ·  " + B.t("Deliveries do not count towards research.")
		hint.text = advice(s, result)
		_issue = result.get("issue", {})
		locate.visible = not _issue.is_empty()
	if s.has_unlock("slutmontering"):
		return
	var count := _stock(s)
	var cost: Dictionary = s.research_cost("slutmontering")
	var parts := []
	var item: String = ui.book_item
	var buyer = s.current_order() if item == "sondmodul" else s.current_side_order()
	var tip := B.t("Keep parts for research in storage or take them to the workshop before they reach the dock.")
	var key := [s.get_instance_id(), item, s.tick_n / B.TPS, s.world.rev]
	if key != _buffer_stamp:
		_buffer_stamp = key
		_buffers = dock_buffers(s, item)
		_buffer = null if _buffers.is_empty() else _buffers[0]
	set_rate.visible = false
	warehouse.text = B.t("Show storage") if _buffer != null else B.t("Select storage")
	for it in count:
		var label := "%s %d/%d" % [B.item_name(it), count[it], cost[it]]
		if it == item and _buffer != null and buyer != null and buyer.item == it:
			var at_dock := 0
			for depot in _buffers:
				at_dock += Grid.stock_free(depot, it)
			if at_dock > 0:
				label += " " + B.t("(%d in dock storage)") % at_dock
		parts.append(label)
	if buyer != null and buyer.item == item:
		if _buffer != null and _buffer.get("per_min", 0) == buyer.amount:
			tip = B.t("Storage output is set to %d/min. Leave the surplus there for research.") % buyer.amount
		else:
			if dedicated_buffer(_buffers, item) != null and buyer.amount in B.DEPOT_RATES:
				set_rate.visible = true
				set_rate.text = B.t("Set to %d/min") % buyer.amount
				set_rate.tooltip_text = B.t("Set storage output to %d/min.") % buyer.amount + "  (%d, %d)" % [_buffer.x, _buffer.y]
			tip = B.t("Set storage output to %d/min before the dock to keep surplus items.") % buyer.amount if s.has_unlock("lager") else B.t("Research Storage (F) to keep the surplus before the dock.")
	elif _buffer != null and count.get(item, 0) < cost[item]:
		tip = B.t("The dock is not requesting this item. Collect the next batch at the storage for research.")
	stock.text = B.t("For final assembly") + "  ·  " + "   ·   ".join(parts) + "\n" + tip
	stock.tooltip_text = B.t("Available for research, including parts already delivered. Open the plan.")
	warehouse.visible = s.has_unlock("lager")

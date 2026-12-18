extends PanelContainer
## Lokala råd i orderpanelen. Läser samma uppgifter som forskningen och
## lastkajen. Knapparna öppnar en vy, de betalar eller bygger aldrig något.
const B = preload("res://scripts/sim/balance.gd")
const Trial = preload("res://scripts/sim/prototype.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")

var hud
var action: Button
var dismiss: Button
var message: Label
var tip := {}
var _stamp := []

func setup(view) -> void:
	hud = view
	add_theme_stylebox_override("panel", hud._flat(Color("143442"), Color("31646e"), 9, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	add_child(row)
	var face := Control.new()
	face.custom_minimum_size = Vector2(40, 42)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(_portrait.bind(face))
	row.add_child(face)
	var body: VBoxContainer = hud._column(3)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	body.add_child(head)
	var title: Label = hud._group_label(B.t("Advisor"))
	title.add_theme_color_override("font_color", Color("70ebcd"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	action = hud._button("", _open)
	action.icon = hud.ui_icon("hoger")
	action.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action.add_theme_font_size_override("font_size", 13)
	action.add_theme_constant_override("icon_max_width", 14)
	action.add_theme_stylebox_override("normal", hud._flat(Color("224655"), Color("396274"), 7, 3))
	head.add_child(action)
	dismiss = hud._button("", _disable, B.t("Turn off the advisor. Turn it back on in Settings."))
	dismiss.flat = true
	dismiss.icon = hud.ui_icon("stang")
	dismiss.add_theme_constant_override("icon_max_width", 12)
	dismiss.add_theme_color_override("icon_normal_color", Color("a8c6ce"))
	head.add_child(dismiss)
	message = hud._small("")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(message)
	hide()

# En liten verkstadsrobot. Ritas bara när kortet behöver ritas om.
static func _portrait(c: Control) -> void:
	var orange := Color("ff9c36")
	var visor := Color("0a1a2c")
	c.draw_circle(Vector2(20, 23), 19, Color("0c2434"), true, -1, true)
	c.draw_line(Vector2(21, 12), Vector2(25, 4), Color("a7c7cf"), 2, true)
	c.draw_circle(Vector2(25, 4), 3.2, orange, true, -1, true)
	c.draw_circle(Vector2(24, 3), 1.2, Color("fff5bf"), true, -1, true)
	for x in [5, 35]:
		c.draw_circle(Vector2(x, 24), 4.5, orange, true, -1, true)
	var shell := StyleBoxFlat.new()
	shell.set_corner_radius_all(10)
	shell.bg_color = Color("bed5e2")
	c.draw_style_box(shell, Rect2(4, 10, 32, 27))
	shell.bg_color = Color("f1f8fb")
	c.draw_style_box(shell, Rect2(4, 10, 32, 24))
	shell.set_corner_radius_all(8)
	shell.bg_color = visor
	c.draw_style_box(shell, Rect2(7, 14, 26, 18))
	for x in [14, 26]:
		c.draw_line(Vector2(x, 19), Vector2(x, 24), Color("70ffdd"), 3, true)
	c.draw_arc(Vector2(20, 23), 4, 0.7, 2.44, 10, Color("70ffdd"), 1.6, true)

func _disable() -> void:
	hud.main.set_advisor(false)
	hud.push_message(B.t("Advisor off. You can turn it back on in Esc → Settings."))

func _open() -> void:
	var main = hud.main
	match tip.get("action", ""):
		"Map":
			hud.map_vehicle = 0
			hud.map_panel.hub_id = 0
			hud.map_focus = null
			hud.map_item = ""
			hud.show_map(true)
			hud.map_zoom = main.s.exploration.fits_near(main.s.player, hud.MAP_NEAR)
			hud.map_panel.highlight_ore(tip.target)
		"Find bench": main.guide_to_bench()
		"Workbench":
			if main.view != "bench" and main.s.near_workbench():
				main.toggle_bench()
		"Show stop":
			if main.s.phase != "bench":
				return
			if main.view != "bench" and main.s.near_workbench():
				main.toggle_bench()
			if main.view == "bench":
				var next := _garage(main.s, main.view)
				if next.has("gap"):
					main.rot = next.gap.rot
					main.set_tool({"kind":"belt"})
					hud.flow_overlay.show_bench_gap(next.gap, next.target)
		"Library":
			hud.lib_tab = "container"
			hud.show_library(true)
		"Research": hud._focus_research(tip.target)
		"Recipes": hud.show_book(true, tip.target)
		"Expedition": hud.show_expedition(true)
		"Production": hud.show_production(true)

func refresh() -> void:
	var main = hud.main
	if not main.advisor_on or hud.streamlined() or main.selected_robot >= 0 or main.selected_carrier >= 0:
		hide()
		return
	var s = main.s
	# Högst två avläsningar i sekunden vid normal fart, även med många lager.
	var key := [s.get_instance_id(), s.tick_n / (B.TPS / 2), main.view, s.phase, s.order_idx,
		s.research_active, s.free_copies, s.bench.editing, s.bench.level, s.order_count, s.bench.grid.rev]
	if key != _stamp:
		_stamp = key
		var next := suggest(s, main.view, hud.motor_plan)
		if next != tip:
			tip = next
			message.text = tip.get("text", "")
			action.text = B.t(tip.action) if tip.get("action", "") != "" else ""
			# Reservera plats även för pilen och den bredare ramen vid hovring.
			action.custom_minimum_size.x = ceilf(action.get_theme_font("font").get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 52
	# Kretskort och sondmoduler har redan en klickbar rad med material och takt.
	action.visible = action.text != "" and (hud.step_target == "" or hud.step_target != tip.target or tip.action == "Show stop")
	visible = not tip.is_empty()

static func _tip(text: String, link := "", target := "") -> Dictionary:
	return {"text": text, "action": link, "target": target}

static func suggest(s, view: String, motors: MotorPlan = null) -> Dictionary:
	if s.phase == "bench":
		return _garage(s, view)
	if view == "bench":
		if s.bench_level() >= 2:
			return _tip(B.t("Place containers inside the hall. Connect the ports at the edge, then seal the hall."))
		if s.bench.editing != null:
			return _tip(B.t("Seal again to preview your changes. You can update the copies or keep a separate design."))
		return _tip(B.t("Build a line from input to output. Seal it to add a reusable container to your library."))
	if Trial.Field.active(s):
		if s.in_car and s.has_truck():
			return _tip(B.t("The sample rack feeds the test refinery. Set aside a 3×3 space near water and 40 kW of power."), "Research", "aluminium")
		return _tip(Trial.Field.guidance(s), "Research", "aluminium")
	for project in s.trials:
		if s.trials[project].unit < 0:
			return _tip(B.t("%s is ready to test. Place the prototype in your factory.") % B.t(B.research_def(project).name), "Research", project)
	for project in s.trials:
		var message := Trial.guidance(s, project)
		return _tip(B.t(B.research_def(project).name) + " · " + Trial.progress(project, s.trials[project]) + "\n" + message, "Research", project)
	var order = s.current_order()
	if order == null:
		if not s.first_landing.is_empty() or s.flight != null:
			return {}
		return _tip(B.t("Your lander is ready. Choose a plate line and an apprentice for a trial run."), "Expedition", "moon")
	if order.kind == "expedition":
		return _expedition(s)
	if order.item == "motor" and s.containers().is_empty() and not s.library.is_empty():
		if s.free_copies > 0:
			return _tip(B.t("Place your free container near the drills. Feed the inputs by belt and connect wind power."), "Library")
		return _tip(B.t("Choose a container from your library. Connect the green output to the dock by belt."), "Library")
	if s.research_active != "" and s.research_waiting():
		return _project(s, s.research_active)
	if s.flow_hold > 0:
		return _tip(B.t("The dock is on pace. Keep this line running until the timer finishes."), "Production")
	match order.item:
		"motor":
			if s.power_nets.is_empty() and not s.containers().is_empty():
				return _tip(B.t("Start with two free turbines and five poles. Place turbines 8 tiles apart and connect the drills and container."))
			if not s.first_motor_docked and s.containers().size() == 1:
				for stop in s.troubles():
					if stop.what == "instance" and stop.kind == "starve" and stop.item in ["metall", "koppar"]:
						var ore := B.item_name(stop.item).to_lower()
						return _tip(B.t("The container needs %s. Connect a powered drill to the matching input by belt.") % ore, "Map", stop.item)
			for id in ["bro", "lager"]:
				if not s.research_is_done(id):
					return _project(s, id)
			if not s.has_unlock("vind") and s.power_kit.get("vind", 0) == 0:
				var power: Dictionary = s.power_summary()
				if power.short_grids > 0 or power.dark > 0:
					return _tip(B.t("Research Wind power for more turbines or feed a wood boiler for 80 kW."), "Research", "vind")
			var plan := motors if motors != null else MotorPlan.new()
			return _tip(MotorPlan.advice(plan.sample(s)), "Recipes", "motor")
		"kretskort":
			if not s.research_is_done("ugn"):
				return _project(s, "ugn")
			return _tip(B.t("Try a new container on the drawing board (Tab). Connect a furnace and wire to a circuit board assembler."), "Recipes", order.item)
		"sondmodul":
			var id := ProbePlan.next_project(s)
			if id != "":
				return _project(s, id)
			return _tip(B.t("Each probe needs two servos. Use the servo pair recipe or add a second line."), "Recipes", order.item)
		"manlandare":
			for id in ["tryck", "navigator", "slutmontering"]:
				if not s.research_is_done(id):
					return _project(s, id)
			return _tip(B.t("Choose New hall on the drawing board (Tab). Supply Final assembly with modules, navigators and frames."), "Recipes", order.item)
	return {}

## Följ varans faktiska väg. Endast en säker träff får en klickbar
## bandmarkering. Spelaren sköter själva ändringen och kan ångra den.
static func _connection(s, item: String, product: String, end: String) -> Dictionary:
	var path: Dictionary = s.bench.grid.bench_route(item, s.bench.frame, product)
	if path.connected:
		return {}
	var goods := B.item_name(item)
	var text := B.t("Lead %s to %s by belt.") % [goods.to_lower(), end]
	if path.bypass:
		text = B.t("%s goes to Stores. Turn the belt towards %s.") % [goods, end]
	elif path.gap.get("turn", false):
		text = B.t("Turn the belt carrying %s towards %s.") % [goods.to_lower(), end]
	elif not path.gap.is_empty():
		text = B.t("Extend the %s belt towards %s.") % [goods.to_lower(), end]
	if path.gap.is_empty():
		return _tip(text, "Recipes", product if product != "" else item)
	var tip := _tip(text, "Show stop", item)
	tip.gap = path.gap
	return tip

static func _garage(s, view: String) -> Dictionary:
	var at_bench := view == "bench"
	var home := "Workbench" if s.near_workbench() else "Find bench"
	if s.has_unlock("floor"):
		var gap: Dictionary = s.bench.grid.output_gap("motor", s.bench.frame)
		if not gap.is_empty():
			var tip := _tip(B.t("%d motors complete. Connect the assembler to Stores with a belt before sealing.") % B.ORDERS[2].amount, "Show stop" if at_bench or s.near_workbench() else home, "motor")
			tip.gap = gap
			return tip
		if at_bench:
			return _tip(B.t("Select Seal the bench to turn the whole line into a container. Your first copy is free."))
		return _tip(B.t("Open the workbench in the garage (E). Choose Seal the bench to make your first container."), home)
	var stock := {}
	var machines := {}
	for e in s.bench.grid.entities:
		var cargo := Grid.contents(e)
		for item in cargo:
			stock[item] = stock.get(item, 0) + cargo[item]
		if e.kind == "machine" and e.recipe != null:
			machines[B.RECIPES[e.recipe].output] = true
	var o = s.current_order()
	var remaining: int = maxi(0, o.amount - s.order_count - int(stock.get(o.item, 0)))
	if o.item == "motor" and not machines.has("motor"):
		if not at_bench:
			return _tip(B.t("Open the workbench and add an assembler. Send its motors to Stores."), home)
		return _tip(B.t("Make room for a 2×2 assembler. Right-click to remove belts. Feed it from the press and wire drawer."), "Recipes", "motor")
	var parts := ["plat", "trad"] if o.item == "motor" else [o.item]
	var shortages := {}
	var refill := ""
	for part in parts:
		var recipe: Dictionary = B.RECIPES[part]
		var ore: String = recipe.inputs.keys()[0]
		var machine := B.t("Press") if part == "plat" else B.t("Wire drawer")
		if not machines.has(part):
			return _tip(B.t("Add a machine for %s at the workbench.") % B.item_name(part).to_lower(), "Recipes" if at_bench else home, part)
		if at_bench:
			var feed := _connection(s, ore, part, machine)
			if not feed.is_empty():
				return feed
			var out := _connection(s, part, "motor" if o.item == "motor" else "", B.t("Assembler") if o.item == "motor" else B.t("Stores"))
			if not out.is_empty():
				return out
		# Delarna i en pågående körning ingår i Grid.contents. Plåt och tråd
		# i ryggsäcken kan inte matas baklänges genom malmluckorna.
		var count: int = remaining
		if o.item == "motor":
			count = maxi(0, remaining * B.RECIPES.motor.inputs[part] - int(stock.get(part, 0)))
		var need := ceili(count / float(recipe.count)) * int(recipe.inputs[ore]) - int(stock.get(ore, 0))
		var carried := int(s.store.get(ore, 0))
		if need > carried:
			shortages[ore] = need - carried
		elif need > 0 and refill.is_empty():
			refill = ore
	if at_bench and o.item == "motor":
		var output := _connection(s, "motor", "", B.t("Stores"))
		if not output.is_empty():
			return output
	if not shortages.is_empty():
		var ore: String = shortages.keys()[0]
		var needed: int = shortages[ore]
		if o.item == "motor":
			var missing := PackedStringArray()
			for it in shortages:
				missing.append("%d %s" % [shortages[it], B.item_name(it).to_lower()])
			return _tip(B.t("Still needed for the motors · %s. Mine the ore and fill the hatches.") % " + ".join(missing), "Map", ore)
		if not at_bench and needed == ceili(o.amount / float(B.RECIPES[o.item].count)):
			if ore == "metall":
				return _tip(B.t("Hold the left mouse button on metal ore to mine 10 metal. The map highlights the deposits."), "Map", ore)
			return _tip(B.t("Mine 15 copper for 30 wire. Take it back to the workbench in the garage."), "Map", ore)
		return _tip(B.t("Mine %d more %s. Load the hatch at the workbench in the garage.") % [needed, B.item_name(ore).to_lower()], "Map", ore)
	if not refill.is_empty():
		if not at_bench:
			return _tip(B.t("Take your ore to the garage. Press E beside the workbench to open it."), home)
		if o.item == "plat":
			return _tip(B.t("Click the metal hatch. The press is already connected to Stores."), "Recipes", o.item)
		return _tip(B.t("Choose tool 1 and click the %s hatch to load ore from your backpack.") % B.item_name(refill).to_lower(), "Recipes", o.item)
	return _tip(B.t("The bench has enough material. %s counts when it reaches Stores.") % B.item_name(o.item), "Recipes", o.item)

# Följ trädets egna krav i stället för att föreslå ett låst slutprojekt.
static func _project(s, id: String) -> Dictionary:
	var r = B.research_def(id)
	while r.has("needs") and not s.research_is_done(r.needs):
		r = B.research_def(r.needs)
	var state: String = s.research_state(r.id)
	var project := B.t(r.name)
	if state == "locked":
		if r.get("when", "") in B.RAW:
			return _tip(s.research_block(r.id), "Map", r.when)
		return _tip(s.research_block(r.id))
	if state == "queued":
		return _tip(B.t("%s is already queued. Check its materials before it starts.") % project, "Research", r.id)
	if state == "active":
		# Tipsa först om det spelaren redan kan lämna. Räkna av bokade hämtningar.
		var first := ""
		for it in r.cost:
			var need: int = s.workshop_missing(it)
			if need <= 0 or (s.workshop_haul and s.haul_incoming(s.workbench(), it) >= need):
				continue
			if int(s.store.get(it, 0)) > 0:
				return _tip(B.t("%s · You have %d of the %d still needed for %s. Deliver at the garage (F).") % [B.item_name(it), mini(need, s.store[it]), need, project], "Research", r.id)
			if first.is_empty():
				first = it
		if first != "":
			return _tip(B.t("The workshop needs %d more %s for %s. Deliver at the garage (F) or by belt.") % [s.workshop_missing(first), B.item_name(first).to_lower(), project], "Research", r.id)
		if s.workshop_needs_parts():
			return _tip(B.t("Apprentices are fetching the remaining parts for %s.") % project, "Research", r.id)
		return _tip(B.t("%s is underway. You have all the materials it needs.") % project, "Research", r.id)
	var cost: Dictionary = s.research_cost(r.id)
	for it in cost:
		var n: int = s.research_stock(it, r.id)
		if n < cost[it]:
			return _tip(B.t("%s %d/%d for %s. Start the project and supply the workshop at the garage.") % [B.item_name(it), n, cost[it], project], "Research", r.id)
	if s.research_active != "":
		return _tip(B.t("You can queue %s while your current project runs.") % project, "Research", r.id)
	match r.id:
		"bro": return _tip(B.t("Research Belt bridge to cross two belts and open the way to Storage."), "Research", r.id)
		"lager": return _tip(B.t("Research Storage to save materials for new projects before they reach the dock."), "Research", r.id)
		"ugn": return _tip(B.t("Research Furnace to make wafers and unlock circuit boards."), "Research", r.id)
	return _tip(B.t("You have everything for %s. Open Research to start the project.") % project, "Research", r.id)

static func _expedition(s) -> Dictionary:
	var it: String = s.waiting_for()
	if it == "":
		return _tip(B.t("All three supplies are available. Check the queues to see how long they will last."), "Expedition")
	var project: String = {"drivcell": "vatskor", "kraftmodul": "batteri"}.get(it, "")
	if project != "" and not s.research_is_done(project) and s.depots_with(it).is_empty():
		return _project(s, project)
	if it == "is" and s.received(it) == 0 and s.depots_with(it).is_empty():
		if s.exploration.known(B.ICE_FIELD):
			return _tip(B.t("Ice discovered. Power a drill, fill a storage and haul the ice to a storage belted to the dock."), "Expedition" if s.player.distance_to(B.ICE_FIELD) <= B.SNOW_R else "Map", it)
		return _tip(B.t("Find ice north of the garage. Connect the ice field to the dock to start loading."), "Map", it)
	return _tip(B.t("%s %d/%d at the dock. Open Expedition to find the missing delivery.") % [B.item_name(it), s.received(it), s.payload_goal(it)], "Expedition")

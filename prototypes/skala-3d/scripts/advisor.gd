extends VBoxContainer
## Råd i fabrikens övre ruta. Läser samma uppgifter som forskningen och
## lastkajen. Knapparna öppnar en vy, de betalar eller bygger aldrig något.
const B = preload("res://scripts/sim/balance.gd")
const Industry = preload("res://scripts/sim/industry.gd")
const ProductionReport = preload("res://scripts/production_report.gd")
const Trial = preload("res://scripts/sim/prototype.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")
const AssemblyPlan = preload("res://scripts/assembly_plan.gd")
const FuelPlan = preload("res://scripts/fuel_plan.gd")
const FrostPlan = preload("res://scripts/frost_plan.gd")
const AluminiumPlan = preload("res://scripts/aluminium_plan.gd")
const ChargePlan = preload("res://scripts/charge_plan.gd")
const OpticsPlan = preload("res://scripts/optics_plan.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")

var hud
var action: Button
var dismiss: Button
var later: Button
var _quiet := []
var _muted := false
var message: Label
var heading: Button
var face: Control
var extras: VBoxContainer
var folded := false
var _fold_chosen := false
var research_link: Button
var more: Button
var van_link: Button
var apprentice_link: Button
var projects := []
var project_id := ""
var tip := {}
var _stamp := []

func setup(view) -> void:
	hud = view
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	add_child(row)
	face = Control.new()
	face.custom_minimum_size = Vector2(40, 42)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(_portrait.bind(face))
	row.add_child(face)
	var body: VBoxContainer = hud._column(3)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	body.add_child(head)
	heading = hud._button("", _toggle_fold)
	heading.flat = true
	heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.add_theme_font_size_override("font_size", 13)
	heading.add_theme_stylebox_override("normal", hud._flat(Color.TRANSPARENT, Color.TRANSPARENT, 0, 3))
	heading.add_theme_stylebox_override("hover", hud._flat(Color("224655"), Color.TRANSPARENT, 0, 3))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_update_heading()
	head.add_child(heading)
	action = hud._button("", _open)
	action.icon = hud.ui_icon("hoger")
	action.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action.add_theme_font_size_override("font_size", 13)
	action.add_theme_constant_override("icon_max_width", 14)
	action.add_theme_stylebox_override("normal", hud._flat(Color("224655"), Color("396274"), 7, 3))
	head.add_child(action)
	later = hud._button("", _toggle_tip)
	later.name = "AdvisorLater"
	later.hide()
	later.flat = true
	later.add_theme_font_size_override("font_size", 13)
	later.add_theme_constant_override("icon_max_width", 14)
	later.add_theme_color_override("icon_normal_color", Color("b7d0de"))
	head.add_child(later)
	dismiss = hud._button("", _disable, B.t("Turn off the advisor. Turn it back on in Settings."))
	dismiss.flat = true
	dismiss.icon = hud.ui_icon("stang")
	dismiss.add_theme_constant_override("icon_max_width", 12)
	dismiss.add_theme_color_override("icon_normal_color", Color("a8c6ce"))
	head.add_child(dismiss)
	message = hud._small("")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(message)
	extras = hud._column(4)
	add_child(extras)
	var options := HBoxContainer.new()
	extras.add_child(options)
	research_link = _extra("forskning", func(): hud._focus_research(project_id))
	options.add_child(research_link)
	more = hud._top("", "hoger", _next_project, B.t("Next project you can supply"))
	more.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	more.add_theme_font_size_override("font_size", 12)
	options.add_child(more)
	van_link = _extra("bil", hud.show_pack)
	extras.add_child(van_link)
	apprentice_link = _extra("larlingar", _open_apprentice)
	extras.add_child(apprentice_link)
	hide()

func _update_heading() -> void:
	var parallel: bool = not folded and tip.get("parallel", false)
	heading.text = (B.t("In the meantime") if parallel else B.t("Advisor")).to_upper() + ("  ▾" if folded else "  ▴")
	heading.tooltip_text = B.t("Expand advisor") if folded else B.t("Collapse advisor")
	heading.add_theme_color_override("font_color", Color("b4de92") if parallel else Color("70ebcd"))

func _toggle_fold() -> void:
	_fold_chosen = true
	_set_folded(not folded)

## När höjden är knapp får kunderna förtur tills spelaren har valt själv.
func fit_space(short: bool) -> void:
	if not _fold_chosen:
		_set_folded(short)

func _set_folded(value: bool) -> void:
	if folded == value:
		return
	folded = value
	face.custom_minimum_size = Vector2(30, 32) if folded else Vector2(40, 42)
	_update_heading()
	_update_body()

func _update_body() -> void:
	later.visible = not folded and not tip.is_empty()
	message.visible = not folded and not _muted and not tip.is_empty()
	extras.visible = not folded and (research_link.visible or van_link.visible or apprentice_link.visible)

## Ett val under motorbeställningen. Förslag om el och stopp får behålla huvudraden.
static func apprentice_tip(s) -> Dictionary:
	if s.order_idx not in [3, 4] or s.phase != "floor" or s.in_car or s.first_steps.has("taught") or not s.chores.is_empty():
		return {}
	if not s.has_unlock("robot"):
		if not s.first_steps.has("motor") or not s.has_unlock("lager") or s.research_active != "" or s.research_state("robot") != "open":
			return {}
		var price: Dictionary = s.research_cost("robot")
		# Låt den första uppsättningen motorer räcka till fler vindkraftverk.
		if not s.has_unlock("vind") and s.research_stock("motor") < price.motor + s.research_cost("vind").motor:
			return {}
		for it in price:
			if s.research_stock(it) < price[it]:
				return {}
		return {"action":"research", "text":B.t("Research Apprentice. Show it how to mine and unload while the motors build up.")}
	if s.robots.is_empty():
		if s.can_pay(B.ROBOT_COST):
			return {"action":"place", "text":B.t("Choose Apprentice and place it near ore. You can teach it a chore.")}
		return {}
	for r in s.robots:
		if r.state == "idle" and r.chore == "":
			return {"action":"watch", "robot":r.id, "text":B.t("Find apprentice %d. Choose Show a chore to teach it by example.") % r.id}
	return {}

func _open_apprentice() -> void:
	var main = hud.main
	if main.view != "floor" or main.is_remote() or main.teach != null:
		return
	var next := apprentice_tip(main.s)
	match next.get("action", ""):
		"research": hud._focus_research("robot")
		"place": main.set_tool({"kind":"robot"})
		"watch": main.watch(next.robot)

func _extra(icon: String, cb: Callable) -> Button:
	var btn: Button = hud._top("", icon, cb)
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_constant_override("icon_max_width", 22)
	btn.add_theme_stylebox_override("normal", hud._flat(Color("204552"), Color("31646e"), 7, 4))
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.hide()
	return btn

func _next_project() -> void:
	if not projects.is_empty():
		project_id = projects[(projects.find(project_id) + 1) % projects.size()]
		_show_project()

func _show_project() -> void:
	more.visible = projects.size() > 1
	research_link.get_parent().visible = not projects.is_empty()
	research_link.visible = not projects.is_empty()
	if projects.is_empty():
		return
	var project := B.t(B.research_def(project_id).name)
	research_link.text = (B.t("%s · Your backpack covers the rest. Deliver at the workshop.") if hud.main.s.research_active == project_id else B.t("%s · You have the remaining parts in your backpack.")) % project
	research_link.tooltip_text = B.t("Show %s in Research") % project
	more.text = "%d/%d" % [projects.find(project_id)+1, projects.size()]

# En liten verkstadsrobot. Ritas bara när kortet behöver ritas om.
static func _portrait(c: Control) -> void:
	if c.size.x < 40:
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (c.size.x / 40.0))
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
	open_tip(tip)

## Även översikten använder rådets egen destination.
func open_tip(advice: Dictionary) -> void:
	var main = hud.main
	match advice.get("action", ""):
		"Show route":
			if advice.has("courier"):
				hud.show_distribution(true, advice.home, false, advice.courier)
			else:
				hud.show_lines(advice.line, advice.carrier)
		"Map":
			hud.show_ore(advice.target)
		"Show grid": hud.show_power_map()
		"Show drill", "Show workshop", "Show line", "Show gap":
			if advice.has("focus"):
				main.focus_issue(advice.focus)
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
		"Research": hud._focus_research(advice.target)
		"Recipes": hud.show_book(true, advice.target)
		"Expedition": hud.show_expedition(true)
		"Order book": hud.show_industry(true)
		"Steady production": hud.production_panel.open_base(advice.target, advice.get("line_id", -1))
		"Production": hud.show_production(true)

# Pausen hör till ämnet, så ett ändrat antal i en text väcker inte samma råd.
# Ett nytt mål eller ett annat fel kan fortfarande visas direkt.
func _topic(advice: Dictionary) -> Array:
	var s = hud.main.s
	return [s.get_instance_id(), s.phase, s.order_idx, hud.main.view, s.research_active, s.research_done.size(),
		advice.get("action"), advice.get("target"), advice.get("focus", {}).get("id"),
		advice.get("courier"), advice.get("carrier"), advice.get("text") if advice.get("action") == "" else null]

func quiet(advice: Dictionary) -> bool:
	return not _quiet.is_empty() and _quiet == _topic(advice)

func _toggle_tip() -> void:
	_quiet = [] if quiet(tip) else _topic(tip)
	_stamp.clear()
	refresh()

func refresh() -> void:
	var main = hud.main
	if not main.advisor_on:
		_quiet.clear()
		_stamp.clear()
		_fold_chosen = false
		hide()
		return
	if hud.streamlined() or main.teach != null or main.selected_robot >= 0 or main.selected_carrier >= 0:
		hide()
		return
	var s = main.s
	# Högst två avläsningar i sekunden vid normal fart, även med många lager.
	var key := [s.get_instance_id(), s.tick_n / (B.TPS / 2), main.view, s.phase, s.order_idx,
		s.research_active, s.free_copies, s.world.power_rev, s.bench.editing, s.bench.level, s.order_count, s.bench.grid.rev,
		s.store.hash(), s.workshop.hash(), s.research_done.size(), s.pack_vans.size(), s.in_car, s.industry.get("revision", 0),
		s.robots.size(), main.tool.kind, main.is_remote(), s.first_steps.has("motor"), s.first_steps.has("taught")]
	if key != _stamp:
		_stamp = key
		var next := suggest(s, main.view, hud.motor_plan, hud.assembly_plan)
		var muted := quiet(next)
		if next != tip or muted != _muted:
			_muted = muted
			tip = next
			_update_heading()
			later.text = B.t("Show tip") if muted else ""
			later.icon = hud.ui_icon("spela" if muted else "paus")
			later.tooltip_text = B.t("Show this tip again") if muted else B.t("Set this tip aside. New goals and other issues still appear.")
			message.text = tip.get("text", "")
			action.text = B.t(tip.action) if tip.get("action", "") != "" else ""
			# Reservera plats även för pilen och den bredare ramen vid hovring.
			action.custom_minimum_size.x = ceilf(action.get_theme_font("font").get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 52
		var show_extra: bool = s.research_open() and main.view == "floor" and not s.lunar
		var primary: String = tip.target if tip.get("action") == "Research" else ""
		projects = ready_projects(s, primary) if show_extra else []
		var helper := apprentice_tip(s) if show_extra and primary != "robot" and not main.is_remote() else {}
		apprentice_link.visible = not helper.is_empty() and not (helper.action == "place" and main.tool.kind == "robot")
		if apprentice_link.visible:
			apprentice_link.text = helper.text
			projects.erase("robot")
		if project_id not in projects:
			project_id = projects.front() if not projects.is_empty() else ""
		_show_project()
		var van := pack_tip(s) if show_extra else ""
		if not s.has_unlock("barare") and primary == "barare":
			van = ""
		van_link.visible = van != ""
		if van_link.visible:
			van_link.text = van
			van_link.icon = hud.pack_icon()
			van_link.tooltip_text = B.t("Supply van") + "  ·  Q"
	# Ordern kan öppna receptet för samma vara. Behåll knappen till spelarens riktiga linje.
	action.visible = not _muted and action.text != "" and (hud.step_target == "" or hud.step_target != tip.target or tip.action in ["Show stop", "Steady production"])
	_update_body()
	visible = not tip.is_empty() or research_link.visible or van_link.visible or apprentice_link.visible

## Endast konkreta delar i ryggsäcken och på verkstadens hylla.
## Material för ett pågående projekt får aldrig lovas till nästa.
static func _can_supply(s, id: String) -> bool:
	var active: bool = id == s.research_active
	var cost: Dictionary = s.research_cost(id)
	var deliver := false
	for it in cost:
		var need: int = s.workshop_missing(it) if active else maxi(0, cost[it] - s.workshop_spare(it))
		if need <= 0:
			continue
		var free: int = s.store.get(it, 0)
		if not active:
			free -= s.workshop_missing(it)
		if free < need:
			return false
		if not active or not s.workshop_haul or s.haul_incoming(s.workbench(),it) < need:
			deliver = true
	return deliver

static func ready_projects(s, primary := "") -> Array:
	var result := []
	if not s.research_open() or s.lunar:
		return result
	if s.research_active != "" and s.research_active != primary and _can_supply(s, s.research_active):
		return [s.research_active]
	for r in B.RESEARCH:
		if r.id != primary and s.research_state(r.id) == "open" and _can_supply(s, r.id):
			result.append(r.id)
	return result

static func pack_tip(s) -> String:
	if not s.has_unlock("barare"):
		if s.has_unlock("lastbil") and s.research_state("barare") == "open":
			return B.t("Research Carrier + van for deliveries to your backpack.")
		return ""
	var v = s.pack_van()
	if v == null:
		return B.t("Build a supply van to pick up surplus from storage.") if not s.in_car and s.can_pay(s.PackVan.COST) else ""
	if v.paused:
		return ""
	if v.state == "blocked":
		return B.t("Supply van blocked. Clear the way or recalculate the route.")
	if v.state == "ready" and not v.carry.is_empty():
		if not s.PackVan.nearby(s, v):
			return B.t("Call your supply van to collect its cargo.")
		for it in v.carry:
			if s.bag_room(it) > 0:
				return B.t("Your supply van is here. Take the supplies you need.")
		return B.t("Make room in your backpack for the supply van's cargo.")
	if v.want.is_empty():
		return B.t("Set standing needs for your supply van, such as plates and wire.")
	if v.state == "missing":
		for it in v.want:
			if s.PackVan.gap(v, it) > 0:
				return B.t("The supply van needs spare %s in storage.") % B.item_name(it).to_lower()
	return ""

static func _tip(text: String, link := "", target := "") -> Dictionary:
	return {"text": text, "action": link, "target": target}

## Frivilligt arbete ersätter väntetexten i samma kort. Stopp och aktiva
## projekt går först. Rubriken skiljer förslaget från ett krav i ordern.
static func _meanwhile(text: String, link := "", target := "") -> Dictionary:
	var tip := _tip(text, link, target)
	tip.parallel = true
	return tip

## En enda lucka på ett rakt kajband kan identifieras säkert från lagret.
## Hoppa över korsningar, sidomatning och lediga byggytor utan band.
## En färdig order kan ha lämnat en vara precis framför kajen. Tipsa
## bara om ett band som faktiskt går från ett lager med den nya varan.
static func _wrong_cargo(s, it: String) -> Dictionary:
	for depot in s.depots_with(it):
		var belt = AssemblyPlan.last_dock_belt(s, depot)
		if belt != null and belt.item != null and belt.item != it and not s.dock_wants(belt.item):
			if depot.inv.get(belt.item, 0) > 0:
				return _locate(B.t("%s blocks this delivery. Take it out of the storage, then pick up what is left on the belt.") % B.item_name(belt.item), "Show line", depot)
			return _locate(B.t("%s blocks the last belt. Pick it up so %s can reach the dock.") % [
				B.item_name(belt.item), B.item_name(it).to_lower()], "Show line", belt)
	return {}

static func _dock_gap(s, it: String) -> Dictionary:
	for depot in s.depots_with(it):
		if depot.has("hub"):
			continue
		var step := Vector2i(Grid.DX[depot.rot], Grid.DY[depot.rot])
		var pos := Vector2i(depot.x, depot.y)
		var gap := Vector2i.ZERO
		for i in 16:
			pos += step
			if B.DELIVERY.has_point(pos):
				if gap != Vector2i.ZERO and i > 1:
					var tip := _tip(B.t("%s is waiting in storage. One belt tile is missing on the way to the dock.") % B.item_name(it), "Show gap", it)
					tip.focus = {"kind":"sink", "id":depot.id, "x":gap.x+0.5, "y":gap.y+0.5}
					return tip
				break
			var e = s.world.at(pos.x, pos.y)
			if e == null and gap == Vector2i.ZERO and s.terrain_at(pos.x,pos.y) == "":
				gap = pos
			elif e == null or e.kind != "belt" or e.rot != depot.rot or (e.item != null and e.item != it):
				break
	return {}

## En färdig linje som saknar material ska få hjälp före ett nybygge.
static func _industry_line(s, it: String, needed: int) -> Dictionary:
	var capacity := 0.0
	var line := {}
	for e in s.containers():
		var version = s.get_version(e.module_id, e.version)
		if version == null:
			continue
		for output in version.card.outputs:
			if output.item == it and output.rate > 0:
				capacity += output.rate
				if line.is_empty() or e.flow.status in ["noel", "starve"]:
					line = e
	if capacity < needed:
		return {}
	var text := B.t("%s · Existing lines can make %s/min.") % [B.item_name(it), ProductionReport.number(capacity)]
	if line.flow.status == "starve" and line.flow.reason in B.ITEMS:
		text += " " + B.t("Supply this line with %s.") % B.item_name(line.flow.reason).to_lower()
	elif line.flow.status == "noel":
		text += " " + B.t("This line needs power.")
	else:
		text += " " + B.t("Check the inputs and the belt to the dock.")
	return _locate(text, "Show line", line)

## Samma råd i spelvyn och orderboken. Kontrollera leveransen först,
## så att vi inte ber om nya linjer när problemet är vägen till kajen.
static func industry_tip(s, project: Dictionary, rates: Dictionary, stock: Dictionary) -> Dictionary:
	var p := Industry.phase(project)
	var it := ""
	var lowest := 1.0
	for key in p.items:
		if Industry.remaining(project, key) <= 0:
			continue
		var share: float = float(Industry.coverage(project, key)) / 60.0 if p.seconds else float(project.delivered.get(key, 0)) / p.items[key]
		if share < lowest:
			lowest = share
			it = key
	if it.is_empty():
		return _tip(B.t("The dock has everything for this stage. Plan the next delivery in the order book."), "Order book")
	var name := B.item_name(it)
	var available: int = stock.get(it, 0)
	var made: Vector3 = rates.get(it, Vector3.ZERO)
	var left := Industry.remaining(project, it)
	var in_bag: int = s.store.get(it, 0)
	# Ett annat band kan fortfarande leverera samma vara.
	if available > 0:
		var blocked := _wrong_cargo(s, it)
		if not blocked.is_empty():
			return blocked
	if available > 0 and made.z == 0:
		var gap_tip := _dock_gap(s, it)
		if not gap_tip.is_empty():
			return gap_tip
	if in_bag >= left and available < left and made.z == 0:
		return _tip(B.t("%s · You have all %d remaining units in your backpack. Put them in a storage connected to the dock.") % [name, left], "Order book", it)
	if p.seconds == 0:
		if made.z > 0 and project.delivered.get(it, 0) > 0:
			var progress := B.t("%s · %d left. Deliveries %s/min.") % [name, left, ProductionReport.number(made.z)]
			var belt: int = B.TICKS_PER_MIN / int(s.fx("belt_step", B.BELT_STEP))
			if left >= belt * 3 / 2 and available + in_bag >= left and made.z >= belt * 0.9 and made.z <= belt * 1.05:
				return _tip(progress + " " + B.t("Split the load between two storages with separate belts to the dock to finish sooner."), "Order book", it)
			if project.step + 1 < project.phases.size():
				var next: Dictionary = project.phases[project.step + 1].items
				var goods := PackedStringArray()
				for product in next:
					goods.append("%d × %s" % [next[product], B.item_name(product).to_lower()])
				progress += " " + B.t("Prepare %s for the next stage.") % ", ".join(goods)
			return _tip(progress, "Order book", it)
		if available >= left:
			return _tip(B.t("%s · %d in storage covers the remaining %d. Connect the storage to the dock.") % [name, available, left], "Order book", it)
		if available + in_bag >= left:
			return _tip(B.t("%s · %d in storage and %d in your backpack. Together they cover the delivery.") % [name, available, in_bag], "Order book", it)
		return _tip(B.t("%s · The dock still needs %d. In storage %d. Made %s/min.") % [name, left, available, ProductionReport.number(made.x)], "Order book", it)
	var gap: float = p.items[it] - made.x
	if lowest >= 0.25 or (project.held > 0 and made.z >= p.items[it]):
		var job := B.t("On target. Keep the dock supplied while the timer runs.")
		if project.step + 1 < project.phases.size():
			var next: Dictionary = project.phases[project.step + 1]
			for key in next.items:
				# Samma linje kan fortsätta in i samdriften. Räkna bara den
				# buffert som saknas utöver tillverkningen och redan lovat gods.
				var pace: Vector3 = rates.get(key, Vector3.ZERO)
				var spare: int = stock.get(key, 0) + s.store.get(key, 0)
				if p.items.has(key):
					spare -= maxi(0, Industry.remaining(project, key) - floori(pace.x * (p.seconds - project.held) / 60.0))
				var count := Industry.total(next, key) - floori(pace.x * next.seconds / 60.0) - maxi(0, spare)
				if count > 0:
					return _tip(B.t("Next stage · Prepare %d × %s while the dock runs.") % [count, B.item_name(key)], "Recipes", key)
			job += " " + B.t("Check the belts for the next stage.")
		else:
			job += " " + B.t("Preview the next level in the order book.")
		return _tip(job, "Order book")
	if gap <= 0 or available >= left or available >= ceili(gap * (p.seconds - project.held) / 60.0):
		return _tip(B.t("%s · Check the belt to the dock and the storage output. Aim for %d/min.") % [name, p.items[it]], "Order book", it)
	var installed := _industry_line(s, it, p.items[it])
	if not installed.is_empty():
		return installed
	var message := B.t("%s · Made %s/min. Another %s/min needed.") % [name, ProductionReport.number(made.x), ProductionReport.number(gap)]
	var best := 0.0
	var line := ""
	for m in s.library:
		if m.versions.is_empty():
			continue
		for output in m.versions.back().card.outputs:
			if output.item == it and output.rate > best:
				best = output.rate
				line = m.name
	if best > 0:
		var copies := ceili(gap / best)
		message += " " + (B.t("One more copy of %s at full speed is enough.") % line if copies == 1 else B.t("At full speed, %d extra copies of %s cover the gap.") % [copies, line])
	return _tip(message, "Order book", it)

static func suggest(s, view: String, motors: MotorPlan = null, assembly: AssemblyPlan = null) -> Dictionary:
	if s.phase == "bench":
		return _garage(s, view)
	if view == "bench":
		if s.bench_level() >= 2:
			return _tip(B.t("Place containers inside the hall. Connect the ports at the edge, then seal the hall."))
		if s.bench.editing != null:
			return _tip(B.t("Seal again to preview your changes. You can update the copies or keep a separate design."))
		if s.bench.grid.entities.any(func(e): return e.get("vt") == "tappverk"):
			return _tip(B.t("Follow the two pipes from bark to biofuel. Pressure vessels arrive by belt. Seal the design when fuel cells reach the test output."))
		if s.bench.grid.entities.any(func(e): return e.get("vt") == "laddare"):
			return _tip(B.t("Watch the batteries split between the chargers. Connect their outputs to assembly or send charged batteries to an output port."))
		if s.bench.grid.entities.any(func(e): return e.get("mtype") == "plantskola"):
			return _tip(B.t("One bark becomes two saplings. Seal the nursery and connect its output to your harvester."))
		return _tip(B.t("Build a line from input to output. Seal it to add a reusable container to your library."))
	if Trial.Field.active(s):
		return _tip(Trial.Field.guidance(s), "Research", "aluminium")
	for project in s.trials:
		if s.trials[project].unit < 0:
			if project == "aluminium":
				return _tip(B.t("The samples cover the first 10 ingots. Place the prototype near the mine and a lake. Allow %d kW for the refinery, pump and %d drills.") % [AluminiumPlan.power(s), AluminiumPlan.drills(s)], "Research", project)
			return _tip(B.t("%s is ready to test. Place the prototype in your factory.") % B.t(B.research_def(project).name), "Research", project)
	for project in s.trials:
		var message := Trial.guidance(s, project)
		return _tip(B.t(B.research_def(project).name) + " · " + Trial.progress(project, s.trials[project]) + "\n" + message, "Research", project)
	var order = s.current_order()
	if order == null:
		var project := Industry.active(s)
		if not project.is_empty():
			return industry_tip(s, project, s.production.project_rates(), s.stock_totals())
		return {}
	if order.kind == "expedition":
		var power := factory_tip(s)
		if not power.is_empty():
			return power
		var route := route_tip(s)
		if not route.is_empty():
			return route
		if s.research_active != "" and s.research_waiting():
			return _project(s, s.research_active)
		return _expedition(s)
	if order.item == "motor" and s.containers().is_empty() and not s.library.is_empty():
		if s.free_copies > 0:
			return _tip(B.t("Place your free container near the drills. Add belts and run power poles from the workshop."), "Library")
		return _tip(B.t("Choose a container from your library. Connect the green output to the dock by belt."), "Library")
	var problem := factory_tip(s)
	if not problem.is_empty():
		return problem
	var delivery := route_tip(s)
	if not delivery.is_empty():
		return delivery
	if s.research_active != "" and s.research_waiting():
		return _project(s, s.research_active)
	if s.flow_hold > 0:
		return _on_pace(s, order.item)
	if order.kind == "flow" and order.item != "motor" and s.flow_rate(order.item) == 0:
		# Ett valfritt första lager räcker. Delar i flera lager behöver inte vara sammankopplade.
		for depot in s.depots_with(order.item):
			var stock := Grid.stock_free(depot, order.item)
			if stock >= order.amount * (order.minutes + 1):
				return _tip(B.t("%s · %d in storage. Set the belt output to %d/min and connect it to the dock.") % [B.item_name(order.item), stock, order.amount], "Recipes", order.item)
		var option := _alongside(s, order.item)
		if not option.is_empty():
			return option
	match order.item:
		"motor":
			if not s.first_motor_docked and s.containers().size() == 1:
				for stop in s.troubles():
					if stop.what == "instance" and stop.kind == "starve" and stop.item in ["metall", "koppar"]:
						var ore := B.item_name(stop.item).to_lower()
						return _tip(B.t("The container needs %s. Connect a powered drill to the matching input by belt.") % ore, "Map", stop.item)
			for id in ["bro", "lager"]:
				if not s.research_is_done(id):
					return _project(s, id)
			var plan := motors if motors != null else MotorPlan.new()
			var data := plan.sample(s)
			if data.delivered == 0 and data.stock < MotorPlan.BUFFER and data.combined >= MotorPlan.BUFFER:
				return _tip(MotorPlan.advice(data), "Steady production", "motor")
			if data.problem == "" and data.delivered == 0 and data.made > 0 and data.stock > 0 and data.combined < MotorPlan.BUFFER and data.capacity < order.amount:
				if data.combined + data.made >= MotorPlan.BUFFER:
					return _tip(B.t("%d/%d motors in storage. At %d, set the output to %d/min and connect the dock.") % [data.combined, MotorPlan.BUFFER, MotorPlan.BUFFER, order.amount], "Steady production", "motor")
				var option := _prepare_boards(s, data.stock)
				if not option.is_empty():
					return option
				if not data.name.is_empty() and data.lines == 1:
					return _meanwhile(B.t("%d/%d motors in storage. Place another copy of %s by fresh ore while the first one runs.") % [data.stock, MotorPlan.BUFFER, data.name], "Steady production", "motor")
				if data.combined > data.stock:
					return _tip(B.t("%d/%d motors across your storages. Collect them in one storage for the dock.") % [data.combined, MotorPlan.BUFFER], "Steady production", "motor")
			return _tip(MotorPlan.advice(data), "Recipes", "motor")
		"kretskort":
			if not s.research_is_done("ugn"):
				return _project(s, "ugn")
			return _board_step(s)
		"sondmodul":
			var id := ProbePlan.next_project(s)
			if id != "":
				return _project(s, id)
			return _tip(ProbePlan.new().guide(s), "Recipes", order.item)
		"manlandare":
			var plan := assembly if assembly != null else AssemblyPlan.new()
			var goal := plan.milestone(s, order)
			if goal.get("kind") == "set":
				if goal.target == goal.item:
					if goal.item == "navigator" and AssemblyPlan.navigation_order(s):
						return _tip(AssemblyPlan.first_navigation(s), "Recipes", goal.item)
					return _tip(B.t("The parts for one %s are ready. Open the recipe and connect the inputs.") % B.item_name(goal.item).to_lower(), "Recipes", goal.item)
				if goal.item == "navigator":
					var issue := plan.diagnose(s)
					if not issue.get("issue", {}).is_empty():
						var tip := _tip(plan.advice(s, issue), "Show line")
						tip.focus = issue.issue
						return tip
				return _tip(B.t("Start with one %s. The next missing part is %s.") % [B.item_name(goal.item).to_lower(), B.item_name(goal.target).to_lower()], "Recipes", goal.target)
			var id := AssemblyPlan.lander_project(s)
			if id != "":
				return _project(s, id)
			return _tip(B.t("Choose New hall on the drawing board (Tab). Supply Final assembly with modules, navigators and frames."), "Recipes", order.item)
	return {}

## Ge fordonet tid att hitta en egen omväg först. Läs bara sparade
## uppgifter och öppna rätt linje utan att ändra rutten.
static func route_tip(s) -> Dictionary:
	for c in s.carriers:
		if c.state == "lost" or (c.state == "blocked" and s.tick_n - int(c.get("waiting", 0)) >= 5 * B.TPS):
			var text := B.t("%s cannot find a storage. Check the stops on its line.") if c.state == "lost" else B.t("%s is stuck. Check the route and try a detour.")
			var info := _tip(text % s.Freight.vehicle_name(c), "Show route")
			info.carrier = c.id
			info.line = c.line
			return info
	for v in s.couriers:
		if v.state == "lost" or (v.state == "blocked" and s.tick_n - int(v.get("waiting", 0)) >= 5 * B.TPS):
			var name := B.t(s.Distribution.VEHICLES[v.kind].label) + " " + str(v.id)
			var text := B.t("%s cannot find a storage. Check its link.") if v.state == "lost" else B.t("%s is stuck. Check the route and try a detour.")
			var info := _tip(text % name, "Show route")
			info.courier = v.id
			info.home = v.home
			return info
	return {}

static func _locate(text: String, action: String, e: Dictionary) -> Dictionary:
	var advice := _tip(text, action)
	advice.focus = {"id":e.id, "kind":e.kind, "x":e.x + e.w * 0.5, "y":e.y + e.h * 0.5}
	return advice

## Ett entydigt avbrott kan visas på rätt ruta. Ett tomt band räcker inte.
static func belt_tip(s, t: Dictionary) -> Dictionary:
	if t.get("kind") != "starve":
		return {}
	var line = s.world.find_id(t.id)
	if line == null or s.world.input_gap(line, t.item, s).is_empty():
		return {}
	var info := _tip(B.t("One belt tile is missing. Reconnect the belt carrying %s.") % B.item_name(t.item).to_lower(), "Show gap")
	info.focus = t
	return info

static func drill_tip(e: Dictionary) -> Dictionary:
	var text := B.t("No %s left under the drill. Move it to a fresh patch and reconnect the belt.") % B.item_name(e.item).to_lower()
	return _locate(text, "Show drill", e)

## Ett förslag vid smältverket, aldrig ett krav för att gå vidare.
static func steel_tip(s) -> Dictionary:
	if not s.has_unlock("smaltverk"):
		return {}
	var stock: int = s.store.get("stal", 0)
	for depot in s.depots():
		stock += int(depot.inv.get("stal", 0))
	if stock >= B.STACK:
		return {}
	for e in s.containers():
		var version = s.get_version(e.module_id, e.version)
		if version == null or not version.card.outputs.any(func(o): return o.item == "stal" and o.rate > 0):
			continue
		if not s.has_unlock("lager"):
			return _tip(B.t("Your steel line is ready. Research Storage and save %d steel from the output for building.") % B.STACK, "Research", "lager")
		return _locate(B.t("Let storage collect steel from this line. Leave the outgoing belt off until you have %d steel for building.") % B.STACK, "Show line", e)
	if not s.has_unlock("lager"):
		return _tip(B.t("Feed metal and coal into a smelter. Research Storage to keep %d steel handy for building.") % B.STACK, "Research", "lager")
	if _has_design(s, "stal"):
		return _tip(B.t("Your steel design is ready. Place it near metal and coal and feed a storage."), "Steady production", "stal")
	return _tip(B.t("On the drawing board (Tab), feed metal and coal into a smelter. Run the output to storage and save %d steel for building.") % B.STACK, "Steady production", "stal")

static func _garage_power(s, need: int) -> Dictionary:
	var socket = s.garage_socket()
	if socket == null:
		return {}
	var text := B.t("Run poles from the workshop to your factory. Place the first within %d tiles to get %d kW.") % [B.POWER_WIRE, B.GARAGE_KW]
	if need > 0:
		text = B.t("This grid needs %d more kW. Run poles to the workshop for %d kW.") % [need, B.GARAGE_KW]
	return _locate(text, "Show workshop", socket)

## Räkna på ett verkligt elnät i taget. Skilda elnät delar inte på ett överskott.
static func _grid_tip(s, idx: int) -> Dictionary:
	var net: Dictionary = s.power_nets[idx]
	var need := ceili(net.demand - net.supply)
	var intro := B.t("This grid needs %d more kW.") % need
	if s.garage_net < 0 and s.garage_socket() != null:
		var wb: Dictionary = s.garage_socket()
		for n in net.nodes:
			if Grid.gap(n, wb) <= 5 * B.POWER_WIRE:
				return _garage_power(s, need)
	for i in s.power_nets.size():
		var other: Dictionary = s.power_nets[i]
		var spare := floori(other.supply - other.demand)
		if spare > 0:
			var hint := B.t("Grid %d needs %d kW more. Grid %d has %d kW to spare. Check whether poles can link them.") % [idx + 1, need, i + 1, spare]
			return _tip(hint, "Show grid")
	var first: Dictionary = net.nodes[0]
	var free := int(s.power_kit.get("vind", 0))
	var count := ceili(float(need) / B.POWER.vind.kw)
	if free > 0 or s.has_unlock("vind"):
		var hint := B.t("Add one turbine on open ground.") if count == 1 else B.t("Add %d turbines on open ground, 8 tiles apart.") % count
		if not s.has_unlock("vind") and free < count:
			hint = B.t("Place your remaining turbines on open ground. Research Wind power for more.")
		return _locate(intro + " " + hint, "Show grid", first)
	for burner in net.burners:
		if burner.ptype == "vedpanna" and not burner.lit:
			return _locate(intro + " " + B.t("Feed wood to the idle boiler by belt or research Wind power."), "Show grid", burner)
	var boilers := ceili(float(need) / B.POWER.vedpanna.kw)
	var reserve := B.t("One wood boiler can cover the gap.") if boilers == 1 else B.t("%d wood boilers can cover the gap.") % boilers
	if s.research_active == "vind" and not s.research_waiting():
		return _tip(intro + " " + B.t("Wind power is underway. Place more turbines once it is ready."), "Research", "vind")
	var wind := B.t("Deliver parts for Wind power at the workshop (F).") if s.research_active == "vind" and s.research_waiting() else B.t("Research Wind power (F) for more turbines.")
	return _tip(intro + " " + wind + " " + reserve, "Research", "vind")

static func factory_tip(s) -> Dictionary:
	if not s.power_required() or s.lunar:
		return {}
	# En bortglömd borr vid en fjärrgruva ska inte tränga ut de lokala råden.
	var local = null
	var distance := 32.0 * 32.0
	var dark = null
	var nearest := {}
	var near_sq := 20.0 * 20.0
	for t in s.troubles():
		var d: float = s.player.distance_squared_to(Vector2(t.x, t.y))
		if t.kind == "empty" and d < distance:
			# Behåll kartans markering och listan över stopp även efter det första rådet.
			var drill = s.world.find_id(t.id)
			if drill != null and drill.has("depleted_at") and s.tick_n - drill.depleted_at < 30 * B.TPS:
				local = drill
				distance = d
		elif t.kind == "noel" and dark == null and d < 20.0 * 20.0:
			dark = t
		elif t.kind == "starve" and d < near_sq:
			near_sq = d
			nearest = t
	var idx := -1
	var shortfall := 0.0
	for i in s.power_nets.size():
		var n: Dictionary = s.power_nets[i]
		var deficit: float = n.demand - n.supply
		if deficit > shortfall:
			shortfall = deficit
			idx = i
	if idx >= 0:
		var tip := _grid_tip(s, idx)
		if local != null:
			tip.text += " " + (B.t("A nearby drill is out of %s.") % B.item_name(local.item).to_lower())
		return tip
	if local != null:
		return drill_tip(local)
	# Nätet byggs först i nästa simuleringssteg efter inläsning.
	if s.power_rev > 0 and s.power_nets.is_empty() and not s.containers().is_empty():
		return _garage_power(s, 0)
	if dark != null and s.power_rev > 0:
		var part = s.world.find_id(dark.id)
		if part != null and part.get("net", -1) < 0:
			return _locate(B.t("Outside the grid. Run a line of poles to within %d tiles of the machine.") % B.POWER_REACH, "Show grid", part)
	# Spåra högst en kort bandsträcka per avläsning, även i en stor fabrik.
	return belt_tip(s, nearest)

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
	if o.item == "plat":
		var copper := ceili(B.ORDERS[1].amount / float(B.RECIPES.trad.count)) - int(stock.get("koppar", 0)) - int(s.store.get("koppar", 0))
		if copper > 0:
			return _meanwhile(B.t("The press has enough metal. You can mine %d copper for the wire while it runs.") % copper, "Map", "koppar")
	return _tip(B.t("The bench has enough material. %s counts when it reaches Stores.") % B.item_name(o.item), "Recipes", o.item)

## En gammal ritning eller tidigare tillverkning räcker inte för att säga
## att en linje arbetar. Utgå från den version som faktiskt står på golvet.
static func _has_design(s, it: String) -> bool:
	return s.library.any(func(m): return m.versions[-1].card.outputs.any(func(o): return o.item == it and o.rate > 0))

static func _producer(s, it: String) -> Dictionary:
	var found := {}
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		if v != null and v.card.outputs.any(func(o): return o.item == it and o.rate > 0):
			found = e
			if e.flow.status == "work":
				break
	return found

## Följ den installerade ritningen. Den kan t.ex. ta harts i stället för tråd.
static func _line_step(s, e: Dictionary, it: String) -> Dictionary:
	var label := B.tname(s.get_module(e.module_id).name)
	var msg := B.t("Check the inputs and the belt to the dock.")
	if e.flow.status == "starve" and e.flow.reason in B.ITEMS:
		msg = B.t("Waiting for %s. Trace the belt back to its source.") % B.item_name(e.flow.reason).to_lower()
	elif e.flow.status == "noel":
		msg = B.t("This line needs power.")
	elif e.flow.status == "block":
		msg = B.t("Output full · add a belt or storage.")
	var tip := _tip(label + "  ·  " + msg, "Steady production", it)
	tip.line_id = e.id
	return tip

static func _board_step(s, preparing := false) -> Dictionary:
	var board := _producer(s, "kretskort")
	if not board.is_empty():
		if board.flow.status == "work":
			if preparing:
				return {}
			var advice := _tip(B.t("Boards are coming off the line. Feed the dock at %d/min and save the rest for research.") % B.ORDERS[4].amount, "Steady production", "kretskort")
			advice.line_id = board.id
			return advice
		return _line_step(s, board, "kretskort")
	if _has_design(s, "kretskort"):
		return _tip(B.t("Your circuit board design is ready. Place a copy and connect each input to its own belt."), "Steady production", "kretskort")
	var wafer := _producer(s, "wafer")
	if not wafer.is_empty():
		if wafer.flow.status in ["noel", "starve"] and s.research_stock("wafer") == 0:
			return _line_step(s, wafer, "wafer")
		return _tip(B.t("Keep your wafer line. Make a circuit board design with two inputs and run separate belts for wafers and wire."), "Steady production", "kretskort")
	if s.research_stock("wafer") > 0:
		return _tip(B.t("Try an assembler on the drawing board. One wafer and two wires make a circuit board."), "Steady production", "kretskort")
	if _has_design(s, "wafer"):
		return _tip(B.t("Place your wafer design by silicon. Leave space at the output for the circuit board line."), "Steady production", "wafer")
	return _tip(B.t("Feed silicon into a furnace to make wafers."), "Steady production", "wafer")

static func _prepare_boards(s, stock := 0) -> Dictionary:
	if not s.recipe_known("wafer") or not s.recipe_known("kretskort") or s.production.has_unit("kretskort"):
		return {}
	var step := _board_step(s, true)
	if not step.is_empty():
		step.parallel = true
		var prefix := B.t("%d/%d motors in storage.") % [stock, MotorPlan.BUFFER] if stock > 0 else B.t("Motors are on pace.")
		step.text = prefix + " " + step.text
	return step

static func _prepare_steel(s) -> Dictionary:
	if s.research_active != "":
		return {}
	if s.research_state("smaltverk") == "open" and s.research_stock("motor") >= s.research_cost("smaltverk").motor:
		return _meanwhile(B.t("Research the Smelter while you wait. Bergslaget will need steel."), "Research", "smaltverk")
	if s.has_unlock("smaltverk") and _producer(s, "stal").is_empty():
		var tip := steel_tip(s)
		if not tip.is_empty():
			tip.parallel = true
		return tip
	return {}

static func _alongside(s, item: String) -> Dictionary:
	var running := ProductionReport.running_lines(s)
	if item == "kretskort" and running.has(item):
		return _prepare_steel(s)
	if item == "sondmodul":
		return _probe_lines(s, running)
	if item == "manlandare":
		if running.has(item):
			return _prepare_beds(s)
		if s.preparing_navigator() and AssemblyPlan.lander_project(s) == "navigator":
			if s.research_state("navigator") != "open":
				return _project(s, "navigator")
			var data := OpticsPlan.calculate(s)
			if data.ready:
				return _project(s, "navigator")
			if (running.has("laser") and (running.has("sensor") or data.missing.sensor == 0)
				and s.recipe_known("tryckkarl") and not running.has("tryckkarl") and ProbePlan.available(s, "tryckkarl") == 0):
				return _meanwhile(B.t("Lasers are underway. Prepare pressure vessels on another line. Each navigator needs one."), "Recipes", "tryckkarl")
			return _tip(OpticsPlan.guide(data, running), "Recipes", "navigator")
		if s.recipe_known("navigator") and not s.has_unlock("slutmontering"):
			return _navigation(s, running)
	return {}

## Skilj på det som är avsatt för verkstaden och det som går till kajen.
static func _navigation(s, running: Dictionary) -> Dictionary:
	var cost: Dictionary = s.research_cost("slutmontering")
	var modules: int = maxi(0, cost.sondmodul - s.research_stock("sondmodul", "slutmontering"))
	var nav: int = maxi(0, cost.navigator - s.research_stock("navigator", "slutmontering"))
	if modules + nav == 0:
		return {}
	if running.has("navigator"):
		if modules > 0 and not running.has("sondmodul") and s.recipe_known("sondmodul"):
			return _meanwhile(B.t("Navigators are underway. Make %d more probe modules for Final assembly on a separate line.") % modules, "Recipes", "sondmodul")
		if nav > 0 and AssemblyPlan.navigation_order(s):
			return _meanwhile(B.t("Send %d navigators per minute to Bergslaget. Keep %d more for research in storage before the dock.") % [s.current_side_order().amount, nav], "Recipes", "navigator")
	if modules > 0 and running.has("sondmodul") and nav == 0:
		return _meanwhile(B.t("The navigator reserve is ready. Save %d more probe modules for the workshop.") % modules, "Recipes", "sondmodul")
	if nav > 0 and running.has("navigator"):
		return _tip(B.t("Navigator assembly is running. Set aside %d more for research.") % nav, "Recipes", "navigator")
	return {}

static func _probe_lines(s, running: Dictionary) -> Dictionary:
	if s.research_state("sond") == "open" and ProbePlan.preparing(s):
		var cost: Dictionary = s.research_cost("sond")
		if cost.keys().all(func(it): return s.research_stock(it) >= cost[it]):
			return _project(s, "sond")
		for part in ["servo", "sensor"]:
			var other := "sensor" if part == "servo" else "servo"
			if running.has(other) and not running.has(part) and s.research_stock(part) < cost[part]:
				var stalled := _producer(s, part)
				if not stalled.is_empty():
					return _line_step(s, stalled, part)
				return _meanwhile(B.t("%s is in production. A second assembler can make the remaining %d × %s for research.") % [B.item_name(other), cost[part] - s.research_stock(part), B.item_name(part)], "Recipes", part)
		if running.has("servo") or running.has("sensor"):
			if s.recipe_known("ram") and ProbePlan.available(s, "ram") == 0 and _producer(s, "ram").is_empty():
				return _meanwhile(B.t("While the workshop parts are being made, you can turn plates into frames on a spare line."), "Steady production", "ram")
			return _tip(B.t("Take the first %d servos and %d sensors to the workshop. The lines can keep running.") % [cost.servo, cost.sensor], "Recipes", "sondmodul")
	if s.recipe_known("sondmodul"):
		var line := _producer(s, "sondmodul")
		if not line.is_empty():
			if line.flow.status != "work" and ProbePlan.available(s, "sondmodul") == 0:
				return _line_step(s, line, "sondmodul")
			return {}
		if ProbePlan.first_minute(s) > 0:
			return _tip(ProbePlan.new().guide(s), "Recipes", "sondmodul")
		if s.recipe_known("ram") and running.has("servo") and not running.has("ram") and ProbePlan.available(s, "ram") == 0:
			return _meanwhile(B.t("The servos are underway. Set up a second assembler for frames. Each probe needs one."), "Recipes", "ram")
	if running.has("kretskort") and s.research_state("slipverk") == "open" and s.research_active == "":
		var cost: Dictionary = s.research_cost("slipverk")
		if s.research_stock("kretskort") >= cost.kretskort and s.research_stock("stal") >= cost.stal:
			return _meanwhile(B.t("Your first boards and steel cover the Grinder. Research it now to make lenses while the rest of the boards arrive."), "Research", "slipverk")
	return {}

static func _prepare_beds(s) -> Dictionary:
	if not s.has_unlock("savskott"):
		return _meanwhile(B.t("While the landers are on their way, cut a small tree. The sapling opens up cultivation for fuel."), "Research", "odling")
	if s.research_state("odling") == "open":
		return _meanwhile(B.t("Research Cultivation now. The first trees can grow while you deliver the landers."), "Research", "odling")
	if s.has_unlock("odling") and s.odlingar().is_empty():
		return _meanwhile(B.t("Plant four saplings in a bed while the landers travel. Leave space between the beds for a harvester and belts."), "Recipes", "savskott")
	return {}

# Följ trädets egna krav i stället för att föreslå ett låst slutprojekt.
## Medan leveranstakten håller finns tid att förbereda nästa steg.
## Rekommendera aldrig att ta varor från ett pågående kajband.
static func _on_pace(s, item: String) -> Dictionary:
	if item == "motor":
		var option := _prepare_boards(s)
		if not option.is_empty():
			return option
	if item in ["motor", "kretskort"] and s.production.has_unit("kretskort"):
		var option := _prepare_steel(s)
		if not option.is_empty():
			return option
	if item == "manlandare":
		var option := _prepare_beds(s)
		if not option.is_empty():
			return option
	if item == "motor" and s.research_state("ugn") == "open":
		return _tip(B.t("Motors are on pace. You can research the Furnace for the first circuit boards while the line runs."), "Research", "ugn")
	if item == "kretskort" and s.research_state("sensor") == "open":
		var goal: int = s.research_cost("sensor").kretskort
		if s.research_stock(item) >= goal:
			return _tip(B.t("Boards are on pace. You already have the boards for Sensor research. Deliver them to the workshop."), "Research", "sensor")
		return _tip(B.t("Boards are on pace. Set aside %d spare boards for Sensor research.") % goal, "Research", "sensor")
	if item == "sondmodul" and not s.has_unlock("slutmontering"):
		if s.research_active == "":
			for id in ["ram1", "ram2", "hall"]:
				if s.research_state(id) != "open":
					continue
				var cost: Dictionary = s.research_cost(id)
				if cost.keys().all(func(it): return s.research_stock(it) >= cost[it]):
					return _meanwhile(B.t("The dock is on pace. You have the parts for %s. Research it now to prepare for the lander.") % B.t(B.research_def(id).name), "Research", id)
		var goal: int = s.research_cost("slutmontering").sondmodul
		if s.research_stock(item, "slutmontering") < goal:
			return _tip(B.t("Keep this rate. Save %d probe modules for Final assembly.") % goal, "Recipes", item)
	return _tip(B.t("The dock is on pace. Keep this line running until the timer finishes."), "Production")

## Välj en del i taget. Föredra den vars insatsvaror redan räcker till
## en hel serie. Saldo är en planeringshjälp, inga delar flyttas här.
static func _part_tip(s, project: String, cost: Dictionary) -> Dictionary:
	var parts: Array[String] = []
	var first := {}
	for it in cost:
		if not s.recipe_known(it) or it not in B.MACHINES.montering.recipes:
			return {}
		var have: int = mini(cost[it], s.research_stock(it))
		parts.append("%s %d/%d" % [B.item_name(it), have, cost[it]])
		if have == cost[it] or (not first.is_empty() and first.ready):
			continue
		var recipe: Dictionary = B.RECIPES[it]
		var batches := ceili(float(cost[it] - have) / recipe.count)
		var step := {}
		for raw in recipe.inputs:
			var need: int = batches * recipe.inputs[raw]
			var stock: int = s.research_stock(raw)
			if stock < need:
				step = {"ready":false, "target":raw, "text":B.t("For %s · %s %d/%d. Open the recipe for the missing part.") % [B.item_name(it), B.item_name(raw), stock, need]}
				break
		if step.is_empty():
			first = {"ready":true, "target":it, "text":B.t("You have the parts for %s. Feed them to an assembler.") % B.item_name(it)}
		elif first.is_empty():
			first = step
	if first.is_empty():
		return {}
	return _tip(project + "  ·  " + "  ·  ".join(parts) + "\n" + first.text, "Recipes", first.target)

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
		if s.workshop_haul:
			var gaps: Dictionary = s.workshop_gaps()
			for it in gaps:
				var state_now: Dictionary = s.haul_status(s.workbench(), it)
				if state_now.why == "no_path":
					var covers := gaps.keys().all(func(k): return s.store.get(k, 0) >= gaps[k])
					var text := B.t("Apprentice %d cannot reach %s. You can deliver the rest from your backpack.") if covers else B.t("Apprentice %d is blocked. Open a path for %s.")
					return _tip(text % [state_now.robot, B.item_name(it).to_lower()], "Research", r.id)
		if _can_supply(s, r.id):
			return _tip(B.t("%s · Your backpack covers the rest. Deliver at the workshop.") % project, "Research", r.id)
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
	if r.id in ["sond", "navigator", "slutmontering"]:
		var tip := _part_tip(s, project, cost)
		if not tip.is_empty():
			return tip
	for it in cost:
		var n: int = s.research_stock(it, r.id)
		if n < cost[it]:
			return _tip(B.t("%s %d/%d for %s. Start the project and supply the workshop at the garage.") % [B.item_name(it), n, cost[it], project], "Research", r.id)
	if s.research_active != "":
		return _tip(B.t("You can queue %s while your current project runs.") % project, "Research", r.id)
	if _can_supply(s, r.id):
		return _tip(B.t("%s · Your backpack has the parts. Open Research to start.") % project, "Research", r.id)
	match r.id:
		"bro": return _tip(B.t("Research Belt bridge to cross two belts and open the way to Storage."), "Research", r.id)
		"lager": return _tip(B.t("Research Storage to save materials for new projects before they reach the dock."), "Research", r.id)
		"ugn": return _tip(B.t("Research Furnace to make wafers and unlock circuit boards."), "Research", r.id)
	return _tip(B.t("You have everything for %s. Open Research to start the project.") % project, "Research", r.id)

## Ge råd vid odlingen även om is står först i lastlistan. När produktionen
## klarar sig själv kan spelaren ta provstationen eller åka till isfältet.
static func _fuel_tip(s, waiting: String) -> Dictionary:
	if s.in_car or waiting not in ["is", "drivcell"] or s.received("drivcell") >= s.payload_goal("drivcell"):
		return {}
	if not s.has_unlock("odling"):
		return {}
	# I garaget förbereder spelaren nästa utbyggnad. Utanför basen gäller bara närliggande bäddar.
	var at_base := B.GARAGE.grow(12).has_point(Vector2i(s.player))
	var beds := FuelPlan.garden(s, not at_base)
	if not beds.beds and (not s.odlingar().is_empty() or s.production.has_unit("drivcell")):
		return {}
	var remaining: int = s.payload_goal("drivcell") - s.received("drivcell")
	var stored := FuelPlan.in_storage(s)
	if stored >= remaining:
		if s.arrival_rate("drivcell") > 0:
			return {}
		if waiting == "is":
			return _tip(B.t("Fuel cells are ready in storage. You can deliver them before the ice. Connect the storage to the dock."), "Expedition")
		return {}
	if waiting == "drivcell" and (stored > 0 or s.arrival_rate("drivcell") > 0):
		return {}
	if not beds.beds:
		return _meanwhile(FuelPlan.planting(beds), "Recipes", "savskott")
	var problem := FuelPlan.tending(beds)
	if problem != "":
		return _tip(problem, "Recipes", "savbark")
	if beds.manual and not s.has_unlock("skordare") and s.research_state("skordare") == "open" and s.research_stock("savbark") >= s.research_cost("skordare").savbark:
		return _meanwhile(B.t("You have the bark for a harvester. Research it and use a nursery to supply the next round of saplings."), "Research", "skordare")
	if beds.manual:
		return _tip(FuelPlan.planting(beds), "Recipes", "savskott")
	if beds.to_pick:
		return _tip(FuelPlan.planting(beds), "Recipes", "savbark")
	if beds.worn and s.store.get("savskott", 0) > 0:
		return _meanwhile(B.t("These trees grow at half speed. Select the bed and use Mulch to improve the soil with spare saplings."), "Recipes", "savskott")
	if not s.has_unlock("skordare") and s.research_state("skordare") not in ["active", "queued"]:
		return _meanwhile(B.t("Research the Harvester to tend several beds. Feed it saplings by belt and collect bark for the fuel cells."), "Research", "skordare")
	if not s.has_unlock("vatska"):
		return _project(s, "vatskor")
	for trouble in s.troubles():
		if trouble.kind != "starve" or trouble.item not in ["tryckkarl", "savbark"]:
			continue
		var unit = s.world.find_id(trouble.id)
		if unit == null or unit.kind != "instance":
			continue
		var v = s.get_version(unit.module_id, unit.version)
		if v != null and v.card.outputs.any(func(p): return p.item == "drivcell"):
			return _tip(B.t("Your fuel line is waiting for %s. Check the input belt before heading out.") % B.item_name(trouble.item).to_lower(), "Recipes", trouble.item)
	if waiting == "is" and (stored > 0 or s.arrival_rate("drivcell") > 0) and (
			s._fluid_active.any(func(e): return e.get("vt") == "tappverk" and e.st == "work")
			or ProductionReport.running_lines(s).has("drivcell")):
		if s.research_state("aluminium") == "open":
			return _meanwhile(B.t("Fuel cells can build up while you take samples. Start Aluminium research and take the mobile station to the bauxite field."), "Research", "aluminium")
		if s.received("is") == 0 and s.depots_with("is").is_empty():
			return _meanwhile(B.t("Let the fuel cells build up in storage. Explore north of the garage for ice while the line runs."), "Map", "is")
		return {}
	if beds.covered < beds.beds and s.has_unlock("skordare"):
		return _meanwhile(FuelPlan.planting(beds), "Recipes", "savbark")
	return _tip(B.t("Try the fuel line on the drawing board. Feed it bark and pressure vessels, then store the cells while you explore."), "Recipes", "drivcell")

static func _aluminium_tip(s) -> Dictionary:
	var order = s.current_side_order()
	if order == null or order.item != "aluminium" or not s.has_unlock("aluminium"):
		return {}
	if order.kind == "count":
		if s.side_count > 0 or s.in_car:
			return {}
		var stock := 0
		for depot in s.depots_with("aluminium"):
			stock = maxi(stock, depot.inv.aluminium)
		if stock == 0:
			return _tip(B.t("Keep the refinery supplied after the samples. Feed it %d bauxite and %d L of water per minute.") % [AluminiumPlan.ORE, AluminiumPlan.WATER], "Recipes", "aluminium")
		if s.Freight.carrier_for(s, "aluminium") == null and AssemblyPlan.dock_buffers(s, "aluminium").is_empty():
			if not s.has_unlock("barare") and s.research_state("barare") == "open":
				return _meanwhile(B.t("Research the carrier while aluminium builds up. Record a route from the mine to a storage belted to the dock."), "Research", "barare")
			if stock < order.amount + AluminiumPlan.EARLY and s.has_unlock("barare"):
				return _meanwhile(B.t("Largest stock · %d/%d for an early trip. Get a truck ready and start recording the route before loading.") % [stock, order.amount + AluminiumPlan.EARLY], "Recipes", "aluminium")
			return _meanwhile(AluminiumPlan.batch(order.amount), "Recipes", "aluminium")
		return {}
	if s.side_hold < B.TICKS_PER_MIN and s.research_state("batteri") == "open" and s.research_stock("litium") == 0:
		return _meanwhile(B.t("While Bergslaget takes aluminium, collect lithium south of the garage. Save one for research and one per battery."), "Map", "litium")
	var c = s.Freight.carrier_for(s, "aluminium")
	if c != null and s.side_hold >= B.TICKS_PER_MIN and s.line_members(c.line).size() == 1 and s.carriers.size() < B.CARRIER_MAX and not s.has_unlock("batteri"):
		var tip := _meanwhile(B.t("For more aluminium after this order, add a second carrier to the same line when the first is near the dock."), "Show route")
		tip.carrier = c.id
		tip.line = c.line
		return tip
	return {}

static func _expedition(s) -> Dictionary:
	var it: String = s.waiting_for()
	if it == "":
		var first: String = s.limiting_cargo()
		if first != "" and s.reserve_ticks(first) <= 30 * B.TPS and s.arrival_rate(first) < B.EXPEDITION[first] and s.loading_ticks() > 0:
			return _tip(B.t("%s · The queue lasts %s. The lander still needs %d at the dock.") % [B.item_name(first),
				ProductionReport.duration(ceili(s.reserve_ticks(first) / float(B.TPS))), s.payload_goal(first) - s.received(first)], "Expedition", first)
		var order = s.current_ice_order()
		if order != null and s.item_catalog().has(order.item) and FrostPlan.reserved(s, order.item) == 0:
			return _meanwhile(B.item_name(order.item) + " · " + FrostPlan.progress(s, order) + "\n" + FrostPlan.guide(s, order), "Recipes", order.item)
		if first == "" and s.loading_ticks() > 0:
			var duration := ProductionReport.duration(ceili((B.LOAD_TICKS - s.loading_ticks()) / float(B.TPS)))
			return _meanwhile(B.t("All cargo received. Launch in %s. Preview the first orders on Earth while you wait.") % duration, "Order book", "moon")
		return _meanwhile(B.t("The lander launches automatically when full. Your apprentice will build the first copy on the Moon."), "Expedition", "moon")
	var blocked := _wrong_cargo(s, it)
	if not blocked.is_empty():
		return blocked
	var metal := _aluminium_tip(s)
	if not metal.is_empty():
		return metal
	var fuel := _fuel_tip(s, it)
	if not fuel.is_empty():
		return fuel
	if s.arrival_rate(it) >= B.EXPEDITION[it]:
		return _tip(B.t("Keep the %s delivery running. The dock has received %d/%d. All three supplies can arrive in any order.") % [B.item_name(it).to_lower(), s.received(it), s.payload_goal(it)], "Expedition")
	var spare := 0
	for depot in s.depots_with(it):
		spare += s.haul_spare(depot, it)
	if spare > 0:
		if it == "kraftmodul" and s.dock_wants("drivcell") and s.flow_rate("drivcell") > 0 and s.received(it) == 0:
			return _meanwhile(B.t("Power modules in storage · %d. Use a separate belt to the same dock so the fuel deliveries can keep running.") % spare, "Expedition")
		return _tip(B.t("%s · %d available in storage. Send them to the dock by belt or vehicle. The lander still needs %d.") % [B.item_name(it), spare, s.payload_goal(it) - s.received(it)], "Expedition")
	var project: String = {"drivcell": "vatskor", "kraftmodul": "batteri"}.get(it, "")
	if it == "kraftmodul" and s.research_state("batteri") == "open" and s.research_stock("litium") == 0:
		return _meanwhile(B.t("Look for lithium south of the garage. Save one for Battery logistics and one for each empty battery."), "Map", "litium")
	if project != "" and not s.research_is_done(project) and s.depots_with(it).is_empty():
		return _project(s, project)
	if it == "kraftmodul" and s.has_unlock("batteri"):
		var plan := ChargePlan.calculate(s)
		if plan.stock.kraftmodul > 0:
			return _tip(B.t("Send finished modules on a separate belt. Loading can start with one of each cargo item."), "Expedition")
		if ProductionReport.running_lines(s).has(it):
			return _meanwhile(B.t("The line is running. The dock can take each module as soon as it is ready."), "Expedition")
		if plan.batch > 0 and s.recipe_known(it):
			return _meanwhile(B.t("Ready for assembly · %d × Power module. Start a small batch while the other batteries charge.") % plan.batch, "Recipes", it)
		if plan.stock.laddat > 0:
			return _tip(B.t("%d charged batteries available. One charger makes %d/min. Two can keep one power module line running.") % [plan.stock.laddat, 60 / int(ChargePlan.CELL.seconds)], "Recipes", it)
		if plan.stock.batteri > 0:
			return _tip(B.t("Feed the empty batteries directly to the chargers. Keep charged batteries for assembly instead of sending them to a battery bank."), "Recipes", "batteri")
		if s.can_try_example(it):
			return _tip(B.t("Try the power module line. Two chargers and two assemblers need %d kW. Send the first module straight to the dock.") % ChargePlan.POWER, "Recipes", it)
	if it == "is" and s.received(it) == 0 and s.depots_with(it).is_empty():
		if s.exploration.known(B.ICE_FIELD):
			return _tip(B.t("Ice discovered. Power a drill, fill a storage and haul the ice to a storage belted to the dock."), "Expedition" if s.player.distance_to(B.ICE_FIELD) <= B.SNOW_R else "Map", it)
		return _tip(B.t("Find ice north of the garage. Connect the ice field to the dock to start loading."), "Map", it)
	return _tip(B.t("%s %d/%d at the dock. Open Expedition to find the missing delivery.") % [B.item_name(it), s.received(it), s.payload_goal(it)], "Expedition")

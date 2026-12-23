extends RefCounted
## Avläsning ute i världen. En skördare inuti en container sköter bara sina egna bäddar.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const BuildCatalog = preload("res://scripts/build_catalog.gd")
const ProbePlan = preload("res://scripts/probe_plan.gd")
const FROST := B.ICE_ORDERS[3]
const BUFFER := int(FROST.amount) * (int(FROST.minutes) + 1) + 2

var hint: Label
var status: Label
var fuel := false
var reading := ProbePlan.new()

## Räkna varje bädd en gång även där skördarnas arbetsområden överlappar.
## Rådgivaren bryr sig bara om bäddarna vid spelaren, receptboken om alla.
static func garden(s, nearby := false) -> Dictionary:
	var data := {"beds":0, "ready":0, "growing":0, "empty":0, "covered":0,
		"manual":0, "to_pick":0, "worn":0, "no_power":0, "blocked":0, "no_shoots":0}
	var harvesters: Array = s.harvesters()
	for bed in s.odlingar():
		if nearby and s.player.distance_squared_to(Grid.storage_center(bed)) > 144:
			continue
		var ripe: int = s.bed_ripe(bed)
		var empty: int = s.bed_empty(bed)
		data.beds += 1
		data.ready += ripe
		data.empty += empty
		data.growing += bed.plots.size() - ripe - empty
		var covered := false
		var powered := false
		var connected := false
		var supplied := false
		for h in harvesters:
			if Grid.gap(h, bed) > B.HARVEST_RADIUS:
				continue
			covered = true
			if h.st == "nopower":
				continue
			powered = true
			# Full i några sekunder är normalt när fyra träd skördas på en gång.
			connected = connected or h.st != "full" or _has_outlet(s, h)
			supplied = supplied or h.buf.get("savskott", 0) > 0
		if not covered:
			data.manual += empty
			data.to_pick += ripe
			if int(bed.fert) < B.FERT_SLOW and ripe == 0:
				data.worn += 1
			continue
		data.covered += 1
		if not powered:
			data.no_power += 1
		elif ripe > 0 and not connected:
			data.blocked += 1
		elif empty > 0 and not supplied:
			data.no_shoots += empty
	return data

static func _has_outlet(s, cutter: Dictionary) -> bool:
	for side in s.fluid_edges(cutter):
		var p: Vector2i = side[0]
		var part = s.world.at(p.x, p.y)
		if part != null and ((part.kind == "sink" and part.role == "depot") or (part.kind == "belt" and part.rot != Grid.opposite(side[1]))):
			return true
	return false

static func in_storage(s) -> int:
	var spare := 0
	for d in s.depots_with("drivcell"):
		spare += s.haul_spare(d, "drivcell")
	return spare

static func tending(data: Dictionary) -> String:
	if data.no_power:
		return B.t("A harvester has no power. Connect it to the grid so it can tend the beds.")
	if data.blocked:
		return B.t("The harvester is full. Add a belt leading out or put storage next to it.")
	if data.no_shoots and data.growing == 0 and data.ready == 0:
		return B.t("The harvester needs saplings. Return them from the nursery by belt. Add a few by hand if the loop has run dry.")
	return ""

static func planting(data: Dictionary) -> String:
	if not data.beds:
		return B.t("Build a planter bed and plant four saplings. Each small tree you cut gives one sapling.")
	if data.manual:
		return B.t("Replant right after harvest. Spare saplings stay in your backpack. Use them on the next bed or mulch worn soil.")
	if data.to_pick:
		return B.t("Harvest the ripe trees. Keep one bark for every two new saplings.")
	if data.covered < data.beds:
		return B.t("Place the harvester within %d tiles of the beds. Leave room for a belt in and a belt out.") % B.HARVEST_RADIUS
	return B.t("Split the bark belt. Send one branch to the nursery and return its saplings to the harvester.")

static func _text(ui, parent: Control, msg: String, muted := false) -> Label:
	var label: Label = ui._grey(msg) if muted else ui._small(msg)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func _example(ui, row: Control, which: String) -> void:
	if not ui.main.s.can_try_example(which):
		return
	var button: Button = ui._cta(BuildCatalog.example_label(which), BuildCatalog.open_example.bind(ui, which), B.t("Drawing board"), true)
	button.name = "Try_" + which
	row.add_child(button)

static func _link(ui, row: Control, it: String) -> void:
	if ui.main.s.item_catalog().has(it):
		row.add_child(ui._item_button(it))

func build(ui, parent: Control, item: String) -> void:
	fuel = item == "drivcell"
	var s = ui.main.s
	var panel: Control = ui._surface(Color("0e1e2e"), 12, 10, ui.EDGE)
	panel.name = "FuelPlan"
	parent.add_child(panel)
	var col: VBoxContainer = ui._column(7)
	panel.add_child(col)
	col.add_child(ui._group_label(B.t("From bark to one fuel cell") if fuel else B.t("Harvest and replant")))
	if fuel:
		_steps(ui, col)
		_text(ui, col, ui._process_hint({"kind":"vatska","vt":"tappverk"}), true)
	else:
		if item == "savbark" or s.has_unlock("skordare"):
			_loop(ui, col)
		_text(ui, col, B.t("Eight full beds yield 96 bark. Use 40 for resin, 30 to research the harvester and 16 for 32 new saplings."), true)
	status = _text(ui, col, "")
	status.add_theme_color_override("font_color", Color("9de3c0"))
	hint = _text(ui, col, "")
	var actions := HFlowContainer.new()
	col.add_child(actions)
	if fuel:
		_example(ui, actions, "tappverk")
		_link(ui, actions, "savbark")
	else:
		_example(ui, actions, "plantskola")
		if not s.has_unlock("skordare"):
			actions.add_child(ui._top(B.t("Harvester"), "forskning", ui._focus_research.bind("skordare")))
		if s.has_unlock("vatska") and item == "savskott" and not s.has_unlock("skordare"):
			_link(ui, actions, "drivcell")
		elif not s.has_unlock("vatska"):
			actions.add_child(ui._top(B.t("Liquids"), "forskning", ui._focus_research.bind("vatskor")))
	refresh(s)

static func _part(ui, tool: Dictionary, caption: String, key: String) -> Button:
	var button: Button = ui._button(caption, ui.show_library.bind(true, key), B.t("Library") + " · " + caption)
	button.name = "Part_" + key
	button.icon = ui.Models.icons.tool_icon(tool)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 34)
	button.add_theme_font_size_override("font_size", 14)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 42
	return button

## Två grenar från delaren. Returbandet går tillbaka till samma skördare.
static func _loop(ui, col: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 2)
	col.add_child(grid)
	grid.add_child(_part(ui, {"kind":"vatska","vt":"skordare"}, B.t("Harvester"), "vatska_skordare"))
	grid.add_child(ui._h("→"))
	grid.add_child(_part(ui, {"kind":"splitter"}, B.t("Splitter"), "splitter"))
	grid.add_child(ui._h("→"))
	grid.add_child(_part(ui, {"kind":"lager"}, B.t("Storage"), "lager"))
	var process: bool = ui.main.s.has_unlock("vatska")
	for arrow in ["↑", "", "↓", "", "↓" if process else ""]:
		var mark: Label = ui._h(arrow)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(mark)
	var sprouts: Button = ui._item_button("savskott")
	sprouts.alignment = HORIZONTAL_ALIGNMENT_CENTER
	grid.add_child(sprouts)
	grid.add_child(ui._h("←"))
	grid.add_child(_part(ui, {"kind":"machine","mtype":"plantskola"}, B.t("Nursery"), "machine_plantskola"))
	if process:
		grid.add_child(Control.new())
		var cells: Button = ui._item_button("drivcell")
		cells.name = "StoredFuel"
		cells.text = "  " + B.t("Fuel line")
		cells.alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(cells)

## Mängderna gäller en färdig cell, inte en cykel i varje enskild maskin.
static func _steps(ui, col: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for step in [["extraktor", "savbark", "12"], ["destillator", "rasav", "12 L"], ["tappverk", "biodrivmedel", "6 L"]]:
		var station: String = step[0]
		var card: Control = ui._surface(Color("172d42"), 7, 6)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var v: VBoxContainer = ui._column(2)
		card.add_child(v)
		var title := _part(ui, {"kind":"vatska","vt":station}, B.t(B.FLUID_PARTS[station].name), "vatska_" + station)
		title.alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.flat = true
		v.add_child(title)
		var need: Button = ui._item_button(step[1])
		need.name = "Ingredient_" + step[1]
		need.text = step[2] + " " + need.text.strip_edges()
		need.add_theme_font_size_override("font_size", 14)
		v.add_child(need)
		if station == "tappverk":
			var vessel: Button = ui._item_button("tryckkarl")
			vessel.name = "Ingredient_tryckkarl"
			vessel.text = "+ 1 " + B.item_name("tryckkarl")
			vessel.add_theme_font_size_override("font_size", 14)
			v.add_child(vessel)
		else:
			row.add_child(ui._h("→"))
		var part: Dictionary = B.FLUID_PARTS[station]
		var output: Dictionary = part.items if station == "tappverk" else part.outs
		var rate: int = 60 * int(output.values()[0]) / int(part.seconds)
		var unit := "/min" if station == "tappverk" else " L/min"
		var cap: Label = ui._grey("%d kW  ·  max %d%s" % [part.kw, rate, unit])
		cap.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		v.add_child(cap)

func refresh(s) -> void:
	if fuel:
		reading.sample(s)
		var spare := in_storage(s)
		status.text = B.t("Fuel cells · %s/min produced · %d available in storage") % [reading._shown_rate("drivcell"), spare]
		if s.expedition_open() and not s.loaded():
			var goal: int = s.payload_goal("drivcell")
			var received: int = s.received("drivcell")
			status.text += B.t(" · Lander %d/%d") % [received, goal]
			if received < goal and spare >= goal - received:
				hint.text = B.t("Fuel cells are ready in storage. You can deliver them before the ice. Connect the storage to the dock.")
				return
		if s.current_ice_order() == FROST and s.flow_rate("drivcell") < FROST.amount:
			hint.text = B.t("For Frostviken, save %d cells in one storage. Set its belt to %d/min, then connect it to the dock. The buffer covers the first minute and the timed order.") % [BUFFER, FROST.amount]
		else:
			hint.text = B.t("One extractor and one distiller supply 5 cells/min. Stockpile cells while exploring or run a second line for a steady 6/min.")
		return
	var data := garden(s)
	status.text = B.t("Ripe %d · Growing %d · Empty %d · Beds in reach of a harvester %d/%d") % [data.ready, data.growing, data.empty, data.covered, data.beds]
	var problem := tending(data)
	hint.text = problem if problem != "" else planting(data)

extends VBoxContainer
## Byggkatalogen använder spelets byggverktyg, forskningskrav och priser.
## Inga färdiga byggkommandon sparas när spelaren byter värld eller ritning.
const B = preload("res://scripts/sim/balance.gd")
const Game = preload("res://scripts/sim/game.gd")
const Rows = preload("res://scripts/tool_rows.gd")
const Fleet = preload("res://scripts/sim/distribution.gd")
const Van = preload("res://scripts/sim/pack_van.gd")
const LABELS := {"belt":"Belt", "bridge":"Belt bridge", "splitter":"Splitter", "sorter":"Sorter",
	"drill":"Drill", "lager":"Storage", "central":"Warehouse", "matare":"Feeder", "rela":"Field relay",
	"odling":"Planter bed", "inport":"In port", "outport":"Out port", "robot":"Apprentice"}
const GROUPS := ["Machines", "Belts and storage", "Power", "Cultivation", "Liquids", "Vehicles", "Designs"]
const EXAMPLES := {"odling":"skordare", "vatska_skordare":"skordare", "vatska_raffinaderi":"raffinaderi",
	"vatska_smaltare":"raffinaderi", "vatska_ror":"raffinaderi", "machine_plantskola":"plantskola",
	"vatska_extraktor":"tappverk", "vatska_destillator":"tappverk", "vatska_tappverk":"tappverk",
	"vatska_laddare":"kraftmodul"}

static func _entry(id: String, title: String, category: int, unlocked: bool, requirement: String, tool := {}, price := {}) -> Array:
	return ["build", {"id":id, "name":B.t(title), "group":GROUPS[category], "ready":unlocked,
		"requirement":requirement, "tool":tool, "price":price}]

static func entries(s) -> Array:
	var result := []
	for kind in LABELS:
		var t := {"kind":kind}
		var req: String = kind
		var group := 1
		match kind:
			"inport", "outport":
				group = 6
				req = "floor"
			"central": req = s.warehouse_requirement()
			"odling": group = 3
			"drill", "robot", "rela": group = 0
		result.append(_entry(kind, LABELS[kind], group, s.tool_unlocked(t), req, t, s.tool_cost(t)))
	for spec in [["machine", "mtype", B.MACHINES, 0], ["power", "ptype", B.POWER, 2], ["vatska", "vt", B.FLUID_PARTS, 4]]:
		for part in spec[2]:
			var def: Dictionary = spec[2][part]
			var t := {"kind":spec[0]}
			t[spec[1]] = part
			var group: int = 3 if part in ["plantskola", "skordare", "post"] else spec[3]
			if part == "laddare":
				group = 2
			var req: String = def.get("unlock", "vatska" if t.kind == "vatska" else part)
			if part in ["pole", "vedpanna"] or (part == "vind" and not s.has_unlock("floor")):
				req = "floor"
			var id := Rows.key(t, s).replace(":", "_")
			result.append(_entry(id, def.name, group, s.tool_unlocked(t), req, t, s.tool_cost(t)))
	for row in [["car", "Car", "bil", B.CAR_COST], ["flatbed", "Flatbed", "lastbil", B.TRUCK_COST],
			["carrier", "Carrier", "barare", B.CARRIER_COST], ["pack", "Supply van", "barare", Van.COST]]:
		result.append(_entry(row[0], row[1], 5, s.has_unlock(row[2]), row[2], {}, row[3]))
	for kind in Fleet.VEHICLES:
		var d: Dictionary = Fleet.VEHICLES[kind]
		var req := "barare"
		if kind == "box":
			req = "lastbil"
		elif kind == "air" and s.has_unlock("barare"):
			req = "lastdronare"
		result.append(_entry(kind, d.label, 5, s.has_unlock(req), req, {}, d.cost))
	for row in [["container", "Container", "floor"], ["hall", "Hall", "hall"], ["mall", "Template", "mall"]]:
		result.append(_entry(row[0], row[1], 6, s.has_unlock(row[2]), row[2]))
	return result

static func icon(hud, m: Dictionary) -> Texture2D:
	if not m.tool.is_empty():
		return hud.Models.icons.tool_icon(m.tool)
	match m.id:
		"container", "hall": return hud.Models.icons.tool_icon({"kind":"copy", "level":2 if m.id == "hall" else 1})
		"mall": return hud.ui_icon("bibliotek")
		"pack": return hud.pack_icon()
		"car": return hud.vehicle_icon(null)
		"flatbed": return hud.vehicle_icon({})
		"box": return hud.Models.icons.box_truck_icon()
		"carrier": return hud.Models.icons.model_icon("catalog_carrier", "", 135.0, 96, hud.main.Carrier.build)
	return hud.Models.icons.model_icon("supply_" + m.id, "", 138.0, 96, hud.main.deliveries.preview.bind(m.id))

static func routes(m: Dictionary) -> Array:
	var t: Dictionary = m.tool
	if t.is_empty():
		return []
	match t.kind:
		"machine": return ["hall" if B.MACHINES[t.mtype].get("hall_only", false) else "bench"]
		"belt", "splitter", "sorter", "bridge": return ["floor", "bench", "hall"]
		"odling", "vatska": return ["floor"] if t.get("vt") == "pump" else ["floor", "bench"]
		"inport", "outport": return ["bench", "hall"]
	return ["floor"]

static func about(hud, m: Dictionary) -> String:
	if not m.tool.is_empty():
		return hud.tool_about(m.tool, hud.main.s)
	match m.id:
		"container": return B.t("Connect machines on the drawing board, seal the design, then place copies in the world or a hall.")
		"hall": return B.t("Choose New hall at the drawing board. Connect your containers with belts and seal the hall.")
		"mall": return B.t("Drag over what you want to save as a template")
		"pack": return B.t("Set standing needs in Backpack. The van visits storages and brings supplies to you.")
		"carrier": return B.t("Record a route in a flatbed or box truck, then assign a carrier to the line.")
		"car": return B.t("Build a car on foot in the world. Press G to get in or out.")
		"flatbed": return B.t("Fit a flatbed to a car to haul goods and record a route.")
		"box": return B.t("Drive it yourself, assign it to a line or build one on a distribution link.")
	return B.t("Moves up to %d items per trip between storages according to demand.") % (Fleet.VEHICLES[m.id].slots * B.STACK)

var _hud
var _cost := {}
var _stock: RichTextLabel
var _last := -1

func refresh_stock() -> void:
	if _stock == null or _last == _hud.main.s.tick_n / 10:
		return
	var s = _hud.main.s
	_last = s.tick_n / 10
	var missing: Dictionary = s.payment_missing(_cost)
	var msg := B.t("Materials available nearby") if missing.is_empty() else B.missing_text(missing)
	_stock.text = ("[color=#abe18c]" if missing.is_empty() else "[color=#ffba76]") + msg + "[/color]"

func _button(label: String, cb: Callable, primary := false) -> void:
	var btn: Button = _hud._cta(label, cb, "", primary)
	btn.name = "CatalogAction" + str(get_child_count())
	add_child(btn)

func _locked(m: Dictionary) -> void:
	var s = _hud.main.s
	for order in B.ORDERS:
		if m.requirement in order.get("unlocks", []):
			add_child(_hud._p(B.t("Unlock with order %d  ·  %s") % [order.id, B.t(order.text)]))
			return
	if not s.research_open():
		add_child(_hud._p(B.t("Research opens after you seal the workbench.")))
		return
	for r in B.RESEARCH:
		if m.requirement in r.get("unlocks", []):
			if m.id == "central":
				add_child(_hud._p(s.tool_lock_reason(m.tool)))
			_button(B.t("Research") + "  ·  " + B.t(r.name) + "  →", _hud._focus_research.bind(r.id), true)
			return
	add_child(_hud._p(B.t("Not unlocked yet.")))

func setup(hud, m: Dictionary) -> void:
	_hud = hud
	var s = hud.main.s
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(76, 76)
	art.texture = icon(hud, m)
	head.add_child(art)
	var title: VBoxContainer = hud._column(4)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(hud._group_label(B.t(m.group)))
	var name_label: Label = hud._h(m.name)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 21)
	title.add_child(name_label)
	head.add_child(title)
	add_child(head)
	add_child(HSeparator.new())
	if not m.ready:
		_locked(m)
		return
	var t: Dictionary = m.tool
	add_child(hud._p(about(hud, m)))
	if not t.is_empty() and t.kind != "robot":
		var size_tiles := Game.tool_size(t, 0)
		var data := "%d × %d" % [size_tiles.x, size_tiles.y]
		var kw: int = B.FLUID_PARTS[t.vt].get("kw", 0) if t.kind == "vatska" else B.POWER_MACHINE_KW if t.kind == "machine" else 0
		if kw > 0:
			data += "    ·    %d kW" % kw
		add_child(hud._group_label(data))
	if not m.price.is_empty():
		_cost = m.price
		add_child(hud._group_label(B.t("Costs")))
		var materials := HFlowContainer.new()
		materials.add_theme_constant_override("h_separation", 14)
		add_child(materials)
		for it in _cost:
			var item := HBoxContainer.new()
			item.add_child(hud.Models.icons._icon_rect(it, 24))
			item.add_child(hud._small("%d  %s" % [_cost[it], B.item_name(it)]))
			materials.add_child(item)
		_stock = hud._p("")
		add_child(_stock)
		refresh_stock()
	elif not t.is_empty() and s.starter_count(t) > 0:
		add_child(hud._p(B.t("Starter equipment left · %d") % s.starter_count(t)))
	if t.is_empty():
		_special(m.id)
		return
	var places := routes(m)
	var on_board: bool = s.phase == "floor"
	var drafting: bool = "bench" in places or "hall" in places
	if "floor" in places:
		_button(B.t("Place in world"), _choose.bind(t, "floor"), hud.main.view == "floor" or not drafting)
	if drafting and (on_board or "floor" not in places or t.kind in ["belt", "splitter"]):
		var level := "hall" if s.bench_level() > 1 else "bench"
		if level not in places or (t.kind in ["odling", "vatska"] and not s.allows_process(t)):
			add_child(hud._p(B.t("Choose New hall on the drawing board.") if "hall" in places else B.t("Use a container draft for this tool.")))
			_button(B.t("Drawing board"), _choose.bind({"kind":"select"}, "bench"))
		else:
			var action := B.t("Place on drawing board") if on_board else B.t("Place on workbench")
			if not on_board and not s.near_workbench():
				action = B.t("Find workbench")
			_button(action, _choose.bind(t, "bench"), hud.main.view == "bench" or "floor" not in places)
	if (t.kind in ["odling", "vatska"] or t.get("mtype") == "plantskola") and "bench" in places:
		add_child(HSeparator.new())
		add_child(hud._p(hud._process_hint(t)))
		var example: String = EXAMPLES.get(m.id, "")
		if example != "" and s.can_try_example(example):
			_button(example_label(example), open_example.bind(hud, example))

static func example_label(which: String) -> String:
	match which:
		"plantskola": return B.t("Try bark → saplings")
		"skordare": return B.t("Try saplings → bark")
		"tappverk": return B.t("Try bark + vessels → fuel cells")
		"kraftmodul": return B.t("Try the power module line")
	return B.t("Try ice + bauxite → aluminium")

static func add_example(ui, row: Control, which: String) -> void:
	if not ui.main.s.can_try_example(which):
		return
	var button: Button = ui._cta(example_label(which), open_example.bind(ui, which), B.t("Drawing board"), true)
	button.name = "Try_" + which
	row.add_child(button)

static func part_button(ui, tool: Dictionary, caption: String, key: String) -> Button:
	var button: Button = ui._button(caption, ui.show_library.bind(true, key), B.t("Library") + " · " + caption)
	button.name = "Part_" + key
	button.icon = ui.Models.icons.tool_icon(tool)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 34)
	button.add_theme_font_size_override("font_size", 14)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 42
	return button

static func open_example(hud, which: String) -> void:
	var main = hud.main
	if not hud.bench_free("example:" + which):
		return
	var cmd := [which, Game.SealPlan.signature(main.s)]
	var apply: Callable = main.act.bind("process_example", cmd)
	if main.s.bench_has_content() or main.s.bench.editing != null or main.s.bench.ports != B.DEFAULT_PORTS:
		hud.ask(B.t("Replace the current draft with this example? Unsaved changes will be lost. Sealed designs stay in the library."), B.t("Open example"), apply)
	else:
		apply.call()

func _choose(tool: Dictionary, target: String) -> void:
	var main = _hud.main
	var t := tool.duplicate()
	_hud.close_window()
	if main.view != target:
		main.toggle_bench()
	if main.view != target:
		return
	if t.kind == "sorter":
		t.filter = main.sorter_filter
	if t.get("mtype") == "montering":
		t.recipe = Game.Engineering.RECIPE if Game.Engineering.active(main.s) else main.recipe
	main.selected_id = -1
	main.set_tool(t)

func _special(id: String) -> void:
	var main = _hud.main
	match id:
		"pack": _button(B.t("Supply van") + "  ·  Q", _hud.show_pack, true)
		"carrier": _button(B.t("Lines"), _hud.show_lines, true)
		"van", "moped", "air": _button(B.t("Distribution") + "  ·  U", _hud.show_distribution.bind(true), true)
		"mall": _button(B.t("New template"), _choose.bind({"kind":"mall"}, "floor"), true)
		"container", "hall": _button(B.t("Drawing board") + "  ·  Tab", _choose.bind({"kind":"select"}, "bench"), true)
		"car", "flatbed", "box":
			_button(B.t("Map") + "  ·  M", _hud.show_map.bind(true), true)
			if id == "box" and main.s.has_unlock("barare"):
				_button(B.t("Distribution") + "  ·  U", _hud.show_distribution.bind(true))

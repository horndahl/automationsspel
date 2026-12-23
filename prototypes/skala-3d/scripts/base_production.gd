extends HBoxContainer
## En linje är fortfarande spelarens egen ritning, kopior, band och lager.
## Spåra utgångarna för vald vara och ingångarna på en enda kopia.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Production = preload("res://scripts/sim/production.gd")
const Graph = preload("res://scripts/supply_graph.gd")
const Report = preload("res://scripts/production_report.gd")
const Chain = preload("res://scripts/line_chain.gd")
const GREEN := Color("acd58e")
const AMBER := Color("ffc171")
const FILL_HELP := "Only incoming belts pause at the target. They resume after a withdrawal. Use a separate belt so other goods can pass."

var hud
var item := ""
var list: VBoxContainer
var body: VBoxContainer
var scroll: ScrollContainer
var rows := {}
var lines := {}
var stores := {}
var chain := Chain.new()
var active_line := -1
var _key := []
var _world := -1


func setup(ui) -> void:
	hud = ui
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	var left: VBoxContainer = hud._column(8)
	left.custom_minimum_size.x = 280
	add_child(left)
	left.add_child(hud._group_label(B.t("Item  ·  in storage")))
	var catalog: ScrollContainer = hud._scroll()
	left.add_child(catalog)
	list = hud._column(5)
	catalog.add_child(list)
	var card: PanelContainer = hud._surface(Color("0d1d2e"), 14, 12)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 2.0
	add_child(card)
	scroll = hud._scroll(470)
	card.add_child(scroll)
	body = hud._column(10)
	scroll.add_child(body)

static func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _note(parent: Control, msg: String) -> void:
	var l: Label = hud._grey(msg)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _label(row: Control, msg: String) -> Label:
	var l: Label = hud._h(msg)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	l.tooltip_text = msg
	row.add_child(l)
	return l

func _choose(it: String, line_id := -1) -> void:
	item = it
	active_line = line_id
	scroll.scroll_vertical = 0
	hud.production_panel.refresh(true)

func _entry(it: String) -> void:
	var b: Button = hud._button("", _choose.bind(it), B.item_name(it))
	b.toggle_mode = true
	b.custom_minimum_size.y = 48
	b.add_theme_stylebox_override("pressed", hud._flat(Color("273d4c"), hud.ACCENT, 8, 4))
	b.icon = hud.item_icon(it)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", 32)
	list.add_child(b)
	var strip := _row(b)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.offset_left = 52
	strip.offset_right = -12
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	var label := _label(strip, B.item_name(it))
	label.mouse_filter = MOUSE_FILTER_IGNORE
	var n: Label = hud._small("")
	n.mouse_filter = MOUSE_FILTER_IGNORE
	strip.add_child(n)
	rows[it] = {"button":b, "stock":n, "label":label}

func refresh(query: String, report, requested := "", line_id := -1) -> void:
	var s = hud.main.s
	if _world != s.get_instance_id():
		_world = s.get_instance_id()
		item = ""
		active_line = -1
		scroll.scroll_vertical = 0
	if requested != "":
		item = requested
		active_line = line_id
		scroll.scroll_vertical = 0
	var choices := {}
	for it in Production.STAPLES:
		if s.recipe_known(it) or (it == "kretskort" and s.recipe_known("kretskort_harts")):
			choices[it] = true
	for rid in B.RECIPES:
		if s.recipe_known(rid):
			choices[B.RECIPES[rid].output] = true
	# Även varor vars senaste ritning har bytt recept ska gå att följa på golvet.
	var copies := []
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		if v != null:
			for out in v.card.outputs:
				if out.rate > 0:
					choices[out.item] = true
			copies.append([e.id, e.module_id, e.version, e.rot])
	var designs := []
	for m in s.library:
		for out in m.versions[-1].card.outputs:
			if out.rate > 0:
				choices[out.item] = true
		designs.append([m.id, m.name, m.versions.size()])
	var targets := []
	for d in s.depots():
		if d.has("fill_to"):
			targets.append([d.id, d.fill_to.hash()])
			for it in d.fill_to:
				choices[it] = true
	var keys := choices.keys().filter(func(it): return query.is_empty() or B.item_name(it).to_lower().contains(query))
	if keys != rows.keys():
		_clear(list)
		rows.clear()
		for it in keys:
			_entry(it)
	if item not in keys:
		item = "" if keys.is_empty() else keys.front()
		active_line = -1
	for it in keys:
		var r: Dictionary = rows[it]
		r.button.set_pressed_no_signal(item == it)
		r.stock.text = str(report.rows[it].stock) if report.rows.has(it) else "0"
		r.label.add_theme_color_override("font_color", hud.ACCENT if item == it else Color("deebf6"))
	var key := [_world, item, s.world.rev, s.world.output_rev, s.item_stamp(), copies, designs, targets, s.free_copies, hud.main.is_remote()]
	if key != _key or chain.line_id != active_line:
		_key = key
		_clear(body)
		chain = Chain.new()
		lines.clear()
		stores.clear()
		if item.is_empty():
			_note(body, B.t("No matches. Try another item.") if not choices.is_empty() else B.t("Seal a design on the drawing board (Tab) to get started."))
			return
		_build(s)
	if item != "":
		_update(s)

func _place(tool: Dictionary) -> void:
	var main = hud.main
	hud.close_window()
	hud.end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.stop_watch()
	main.selected_id = -1
	main.selected_robot = -1
	main.selected_carrier = -1
	if tool.kind == "copy" and main.is_remote():
		tool = tool.merged({"site": true})
	main.set_tool(tool)

func _focus(id: int) -> void:
	var e = hud.main.s.world.find_id(id)
	if e != null:
		hud.expedition_panel.show_stop(e)

func _trace() -> void:
	var main = hud.main
	if main.s.world.find_id(active_line) == null:
		return
	hud.close_window()
	hud.end_flow()
	if main.view == "bench":
		main._leave_bench()
	main.selected_id = active_line
	hud.toggle_flow()

static func _rate(v: Dictionary, it: String) -> float:
	var rate := 0.0
	for out in v.card.outputs:
		if out.item == it:
			rate += out.rate
	return rate

func _build(s) -> void:
	var head := _row(body)
	var icon := TextureRect.new()
	icon.texture = hud.item_icon(item)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(40, 40)
	head.add_child(icon)
	_label(head, B.item_name(item)).add_theme_font_size_override("font_size", 21)
	head.add_child(hud._top(B.t("Recipes"), "recept", func(): hud.show_book(true, item)))
	var copies := {}
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		if v != null and _rate(v, item) > 0:
			copies[e.id] = e
	if not copies.has(active_line):
		active_line = -1 if copies.is_empty() else copies.keys().front()
	var selected := chain.build(self, s, copies)
	var linked := {}
	var partial := false
	for e in copies.values():
		if lines.is_empty():
			body.add_child(hud._group_label(B.t("Lines on the floor")))
		var row := _row(body)
		var title := "%s  v%d" % [B.tname(s.get_module(e.module_id).name), e.version]
		if copies.size() > 1:
			title += "  ·  %d, %d" % [e.x, e.y]
		var name_label := _label(row, title)
		if copies.size() > 1 and e.id == active_line:
			name_label.add_theme_color_override("font_color", hud.ACCENT)
		row.add_child(hud._top(B.t("Show line"), "karta", _focus.bind(e.id)))
		var status: Label = hud._small("")
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(status)
		var graph := selected if e.id == active_line else Graph.trace(s, e, item)
		partial = partial or graph.truncated
		var destinations := []
		var next := {}
		for branch in graph.branches:
			if branch.input or branch.item != item:
				continue
			for id in branch.ends:
				var d = s.world.find_id(id)
				if d != null and d.kind == "sink" and d.role == "depot" and id not in destinations:
					destinations.append(id)
					linked[id] = d
				elif d != null and d.kind == "instance":
					next[id] = B.tname(s.get_module(d.module_id).name)
				elif d != null and d.kind == "sink" and d.role == "store":
					next[id] = B.t("Loading dock")
		lines[e.id] = {"status":status, "ends":destinations, "feeds":next.values()}
	for d in s.depots():
		if d.get("fill_to", {}).has(item):
			linked[d.id] = d
	if partial:
		_note(body, B.t("Long belt network. Some destinations may be missing."))
	var needs_store := not partial and lines.values().any(func(line): return line.ends.is_empty() and line.feeds.is_empty())
	if not linked.is_empty() or needs_store:
		body.add_child(hud._group_label(B.t("Belt input target")))
	for d in linked.values():
		var row := _row(body)
		var label := _label(row, Grid.hub_title(d) if d.has("hub") else B.t("Storage") + "  ·  %d, %d" % [d.x, d.y])
		label.add_theme_font_size_override("font_size", 15)
		var n: Label = hud._small("")
		row.add_child(n)
		var pick := fill_options(hud, d, item)
		row.add_child(pick)
		row.add_child(hud._top("", "karta", _focus.bind(d.id), B.t("Show storage")))
		stores[d.id] = {"count":n, "pick":pick}
	if not stores.is_empty():
		_note(body, B.t(FILL_HELP))
	if needs_store and not s.has_unlock("lager"):
		body.add_child(hud._top(B.t("Research storage"), "forskning", func(): hud._focus_research("lager")))
	elif needs_store:
		var add := _row(body)
		var tip: Label = hud._small(B.t("Run a belt from the line to a storage."))
		tip.size_flags_horizontal = SIZE_EXPAND_FILL
		add.add_child(tip)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add.add_child(hud._top(B.t("Select storage"), "bibliotek", _place.bind({"kind":"lager"})))
	if item in B.RECIPES:
		body.add_child(hud._group_label(B.t("Your designs")))
	var found := false
	for m in s.library:
		var rate := _rate(m.versions[-1], item)
		if rate <= 0:
			continue
		found = true
		_design(s, m, rate)
	if not found and item not in B.RECIPES:
		_note(body, B.t("Place the storage at the end of the supply belt. Withdrawals will restart the belt."))
	elif not found:
		_note(body, B.t("On the drawing board (Tab), make %s and connect it to an output. Seal the design to place it here.") % B.item_name(item).to_lower())

func _library(tool: Dictionary) -> void:
	hud.lib_tab = "hall" if hud.main.s.module_level(tool.module_id) > 1 else "container"
	hud.show_library(true)
	if hud.lib_picker != null:
		hud.lib_picker.search.text = ""
		hud.lib_picker.select_tool(tool)

func _design(s, m: Dictionary, rate: float) -> void:
	var tool := {"kind":"copy", "module_id":m.id}
	var version: Dictionary = m.versions[-1]
	var row := _row(body)
	_label(row, "%s  v%d" % [B.tname(m.name), m.versions.size()])
	var library: Button = hud._top(B.t("Library"), "bibliotek", _library.bind(tool))
	library.name = "Design_" + m.id
	row.add_child(library)
	var place: Button = hud._cta(B.t("Apprentice builds") if hud.main.is_remote() else B.t("Place"), _place.bind(tool), B.t("Select the latest version. You choose the location."), true)
	place.name = "Place_" + m.id
	hud.payment_tip(place, s.tool_cost(tool), tool)
	row.add_child(place)
	var info := _row(body)
	var plan := Control.new()
	plan.custom_minimum_size = Vector2(148, 108)
	plan.draw.connect(hud._draw_design.bind(plan, version))
	info.add_child(plan)
	var stats: RichTextLabel = hud._rich(0)
	stats.size_flags_horizontal = SIZE_EXPAND_FILL
	var inputs := {}
	for p in version.card.inputs:
		inputs[p.item] = inputs.get(p.item, 0.0) + p.rate
	var need := []
	for it in inputs:
		need.append("%s %s" % [hud.dot(it), Report.number(inputs[it])])
	stats.text = B.t("Per minute") + "\n" + "  ".join(need) + "   →   " + hud.dot(item) + " " + Report.number(rate)
	stats.text += "\n" + B.t("Costs") + "   " + hud.cost_bb(s.tool_cost(tool))
	info.add_child(stats)

func _update(s) -> void:
	chain.refresh(s)
	for id in stores:
		var d = s.world.find_id(id)
		var n: int = d.get("inv", {}).get(item, 0)
		var limit: int = d.get("fill_to", {}).get(item, 0)
		var l: Label = stores[id].count
		l.text = str(n) if limit == 0 else "%d / %d" % [n, limit]
		l.add_theme_color_override("font_color", GREEN if limit > 0 and n >= limit else Color("deebf6"))
	for id in lines:
		var e = s.world.find_id(id)
		var f: Dictionary = e.flow
		var l: Label = lines[id].status
		var names: Array = lines[id].feeds.duplicate()
		var full := names.is_empty()
		for dest in lines[id].ends:
			var d = s.world.find_id(dest)
			names.append(Grid.hub_title(d) if d.has("hub") else "%d, %d" % [d.x, d.y])
			if d.get("inv", {}).get(item, 0) < d.get("fill_to", {}).get(item, INF):
				full = false
		l.add_theme_color_override("font_color", GREEN if f.status == "work" or (full and not names.is_empty() and f.status == "block") else AMBER)
		match f.status:
			"noel": l.text = B.t("The grid has no power.")
			"starve": l.text = B.t("Waiting for %s") % B.item_name(f.reason).to_lower() if f.reason in B.ITEMS else B.t("Starting up")
			"block": l.text = B.t("Target reached") if full and not names.is_empty() and f.reason == item else B.t("Output full · add a belt or storage.")
			_: l.text = B.t("Working")
		if not names.is_empty():
			l.text += "   →   " + "  ·  ".join(names)

static func fill_options(ui, d: Dictionary, it: String) -> OptionButton:
	var limit: int = d.get("fill_to", {}).get(it, 0)
	var choices := [[0, B.t("No limit")]]
	for n in [20, 40, 60, 100, 200, 400, 800, 1200, 2000]:
		if n <= Grid.storage_slots(d) * B.STACK:
			choices.append([n, B.t("Fill to %d") % n])
	var pick: OptionButton = ui._options(choices, limit, func(n): ui.main.act("lager_fill", [d.id, it, n]))
	pick.tooltip_text = B.t(FILL_HELP)
	pick.add_theme_font_size_override("font_size", 14)
	return pick

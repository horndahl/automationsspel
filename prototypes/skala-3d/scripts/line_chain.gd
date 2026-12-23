extends RefCounted
## Matningen till en vald kopia. Läs portarna en gång per byggändring.
## Saldo och drift kan sedan ändras utan att bygga om kortet eller spåra banden igen.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Graph = preload("res://scripts/supply_graph.gd")
const Report = preload("res://scripts/production_report.gd")
const GREEN := Color("acd58e")
const AMBER := Color("ffc171")
const BLUE := Color("b4d2e8")

var inputs := []
var line_id := -1
var capacity := 0.0

static func _name(s, e: Dictionary) -> String:
	return "%s  v%d" % [B.tname(s.get_module(e.module_id).name), e.version]

## I planeringsläget kommer takten från ritningen, eller från ett känt
## recept för en maskin. En utställd kopia använder alltid sin egen version.
static func plan(s, it: String) -> Dictionary:
	for m in s.library:
		var v: Dictionary = m.versions[-1]
		if v.card.outputs.any(func(o): return o.item == it and o.rate > 0):
			return {"card":v.card, "name":B.tname(m.name) + "  v%d" % m.versions.size()}
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		if r.output != it or not s.recipe_known(rid):
			continue
		var cycles: float = 60.0 / r.seconds
		var card := {"inputs":[], "outputs":[{"item":it, "rate":cycles * r.count}]}
		for raw in r.inputs:
			card.inputs.append({"item":raw, "rate":cycles * r.inputs[raw]})
		for machine in B.MACHINES.values():
			if machine.fixed == rid or rid in machine.get("recipes", []) or rid in machine.get("by_input", {}).values():
				return {"card":card, "name":B.t(machine.name)}
	return {}

func build(page, s, copies: Dictionary) -> Dictionary:
	var hud = page.hud
	line_id = page.active_line
	var line = copies.get(line_id)
	var placed: bool = line != null
	var graph := {}
	var source := {}
	if placed:
		source = {"card":s.get_version(line.module_id, line.version).card, "name":_name(s, line)}
		graph = Graph.trace(s, line)
	else:
		source = plan(s, page.item)
	if source.is_empty():
		return graph
	for o in source.card.outputs:
		if o.item == page.item:
			capacity += o.rate
	var frame: PanelContainer = hud._surface(Color("142c3d"), 12, 9, Color("345163"))
	page.body.add_child(frame)
	var col: VBoxContainer = hud._column(6)
	frame.add_child(col)
	var head = page._row(col)
	head.add_child(hud._group_label(B.t("Supply line") if placed else B.t("Plan the line")))
	if copies.size() > 1:
		var options := []
		for e in copies.values():
			options.append([e.id, _name(s, e) + "  ·  %d, %d" % [e.x, e.y]])
		var choose: OptionButton = hud._options(options, page.active_line, func(id): page._choose(page.item, id))
		choose.fit_to_longest_item = false
		choose.clip_text = true
		choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choose.add_theme_font_size_override("font_size", 14)
		head.add_child(choose)
	else:
		var title: Label = page._label(head, source.name)
		title.add_theme_font_size_override("font_size", 15)
	if placed:
		var trace: Button = hud._top(B.t("Trace belts"), "flode", page._trace)
		trace.name = "TraceBelts"
		head.add_child(trace)
	var summary = page._row(col)
	var rate: Label = hud._small(B.t("%s  ·  up to %s/min") % [B.item_name(page.item), Report.number(capacity)])
	rate.add_theme_color_override("font_color", GREEN)
	summary.add_child(rate)
	var caption: Label = hud._small(B.t("Connected to") if placed else B.t("Available in your factory"))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	summary.add_child(caption)
	for p in source.card.inputs:
		if p.rate <= 0:
			continue
		var branch := {}
		if placed:
			for route in graph.branches:
				if route.input and route.port == p.port and route.item == p.item:
					branch = route
					break
		_input(page, s, col, p, branch)
	_next(page, s, col, graph)
	return graph

func _input(page, s, col: Control, port: Dictionary, branch: Dictionary) -> void:
	var hud = page.hud
	var it: String = port.item
	var row = page._row(col)
	var open := func():
		if page.rows.has(it):
			page._choose(it)
		else:
			hud.show_book(true, it)
	var product: Button = hud._button(B.item_name(it), open, B.t("Steady production") if page.rows.has(it) else B.t("Recipes"))
	product.icon = hud.item_icon(it)
	product.add_theme_constant_override("icon_max_width", 26)
	product.add_theme_font_size_override("font_size", 14)
	product.alignment = HORIZONTAL_ALIGNMENT_LEFT
	product.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	product.custom_minimum_size.x = 138
	product.clip_text = true
	row.add_child(product)
	var qty: Label = hud._small(Report.number(port.rate) + "/min")
	qty.custom_minimum_size.x = 60
	row.add_child(qty)
	var state: Label = page._label(row, "")
	state.add_theme_font_size_override("font_size", 14)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if line_id >= 0:
		state.draw.connect(_connection.bind(state, not branch.get("ends", []).is_empty()))
	var data := {"item":it, "rate":port.rate, "ends":branch.get("ends", []), "open":branch.get("open", false),
		"status":state, "id":-1, "producer":-1}
	if line_id < 0 or data.open:
		for e in s.containers():
			var v = s.get_version(e.module_id, e.version)
			if v != null and v.card.outputs.any(func(o): return o.item == it and o.rate > 0):
				data.producer = e.id
				break
	var locate: Button = hud._top("", "karta", func():
		if data.id >= 0:
			page._focus(data.id)
		elif it in B.RAW:
			hud.show_ore(it))
	row.add_child(locate)
	data.locate = locate
	inputs.append(data)

## Visa riktningen från källan till inporten. Lämna alltid plats för texten.
static func _connection(label: Label, connected: bool) -> void:
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var end := label.size.x - width - 18
	if end < 56:
		return
	var y := floorf(label.size.y * 0.5)
	var tint := label.get_theme_color("font_color")
	if not connected:
		label.draw_dashed_line(Vector2(4, y), Vector2(end, y), Color(tint, 0.38), 1.5, 6.0)
		return
	label.draw_line(Vector2(4, y), Vector2(end, y), Color(tint, 0.38), 2)
	label.draw_circle(Vector2(end, y), 3.5, tint, true, -1, true)
	for x in range(4, int(end) - 12, 72):
		label.draw_polyline(PackedVector2Array([Vector2(x + 5, y - 4), Vector2(x, y), Vector2(x + 5, y + 4)]), Color(tint, 0.8), 2.0, true)

## Gå till nästa led om dess ritning eller recept verkligen använder varan.
func _next(page, s, col: Control, graph: Dictionary) -> void:
	var next := {}
	for b in graph.get("branches", []):
		if b.input or b.item != page.item:
			continue
		for id in b.ends:
			var dest = s.world.find_id(id)
			if dest != null and dest.kind == "instance":
				for o in s.get_version(dest.module_id, dest.version).card.outputs:
					if o.rate > 0 and o.item != page.item:
						next[o.item] = id
	if next.is_empty():
		var order = s.current_order()
		var choices := ["motor", "kretskort", "sensor", "servo", "tryckkarl", "sondmodul", "laser", "navigator"]
		if order != null and order.item == "manlandare":
			# Behåll plats för optikens båda grenar när ett kort har många användningar.
			choices = ["navigator", "laser", "sensor", "motor", "kretskort", "servo", "tryckkarl", "sondmodul"]
		for it in choices:
			if next.size() >= 2:
				break
			if it not in page.rows or it == page.item:
				continue
			var goal := plan(s, it)
			if not goal.is_empty() and goal.card.inputs.any(func(p): return p.item == page.item and p.rate > 0):
				next[it] = -1
	if next.is_empty():
		return
	var row = page._row(col)
	row.add_child(page.hud._small(B.t("Feeds") if next.values().front() >= 0 else B.t("Build on this")))
	for it in next.keys().slice(0, 2):
		var btn: Button = page.hud._button(B.item_name(it) + "  →", page.hud.production_panel.open_base.bind(it, next[it]))
		btn.name = "Next_" + it
		btn.icon = page.hud.item_icon(it)
		btn.add_theme_constant_override("icon_max_width", 22)
		btn.add_theme_font_size_override("font_size", 14)
		row.add_child(btn)

func refresh(s) -> void:
	for data in inputs:
		var names := []
		var color := BLUE
		data.id = -1
		if not data.ends.is_empty():
			color = GREEN
			for id in data.ends:
				var e = s.world.find_id(id)
				if e == null:
					continue
				if data.id < 0:
					data.id = id
				if e.kind == "sink":
					var n := Grid.stock_free(e, data.item)
					names.append((Grid.hub_title(e) if e.has("hub") else B.t("Storage")) + "  ·  " + str(n))
					if n <= 0:
						color = AMBER
				elif e.kind == "instance":
					names.append(_name(s, e) + ("  ·  " + B.t("Stopped") if e.flow.status != "work" else ""))
					if e.flow.status != "work":
						color = AMBER
				elif e.kind == "drill":
					if e.get("empty", false):
						names.append(B.t("No %s left") % B.item_name(data.item).to_lower())
						color = AMBER
					elif e.get("pw", 1.0) <= 0.0:
						names.append(B.t("Drill without power"))
						color = AMBER
					else:
						names.append(B.t("Drill"))
				else:
					names.append(B.t("Connected"))
		elif line_id >= 0 and not data.open:
			names.append(B.t("Trace limit reached"))
		else:
			if line_id >= 0:
				names.append(B.t("Belt missing"))
				color = AMBER
			if data.producer >= 0:
				data.id = data.producer
				names.append(_name(s, s.world.find_id(data.id)))
			else:
				var total := 0
				for d in s.depots_with(data.item):
					if data.id < 0:
						data.id = d.id
					total += int(d.inv[data.item])
				if total or line_id < 0:
					names.append(B.t("In storage") + "  ·  " + str(total))
		var status: Label = data.status
		var title := "  ·  ".join(names)
		if status.text != title:
			status.text = title
			status.tooltip_text = title
		if status.get_theme_color("font_color") != color:
			status.add_theme_color_override("font_color", color)
		data.locate.disabled = data.id < 0 and data.item not in B.RAW
		if data.id >= 0:
			var e = s.world.find_id(data.id)
			data.locate.tooltip_text = B.t("Show") + "  ·  %d, %d" % [e.x, e.y]
		else:
			data.locate.tooltip_text = B.t("Map") if data.item in B.RAW else ""

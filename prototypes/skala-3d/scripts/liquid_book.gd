extends RefCounted
## Receptbokens vätskeflöden. Vätskor har egna sidor och blir aldrig valbara
## som varor på band, i ryggsäcken eller vid lastkajen.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")

var pages := {}
var solid_uses := {}
var _stamp := []

func refresh(s) -> void:
	var stamp := [s.get_instance_id(), s.item_stamp()]
	if stamp == _stamp:
		return
	_stamp = stamp
	pages.clear()
	solid_uses.clear()
	for vt in B.FLUID_PARTS:
		var part: Dictionary = B.FLUID_PARTS[vt]
		if not s.tool_unlocked({"kind":"vatska", "vt":vt}):
			continue
		for rc in part.get("recipes", [part]):
			for f in rc.get("outs", {}):
				_add(f, "sources", vt, rc)
				for it in rc.get("solid", {}):
					solid_uses.get_or_add(it, []).append(f)
			for f in rc.get("ins", {}):
				_add(f, "uses", vt, rc)
	# Pump, bevattnare och kraftverk arbetar löpande utan satsrecept.
	if s.has_unlock("vatska"):
		_add("vatten", "sources", "pump")
		_add("vatten", "uses", "post")
		if pages.has("naring"):
			_add("naring", "uses", "post")
	if s.has_unlock("biokraft"):
		_add("biodrivmedel", "uses", "biokraft")

func _add(f: String, group: String, vt: String, rc := {}) -> void:
	if not pages.has(f):
		pages[f] = {"sources":[], "uses":[]}
	pages[f][group].append({"vt":vt, "rc":rc})

static func _part(vt: String) -> Dictionary:
	return B.POWER[vt] if vt == "biokraft" else B.FLUID_PARTS[vt]

func matches(f: String, query: String) -> bool:
	if query.is_empty() or B.fluid_name(f).to_lower().contains(query) or B.t("Liquids").to_lower().contains(query):
		return true
	for row in pages[f].sources + pages[f].uses:
		if B.t(_part(row.vt).name).to_lower().contains(query):
			return true
	return false

## Ett befintligt rör leder till sitt innehåll. En maskin leder även när den
## står tom till resultatet av just det recept spelaren har valt.
func focus_for(s, e) -> String:
	if e == null:
		return ""
	if e.kind == "power" and e.ptype == "biokraft":
		return "biodrivmedel"
	if e.kind == "odling":
		return "naring" if pages.has("naring") else "vatten"
	if e.kind != "vatska" or not Grid.has_pipe_port(e):
		return ""
	var rc := Grid.fluid_recipe(e)
	for key in ["outs", "ins"]:
		for f in rc.get(key, {}):
			if pages.has(f):
				return f
	for net in s.nets_at(e):
		if pages.has(net.kind):
			return net.kind
	if pages.has(e.get("fk", "")):
		return e.fk
	if e.vt == "post" and pages.has("naring"):
		return "naring"
	return "vatten"

func intro(f: String) -> String:
	match f:
		"naring":
			return B.t("Run a separate nutrient pipe to an irrigator within %d tiles of a planter bed. The trees grow twice as fast.") % B.POST_RADIUS
		"vatten":
			return B.t("Place a pump at a lake or melt ice. Run a pipe to an irrigator or a machine that needs water.")
		"rasav":
			return B.t("Feed sap bark into an extractor by belt. Pipe the raw sap to a distiller to make biofuel.")
		"biodrivmedel":
			return B.t("Pipe biofuel into a bottling plant. Supply pressure vessels by belt and take the fuel cells out on another belt.")
		"tjarharts":
			return B.t("Send tar resin to a cracker. Choose solid resin for a belt output, or add water to make biofuel.")
	return ""

func build(hud, f: String) -> void:
	var parent: VBoxContainer = hud.book_right
	var body := GridContainer.new()
	body.columns = 1
	body.add_theme_constant_override("h_separation", 14)
	body.add_theme_constant_override("v_separation", 12)
	body.resized.connect(func(): body.columns = 2 if body.size.x >= 760 else 1)
	parent.add_child(body)
	for group in ["uses", "sources"]:
		if pages[f][group].is_empty():
			continue
		var col: VBoxContainer = hud._column(7)
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		body.add_child(col)
		col.add_child(hud._group_label(B.t("Used for") if group == "uses" else B.t("How to make it")))
		for row in pages[f][group]:
			_card(hud, col, f, row.vt, row.rc)
		if group == "uses" and hud.main.s.has_unlock("vatska"):
			_pipes(hud, col)

func _pipes(hud, col: VBoxContainer) -> void:
	col.add_child(hud._group_label(B.t("Connecting pipes")))
	var tools := HBoxContainer.new()
	col.add_child(tools)
	for vt in ["ror", "rorbro"]:
		var part: Dictionary = B.FLUID_PARTS[vt]
		var tool := {"kind":"vatska", "vt":vt}
		var pick := _pick(hud, tool, part, B.t(part.name))
		pick.name = "Choose_" + vt
		pick.icon = hud.Models.icons.tool_icon(tool)
		pick.add_theme_constant_override("icon_max_width", 32)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(pick)
	for text in [B.t("Keep different liquids in separate pipes. Click an empty pipe to mark which liquid it accepts."), hud.fluid_about("rorbro")]:
		var tip: Label = hud._grey(text)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(tip)

static func _pick(hud, tool: Dictionary, part: Dictionary, caption: String) -> Button:
	var pick: Button = hud._button(caption, func():
		hud.close_window()
		if hud.main.view == "bench":
			hud.main.toggle_bench(true)
		hud.main.set_tool(tool), B.t("Costs: %s") % B.cost_label(part.cost))
	pick.add_theme_font_size_override("font_size", 13)
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud.payment_tip(pick, part.cost, tool)
	return pick

static func _measure(f: String, vt: String, rc: Dictionary) -> String:
	if vt == "pump":
		return "%d L/min" % (B.PUMP_RATE * 60)
	if vt == "post":
		return B.t("Up to %d L/min per bed") % (60 / B.POST_EVERY)
	if vt == "biokraft":
		return B.t("%d L/min at full load") % (B.TICKS_PER_MIN / B.POWER.biokraft.fuel_ticks)
	var amount: int = rc.outs.get(f, rc.ins.get(f, 0))
	return "%d s  ·  %d L/min" % [rc.seconds, 60 * amount / rc.seconds]

static func _note(vt: String, f: String) -> String:
	match vt:
		"post":
			if f == "naring":
				return B.t("Uses 1 L per bed every %d s while trees grow or soil needs replenishing. Nutrient also restores soil fertility.") % B.POST_EVERY
			return B.t("Restores soil fertility within %d tiles. A bed uses 1 L every %d s only when needed.") % [B.POST_RADIUS, B.POST_EVERY]
		"pump", "biokraft":
			return B.t("Connect the pump to power and place a pipe next to it.") if vt == "pump" else B.t("Connect a biofuel pipe or tank directly to the plant.")
		"fraktionator":
			return B.t("All three outputs run together. Give each its own marked pipe. If one fills up, all three stop.")
		"spjalkare":
			return B.t("Select this recipe on the cracker.")
	return ""

func _card(hud, parent: Control, f: String, vt: String, rc: Dictionary) -> void:
	var part := _part(vt)
	var tool := {"kind":"power", "ptype":vt} if vt == "biokraft" else {"kind":"vatska", "vt":vt}
	var card: PanelContainer = hud._surface(Color("14283b"), 12, 10, Color("2c435a"))
	card.name = "Liquid_" + vt
	parent.add_child(card)
	var col: VBoxContainer = hud._column(6)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var image := TextureRect.new()
	image.texture = hud.Models.icons.tool_icon(tool)
	image.custom_minimum_size = Vector2(48, 48)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(image)
	var title: VBoxContainer = hud._column(0)
	head.add_child(title)
	var name_label: Label = hud._h(B.t(part.name))
	name_label.add_theme_font_size_override("font_size", 16)
	title.add_child(name_label)
	var stats := _measure(f, vt, rc)
	if part.has("kw"):
		stats += "  ·  %d kW" % part.kw
	title.add_child(hud._grey(stats))
	var pick := _pick(hud, tool, part, B.t("Select building"))
	pick.name = "ChooseBuilding"
	head.add_child(pick)
	if not rc.is_empty():
		_materials(hud, col, f, B.t("IN"), rc.solid, rc.ins)
		_materials(hud, col, f, B.t("OUT"), rc.get("items", {}), rc.outs)
	var text := _note(vt, f)
	if not text.is_empty():
		var note: Label = hud._grey(text)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(note)

static func _materials(hud, parent: Control, f: String, label: String, items: Dictionary, fluids: Dictionary) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var title: Label = hud._group_label(label)
	title.custom_minimum_size.x = 34
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	for it in items.keys() + fluids.keys():
		var btn: Button = hud._item_button(it)
		btn.name = "Ingredient_" + it
		var amount := "%d L" % fluids[it] if fluids.has(it) else str(items[it])
		btn.text = amount + " " + btn.text.strip_edges()
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_constant_override("icon_max_width", 20)
		btn.flat = false
		if it == f:
			btn.add_theme_stylebox_override("normal", hud._flat(Color("214153"), Color("498078"), 8, 4))
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flow.add_child(btn)

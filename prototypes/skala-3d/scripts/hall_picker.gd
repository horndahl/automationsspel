extends VBoxContainer
## Hallens bibliotek. Filtrering och val återanvänder samma knappar.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")

var search := LineEdit.new()
var grid := GridContainer.new()
var counter: Label
var empty: Label
var buttons := {}
var _active := ""

static func product_icon(hud, m: Dictionary) -> Texture2D:
	var outputs: Array = m.versions[-1].card.outputs
	if not outputs.is_empty():
		return hud.item_icon(outputs[0].item)
	return Models.icons.tool_icon({"kind": "copy", "module_id": m.id})

func setup(hud, query: String) -> void:
	name = "HallPicker"
	add_theme_constant_override("separation", 6)
	var modules := []
	var counts := {}
	for m in hud.main.s.library:
		if m.versions[-1].get("level", 1) >= hud.main.s.bench_level():
			continue
		var title := B.tname(m.name)
		modules.append({"title": title, "m": m})
		counts[title] = counts.get(title, 0) + 1
	modules.sort_custom(func(a, b):
		var order: int = a.title.naturalnocasecmp_to(b.title)
		return a.m.id.naturalnocasecmp_to(b.m.id) < 0 if order == 0 else order < 0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)
	counter = hud._group_label("")
	head.add_child(counter)
	var help := Label.new()
	help.text = "?"
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_stylebox_override("normal", hud._flat(Color("2a4259"), Color("54748e"), 5, 1))
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help.mouse_filter = Control.MOUSE_FILTER_PASS
	help.tooltip_text = B.t("Pick a container here or in the toolbar. Its cost is included when you build the hall.\nUse the port tools on the edge and connect the ports with belts.\nClick a port to change its item. Right-click to remove it. Test inputs are unlimited.")
	head.add_child(help)
	search.name = "HallSearch"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.placeholder_text = B.t("Name or product")
	search.tooltip_text = search.placeholder_text + "  (Ctrl+F)"
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 14)
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_value): search.release_focus())
	search.visible = modules.size() > 4
	head.add_child(search)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	var group := ButtonGroup.new()
	var ordinal := {}
	for row in modules:
		var title: String = row.title
		if counts[title] > 1:
			ordinal[title] = ordinal.get(title, 0) + 1
			title += "  ·  %d" % ordinal[title]
		var button := _card(hud, row.m, title)
		button.button_group = group
		buttons[row.m.id] = button
		grid.add_child(button)
	empty = hud._grey(B.t("No matches. Try another item."))
	add_child(empty)
	search.text = query if search.visible else ""
	_filter(search.text)
	select_tool(hud.main.tool)

func _card(hud, m: Dictionary, title: String) -> Button:
	var version: Dictionary = m.versions[-1]
	var card: Dictionary = version.card
	var outputs := []
	var inputs := []
	for pair in [[card.outputs, outputs], [card.inputs, inputs]]:
		for part in pair[0]:
			pair[1].append("%s %.0f/min" % [B.item_name(part.item), part.rate])
	var tip := "%s  ·  v%d\n" % [title, m.versions.size()] + B.t("Gives: %s\nNeeds: %s") % [
		", ".join(outputs) if not outputs.is_empty() else "–", ", ".join(inputs) if not inputs.is_empty() else B.t("nothing")]
	var tool := {"kind": "copy", "module_id": m.id}
	var btn: Button = hud._button("", func():
		search.release_focus()
		hud.main.set_tool(tool), tip)
	btn.name = "HallChoice_" + m.id
	btn.set_meta("query", (title + " " + " ".join(card.outputs.map(func(o): return B.item_name(o.item)))).to_lower())
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 42)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	var icon := TextureRect.new()
	icon.texture = product_icon(hud, m)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(6, 5)
	icon.size = Vector2(32, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon)
	var size := Grid.box_size(version.frame)
	var rate := "–" if outputs.is_empty() else "%.0f/min" % card.outputs[0].rate
	if outputs.size() > 1:
		rate += " +%d" % (outputs.size() - 1)
	for i in 2:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = title if i == 0 else "%s  ·  %d×%d" % [rate, size.x, size.y]
		label.add_theme_font_size_override("font_size", 14 if i == 0 else 12)
		label.add_theme_color_override("font_color", Color("edf6ff") if i == 0 else Color("a6c4d9"))
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_child(label)
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		label.offset_left = 44
		label.offset_right = -5
		label.offset_top = 2 if i == 0 else 22
	return btn

func select_tool(tool: Dictionary) -> void:
	var mid: String = tool.get("module_id", "") if tool.kind == "copy" else ""
	if mid == _active:
		return
	if buttons.has(_active):
		buttons[_active].set_pressed_no_signal(false)
	_active = mid
	if buttons.has(mid):
		buttons[mid].set_pressed_no_signal(true)

func _filter(text: String) -> void:
	var q := text.strip_edges().to_lower()
	var shown := 0
	for btn in buttons.values():
		btn.visible = q.is_empty() or q in btn.get_meta("query")
		if btn.visible:
			shown += 1
	counter.text = (B.t("Containers (%d)") % shown).to_upper()
	empty.visible = shown == 0

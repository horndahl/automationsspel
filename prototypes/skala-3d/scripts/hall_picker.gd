extends VBoxContainer
## Samma sökbara rutnät på ritbordet och i biblioteket. Knapparna byggs en gång.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")
const Catalog = preload("res://scripts/build_catalog.gd")

signal selected(id: String)

var search := LineEdit.new()
var grid := GridContainer.new()
var counter: Label
var empty: Label
var buttons := {}
var active := ""
var category := ""
var ready_only := false
var parts := {}
var _scroll: ScrollContainer
var _library := false
var _large := false

static func product_icon(hud, m: Dictionary) -> Texture2D:
	var outputs: Array = m.versions[-1].card.outputs
	if not outputs.is_empty():
		return hud.item_icon(outputs[0].item)
	return Models.icons.tool_icon({"kind": "copy", "module_id": m.id})

func setup(hud, query: String) -> void:
	name = "HallPicker"
	var entries := []
	for m in hud.main.s.library:
		if m.versions[-1].get("level", 1) < hud.main.s.bench_level():
			entries.append(["modul", m])
	_build(hud, entries, query)
	select_tool(hud.main.tool)

func setup_library(hud, entries: Array, query: String, initial: String) -> void:
	name = "LibraryPicker"
	_library = true
	_large = hud.root.size.y >= 800
	active = initial
	_build(hud, entries, query)
	if buttons.has(active):
		_scroll.ensure_control_visible.call_deferred(buttons[active])

func _build(hud, entries: Array, query: String) -> void:
	add_theme_constant_override("separation", 8 if _library else 6)
	var modules := []
	var counts := {}
	for entry in entries:
		var m: Dictionary = entry[1]
		var title: String = m.name if entry[0] == "build" else B.tname(m.name)
		if entry[0] == "build":
			parts[m.id] = m
		modules.append({"title": title, "m": m, "template": entry[0] == "mall"})
		counts[title] = counts.get(title, 0) + 1
	modules.sort_custom(func(a, b):
		if not parts.is_empty() and a.m.ready != b.m.ready:
			return a.m.ready
		var order: int = a.title.naturalnocasecmp_to(b.title)
		return a.m.id.naturalnocasecmp_to(b.m.id) < 0 if order == 0 else order < 0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)
	counter = hud._group_label("")
	head.add_child(counter)
	if not _library:
		var help: Button = hud.help_card.badge(B.t("Containers"), B.t("Pick a container here or in the toolbar. Its cost is included when you build the hall.\nUse the port tools on the edge and connect the ports with belts.\nClick a port to change its item. Right-click to remove it. Test inputs are unlimited."), "HallPicker")
		head.add_child(help)
	search.name = "LibrarySearch" if _library else "HallSearch"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.placeholder_text = B.t("Find a building, machine or vehicle") if not parts.is_empty() else B.t("Name or product")
	search.tooltip_text = search.placeholder_text + "  (Ctrl+F)"
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 16 if _library else 14)
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_value): search.release_focus())
	search.visible = _library or modules.size() > 4
	head.add_child(search)
	if not parts.is_empty():
		var filters := HBoxContainer.new()
		var choices := [["", B.t("All categories")]]
		for group in Catalog.GROUPS:
			choices.append([group, B.t(group)])
		var groups: OptionButton = hud._options(choices, category, func(value):
			category = value
			_filter(search.text))
		groups.name = "BuildCategory"
		groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filters.add_child(groups)
		var available: Button = hud._button(B.t("Unlocked only"), func():
			ready_only = not ready_only
			_filter(search.text))
		available.name = "BuildAvailable"
		available.toggle_mode = true
		available.button_pressed = ready_only
		filters.add_child(available)
		add_child(filters)
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8 if _library else 6)
	grid.add_theme_constant_override("v_separation", 6 if _large else 4)
	if _library:
		head.move_child(search, 0)
		_scroll = hud._scroll(0, 130)
		add_child(_scroll)
		_scroll.add_child(grid)
		_scroll.resized.connect(func():
			grid.columns = clampi(int((_scroll.size.x - 12) / 218), 2, 5))
	else:
		add_child(grid)
	var choices_group := ButtonGroup.new()
	var ordinal := {}
	for row in modules:
		var title: String = row.title
		if counts[title] > 1:
			ordinal[title] = ordinal.get(title, 0) + 1
			title += "  ·  %d" % ordinal[title]
		var button: Button
		if not parts.is_empty():
			var m: Dictionary = row.m
			var group := B.t(m.group)
			var info := group if m.ready else B.t("locked").capitalize() + "  ·  " + group
			var tip := Catalog.about(hud, m) if m.ready else info
			button = _button(hud, m.id, title, info, title + "\n" + tip, title + " " + group, Catalog.icon(hud, m))
			if not m.ready:
				button.get_child(0).modulate.a = 0.55
				button.get_child(2).add_theme_color_override("font_color", Color("edbd8a"))
		else:
			button = _template(hud, row.m, title) if row.template else _card(hud, row.m, title)
		button.button_group = choices_group
		buttons[row.m.id] = button
		grid.add_child(button)
	empty = hud._grey(B.t("No matches. Try another filter or clear the search.") if _library else B.t("No matches. Try another item."))
	add_child(empty)
	search.text = query if search.visible else ""
	_filter(search.text)

func _template(hud, m: Dictionary, title: String) -> Button:
	var info := B.t("Template · %d parts · %d × %d") % [m.parts.size(), m.w, m.h]
	return _button(hud, m.id, title, info, title + "\n" + info, title, hud.ui_icon("bibliotek"))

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
	var size := Grid.box_size(version.frame)
	var rate := "–" if outputs.is_empty() else "%.0f/min" % card.outputs[0].rate
	if outputs.size() > 1:
		rate += " +%d" % (outputs.size() - 1)
	var info := "%s  ·  %d×%d" % [rate, size.x, size.y]
	if _library and version.get("level", 1) >= 2:
		info = B.t("Hall") + "  ·  " + info
	var query := title + " " + " ".join(card.outputs.map(func(o): return B.item_name(o.item)))
	return _button(hud, m.id, title, info, tip, query, product_icon(hud, m))

func _button(hud, id: String, title: String, info: String, tip: String, query: String, texture: Texture2D) -> Button:
	var btn: Button = hud._button("", func():
		search.release_focus()
		if _library:
			_select(id)
		else:
			hud.main.set_tool({"kind": "copy", "module_id": id}), tip)
	btn.name = ("LibraryChoice_" if _library else "HallChoice_") + id
	btn.set_meta("query", query.to_lower())
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 50 if _large else 44 if _library else 42)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(6, 5)
	icon.size = Vector2(40, 40) if _large else Vector2(32, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon)
	for i in 2:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = title if i == 0 else info
		label.add_theme_font_size_override("font_size", (14 if i == 0 else 12) + (1 if _library else 0))
		label.add_theme_color_override("font_color", Color("edf6ff") if i == 0 else Color("a6c4d9"))
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_child(label)
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		label.offset_left = 52 if _large else 44
		label.offset_right = -5
		label.offset_top = (2 if i == 0 else 22) + (3 if _large else 0)
	return btn

func select_tool(tool: Dictionary) -> void:
	_select(tool.get("module_id", "") if tool.kind == "copy" else "")

func _select(id: String) -> void:
	if active == id:
		return
	if buttons.has(active):
		buttons[active].set_pressed_no_signal(false)
	active = id
	if buttons.has(id):
		buttons[id].set_pressed_no_signal(true)
	if _library:
		selected.emit(id)

func _filter(text: String) -> void:
	var q := text.strip_edges().to_lower()
	var shown := 0
	var first := ""
	for id in buttons:
		var btn: Button = buttons[id]
		btn.visible = q.is_empty() or q in btn.get_meta("query")
		if not parts.is_empty():
			btn.visible = btn.visible and (category == "" or parts[id].group == category) and (not ready_only or parts[id].ready)
		if btn.visible:
			if shown == 0:
				first = id
			shown += 1
	empty.visible = shown == 0
	if _library:
		counter.text = B.t("%d of %d shown") % [shown, buttons.size()]
		_scroll.visible = shown > 0
		_scroll.scroll_vertical = 0
		if not buttons.has(active) or not buttons[active].visible:
			_select(first)
		else:
			buttons[active].set_pressed_no_signal(true)
	else:
		counter.text = (B.t("Containers (%d)") % shown).to_upper()

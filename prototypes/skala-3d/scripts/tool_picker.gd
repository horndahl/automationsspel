extends PanelContainer
## Verktygsradens radväljare, snabbmeny och redigering delar samma katalog.
## Endast tioraden ritas i normalläget. Stora bibliotek byggs ut vid klick.
const B = preload("res://scripts/sim/balance.gd")
const Rows = preload("res://scripts/tool_rows.gd")
const Models = preload("res://scripts/models.gd")

var hud
var layout: Rows
var view := "floor"
var slots := []
var catalog := []
var buttons := []
var customise: Button
var caption: Label
var box: VBoxContainer
var list: GridContainer
var slot := 1
var editing := false
var section := 0

## De tre första beställningarna. Behåll index på samtliga tio knappar
## även när en grupp inte syns. Egna rader visas alltid som spelaren valt.
var garage := false
var expanded := false
var reveal: Button
var next_slot := -1
var anchor_width := 0.0
var next_count: Label
var _world := 0

func _toggle_garage() -> void:
	expanded = not expanded
	hud.refresh_tools()

func _garage_view(s, width: int) -> void:
	if _world != s.get_instance_id():
		_world = s.get_instance_id()
		expanded = false
	var default_row: bool = s.phase == "bench" and layout.index(view) == 0 and layout.rows[view][0] == Rows.DEFAULTS[view][0]
	garage = default_row and not expanded
	reveal.visible = default_row
	reveal.text = B.t("Show all") if garage else B.t("Show fewer")
	caption.visible = not hud.streamlined() and not reveal.visible
	next_count = null
	anchor_width = 0.0
	next_slot = -1
	if not garage:
		return
	# Förankra raden kring mitten av bänkfasen. Nya verktyg växer åt höger.
	anchor_width = buttons[0].get_parent().get_combined_minimum_size().x + 24 + (4 if view == "floor" else 6) * (width + hud.tools_box.get_theme_constant("separation"))
	for i in slots.size():
		if skip(i):
			next_slot = i
			break

func skip(i: int) -> bool:
	# Press och dragverk har egna knappar. Visa inte maskinerna dubbelt.
	return garage and (slots[i].choice.is_empty() or slots[i].id == "@machine" or not hud.main.s.tool_unlocked(slots[i].choice.tool))

func short_slot(i: int, width: int, mini: bool) -> Button:
	var s = hud.main.s
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = true
	b.hide()
	if i != next_slot or mini or s.has_unlock("floor"):
		return b
	var order = s.current_order()
	if order == null or order.kind != "count":
		return b
	# När delaren blir tillgänglig tar den över sin plats, utan att
	# knapparna för borren eller pressen behöver flyttas.
	var tools := []
	var names := []
	if "drill" in order.unlocks:
		tools.append({"kind":"drill"})
		names.append(B.t("Drill"))
	elif "montering" in order.unlocks:
		tools.append({"kind":"splitter"})
		tools.append({"kind":"machine", "mtype":"montering"})
		names.append(B.t("Splitter"))
		names.append(B.t("Assembler"))
	elif "floor" in order.unlocks:
		tools.append({"kind":"copy"})
		names.append(B.t("Sealing"))
	else:
		return b
	b.show()
	b.name = "NextUnlock"
	b.custom_minimum_size = Vector2(width, 104)
	b.add_theme_stylebox_override("disabled", hud._flat(Color("162b3a"), Color("486456"), 3, 3))
	b.tooltip_text = B.t("Next unlock") + "  ·  " + " + ".join(names) + "\n" + B.t(order.text)
	var col: VBoxContainer = hud._column(1)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var title: Label = hud._group_label(B.t("Next"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("b0d699"))
	col.add_child(title)
	for n in names.size():
		var row: BoxContainer = VBoxContainer.new() if tools.size() == 1 else HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		col.add_child(row)
		var texture := TextureRect.new()
		texture.texture = Models.icons.tool_icon(tools[n])
		texture.custom_minimum_size = Vector2.ONE * (36 if tools.size() == 1 else 23)
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(texture)
		var label: Label = hud._small(names[n])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 12)
		row.add_child(label)
	next_count = hud._small("")
	next_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_count.add_theme_font_size_override("font_size", 12)
	next_count.add_theme_color_override("font_color", Color("b0d699"))
	col.add_child(next_count)
	update_goal()
	return b

func update_goal() -> void:
	if next_count != null:
		var s = hud.main.s
		var order = s.current_order()
		if order != null:
			next_count.text = "%d/%d %s" % [s.order_count, order.amount, B.item_name(order.item).to_lower()]

func setup(ui) -> VBoxContainer:
	hud = ui
	layout = hud.main.tool_rows
	hide()
	mouse_force_pass_scroll_events = false
	add_theme_stylebox_override("panel", hud._flat(Color("101f30"), hud.EDGE, 12, 10))
	box = hud._column(8)
	add_child(box)
	var side: VBoxContainer = hud._column(5)
	side.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	caption = hud._group_label(B.t("Tool row"))
	caption.tooltip_text = B.t("Shift+wheel")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(caption)
	reveal = hud._button("", _toggle_garage, B.t("Switch between the starter tools and the full row."))
	reveal.add_theme_font_size_override("font_size", 13)
	reveal.custom_minimum_size.y = 25
	side.add_child(reveal)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	side.add_child(line)
	for i in Rows.DEFAULTS.floor.size():
		var b: Button = hud._button(B.t("Row %d") % (i + 1), switch_to.bind(i))
		b.add_theme_font_size_override("font_size", 12)
		b.mouse_entered.connect(_row_tip.bind(i))
		b.custom_minimum_size = Vector2(46, 29)
		# Behåll plats för siffran också när knappen är nedtryckt.
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var style: StyleBoxFlat = hud.root.get_theme_stylebox(state, "Button").duplicate()
			style.content_margin_left = 3
			style.content_margin_right = 3
			b.add_theme_stylebox_override(state, style)
		b.toggle_mode = true
		line.add_child(b)
		buttons.append(b)
	customise = hud._button(B.t("Customise"), func():
		if visible and editing:
			hide()
		else:
			open_editor(slot), B.t("Right-click a slot to change it. Shift+wheel switches rows."))
	customise.toggle_mode = true
	customise.add_theme_font_size_override("font_size", 13)
	customise.custom_minimum_size.y = 28
	side.add_child(customise)
	visibility_changed.connect(_mark)
	return side

func refresh(items: Array, width: int) -> Array:
	hide()
	var s = hud.main.s
	view = "floor" if hud.main.view == "floor" else ("hall" if s.bench_level() >= 2 else "bench")
	catalog = items
	slots = layout.resolve(view, catalog, s, hud.main.tool)
	_garage_view(s, width)
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i == layout.index(view))
	return slots

## Visa kortkommandona utan att byta rad eller ändra senaste gruppval.
func _row_tip(i: int) -> void:
	var lines := [B.t("Row %d  ·  Shift+wheel") % (i + 1)]
	var s = hud.main.s
	var preview := layout.resolve(view, catalog, s, hud.main.tool, i)
	for k in preview.size():
		var entry: Dictionary = preview[k].choice
		if not entry.is_empty() and s.tool_unlocked(entry.tool):
			lines.append("%d    %s" % [(k + 1) % 10, entry.label])
	buttons[i].tooltip_text = "\n".join(lines)

func step(delta: int) -> void:
	switch_to(layout.index(view) + delta)

func switch_to(n: int) -> void:
	var reopen := visible and editing
	layout.switch(view, n)
	_changed()
	if reopen:
		open_editor(slot)

func _changed() -> void:
	if hud.main._tool_save != null:
		hud.main._tool_save.start(0.45)
	hud.refresh_tools()

func assign(id: String) -> void:
	layout.assign(view, slot, id)
	_changed()

func _reset() -> void:
	layout.reset(view, slot)
	_changed()

func icon(t: Dictionary) -> Texture2D:
	if t.kind == "copy":
		return hud.HallPicker.product_icon(hud, hud.main.s.get_module(t.module_id))
	return Models.icons.tool_icon(t)

func empty_button(i: int, width: int, mini: bool) -> Button:
	var id: String = slots[i].id
	var label := B.t(Rows.GROUPS[id]) if Rows.GROUPS.has(id) else B.t("Empty slot")
	var b: Button = hud._button("+" if mini else "+\n" + label, open_editor.bind(i))
	b.custom_minimum_size = Vector2(width, 56 if mini else 104)
	b.clip_text = true
	b.add_theme_stylebox_override("normal", hud._flat(Color("122436"), Color("31485d"), 2, 4))
	b.add_theme_font_size_override("font_size", 13 if not mini else 18)
	b.add_theme_color_override("font_color", Color("8baabf"))
	b.tooltip_text = B.t("Click to choose a tool or group.") if id == "" else B.t("Not available yet. Click to choose another shortcut.")
	var key: Label = hud._keycap(str((i + 1) % 10))
	key.position = Vector2(3, 3)
	key.add_theme_font_size_override("font_size", 11)
	b.add_child(key)
	return b

func decorate(b: Button, i: int, mini: bool) -> void:
	b.pressed.connect(func():
		b.set_pressed_no_signal(hud._same_tool(hud.main.tool, slots[i].choice.tool))
		hud.main.play("click", -14)
		activate(i))
	if slots[i].options.is_empty() or garage:
		return
	var title := B.t(Rows.GROUPS[slots[i].id])
	var menu: Button = hud._button("▴" if mini else title + "  ▴", _toggle_group.bind(i))
	menu.tooltip_text = title + "  ·  " + B.t("Choose a tool in this group")
	menu.add_theme_font_size_override("font_size", 11 if mini or b.custom_minimum_size.x < 104 else 12)
	menu.add_theme_color_override("font_color", Color("bde4f2"))
	menu.add_theme_stylebox_override("normal", hud._flat(Color("2c495f"), Color.TRANSPARENT, 2, 1))
	menu.add_theme_stylebox_override("hover", hud._flat(Color("40728c"), Color.TRANSPARENT, 2, 1))
	for state in ["pressed", "disabled", "hover_pressed"]:
		menu.add_theme_stylebox_override(state, hud._flat(Color("34556b"), Color.TRANSPARENT, 2, 0))
	menu.clip_text = true
	menu.position = Vector2(23, 3)
	menu.set_deferred("size", Vector2(b.custom_minimum_size.x - 26, 16 if mini else 19))
	b.add_child(menu)

func activate(i: int) -> void:
	if slots.is_empty():
		return
	if garage and (not hud.tools_box.get_child(i).visible or i == next_slot):
		_toggle_garage()
	var entry: Dictionary = slots[i]
	if (visible and editing and i > 0) or entry.choice.is_empty():
		open_editor(i)
	elif not entry.options.is_empty() and (hud._same_tool(hud.main.tool, entry.choice.tool) or not hud.main.s.tool_unlocked(entry.choice.tool)):
		_toggle_group(i)
	else:
		hide()
		hud.main.set_tool(entry.choice.tool)

## Inga klick genom menyn till fabriken. Lämna sökfält, andra fönster,
## rullistor och pågående banddrag åt deras vanliga styrning.
func intercept(ev: InputEvent) -> bool:
	if not (ev is InputEventMouseButton or (visible and ev is InputEventKey)):
		return false
	if hud.window_visible() or hud.menu_visible() or hud.confirm == null or hud.confirm.visible:
		return false
	if ev is InputEventKey and ev.pressed and not ev.echo and visible:
		if ev.keycode == KEY_ESCAPE:
			hide()
			return true
		if not hud.main._typing() and (ev.keycode < KEY_0 or ev.keycode > KEY_9) and ev.keycode not in [KEY_SHIFT, KEY_CTRL]:
			hide()
	if not (ev is InputEventMouseButton and ev.pressed):
		return false
	if visible and get_global_rect().has_point(ev.position):
		return false
	if hud.tools_panel.get_global_rect().has_point(ev.position):
		if ev.shift_pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if hud.main.drag == null and not hud.main._typing():
				step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return true
		if ev.button_index == MOUSE_BUTTON_RIGHT or (visible and editing and ev.button_index == MOUSE_BUTTON_LEFT):
			for i in range(1, hud.tools_box.get_child_count()):
				if hud.tools_box.get_child(i).visible and hud.tools_box.get_child(i).get_global_rect().has_point(ev.position):
					open_editor(i)
					return true
	elif visible and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		hide()
		return hud.get_viewport().gui_get_hovered_control() == null
	return false

func _mark() -> void:
	customise.set_pressed_no_signal(visible and editing)
	for i in hud.tools_box.get_child_count():
		hud.tools_box.get_child(i).self_modulate = Color("ffc477") if visible and slot == i else Color.WHITE

func _toggle_group(i: int) -> void:
	if visible and slot == i and not editing:
		hide()
		return
	_begin(i, false, B.t(Rows.GROUPS[slots[i].id]))
	var choices: Array = slots[i].options
	_choices(choices, 1 if choices.size() <= 6 else 2)
	box.add_child(hud._button(B.t("Customise slot %d") % ((i + 1) % 10), open_editor.bind(i)))
	_place()

func _begin(i: int, edit: bool, title: String) -> void:
	hud.main.cancel_pointer()
	hud.get_viewport().gui_release_focus()
	slot = i
	editing = edit
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	var name_label: Label = hud._h(title)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	head.add_child(hud._top("", "stang", hide, B.t("Close") + "  Esc"))
	box.add_child(head)

func _place() -> void:
	show()
	_mark()
	reset_size()
	# Även ett direkt kortkommando efter radbyte ska fästa vid den nya knappen.
	_position_menu()
	_position_menu.call_deferred()

func _position_menu() -> void:
	if not visible or slot < 0 or slot >= hud.tools_box.get_child_count():
		return
	var root_size: Vector2 = hud.root.size
	var target: Rect2 = hud.tools_box.get_child(slot).get_global_rect()
	var cx := root_size.x / 2.0 if editing else target.get_center().x
	var bottom: float = hud.tools_panel.get_global_rect().position.y - 8
	var scale_factor := minf(1.0, minf((root_size.x - 16) / size.x, (bottom - 8) / size.y))
	scale = Vector2.ONE * scale_factor
	position = Vector2(clampf(cx - size.x * scale.x / 2, 8, root_size.x - size.x * scale.x - 8), bottom - size.y * scale.y).round()

func open_editor(i: int, tab := -1) -> void:
	if i == 0:
		return
	if garage:
		_toggle_garage()
	if tab >= 0:
		section = tab
	elif not visible or not editing:
		section = 0
	_begin(i, true, B.t("Row %d   ·   Slot %d") % [layout.index(view) + 1, (i + 1) % 10])
	var tabs := HBoxContainer.new()
	var labels := [B.t("Groups"), B.t("Tools"), B.t("Designs")]
	for k in labels.size():
		if k == 2 and not catalog.any(func(p): return p.tool.kind == "copy"):
			continue
		var b: Button = hud._button(labels[k], open_editor.bind(i, k))
		b.toggle_mode = true
		b.button_pressed = k == section
		tabs.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	tabs.add_child(hud._button(B.t("Clear slot"), assign.bind("")))
	tabs.add_child(hud._button(B.t("Restore slot"), _reset))
	box.add_child(tabs)
	var choices := []
	if section == 0:
		for id in Rows.GROUPS:
			var group := catalog.filter(func(p): return Rows.group(p.tool) == id)
			if not group.is_empty():
				choices.append({"label": B.t(Rows.GROUPS[id]), "tool": group[0].tool, "group": id, "members": group})
	else:
		choices = catalog.filter(func(p): return p.tool.kind != "select" and (p.tool.kind == "copy") == (section == 2))
	_choices(choices, 3)
	box.add_child(hud._small(B.t("Choose a shortcut above or click another slot in the row.")))
	_place()

func _choices(choices: Array, cols: int) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var h := clampi(int(hud.root.size.y) - 342, 110, 340)
	scroll.custom_minimum_size = Vector2(cols * 226 + 14, mini(ceili(float(choices.size()) / cols) * 50, h))
	list = GridContainer.new()
	list.columns = cols
	list.add_theme_constant_override("h_separation", 5)
	list.add_theme_constant_override("v_separation", 4)
	scroll.add_child(list)
	if choices.size() > 12:
		var search := LineEdit.new()
		search.placeholder_text = B.t("Filter by name")
		search.clear_button_enabled = true
		search.text_changed.connect(func(q):
			for b in list.get_children():
				b.visible = b.text.to_lower().contains(q.strip_edges().to_lower())
			scroll.scroll_vertical = 0)
		box.add_child(search)
	box.add_child(scroll)
	var s = hud.main.s
	for p in choices:
		var id: String = p.group if p.has("group") else Rows.key(p.tool, s)
		var cb: Callable = assign.bind(id) if editing else hud.main.set_tool.bind(p.tool)
		var research_link: bool = not editing and id == "central" and not s.tool_unlocked(p.tool)
		if research_link:
			cb = hud._focus_research.bind(s.warehouse_requirement())
		var b: Button = hud._button(p.label, cb)
		b.custom_minimum_size = Vector2(220, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", 14)
		b.icon = icon(p.tool)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 34)
		b.add_theme_constant_override("h_separation", 8)
		b.toggle_mode = true
		b.button_pressed = slots[slot].id == id if editing else hud._same_tool(p.tool, slots[slot].choice.tool)
		if p.has("members"):
			b.text += "  ·  " + str(p.members.size())
			b.tooltip_text = ", ".join(p.members.map(func(m): return m.label))
		else:
			var unlocked: bool = s.tool_unlocked(p.tool)
			b.disabled = not unlocked and not editing
			var cost: Dictionary = s.tool_cost(p.tool) if s._pays_on(hud.main.view) else {}
			b.tooltip_text = hud.tool_tip(p.label, hud.tool_about(p.tool, s), B.cost_label(cost) if not cost.is_empty() else "", {}, unlocked)
			if research_link:
				b.disabled = false
				b.toggle_mode = false
				b.name = "WarehouseResearch"
				b.text += "\n" + B.t("Show %s") % B.t(B.research_def(s.warehouse_requirement()).name) + " →"
				b.add_theme_font_size_override("font_size", 12)
				b.add_theme_color_override("font_color", Color("ffcd83"))
				b.tooltip_text = s.tool_lock_reason(p.tool)
			elif not unlocked:
				b.text += "  ·  " + B.t("locked")
				if p.tool.kind == "central" or p.tool.get("ptype") == "vind":
					b.tooltip_text = p.label + "\n" + s.tool_lock_reason(p.tool)
			elif s.starter_count(p.tool) > 0:
				b.text += "  ·  " + B.t("Starter · %d left") % s.starter_count(p.tool)
			elif not cost.is_empty():
				hud.payment_tip(b, cost, p.tool)
		list.add_child(b)

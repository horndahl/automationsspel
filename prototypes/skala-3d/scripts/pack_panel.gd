extends HBoxContainer
## Q → Packbil. Målen ligger på bilen. Under körningen ändras bara värdena,
## så att den som skriver en mängd eller bläddrar i listan behåller fokus.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const P = preload("res://scripts/sim/pack_van.gd")
const D = preload("res://scripts/sim/distribution.gd")

var hud
var title: Label
var info: Label
var detail: Label
var slots: Label
var bar: ProgressBar
var controls: VBoxContainer
var summon: Button
var pause: Button
var take: Button
var purchase: VBoxContainer
var buy: Button
var cost_rows := {}
var needs: VBoxContainer
var picker: OptionButton
var rows := {}
var table: GridContainer
var empty: Label
var _stamp := []
var _items := -1
var _next_update := 0

func _note(parent, text: String, color := Color("b4c6d6")) -> Label:
	var label: Label = hud._small(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _grid(parent, headers: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = headers.size()
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 9)
	for t in headers:
		grid.add_child(hud._group_label(t))
	parent.add_child(grid)
	return grid

func _item(grid, it: String) -> void:
	var tag := HBoxContainer.new()
	tag.size_flags_horizontal = SIZE_EXPAND_FILL
	tag.add_theme_constant_override("separation", 8)
	tag.add_child(hud.Models.icons._icon_rect(it, 30))
	var label: Label = hud._h(B.item_name(it))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 78
	label.tooltip_text = label.text
	label.mouse_filter = MOUSE_FILTER_PASS
	tag.add_child(label)
	grid.add_child(tag)

func _cell(grid) -> Label:
	var label: Label = hud._h("")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grid.add_child(label)
	return label

var recalc: Button
func setup(ui) -> void:
	hud = ui
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 16)
	var side: PanelContainer = hud._surface(Color("0e2031"),16,12,Color("284454"))
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 0.53
	add_child(side)
	var sc: ScrollContainer = hud._scroll(239,254)
	side.add_child(sc)
	var left: VBoxContainer = hud._column(9)
	sc.add_child(left)
	var hero := TextureRect.new()
	hero.texture = hud.pack_icon()
	hero.custom_minimum_size.y = 112
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(hero)
	title = hud._h("")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size",21)
	left.add_child(title)
	info = _note(left,"")
	detail = _note(left,"",Color("eff5ff"))
	controls = hud._column(9)
	left.add_child(controls)
	slots = hud._group_label("")
	controls.add_child(slots)
	bar = ProgressBar.new()
	bar.max_value = P.SLOTS
	bar.show_percentage = false
	bar.custom_minimum_size.y = 9
	bar.add_theme_stylebox_override("background",hud._flat(Color("253b4d")))
	bar.add_theme_stylebox_override("fill",hud._flat(Color("62c69c")))
	controls.add_child(bar)
	take = hud._cta(B.t("Take all"),func(): hud.main.act("pack_take",["",0]),"",true)
	controls.add_child(take)
	var actions := HBoxContainer.new()
	controls.add_child(actions)
	summon = hud._button("",func(): _command("call"))
	pause = hud._button("",func(): _command("pause"))
	for b in [summon,pause]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(b)
	var follow: Button = hud._button(B.t("Follow"),hud.main.follow_pack)
	follow.icon = hud.ui_icon("karta")
	follow.add_theme_constant_override("icon_max_width",21)
	controls.add_child(follow)
	recalc = hud.reroute_button("pack", 0)
	controls.add_child(recalc)

	purchase = hud._column(14)
	add_child(purchase)
	purchase.add_child(hud._h(B.t("Build supply van")))
	_note(purchase,B.t("Set the quantities to keep on board. The driver visits storages with surplus, then brings the cargo to you."))
	var prices := _grid(purchase,[B.t("Item"),B.t("Available"),B.t("Cost"),B.t("Missing")])
	for it in P.COST:
		_item(prices,it)
		var have := _cell(prices)
		_cell(prices).text = str(P.COST[it])
		cost_rows[it] = [have,_cell(prices)]
	buy = hud._cta(B.t("Build supply van"),func(): hud.main.act("buy_pack_van"),"",true)
	purchase.add_child(buy)
	_note(purchase,B.t("One supply van per player. Each stack holds %d of a single item.") % B.STACK)

	needs = hud._column(10)
	add_child(needs)
	needs.add_child(hud._h(B.t("Standing needs")))
	_note(needs,B.t("Targets apply to the van. Take a stack or the whole load when it arrives. The driver then restocks automatically."))
	empty = _note(needs,B.t("Choose an item above to request the first stack."),hud.ACCENT)
	var list: ScrollContainer = hud._scroll()
	needs.add_child(list)
	table = _grid(list,[B.t("Item"),B.t("On board"),B.t("Missing"),B.t("Target"),"",""])
	table.size_flags_vertical = SIZE_SHRINK_BEGIN
	_note(needs,B.t("Removing a target leaves the cargo on board. Each storage keeps its own reserve."))

func _command(action: String) -> void:
	var v = hud.main.s.pack_van()
	if v != null:
		var reset: bool = v.called if action == "call" else v.paused
		hud.main.act("pack_command",["auto" if reset else action])

func _change(it: String, amount: int) -> void:
	hud.main.act("pack_need",[it,amount])

func _add(it: String) -> void:
	picker.select(0)
	if it != "":
		_change(it,B.STACK)

func _commit(field: LineEdit, it: String) -> void:
	var v = hud.main.s.pack_van()
	if v == null or not v.want.has(it):
		return
	var current: int = v.want[it]
	var n := field.text.to_int()
	field.text = str(current)
	if n > 0 and n != current:
		_change(it,n)

func _step(it: String, delta: int) -> void:
	var v = hud.main.s.pack_van()
	if v != null and v.want.has(it):
		_change(it,maxi(1,int(v.want[it]) + delta))

func _row(it: String, active: bool) -> void:
	_item(table,it)
	var row := {"stock":_cell(table),"gap":_cell(table)}
	var amount := HBoxContainer.new()
	table.add_child(amount)
	if active:
		row.minus = hud._button("−",_step.bind(it,-B.STACK))
		amount.add_child(row.minus)
		var field := LineEdit.new()
		field.max_length = 3
		field.custom_minimum_size.x = 58
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.select_all_on_focus = true
		field.text_submitted.connect(func(_value): field.release_focus())
		field.focus_exited.connect(_commit.bind(field,it))
		amount.add_child(field)
		row.field = field
		row.plus = hud._button("+",_step.bind(it,B.STACK))
		amount.add_child(row.plus)
	else:
		amount.add_child(hud._small("—"))
	row.take = hud._button(B.t("Take"),func(): hud.main.act("pack_take",[it,B.STACK]),B.t("Take one stack of %s") % B.item_name(it))
	table.add_child(row.take)
	if active:
		table.add_child(hud._button("×",_change.bind(it,0),B.t("Remove the wish")))
	else:
		table.add_child(Control.new())
	rows[it] = row

func _rebuild(v: Dictionary) -> void:
	var scroll: ScrollContainer = table.get_parent()
	var y := scroll.scroll_vertical
	while table.get_child_count() > table.columns:
		var child := table.get_child(-1)
		table.remove_child(child)
		child.queue_free()
	rows.clear()
	for it in v.want:
		_row(it,true)
	for it in v.carry:
		if not v.want.has(it):
			_row(it,false)
	empty.visible = rows.is_empty()
	table.visible = not rows.is_empty()
	scroll.set_deferred("scroll_vertical",y)

func _pick_items(v: Dictionary) -> void:
	if is_instance_valid(picker):
		needs.remove_child(picker)
		picker.queue_free()
	var options := [["",B.t("Add a need")]]
	for o in hud._item_options():
		if not v.want.has(o[0]):
			options.append(o)
	picker = hud.product_options(options,"",1,_add)
	needs.add_child(picker)
	needs.move_child(picker,2)

func refresh(force := false) -> void:
	var now := Time.get_ticks_msec()
	if not force and now < _next_update:
		return
	_next_update = now + 180
	var s = hud.main.s
	var v = s.pack_van()
	purchase.visible = v == null
	needs.visible = v != null
	controls.visible = v != null
	if v == null:
		_stamp.clear()
		detail.show()
		title.text = B.t("Supply van")
		title.modulate = P.COLOR
		info.text = B.t("%d stacks · up to %d items") % [P.SLOTS,P.SLOTS*B.STACK]
		var missing: Dictionary = s.payment_missing(P.COST)
		for it in cost_rows:
			cost_rows[it][0].text = str(s.have(it))
			_shortage(cost_rows[it][1],missing.get(it,0))
		detail.text = B.t("Get out of the car to build (G).") if s.in_car else (B.missing_text(missing) if not missing.is_empty() else B.t("Ready to build"))
		buy.disabled = s.in_car or not missing.is_empty()
		return
	var stamp := [s.get_instance_id(),v.want.keys(),v.carry.keys().filter(func(it): return not v.want.has(it))]
	if stamp != _stamp or s.item_stamp() != _items:
		_items = s.item_stamp()
		_pick_items(v)
	if stamp != _stamp:
		_stamp = stamp
		_rebuild(v)
	var close := P.nearby(s,v)
	var planned := Grid.inv_slots({"inv":v.want})
	bar.value = Grid.inv_slots({"inv":v.carry})
	slots.text = B.t("%d/%d stacks · target %d") % [bar.value,P.SLOTS,planned]
	picker.disabled = planned >= P.SLOTS or picker.item_count <= 1
	var can_take := false
	for it in rows:
		var row: Dictionary = rows[it]
		var n: int = v.carry.get(it,0)
		row.stock.text = str(n)
		_shortage(row.gap,P.gap(v,it))
		var available := mini(mini(n,B.STACK),B.BAG_CAP - int(s.store.get(it,0)))
		row.take.disabled = not close or available <= 0
		row.take.text = B.t("Take") + (" %d" % available if available > 0 else "")
		row.take.tooltip_text = B.t("Wait for the supply van to reach you.") if not close else (B.t("Make space in your backpack first.") if n > 0 and available <= 0 else B.t("Take one stack of %s") % B.item_name(it))
		can_take = can_take or not row.take.disabled
		if row.has("field"):
			var goal: int = v.want[it]
			if not row.field.has_focus():
				row.field.text = str(goal)
			row.minus.disabled = goal <= 1
			row.plus.disabled = planned >= P.SLOTS
	recalc.visible = not v.paused and v.state in ["blocked","fetch","return"]
	title.text = P.state_text(v)
	title.modulate = hud.ACCENT if v.state in ["blocked","missing"] else P.COLOR
	info.text = B.t("%d tiles away") % roundi(s.player.distance_to(v.pos))
	detail.text = ""
	if v.to != 0:
		info.text += "  ·  " + D.title(D.depot(s,v.to))
		var parts := PackedStringArray()
		for it in v.booking:
			parts.append("%d %s" % [v.booking[it],B.item_name(it)])
		detail.text = ", ".join(parts)
	elif v.paused:
		detail.text = B.t("Resume to collect missing supplies.")
	elif v.state == "blocked":
		detail.text = B.t("Leave a clear 3 × 3 space beside you for the supply van.") if not v.carry.is_empty() or v.called else B.t("Check the road to the storage. The driver will retry.")
	elif close and not v.carry.is_empty() and not can_take:
		detail.text = B.t("Make space in your backpack first.")
	elif v.called:
		detail.text = B.t("The driver will wait until you take cargo or resume collection.")
	elif v.state == "missing" or (v.state == "ready" and v.want.keys().any(func(it): return P.gap(v,it) > 0)):
		detail.text = B.t("Take cargo to make room.") if bar.value >= P.SLOTS else B.t("The driver checks again when more supplies are available.")
	detail.visible = detail.text != ""
	take.disabled = not can_take
	summon.text = B.t("Resume") if v.called else B.t("Come here")
	summon.tooltip_text = B.t("Come to me now, even with a partial load.")
	pause.text = B.t("Resume") if v.paused else B.t("Pause")

func _shortage(label: Label, n: int) -> void:
	label.text = str(n) if n > 0 else "—"
	label.modulate = hud.ACCENT if n > 0 else P.COLOR

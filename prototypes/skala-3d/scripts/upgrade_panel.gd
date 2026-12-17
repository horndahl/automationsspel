extends VBoxContainer
## Tre ingångar till samma uppgifter: förhandsvisning, bibliotek och vald kopia.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Models = preload("res://scripts/models.gd")
const AQUA := Color("40e6ca")
const GOLD := Color("ffb454")
const RED := Color("ff967e")
const BLUE := Color("a6c4d9")
const WHITE := Color("edf6ff")

var hud
var game
var mode := ""
var chosen := -1
var scope := ""
var rows := {}
var summary: Label
var filter: Button
var pending_only := false
var details: VBoxContainer
var list: VBoxContainer
var _changed := []
var _elapsed := 0.0
var _cost: Dictionary
var _balance: RichTextLabel

func _init(ui) -> void:
	hud = ui
	game = hud.main.s
	add_theme_constant_override("separation", 10)
	size_flags_vertical = SIZE_EXPAND_FILL

func _text(parent: Control, caption: String, color := WHITE, px := 15) -> Label:
	var label: Label = hud._small(caption)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row

func _card(parent: Control, warning := false) -> VBoxContainer:
	var shell = hud._surface(Color("302528") if warning else Color("1b3247"), 14, 12, Color("81483a") if warning else Color("314c60"))
	parent.add_child(shell)
	var box: VBoxContainer = hud._column(8)
	shell.add_child(box)
	return box

func _icon(parent: Control, tex: Texture2D, px := 26) -> void:
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(icon)

func _module_icon(mid: String) -> Texture2D:
	return Models.icons.tool_icon({"kind":"copy", "module_id":mid, "level":game.module_level(mid)})

func _name(mid: String) -> String:
	return B.tname(game.get_module(mid).name)

func _column_scrolled(parent: Control, width: int, weight := 1.0) -> VBoxContainer:
	var scroll: ScrollContainer = hud._scroll(width, 120)
	scroll.size_flags_stretch_ratio = weight
	parent.add_child(scroll)
	var col: VBoxContainer = hud._column(10)
	scroll.add_child(col)
	return col

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _sources() -> String:
	if game.net_mode:
		return B.t("In multiplayer, put materials in the shared backpack.")
	return B.t("Uses your backpack, storage within reach and the truck bed while driving.")

func _amounts(cost: Dictionary) -> String:
	var items := []
	for it in cost:
		items.append("%s %d %s" % [hud.dot(it), cost[it], B.item_name(it).to_lower()])
	return "    ".join(items) if items.size() else B.t("No extra material")

func _bill(parent: Control, caption: String, cost: Dictionary) -> void:
	parent.add_child(hud._group_label(caption))
	var value: RichTextLabel = hud._rich(180)
	value.text = _amounts(cost)
	parent.add_child(value)

func _update_balance() -> void:
	var gap: Dictionary = game.upgrade_missing(_cost)
	var msg := "[color=#40e6ca]" + B.t("All materials available") + "[/color]" if gap.is_empty() else "[color=#ffb454]" + B.t("Still needed") + "[/color]\n" + _amounts(gap)
	if _balance.text != msg:
		_balance.text = msg

func _design(parent: Control, v: Dictionary, label: String, height: int) -> void:
	var box: VBoxContainer = hud._column(5)
	parent.add_child(box)
	_text(box, label + "   ·   %d×%d" % [v.frame.x, v.frame.y], BLUE, 14)
	var plan := Control.new()
	plan.custom_minimum_size.y = height
	plan.draw.connect(hud._draw_design.bind(plan, v))
	plan.tooltip_text = B.t("Drawing board · %d × %d tiles. Green ports are inputs and orange ports are outputs.") % [v.frame.x, v.frame.y]
	box.add_child(plan)

func _comparison(parent: Control, mid: String, now: int, target: int, after: Dictionary) -> void:
	var row := _row(parent)
	var height := 154 if get_viewport_rect().size.y >= 900 else 104
	_design(row, game.get_version(mid, now), B.t("Current · v%d") % now, height)
	if target != now:
		_design(row, after, B.t("New · v%d") % target, height)

func preview(pv: Dictionary) -> void:
	mode = "preview"
	var title := _row(self)
	_icon(title, _module_icon(pv.module_id), 46)
	_text(title, B.t("Seal again – %s") % _name(pv.module_id), WHITE, 22)
	title.add_child(hud._group_label(B.t("Preview")))
	var body := _row(self)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _column_scrolled(body, 408, 1.55)
	_impact(left, pv)
	var copies: int = pv.copies - pv.blocked
	var skipped: int = pv.blocked
	for h in pv.halls:
		_impact(left, h)
		if h.has("issue"):
			skipped += h.copies
		else:
			copies += h.copies - h.blocked
			skipped += h.blocked
	var right := _column_scrolled(body, 288)
	var bill := _card(right)
	_text(bill, B.t("Total for one copy") if copies == 1 else B.t("Total for %d copies") % copies, WHITE, 18)
	_cost = pv.all_cost
	_bill(bill, B.t("Materials to pay"), _cost)
	if not pv.all_refund.is_empty():
		_bill(bill, B.t("Returned to backpack"), pv.all_refund)
	_balance = hud._rich(180)
	bill.add_child(_balance)
	_update_balance()
	_text(bill, _sources(), BLUE, 14)
	_text(bill, B.t("Matching ports keep their contents. Whole items with no matching port return to your backpack, even if full."), BLUE, 14)
	if skipped:
		_text(bill, B.t("One copy stays on its version and is excluded from the total.") if skipped == 1 else B.t("%d copies stay on their version and are excluded from the total.") % skipped, RED)
	_text(right, B.t("Update all publishes the design. Each copy pays when ready. Other copies keep working while they wait."), BLUE, 14)
	_text(right, B.t("Fork creates a separate design and leaves existing copies untouched."), BLUE, 14)
	var version: int = game.get_module(pv.module_id).versions.size()
	_comparison(right, pv.module_id, version, version + 1, pv.next)
	var buttons := _row(self)
	buttons.add_child(hud._button(B.t("Cancel") + "   Esc", func(): hud.main.resolve_preview("cancel")))
	buttons.add_spacer(false)
	buttons.add_child(hud._cta(B.t("Fork (new module)"), func(): hud.main.resolve_preview("fork")))
	buttons.add_child(hud._cta(B.t("Update all"), func(): hud.main.resolve_preview("update"), "", true))

func _rate(value: float) -> String:
	var amount := String.num(value, 2)
	return amount.replace(".", ",") if B.lang == "sv" else amount

func _impact(parent: Control, part: Dictionary) -> void:
	var mid: String = part.module_id
	var version: int = game.get_module(mid).versions.size()
	var box := _card(parent, part.has("issue"))
	var head := _row(box)
	_icon(head, _module_icon(mid), 38)
	_text(head, _name(mid), WHITE, 17)
	var count := "%d %s" % [part.copies, B.t("copy") if part.copies == 1 else B.t("copies")]
	if part.get("locations", []).is_empty():
		head.add_child(hud._small(count))
	else:
		var copies: RichTextLabel = hud._rich(180)
		copies.hide()
		box.add_child(copies)
		var toggle: Button = hud._button(count + "  ▾", func():
			if copies.text.is_empty():
				var lines := []
				for c in part.locations:
					lines.append("(%d, %d)    v%d → v%d     %s" % [c.x, c.y, c.version, version + 1, _amounts(c.cost)])
				copies.text = "\n".join(lines)
			copies.visible = not copies.visible, B.t("Show locations and cost per copy. Negative amounts are returned."))
		toggle.toggled.connect(func(on): toggle.text = count + ("  ▴" if on else "  ▾"))
		toggle.toggle_mode = true
		head.add_child(toggle)
	if part.has("issue"):
		_text(box, B.t("Hall stays at v%d") % version, RED)
		_text(box, B.t("The new container does not fit. Make space in the hall.") if part.issue == "space" else B.t("No output in the test. Open the hall and reconnect its belts."), BLUE)
		return
	head.add_child(hud._h("v%d → v%d" % [version, version + 1]))
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 10)
	table.add_theme_constant_override("v_separation", 5)
	box.add_child(table)
	for group in [part.rates, part.inputs]:
		for r in group:
			table.add_child(hud._group_label(B.t("Gives") if is_same(group, part.rates) else B.t("Needs")))
			_icon(table, hud.item_icon(r.item), 22)
			_text(table, B.item_name(r.item), WHITE, 14)
			var rate: Label = hud._small("%s  →  %s /min" % [_rate(r.before), _rate(r.after)])
			rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rate.add_theme_color_override("font_color", BLUE if is_equal_approx(r.before,r.after) else GOLD)
			table.add_child(rate)
	if not part.total.is_empty() or not part.refund.is_empty():
		var cost := hud._rich(180) as RichTextLabel
		cost.text = B.t("For these copies") + "    " + _amounts(part.total)
		if not part.refund.is_empty():
			cost.text += "\n" + B.t("Returned to backpack") + "    " + _amounts(part.refund)
		box.add_child(cost)
	_port_changes(box, part.prev, part.next, part)
	if not part.new_ports and part.port_changes.is_empty():
		_text(box, B.t("Ports unchanged"), AQUA, 14)
	if not part.get("removed", []).is_empty():
		_text(box, B.t("One port had no flow and stays on the drawing.") if part.removed.size() == 1 else B.t("%d ports had no flow and stay on the drawing.") % part.removed.size(), GOLD, 14)
	for obstacle in part.obstacles:
		_text(box, "(%d, %d)  ·  %s" % [obstacle.x, obstacle.y, obstacle.reason], RED, 14)

func _port_changes(box: Control, prev: Dictionary, next: Dictionary, changes: Dictionary) -> void:
	for before in [true, false]:
		var v: Dictionary = prev if before else next
		var ids: Array = changes.port_changes if before else changes.added
		for p in Grid.box_ports(v.frame, v.ports, 0):
			if p.id in ids:
				var desc := B.t("Disconnect") if before else B.t("Connect")
				var side := B.t(["north","east","south","west"][p.outward])
				var offset: int = p.cx if p.outward % 2 == 0 else p.cy
				_text(box, "%s  ·  %s  ·  %s %d" % [desc, game.port_label(p), side, offset + 1], GOLD, 14)

func _old_versions(box: Control, hall: Dictionary) -> void:
	var seen := {}
	for p in hall.entities:
		if p.kind != "instance":
			continue
		var module = game.get_module(p.module_id)
		var key := [p.module_id, p.version]
		if seen.has(key) or p.version >= module.versions.size():
			continue
		seen[key] = true
		var old: Dictionary = module.versions[p.version - 1]
		var latest: Dictionary = module.versions[-1]
		_text(box, "%s   ·   v%d → v%d" % [_name(p.module_id), p.version, module.versions.size()], WHITE)
		if old.frame != latest.frame:
			var a := Grid.box_size(old.frame)
			var b := Grid.box_size(latest.frame)
			_text(box, "%d×%d  →  %d×%d" % [a.x, a.y, b.x, b.y], GOLD)
		_port_changes(box, old, latest, game.changed_ports(old, latest))

static func status_name(state: String) -> String:
	match state:
		"material": return B.t("Waiting for material")
		"blocked": return B.t("No room")
		"retry": return B.t("Ready to retry")
		"queued": return B.t("Queued")
		"older": return B.t("Check hall")
	return B.t("Up to date")

static func _color(state: String) -> Color:
	match state:
		"material", "older": return GOLD
		"blocked": return RED
		"current": return AQUA
	return BLUE

func _older(e: Dictionary) -> Array:
	var v = game.get_version(e.module_id, e.version)
	return game.old_parts(v) if int(v.get("level", 1)) == 2 else []

func _state(e: Dictionary, info: Dictionary) -> String:
	return "older" if info.state == "current" and not _older(e).is_empty() else info.state

func _versions(e: Dictionary, info: Dictionary) -> String:
	return "v%d" % e.version if info.target == e.version else "v%d → v%d" % [e.version, info.target]

func compact(e: Dictionary) -> void:
	mode = "compact"
	chosen = e.id
	details = self
	_update_details(e)

func dashboard(mid: String, preferred := -1) -> void:
	mode = "list"
	scope = mid
	var head := _row(self)
	summary = _text(head, "", AQUA, 17)
	if scope != "":
		head.add_child(hud._button(B.t("All designs"), func(): hud.show_updates()))
	filter = hud._button(B.t("Only unfinished"), func():
		pending_only = not pending_only
		_refresh_list())
	filter.toggle_mode = true
	head.add_child(filter)
	var body := _row(self)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	list = _column_scrolled(body, 406, 1.15)
	list.add_theme_constant_override("separation", 5)
	details = _column_scrolled(body, 364)
	_refresh_list()
	if preferred >= 0 and rows.has(preferred):
		_select(preferred)
		list.get_parent().ensure_control_visible.call_deferred(rows[preferred].button)

func _select(id: int) -> void:
	if not rows.has(id) or game.world.find_id(id) == null:
		return
	if rows.has(chosen):
		rows[chosen].button.set_pressed_no_signal(false)
	chosen = id
	rows[id].button.set_pressed_no_signal(true)
	details.get_parent().scroll_vertical = 0
	_update_details(game.world.find_id(id))

func _make_row(e: Dictionary) -> Dictionary:
	var id: int = e.id
	var button: Button = hud._button("", func(): _select(id))
	button.name = "UpgradeCopy%d" % id
	button.custom_minimum_size.y = 63
	button.toggle_mode = true
	list.add_child(button)
	var row := _row(button)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_icon(row, _module_icon(e.module_id), 38)
	var names: VBoxContainer = hud._column(2)
	row.add_child(names)
	var label := _text(names, _name(e.module_id))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = label.text
	var coords := _text(names, "", BLUE, 14)
	var status: Label = hud._small("")
	row.add_child(status)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for node in row.find_children("*", "Control", true, false):
		node.mouse_filter = MOUSE_FILTER_IGNORE
	return {"button":button, "coords":coords, "status":status}

func _refresh_list() -> void:
	var all := 0
	var done := 0
	var seen := {}
	var first := -1
	var waiting := -1
	for e in game.containers():
		if scope != "" and e.module_id != scope:
			var v = game.get_version(e.module_id, e.version)
			if int(v.get("level", 1)) < 2 or not v.entities.any(func(p): return p.kind == "instance" and p.module_id == scope):
				continue
		all += 1
		seen[e.id] = true
		if not rows.has(e.id):
			rows[e.id] = _make_row(e)
		var row: Dictionary = rows[e.id]
		var info: Dictionary = game.upgrade_status(e)
		var state := _state(e, info)
		if state == "current":
			done += 1
		elif waiting < 0:
			waiting = e.id
		row.button.visible = not pending_only or state != "current"
		if not row.button.visible:
			continue
		if first < 0:
			first = e.id
		row.coords.text = "(%d, %d)    ·    %s" % [e.x, e.y, _versions(e, info)]
		var caption := B.missing_short(info.missing) if state == "material" else status_name(state)
		row.button.tooltip_text = B.missing_text(info.missing)
		if row.status.text != caption:
			row.status.text = caption
			row.status.add_theme_color_override("font_color", _color(state))
	for id in rows.keys():
		if not seen.has(id):
			rows[id].button.queue_free()
			rows.erase(id)
	summary.text = (_name(scope) + "   ·   " if scope != "" else "") + (B.t("%d of %d up to date") % [done,all])
	filter.text = B.t("Only unfinished") + "  " + str(all - done)
	if first < 0:
		if _changed != ["empty", all]:
			_clear(details)
			if rows.has(chosen):
				rows[chosen].button.set_pressed_no_signal(false)
			_text(details, B.t("All copies are up to date.") if all else B.t("Place a copy to follow its updates here."), BLUE)
			_changed = ["empty", all]
		chosen = -1
	elif not rows.has(chosen) or not rows[chosen].button.visible:
		_select(waiting if waiting >= 0 else first)
		list.get_parent().ensure_control_visible.call_deferred(rows[chosen].button)
	else:
		_update_details(game.world.find_id(chosen))

func _show(e: Dictionary) -> void:
	hud.close_window()
	hud.end_flow()
	if hud.main.view == "bench":
		hud.main._leave_bench()
	hud.main.set_tool({"kind":"select"})
	hud.main.selected_id = e.id
	hud.main.selected_robot = -1
	hud.main.selected_carrier = -1
	hud.main.focus_issue({"kind":"upgrade", "id":e.id, "x":e.x + e.w * 0.5, "y":e.y + e.h * 0.5})

func _find(item: String) -> void:
	hud.map_panel.focus_hub(0)
	hud.map_panel.highlight_ore("")
	hud.map_item = item
	hud.show_map(true)
	hud._update_map()

func _update_details(e) -> void:
	if e == null:
		return
	var info: Dictionary = game.upgrade_status(e)
	var state := _state(e, info)
	var stored := {}
	for it in info.missing:
		stored[it] = not game.depots_with(it).is_empty()
	var key := [e.id, e.version, info, state, hud.main.halted(), game.net_mode, stored]
	if state == "older":
		key.append(_older(e).map(func(mid): return [mid, game.get_module(mid).versions.size()]))
	if key == _changed:
		return
	_changed = key
	_clear(details)
	var small := mode == "compact"
	var box := _card(details, state == "blocked")
	if not small:
		var head := _row(box)
		_icon(head, _module_icon(e.module_id), 42)
		_text(head, "%s   ·   %d, %d" % [_name(e.module_id), e.x, e.y], WHITE, 17)
		head.add_child(hud._cta(B.t("Show"), func(): _show(e), "", true))
	_text(box, _versions(e,info) + "    ·    " + status_name(state), _color(state), 16)
	if state == "blocked":
		_text(box, info.space.error, RED, 14)
	elif state == "retry":
		_text(box, B.t("There is room now. Put this copy back in the queue."), BLUE, 14)
		box.add_child(hud._cta(B.t("Try to upgrade"), func():
			hud.main.act("retry_upgrade", [e.id])
			_update_details(e), "", true))
	elif state == "older":
		var names := _older(e).map(_name)
		_text(box, B.t("Older containers in this hall: %s. Open the hall, update the draft and check the belts.") % ", ".join(names), GOLD, 14)
		if not small:
			_old_versions(box, game.get_version(e.module_id, e.version))
		box.add_child(hud._button(B.t("Open hall"), func():
			hud.close_window()
			hud.open_module(e.module_id)))
	elif state == "current":
		if not small:
			_text(box, B.t("This copy uses the latest design. Check its inputs and power if it is idle."), BLUE)
	else:
		if hud.main.halted():
			_text(box, B.t("Paused. Resume to continue updates."), BLUE, 14)
		elif state == "queued":
			_text(box, B.t("One copy upgrades every 0.5 s. This one retries automatically."), BLUE, 14)
		else:
			_text(box, B.t("The current version keeps working. This copy retries automatically when you have enough."), BLUE, 14)
	if not info.missing.is_empty():
		for it in info.missing:
			var item: String = it
			var row := _row(box)
			_icon(row, hud.item_icon(item))
			_text(row, B.t("Missing %d %s") % [info.missing[it], B.item_name(it).to_lower()], GOLD, 14)
			if stored[it]:
				row.add_child(hud._button(B.t("Show storage"), func(): _find(item)))
			if not small or not stored[it]:
				row.add_child(hud._button(B.t("Recipes"), func(): hud.show_book(true, item)))
			if not stored[it] and not small:
				_text(box, B.t("No stock in storage"), BLUE, 14)
		_text(box, _sources(), BLUE, 14)
	if not small and not info.cost.is_empty() and info.cost != info.missing:
		var due := {}
		var back := {}
		for it in info.cost:
			if info.cost[it] > 0:
				due[it] = info.cost[it]
			else:
				back[it] = -info.cost[it]
		if not due.is_empty():
			_bill(box, B.t("Materials to pay"), due)
		if not back.is_empty():
			_bill(box, B.t("Returned to backpack"), back)
	if not small:
		_comparison(details, e.module_id, e.version, info.target, game.get_version(e.module_id, info.target))
	if small and state != "current":
		box.add_child(hud._button(B.t("All updates"), func(): hud.show_updates("", chosen)))

func _process(dt: float) -> void:
	if not is_visible_in_tree() or hud.main.s != game:
		return
	_elapsed += dt
	if _elapsed < 0.23:
		return
	_elapsed = 0
	match mode:
		"preview": _update_balance()
		"list": _refresh_list()
		"compact": _update_details(game.world.find_id(chosen))

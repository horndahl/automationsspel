extends PanelContainer
## Icke-modala, lokala råd. Bara ett uttryckligt klick ändrar den delade fabriken.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Advisor = preload("res://scripts/advisor.gd")

var hud
var title: Label
var message: Label
var icon: TextureRect
var locate: Button
var link: Button
var toggle: Button
var close: Button
var kind := ""
var item := ""
var _world := 0
var _focus := {}
var _seen := {}
var _remaining := 0.0
var _cooldown := 0.0
var _poll := 0.0
var _drill := -1

func setup(ui) -> void:
	hud = ui
	ui.root.add_child(self)
	anchor_left = 0.5
	anchor_right = 0.5
	custom_minimum_size.x = 384
	offset_left = -192
	offset_right = 192
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", hud._flat(Color("112638"), Color("d69543"), 12, 10))
	var col: VBoxContainer = hud._column(6)
	add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	title = hud._h("")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("ffc071"))
	row.add_child(title)
	link = hud._top("", "karta", _show_target)
	row.add_child(link)
	close = hud._top("", "stang", dismiss, B.t("Close"))
	row.add_child(close)
	message = hud._small("")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 356
	message.size.x = 356
	message.minimum_size_changed.connect(reset_size)
	col.add_child(message)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	col.add_child(actions)
	locate = hud._top("", "karta", _show_target)
	actions.add_child(locate)
	toggle = hud._cta("", _change, "", true)
	toggle.add_theme_font_size_override("font_size", 14)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(toggle)
	hide()

func dismiss() -> void:
	kind = ""
	_focus.clear()
	item = ""
	_cooldown = 12.0
	hide()

func _show_target() -> void:
	var main = hud.main
	if _world != main.s.get_instance_id():
		dismiss()
		return
	if kind == "steel" and _focus.is_empty():
		if main.s.has_unlock("lager"):
			hud.show_book(true, "stal")
		else:
			hud._focus_research("lager")
	elif not _focus.is_empty():
		main.focus_issue(_focus)
	if kind in ["drill", "steel"]:
		dismiss()

func _change() -> void:
	if _world == hud.main.s.get_instance_id() and kind in ["extra", "dock"]:
		hud.main.act("set_dock_orders_only", [not hud.main.s.dock_orders_only])
	dismiss()

func _sync_world() -> void:
	var id: int = hud.main.s.get_instance_id()
	if _world != id:
		dismiss()
		_world = id
		_seen.clear()
		_drill = -1
		_cooldown = 0
		_poll = 0

func drill_empty(id: int) -> void:
	_sync_world()
	if hud.main.advisor_on:
		_drill = id

func open_dock() -> void:
	_sync_world()
	if kind == "dock" and visible:
		dismiss()
		return
	_dock("")
	_present()

func _dock(extra: String) -> void:
	var s = hud.main.s
	var dock = s.world.at(B.DELIVERY.position.x, B.DELIVERY.position.y)
	if dock == null:
		return
	kind = "dock" if extra == "" else "extra"
	item = extra
	var at := Grid.storage_center(dock)
	_focus = {"id":dock.id, "kind":"sink", "x":at.x, "y":at.y}
	link.hide()
	message.show()
	locate.get_parent().show()
	icon.texture = hud.ui_icon("bil") if item == "" else hud.item_icon(item)
	locate.text = B.t("Show dock")
	_update_dock()
	_remaining = 14.0

func _update_dock() -> void:
	var s = hud.main.s
	var warning := B.t("Other goods stay on the belt and can block a mixed line.")
	toggle.text = B.t("Accept all items") if s.dock_orders_only else B.t("Orders only")
	toggle.tooltip_text = B.t("Sell all items delivered to the dock.") if s.dock_orders_only else warning
	if kind == "extra":
		title.text = B.t("Advisor") + "  ·  " + B.item_name(item)
		message.text = B.t("The dock is selling this item without an order. Filtering keeps it on the belt and can block other goods behind it.")
		return
	var wanted := PackedStringArray()
	for it in B.ITEMS:
		if s.dock_wants(it):
			wanted.append(B.item_name(it))
	title.text = B.t("Loading dock") + "  ·  " + (B.t("Orders only") if s.dock_orders_only else B.t("All items"))
	var demand := B.t("In demand now · %s") % ", ".join(wanted) if not wanted.is_empty() else B.t("No active orders.")
	message.text = demand + "\n" + (warning if s.dock_orders_only else B.t("Extra items are sold.") + " " + B.t("With orders only, other goods stay on the belt and can block a mixed line."))

func _offer() -> void:
	var s = hud.main.s
	# Högst ett råd per vara och beställning. En ny sparning börjar utan gamla tips.
	if not s.dock_orders_only:
		for it in s.dock_extra:
			if s.tick_n - s.dock_extra[it] > 15 * B.TPS or s.dock_wants(it):
				continue
			var key := [s.order_idx, s.side_idx, s.ice_idx, s.loaded(), it]
			if not _seen.has(key):
				_seen[key] = true
				_dock(it)
				return
	if _drill < 0:
		# Kontrollera reserven en gång per spelvärld, när smältverket har låsts upp.
		if s.has_unlock("smaltverk") and not _seen.has("steel") and not s.lunar:
			_seen["steel"] = true
			var tip := Advisor.steel_tip(s)
			if not tip.is_empty():
				kind = "steel"
				_focus = tip.get("focus", {})
				icon.texture = hud.item_icon("stal")
				title.text = B.t("Steel for building")
				message.text = tip.text
				message.show()
				locate.get_parent().hide()
				link.text = B.t(tip.action)
				link.icon = hud.ui_icon({"Recipes":"recept", "Research":"forskning"}.get(tip.action, "karta"))
				link.show()
				_remaining = 16.0
		return
	var e = s.world.find_id(_drill)
	_drill = -1
	if e == null or e.kind != "drill" or not e.get("empty", false):
		return
	kind = "drill"
	_focus = Advisor.drill_tip(e).focus
	icon.texture = hud.item_icon(e.item)
	title.text = B.t("No %s left") % B.item_name(e.item).to_lower()
	message.hide()
	locate.get_parent().hide()
	link.text = B.t("Show drill")
	link.icon = hud.ui_icon("karta")
	link.show()
	_remaining = 10.0

func _present() -> void:
	var top: float = hud.top_bar.get_parent().get_global_rect().end.y
	if hud.watch_btn.visible:
		top = maxf(top, hud.watch_btn.get_global_rect().end.y)
	position.y = maxf(76, top + 8)
	show()
	reset_size()

func refresh(dt: float) -> void:
	_sync_world()
	var main = hud.main
	var s = main.s
	if not main.advisor_on and kind != "dock":
		_drill = -1
		if kind != "":
			dismiss()
		return
	if main.view != "floor" or s.phase != "floor" or main.preview != null or hud.streamlined() or hud.window_visible() or hud.menu_visible():
		hide()
		return
	if kind != "" and kind != "dock" and not get_global_rect().has_point(get_global_mouse_position()):
		_remaining -= dt
		if _remaining <= 0.0:
			dismiss()
	_cooldown = maxf(0.0, _cooldown - dt)
	_poll -= dt
	if _poll > 0.0:
		return
	_poll = 0.4
	if kind == "extra" and (s.dock_orders_only or s.dock_wants(item)):
		dismiss()
	elif kind in ["drill", "steel"] and not _focus.is_empty() and s.world.find_id(_focus.id) == null:
		dismiss()
	elif kind == "dock":
		_update_dock()
	elif kind == "" and _cooldown <= 0 and main.drag == null:
		_offer()
	if kind != "":
		_present()

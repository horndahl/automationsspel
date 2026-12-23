extends PanelContainer
## Icke-modala, lokala råd. Bara ett uttryckligt klick ändrar den delade fabriken.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Graph = preload("res://scripts/supply_graph.gd")
const Advisor = preload("res://scripts/advisor.gd")

var hud
var title: Label
var message: Label
var icon: TextureRect
var locate: Button
var link: Button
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
var _harvests := 0
var _bed := Vector2i.ZERO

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
	locate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	if kind == "harvest":
		if main.s.has_unlock("skordare"):
			main.set_tool({"kind":"vatska", "vt":"skordare"})
		else:
			hud._focus_research("skordare")
		dismiss()
		return
	if kind == "repeat":
		hud.production_panel.open_base(item)
		dismiss()
		return
	if kind == "steel" and _focus.is_empty():
		if main.s.has_unlock("lager"):
			hud.production_panel.open_base("stal")
		else:
			hud._focus_research("lager")
	elif not _focus.is_empty():
		main.focus_issue(_focus)
	if kind in ["drill", "steel"]:
		dismiss()

func _sync_world() -> void:
	var id: int = hud.main.s.get_instance_id()
	if _world != id:
		dismiss()
		_world = id
		_seen.clear()
		_harvests = 0
		_drill = -1
		_cooldown = 0
		_poll = 0

## Bara spelarens egna skördar räknas. En rad med lärlingar eller
## ett redan automatiserat fält ska inte trigga samma påminnelse.
func harvested(cell: Vector2i) -> void:
	_sync_world()
	if not hud.main.advisor_on or _seen.has("harvest"):
		return
	_harvests += 1
	_bed = cell

func _offer_harvester(s) -> bool:
	if _harvests < 2 or _seen.has("harvest") or s.lunar:
		return false
	_harvests = 0
	var bed = s.world.at(_bed.x, _bed.y)
	if bed == null or bed.kind != "odling" or not s.research_open():
		return false
	for e in s._catalog().fluids:
		if e.get("vt") == "skordare" and Grid.gap(e, bed) <= B.HARVEST_RADIUS:
			return false
	if s.research_state("skordare") == "locked":
		return false
	_seen.harvest = true
	kind = "harvest"
	icon.texture = hud._research_icon("vatska:skordare")
	title.text = B.t("Harvester")
	message.text = B.t("Harvesting by hand again? A harvester can tend several beds. Feed it saplings by belt and leave room for the bark.")
	message.show()
	locate.get_parent().hide()
	link.text = B.t("Select tool") if s.has_unlock("skordare") else B.t("Research")
	link.icon = hud.ui_icon("hoger" if s.has_unlock("skordare") else "forskning")
	link.show()
	_remaining = 16.0
	return true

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

## Läs bara de tolv grannrutorna. Ett försök från en delare som sedan
## väljer en annan utgång är inget stopp på bandet.
func _waiting() -> Array[String]:
	var s = hud.main.s
	var result: Array[String] = []
	for d in 4:
		var step := Vector2i(Grid.DX[d], Grid.DY[d])
		var edge := B.DELIVERY.position
		if d == 0:
			edge.y = B.DELIVERY.end.y - 1
		elif d == 3:
			edge.x = B.DELIVERY.end.x - 1
		for i in (B.DELIVERY.size.x if step.x == 0 else B.DELIVERY.size.y):
			var cell := edge - step + (Vector2i.RIGHT if step.x == 0 else Vector2i.DOWN) * i
			var e = s.world.at(cell.x, cell.y)
			if e == null or e.kind not in ["belt", "bridge"]:
				continue
			var lane: int = d % 2 if e.kind == "bridge" else -1
			var cargo := Grid.belt_item(e, lane)
			if cargo == "" or cargo in result or s.dock_wants(cargo):
				continue
			var dir: int = e.rot if lane < 0 else e.lanes[lane].dir
			if dir == d:
				result.append(cargo)
	return result

func _update_dock() -> void:
	var s = hud.main.s
	if kind == "extra":
		title.text = B.t("Advisor") + "  ·  " + B.item_name(item)
		message.text = B.t("No current order. The item stays on the belt. Pick it up to let other goods through or use a sorter.")
		return
	var wanted := PackedStringArray()
	for it in B.ITEMS:
		if s.dock_wants(it):
			wanted.append(B.item_name(it))
	title.text = B.t("Loading dock")
	var demand := B.t("In demand now · %s") % ", ".join(wanted) if not wanted.is_empty() else B.t("No active orders.")
	var held := _waiting()
	if not held.is_empty():
		demand += "\n" + B.t("Waiting on the belt · %s") % ", ".join(held.map(func(it): return B.item_name(it)))
	message.text = demand + "\n" + B.t("Other goods stay on the belt and can block a mixed line.")

## Körs bara när en vara får sitt engångstips. Föreslå aldrig att spelaren
## ska leda om en fungerande matning till ett lager.
static func _feeds_line(s, it: String) -> bool:
	for e in s.containers():
		var v = s.get_version(e.module_id, e.version)
		if v == null or not v.card.outputs.any(func(o): return o.item == it and o.rate > 0):
			continue
		for branch in Graph.trace(s, e, it).branches:
			for id in branch.ends:
				if s.world.find_id(id).kind == "instance":
					return true
	return false

func _offer() -> void:
	var s = hud.main.s
	# Efter månen är vilande linjer normala mellan etapper och i fritt bygge.
	# Kajens knapp visar fortfarande både efterfrågan och väntande varor.
	if s.first_landing.is_empty():
		for it in _waiting():
			var key := [s.order_idx, s.side_idx, s.ice_idx, s.loaded(), it]
			if not _seen.has(key):
				_seen[key] = true
				_dock(it)
				return
	if _drill < 0:
		if _offer_harvester(s):
			return
		if not s.lunar and s.has_unlock("lager"):
			for it in s.production.repeats:
				if not s.production.repeats[it]:
					continue
				s.production.repeats[it] = false
				if s.depots().any(func(d): return d.get("fill_to", {}).has(it)) or _feeds_line(s, it):
					continue
				kind = "repeat"
				item = it
				icon.texture = hud.item_icon(it)
				title.text = B.item_name(it)
				message.text = B.t("Making another batch? Keep the line, belt the output to storage and set a refill target while you build elsewhere.")
				message.show()
				locate.get_parent().hide()
				link.text = B.t("Steady production")
				link.icon = hud.ui_icon("produktion")
				link.show()
				_remaining = 16.0
				return
		# Kontrollera reserven en gång per spelvärld, när smältverket har låsts upp.
		if s.has_unlock("smaltverk") and not _seen.has("steel") and not s.lunar:
			_seen["steel"] = true
			if _feeds_line(s, "stal"):
				return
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
				link.icon = hud.ui_icon({"Steady production":"produktion", "Research":"forskning"}.get(tip.action, "karta"))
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
	if kind == "extra" and (not s.first_landing.is_empty() or item not in _waiting()):
		dismiss()
	elif kind in ["drill", "steel"] and not _focus.is_empty() and s.world.find_id(_focus.id) == null:
		dismiss()
	elif kind == "dock":
		_update_dock()
	elif kind == "" and _cooldown <= 0 and main.drag == null:
		_offer()
	if kind != "":
		_present()
